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
        and u.role in ('mensalista', 'admin')
        and gm.grupo_id = p_grupo_id
        and (gm.mensalista or gm.administrador)
    );
$$;

create or replace function public.grupos_criar(p_nome text)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_grupo_id uuid;
begin
  if auth.uid() is null or not exists (
    select 1
    from public.users as u
    where u.id = auth.uid()
      and u.ativo = true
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

  insert into public.grupos (nome, criado_por)
  values (btrim(p_nome), auth.uid())
  returning id into v_grupo_id;

  insert into public.grupo_membros (
    grupo_id, usuario_id, mensalista, administrador
  )
  values (v_grupo_id, auth.uid(), true, true);

  return v_grupo_id;
end;
$$;

update public.grupo_membros
set mensalista = true
where administrador = true
  and not mensalista;
