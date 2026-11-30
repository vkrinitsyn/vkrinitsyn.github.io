-- 19-min-across-tables/tx-mixed.sql - the test.
--
-- Illustrative: a pgbench script, run against a cluster. See mixed.sh.
--
-- One transaction over a nine-holder table at half and a two-holder table
-- at nodes count 1. The strongest level of the two is half, and the
-- arithmetic then turns entirely on which holder count sizes it:
--
--   minimum node set   half of 2 -> 1 acknowledgement, from 1 available
--   maximum node set   half of 9 -> 4 acknowledgements, from 1 available
--
-- The acknowledgements can only come from nodes holding BOTH tables, which
-- is the intersection, which is two. So the maximum rule asks four nodes
-- out of one and waits forever.
--
-- Which makes the outcome the result. If pgbench reports a latency at all,
-- the minimum rule is in force. If it reports nothing and has to be killed,
-- the maximum rule is - and that is worth distinguishing from a cluster
-- that is simply down, so run phases 1 and 2 in the order mixed.sh runs
-- them.
--
-- Two different keys because the two tables are different tables; the keys
-- are unrelated and could be equal without meaning anything.

\set k random(1, 10000)
\set j random(1, 10000)

begin;
update ledger   set n = n + 1 where id = :k;
update patients set n = n + 1 where id = :j;
end;
