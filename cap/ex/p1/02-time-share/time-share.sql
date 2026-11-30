-- 02-time-share/time-share.sql - the write share of elapsed time, re-costed.
--
-- Illustrative: runs as printed on any PostgreSQL with pg_stat_statements, but
-- it was not run for the book, so no output is recorded here.
--
--   psql -f time-share.sql
--   psql -v w1=2.577 -v w2=4.410 -v w3=18.257 -f time-share.sql
--
-- The three write latencies default to the three chapter 02 measured on its own
-- three-node rig, so the result is comparable to its 71 / 85 / 96% table.
-- Substituting your own lab's latencies is the better experiment.

\set ON_ERROR_STOP on
\pset null '-'
\if :{?w1} \else \set w1 2.577  \endif
\if :{?w2} \else \set w2 4.410  \endif
\if :{?w3} \else \set w3 18.257 \endif

\echo '=== your mix, as it stands ==='

CREATE TEMPORARY VIEW mix AS
SELECT
  sum(calls) FILTER (WHERE query ~* '^\s*(select|with)')                 AS r_calls,
  sum(calls) FILTER (WHERE query ~* '^\s*(insert|update|delete|merge)')  AS w_calls,
  sum(total_exec_time) FILTER (WHERE query ~* '^\s*(select|with)')       AS r_ms,
  sum(total_exec_time) FILTER (WHERE query ~* '^\s*(insert|update|delete|merge)')
                                                                         AS w_ms
FROM pg_stat_statements;

SELECT r_calls, w_calls,
       round(100.0 * w_calls / greatest(r_calls + w_calls, 1), 1) AS write_pct_calls,
       round((r_ms / greatest(r_calls, 1))::numeric, 4)           AS ms_per_read,
       round((w_ms / greatest(w_calls, 1))::numeric, 4)           AS ms_per_write,
       round((100.0 * w_ms / greatest(r_ms + w_ms, 1))::numeric, 1)
                                                                  AS write_pct_time
  FROM mix;

\echo ''
\echo '=== the same mix at three write latencies ==='
-- Arithmetic, not a measurement: your call mix and your read latency, with the
-- write latency substituted. This is the column that decides whether a
-- cluster's write cost is a rounding error here or the whole clock.

WITH m AS (SELECT * FROM mix),
     w(label, ms) AS (
        VALUES ('as measured here', NULL::numeric),
               ('substituted (1)',  :'w1'::numeric),
               ('substituted (2)',  :'w2'::numeric),
               ('substituted (3)',  :'w3'::numeric))
SELECT w.label,
       coalesce(w.ms, round((m.w_ms / greatest(m.w_calls, 1))::numeric, 4))
                                                               AS ms_per_write,
       round((m.r_ms / greatest(m.r_calls, 1))::numeric, 4)    AS ms_per_read,
       round(100.0 * (m.w_calls * coalesce(w.ms, m.w_ms / greatest(m.w_calls, 1)))
             / greatest(m.r_ms
                        + m.w_calls * coalesce(w.ms, m.w_ms
                                               / greatest(m.w_calls, 1)), 1), 1)
                                                               AS write_pct_time
  FROM m, w
 ORDER BY 2 NULLS FIRST;

\echo ''
\echo 'Chapter 02 measured 71 / 85 / 96% for plain PostgreSQL, synchronous'
\echo 'replication and a majority commit, on its own rig and with its own mix.'
\echo 'The numbers above are yours; the method is the same.'
