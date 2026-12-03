-- 02-checksum: where the database is, after one step of decision.sh.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, so no output
-- for this file is shown anywhere in this directory.
--
--   psql -f state.sql
--
-- Three questions, and the third is the one that matters: a run that reported
-- success has not necessarily applied anything.

\echo
\echo -- the history rows for version 1.0 --
select source_type, source, ok, times, checksum,
       executed_by, left(coalesce(msg, ''), 40) as msg
  from public.sge_history
 where version = '1.0'
 order by case source_type when 'P' then 1 when 'S' then 2
                           when 'V' then 3 when 'R' then 4 else 5 end;

\echo
\echo -- which script bodies actually ran --
\echo    the marker table gains a row only when a V body ran;
\echo    the view's body column follows whichever R body ran last;
\echo    p_body() returns whichever P body ran last.
select who from cs_demo.marker order by id;

select distinct body from cs_demo.vw_marker;

select cs_demo.p_body() as p_body;
