-- 06-prepared/cleanup.sql - leave nothing prepared behind.
--
-- A forgotten prepared transaction holds its locks forever and blocks vacuum.
-- This example refuses to leave one.
\set ON_ERROR_STOP on

select gid, prepared, owner from pg_prepared_xacts order by prepared;

do $$
declare g text;
begin
  for g in select gid from pg_prepared_xacts where gid like 'demo-gid-%' loop
    execute format('rollback prepared %L', g);
    raise notice 'rolled back %', g;
  end loop;
end $$;

select count(*) as still_prepared from pg_prepared_xacts;
