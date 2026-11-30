-- 06-prepared/resolve.sql - resolve it by name, not by connection.
--
-- Illustrative. The session that prepared it is long gone; this one finishes
-- it. Chapter 24 reports the cluster's versions of getting this wrong: trusting
-- its own record instead of asking the database, and failing to look up
-- prepared transactions at start-up.
\set ON_ERROR_STOP on

select gid, prepared from pg_prepared_xacts;

commit prepared 'demo-gid-0001';

select 'committed by name' as state, amount from ledger where id = 1;
