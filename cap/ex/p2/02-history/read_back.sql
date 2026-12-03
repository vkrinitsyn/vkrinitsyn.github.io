-- 02-history: the table read back, against a real database.
--
-- Run this on the database that holds sge_history, after any migration.
-- It is NOT run for the book: the authoring machine has no PostgreSQL, so no
-- output for it is shown anywhere in this directory.
--
--   psql -f read_back.sql
--
-- Three things to read, in this order:
--
--   1. the seventeen columns, as the declaration compiled into the binary
--      spells them (sge/src/hl_table.yaml)
--   2. the rows, one per target, type and version
--   3. the key itself: any duplicate of the triple would be a bug, and the
--      last query is there to return nothing
--
-- `--table=` and `--schema=` move the table, so change the two \set lines
-- below if the migration used them. sge/examples/tag/test.cfg is the shipped
-- instance that does: `table=sql_history`, `schema=sge`.

\set hist_schema public
\set hist_table  sge_history

\echo
\echo == 1. the columns, in the order the declaration lists them ==
select ordinal_position as pos, column_name, data_type, is_nullable,
       column_default
  from information_schema.columns
 where table_schema = :'hist_schema'
   and table_name   = :'hist_table'
 order by ordinal_position;

\echo
\echo == 2. the rows: one per target, type and version ==
select target, source_type, version, source, ok, times, took_sec, size,
       catalog, script_tag, executed_by, executed_on
  from :"hist_schema".:"hist_table"
 order by target, source_type, version, source;

\echo
\echo == 3. times, and what it counts: anything above 1 ran more than once ==
select target, source_type, version, source, times, checksum
  from :"hist_schema".:"hist_table"
 where times > 1
 order by times desc, target, version;

\echo
\echo == 4. the baseline row, which is the lock ==
\echo    one row per target, no checksum. No row here is no lock.
select target, source_type, version, source, checksum, created_on
  from :"hist_schema".:"hist_table"
 where source = 'baseline';

\echo
\echo == 5. the already-deployed set a run reads back ==
\echo    source_type||version, for one target. Pass the label as :target.
\set target ''
select source_type || version as key, source, checksum
  from :"hist_schema".:"hist_table"
 where target = :'target'
   and ok
   and coalesce(msg, '') not like 'yt:%'
 order by key;

\echo
\echo == 6. the key, asserted: this must return no rows ==
select target, source_type, version, count(*)
  from :"hist_schema".:"hist_table"
 where source_type <> 'D'
 group by target, source_type, version
having count(*) > 1;

\echo
\echo == 7. a D row is keyed by source alone, so this groups by source ==
select source, count(*) as rows, min(target) as target, max(times) as times
  from :"hist_schema".:"hist_table"
 where source_type = 'D'
 group by source
 order by source;

\echo
\echo == 8. the rows a cluster roll wrote, which a migration does not read ==
\echo    msg beginning 'yt:' is excluded from query 5 above.
select target, source_type, version, source, ok, left(msg, 40) as msg
  from :"hist_schema".:"hist_table"
 where coalesce(msg, '') like 'yt:%'
 order by id;
