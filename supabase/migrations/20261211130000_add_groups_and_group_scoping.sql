create table if not exists public.grupos (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (length(btrim(nome)) between 3 and 60),
  criado_por uuid references public.users(id),
  criado_em timestamptz not null default now()
);

create table if not exists public.grupo_membros (
  grupo_id uuid not null references public.grupos(id) on delete cascade,
  usuario_id uuid not null references public.users(id) on delete cascade,
  mensalista boolean not null default true,
  administrador boolean not null default false,
  primary key (grupo_id, usuario_id),
  check (mensalista or administrador)
);

alter table public.grupos enable row level security;
alter table public.grupo_membros enable row level security;
revoke all on public.grupos from public, anon, authenticated;
revoke all on public.grupo_membros from public, anon, authenticated;

alter table public.partidas
  add column if not exists grupo_id uuid references public.grupos(id);

do $$
declare
  v_grupo_principal uuid;
begin
  if not exists (
    select 1 from public.grupos where nome = 'Grupo principal'
  ) then
    insert into public.grupos (nome, criado_por)
    select
      'Grupo principal',
      (
        select u.id from public.users as u
        where u.role = 'admin'
        order by u.id
        limit 1
      );
  end if;

  select id into v_grupo_principal
  from public.grupos
  where nome = 'Grupo principal';

  update public.partidas
  set grupo_id = v_grupo_principal
  where grupo_id is null;

  insert into public.grupo_membros (
    grupo_id, usuario_id, mensalista, administrador
  )
  select
    v_grupo_principal,
    u.id,
    u.role = 'mensalista',
    u.role = 'admin'
  from public.users as u
  on conflict (grupo_id, usuario_id) do nothing;
end;
$$;

alter table public.partidas
  alter column grupo_id set not null;

create index if not exists partidas_grupo_data_idx
  on public.partidas (grupo_id, data_hora);
create index if not exists grupo_membros_usuario_idx
  on public.grupo_membros (usuario_id, grupo_id);

create or replace function public.grupo_usuario_tem_acesso(p_grupo_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.users as u
      join public.grupo_membros as gm on gm.usuario_id = u.id
      where u.id = auth.uid()
        and u.ativo = true
        and gm.grupo_id = p_grupo_id
        and (gm.mensalista or gm.administrador)
    );
$$;

create or replace function public.grupo_usuario_e_administrador(
  p_grupo_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.users as u
      join public.grupo_membros as gm on gm.usuario_id = u.id
      where u.id = auth.uid()
        and u.ativo = true
        and gm.grupo_id = p_grupo_id
        and gm.administrador
    );
$$;

create or replace function public.grupo_usuario_e_mensalista(
  p_grupo_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.users as u
      join public.grupo_membros as gm on gm.usuario_id = u.id
      where u.id = auth.uid()
        and u.ativo = true
        and u.role = 'mensalista'
        and gm.grupo_id = p_grupo_id
        and gm.mensalista
    );
$$;

revoke all on function public.grupo_usuario_tem_acesso(uuid)
  from public, anon;
revoke all on function public.grupo_usuario_e_administrador(uuid)
  from public, anon;
revoke all on function public.grupo_usuario_e_mensalista(uuid)
  from public, anon;
grant execute on function public.grupo_usuario_tem_acesso(uuid)
  to authenticated;
grant execute on function public.grupo_usuario_e_administrador(uuid)
  to authenticated;
grant execute on function public.grupo_usuario_e_mensalista(uuid)
  to authenticated;

alter table public.partidas enable row level security;
drop policy if exists "Group members can view matches"
  on public.partidas;
create policy "Group members can view matches"
  on public.partidas
  for select
  to authenticated
  using (public.grupo_usuario_tem_acesso(grupo_id));
drop policy if exists "Group membership restricts match reads"
  on public.partidas;
create policy "Group membership restricts match reads"
  on public.partidas
  as restrictive
  for select
  to authenticated
  using (public.grupo_usuario_tem_acesso(grupo_id));

alter table public.inscricoes enable row level security;
drop policy if exists "Group members can view inscriptions"
  on public.inscricoes;
