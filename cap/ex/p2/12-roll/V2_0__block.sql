-- Version 2.0. The deliberate failure.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W4. The test
-- creates sw_block by hand on ONE node first, so this statement succeeds
-- everywhere except there, and the roll halts on that node with a real
-- PostgreSQL error rather than an injected one.
--
--   psql -h "$NODE_FAIL" -c 'create table sw_block (x int)'
--
-- That is the whole trick: no fault injection, no patched binary. A migration
-- that is fine on five nodes and wrong on the sixth is the ordinary shape of
-- the failure a roll has to halt on.

create table sw_block (x int);
