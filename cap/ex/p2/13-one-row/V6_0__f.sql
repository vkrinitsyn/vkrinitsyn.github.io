-- Version 6.0, rolled from the LEADER. The same shape of script as 1.0,
-- for the one case the order rule has to be read the other way round.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W7, which rolls
-- it from the leader and then asserts (W7b) that the leader's own
-- executed_on is at or before every other node's.
--
-- The origin always applies first and the leader applies last. When the
-- origin IS the leader there is no contradiction to resolve: the roll starts
-- on the leader, which is also the only ordering it can have. Shipped,
-- sge_worker.md section 5; the unit test the_order_of_a_roll asserts the two
-- cases side by side - order("o", "l", ...) puts o first and l last,
-- order("l", "l", ...) puts l first.
--
-- It is the one case where the ordering's reason does not hold: nothing has
-- been proven on a follower before the leader takes its DDL locks. Chapter 11
-- is where the approval for that decision belongs.

alter table sw_t add column f int;
