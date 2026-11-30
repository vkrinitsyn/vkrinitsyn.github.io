-- 14-statements-not-transactions/tx-3.sql - a transaction of 3 write statement(s).
--
-- Illustrative: needs a cluster. A pgbench script, run at concurrency 1.
--
-- The transaction boundary is explicit so that pgbench's reported latency
-- is the whole transaction and not 3 separate ones. That distinction is the
-- entire measurement: the two per-transaction stages are paid once.

\set id random(1, 10000)
begin;
update bill_a set amount = amount - 1 where id = :id;
update bill_b set amount = amount - 1 where id = :id;
update bill_c set amount = amount - 1 where id = :id;
end;
