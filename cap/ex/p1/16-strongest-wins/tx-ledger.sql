-- 16-strongest-wins/tx-ledger.sql - one ledger row, at the expensive level.
--
-- pgbench script. One statement, so this is the one-statement transaction
-- the book's price list measured: 18.257 ms with the leader local, 23.6 with
-- it remote.

\set id random(1, 100)
begin;
update ledger_acct set balance = balance - 1 where id = :id;
end;
