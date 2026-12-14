-- Version 1.0, rolled from a FOLLOWER. One nullable column, one table.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W3, which writes
-- it into the script source directory on every node under this name. The
-- table it changes is the test's own, sw_t (id int primary key, v text).
--
-- The script is this dull on purpose. W3 is not about the migration; it is
-- about where the roll starts and in what order it moves, and a one-statement
-- script makes the executed_on timestamps the only thing that varies.
--
-- Category (1) of sge_worker.md section 6, backward compatible. Say the
-- classification before the roll starts: that is section 9's invariant for an
-- agent, and chapter 12 is why it is not optional.

alter table sw_t add column a int;
