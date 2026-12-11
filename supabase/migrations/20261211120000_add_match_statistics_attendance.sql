create table if not exists public.ausencias_partida (
  partida_id uuid not null references public.partidas(id) on delete cascade,
  inscricao_id uuid not null references public.inscricoes(id) on delete cascade,
  usuario_id uuid not null references auth.users(id) on delete cascade,
  motivo text not null check (
    motivo in ('trabalho', 'pessoal_familia', 'outro', 'sem_motivo')
  ),
  detalhe text,
  atualizado_em timestamptz not null default now(),
  primary key (partida_id, usuario_id),
  unique (inscricao_id),
  check (
    (motivo = 'outro' and nullif(btrim(detalhe), '') is not null)
    or (motivo <> 'outro' and detalhe is null)
  )
);

create table if not exists public.partida_estatisticas (
  partida_id uuid not null references public.partidas(id) on delete cascade,
  inscricao_id uuid not null references public.inscricoes(id) on delete cascade,
  participou boolean not null default true,
  gols integer not null default 0 check (gols >= 0),
  assistencias integer not null default 0 check (assistencias >= 0),
  atualizado_por uuid not null references auth.users(id),
  atualizado_em timestamptz not null default now(),
  primary key (inscricao_id),
  unique (partida_id, inscricao_id)
);

create table if not exists public.avaliacoes_jogadores (
  partida_id uuid not null references public.partidas(id) on delete cascade,
  avaliador_usuario_id uuid not null references auth.users(id) on delete cascade,
  avaliado_inscricao_id uuid not null references public.inscricoes(id) on delete cascade,
  nota smallint not null check (nota between 1 and 10),
  atualizado_em timestamptz not null default now(),
  primary key (partida_id, avaliador_usuario_id, avaliado_inscricao_id)
);

alter table public.ausencias_partida enable row level security;
alter table public.partida_estatisticas enable row level security;
alter table public.avaliacoes_jogadores enable row level security;

revoke all on public.ausencias_partida from public, anon, authenticated;
revoke all on public.partida_estatisticas from public, anon, authenticated;
revoke all on public.avaliacoes_jogadores from public, anon, authenticated;
grant select on public.partida_estatisticas to authenticated;

drop policy if exists "Authenticated users can view match statistics"
  on public.partida_estatisticas;
create policy "Authenticated users can view match statistics"
  on public.partida_estatisticas
  for select
  to authenticated
  using (true);

create or replace function public.mensalista_definir_presenca(
  p_partida_id uuid,
  p_vai_comparecer boolean,
  p_motivo text default null,
  p_detalhe text default null
)
returns text
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_partida public.partidas%rowtype;
  v_inscricao public.inscricoes%rowtype;
  v_confirmados integer;
  v_proximo_id uuid;
  v_novo_status text;
