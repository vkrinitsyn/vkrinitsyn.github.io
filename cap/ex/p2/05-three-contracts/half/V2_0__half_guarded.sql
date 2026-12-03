-- --single-transaction=false
--
-- The same three statements, with the guard PostgreSQL offers. ADD COLUMN IF
-- NOT EXISTS exists; there is no IF EXISTS form of ALTER COLUMN, so statement
-- 2 cannot be guarded at all and is the one that fails both times.
--
-- Run this file in place of V2_0__half.sql - not beside it, the version is the
-- same - and the second attempt reaches statement 2 again instead of stopping
-- at statement 1. That is the whole of what the practice buys: a re-run that
-- gets at least as far as the run before it.

ALTER TABLE tc.job ADD COLUMN IF NOT EXISTS opt varchar(8);

ALTER TABLE tc.job ALTER COLUMN opt SET NOT NULL;

ALTER TABLE tc.job ADD COLUMN IF NOT EXISTS opt2 varchar(8);
