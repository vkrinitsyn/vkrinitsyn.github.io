-- 05-what-the-record-says/record.sql - the three questions a reviewer of a
-- mixed schema asks, each as the query that tries to answer it.
--
-- Run it against the database the shipped example left behind:
--   cd sge && ./test.sh sql-and-yaml psql
-- then, at the psql prompt: \i record.sql
--
-- Nothing here was run for the book, so no result appears in this directory.
-- The two committed expectation files beside this one are copies of the
-- example's own, which CI diffs a real run against; they are not output of a
-- run made here.

\echo '-- 1. WHICH HALF MADE THIS COLUMN? The record does not say.'
\echo '--    extra came from V1_0__table.sql; the other four were declared.'
\echo '--    Nothing in this result distinguishes them.'
select column_name, data_type, character_maximum_length,
       is_nullable, column_default
  from information_schema.columns
 where table_schema = 'test_schema' and table_name = 'test_table'
 order by ordinal_position;

\echo '-- 2. The history, which is the other record. One row per script, and'
\echo '--    no column for what a script contained.'
select id, source_type, version, source, checksum, ok, times, size, took_sec
  from public.sge_history
 order by id;

\echo '-- 3. WHICH VERSION OF THIS BODY IS INSTALLED? Only the body knows.'
\echo '--    The P script created it and no history row describes it. In the'
\echo '--    shipped stored-procedure example the body carries a hint asking'
\echo '--    for a ticket number and a version, and this is why.'
select pg_get_functiondef('public.set_updated_at()'::regprocedure);

\echo '-- 4. What the trigger is, which the snapshot does not keep at all.'
select t.tgname, c.relname, pg_get_triggerdef(t.oid)
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'test_schema' and not t.tgisinternal;

\echo '-- 5. The table comment, which the pg_dump expectation cannot keep:'
\echo '--    test.sh filters COMMENT ON out of the dump. Compare it with the'
\echo '--    description in S2_0__schema.yaml.'
select c.relname, obj_description(c.oid, 'pg_class')
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'test_schema' and c.relkind = 'r';

\echo '-- 6. The unique constraint, which the snapshot keeps as an index and'
\echo '--    the dump keeps as a constraint. Both are here; the sql: UNIQUE'
\echo '--    suffix that produced it is in neither.'
select conname, contype, pg_get_constraintdef(oid)
  from pg_constraint
 where connamespace = 'test_schema'::regnamespace
 order by conname;
