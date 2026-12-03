-- 02-repeatable: one script, one row, `times` for the runs.
--
-- Run this against the database a migration left behind. NOT RUN for the
-- book - the authoring machine has no PostgreSQL - so no output for it is
-- shown anywhere in this directory.
--
--   psql -f times.sql
--
-- The shipped example sge/examples/sp/ already asks the first of these
-- questions in its own after.sql, which selects source_type, version,
-- source, ok, checksum and times for every row that is not the baseline.
-- This file asks it of the R rows alone, and asks three more.

\set hist_schema public
\set hist_table  sge_history

\echo
\echo == 1. every repeatable, and how many runs each row accounts for ==
\echo    One row per script for the life of a target. times starts at 1.
select target, version, source, ok, times, size, checksum
  from :"hist_schema".:"hist_table"
 where source_type = 'R'
 order by target, version, source;

\echo
\echo == 2. the same for the versioned types, for contrast ==
\echo    A P or a V here at times > 1 was retried after a failure, not
\echo    re-applied: the checksum comparison refuses a changed one.
select source_type, version, source, ok, times
  from :"hist_schema".:"hist_table"
 where source_type in ('P', 'V')
 order by source_type, version;

\echo
\echo == 3. the unversioned repeatables, which are 0.0.0 ==
\echo    Flyway's R__name.sql. Below every target, so never held back.
select version, source, times
  from :"hist_schema".:"hist_table"
 where source_type = 'R' and version in ('', '0', '0.0', '0.0.0')
 order by source;

\echo
\echo == 4. the versioned repeatables, which may use what their version added ==
\echo    sge/examples/etl/R1__view_ddl.sql is the worked case: a view over
\echo    columns the S file at the same version declares.
select version, source, times
  from :"hist_schema".:"hist_table"
 where source_type = 'R' and version not in ('', '0', '0.0', '0.0.0')
 order by version, source;

\echo
\echo == 5. the function itself, if this is the stored-procedure example ==
\echo    The code version should be readable out of the body. Whether it is
\echo    depends on the author, not on the tool.
select pg_get_functiondef(p.oid) as body
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where p.proname = 'test_sp';
