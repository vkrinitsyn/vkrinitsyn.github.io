-- 06-invariants/invariants.sql - seven invariants, and seven refusals.
--
-- Illustrative: runs as printed on any PostgreSQL with btree_gist available.
-- Not run for the book.
--
--   psql -f invariants.sql
--
-- Each section declares the rule, then tries to break it. The errors below are
-- the expected output, not a crash: a refusal is the result.

\set ON_ERROR_STOP off
\pset null '-'
create extension if not exists btree_gist;

-- ------------------------------------------------- 1. one e-mail, one account
\echo '=== 1. one e-mail address, one account ==='
drop table if exists account cascade;
create table account (
    id    bigserial primary key,
    email text not null,
    -- Normalised, because "Alice@example.com" and "alice@example.com" are one
    -- address to the user and two to a naive unique constraint.
    constraint account_email_once unique (email)
);
create unique index account_email_ci on account (lower(email));

insert into account (email) values ('alice@example.com');
\echo '--- now the same address in different case (expect 23505)'
insert into account (email) values ('Alice@example.com');

-- ----------------------------------------------- 2. bookings do not overlap
\echo ''
\echo '=== 2. a booking does not overlap another for the same resource ==='
drop table if exists booking;
create table booking (
    id       bigserial primary key,
    room     text not null,
    during   tstzrange not null,
    exclude using gist (room with =, during with &&)
);

insert into booking (room, during) values
    ('ivory', tstzrange('2026-12-01 09:00+00', '2026-12-01 10:00+00'));
\echo '--- now an overlapping booking for the same room (expect 23P01)'
insert into booking (room, during) values
    ('ivory', tstzrange('2026-12-01 09:30+00', '2026-12-01 10:30+00'));
\echo '--- the same time in another room is fine'
insert into booking (room, during) values
    ('onyx', tstzrange('2026-12-01 09:30+00', '2026-12-01 10:30+00'));

-- --------------------------------- 3. a permission requires a membership
\echo ''
\echo '=== 3. a permission requires a membership ==='
-- The composite key is the point. A permission that references the membership
-- by (org, member) cannot outlive it; one that references a surrogate id
-- usually can, and that is how this invariant fails with nobody noticing.
drop table if exists permission;
drop table if exists membership;
create table membership (
    org    text not null,
    member text not null,
    primary key (org, member)
);
create table permission (
    org    text not null,
    member text not null,
    scope  text not null,
    primary key (org, member, scope),
    foreign key (org, member) references membership (org, member)
);

insert into membership values ('acme', 'alice');
insert into permission values ('acme', 'alice', 'read:ledger');
\echo '--- a permission for a non-member (expect 23503)'
insert into permission values ('acme', 'bob', 'read:ledger');
\echo '--- dropping the membership underneath the permission (expect 23503)'
delete from membership where org = 'acme' and member = 'alice';

-- ------------------------------ 4. exactly one active version of a config
\echo ''
\echo '=== 4. exactly one active version of a config ==='
-- Not expressible as a plain unique constraint. The partial index is the form
-- that works, and this is the invariant most often left to the application.
drop table if exists config_version;
create table config_version (
    fleet   text   not null,
    version int    not null,
    active  bool   not null default false,
    primary key (fleet, version)
);
create unique index one_active_per_fleet
    on config_version (fleet) where active;

insert into config_version values ('edge', 7, false), ('edge', 8, true);
\echo '--- activating a second version (expect 23505)'
update config_version set active = true where fleet = 'edge' and version = 7;
\echo '--- the correct move is one statement that does both'
update config_version set active = (version = 7) where fleet = 'edge';
select fleet, version, active from config_version order by version;

-- ----------------------------------------- 5. a slug belongs to one document
\echo ''
\echo '=== 5. a slug belongs to one document ==='
drop table if exists document;
create table document (
    id   bigserial primary key,
    slug text not null unique,
    body text not null
);

insert into document (slug, body) values ('autumn-sale', 'first');
\echo '--- a second document claiming the same slug (expect 23505)'
insert into document (slug, body) values ('autumn-sale', 'second');

-- ------------------------------------------- 6. stock does not go negative
\echo ''
\echo '=== 6. stock does not go negative ==='
drop table if exists stock;
create table stock (
    sku text primary key,
    on_hand int not null,
    constraint stock_not_negative check (on_hand >= 0)
);

insert into stock values ('widget', 1);
\echo '--- selling two of one (expect 23514)'
update stock set on_hand = on_hand - 2 where sku = 'widget';
\echo '--- the predicated form refuses with a row count instead, no error:'
update stock set on_hand = on_hand - 2 where sku = 'widget' and on_hand >= 2;
\echo '    (zero rows above means refused - chapter 03)'

-- ------------------------------------- 7. an invoice number is used once
\echo ''
\echo '=== 7. an invoice number is used once ==='
-- The sequence is a convenience, not the authority. The unique constraint is
-- the authority, which matters because sequences are not gapless and a
-- renumbering job will try to reuse one.
drop table if exists invoice;
create table invoice (
    number bigint primary key,
    issued date not null default current_date
);

insert into invoice (number) values (1001);
\echo '--- reusing the number (expect 23505)'
insert into invoice (number) values (1001);

\echo ''
\echo '=== what just happened ==='
\echo 'Six of the seven invariants above contain no amount at all. The seventh'
\echo 'is about a promise to a customer rather than about money. That is the'
\echo 'chapter claim, as a transcript.'
