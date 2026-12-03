-- the scan reads: the after script, by name, with no version.
-- Matched on a lower-cased key ("after") and then on a case-sensitive
-- ".sql" suffix. It runs last of all, after the history transaction has
-- committed, and it is recorded nowhere.
\echo after.sql ran
