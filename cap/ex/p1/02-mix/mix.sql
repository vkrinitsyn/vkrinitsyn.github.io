-- 02-mix/mix.sql - the statement mix and the time mix, on your own system.
--
-- Illustrative: runs as printed on any PostgreSQL with pg_stat_statements, but
-- it was not run for the book, so no output is recorded here.
--
--   psql -f mix.sql
--
-- To measure a window that starts now rather than at the last restart:
--   select pg_stat_statements_reset();
-- then put load on the system, then run this.

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== 1. the mix: calls against time ==='

-- The chapter's query, unchanged. Classification by leading keyword is crude on
-- purpose: it is accurate enough to decide which tables are exposed to a
-- cluster's write cost, and no more precision is needed for that decision.
SELECT
  CASE
    WHEN query ~* '^\s*(select|with)'                 THEN 'read'
    WHEN query ~* '^\s*(insert|update|delete|merge)'  THEN 'write'
    ELSE 'other'
  END                                        AS kind,
  sum(calls)                                 AS calls,
  round(100.0 * sum(calls) / sum(sum(calls)) OVER (), 1) AS pct_calls,
  round(sum(total_exec_time)::numeric, 0)    AS ms_total,
  round(100.0 * sum(total_exec_time) / sum(sum(total_exec_time)) OVER (), 1)
                                             AS pct_time
FROM pg_stat_statements
GROUP BY 1
ORDER BY calls DESC;

\echo ''
\echo '=== 2. where the time actually goes, five statements per kind ==='

WITH k AS (
  SELECT CASE
           WHEN query ~* '^\s*(select|with)'                THEN 'read'
           WHEN query ~* '^\s*(insert|update|delete|merge)' THEN 'write'
           ELSE 'other'
         END AS kind,
         calls, total_exec_time, query
    FROM pg_stat_statements
), r AS (
  SELECT kind, calls, total_exec_time, query,
         row_number() OVER (PARTITION BY kind ORDER BY total_exec_time DESC) AS n
    FROM k
)
SELECT kind, calls,
       round(total_exec_time::numeric, 0) AS ms_total,
       round((total_exec_time / greatest(calls, 1))::numeric, 3) AS ms_per_call,
       left(regexp_replace(query, '\s+', ' ', 'g'), 70) AS statement
  FROM r
 WHERE n <= 5
 ORDER BY kind, total_exec_time DESC;

\echo ''
\echo '=== 3. the gap, in one line ==='

-- The lever arm: how much of the clock a change in write cost can move. A
-- system that is 80% reads by call and 95% writes by time has a fifth of its
-- statements holding most of its elapsed time.
WITH k AS (
  SELECT CASE
           WHEN query ~* '^\s*(insert|update|delete|merge)' THEN 'write'
           ELSE 'not-write'
         END AS kind,
         calls, total_exec_time
    FROM pg_stat_statements
)
SELECT round(100.0 * sum(calls) FILTER (WHERE kind = 'write')
             / greatest(sum(calls), 1), 1)                  AS write_pct_calls,
       round((100.0 * sum(total_exec_time) FILTER (WHERE kind = 'write')
             / greatest(sum(total_exec_time), 1))::numeric, 1) AS write_pct_time,
       round((100.0 * sum(total_exec_time) FILTER (WHERE kind = 'write')
             / greatest(sum(total_exec_time), 1)
             - 100.0 * sum(calls) FILTER (WHERE kind = 'write')
             / greatest(sum(calls), 1))::numeric, 1)         AS gap_points
  FROM k;
