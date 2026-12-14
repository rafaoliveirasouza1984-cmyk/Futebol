alter table public.avaliacoes_jogadores
  add column if not exists bola_murcha boolean not null default false,
  add column if not exists xerifao boolean not null default false;

create unique index if not exists avaliacoes_um_voto_bola_murcha_idx
  on public.avaliacoes_jogadores (partida_id, avaliador_usuario_id)
  where bola_murcha;

create unique index if not exists avaliacoes_um_voto_xerifao_idx
  on public.avaliacoes_jogadores (partida_id, avaliador_usuario_id)
  where xerifao;

create or replace function public.grupos_buscar_opcoes_votacao_partida(
  p_grupo_id uuid,
  p_partida_id uuid
)
returns table (
  inscricao_id uuid,
  posicao text,
  bola_murcha boolean,
  xerifao boolean
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1
      from public.partidas as p
      where p.id = p_partida_id
        and p.grupo_id = p_grupo_id
        and p.status = 'finalizada'
    )
  then
    raise exception 'Você não tem acesso à votação desta partida.';
  end if;

  return query
  select
    i.id,
    coalesce(i.posicao, u.posicao),
    coalesce(a.bola_murcha, false),
    coalesce(a.xerifao, false)
  from public.partida_estatisticas as s
  join public.inscricoes as i on i.id = s.inscricao_id
  left join public.users as u on u.id = i.usuario_id
  left join public.avaliacoes_jogadores as a
    on a.partida_id = p_partida_id
    and a.avaliador_usuario_id = auth.uid()
    and a.avaliado_inscricao_id = i.id
  where s.partida_id = p_partida_id
    and s.participou
  order by i.nome_participante;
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
  v_votos_bola_murcha integer;
  v_votos_xerifao integer;
begin
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1
      from public.partidas as p
      where p.id = p_partida_id
        and p.grupo_id = p_grupo_id
        and p.status = 'finalizada'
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
    from jsonb_to_recordset(p_avaliacoes) as e(
      inscricao_id uuid,
      nota integer,
      bola_murcha boolean,
      xerifao boolean
    )
    where e.inscricao_id is null
      or e.nota is null
      or e.nota < 1
      or e.nota > 10
  ) or (
    select count(distinct e.inscricao_id)
    from jsonb_to_recordset(p_avaliacoes) as e(
      inscricao_id uuid,
      nota integer,
      bola_murcha boolean,
      xerifao boolean
    )
  ) <> jsonb_array_length(p_avaliacoes) then
    raise exception 'Uma ou mais notas são inválidas.';
  end if;

  select
    count(*) filter (where coalesce(e.bola_murcha, false)),
    count(*) filter (where coalesce(e.xerifao, false))
  into v_votos_bola_murcha, v_votos_xerifao
  from jsonb_to_recordset(p_avaliacoes) as e(
    inscricao_id uuid,
    nota integer,
    bola_murcha boolean,
    xerifao boolean
  );

  if v_votos_bola_murcha > 1 or v_votos_xerifao > 1 then
    raise exception 'Escolha no máximo um jogador para cada categoria.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_avaliacoes) as e(
      inscricao_id uuid,
      nota integer,
      bola_murcha boolean,
      xerifao boolean
    )
    left join public.partida_estatisticas as s
      on s.inscricao_id = e.inscricao_id
      and s.partida_id = p_partida_id
      and s.participou
    left join public.inscricoes as i on i.id = s.inscricao_id
    where s.inscricao_id is null
      or i.usuario_id = auth.uid()
  ) then
    raise exception
      'Avaliações devem ser feitas somente aos demais participantes presentes.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_avaliacoes) as e(
      inscricao_id uuid,
      nota integer,
      bola_murcha boolean,
      xerifao boolean
    )
    join public.inscricoes as i on i.id = e.inscricao_id
    left join public.users as u on u.id = i.usuario_id
    where coalesce(e.xerifao, false)
      and coalesce(i.posicao, u.posicao) is distinct from 'zagueiro'
  ) then
    raise exception 'Xerifão só pode ser escolhido entre os zagueiros.';
  end if;

  delete from public.avaliacoes_jogadores
  where partida_id = p_partida_id
    and avaliador_usuario_id = auth.uid();

  insert into public.avaliacoes_jogadores (
    partida_id,
    avaliador_usuario_id,
    avaliado_inscricao_id,
    nota,
    bola_murcha,
    xerifao
  )
  select
    p_partida_id,
    auth.uid(),
    e.inscricao_id,
    e.nota,
    coalesce(e.bola_murcha, false),
    coalesce(e.xerifao, false)
  from jsonb_to_recordset(p_avaliacoes) as e(
    inscricao_id uuid,
    nota integer,
    bola_murcha boolean,
    xerifao boolean
  );
