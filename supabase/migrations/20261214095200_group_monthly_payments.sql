alter table public.grupo_membros
  add column if not exists valor_mensal numeric(10, 2)
  check (
    valor_mensal is null
    or (valor_mensal >= 0 and valor_mensal <> 'NaN'::numeric)
  );

create table if not exists public.grupo_pagamentos (
  id uuid primary key default gen_random_uuid(),
  grupo_id uuid not null,
  usuario_id uuid not null,
  competencia date not null check (extract(day from competencia) = 1),
  valor numeric(10, 2) not null
    check (valor > 0 and valor <> 'NaN'::numeric),
  pago_em timestamptz not null default now(),
  registrado_por uuid not null references public.users(id),
  unique (grupo_id, usuario_id, competencia),
  foreign key (grupo_id, usuario_id)
    references public.grupo_membros(grupo_id, usuario_id)
    on delete cascade
);

alter table public.grupo_pagamentos enable row level security;
revoke all on public.grupo_pagamentos from public, anon, authenticated;

create or replace function public.grupos_financeiro_definir_mensalidade(
  p_grupo_id uuid,
  p_usuario_id uuid,
  p_valor_mensal numeric
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem alterar mensalidades.';
  end if;

  if p_valor_mensal is null
    or p_valor_mensal < 0
    or p_valor_mensal = 'NaN'::numeric
  then
    raise exception 'O valor mensal deve ser igual ou maior que zero.';
  end if;

  update public.grupo_membros
  set valor_mensal = p_valor_mensal
  where grupo_id = p_grupo_id
    and usuario_id = p_usuario_id
    and mensalista;

  if not found then
    raise exception 'Mensalista não encontrado neste grupo.';
  end if;
end;
$$;

create or replace function public.grupos_financeiro_registrar_pagamento(
  p_grupo_id uuid,
  p_usuario_id uuid,
  p_competencia date
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_valor numeric(10, 2);
  v_mes_atual date;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem registrar pagamentos.';
  end if;

  if p_competencia is null
    or p_competencia <> date_trunc('month', p_competencia::timestamp)::date
  then
    raise exception 'Selecione uma competência mensal válida.';
  end if;

  v_mes_atual := date_trunc(
    'month',
    now() at time zone 'America/Sao_Paulo'
  )::date;
  if p_competencia > v_mes_atual then
    raise exception 'Não é possível registrar o pagamento de um mês futuro.';
  end if;

  select gm.valor_mensal into v_valor
  from public.grupo_membros as gm
  where gm.grupo_id = p_grupo_id
    and gm.usuario_id = p_usuario_id
    and gm.mensalista;

  if not found then
    raise exception 'Mensalista não encontrado neste grupo.';
  end if;
  if v_valor is null or v_valor <= 0 then
    raise exception 'Defina uma mensalidade maior que zero antes de registrar o pagamento.';
  end if;

  insert into public.grupo_pagamentos (
    grupo_id, usuario_id, competencia, valor, registrado_por
  )
  values (
    p_grupo_id, p_usuario_id, p_competencia, v_valor, auth.uid()
  );
exception
  when unique_violation then
    raise exception 'O pagamento deste mensalista para essa competência já foi registrado.';
end;
$$;

create or replace function public.grupos_financeiro_listar_membros(
  p_grupo_id uuid,
  p_competencia date
)
returns table (
  usuario_id uuid,
  nome text,
  valor_mensal numeric,
  pago_competencia boolean,
  pago_em timestamptz,
  valor_pago numeric
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_mes_atual date;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem consultar pagamentos.';
  end if;

  v_mes_atual := date_trunc(
    'month',
    now() at time zone 'America/Sao_Paulo'
  )::date;

  if p_competencia is null
    or p_competencia <> date_trunc('month', p_competencia::timestamp)::date
    or p_competencia > v_mes_atual
  then
    raise exception 'Selecione uma competência mensal válida.';
  end if;

  return query
  select
    gm.usuario_id,
    u.nome,
    gm.valor_mensal,
    gp.id is not null,
    gp.pago_em,
    gp.valor
  from public.grupo_membros as gm
  join public.users as u on u.id = gm.usuario_id
  left join public.grupo_pagamentos as gp
    on gp.grupo_id = gm.grupo_id
    and gp.usuario_id = gm.usuario_id
    and gp.competencia = p_competencia
  where gm.grupo_id = p_grupo_id
    and gm.mensalista
    and u.ativo
  order by u.nome;
end;
$$;

create or replace function public.grupos_financeiro_mensalidades_pendentes()
returns table (
  grupo_id uuid,
  grupo_nome text,
  competencia date,
  vence_em date,
  valor_mensal numeric
)
language sql
stable
security definer
set search_path = pg_catalog
as $$
  with calendario as (
    select
      date_trunc(
        'month',
        now() at time zone 'America/Sao_Paulo'
      )::date as competencia,
      (now() at time zone 'America/Sao_Paulo')::date as hoje
  )
  select
    gm.grupo_id,
    g.nome,
    c.competencia,
    c.competencia + 9,
    gm.valor_mensal
  from calendario as c
  join public.grupo_membros as gm
    on gm.usuario_id = auth.uid()
  join public.grupos as g on g.id = gm.grupo_id
  join public.users as u on u.id = gm.usuario_id
  where auth.uid() is not null
    and u.ativo
    and u.role in ('mensalista', 'admin')
    and (gm.mensalista or gm.administrador)
    and gm.valor_mensal > 0
    and c.hoje >= c.competencia + 9
    and not exists (
      select 1
      from public.grupo_pagamentos as gp
      where gp.grupo_id = gm.grupo_id
        and gp.usuario_id = gm.usuario_id
        and gp.competencia = c.competencia
    )
  order by g.nome;
$$;

revoke all on function public.grupos_financeiro_definir_mensalidade(
  uuid, uuid, numeric
) from public, anon;
revoke all on function public.grupos_financeiro_registrar_pagamento(
  uuid, uuid, date
) from public, anon;
revoke all on function public.grupos_financeiro_listar_membros(uuid, date)
  from public, anon;
revoke all on function public.grupos_financeiro_mensalidades_pendentes()
  from public, anon;
grant execute on function public.grupos_financeiro_definir_mensalidade(
  uuid, uuid, numeric
) to authenticated;
grant execute on function public.grupos_financeiro_registrar_pagamento(
  uuid, uuid, date
) to authenticated;
grant execute on function public.grupos_financeiro_listar_membros(uuid, date)
  to authenticated;
grant execute on function public.grupos_financeiro_mensalidades_pendentes()
  to authenticated;
