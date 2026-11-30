-- 06-no-reversing-entry/consume-outbox.sql - a consumer, doing it in the right order.
--
-- Send first, then mark. The other order - mark, then send - loses a message on
-- a crash between the two, and this one duplicates it instead. A duplicate is
-- recoverable if the receiver refuses duplicates, which is chapter 04's whole
-- argument about retries.
\set ON_ERROR_STOP on

begin;
-- Claim the row so two consumers cannot take it at once.
with claimed as (
  select id, payload from outbox
   where state = 'queued'
   order by id
     for update skip locked
   limit 1
)
insert into sent_mail (email, subject)
select claimed.payload ->> 'email', 'Your order is confirmed'
  from claimed
returning email, subject;

update outbox set state = 'sent', sent_at = now()
 where id = (select min(id) from outbox where state = 'queued');
commit;

select (select count(*) from sent_mail) as sent,
       (select count(*) from outbox where state = 'sent') as marked_sent,
       (select count(*) from outbox where state = 'queued') as still_queued;
