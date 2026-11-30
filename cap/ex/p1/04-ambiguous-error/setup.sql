-- 04-ambiguous-error/setup.sql - round 1: the business identity is NOT declared.
--
-- Illustrative: plain PostgreSQL. The application knows that `intent` identifies
-- one payment request; the database does not.
\set ON_ERROR_STOP on

drop table if exists payment;
create table payment (
    id      bigserial primary key,
    intent  text        not null,     -- the request's own id. Not unique here.
    amount  bigint      not null,
    paid_at timestamptz not null default now()
);

select 'round 1: no unique key on intent' as setup;
