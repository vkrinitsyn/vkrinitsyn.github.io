-- 02-suspects/suspects.sql - the six shapes that do not pre-partition.
--
-- Illustrative: runs as printed on any PostgreSQL, but it was not run for the
-- book, so no output is recorded here.
--
--   psql -v entity=customer_id -f suspects.sql
--
-- `entity` is the column the business partitions by (chapter 05). Only the
-- uniqueness section uses it.

\set ON_ERROR_STOP on
\pset null '-'
\if :{?entity}
\else
  \set entity 'customer_id'
  \echo 'no -v entity=... given; assuming customer_id'
\endif

\echo '=== 0. the chapter query: churn per row ==='

SELECT relname,
       n_tup_ins + n_tup_upd + n_tup_del  AS writes,
       n_live_tup                         AS live_rows,
       round((n_tup_upd + n_tup_del)::numeric
             / greatest(n_live_tup, 1), 2) AS churn_per_row
FROM pg_stat_user_tables
WHERE n_tup_ins + n_tup_upd + n_tup_del > 0
ORDER BY churn_per_row DESC
LIMIT 20;

\echo ''
\echo '=== 1. shared counter: few rows, many updates ==='
-- The business really does have one of these. It needs a cluster-wide
-- guarantee and should get one; the point of per-table configuration is that
-- the other four hundred tables do not pay for it.

SELECT relname, n_live_tup AS live_rows, n_tup_upd AS updates,
       round(n_tup_upd::numeric / greatest(n_live_tup, 1), 0) AS upd_per_row
  FROM pg_stat_user_tables
 WHERE n_live_tup BETWEEN 1 AND 16
   AND n_tup_upd > 1000
 ORDER BY upd_per_row DESC;

\echo ''
\echo '=== 2. queue table: churn in the hundreds, deletes keeping pace ==='
-- Technically a shared register, practically a contention point on one machine
-- too. Part 2 keeps this pattern outside the relational tables it collides with.

SELECT relname, n_live_tup AS live_rows, n_tup_upd AS updates,
       n_tup_del AS deletes,
       round((n_tup_upd + n_tup_del)::numeric
             / greatest(n_live_tup, 1), 0) AS churn_per_row
  FROM pg_stat_user_tables
 WHERE n_tup_del > 0
   AND (n_tup_upd + n_tup_del)::numeric / greatest(n_live_tup, 1) > 50
 ORDER BY churn_per_row DESC;

\echo ''
\echo '=== 3. global uniqueness: a unique index that does not start with the entity ==='
-- No entity owns the constraint, so the constraint crosses every boundary by
-- definition. The single most common reason a well-partitioned schema still
-- needs one strongly-configured index (chapter 07).

SELECT t.relname AS table_name,
       i.relname AS index_name,
       pg_get_indexdef(ix.indexrelid) AS definition
  FROM pg_index ix
  JOIN pg_class  i ON i.oid = ix.indexrelid
  JOIN pg_class  t ON t.oid = ix.indrelid
  JOIN pg_namespace n ON n.oid = t.relnamespace
 WHERE ix.indisunique
   AND n.nspname NOT IN ('pg_catalog', 'information_schema')
   AND NOT EXISTS (
         SELECT 1
           FROM pg_attribute a
          WHERE a.attrelid = ix.indrelid
            AND a.attnum = ix.indkey[0]
            AND a.attname = :'entity')
 ORDER BY t.relname, i.relname;

\echo ''
\echo '=== 4. cross-entity reporting: matviews, and tables maintained by trigger ==='
-- This sees the mechanism, not the intent. A trigger that maintains a total
-- over all entities is a write of this shape; a trigger that stamps a row is
-- not. Reads of this shape belong in an analytics engine (chapter 28).

SELECT schemaname AS schema, matviewname AS object, 'materialised view' AS kind
  FROM pg_matviews
UNION ALL
SELECT n.nspname, c.relname, 'table with ' || count(*) || ' user trigger(s)'
  FROM pg_trigger g
  JOIN pg_class c ON c.oid = g.tgrelid
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE NOT g.tgisinternal
   AND n.nspname NOT IN ('pg_catalog', 'information_schema')
 GROUP BY 1, 2
 ORDER BY 1, 2;

\echo ''
\echo '=== 5. ingestion: insert-dominated, with volume ==='
-- Nothing in the chapter is wrong about these tables; it is merely vacuous.
-- The whole system is the 20%.

SELECT relname, n_tup_ins AS inserts, n_tup_upd AS updates, n_tup_del AS deletes,
       round(100.0 * n_tup_ins
             / greatest(n_tup_ins + n_tup_upd + n_tup_del, 1), 1) AS pct_insert
  FROM pg_stat_user_tables
 WHERE n_tup_ins > 10000
   AND n_tup_ins > 20 * (n_tup_upd + n_tup_del)
 ORDER BY n_tup_ins DESC;

\echo ''
\echo '=== 6. writes sideways: NOT DETECTABLE from table statistics ==='
-- Whether one transaction updates rows of several entities is a property of the
-- application's transactions, not of its tables. The closest a database can get
-- is to show statements that touch several tables at once - and even that
-- misses the case where the transaction, not the statement, does the crossing.
-- The real answer is read in the application. Chapter 19 describes what the
-- cluster then has to do about it.

SELECT CASE WHEN count(*) = 0
            THEN 'pg_stat_statements not loaded: this section needs it, and even'
                 || ' then the answer is a code-reading exercise'
            ELSE 'see below: statements naming more than one user table'
       END AS note
  FROM pg_extension WHERE extname = 'pg_stat_statements';


-- Guarded so the file still runs without the extension.
DO $$
DECLARE have bool;
BEGIN
  SELECT count(*) > 0 INTO have FROM pg_extension WHERE extname = 'pg_stat_statements';
  IF NOT have THEN
    RAISE NOTICE 'skipping the multi-table statement scan';
  ELSE
    RAISE NOTICE 'run this to see candidates, then read the code:';
    RAISE NOTICE '%', $q$
      SELECT left(regexp_replace(query, '\s+', ' ', 'g'), 90) AS statement, calls
        FROM pg_stat_statements
       WHERE query ~* '^\s*(insert|update|delete|merge)'
         AND (SELECT count(*) FROM pg_stat_user_tables t
               WHERE query ~* ('\y' || t.relname || '\y')) > 1
       ORDER BY calls DESC LIMIT 20;$q$;
  END IF;
END $$;
