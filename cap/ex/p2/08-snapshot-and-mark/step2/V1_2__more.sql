-- Lifted verbatim from sge/src/dbm_rollout_test.rs,
-- two_migrations_snapshotted_and_compared - the compatible migration.
--
-- A column added NOT NULL WITH a default, two types widened, an index added.
-- Every one of those is on the compatible side of the verdict's rules; see
-- ex/p2/08-diff-verdict/ for the rules themselves.
ALTER TABLE app.t ADD COLUMN state text NOT NULL DEFAULT 'new';
ALTER TABLE app.w ALTER COLUMN n TYPE int8, ALTER COLUMN s TYPE varchar(30);
CREATE INDEX t_state_ix ON app.t (state);
