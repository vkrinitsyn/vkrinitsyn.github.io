-- 03-dictionary/read-both.sql - one read of each, for pgbench.
-- Nothing in the extension fires on SELECT (chapter 15), so this column is
-- expected to be flat across the two rules. If it is not, look at what else
-- was running.
\set n random(1, 1000)
\set acct random(1, 100000)
SELECT price FROM dictionary WHERE sku = 'sku-' || :n;
SELECT count(*) FROM ledger WHERE account = :acct;
