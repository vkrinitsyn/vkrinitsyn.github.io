-- The product's example exports the history with
--
--   \d
--   select source_type, version, source, ok, checksum, times from sge.sql_history;
--
-- and diffs the external copy against the local one. This is that query with
-- `target` put first, because the target is the whole reason the copy can hold
-- more than one database's rows.
--
--   psql -f export.sql <database>

\d

select target, source_type, version, source, ok, checksum, times
  from sge.sql_history
 order by target, source_type, version;

\echo 'one row per target, which is {db_host}/{db_name} unless db_target says'
select target, count(*) as rows
  from sge.sql_history
 group by target
 order by target;
