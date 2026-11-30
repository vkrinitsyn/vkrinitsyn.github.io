-- 05-find-boundary/find-boundary.sql - the four-step procedure, on the catalogue.
--
-- Illustrative: runs as printed on any PostgreSQL. Not run for the book.
--
--   psql -f find-boundary.sql
--   psql -v min_writes=1000 -f find-boundary.sql
--
-- Nothing here reads the extension. It reads foreign keys, unique constraints
-- and write counters, which is all the chapter's procedure needs.

\set ON_ERROR_STOP on
\pset null '-'
\if :{?min_writes} \else \set min_writes 1 \endif

\echo '=== step 1: the tables that are WRITTEN (not the ones that exist) ==='

CREATE TEMPORARY VIEW written AS
SELECT c.oid AS relid,
       (n.nspname || '.' || c.relname) AS tbl,
       s.n_tup_ins + s.n_tup_upd + s.n_tup_del AS writes
  FROM pg_stat_user_tables s
  JOIN pg_class c ON c.oid = s.relid
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE s.n_tup_ins + s.n_tup_upd + s.n_tup_del >= :min_writes;

SELECT (SELECT count(*) FROM pg_stat_user_tables) AS tables_that_exist,
       (SELECT count(*) FROM written)             AS tables_that_are_written;

SELECT tbl, writes FROM written ORDER BY writes DESC LIMIT 20;

\echo ''
\echo '=== the ownership test: which FK columns describe ownership ==='
-- A reference used for attribution (created_by, updated_by, approved_by) is not
-- a reference that describes ownership. Ownership shows up in the referencing
-- table's own primary key or a unique constraint; attribution does not.

CREATE TEMPORARY VIEW fk AS
SELECT con.oid,
       con.conrelid                AS child,
       con.confrelid               AS parent,
       con.conkey                  AS child_cols,
       EXISTS (
         SELECT 1
           FROM pg_index i
          WHERE i.indrelid = con.conrelid
            AND (i.indisprimary OR i.indisunique)
            AND con.conkey[1] = ANY (i.indkey::int[])
       )                           AS is_ownership
  FROM pg_constraint con
 WHERE con.contype = 'f';

SELECT (c.relname || '.' || a.attname) AS referencing_column,
       p.relname                        AS references_table,
       CASE WHEN fk.is_ownership THEN 'ownership' ELSE 'attribution' END AS reads_as
  FROM fk
  JOIN pg_class c ON c.oid = fk.child
  JOIN pg_class p ON p.oid = fk.parent
  JOIN pg_attribute a ON a.attrelid = fk.child AND a.attnum = fk.child_cols[1]
 ORDER BY reads_as, references_table, referencing_column
 LIMIT 40;

\echo ''
\echo '=== steps 2 and 3: follow the keys upward, count the arrivals ==='
-- Two rankings, so the filter's effect is visible: all references, then
-- ownership references only. If `users` leads the first and vanishes from the
-- second, the filter has just saved a redesign.

CREATE TEMPORARY VIEW up AS
WITH RECURSIVE walk(start, cur, hops, ownership_only) AS (
    SELECT w.relid, w.relid, 0, true FROM written w
  UNION ALL
    SELECT k.start, fk.parent, k.hops + 1,
           k.ownership_only AND fk.is_ownership
      FROM walk k
      JOIN fk ON fk.child = k.cur
     WHERE k.hops < 8                       -- cycles exist; bound the walk
)
SELECT * FROM walk;

\echo '--- ranked by all references ---'
SELECT (n.nspname || '.' || c.relname) AS candidate_boundary,
       count(DISTINCT u.start)          AS written_tables_arriving,
       min(u.hops)                      AS nearest_hops,
       max(u.hops)                      AS farthest_hops,
       NOT EXISTS (SELECT 1 FROM fk WHERE fk.child = c.oid) AS parentless
  FROM up u
  JOIN pg_class c ON c.oid = u.cur
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE u.hops > 0
 GROUP BY 1, c.oid
 ORDER BY written_tables_arriving DESC
 LIMIT 10;

\echo '--- ranked by ownership references only (the honest ranking) ---'
SELECT (n.nspname || '.' || c.relname) AS candidate_boundary,
       count(DISTINCT u.start)          AS written_tables_arriving,
       min(u.hops)                      AS nearest_hops,
       NOT EXISTS (SELECT 1 FROM fk WHERE fk.child = c.oid) AS parentless
  FROM up u
  JOIN pg_class c ON c.oid = u.cur
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE u.hops > 0 AND u.ownership_only
 GROUP BY 1, c.oid
 ORDER BY written_tables_arriving DESC
 LIMIT 10;

\echo ''
\echo '=== the verdict, including the one the chapter warns about ==='

SELECT CASE
         WHEN (SELECT count(*) FROM fk) = 0
           THEN 'NO FOREIGN KEYS: this procedure yields nothing here. The'
                ' boundary has to be recovered from the application''s access'
                ' patterns instead - the chapter says so explicitly.'
         WHEN (SELECT count(*) FROM up WHERE hops > 0 AND ownership_only) = 0
           THEN 'FOREIGN KEYS BUT NO OWNERSHIP REFERENCES: every reference here'
                ' reads as attribution. Check the filter against two or three'
                ' tables by hand before trusting that.'
         ELSE 'ranked above. A near-tie between two candidates is a real'
              ' finding (chapter 05), not a failure of the method.'
       END AS verdict;
