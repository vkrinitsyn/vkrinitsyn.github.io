-- 17-six-tables/schema.sql - the chapter's schema, as a migration.
--
-- Illustrative: the DDL runs on any PostgreSQL; configure.sql needs a
-- cluster.
--
-- Six tables, chosen because between them they cover every shape the
-- level decision has. The constraints are not decoration: question 1 asks
-- whether a constraint on this table must hold across rows on different
-- nodes, and that question cannot be answered about a schema whose
-- constraints are in the application.
--
-- Run: psql -f schema.sql

\set ON_ERROR_STOP on

drop table if exists postings;
drop table if exists accounts;
drop table if exists sessions;
drop table if exists products;
drop table if exists events;
drop table if exists patients;
drop table if exists rates;

-- `accounts`, `postings` - a balance and the entries that move it, with a
-- check that the balance never goes negative. Written by the application
-- from any node; read by the owner and by reports.
--
-- The check is WITHIN one account's rows, which is why question 1 is `no`
-- for this table and why it does not need two-phase commit. And it is in
-- the database rather than in the application, which is chapter 03's claim
-- and the reason question 2's `yes` is survivable: the value the
-- transaction read is not a promise, so the constraint has to be.
create table accounts (
    id        bigint      primary key,
    balance   bigint      not null,
    last_seen timestamptz,
    constraint balance_not_negative check (balance >= 0)
);

create table postings (
    id         bigint      primary key,
    account_id bigint      not null references accounts (id),
    amount     bigint      not null,
    at         timestamptz not null default clock_timestamp(),
    constraint amount_not_zero check (amount <> 0)
);

create index postings_account on postings (account_id, at);

-- `sessions` - one row per signed-in client, rewritten on nearly every
-- request, read by the node that wrote it. No sequence and no foreign key:
-- the client id comes from outside, and a reference to `accounts` would
-- make every sign-in touch the ledger table, which is the chapter's fourth
-- row arriving by the back door.
create table sessions (
    client_id bigint      primary key,
    seen_at   timestamptz not null
);

-- `products` - the catalogue. One back-office path writes it; every node
-- reads it constantly. Nobody computes a new price from the price they just
-- read, so question 2 is `no` - a human does that, outside the transaction.
create table products (
    sku       text        primary key,
    price     numeric(12, 2) not null,
    descr     text        not null,
    available boolean     not null default true,
    constraint price_not_negative check (price >= 0)
);

-- `events` - append-only, high volume, nobody reads it online on any node.
-- A warehouse consumes it later, which is what makes question 6 `no`.
--
-- uuid rather than a sequence, deliberately: a cluster number per insert on
-- the most voluminous write in the schema is the wrong thing to buy, and at
-- `none` there is no cluster number to buy anyway.
create table events (
    id      uuid        primary key default gen_random_uuid(),
    at      timestamptz not null default clock_timestamp(),
    kind    text        not null,
    payload jsonb       not null default '{}'::jsonb
);

-- `patients` - records that must stay inside one jurisdiction. The column
-- is not the mechanism: it records the intent, and the mechanism is the
-- placement rule chapter 20 sets out. A check constraint cannot keep a row
-- on a machine.
create table patients (
    id           bigint      primary key,
    jurisdiction text        not null,
    record       jsonb       not null,
    constraint jurisdiction_known
        check (jurisdiction in ('eu', 'uk', 'us', 'ca'))
);

-- `rates` - the table every transaction multiplies by. Written by an
-- operator, monthly; read by every node on every write.
create table rates (
    pair           text           primary key,
    rate           numeric(18, 8) not null,
    effective_from timestamptz    not null,
    constraint rate_positive check (rate > 0)
);

\echo ''
\echo '=== the constraints, which is what question 1 is about ==='
\echo ''
-- Every constraint in this schema is satisfiable by looking at one row, or
-- at rows that a foreign key already ties to one parent. None of them spans
-- two rows that could be placed on different nodes. That is why all six
-- tables answer question 1 `no`, and questions.py has the consequence: the
-- only question whose `yes` forces two-phase commit is never exercised by
-- the worked schema.

select c.conrelid::regclass                      as table_name,
       c.conname                                 as constraint_name,
       case c.contype when 'c' then 'check'
                      when 'f' then 'foreign key'
                      when 'p' then 'primary key'
                      when 'u' then 'unique'
                      when 'x' then 'exclusion' end as kind,
       pg_get_constraintdef(c.oid)               as definition
  from pg_constraint c
  join pg_class t on t.oid = c.conrelid
  join pg_namespace n on n.oid = t.relnamespace
 where n.nspname = 'public'
   and t.relname in ('accounts', 'postings', 'sessions', 'products',
                     'events', 'patients', 'rates')
 order by 1, 3, 2;

\echo ''
\echo 'Read that list with question 1 in hand: "must a constraint on this'
\echo 'table hold across rows that live on different nodes?" Every row'
\echo 'above is answerable from one row, or from rows a foreign key ties to'
\echo 'one parent. Nothing here spans two rows that could sit on different'
\echo 'machines - which is the chapter claiming a yes is "rarer than it'
\echo 'sounds", in a form that can be checked rather than believed.'
