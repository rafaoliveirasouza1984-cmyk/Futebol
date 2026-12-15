create table if not exists public.user_push_tokens (
  token text primary key check (char_length(token) between 1 and 4096),
  usuario_id uuid not null references public.users(id) on delete cascade,
  plataforma text not null check (plataforma in ('android', 'ios')),
  atualizado_em timestamptz not null default now()
);

create index if not exists user_push_tokens_usuario_idx
  on public.user_push_tokens (usuario_id);

alter table public.user_push_tokens enable row level security;
revoke all on public.user_push_tokens from public, anon, authenticated;
grant select, insert, update, delete
  on public.user_push_tokens to authenticated;

drop policy if exists "Users manage their own push tokens"
  on public.user_push_tokens;
create policy "Users manage their own push tokens"
  on public.user_push_tokens
  for all
  to authenticated
  using (auth.uid() = usuario_id)
  with check (auth.uid() = usuario_id);

create or replace function public.grupos_buscar_fotos_partida(
  p_partida_id uuid,
  p_usuario_ids uuid[]
)
returns table (usuario_id uuid, foto_url text)
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_grupo_id uuid;
begin
  select p.grupo_id into v_grupo_id
  from public.partidas as p
  where p.id = p_partida_id;

  if v_grupo_id is null then
    raise exception 'Partida não encontrada.';
  end if;

  if not public.grupo_usuario_e_mensalista(v_grupo_id) then
    raise exception 'Você não participa deste grupo.';
  end if;

  return query
  select u.id, u.foto_url
  from public.users as u
  join public.grupo_membros as gm on gm.usuario_id = u.id
  where gm.grupo_id = v_grupo_id
    and (gm.mensalista or gm.administrador)
    and u.ativo = true
    and u.id = any(p_usuario_ids);
end;
$$;

revoke all on function public.grupos_buscar_fotos_partida(uuid, uuid[])
  from public, anon;
grant execute on function public.grupos_buscar_fotos_partida(uuid, uuid[])
  to authenticated;
