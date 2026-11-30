-- 06-no-reversing-entry/external.sql - the mail gateway, called too early.
--
-- Illustrative. Run this in terminal 2 while terminal 1 waits at its prompt.
-- It commits on its own, and nothing terminal 1 does afterwards can reach it.
\set ON_ERROR_STOP on

insert into sent_mail (email, subject)
     values ('customer@example.com', 'Your order is confirmed');

select 'sent. There is no reversing entry for this.' as state;
