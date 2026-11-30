-- 07-override/setup.sql - a schema with an override path built in.
--
-- Illustrative. The chapter's second honest limit: "A constraint with no
-- documented override path produces a worse outcome than the rule it enforces:
-- someone disables it in production and forgets to re-enable it."
--
-- So the override is declared here, in the schema, with the audit table it
-- writes to. It is not a thing somebody improvises at 2 a.m.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

create extension if not exists btree_gist;

drop table if exists correction_log;
drop table if exists booking;
drop table if exists account;
drop table if exists legacy_account;
drop table if exists stock;

----------------------------------------------------------------------
-- Rules that CAN be deferred: UNIQUE, PRIMARY KEY, FOREIGN KEY, EXCLUDE.
--
-- DEFERRABLE INITIALLY IMMEDIATE costs nothing in normal operation - the
-- constraint is still checked after every statement - and it means the
-- override exists without anyone having to alter a table under pressure.
----------------------------------------------------------------------
create table account (
    id      bigint generated always as identity primary key,
    email   text not null,
    note    text,
    constraint account_one_email unique (email)
        deferrable initially immediate
);

create table booking (
    id      bigint generated always as identity primary key,
    room    text not null,
    during  tstzrange not null,
    guest   text not null,
    constraint booking_no_overlap
        exclude using gist (room with =, during with &&)
        deferrable initially immediate
);

----------------------------------------------------------------------
-- A rule that CANNOT be deferred: CHECK. PostgreSQL accepts no DEFERRABLE
-- clause on CHECK or NOT NULL. That is not a gap in this example, it is a
-- property of the kind, and limits.sql shows what to do instead.
----------------------------------------------------------------------
create table stock (
    sku     text primary key,
    qty     integer not null,
    constraint stock_qty_not_negative check (qty >= 0)
);

----------------------------------------------------------------------
-- The audit table. An override that is not recorded is indistinguishable
-- from a bug, six months later, to whoever finds the row.
--
-- Its own two CHECK constraints are the point: the audit table enforces
-- the quality of the audit the same way everything else here enforces
-- everything else.
----------------------------------------------------------------------
create table correction_log (
    id          bigint generated always as identity primary key,
    at          timestamptz not null default now(),
    actor       text not null default session_user,
    rule_name   text not null,
    target      text not null,
    ticket      text not null,
    reason      text not null,
    check (length(reason) >= 20),       -- "fix" is not a reason
    check (ticket ~ '^[A-Z]+-[0-9]+$')  -- and neither is "asked on the phone"
);

----------------------------------------------------------------------
-- Two starting states.
--
-- account: clean, and the rule holds. This is the table the LEGITIMATE
--          override acts on - swap.sql.
--
-- legacy_account: duplicates that predate the rule, and therefore NO
--          constraint, because PostgreSQL will not let you add one to a
--          table that already violates it. This is the table where the
--          honest answer is to narrow the rule, not to turn it off -
--          narrow-the-rule.sql.
----------------------------------------------------------------------
insert into account (email, note) values
    ('alice@example.com', 'the account alice uses'),
    ('bob@example.com',   'the account bob uses');

create table legacy_account (
    id      bigint generated always as identity primary key,
    email   text not null,
    note    text,
    legacy  boolean not null default false
);

insert into legacy_account (email, note) values
    ('carol@example.com', 'signed up 2019, the real one'),
    ('carol@example.com', 'signed up 2019, a duplicate from the old import'),
    ('dave@example.com',  'fine');

insert into stock values ('widget', 10);

select 'account' as "table", count(*) as rows, 'constraint holds' as state
  from account
union all
select 'legacy_account', count(*), 'two rows share an address, no constraint'
  from legacy_account
union all
select 'correction_log', count(*), 'empty - nothing has been overridden yet'
  from correction_log;
