-- 14-one-write-traced/skew.sql - this node's clock, right now.
--
-- Illustrative: needs a cluster, and is useful on any server.
--
-- The trace merges timestamps taken on different machines, so it is only as
-- trustworthy as the agreement between their clocks. trace.sh brackets this
-- query with its own clock to bound each node's offset.

select extract(epoch from clock_timestamp())::numeric(20,6);
