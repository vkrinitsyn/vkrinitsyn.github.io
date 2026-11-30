-- 16-strongest-wins/tx-split.sql - the same two writes, split.
--
-- pgbench script, and the only one here with two transactions in it. pgbench
-- reports one latency per script execution, so this figure is the pair -
-- which is the number to compare with tx-both.sql.
--
-- The trade is real and is not a free win: these two writes are no longer
-- atomic with each other. A reader whose telemetry row must either exist or
-- not exist alongside the ledger row cannot take this option, and should
-- read the 10.69 ms as the price of that atomicity rather than as waste.

\set id random(1, 100)
begin;
update ledger_acct set balance = balance - 1 where id = :id;
end;

begin;
insert into telemetry (note) values ('its own transaction');
end;
