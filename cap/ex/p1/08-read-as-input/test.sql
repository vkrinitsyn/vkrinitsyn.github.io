-- 08-read-as-input/test.sql - trigger one, applied.
--
-- Illustrative. The chapter: "Follow the value from the read to the next write
-- in the same logical operation. If the value, or anything computed from it,
-- appears in a WHERE, a SET, a conditional that chooses whether to write, or a
-- quantity being written - the read is an input."
--
-- Eight pairs below. Four are inputs and four are not, and two of the four
-- that are not look exactly like the ones that are. Work through them before
-- reading the verdicts at the bottom.
--
-- Run: psql -f test.sql

\set ON_ERROR_STOP on

drop schema if exists readinput cascade;
create schema readinput;
set search_path = readinput, public;

create table account (
    id       bigint primary key,
    balance  bigint not null check (balance >= 0),
    tier     text not null default 'standard'
);
create table ledger (
    id       bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    delta    bigint not null,
    note     text
);
create table audit (
    id       bigint generated always as identity primary key,
    at       timestamptz not null default now(),
    what     text not null
);

insert into account values (1, 100), (2, 100);


\echo '=== 1. the canonical input ==============================='
-- SELECT balance FROM account WHERE id = 1;          -- reads 100
-- (the application decides 100 >= 30)
-- UPDATE account SET balance = 70 WHERE id = 1;      -- 70 came from the read
--
-- The 70 is the read value minus 30. The decision was made outside the
-- database against a value that may already be history.

\echo '=== 2. the same decision, moved inside the write ========='
update account set balance = balance - 30
 where id = 1 and balance >= 30;
-- No read. The predicate is evaluated against the current row, under a lock,
-- by the node holding it. NOT an input.

\echo '=== 3. an input hiding in a WHERE clause ================='
-- SELECT version FROM account WHERE id = 1;          -- reads 7
-- UPDATE account SET balance = 70 WHERE id = 1 AND version = 7;
--
-- Still an input - the 7 came from a read. This one is optimistic locking,
-- and it is the honest form of the pattern: the write is CONDITIONAL on the
-- read still being true, so a stale read produces zero rows rather than a
-- wrong balance. An input, and a safe one, because the failure is visible.

\echo '=== 4. not an input: a read that only chooses the shape =='
-- SELECT tier FROM account WHERE id = 1;             -- reads 'standard'
-- (the application picks which report to render)
-- No write follows. Nothing to carry.

\echo '=== 5. an input that writes a different table ============'
-- SELECT balance FROM account WHERE id = 1;          -- reads 100
-- INSERT INTO ledger (account_id, delta, note)
--      VALUES (1, -30, 'balance was 100');
--
-- The write touches no column that was read, and it is STILL an input: the
-- read value is a quantity being written. A ledger note saying "balance was
-- 100" is a claim about the world, and a stale read makes it a false one.

\echo '=== 6. not an input: writing a fact about the read itself ='
insert into audit (what) values ('balance of account 1 was displayed');
-- The write records that a read happened, not what it said. Nothing from the
-- read is carried into any value. NOT an input.

\echo '=== 7. an input one function call away ==================='
-- SELECT balance INTO v FROM account WHERE id = 1;
-- IF v > 50 THEN
--     UPDATE account SET tier = 'premium' WHERE id = 1;
-- END IF;
--
-- The read value appears in no statement at all. It appears in the
-- CONDITIONAL THAT CHOOSES WHETHER TO WRITE, which the chapter's test names
-- explicitly. This is the form that gets missed in review, because grepping
-- for the column finds nothing.

\echo '=== 8. not an input, because the database re-reads ======='
update account a set tier =
    case when a.balance > 50 then 'premium' else 'standard' end
 where a.id = 1;
-- Identical business rule to 7. The read is inside the write, against the
-- current row. NOT an input.

\echo ''
\echo '=== the verdicts ========================================='

create temp table verdict (n int, form text, input text, why text);
insert into verdict values
 (1, 'read, decide, write a computed value',       'INPUT',
     'the written value IS the read value, arithmetic applied'),
 (2, 'UPDATE with the predicate inside it',        'no',
     'the node holding the row decides against the row'),
 (3, 'read a version, write WHERE version = it',   'INPUT',
     'carried into a WHERE - but the write fails visibly, so it is safe'),
 (4, 'read, choose a report, write nothing',       'no',
     'no write follows in the same operation'),
 (5, 'read a balance, write it into a ledger note','INPUT',
     'a quantity being written; the note is a claim about the world'),
 (6, 'write that a read happened',                 'no',
     'records the event, carries no value from it'),
 (7, 'read, then an IF that chooses to write',     'INPUT',
     'the conditional that chooses whether to write'),
 (8, 'CASE evaluated inside the UPDATE',           'no',
     'the same rule as 7, re-decided by the database');

select n, input, form, why from verdict order by n;

select input, count(*) from verdict group by input order by input;

\echo ''
\echo 'Four of eight. Note which four: the test is not "does it read before it'
\echo 'writes" - 3 and 5 read columns the write never touches, and 7 reads a'
\echo 'value that appears in no statement. The test is whether anything from'
\echo 'the read reaches the write, and a conditional counts.'
\echo ''
\echo 'Form 3 is worth separating from the others. It is an input and it is'
\echo 'safe, because a stale read makes the write match zero rows instead of'
\echo 'writing a wrong number. "Is it an input" and "is it dangerous" are two'
\echo 'questions, and the rewrite in form 2 answers the second one by'
\echo 'removing the first.'

drop schema readinput cascade;
