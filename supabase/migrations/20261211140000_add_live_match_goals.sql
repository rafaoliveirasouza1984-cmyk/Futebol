create table if not exists public.partida_gols (
  id uuid primary key default gen_random_uuid(),
  partida_id uuid not null references public.partidas(id) on delete cascade,
  autor_inscricao_id uuid not null references public.inscricoes(id),
  assistente_inscricao_id uuid references public.inscricoes(id),
  marcado_por uuid not null references public.users(id),
  criado_em timestamptz not null default now(),
  check (
    assistente_inscricao_id is null
    or assistente_inscricao_id <> autor_inscricao_id
  )
);

create index if not exists partida_gols_partida_criado_idx
  on public.partida_gols (partida_id, criado_em desc);

alter table public.partida_gols enable row level security;
revoke all on public.partida_gols from public, anon, authenticated;
grant select on public.partida_gols to authenticated;

drop policy if exists "Group members can view live goals"
  on public.partida_gols;
create policy "Group members can view live goals"
  on public.partida_gols
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = partida_gols.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );
drop policy if exists "Group membership restricts live goal reads"
  on public.partida_gols;
create policy "Group membership restricts live goal reads"
  on public.partida_gols
  as restrictive
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.partidas as p
      where p.id = partida_gols.partida_id
        and public.grupo_usuario_tem_acesso(p.grupo_id)
    )
  );

create or replace function public.grupos_registrar_gol(
  p_grupo_id uuid,
  p_partida_id uuid,
  p_autor_inscricao_id uuid,
  p_assistente_inscricao_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_goal_id uuid;
  v_partida public.partidas%rowtype;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem registrar gols.';
  end if;

  select * into v_partida
  from public.partidas
  where id = p_partida_id
    and grupo_id = p_grupo_id
  for update;
  if not found or v_partida.status = 'finalizada' then
    raise exception 'A partida não existe neste grupo ou já foi finalizada.';
  end if;

  if not exists (
    select 1
    from public.inscricoes
    where id = p_autor_inscricao_id
      and partida_id = p_partida_id
      and status_lista = 'confirmado'
  ) then
    raise exception 'O autor do gol não está confirmado nesta partida.';
  end if;

  if p_assistente_inscricao_id is not null and (
    p_assistente_inscricao_id = p_autor_inscricao_id
    or not exists (
      select 1
      from public.inscricoes
      where id = p_assistente_inscricao_id
        and partida_id = p_partida_id
        and status_lista = 'confirmado'
    )
  ) then
    raise exception 'A assistência deve ser de outro jogador confirmado.';
  end if;

  insert into public.partida_gols (
    partida_id, autor_inscricao_id, assistente_inscricao_id, marcado_por
  )
  values (
    p_partida_id, p_autor_inscricao_id, p_assistente_inscricao_id, auth.uid()
  )
  returning id into v_goal_id;

  return v_goal_id;
end;
$$;

create or replace function public.grupos_remover_gol(
  p_grupo_id uuid,
  p_partida_id uuid,
  p_gol_id uuid
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_partida public.partidas%rowtype;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem corrigir gols.';
  end if;

  select * into v_partida
  from public.partidas
  where id = p_partida_id
    and grupo_id = p_grupo_id
  for update;
  if not found or v_partida.status = 'finalizada' then
    raise exception 'A partida não existe neste grupo ou já foi finalizada.';
  end if;

  delete from public.partida_gols
  where id = p_gol_id
    and partida_id = p_partida_id;

  if not found then
    raise exception 'O gol não foi encontrado nesta partida.';
  end if;
end;
$$;

do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'partida_gols'
  ) then
    alter publication supabase_realtime add table public.partida_gols;
  end if;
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
  v_tem_eventos boolean;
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

  select exists (
    select 1 from public.partida_gols
    where partida_id = p_partida_id
  ) into v_tem_eventos;

  delete from public.partida_estatisticas
  where partida_id = p_partida_id;
  delete from public.avaliacoes_jogadores
  where partida_id = p_partida_id;

  insert into public.partida_estatisticas (
    partida_id, inscricao_id, participou, gols, assistencias, atualizado_por
  )
  select
    p_partida_id,
    e.inscricao_id,
    e.participou or exists (
      select 1
      from public.partida_gols as g
      where g.partida_id = p_partida_id
        and (
          g.autor_inscricao_id = e.inscricao_id
          or g.assistente_inscricao_id = e.inscricao_id
        )
    ),
    case when v_tem_eventos then (
      select count(*)::integer
      from public.partida_gols as g
      where g.partida_id = p_partida_id
        and g.autor_inscricao_id = e.inscricao_id
    ) else e.gols end,
    case when v_tem_eventos then (
      select count(*)::integer
      from public.partida_gols as g
      where g.partida_id = p_partida_id
        and g.assistente_inscricao_id = e.inscricao_id
    ) else e.assistencias end,
    auth.uid()
  from jsonb_to_recordset(p_estatisticas) as e(
    inscricao_id uuid, participou boolean, gols integer, assistencias integer
  );
end;
$$;

drop function public.grupos_buscar_estatisticas_partida(uuid, uuid);

create function public.grupos_buscar_estatisticas_partida(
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
  minha_nota integer,
  tem_eventos boolean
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
    coalesce(s.participou, false) or exists (
      select 1 from public.partida_gols as g
      where g.partida_id = p_partida_id
        and (
          g.autor_inscricao_id = i.id
          or g.assistente_inscricao_id = i.id
        )
    ),
    case when exists (
      select 1 from public.partida_gols as g
      where g.partida_id = p_partida_id
    ) then (
      select count(*)::integer
      from public.partida_gols as g
      where g.partida_id = p_partida_id
        and g.autor_inscricao_id = i.id
    ) else coalesce(s.gols, 0) end,
    case when exists (
      select 1 from public.partida_gols as g
      where g.partida_id = p_partida_id
    ) then (
      select count(*)::integer
      from public.partida_gols as g
      where g.partida_id = p_partida_id
        and g.assistente_inscricao_id = i.id
    ) else coalesce(s.assistencias, 0) end,
    r.nota_media,
    mine.nota::integer,
    exists (
      select 1 from public.partida_gols as g
      where g.partida_id = p_partida_id
    )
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

revoke all on function public.grupos_registrar_gol(uuid, uuid, uuid, uuid)
  from public, anon;
revoke all on function public.grupos_remover_gol(uuid, uuid, uuid)
  from public, anon;
revoke all on function public.grupos_buscar_estatisticas_partida(uuid, uuid)
  from public, anon;
grant execute on function public.grupos_registrar_gol(uuid, uuid, uuid, uuid)
  to authenticated;
grant execute on function public.grupos_remover_gol(uuid, uuid, uuid)
  to authenticated;
grant execute on function public.grupos_buscar_estatisticas_partida(uuid, uuid)
  to authenticated;
