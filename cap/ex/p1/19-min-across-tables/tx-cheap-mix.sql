-- 19-min-across-tables/tx-cheap-mix.sql - the other rule, on its own.
--
-- Illustrative: a pgbench script, run against a cluster. See mixed.sh.
--
-- `ledger` at half and `telemetry` at nodes count 0, and both are
-- replicated everywhere - so the two tables have the SAME node set and the
-- node set rule has nothing to choose between. Only the level rule is left,
-- and the two rules therefore do not have to be untangled from one number.
--
-- Expected: this costs what tx-ledger.sql costs, because a transaction
-- takes the strongest level of its tables. If it costs what
-- tx-telemetry.sql costs instead, the weakest level is in force and the
-- ledger row lost the guarantee it was configured for without saying so -
-- which is chapter 16's Jepsen finding returning, and pair.py part 3 is
-- why that is the worse of the two failures.

\set k random(1, 10000)
\set j random(1, 10000)

begin;
update ledger    set n = n + 1 where id = :k;
update telemetry set n = n + 1 where id = :j;
end;
