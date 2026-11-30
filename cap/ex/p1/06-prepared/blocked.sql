-- 06-prepared/blocked.sql - a writer that waits on nothing visible.
--
-- Illustrative. Run in another terminal while the transaction is prepared. It
-- will hang; that is the demonstration. Ctrl-C to give up, or run resolve.sql
-- elsewhere and watch it complete.
\set ON_ERROR_STOP on
\timing on

select 'about to update the same row; this will wait' as state;
update ledger set amount = amount - 1 where id = 1;
select 'unblocked - the prepared transaction was resolved' as state, amount
  from ledger where id = 1;
