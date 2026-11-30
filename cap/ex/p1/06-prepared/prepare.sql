-- 06-prepared/prepare.sql - prepare, then walk away.
--
-- Illustrative: needs max_prepared_transactions > 0 (it is 0 by default).
\set ON_ERROR_STOP on

select case when current_setting('max_prepared_transactions')::int = 0
            then 'max_prepared_transactions is 0 - this example cannot run.'
                 ' ALTER SYSTEM SET max_prepared_transactions = 16, restart.'
            else 'max_prepared_transactions = '
                 || current_setting('max_prepared_transactions')
       end as precondition;

create table if not exists ledger (id int primary key, amount bigint not null);
insert into ledger (id, amount) values (1, 100)
    on conflict (id) do update set amount = 100;

begin;
update ledger set amount = amount - 70 where id = 1;
-- Durable, holding its locks, owned by nobody from here on.
prepare transaction 'demo-gid-0001';

select 'prepared. This session can now disconnect; the transaction stays.'
         as state;
