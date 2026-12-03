-- 02-order: an after_each.sql that says, every time it runs, that it ran.
--
-- Copy this into a scripts directory and run a migration whose first version
-- carries a P file. The chapter's derived claim is that after_each runs at
-- the end of every version, and a SECOND time inside the same version when a
-- P file ran there - which is read off the two call sites in sge/src/lib.rs
-- (deploy_pre_files and migrate_all_versions) and covered by no test.
--
-- This file is the only way to see it, because an after script writes no
-- history row: the evidence is in the log, not in the table. Count the
-- markers per version.
--
--   sge --source_dir=. migrate 2>&1 | grep -c 'after_each marker'
--
-- Two markers for a version with a P file, one for a version without. NOT RUN
-- for the book: no count from it is quoted anywhere in this directory.
--
-- An after script cannot fail the migration, so the \echo and the select
-- below are safe even where the history table has another name.

\echo 'after_each marker'

select current_timestamp as at,
       'after_each' as script,
       current_user  as executed_by;
