-- 06-no-reversing-entry/rollback-after-send.sql - three side effects, one rollback.
--
-- Illustrative. Run in terminal 1. It opens a transaction, performs the two
-- transactional side effects, waits for you to call the "gateway" from
-- terminal 2, and then rolls everything back.
\set ON_ERROR_STOP on

begin;

insert into "order" (email, amount)
     values ('customer@example.com', 4999);

-- 1. transactional notification: rolls back with us, and is only ever heard by
--    a listener connected at this moment.
select pg_notify('orders', 'order placed');

-- 2. the outbox row: same transaction, same commit, same backup.
insert into outbox (topic, payload)
     values ('order.confirmed',
             jsonb_build_object('email', 'customer@example.com',
                                'amount', 4999));

select 'order, notification and outbox row are all inside this transaction'
         as state;

\prompt 'now run external.sql in terminal 2 (the gateway), then press enter: ' go

rollback;

\echo 'rolled back. Two of the three side effects went with it.'
