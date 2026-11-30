-- 08-find-the-inputs/seed.sql - give the classifier something to classify.
--
-- Illustrative. find.sql reads pg_stat_statements, which contains whatever
-- this database happens to have run. On a fresh one that is nothing useful, so
-- this file runs eight writes of known classes first.
--
-- Six should come back "near side" and two "SUSPECT". One of the two suspects
-- is in fact safe, and one of the six near-side rows is in fact a read-as-input
-- write that the classifier cannot see. Both errors are deliberate: a filter
-- that is honest about its false positives and false negatives is worth more
-- than one that claims to be a verdict.
--
-- Run: psql -f seed.sql -f find.sql

\set ON_ERROR_STOP on

drop schema if exists seeded cascade;
create schema seeded;
set search_path = seeded, public;

create table account (
    id       bigint primary key,
    balance  bigint not null,
    version  integer not null default 1,
    tier     text not null default 'standard',
    seen_at  timestamptz
);
create table ledger (
    id         bigint generated always as identity primary key,
    account_id bigint not null,
    delta      bigint not null,
    note       text
);

insert into account (id, balance) select g, 1000 from generate_series(1, 50) g;

select pg_stat_statements_reset();

-- 1. near side, truly: the database re-reads and re-decides.
update account set balance = balance - 30 where id = 1 and balance >= 30;

-- 2. near side, truly: a CASE over the row's own columns.
update account set tier =
    case when balance > 500 then 'premium' else 'standard' end where id = 2;

-- 3. near side, truly: a timestamp from the server's own clock.
update account set seen_at = now() where id = 3;

-- 4. near side, truly: an increment.
update account set version = version + 1 where id = 4;

-- 5. near side, truly: two columns, both self-referencing.
update account set balance = balance - 1, version = version + 1 where id = 5;

-- 6. near side by the classifier, AND READ-AS-INPUT IN FACT.
--    The value 970 was computed by an application that read 1000. The
--    classifier sees "balance = balance" at the start of the expression and
--    waves it through. A false negative, kept on purpose.
update account set balance = balance * 0 + 970 where id = 6;

-- 7. SUSPECT, correctly: a parameter assigned to a column.
prepare pay (bigint, bigint) as
    update account set balance = $2 where id = $1;
execute pay (7, 970);

-- 8. SUSPECT by the classifier, AND SAFE IN FACT.
--    Optimistic locking: the read value is carried into the WHERE, so a
--    stale read writes zero rows instead of a wrong number. A false
--    positive, kept on purpose.
prepare bump (bigint, integer, bigint) as
    update account set balance = $3, version = version + 1
     where id = $1 and version = $2;
execute bump (8, 1, 970);

deallocate pay;
deallocate bump;

-- And a write to a different table carrying a read value, which is form 5
-- of ../08-read-as-input/test.sql. The classifier will not report it at
-- all: it looks only at UPDATEs, because almost every INSERT assigns
-- parameters and including them would mark the entire workload a suspect.
-- A blind spot, named rather than hidden.
insert into ledger (account_id, delta, note) values (9, -30, 'balance was 1000');

\echo ''
\echo 'Eight writes recorded. Now run find.sql, and check two rows against'
\echo 'the comments in this file: the one marked near side that is really an'
\echo 'input, and the one marked SUSPECT that is really safe.'
