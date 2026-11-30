-- 03-read-then-write/form-a-1.sql - session 1 of form A: read, decide, write.
--
-- Illustrative. Order: run this to the first prompt, then run form-a-2.sql to
-- ITS first prompt, then release this one, then release that one.
\set ON_ERROR_STOP on
\echo 'session 1: BEGIN, then read'
begin;
select balance from account where id = 1;
\echo 'session 1 read the balance above. 100 >= 70, so the application allows it.'
\prompt 'now start session 2 and let it read too, then press enter: ' go
update account set balance = balance - 70 where id = 1;
commit;
\echo 'session 1 committed. No error, and none was deserved: it decided on 100.'
