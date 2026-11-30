-- 03-read-then-write/form-a-2.sql - session 2 of form A: the same, concurrently.
--
-- Illustrative. Run this after session 1 has read and is waiting at its prompt.
\set ON_ERROR_STOP on
\echo 'session 2: BEGIN, then read'
begin;
select balance from account where id = 1;
\echo 'session 2 also read 100. It also concludes 70 is affordable.'
\prompt 'release session 1 first, then press enter here: ' go
-- balance - 70 is re-read at UPDATE time under READ COMMITTED, so this applies
-- to whatever session 1 left behind: 30 - 70 = -40. The decision was made on
-- 100, which no longer exists.
update account set balance = balance - 70 where id = 1;
commit;
\echo 'session 2 committed too. Two successes, one broken invariant, no errors.'
