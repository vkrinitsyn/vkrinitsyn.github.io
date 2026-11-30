-- 18-three-checkins/tx3.sql - three write statements in one transaction.
--
-- Illustrative: a pgbench script, run against a cluster. See tx1.sql for
-- why the statement count is the variable and what the fit separates.
--
-- Three distinct keys. Chapter 24 measured a 3-statement transaction and
-- chapter 14 fitted a per-statement cost of 10.69 ms across its points; this
-- is the same shape of measurement with the leader's placement as the thing
-- being varied instead of the commit level.

\set k1 random(1, 100000)
\set k2 random(100001, 200000)
\set k3 random(200001, 300000)

begin;
update counter set n = n + 1, touched = now() where id = :k1;
update counter set n = n + 1, touched = now() where id = :k2;
update counter set n = n + 1, touched = now() where id = :k3;
end;
