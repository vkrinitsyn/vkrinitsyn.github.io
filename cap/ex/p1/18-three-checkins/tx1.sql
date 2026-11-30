-- 18-three-checkins/tx1.sql - one write statement in one transaction.
--
-- Illustrative: a pgbench script, run against a cluster.
--
-- Three files, differing only in how many write statements the transaction
-- holds: one, two, three. That is the independent variable, because the
-- check-in happens once per WRITE STATEMENT and everything else in a
-- transaction happens once per TRANSACTION.
--
-- So fitting latency against the statement count separates them:
--
--   slope      per-statement cost - the check-in and whatever else is
--              charged per statement
--   intercept  per-transaction cost - the prepare, the commit, the
--              connection's own overhead
--
-- prices.py had to solve for the statement count because the published
-- table does not record it. Here it is set, which is the whole point of
-- running this.
--
-- Three separate keys per transaction, not three writes to one key: writing
-- one key three times in one transaction is a different measurement (the
-- second and third would conflict with the first's own subterm), and the
-- question here is about the count of statements and not about contention.

\set k random(1, 100000)

begin;
update counter set n = n + 1, touched = now() where id = :k;
end;
