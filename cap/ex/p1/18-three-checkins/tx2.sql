-- 18-three-checkins/tx2.sql - two write statements in one transaction.
--
-- Illustrative: a pgbench script, run against a cluster. See tx1.sql for
-- why the statement count is the variable and what the fit separates.
--
-- Two distinct keys, so the second statement does not conflict with the
-- first statement's own subterm.

\set k1 random(1, 100000)
\set k2 random(100001, 200000)

begin;
update counter set n = n + 1, touched = now() where id = :k1;
update counter set n = n + 1, touched = now() where id = :k2;
end;
