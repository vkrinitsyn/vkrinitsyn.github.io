-- 06-signup/setup.sql - the five tables a sign-up touches.
-- Illustrative: plain PostgreSQL.
\set ON_ERROR_STOP on

drop table if exists welcome_job, audit_entry, settings, profile, account cascade;

create table account (
    id    bigserial primary key,
    email text not null unique,
    state text not null default 'pending'
);
create table profile (
    account_id bigint primary key references account (id),
    name       text   not null
);
create table settings (
    account_id bigint primary key references account (id),
    locale     text   not null default 'en'
);
create table audit_entry (
    id         bigserial primary key,
    account_id bigint      not null references account (id),
    what       text        not null,
    at         timestamptz not null default now()
);
create table welcome_job (
    id         bigserial primary key,
    account_id bigint not null references account (id),
    state      text   not null default 'queued'
);

select 'five empty tables' as setup;
