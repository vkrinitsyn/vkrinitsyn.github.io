-- 03-dictionary/write-ledger.sql - one ledger write, for pgbench.
\set id random(1, 1000000000)
\set acct random(1, 100000)
\set amt random(-5000, 5000)
BEGIN;
INSERT INTO ledger (id, account, amount) VALUES (:id, :acct, :amt);
END;
