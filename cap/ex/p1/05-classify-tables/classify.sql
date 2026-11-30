-- 05-classify-tables/classify.sql - entity-local, reference, cross-boundary.
--
-- Illustrative: runs as printed on any PostgreSQL. Not run for the book.
--
--   psql -v entity=tenant -f classify.sql
--   psql -v entity=account -v schema=public -f classify.sql

\set ON_ERROR_STOP on
\pset null '-'
\if :{?entity} \else \echo 'pass -v entity=<boundary table>'; \quit \endif
\if :{?schema} \else \set schema public \endif

\echo '=== the boundary this run assumes ==='
SELECT c.oid AS boundary_oid, n.nspname || '.' || c.relname AS boundary
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE c.relname = :'entity' AND n.nspname = :'schema' AND c.relkind = 'r';

-- Every foreign key, child -> parent.
CREATE TEMPORARY VIEW fk AS
SELECT conrelid AS child, confrelid AS parent
  FROM pg_constraint WHERE contype = 'f';

-- Every distinct path from a table up to the boundary. Counting PATHS, not
-- rows: a table with two paths can relate two instances of the boundary, which
-- is the chapter's definition of cross-boundary.
CREATE TEMPORARY VIEW paths AS
WITH RECURSIVE b AS (
    SELECT c.oid FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
     WHERE c.relname = :'entity' AND n.nspname = :'schema'
), walk(start, cur, hops, route) AS (
    SELECT c.oid, c.oid, 0, ARRAY[c.oid]
      FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
     WHERE c.relkind = 'r' AND n.nspname NOT IN ('pg_catalog', 'information_schema')
  UNION ALL
    SELECT w.start, fk.parent, w.hops + 1, w.route || fk.parent
      FROM walk w JOIN fk ON fk.child = w.cur
     WHERE w.hops < 8 AND NOT fk.parent = ANY (w.route)
)
SELECT w.start, w.hops, w.route
  FROM walk w, b
 WHERE w.cur = b.oid AND w.hops > 0;

\echo ''
\echo '=== the three groups ==='

CREATE TEMPORARY VIEW grouped AS
SELECT c.oid,
       n.nspname || '.' || c.relname AS tbl,
       (SELECT count(DISTINCT p.route[2]) FROM paths p WHERE p.start = c.oid)
         AS distinct_first_hops,
       (SELECT min(p.hops) FROM paths p WHERE p.start = c.oid) AS nearest,
       CASE
         WHEN (SELECT count(*) FROM paths p WHERE p.start = c.oid) = 0
           THEN 'reference'
         WHEN (SELECT count(DISTINCT p.route[2]) FROM paths p
                WHERE p.start = c.oid) > 1
           THEN 'cross-boundary'
         ELSE 'entity-local'
       END AS grp
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE c.relkind = 'r'
   AND n.nspname NOT IN ('pg_catalog', 'information_schema')
   AND NOT (c.relname = :'entity' AND n.nspname = :'schema');

SELECT grp AS group_name, count(*) AS tables,
       round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
  FROM grouped GROUP BY 1 ORDER BY tables DESC;

\echo ''
\echo '=== the cross-boundary list: the minority that pays ==='
-- This is the list a reader takes into a configuration decision. Few enough to
-- fit on one page is the chapter's expectation; many more suggests the boundary
-- is the wrong size.

SELECT tbl, distinct_first_hops AS paths_to_boundary, nearest AS nearest_hops
  FROM grouped WHERE grp = 'cross-boundary'
 ORDER BY distinct_first_hops DESC, tbl;

\echo ''
\echo '=== the reference list: expensive to write, almost never written ==='
SELECT g.tbl,
       coalesce(s.n_tup_ins + s.n_tup_upd + s.n_tup_del, 0) AS writes,
       coalesce(s.seq_scan + s.idx_scan, 0)                 AS reads
  FROM grouped g
  LEFT JOIN pg_stat_user_tables s ON s.relid = g.oid
 WHERE g.grp = 'reference'
 ORDER BY writes ASC, reads DESC
 LIMIT 25;

\echo ''
\echo 'A table with two paths that always carry the same value is entity-local'
\echo 'in practice; this query counts paths, not values. 05-crossing-statements'
\echo 'answers that question properly, by asking what one statement can touch.'
