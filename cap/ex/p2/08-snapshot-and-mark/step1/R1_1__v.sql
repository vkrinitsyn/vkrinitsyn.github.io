-- Lifted verbatim from sge/src/dbm_rollout_test.rs,
-- two_migrations_snapshotted_and_compared - the first form of the R script.
--
-- The tag a run carries is recorded on the row of every script that RUNS in
-- it. step2 changes this file so that it runs again under the second tag;
-- step3 leaves it alone, and the mark's tag then stays at the second tag
-- rather than moving to the third.
CREATE OR REPLACE VIEW app.v AS SELECT id FROM app.t;
