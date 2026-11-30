-- 03-read-then-write/form-b-1.sql - session 1 of form B: let the constraint decide.
--
-- Illustrative. Same interleaving as form A, one difference: the predicate
-- travels with the write, so it is evaluated where and when the row is changed.
\set ON_ERROR_STOP on
\echo 'session 1: BEGIN'
begin;
\prompt 'start session 2 and bring it to its prompt, then press enter: ' go
update account set balance = balance - 70 where id = 1 and balance >= 70;
\echo 'session 1: rows above. 1 means it won.'
commit;
