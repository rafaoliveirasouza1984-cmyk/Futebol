alter table public.users
  add column if not exists posicao text,
  add column if not exists clube_favorito text;

alter table public.users
  alter column role set default 'mensalista',
  alter column ativo set default true,
  enable row level security;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'users_posicao_check'
      and conrelid = 'public.users'::regclass
  ) then
    alter table public.users
      add constraint users_posicao_check
      check (
        posicao is null
        or posicao in ('goleiro', 'lateral', 'zagueiro', 'meia', 'atacante')
      );
  end if;
end;
$$;

revoke update on table public.users from authenticated;
revoke update (id, nome, telefone, role, ativo)
  on table public.users from authenticated;
grant update (posicao, clube_favorito, foto_url)
  on table public.users to authenticated;

grant select on table public.users to authenticated;
revoke insert on table public.users from authenticated;
revoke insert (role, ativo, foto_url, clube_favorito)
  on table public.users from authenticated;
grant insert (id, nome, telefone, posicao)
  on table public.users to authenticated;

drop policy if exists "Users can view own profile"
  on public.users;
create policy "Users can view own profile"
  on public.users
  for select
  to authenticated
  using (auth.uid() = id);

drop policy if exists "Users can create own profile"
  on public.users;
create policy "Users can create own profile"
  on public.users
  for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "Users can only create own profile"
  on public.users;
create policy "Users can only create own profile"
  on public.users
  as restrictive
  for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "Users can update own football profile"
  on public.users;
create policy "Users can update own football profile"
  on public.users
  for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "Users can only update own football profile"
  on public.users;
create policy "Users can only update own football profile"
  on public.users
  as restrictive
  for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

insert into storage.buckets (id, name, public)
values ('profile-photos', 'profile-photos', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can view profile photos"
  on storage.objects;
create policy "Anyone can view profile photos"
  on storage.objects
  for select
  to public
  using (bucket_id = 'profile-photos');

drop policy if exists "Users can upload own profile photos"
  on storage.objects;
create policy "Users can upload own profile photos"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can update own profile photos"
  on storage.objects;
create policy "Users can update own profile photos"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can delete own profile photos"
  on storage.objects;
create policy "Users can delete own profile photos"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
