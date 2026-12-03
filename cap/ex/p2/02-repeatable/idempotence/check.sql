-- 02-repeatable: what the two passes left behind.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, so no output
-- for this file is shown anywhere in this directory.
--
--   psql -f check.sql
--
-- Expected, after the two SAFE passes: one setting row at value 5, one audit
-- row naming DEMO-2, and one history row with source_type R, times 2 and ok
-- true.
--
-- Expected, after the two UNSAFE passes: one setting row still at value 3,
-- one audit row still naming DEMO-1, and one history row with source_type R,
-- times 2 and ok FALSE, with psql's words in msg. The second pass rolled
-- back; the row that records it did not.

\echo
\echo == the keyed table: one row, or a failed second pass ==
select name, value from rr_demo.setting order by name;

\echo
\echo == the unkeyed table: a repeat here is invisible except by counting ==
select note, count(*) as rows from rr_demo.audit group by note order by note;

\echo
\echo == the repeatable's one history row ==
select source_type, version, source, ok, times, size,
       left(coalesce(msg, ''), 60) as msg
  from public.sge_history
 where source_type = 'R'
 order by version, source;
