create table if not exists public.grupo_convites (
  codigo uuid primary key default gen_random_uuid(),
  grupo_id uuid not null references public.grupos(id) on delete cascade,
  criado_por uuid not null references public.users(id),
  criado_em timestamptz not null default now(),
  usado_por uuid references public.users(id),
  usado_em timestamptz,
  check ((usado_por is null) = (usado_em is null))
);

alter table public.grupo_convites enable row level security;
revoke all on public.grupo_convites from public, anon, authenticated;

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
      or exists (
        select 1
        from auth.users as au
        where au.id = u.id
          and coalesce(au.email, '') ilike '%' || btrim(p_busca) || '%'
      )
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

create or replace function public.grupos_criar_convite(p_grupo_id uuid)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_codigo uuid;
begin
  if not public.grupo_usuario_e_administrador(p_grupo_id) then
    raise exception 'Apenas administradores deste grupo podem gerar convites.';
  end if;

  insert into public.grupo_convites (grupo_id, criado_por)
  values (p_grupo_id, auth.uid())
  returning codigo into v_codigo;

  return v_codigo;
end;
$$;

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
      and u.role = 'mensalista'
  ) then
    raise exception 'Somente mensalistas ativos podem entrar pelo convite.';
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
  on conflict (grupo_id, usuario_id) do update
  set mensalista = true;

  update public.grupo_convites
  set usado_por = auth.uid(),
      usado_em = now()
  where codigo = v_convite.codigo
    and usado_em is null;

  if not found then
    raise exception 'Este convite já foi utilizado.';
  end if;

  return query
  select g.id, g.nome
  from public.grupos as g
  where g.id = v_convite.grupo_id;
end;
$$;

revoke all on function public.grupos_criar_convite(uuid) from public, anon;
revoke all on function public.grupos_entrar_por_convite(uuid) from public, anon;
grant execute on function public.grupos_criar_convite(uuid) to authenticated;
grant execute on function public.grupos_entrar_por_convite(uuid) to authenticated;