create policy "Group members can view inscriptions"
  on public.inscricoes
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = inscricoes.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );
drop policy if exists "Group membership restricts inscription reads"
  on public.inscricoes;
create policy "Group membership restricts inscription reads"
  on public.inscricoes
  as restrictive
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = inscricoes.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );

revoke insert, update, delete on public.partidas
  from public, anon, authenticated;
revoke insert, update, delete on public.inscricoes
  from public, anon, authenticated;
grant select on public.partidas, public.inscricoes to authenticated;

drop policy if exists "Authenticated users can view match statistics"
  on public.partida_estatisticas;
create policy "Group members can view match statistics"
  on public.partida_estatisticas
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = partida_estatisticas.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );
drop policy if exists "Group membership restricts statistics reads"
  on public.partida_estatisticas;
create policy "Group membership restricts statistics reads"
  on public.partida_estatisticas
  as restrictive
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = partida_estatisticas.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );

create or replace function public.grupos_listar_meus()
returns table (
  grupo_id uuid,
  nome text,
  administrador boolean,
  mensalista boolean
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'É necessário entrar para consultar os grupos.';
  end if;

  return query
  select g.id, g.nome, gm.administrador, gm.mensalista
  from public.grupo_membros as gm
  join public.grupos as g on g.id = gm.grupo_id
  join public.users as u on u.id = gm.usuario_id
  where gm.usuario_id = auth.uid()
    and u.ativo = true
  order by g.nome;
end;
$$;

create or replace function public.grupos_listar_membros(p_grupo_id uuid)
returns table (
  usuario_id uuid,
  nome text,
  mensalista boolean,
  administrador boolean
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_tem_acesso(p_grupo_id) then
    raise exception 'Você não pertence a este grupo.';
  end if;

  return query
  select gm.usuario_id, u.nome, gm.mensalista, gm.administrador
  from public.grupo_membros as gm
  join public.users as u on u.id = gm.usuario_id
  where gm.grupo_id = p_grupo_id
    and u.ativo = true
  order by gm.administrador desc, u.nome;
end;
$$;

create or replace function public.grupos_buscar_mensalistas(
  p_grupo_id uuid,
  p_busca text
)
returns table (
  usuario_id uuid,
  nome text,
  telefone text
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem adicionar mensalistas.';
  end if;

  if length(btrim(coalesce(p_busca, ''))) < 2 then
    raise exception 'Digite ao menos dois caracteres para buscar.';
  end if;

  return query
  select u.id, u.nome, u.telefone
  from public.users as u
  where u.role = 'mensalista'
    and u.ativo = true
    and (
      u.nome ilike '%' || btrim(p_busca) || '%'
      or coalesce(u.telefone, '') ilike '%' || btrim(p_busca) || '%'
    )
    and not exists (
      select 1
      from public.grupo_membros as gm
      where gm.grupo_id = p_grupo_id
        and gm.usuario_id = u.id
    )
  order by u.nome
  limit 30;
end;
$$;

create or replace function public.grupos_criar(p_nome text)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_grupo_id uuid;
  v_mensalista boolean;
begin
  if auth.uid() is null or not exists (
    select 1 from public.users as u
    where u.id = auth.uid() and u.ativo = true
  ) then
    raise exception 'Somente usuários ativos podem criar grupos.';
  end if;

  if not exists (
    select 1
    from public.grupo_membros as gm
    where gm.usuario_id = auth.uid()
      and gm.administrador
  ) then
    raise exception 'Somente administradores de grupo podem criar grupos.';
  end if;

  if length(btrim(coalesce(p_nome, ''))) not between 3 and 60 then
    raise exception 'O nome do grupo deve ter entre 3 e 60 caracteres.';
  end if;

  select u.role = 'mensalista' into v_mensalista
  from public.users as u
  where u.id = auth.uid();

  insert into public.grupos (nome, criado_por)
  values (btrim(p_nome), auth.uid())
  returning id into v_grupo_id;

  insert into public.grupo_membros (
    grupo_id, usuario_id, mensalista, administrador
  )
  values (v_grupo_id, auth.uid(), coalesce(v_mensalista, false), true);

  return v_grupo_id;
end;
$$;

create or replace function public.grupos_adicionar_mensalista(
  p_grupo_id uuid,
  p_usuario_id uuid,
  p_administrador boolean default false
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem adicionar mensalistas.';
  end if;

  if not exists (
    select 1 from public.users as u
    where u.id = p_usuario_id
      and u.role = 'mensalista'
      and u.ativo = true
  ) then
    raise exception 'O usuário selecionado não é um mensalista ativo.';
  end if;

  insert into public.grupo_membros (
    grupo_id, usuario_id, mensalista, administrador
  )
  values (p_grupo_id, p_usuario_id, true, coalesce(p_administrador, false))
  on conflict (grupo_id, usuario_id) do update
  set mensalista = true,
      administrador = grupo_membros.administrador
        or excluded.administrador;
end;
$$;

create or replace function public.grupos_definir_administrador(
  p_grupo_id uuid,
  p_usuario_id uuid,
  p_administrador boolean
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_admin_count integer;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem alterar permissões.';
  end if;

  perform 1
  from public.grupos
  where id = p_grupo_id
  for update;
  if not found then
    raise exception 'Grupo não encontrado.';
  end if;
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem alterar permissões.';
  end if;

  if not exists (
    select 1
    from public.grupo_membros as gm
    where gm.grupo_id = p_grupo_id
      and gm.usuario_id = p_usuario_id
  ) then
    raise exception 'O usuário não pertence a este grupo.';
  end if;

  if not p_administrador then
    select count(*) into v_admin_count
    from public.grupo_membros
    where grupo_id = p_grupo_id
      and administrador;
    if v_admin_count <= 1 and exists (
      select 1 from public.grupo_membros
      where grupo_id = p_grupo_id
        and usuario_id = p_usuario_id
        and administrador
    ) then
      raise exception 'O grupo precisa manter pelo menos um administrador.';
    end if;
  end if;

  update public.grupo_membros
  set administrador = p_administrador
  where grupo_id = p_grupo_id
    and usuario_id = p_usuario_id;
end;
$$;

create or replace function public.grupos_remover_membro(
  p_grupo_id uuid,
  p_usuario_id uuid
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_admin_count integer;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem remover membros.';
  end if;

  perform 1
  from public.grupos
  where id = p_grupo_id
  for update;
  if not found then
    raise exception 'Grupo não encontrado.';
  end if;
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem remover membros.';
  end if;

  select count(*) into v_admin_count
  from public.grupo_membros
  where grupo_id = p_grupo_id
    and administrador;

  if v_admin_count <= 1 and exists (
    select 1 from public.grupo_membros
    where grupo_id = p_grupo_id
      and usuario_id = p_usuario_id
      and administrador
  ) then
    raise exception 'O grupo precisa manter pelo menos um administrador.';
  end if;

  delete from public.grupo_membros
  where grupo_id = p_grupo_id
    and usuario_id = p_usuario_id;
end;
$$;

create or replace function public.grupos_criar_partida(
  p_grupo_id uuid,
  p_data_hora timestamptz,
  p_local text,
  p_valor_avulso numeric,
  p_limite_vagas integer,
  p_limite_convidados_por_mensalista integer
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_partida_id uuid;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem criar partidas.';
  end if;

  if p_data_hora is null
    or nullif(btrim(p_local), '') is null
    or p_valor_avulso is null or p_valor_avulso < 0
    or p_limite_vagas is null or p_limite_vagas < 1
    or p_limite_convidados_por_mensalista is null
    or p_limite_convidados_por_mensalista < 0
  then
    raise exception 'Os dados da partida são inválidos.';
  end if;

  insert into public.partidas (
    grupo_id, data_hora, local, valor_avulso, limite_vagas,
    limite_convidados_por_mensalista, status
  )
  values (
    p_grupo_id, p_data_hora, btrim(p_local), p_valor_avulso, p_limite_vagas,
    p_limite_convidados_por_mensalista, 'aberta'
  )
  returning id into v_partida_id;

  return v_partida_id;
end;
$$;

create or replace function public.grupos_atualizar_status_partida(
  p_grupo_id uuid,
  p_partida_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem alterar a partida.';
  end if;

  if p_status not in ('aberta', 'fechada', 'finalizada') then
    raise exception 'Status de partida inválido.';
  end if;

  update public.partidas
  set status = p_status
  where id = p_partida_id
    and grupo_id = p_grupo_id
    and status <> 'finalizada';

  if not found then
    raise exception 'Partida não encontrada ou já finalizada.';
  end if;
end;
$$;

create or replace function public.grupos_inscrever_mensalista(
  p_grupo_id uuid,
  p_partida_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_mensalista(p_grupo_id) then
    raise exception 'Você não é mensalista deste grupo.';
  end if;

  if not exists (
    select 1 from public.partidas
    where id = p_partida_id
      and grupo_id = p_grupo_id
      and status = 'aberta'
  ) then
    raise exception 'Partida não encontrada ou lista fechada.';
  end if;

  return public.inscrever_participante(p_partida_id, 'mensalista', null);
end;
$$;

create or replace function public.grupos_inscrever_convidado(
  p_grupo_id uuid,
  p_partida_id uuid,
  p_nome_participante text,
  p_posicao text
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_result jsonb;
  v_inscricao_id uuid;
begin
  if not public.grupo_usuario_e_mensalista(p_grupo_id) then
    raise exception 'Você não é mensalista deste grupo.';
  end if;

  if p_posicao is null
    or p_posicao not in ('goleiro', 'lateral', 'zagueiro', 'meia', 'atacante')
  then
    raise exception 'Selecione a posição do convidado.';
  end if;

  if not exists (
    select 1 from public.partidas
    where id = p_partida_id
      and grupo_id = p_grupo_id
      and status = 'aberta'
  ) then
    raise exception 'Partida não encontrada ou lista fechada.';
  end if;

  v_result := public.inscrever_participante(
    p_partida_id,
    'convidado',
    p_nome_participante
  );
  v_inscricao_id := (v_result ->> 'id')::uuid;

  update public.inscricoes
  set posicao = p_posicao
  where id = v_inscricao_id
    and partida_id = p_partida_id
    and adicionado_por = auth.uid()
    and tipo = 'convidado';

  if not found then
    raise exception 'Não foi possível registrar a posição do convidado.';
  end if;

  return v_result;
end;
$$;

create or replace function public.grupos_admin_remover_participante(
  p_grupo_id uuid,
  p_partida_id uuid,
  p_inscricao_id uuid,
  p_promover_proximo boolean
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_partida public.partidas%rowtype;
  v_inscricao public.inscricoes%rowtype;
  v_proximo_id uuid;
  v_confirmados integer;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem remover participantes.';
  end if;

  select * into v_partida
  from public.partidas
  where id = p_partida_id
    and grupo_id = p_grupo_id
  for update;
  if not found then
    raise exception 'Partida não encontrada neste grupo.';
  end if;

  select * into v_inscricao
  from public.inscricoes
  where id = p_inscricao_id
    and partida_id = p_partida_id
    and status_lista in ('confirmado', 'espera')
  for update;
  if not found then
    raise exception 'Participante não encontrado na lista ativa.';
  end if;

  update public.inscricoes
  set status_lista = 'recusado'
  where id = p_inscricao_id;

  if p_promover_proximo and v_inscricao.status_lista = 'confirmado' then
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
end;
$$;

create or replace function public.grupos_buscar_posicoes_jogadores(
  p_grupo_id uuid,
  p_usuario_ids uuid[]
)
returns table (id uuid, posicao text)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem consultar posições.';
  end if;

  return query
  select u.id, u.posicao
  from public.users as u
  join public.grupo_membros as gm on gm.usuario_id = u.id
  where gm.grupo_id = p_grupo_id
    and gm.mensalista
    and u.id = any(p_usuario_ids);
end;
$$;

create or replace function public.grupos_mensalista_definir_presenca(
  p_grupo_id uuid,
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
  if not public.grupo_usuario_e_mensalista(p_grupo_id) then
    raise exception 'Você não é mensalista deste grupo.';
  end if;

  select * into v_partida
  from public.partidas
  where id = p_partida_id
    and grupo_id = p_grupo_id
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

create or replace function public.grupos_buscar_ausencias_partida(
  p_grupo_id uuid,
  p_partida_id uuid
)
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
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1 from public.partidas
      where id = p_partida_id and grupo_id = p_grupo_id
    )
  then
    raise exception 'Você não tem acesso a esta partida.';
  end if;

  return query
  select a.inscricao_id, a.usuario_id, i.nome_participante, a.motivo, a.detalhe
  from public.ausencias_partida as a
  join public.inscricoes as i on i.id = a.inscricao_id
  where a.partida_id = p_partida_id
    and (
      a.usuario_id = auth.uid()
      or public.grupo_usuario_e_administrador(p_grupo_id)
    );
end;
$$;

create or replace function public.grupos_admin_salvar_estatisticas_partida(
  p_grupo_id uuid,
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
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem registrar estatísticas.';
  end if;

  if not exists (
    select 1 from public.partidas
    where id = p_partida_id
      and grupo_id = p_grupo_id
      and status = 'finalizada'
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

create or replace function public.grupos_buscar_estatisticas_partida(
  p_grupo_id uuid,
  p_partida_id uuid
)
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
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1 from public.partidas
      where id = p_partida_id and grupo_id = p_grupo_id
    )
  then
    raise exception 'Você não tem acesso a esta partida.';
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

create or replace function public.grupos_registrar_avaliacoes_jogadores(
  p_grupo_id uuid,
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
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1 from public.partidas
      where id = p_partida_id
        and grupo_id = p_grupo_id
        and status = 'finalizada'
    )
  then
    raise exception 'Você não tem acesso às avaliações desta partida.';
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

create or replace function public.grupos_buscar_ranking_temporada(
  p_grupo_id uuid,
  p_ano integer
)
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
  if not public.grupo_usuario_tem_acesso(p_grupo_id) then
    raise exception 'Você não pertence a este grupo.';
  end if;

  return query
  with partidas_do_ano as (
    select p.id
    from public.partidas as p
    where p.grupo_id = p_grupo_id
      and p.status = 'finalizada'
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

create or replace function public.grupos_buscar_historico_temporada(
  p_grupo_id uuid,
  p_ano integer
)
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
  if not public.grupo_usuario_tem_acesso(p_grupo_id) then
    raise exception 'Você não pertence a este grupo.';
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
  where p.grupo_id = p_grupo_id
    and p.status = 'finalizada'
    and extract(year from (p.data_hora at time zone 'America/Sao_Paulo')) = p_ano
  order by p.data_hora desc, i.nome_participante;
end;
$$;

revoke all on function public.grupos_listar_meus() from public, anon;
revoke all on function public.grupos_listar_membros(uuid) from public, anon;
revoke all on function public.grupos_buscar_mensalistas(uuid, text)
  from public, anon;
revoke all on function public.grupos_criar(text) from public, anon;
revoke all on function public.grupos_adicionar_mensalista(uuid, uuid, boolean)
  from public, anon;
revoke all on function public.grupos_definir_administrador(uuid, uuid, boolean)
  from public, anon;
revoke all on function public.grupos_remover_membro(uuid, uuid)
  from public, anon;
revoke all on function public.grupos_criar_partida(
  uuid, timestamptz, text, numeric, integer, integer
) from public, anon;
revoke all on function public.grupos_atualizar_status_partida(uuid, uuid, text)
  from public, anon;
revoke all on function public.grupos_inscrever_mensalista(uuid, uuid)
  from public, anon;
revoke all on function public.grupos_inscrever_convidado(uuid, uuid, text, text)
  from public, anon;
revoke all on function public.grupos_admin_remover_participante(
  uuid, uuid, uuid, boolean
) from public, anon;
revoke all on function public.grupos_buscar_posicoes_jogadores(uuid, uuid[])
  from public, anon;
revoke all on function public.grupos_mensalista_definir_presenca(
  uuid, uuid, boolean, text, text
) from public, anon;
revoke all on function public.grupos_buscar_ausencias_partida(uuid, uuid)
  from public, anon;
revoke all on function public.grupos_admin_salvar_estatisticas_partida(
  uuid, uuid, jsonb
) from public, anon;
revoke all on function public.grupos_buscar_estatisticas_partida(uuid, uuid)
  from public, anon;
revoke all on function public.grupos_registrar_avaliacoes_jogadores(
  uuid, uuid, jsonb
) from public, anon;
revoke all on function public.grupos_buscar_ranking_temporada(uuid, integer)
  from public, anon;
revoke all on function public.grupos_buscar_historico_temporada(uuid, integer)
  from public, anon;

grant execute on function public.grupos_listar_meus() to authenticated;
grant execute on function public.grupos_listar_membros(uuid) to authenticated;
grant execute on function public.grupos_buscar_mensalistas(uuid, text)
  to authenticated;
grant execute on function public.grupos_criar(text) to authenticated;
grant execute on function public.grupos_adicionar_mensalista(uuid, uuid, boolean)
  to authenticated;
grant execute on function public.grupos_definir_administrador(uuid, uuid, boolean)
  to authenticated;
grant execute on function public.grupos_remover_membro(uuid, uuid)
  to authenticated;
grant execute on function public.grupos_criar_partida(
  uuid, timestamptz, text, numeric, integer, integer
) to authenticated;
grant execute on function public.grupos_atualizar_status_partida(uuid, uuid, text)
  to authenticated;
grant execute on function public.grupos_inscrever_mensalista(uuid, uuid)
  to authenticated;
grant execute on function public.grupos_inscrever_convidado(uuid, uuid, text, text)
  to authenticated;
grant execute on function public.grupos_admin_remover_participante(
  uuid, uuid, uuid, boolean
) to authenticated;
grant execute on function public.grupos_buscar_posicoes_jogadores(uuid, uuid[])
  to authenticated;
grant execute on function public.grupos_mensalista_definir_presenca(
  uuid, uuid, boolean, text, text
) to authenticated;
grant execute on function public.grupos_buscar_ausencias_partida(uuid, uuid)
  to authenticated;
grant execute on function public.grupos_admin_salvar_estatisticas_partida(
  uuid, uuid, jsonb
) to authenticated;
grant execute on function public.grupos_buscar_estatisticas_partida(uuid, uuid)
  to authenticated;
grant execute on function public.grupos_registrar_avaliacoes_jogadores(
  uuid, uuid, jsonb
) to authenticated;
grant execute on function public.grupos_buscar_ranking_temporada(uuid, integer)
  to authenticated;
grant execute on function public.grupos_buscar_historico_temporada(uuid, integer)
  to authenticated;

revoke all on function public.inscrever_participante(uuid, text, text)
  from public, anon, authenticated;
revoke all on function public.inscrever_convidado_com_posicao(uuid, text, text)
  from public, anon, authenticated;
revoke all on function public.admin_remover_participante(uuid, boolean)
  from public, anon, authenticated;
revoke all on function public.admin_buscar_posicoes_jogadores(uuid[])
  from public, anon, authenticated;
revoke all on function public.mensalista_definir_presenca(
  uuid, boolean, text, text
) from public, anon, authenticated;
revoke all on function public.buscar_ausencias_partida(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_salvar_estatisticas_partida(uuid, jsonb)
  from public, anon, authenticated;
revoke all on function public.buscar_estatisticas_partida(uuid)
  from public, anon, authenticated;
revoke all on function public.registrar_avaliacoes_jogadores(uuid, jsonb)
  from public, anon, authenticated;
revoke all on function public.buscar_ranking_temporada(integer)
  from public, anon, authenticated;
revoke all on function public.buscar_historico_temporada(integer)
  from public, anon, authenticated;
