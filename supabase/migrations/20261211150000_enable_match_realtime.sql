do $$
declare
  v_table text;
begin
  if not exists (
    select 1
    from pg_publication
    where pubname = 'supabase_realtime'
  ) then
    raise exception 'A publicação supabase_realtime não foi encontrada.';
  end if;

  foreach v_table in array array['partidas', 'inscricoes', 'partida_gols']
  loop
    if to_regclass(format('public.%I', v_table)) is null then
      raise exception 'A tabela public.% não existe. Aplique as migrações anteriores primeiro.',
        v_table;
    end if;

    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = v_table
    ) then
      execute format(
        'alter publication supabase_realtime add table public.%I',
        v_table
      );
    end if;
  end loop;
end;
$$;
