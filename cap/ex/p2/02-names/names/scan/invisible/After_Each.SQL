-- the scan passes this over in silence.
-- The after key is lower-cased, so "after_each" matches; the extension is
-- then tested with a case-SENSITIVE ends_with(".sql"), which ".SQL" fails.
-- It sits here rather than beside ../read/after_each.sql because a
-- case-insensitive file system cannot hold the two names in one directory.
\echo this never runs