begin
  if auth.uid() is null or not exists (
    select 1 from public.users as u
    where u.id = auth.uid()
      and u.role = 'mensalista'
      and u.ativo = true
  ) then
    raise exception 'Apenas mensalistas ativos podem informar presença.';
  end if;

  select * into v_partida
  from public.partidas
  where id = p_partida_id
  for update;

  if not found or v_partida.status = 'finalizada'
    or v_partida.data_hora <= now()
  then
    raise exception 'Esta partida não está disponível para alteração de presença.';
  end if;

  select * into v_inscricao
  from public.inscricoes
  where partida_id = p_partida_id
    and usuario_id = auth.uid()
    and tipo = 'mensalista'
  for update;

  if not found then
    raise exception 'Você ainda não está inscrito nesta partida.';
  end if;

  if p_vai_comparecer then
    if v_inscricao.status_lista = 'recusado' and exists (
      select 1 from public.ausencias_partida as a
      where a.partida_id = p_partida_id
        and a.usuario_id = auth.uid()
    ) then
      select count(*) into v_confirmados
      from public.inscricoes
      where partida_id = p_partida_id
        and status_lista = 'confirmado';

      v_novo_status := case
        when v_confirmados < v_partida.limite_vagas then 'confirmado'
        else 'espera'
      end;

      update public.inscricoes
      set status_lista = v_novo_status
      where id = v_inscricao.id;

      delete from public.ausencias_partida
      where partida_id = p_partida_id
        and usuario_id = auth.uid();
    else
      v_novo_status := v_inscricao.status_lista;
    end if;
    return v_novo_status;
  end if;

  if p_motivo is null
    or p_motivo not in ('trabalho', 'pessoal_familia', 'outro', 'sem_motivo')
    or (p_motivo = 'outro' and nullif(btrim(p_detalhe), '') is null)
    or (p_motivo <> 'outro' and p_detalhe is not null)
  then
    raise exception 'Informe um motivo de ausência válido.';
  end if;

  if v_inscricao.status_lista not in ('confirmado', 'espera', 'recusado')
    or (v_inscricao.status_lista = 'recusado' and not exists (
      select 1 from public.ausencias_partida as a
      where a.partida_id = p_partida_id
        and a.usuario_id = auth.uid()
    ))
  then
    raise exception 'Não é possível alterar a inscrição desta partida.';
  end if;

  if v_inscricao.status_lista in ('confirmado', 'espera') then
    update public.inscricoes
    set status_lista = 'recusado'
    where id = v_inscricao.id;
  end if;

  insert into public.ausencias_partida (
    partida_id, inscricao_id, usuario_id, motivo, detalhe, atualizado_em
  )
  values (
    p_partida_id, v_inscricao.id, auth.uid(), p_motivo,
    case when p_motivo = 'outro' then btrim(p_detalhe) else null end, now()
  )
  on conflict (partida_id, usuario_id) do update
  set motivo = excluded.motivo,
      detalhe = excluded.detalhe,
      atualizado_em = excluded.atualizado_em;

  if v_inscricao.status_lista = 'confirmado' then
    select id into v_proximo_id
    from public.inscricoes
    where partida_id = p_partida_id
      and status_lista = 'espera'
    order by created_at, id
    limit 1
    for update skip locked;

    if v_proximo_id is not null then
      select count(*) into v_confirmados
      from public.inscricoes
      where partida_id = p_partida_id
        and status_lista = 'confirmado';

      if v_confirmados < v_partida.limite_vagas then
        update public.inscricoes
        set status_lista = 'confirmado'
        where id = v_proximo_id;
      end if;
    end if;
  end if;

  return 'recusado';
end;
$$;

revoke all on function public.mensalista_definir_presenca(uuid, boolean, text, text)
  from public, anon;
grant execute on function public.mensalista_definir_presenca(uuid, boolean, text, text)
  to authenticated;

create or replace function public.buscar_ausencias_partida(p_partida_id uuid)
returns table (
  inscricao_id uuid,
  usuario_id uuid,
  nome_participante text,
  motivo text,
  detalhe text
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para consultar ausências.';
  end if;

  return query
  select a.inscricao_id, a.usuario_id, i.nome_participante, a.motivo, a.detalhe
  from public.ausencias_partida as a
  join public.inscricoes as i on i.id = a.inscricao_id
  where a.partida_id = p_partida_id
    and (
      a.usuario_id = auth.uid()
      or exists (
        select 1 from public.users as u
        where u.id = auth.uid()
          and u.role = 'admin'
          and u.ativo = true
      )
    );
end;
$$;

revoke all on function public.buscar_ausencias_partida(uuid) from public, anon;
grant execute on function public.buscar_ausencias_partida(uuid) to authenticated;

create or replace function public.admin_salvar_estatisticas_partida(
  p_partida_id uuid,
  p_estatisticas jsonb
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_confirmados integer;
begin
  if auth.uid() is null or not exists (
    select 1 from public.users as u
    where u.id = auth.uid()
      and u.role = 'admin'
      and u.ativo = true
  ) then
    raise exception 'Apenas administradores ativos podem registrar estatísticas.';
  end if;

  if not exists (
    select 1 from public.partidas
    where id = p_partida_id and status = 'finalizada'
  ) then
    raise exception 'Finalize a partida antes de registrar as estatísticas.';
  end if;

  if p_estatisticas is null or jsonb_typeof(p_estatisticas) <> 'array' then
    raise exception 'A lista de estatísticas é inválida.';
  end if;

  select count(*) into v_confirmados
  from public.inscricoes
  where partida_id = p_partida_id
    and status_lista = 'confirmado';

  if jsonb_array_length(p_estatisticas) <> v_confirmados then
    raise exception 'Registre a presença de todos os jogadores confirmados.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_estatisticas) as e(
      inscricao_id uuid, participou boolean, gols integer, assistencias integer
    )
    where e.inscricao_id is null
      or e.participou is null
      or e.gols is null or e.gols < 0
      or e.assistencias is null or e.assistencias < 0
  ) or (
    select count(distinct e.inscricao_id)
    from jsonb_to_recordset(p_estatisticas) as e(
      inscricao_id uuid, participou boolean, gols integer, assistencias integer
    )
  ) <> jsonb_array_length(p_estatisticas) then
    raise exception 'Uma ou mais estatísticas são inválidas.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_estatisticas) as e(
      inscricao_id uuid, participou boolean, gols integer, assistencias integer
    )
    left join public.inscricoes as i
      on i.id = e.inscricao_id
      and i.partida_id = p_partida_id
      and i.status_lista = 'confirmado'
    where i.id is null
  ) then
    raise exception 'A lista contém jogador não confirmado nesta partida.';
  end if;

  delete from public.partida_estatisticas
  where partida_id = p_partida_id;

  delete from public.avaliacoes_jogadores
  where partida_id = p_partida_id;

  insert into public.partida_estatisticas (
    partida_id, inscricao_id, participou, gols, assistencias, atualizado_por
  )
  select
    p_partida_id, e.inscricao_id, e.participou, e.gols, e.assistencias, auth.uid()
  from jsonb_to_recordset(p_estatisticas) as e(
    inscricao_id uuid, participou boolean, gols integer, assistencias integer
  );
