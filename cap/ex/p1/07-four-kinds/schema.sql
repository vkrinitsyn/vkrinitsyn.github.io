-- 07-four-kinds/schema.sql - the chapter's six rules, in the language that
-- executes.
--
-- Illustrative. Six business rules, each written three times: as an English
-- sentence, as the constraint that enforces it, and as the application code
-- somebody writes instead. The third one is a comment because it is the one
-- that cannot be written here - it is not a property of the data.
--
-- Four kinds of constraint appear: UNIQUE, FOREIGN KEY, CHECK, EXCLUDE. Two
-- of the six rules need an index feature rather than a plain constraint, and
-- those two are the ones people do not know exist.
--
-- Run: psql -f schema.sql

\set ON_ERROR_STOP on

drop schema if exists fourkinds cascade;
create schema fourkinds;
set search_path = fourkinds, public;

create extension if not exists btree_gist;   -- needed by rule 4


----------------------------------------------------------------------
-- RULE 1.  An e-mail address identifies one account.
--
-- The application version:
--     SELECT id FROM account WHERE lower(email) = lower($1);
--     if nothing found: INSERT INTO account ...
-- What it misses: two requests in the same instant both find nothing
-- and both insert. Counted in ../07-the-window/.
----------------------------------------------------------------------
create table account (
    id       bigint generated always as identity primary key,
    email    text not null,
    created  timestamptz not null default now()
);

create unique index account_one_email on account (lower(email));
--      ^ KIND: unique. On an expression, so Alice@ and alice@ are one address.
--        Note it is an INDEX, not a constraint - it will not appear in
--        pg_constraint. ../07-what-the-rule-is/ is about why that matters.


----------------------------------------------------------------------
-- RULE 2.  A permission belongs to a membership that exists.
--
-- The application version: check the membership exists, then grant.
-- What it misses: the membership is deleted between the check and the
-- grant.
----------------------------------------------------------------------
create table membership (
    id       bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    team     text not null
);

create table permission (
    id            bigint generated always as identity primary key,
    membership_id bigint not null
                  references membership(id) on delete cascade,
    verb          text not null
);
--      ^ KIND: foreign key. ON DELETE CASCADE states what happens to the
--        permission when the membership goes, which is a second business
--        decision the application version usually leaves unmade.


----------------------------------------------------------------------
-- RULE 3.  A quantity is not negative.
--
-- The application version: validate the input, and validate the
-- decrement. What it misses: a second decrement, concurrent, each
-- valid on its own. Demonstrated in ../../p1/03-read-then-write/.
----------------------------------------------------------------------
create table stock (
    sku      text primary key,
    qty      integer not null,
    constraint stock_qty_not_negative check (qty >= 0)
);
--      ^ KIND: check. Evaluated on the row being written, every time,
--        by every writer. It is also the one kind that CANNOT be
--        deferred - see ../07-override/.


----------------------------------------------------------------------
-- RULE 4.  Two bookings of one room do not overlap.
--
-- The application version: query for overlapping rows, then insert.
-- What it misses: the overlapping row is inserted by someone else
-- between the query and the insert. Raced in ../07-exclusion/.
--
-- There is no way to write this check in application code without
-- reading every potentially conflicting row AND preventing anyone else
-- from inserting one while you decide. Which is to say: there is no way
-- to write it in application code.
----------------------------------------------------------------------
create table booking (
    id       bigint generated always as identity primary key,
    room     text not null,
    during   tstzrange not null,
    guest    text not null,
    constraint booking_no_overlap
        exclude using gist (room with =, during with &&)
);
--      ^ KIND: exclusion. Enforces that no two rows satisfy a predicate
--        PAIRWISE: same room, overlapping range. It needs a GiST index,
--        which is what btree_gist is for - gist indexes ranges natively
--        but needs that extension to index the plain text room beside it.


----------------------------------------------------------------------
-- RULE 5.  An invoice number is used once.
--
-- The application version: a counter in the application, or a UUID.
-- What it misses: the counter is not transactional, and a UUID is not
-- an invoice number anybody can read aloud.
----------------------------------------------------------------------
create sequence invoice_no_seq;

create table invoice (
    invoice_no bigint primary key default nextval('invoice_no_seq'),
    account_id bigint not null references account(id),
    cents      bigint not null check (cents > 0)
);
--      ^ KIND: unique (as a primary key). The sequence gives a readable
--        number; the key makes "once" true. Note the two halves: a
--        sequence alone is not the rule, because a sequence can be
--        reset and its value can be supplied by hand.


----------------------------------------------------------------------
-- RULE 6.  Exactly one active version per fleet.
--
-- The application version: "we always deactivate before activating."
-- What it misses: the deactivation and the activation are two
-- statements, and a crash lands between them.
----------------------------------------------------------------------
create table fleet_version (
    id        bigint generated always as identity primary key,
    fleet_id  bigint not null,
    version   text not null,
    active    boolean not null default false
);

create unique index fleet_one_active
    on fleet_version (fleet_id) where active;
--      ^ KIND: unique, partial. The WHERE clause is the whole trick: the
--        index contains only the active rows, so uniqueness applies to
--        them alone and the history keeps as many inactive versions as it
--        likes. Like rule 1 this is an INDEX and not a constraint.
--
--        It enforces "at most one". "Exactly one" needs a second rule -
--        and that second rule is not expressible as a constraint on this
--        table at all, which is the first honest limit in the chapter's
--        §Where the argument fails. The closest thing is a deferred
--        constraint trigger counting the fleet's active rows at commit.


----------------------------------------------------------------------
-- What was just declared, by kind.
----------------------------------------------------------------------
select
    case contype
      when 'u' then 'unique'
      when 'p' then 'unique (primary key)'
      when 'f' then 'foreign key'
      when 'c' then 'check'
      when 'x' then 'exclusion'
      else contype::text
    end                                   as kind,
    conrelid::regclass::text              as "table",
    conname                               as name,
    pg_get_constraintdef(oid)             as definition
from pg_constraint
where connamespace = 'fourkinds'::regnamespace
order by kind, "table", name;

-- And the two rules that are NOT in that list, because they are indexes:
select
    'unique (index only)'  as kind,
    tablename              as "table",
    indexname              as name,
    indexdef               as definition
from pg_indexes
where schemaname = 'fourkinds'
  and indexdef like 'CREATE UNIQUE INDEX%'
  and indexname not in (
      select conname from pg_constraint
      where connamespace = 'fourkinds'::regnamespace)
order by "table", name;

\echo ''
\echo 'Six rules. Four kinds of constraint, plus two unique INDEXES that no'
\echo 'query of pg_constraint will ever show you. A rule inventory that reads'
\echo 'one catalogue misses a third of this schema.'
