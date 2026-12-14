-- Version 7.0. A script that takes a measurable, equal time on every node.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W8.
--
-- The pg_sleep is the instrument. Six nodes each sleeping 6 s take about 36 s
-- in turn and about 6 s together, so the spread between the nodes'
-- executed_on timestamps tells the two modes apart without needing to know
-- what either costs. W8b asserts that spread is under 12 s with the setting
-- at '*'.
--
-- That number is a TOLERANCE, not a measurement: it was chosen wide enough
-- that a loaded fixture does not fail the test and narrow enough that a
-- serial roll cannot pass it. Nothing here prices a migration.

select pg_sleep(6); alter table sw_t add column g int;
