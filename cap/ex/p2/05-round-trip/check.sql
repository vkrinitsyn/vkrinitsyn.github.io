-- 05-round-trip/check.sql - the two questions, one query each.
--
-- Run it after every migration in run.sh. Nothing here was run for the book,
-- so no result of it appears in this directory.

\echo '-- 1. hazard one: is the constraint there? is_nullable NO means it is.'
select table_name, column_name, is_nullable, column_default
  from information_schema.columns
 where table_schema = 'rt' and column_name = 'email';

\echo '-- 2. the same thing read as the catalogue holds it, in case a view'
\echo '--    flatters it: attnotnull is the fact.'
select c.relname, a.attname, a.attnotnull
  from pg_attribute a
  join pg_class c on c.oid = a.attrelid
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'rt' and a.attname = 'email' and a.attnum > 0;

\echo '-- 3. hazard two: which tables exist, and how many rows each holds.'
\echo '--    A recreated table is an EMPTY table, which is the part that does'
\echo '--    not look like an error.'
select table_name,
       (xpath('/row/c/text()',
              query_to_xml(format('select count(*) as c from rt.%I', table_name),
                           false, true, '')))[1]::text::int as rows
  from information_schema.tables
 where table_schema = 'rt'
 order by table_name;

\echo '-- 4. the record of both: every row, and nothing in it is wrong.'
select id, source_type, version, source, ok, times
  from sge_history
 order by id;
