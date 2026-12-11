alter table public.inscricoes
  add column if not exists posicao text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'inscricoes_posicao_check'
      and conrelid = 'public.inscricoes'::regclass
  ) then
    alter table public.inscricoes
      add constraint inscricoes_posicao_check
      check (
        posicao is null
        or posicao in ('goleiro', 'lateral', 'zagueiro', 'meia', 'atacante')
      );
  end if;
end;
$$;

create or replace function public.inscrever_convidado_com_posicao(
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
  if auth.uid() is null then
    raise exception 'É necessário entrar para adicionar um convidado.';
  end if;

  if p_posicao is null
    or p_posicao not in ('goleiro', 'lateral', 'zagueiro', 'meia', 'atacante')
  then
    raise exception 'Selecione a posição do convidado.';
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

revoke all on function public.inscrever_convidado_com_posicao(uuid, text, text)
  from public, anon;
grant execute on function public.inscrever_convidado_com_posicao(uuid, text, text)
  to authenticated;

create or replace function public.admin_buscar_posicoes_jogadores(
  p_usuario_ids uuid[]
)
returns table (id uuid, posicao text)
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null or not exists (
    select 1
    from public.users as admin_user
    where admin_user.id = auth.uid()
      and admin_user.role = 'admin'
      and admin_user.ativo = true
  ) then
    raise exception 'Apenas administradores podem consultar posições dos jogadores.';
  end if;

  return query
  select player.id, player.posicao
  from public.users as player
  where player.id = any(p_usuario_ids);
end;
$$;

revoke all on function public.admin_buscar_posicoes_jogadores(uuid[])
  from public, anon;
grant execute on function public.admin_buscar_posicoes_jogadores(uuid[])
  to authenticated;
