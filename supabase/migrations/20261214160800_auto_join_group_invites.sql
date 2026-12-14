create or replace function public.grupos_entrar_por_convite(p_codigo uuid)
returns table (grupo_id uuid, nome text)
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_convite public.grupo_convites%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Entre na sua conta para usar um convite.';
  end if;

  if not exists (
    select 1
    from public.users as u
    where u.id = auth.uid()
      and u.ativo = true
      and u.role in ('mensalista', 'admin')
  ) then
    raise exception
      'Somente mensalistas ou administradores ativos podem entrar pelo convite.';
  end if;

  select * into v_convite
  from public.grupo_convites
  where codigo = p_codigo
    and usado_em is null
  for update;

  if not found then
    raise exception 'Este convite é inválido ou já foi utilizado.';
  end if;

  if exists (
    select 1
    from public.grupo_membros as gm
    where gm.grupo_id = v_convite.grupo_id
      and gm.usuario_id = auth.uid()
      and gm.mensalista
  ) then
    raise exception 'Você já participa deste grupo.';
  end if;

  insert into public.grupo_membros (
    grupo_id, usuario_id, mensalista, administrador
  )
  values (v_convite.grupo_id, auth.uid(), true, false)
  on conflict on constraint grupo_membros_pkey do update
  set mensalista = true;

  update public.grupo_convites
  set usado_por = auth.uid(),
      usado_em = now()
  where codigo = v_convite.codigo
    and usado_em is null;

  if not found then
    raise exception 'Este convite já foi utilizado.';
  end if;

  update auth.users
  set raw_user_meta_data =
    coalesce(raw_user_meta_data, '{}'::jsonb) - 'pending_invite_code'
  where id = auth.uid();

  return query
  select g.id, g.nome
  from public.grupos as g
  where g.id = v_convite.grupo_id;
end;
$$;

revoke all on function public.grupos_entrar_por_convite(uuid)
  from public, anon;
grant execute on function public.grupos_entrar_por_convite(uuid)
  to authenticated;
