-- Lifted verbatim from sge/src/dbm_rollout_test.rs,
-- two_migrations_snapshotted_and_compared.
--
-- app.w is the scripts' table alone: the schema file beside it does not
-- declare it, and a schema file drops nothing it merely leaves out, so the
-- scripts own its shape for the rest of the run. V1_2 widens its two columns.
INSERT INTO app.t (code) VALUES ('one');
CREATE TABLE app.w (n int4, s varchar(10));
