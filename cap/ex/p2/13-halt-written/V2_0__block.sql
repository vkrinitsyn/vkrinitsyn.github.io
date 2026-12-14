-- Version 2.0. The deliberate failure, staged with no fault injection.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W4. The test
-- creates sw_block by hand on ONE follower first:
--
--   psql -h "$NODE_FAIL" -c 'create table sw_block (x int)'
--
-- so this statement succeeds everywhere except there, where it halts with
-- PostgreSQL's own error. No patched binary, no injected fault, no flag: a
-- migration that is fine on five nodes and wrong on the sixth is the ordinary
-- shape of the failure a roll has to survive, and it is the shape a roll gets
-- in production - one node that someone changed by hand.
--
-- ex/p2/12-roll/ carries the same script, for the mechanism. Here the subject
-- is narrower: not that the roll halts, but WHERE the halt is written, and
-- what survives the failed node going down with its own evidence inside it.

create table sw_block (x int);
