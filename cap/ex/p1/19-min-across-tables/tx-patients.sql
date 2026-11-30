-- 19-min-across-tables/tx-patients.sql - the two-holder table alone.
--
-- Illustrative: a pgbench script, run against a cluster. See mixed.sh.
--
-- `patients` is routed to one zone and committed at nodes count 1, so this
-- is the cost of one peer inside a small zone. It is the baseline the mixed
-- transaction SHOULD be near, if the node set rule is the minimum.

\set k random(1, 10000)

begin;
update patients set n = n + 1 where id = :k;
end;
