-- 04-ambiguous-error/setup-unique.sql - round 2: the same, declared.
--
-- One line of difference, and it is the line that resolves the ambiguity.
\set ON_ERROR_STOP on

drop table if exists payment;
create table payment (
    id      bigserial primary key,
    intent  text        not null unique,   -- <- the whole difference
    amount  bigint      not null,
    paid_at timestamptz not null default now()
);

select 'round 2: intent is unique' as setup;
