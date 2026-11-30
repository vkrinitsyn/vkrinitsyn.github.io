-- 19-min-across-tables/tx-telemetry.sql - everywhere, but cheap.
--
-- Illustrative: a pgbench script, run against a cluster. See mixed.sh.
--
-- `telemetry` holds the same nine nodes as `ledger` and commits at nodes
-- count 0, which asks nobody. Same node set, different level - which is why
-- phase 3 pairs it with `ledger`: the node set rule cannot move, so only the
-- level rule can.

\set k random(1, 10000)

begin;
update telemetry set n = n + 1 where id = :k;
end;
