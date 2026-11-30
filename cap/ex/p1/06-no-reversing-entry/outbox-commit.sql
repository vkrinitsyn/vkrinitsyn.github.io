-- 06-no-reversing-entry/outbox-commit.sql - the same order, committed.
\set ON_ERROR_STOP on

begin;
insert into "order" (email, amount) values ('customer@example.com', 4999);
insert into outbox (topic, payload)
     values ('order.confirmed',
             jsonb_build_object('email', 'customer@example.com',
                                'amount', 4999));
commit;

select (select count(*) from "order") as orders,
       (select count(*) from outbox where state = 'queued') as queued;