end;
$$;

revoke all on function public.admin_salvar_estatisticas_partida(uuid, jsonb)
  from public, anon;
grant execute on function public.admin_salvar_estatisticas_partida(uuid, jsonb)
  to authenticated;

create or replace function public.buscar_estatisticas_partida(p_partida_id uuid)
returns table (
  inscricao_id uuid,
  usuario_id uuid,
  nome_participante text,
  estatisticas_registradas boolean,
  participou boolean,
  gols integer,
  assistencias integer,
  nota_media numeric,
  minha_nota integer
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para consultar as estatísticas.';
  end if;

  return query
  select
    i.id,
    i.usuario_id,
    i.nome_participante,
    s.inscricao_id is not null,
    coalesce(s.participou, false),
    coalesce(s.gols, 0),
    coalesce(s.assistencias, 0),
    r.nota_media,
    mine.nota::integer
  from public.inscricoes as i
  left join public.partida_estatisticas as s
    on s.inscricao_id = i.id and s.partida_id = p_partida_id
  left join lateral (
    select avg(a.nota)::numeric(4, 2) as nota_media
    from public.avaliacoes_jogadores as a
    where a.avaliado_inscricao_id = i.id
      and a.partida_id = p_partida_id
  ) as r on true
  left join public.avaliacoes_jogadores as mine
    on mine.avaliado_inscricao_id = i.id
    and mine.partida_id = p_partida_id
    and mine.avaliador_usuario_id = auth.uid()
  where i.partida_id = p_partida_id
    and (
      i.status_lista = 'confirmado'
      or s.inscricao_id is not null
    )
  order by i.created_at, i.id;
end;
$$;

revoke all on function public.buscar_estatisticas_partida(uuid) from public, anon;
grant execute on function public.buscar_estatisticas_partida(uuid) to authenticated;

create or replace function public.registrar_avaliacoes_jogadores(
  p_partida_id uuid,
  p_avaliacoes jsonb
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_alvos integer;
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para avaliar os jogadores.';
  end if;

  if not exists (
    select 1 from public.partidas
    where id = p_partida_id and status = 'finalizada'
  ) then
    raise exception 'As avaliações ficam disponíveis após a partida.';
  end if;

  if not exists (
    select 1
    from public.partida_estatisticas as s
    join public.inscricoes as i on i.id = s.inscricao_id
    where s.partida_id = p_partida_id
      and s.participou
      and i.usuario_id = auth.uid()
  ) then
    raise exception 'Somente quem participou da partida pode avaliar.';
  end if;

  if p_avaliacoes is null or jsonb_typeof(p_avaliacoes) <> 'array' then
    raise exception 'A lista de avaliações é inválida.';
  end if;

  select count(*) into v_alvos
  from public.partida_estatisticas as s
  join public.inscricoes as i on i.id = s.inscricao_id
  where s.partida_id = p_partida_id
    and s.participou
    and i.usuario_id is distinct from auth.uid();

  if jsonb_array_length(p_avaliacoes) <> v_alvos then
    raise exception 'Avalie todos os demais participantes presentes.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_avaliacoes) as e(inscricao_id uuid, nota integer)
    where e.inscricao_id is null
      or e.nota is null
      or e.nota < 1 or e.nota > 10
  ) or (
    select count(distinct e.inscricao_id)
    from jsonb_to_recordset(p_avaliacoes) as e(inscricao_id uuid, nota integer)
  ) <> jsonb_array_length(p_avaliacoes) then
    raise exception 'Uma ou mais notas são inválidas.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_avaliacoes) as e(inscricao_id uuid, nota integer)
    left join public.partida_estatisticas as s
      on s.inscricao_id = e.inscricao_id
      and s.partida_id = p_partida_id
      and s.participou
    left join public.inscricoes as i on i.id = s.inscricao_id
    where s.inscricao_id is null
      or i.usuario_id = auth.uid()
  ) then
    raise exception 'Avaliações devem ser feitas somente aos demais participantes presentes.';
  end if;

  delete from public.avaliacoes_jogadores
  where partida_id = p_partida_id
    and avaliador_usuario_id = auth.uid();

  insert into public.avaliacoes_jogadores (
    partida_id, avaliador_usuario_id, avaliado_inscricao_id, nota
  )
  select p_partida_id, auth.uid(), e.inscricao_id, e.nota
  from jsonb_to_recordset(p_avaliacoes) as e(inscricao_id uuid, nota integer);
