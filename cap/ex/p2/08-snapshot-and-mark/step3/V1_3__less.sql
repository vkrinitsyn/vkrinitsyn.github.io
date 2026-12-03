-- Lifted verbatim from sge/src/dbm_rollout_test.rs,
-- two_migrations_snapshotted_and_compared - the incompatible migration.
--
-- A column dropped, and two unique indexes on columns that were there before.
-- code is now in two of them, so the snapshot shows it in one only: the
-- strictest, and of two unique ones the one of the fewest columns - t_code_uq
-- rather than t_a_code_uq. a keeps t_a_code_uq, which is the only unique
-- index it is in.
ALTER TABLE app.t DROP COLUMN b;
CREATE UNIQUE INDEX t_code_uq ON app.t (code);
CREATE UNIQUE INDEX t_a_code_uq ON app.t (a, code);
