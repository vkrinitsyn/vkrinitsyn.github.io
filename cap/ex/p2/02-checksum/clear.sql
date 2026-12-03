-- 02-checksum: clear a recorded checksum. The only lever an operator has.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, so no output
-- for this file is shown anywhere in this directory.
--
--   psql -v type=R -v version=1.0 -f clear.sql
--
-- An empty recorded value differs from any computed one, so the next run
-- takes the same branch as a changed file - which is why this is the same row
-- of the decision table as "checksum differs", and why it points different
-- ways for different types:
--
--   on an R   the script re-runs. That is what the move is for.
--   on a P
--   or a V    the migration fails, with the check on. With --checksum=no it
--             is passed over instead, which is the trap: the flag does not
--             mean apply my changed script, it means do not look.
--
-- The author's own use is a rollback-like move: to put a function back to an
-- earlier version, put the earlier text in the file, clear the recorded
-- checksum for its row, and deploy again.
--
-- There is no lever at all for a schema file. The S path never reads the
-- recorded checksum, so clearing it changes nothing - see the README.

\set hist_schema public
\set hist_table  sge_history
\set target      ''

\if :{?type}
\else
  \echo 'usage: psql -v type=R -v version=1.0 [-v target=label] -f clear.sql'
  \quit
\endif

\echo
\echo == before ==
select id, target, source_type, version, source, checksum, times, ok
  from :"hist_schema".:"hist_table"
 where target = :'target'
   and source_type = :'type'
   and version = :'version';

update :"hist_schema".:"hist_table"
   set checksum = ''
 where target = :'target'
   and source_type = :'type'
   and version = :'version';

\echo
\echo == after: checksum empty, and nothing else touched ==
\echo    times is NOT incremented here. Only a run does that, so a cleared
\echo    row that is then re-deployed reaches times + 1 and not times + 2.
select id, target, source_type, version, source, checksum, times, ok
  from :"hist_schema".:"hist_table"
 where target = :'target'
   and source_type = :'type'
   and version = :'version';
