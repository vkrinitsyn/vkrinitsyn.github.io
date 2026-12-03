-- An A-type script: run after the migrations are done, not tracked in the
-- history table, and a failure here does not fail the migration. The name is
-- one of two special ones - after.sql, run at the end of everything, and
-- after_each.sql, run after all the scripts of one version.
--
-- This is the baseline example's own after.sql widened by three columns, so the
-- row this reads back can be told apart from a script's row.
\d sge.sql_history

\echo 'the history, oldest first: the baseline row has no checksum'
select id, target, source_type, version, source, ok, checksum, times
  from sge.sql_history
 order by id;
