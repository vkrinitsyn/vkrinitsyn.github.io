-- 06-no-reversing-entry/setup.sql - an order, an outbox, and a mail gateway.
\set ON_ERROR_STOP on

drop table if exists sent_mail, outbox, "order" cascade;

create table "order" (
    id     bigserial primary key,
    email  text   not null,
    amount bigint not null
);

-- The outbox: a row, so it is covered by the same commit, the same replication
-- and the same backup as the order itself.
create table outbox (
    id      bigserial primary key,
    topic   text        not null,
    payload jsonb       not null,
    state   text        not null default 'queued',
    sent_at timestamptz
);

-- The external system. In this example it is written by a SEPARATE session,
-- because that is what makes it external: our transaction cannot roll back
-- another session's committed work, just as it cannot un-send an e-mail.
create table sent_mail (
    id      bigserial primary key,
    email   text        not null,
    subject text        not null,
    at      timestamptz not null default now()
);

select 'ready' as setup;
