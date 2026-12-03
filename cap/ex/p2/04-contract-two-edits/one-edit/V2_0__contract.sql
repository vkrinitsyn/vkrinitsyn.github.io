-- 04-contract-two-edits: the contract step, as the integration's operating
-- instructions require it - an explicit versioned script, never a declaration,
-- because a declaration cannot express a drop.
--
-- IF EXISTS so that a rerun on a fresh database is not an error. That is not a
-- way back: it makes the script re-runnable by hand and buys nothing about
-- reversibility, which is the article's point about IF NOT EXISTS and UNDO
-- being perpendicular.

ALTER TABLE ct.t DROP COLUMN IF EXISTS old_col;
