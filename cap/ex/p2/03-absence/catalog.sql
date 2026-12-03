-- 03-absence: the catalog, read the way the generator reads it, for the two
-- tables this example declares. Run it after each migrate.
--
-- The generator's own read is seven statements in one transaction, in this
-- order (schema_guard/src/loader.rs, load_info_schema): columns, primary keys,
-- indexes, foreign keys, triggers, grants, and the row-access registry where
-- the database has one. None of them is a per-table query - each reads the
-- whole database and is filtered afterwards. The queries below are narrowed to
-- one schema so that the output fits a page; what is narrowed is the WHERE,
-- not the stage.

\echo '-- 1. columns: name, type, default, nullability'
select table_name, ordinal_position, column_name, data_type,
       character_maximum_length as len, column_default, is_nullable
  from information_schema.columns
 where table_schema = 'test_schema'
 order by table_name, ordinal_position;

\echo '-- 2. primary keys'
select t.relname as table_name, c.conname, pg_get_constraintdef(c.oid)
  from pg_constraint c
  join pg_class t on t.oid = c.conrelid
  join pg_namespace n on n.oid = t.relnamespace
 where n.nspname = 'test_schema' and c.contype = 'p'
 order by 1;

\echo '-- 3. indexes'
select tablename, indexname, indexdef
  from pg_indexes
 where schemaname = 'test_schema'
 order by 1, 2;

\echo '-- 4. foreign keys'
select t.relname as table_name, c.conname, pg_get_constraintdef(c.oid)
  from pg_constraint c
  join pg_class t on t.oid = c.conrelid
  join pg_namespace n on n.oid = t.relnamespace
 where n.nspname = 'test_schema' and c.contype = 'f'
 order by 1;

\echo '-- 5. triggers'
select c.relname as table_name, tg.tgname
  from pg_trigger tg
  join pg_class c on c.oid = tg.tgrelid
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'test_schema' and not tg.tgisinternal
 order by 1, 2;

\echo '-- 6. grants'
select table_name, grantee, privilege_type
  from information_schema.table_privileges
 where table_schema = 'test_schema'
 order by 1, 2, 3;

\echo '-- 7. the row-access registry, where the database has one'
select to_regclass('labac.tables') is not null as registry_present;

\echo '-- and the column list a reader checks by eye'
\d test_schema.test_ref_table