end;
$$;

create or replace function public.grupos_buscar_destaques_partida(
  p_grupo_id uuid,
  p_partida_id uuid
)
returns table (
  categoria text,
  inscricao_id uuid,
  nome_participante text,
  valor numeric
)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if not public.grupo_usuario_tem_acesso(p_grupo_id)
    or not exists (
      select 1
      from public.partidas as p
      where p.id = p_partida_id
        and p.grupo_id = p_grupo_id
        and p.status = 'finalizada'
    )
  then
    raise exception 'Você não tem acesso aos destaques desta partida.';
  end if;

  return query
  with notas as (
    select
      a.avaliado_inscricao_id as inscricao_id,
      avg(a.nota)::numeric as media
    from public.avaliacoes_jogadores as a
    where a.partida_id = p_partida_id
    group by a.avaliado_inscricao_id
  ),
  media_rank as (
    select
      n.inscricao_id,
      n.media,
      rank() over (order by n.media desc) as posicao_craque,
      rank() over (order by n.media asc) as posicao_pereba
    from notas as n
  ),
  gols as (
    select s.inscricao_id, sum(s.gols)::numeric as total
    from public.partida_estatisticas as s
    where s.partida_id = p_partida_id
      and s.participou
    group by s.inscricao_id
    having sum(s.gols) > 0
  ),
  gols_rank as (
    select
      g.inscricao_id,
      g.total,
      rank() over (order by g.total desc) as posicao
    from gols as g
  ),
  assistencias as (
    select s.inscricao_id, sum(s.assistencias)::numeric as total
    from public.partida_estatisticas as s
    where s.partida_id = p_partida_id
      and s.participou
    group by s.inscricao_id
    having sum(s.assistencias) > 0
  ),
  assistencias_rank as (
    select
      a.inscricao_id,
      a.total,
      rank() over (order by a.total desc) as posicao
    from assistencias as a
  ),
  votos_bola_murcha as (
    select a.avaliado_inscricao_id as inscricao_id, count(*)::numeric as total
    from public.avaliacoes_jogadores as a
    where a.partida_id = p_partida_id
      and a.bola_murcha
    group by a.avaliado_inscricao_id
  ),
  bola_murcha_rank as (
    select
      v.inscricao_id,
      v.total,
      rank() over (order by v.total desc) as posicao
    from votos_bola_murcha as v
  ),
  votos_xerifao as (
    select a.avaliado_inscricao_id as inscricao_id, count(*)::numeric as total
    from public.avaliacoes_jogadores as a
    where a.partida_id = p_partida_id
      and a.xerifao
    group by a.avaliado_inscricao_id
  ),
  xerifao_rank as (
    select
      v.inscricao_id,
      v.total,
      rank() over (order by v.total desc) as posicao
    from votos_xerifao as v
  ),
  premiados as (
    select 'craque'::text as categoria, r.inscricao_id, r.media as valor
    from media_rank as r
    where r.posicao_craque = 1
    union all
    select 'pereba', r.inscricao_id, r.media
    from media_rank as r
    where r.posicao_pereba = 1
    union all
    select 'artilheiro', r.inscricao_id, r.total
    from gols_rank as r
    where r.posicao = 1
    union all
    select 'garcom', r.inscricao_id, r.total
    from assistencias_rank as r
    where r.posicao = 1
    union all
    select 'bola_murcha', r.inscricao_id, r.total
    from bola_murcha_rank as r
    where r.posicao = 1
    union all
    select 'xerifao', r.inscricao_id, r.total
    from xerifao_rank as r
    where r.posicao = 1
  )
  select
    p.categoria,
    p.inscricao_id,
    i.nome_participante,
    p.valor
  from premiados as p
  join public.inscricoes as i on i.id = p.inscricao_id
  where i.partida_id = p_partida_id
  order by
    case p.categoria
      when 'craque' then 1
      when 'pereba' then 2
      when 'artilheiro' then 3
      when 'garcom' then 4
      when 'bola_murcha' then 5
      when 'xerifao' then 6
    end,
    i.nome_participante;
end;
$$;

revoke all on function public.grupos_buscar_opcoes_votacao_partida(
  uuid, uuid
) from public, anon;
revoke all on function public.grupos_buscar_destaques_partida(
  uuid, uuid
) from public, anon;
grant execute on function public.grupos_buscar_opcoes_votacao_partida(
  uuid, uuid
) to authenticated;
grant execute on function public.grupos_buscar_destaques_partida(
  uuid, uuid
) to authenticated;
