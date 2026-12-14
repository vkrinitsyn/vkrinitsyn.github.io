-- Version 5.0. One nullable column, rolled while one node is stopped.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W6, which writes
-- it into the script source directory on every node - including the stopped
-- one, whose copy is put there when it is back - and then stops a follower
-- BEFORE the roll row is written. The table is the test's own sw_t.
--
-- The script is deliberately trivial. W6 is about which rows exist and what
-- the request row says while they do, and a script that takes no measurable
-- time keeps the away node's absence the only variable.
--
-- Category (1) of sge_worker.md section 6, backward compatible - which here
-- is not a formality. For the length of this example the cluster runs TWO
-- schemas on purpose, and one of the nodes is going to carry the old one for
-- as long as it is away. Chapter 12 is the rule; a change that is not
-- category (1) must not be rolled with a node down.

alter table sw_t add column e int;
