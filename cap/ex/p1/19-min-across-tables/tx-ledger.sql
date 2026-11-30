-- 19-min-across-tables/tx-ledger.sql - the nine-holder table alone.
--
-- Illustrative: a pgbench script, run against a cluster. See mixed.sh for
-- what the five files together are for.
--
-- `ledger` is replicated everywhere and committed at half, so this is the
-- cost of a majority of the whole cluster. It is the baseline the mixed
-- transaction should NOT cost.

\set k random(1, 10000)

begin;
update ledger set n = n + 1 where id = :k;
end;
