-- 04-classes/classes.sql - the two populations, side by side.
--
-- Illustrative: runs as printed on any PostgreSQL where this role may read
-- other sessions' rows in pg_stat_activity. Not run for the book.
--
--   psql -f classes.sql
--   psql -v secs=60 -f classes.sql     -- what counts as "long"

\set ON_ERROR_STOP on
\pset null '-'
\if :{?secs} \else \set secs 10 \endif

\echo '=== 1. open transactions by age ==='
-- A healthy system is bimodal: milliseconds, then minutes, with a gap. A
-- continuum means the two classes share a path.

SELECT CASE
         WHEN age < interval '10 ms'  THEN 'a. under 10 ms'
         WHEN age < interval '100 ms' THEN 'b. 10-100 ms'
         WHEN age < interval '1 s'    THEN 'c. 0.1-1 s'
         WHEN age < interval '10 s'   THEN 'd. 1-10 s'
         WHEN age < interval '5 min'  THEN 'e. 10 s - 5 min'
         ELSE                              'f. over 5 min'
       END AS bucket,
       count(*) AS sessions,
       max(age) AS oldest
  FROM (SELECT now() - xact_start AS age
          FROM pg_stat_activity
         WHERE xact_start IS NOT NULL
           AND pid <> pg_backend_pid()) t
 GROUP BY 1
 ORDER BY 1;

\echo ''
\echo '=== 2. the same transactions by the path they came in on ==='
-- The breach the chapter names: a long transaction arriving on the SAME
-- application_name, role and host as the short ones. The database cannot
-- separate them; only the application can.

SELECT coalesce(application_name, '(none)') AS came_in_as,
       usename AS role,
       coalesce(host(client_addr)::text, 'local') AS from_host,
       count(*) AS sessions,
       count(*) FILTER (
           WHERE now() - xact_start > (:'secs' || ' seconds')::interval
       ) AS long_ones,
       max(now() - xact_start) AS oldest
  FROM pg_stat_activity
 WHERE xact_start IS NOT NULL
   AND pid <> pg_backend_pid()
 GROUP BY 1, 2, 3
 ORDER BY long_ones DESC, sessions DESC;

\echo ''
\echo '=== 3. what the long ones are holding ==='
-- A reporting transaction that holds nothing is a different problem from one
-- that pins the oldest snapshot and stops vacuum. The second makes the short
-- path slower in a way the short path's own metrics will never show.

SELECT a.pid,
       coalesce(a.application_name, '(none)') AS came_in_as,
       now() - a.xact_start                   AS age,
       a.state,
       a.backend_xmin                         AS holds_snapshot,
       (SELECT count(*) FROM pg_locks l
         WHERE l.pid = a.pid AND l.granted)    AS locks_held,
       (SELECT count(*) FROM pg_locks l
         WHERE l.pid = a.pid AND NOT l.granted) AS locks_waiting,
       cardinality(pg_blocking_pids(a.pid))     AS blocked_by,
       left(regexp_replace(a.query, '\s+', ' ', 'g'), 60) AS statement
  FROM pg_stat_activity a
 WHERE a.xact_start IS NOT NULL
   AND a.pid <> pg_backend_pid()
   AND now() - a.xact_start > (:'secs' || ' seconds')::interval
 ORDER BY a.xact_start;

\echo ''
\echo '=== 4. the one line that matters ==='
-- Is any long transaction sharing a path with short ones?

WITH p AS (
  SELECT coalesce(application_name, '(none)') AS path,
         bool_or(now() - xact_start >  (:'secs' || ' seconds')::interval) AS has_long,
         bool_or(now() - xact_start <= interval '1 s')                    AS has_short
    FROM pg_stat_activity
   WHERE xact_start IS NOT NULL AND pid <> pg_backend_pid()
   GROUP BY 1)
SELECT CASE WHEN count(*) FILTER (WHERE has_long AND has_short) > 0
            THEN 'MIXED: a long transaction shares a path with short ones -'
                 || ' chapter 04 calls that an SLA breach, not slowness'
            ELSE 'separated: no path carries both populations right now'
       END AS verdict
  FROM p;
