-- 16-strongest-wins/tx-both.sql - the mistake, in one transaction.
--
-- pgbench script. Two statements, two tables, two levels - and one
-- transaction, which therefore runs at the stronger of them. The telemetry
-- row's cheap level buys nothing here, and predict.py says what that costs:
-- one statement at the strong level, 10.69 ms, against the 2.577 ms the same
-- row costs in a transaction of its own.

\set id random(1, 100)
begin;
update ledger_acct set balance = balance - 1 where id = :id;
insert into telemetry (note) values ('inside the ledger transaction');
end;
