-- 05-skew/skew.sql - rows and bytes per boundary instance.
--
-- Illustrative: runs as printed on any PostgreSQL. Not run for the book.
--
--   psql -v tbl=invoice -v entity_col=tenant_id -f skew.sql
--   psql -v tbl=invoice -v entity_col=tenant_id -v heavy=1 -f skew.sql
--
-- The default is approximate and fast (planner statistics). heavy=1 is exact
-- and scans. The output always says which one produced it, so an estimate is
-- never mistaken for a count.

\set ON_ERROR_STOP on
\pset null '-'
\if :{?tbl}        \else \echo 'pass -v tbl=<table>';              \quit \endif
\if :{?entity_col} \else \echo 'pass -v entity_col=<column>';      \quit \endif
\if :{?heavy}      \else \set heavy 0 \endif

\echo '=== the table, and how it is held ==='
SELECT :'tbl' AS tbl,
       pg_size_pretty(pg_total_relation_size(:'tbl'::regclass)) AS total_size,
       (SELECT reltuples::bigint FROM pg_class WHERE oid = :'tbl'::regclass)
         AS estimated_rows,
       (SELECT last_analyze FROM pg_stat_user_tables
         WHERE relid = :'tbl'::regclass) AS last_analyzed;

\if :heavy

\echo ''
\echo '=== EXACT: group by the boundary column (this scans) ==='

-- psql builds the statement, because the column and table are parameters.
\set q 'create temporary table per_instance as select ' :entity_col '::text as instance, count(*) as rows from ' :tbl ' group by 1'
:q ;

SELECT 'exact (GROUP BY)' AS method,
       count(*)                        AS instances,
       max(rows)                       AS largest,
       round(avg(rows), 1)             AS mean,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY rows) AS median,
       min(rows)                       AS smallest,
       round(max(rows)::numeric
             / greatest(percentile_disc(0.5) WITHIN GROUP (ORDER BY rows), 1), 1)
                                       AS max_over_median
  FROM per_instance;

\echo '--- the ten largest ---'
SELECT instance, rows,
       round(100.0 * rows / (SELECT sum(rows) FROM per_instance), 2) AS pct_of_all
  FROM per_instance ORDER BY rows DESC LIMIT 10;

\echo '--- what the top ten hold between them ---'
SELECT round(100.0 * sum(rows) / (SELECT sum(rows) FROM per_instance), 1)
         AS top_ten_pct_of_all_rows
  FROM (SELECT rows FROM per_instance ORDER BY rows DESC LIMIT 10) t;

\echo '--- the tail: instances with almost nothing ---'
SELECT count(*) FILTER (WHERE rows = 0)  AS empty_instances,
       count(*) FILTER (WHERE rows <= 10) AS ten_rows_or_fewer,
       count(*)                           AS instances
  FROM per_instance;

\else

\echo ''
\echo '=== APPROXIMATE: from planner statistics (no scan) ==='
\echo 'Run ANALYZE first if last_analyzed above is old or null.'

SELECT 'approximate (pg_stats most-common values)' AS method,
       n_distinct                                  AS distinct_instances_est,
       array_length(most_common_vals::text::text[], 1) AS mcv_tracked
  FROM pg_stats
 WHERE schemaname || '.' || tablename = (
         SELECT n.nspname || '.' || c.relname FROM pg_class c
           JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE c.oid = :'tbl'::regclass)
   AND attname = :'entity_col';

\echo '--- the most common instances, by estimated share ---'
SELECT v AS instance,
       round(100.0 * f, 3) AS pct_of_rows_est,
       round(f * (SELECT reltuples FROM pg_class WHERE oid = :'tbl'::regclass))
         AS rows_est
  FROM pg_stats s,
       unnest(s.most_common_vals::text::text[], s.most_common_freqs)
         AS u(v, f)
 WHERE s.schemaname || '.' || s.tablename = (
         SELECT n.nspname || '.' || c.relname FROM pg_class c
           JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE c.oid = :'tbl'::regclass)
   AND s.attname = :'entity_col'
 ORDER BY f DESC
 LIMIT 10;

\echo ''
\echo 'This is an estimate. For the max-to-median ratio the chapter cares about,'
\echo 're-run with -v heavy=1.'

\endif
