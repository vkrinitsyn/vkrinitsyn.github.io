-- 03-read-then-write/form-b-2.sql - session 2 of form B: the refusal.
--
-- Illustrative. Run after session 1 is at its prompt; release session 1 first.
\set ON_ERROR_STOP on
\echo 'session 2: BEGIN'
begin;
\prompt 'release session 1, let it commit, then press enter here: ' go
update account set balance = balance - 70 where id = 1 and balance >= 70;
\echo 'session 2: rows above. 0 means REFUSED - the premise changed under it.'
\echo 'Nothing threw. The application learns this from the row count, and owes'
\echo 'the user the new state and the decision now open (chapter 03).'
commit;
