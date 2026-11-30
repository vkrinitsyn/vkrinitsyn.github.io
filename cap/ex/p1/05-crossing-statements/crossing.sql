-- 05-crossing-statements/crossing.sql - step 4, from the schema and the workload.
--
-- Illustrative: runs as printed on any PostgreSQL. Not run for the book.
--
--   psql -v entity_col=tenant_id -f crossing.sql

\set ON_ERROR_STOP on
\pset null '-'
\if :{?entity_col} \else \echo 'pass -v entity_col=<boundary column>'; \quit \endif

\echo '=== 0. does the column exist, and where? ==='
-- A wrong name should be obvious on the first screen, not after a wrong
-- conclusion.

SELECT n.nspname || '.' || c.relname AS tbl,
       a.attnotnull                   AS not_null,
       EXISTS (SELECT 1 FROM pg_index i
                WHERE i.indrelid = c.oid AND a.attnum = ANY (i.indkey::int[]))
                                      AS indexed,
       EXISTS (SELECT 1 FROM pg_index i
                WHERE i.indrelid = c.oid AND (i.indisprimary OR i.indisunique)
                  AND a.attnum = ANY (i.indkey::int[]))
                                      AS in_a_key
  FROM pg_attribute a
  JOIN pg_class c ON c.oid = a.attrelid
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE a.attname = :'entity_col'
   AND c.relkind = 'r'
   AND n.nspname NOT IN ('pg_catalog', 'information_schema')
 ORDER BY 1;

\echo ''
\echo '=== 1. from the schema: which tables are EASY to cross ==='
-- A table whose keys all include the boundary column is hard to cross by
-- accident. A table keyed by a surrogate id alone can be crossed by any
-- statement that filters on that id.

WITH t AS (
  SELECT c.oid, n.nspname || '.' || c.relname AS tbl,
         (SELECT a.attnum FROM pg_attribute a
           WHERE a.attrelid = c.oid AND a.attname = :'entity_col') AS col
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE c.relkind = 'r'
     AND n.nspname NOT IN ('pg_catalog', 'information_schema')
)
SELECT t.tbl,
       CASE WHEN t.col IS NULL THEN 'no boundary column'
            WHEN NOT EXISTS (SELECT 1 FROM pg_index i
                              WHERE i.indrelid = t.oid
                                AND (i.indisprimary OR i.indisunique)
                                AND t.col = ANY (i.indkey::int[]))
              THEN 'EASY TO CROSS: no key includes the boundary column'
            WHEN EXISTS (SELECT 1 FROM pg_index i
                          WHERE i.indrelid = t.oid
                            AND (i.indisprimary OR i.indisunique)
                            AND NOT t.col = ANY (i.indkey::int[]))
              THEN 'MIXED: one key includes it, another does not'
            ELSE 'hard to cross: every key includes it'
       END AS schema_says,
       coalesce(s.n_tup_ins + s.n_tup_upd + s.n_tup_del, 0) AS writes
  FROM t LEFT JOIN pg_stat_user_tables s ON s.relid = t.oid
 WHERE coalesce(s.n_tup_ins + s.n_tup_upd + s.n_tup_del, 0) > 0
 ORDER BY writes DESC
 LIMIT 30;

\echo ''
\echo '=== 2. from the workload: write statements with no boundary predicate ==='
-- Text matching, with all the limits that implies - see the README. The output
-- is a shortlist of statements to ask someone about, not a verdict.

DO $$
DECLARE have bool;
BEGIN
  SELECT count(*) > 0 INTO have FROM pg_extension WHERE extname = 'pg_stat_statements';
  IF NOT have THEN
    RAISE NOTICE 'pg_stat_statements is not loaded; section 2 is skipped';
  END IF;
END $$;

SELECT CASE WHEN query ~* ('\y' || :'entity_col' || '\y')
            THEN 'mentions the boundary column'
            ELSE 'NO BOUNDARY PREDICATE - ask the author' END AS flag,
       CASE WHEN query ~* '^\s*delete' THEN 'delete'
            WHEN query ~* '^\s*update' THEN 'update'
            WHEN query ~* '^\s*insert' THEN 'insert'
            ELSE 'other' END AS kind,
       calls,
       left(regexp_replace(query, '\s+', ' ', 'g'), 80) AS statement
  FROM pg_stat_statements
 WHERE query ~* '^\s*(insert|update|delete|merge)'
 ORDER BY flag DESC, kind, calls DESC
 LIMIT 40;

\echo ''
\echo '=== 3. the shape that cannot be fixed afterwards ==='
-- A cross-boundary DELETE is the one statement whose damage cannot be made
-- boundary-local after the fact: the rows are gone from more than one instance.

SELECT calls, left(regexp_replace(query, '\s+', ' ', 'g'), 90) AS statement
  FROM pg_stat_statements
 WHERE query ~* '^\s*delete'
   AND query !~* ('\y' || :'entity_col' || '\y')
 ORDER BY calls DESC
 LIMIT 10;
