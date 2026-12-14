-- The migration that is correct on every node but one.
--
-- Nothing is injected and no fault is simulated: `sw_block` is created by hand
-- on one node first, so this statement succeeds everywhere else and fails there
-- with PostgreSQL's own `relation "sw_block" already exists`. That is the
-- ordinary shape of the failure a roll has to survive - a migration that is
-- fine on five nodes and wrong on the sixth.
--
-- yt-cluster-lite/tests/topology/38_sge_worker.sh W4's own script, verbatim.
create table sw_block (x int);
