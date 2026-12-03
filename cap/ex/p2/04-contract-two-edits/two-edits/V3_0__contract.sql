-- 04-contract-two-edits: the same drop at a version that has not run.
--
-- Identical to one-edit/V2_0__contract.sql except for its version. That is the
-- point of the file: the statement was never the hard part.

ALTER TABLE ct.t DROP COLUMN IF EXISTS old_col;
