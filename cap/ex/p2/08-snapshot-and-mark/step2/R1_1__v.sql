-- Lifted verbatim from sge/src/dbm_rollout_test.rs,
-- two_migrations_snapshotted_and_compared - the R script CHANGED, so it runs
-- again in this run and its row carries this run's tag.
--
-- Its columns are the same ones, so the change does not show in a snapshot at
-- all: a view comes back as its columns and its query is lost. The only trace
-- of it is in the mark's tag.
CREATE OR REPLACE VIEW app.v AS SELECT id FROM app.t WHERE id > 0;