end;
$$;

revoke all on function public.registrar_avaliacoes_jogadores(uuid, jsonb)
  from public, anon;
grant execute on function public.registrar_avaliacoes_jogadores(uuid, jsonb)
  to authenticated;

create or replace function public.buscar_ranking_temporada(p_ano integer)
returns table (
  usuario_id uuid,
  nome_participante text,
  gols bigint,
  assistencias bigint,
  presencas bigint,
  nota_media numeric
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para consultar o ranking.';
  end if;

  return query
  with partidas_do_ano as (
    select p.id
    from public.partidas as p
    where p.status = 'finalizada'
      and extract(year from (p.data_hora at time zone 'America/Sao_Paulo')) = p_ano
  ),
  notas_por_inscricao as (
    select a.avaliado_inscricao_id, avg(a.nota)::numeric(4, 2) as nota_media
    from public.avaliacoes_jogadores as a
    join partidas_do_ano as pa on pa.id = a.partida_id
    group by a.avaliado_inscricao_id
  )
  select
    i.usuario_id,
    min(i.nome_participante),
    sum(s.gols)::bigint,
    sum(s.assistencias)::bigint,
    count(*) filter (where s.participou)::bigint,
    avg(n.nota_media)
  from public.partida_estatisticas as s
  join partidas_do_ano as pa on pa.id = s.partida_id
  join public.inscricoes as i on i.id = s.inscricao_id
  left join notas_por_inscricao as n on n.avaliado_inscricao_id = i.id
  group by
    coalesce(i.usuario_id::text, 'convidado:' || lower(btrim(i.nome_participante))),
    i.usuario_id
  order by sum(s.gols) desc, sum(s.assistencias) desc, min(i.nome_participante);
end;
$$;

revoke all on function public.buscar_ranking_temporada(integer)
  from public, anon;
grant execute on function public.buscar_ranking_temporada(integer)
  to authenticated;

create or replace function public.buscar_historico_temporada(p_ano integer)
returns table (
  partida_id uuid,
  data_hora timestamptz,
  local text,
  inscricao_id uuid,
  nome_participante text,
  participou boolean,
  gols integer,
  assistencias integer,
  nota_media numeric
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para consultar o histórico.';
  end if;

  return query
  select
    p.id,
    p.data_hora,
    p.local,
    i.id,
    i.nome_participante,
    s.participou,
    s.gols,
    s.assistencias,
    r.nota_media
  from public.partida_estatisticas as s
  join public.partidas as p on p.id = s.partida_id
  join public.inscricoes as i on i.id = s.inscricao_id
  left join lateral (
    select avg(a.nota)::numeric(4, 2) as nota_media
    from public.avaliacoes_jogadores as a
    where a.avaliado_inscricao_id = i.id
      and a.partida_id = p.id
  ) as r on true
  where p.status = 'finalizada'
    and extract(year from (p.data_hora at time zone 'America/Sao_Paulo')) = p_ano
  order by p.data_hora desc, i.nome_participante;
end;
$$;

revoke all on function public.buscar_historico_temporada(integer)
  from public, anon;
grant execute on function public.buscar_historico_temporada(integer)
  to authenticated;
