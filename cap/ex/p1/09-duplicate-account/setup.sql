-- 09-duplicate-account/setup.sql - one address, two accounts, six months on.
--
-- Illustrative. Chapter 09 is about the bill, and the bill for a duplicate
-- account is not the duplicate. It is everything that attached itself to both
-- halves while nobody noticed.
--
-- This builds the state a support engineer is actually handed: not two rows,
-- but two rows with history.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

drop table if exists invoice;
drop table if exists subscription;
drop table if exists permission;
drop table if exists preference;
drop table if exists login_session;
drop table if exists account;

create table account (
    id       bigint generated always as identity primary key,
    email    text not null,
    name     text not null,
    created  timestamptz not null
);

create table invoice (
    id         bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    cents      bigint not null,
    paid       boolean not null default false,
    issued     timestamptz not null
);

create table subscription (
    id         bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    plan       text not null,
    active     boolean not null,
    renews     date
);

create table permission (
    id         bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    verb       text not null
);

create table preference (
    account_id bigint primary key references account(id),
    locale     text not null,
    marketing  boolean not null
);

create table login_session (
    id         bigint generated always as identity primary key,
    account_id bigint not null references account(id),
    last_seen  timestamptz not null
);

-- The two accounts. Both created the same minute, by two requests that each
-- found no existing address - which is ../07-the-window/, counted.
insert into account (email, name, created) values
  ('dana@example.com', 'Dana Fletcher',  '2026-05-14 09:31:02+00'),
  ('dana@example.com', 'Dana R Fletcher','2026-05-14 09:31:02+00');

-- And six months of history, split between them, because both halves were
-- reachable: one by the sign-up link, one by the password reset.
insert into invoice (account_id, cents, paid, issued) values
  (1, 4900,  true,  '2026-06-01 00:00+00'),
  (1, 4900,  true,  '2026-07-01 00:00+00'),
  (1, 4900,  false, '2026-08-01 00:00+00'),
  (2, 12900, true,  '2026-06-14 00:00+00'),
  (2, 12900, true,  '2026-09-14 00:00+00');

insert into subscription (account_id, plan, active, renews) values
  (1, 'monthly-basic', true, '2026-12-01'),
  (2, 'annual-pro',    true, '2027-06-14');

insert into permission (account_id, verb) values
  (1, 'read'), (1, 'write'),
  (2, 'read'), (2, 'write'), (2, 'admin');

insert into preference (account_id, locale, marketing) values
  (1, 'en-GB', true),
  (2, 'en-US', false);

insert into login_session (account_id, last_seen) values
  (1, '2026-11-20 08:00+00'),
  (2, '2026-11-28 19:40+00');

select
    a.id, a.email, a.name,
    (select count(*) from invoice       i where i.account_id = a.id) as invoices,
    (select count(*) from subscription  s where s.account_id = a.id) as subs,
    (select count(*) from permission    p where p.account_id = a.id) as perms,
    (select count(*) from login_session l where l.account_id = a.id) as sessions
  from account a order by a.id;

\echo ''
\echo 'Two accounts. Five child tables. Nothing is broken yet, which is the'
\echo 'problem: every one of those rows is valid, and so is every foreign key.'
