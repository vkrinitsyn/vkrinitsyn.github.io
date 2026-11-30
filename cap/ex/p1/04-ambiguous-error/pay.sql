-- 04-ambiguous-error/pay.sql - the write whose answer will never arrive.
--
-- Illustrative. Run this in terminal 1; it commits and then waits, so the kill
-- from terminal 2 lands in the window the chapter describes: after the commit,
-- before the client is told.
\set ON_ERROR_STOP on
set application_name = 'ambiguous-payer';

begin;
insert into payment (intent, amount) values ('intent-0001', 4999);
commit;

-- Committed. The row is durable. The client has not been told yet.
select 'committed, now waiting to be killed' as state;
select pg_sleep(60);
