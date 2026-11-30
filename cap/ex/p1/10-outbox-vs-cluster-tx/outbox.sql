-- 10-outbox-vs-cluster-tx/outbox.sql - the business change, written as an outbox.
--
-- Illustrative. One business change - an order is paid, and the warehouse has
-- to know - written the way the chapter says is actually correct: one commit,
-- with the record that an event is owed as a row in the same database.
--
-- Everything in this file is the outbox's cost. The business change is two
-- statements; the rest is the subsystem.
--
-- Run: psql -f outbox.sql

\set ON_ERROR_STOP on

drop schema if exists ob cascade;
create schema ob;
set search_path = ob, public;

create table orders (
    id      bigint primary key,
    state   text not null,
    paid_at timestamptz
);

create table outbox (
    id          bigint generated always as identity primary key,
    created     timestamptz not null default now(),
    topic       text not null,
    key         text not null,
    payload     jsonb not null,
    -- delivery state. Four columns that exist only because delivery is a
    -- separate concern from the commit.
    sent_at     timestamptz,
    attempts    int not null default 0,
    last_error  text,
    locked_by   text,
    locked_at   timestamptz
);

-- The hot path wants only the undelivered rows, and the table is
-- append-mostly, so the index is partial. On a busy system this index is the
-- difference between the worker scanning a day of history every second and
-- not.
create index outbox_pending on outbox (id) where sent_at is null;

insert into orders values (42, 'unpaid', null);

----------------------------------------------------------------------
-- THE BUSINESS CHANGE. Two statements, one commit. This is the part that
-- corresponds to the whole of cluster-tx.sql.
----------------------------------------------------------------------
begin;

  update orders set state = 'paid', paid_at = now() where id = 42;

  insert into outbox (topic, key, payload)
       values ('order.paid', '42',
               jsonb_build_object('order', 42, 'state', 'paid'));

commit;

select id, state from orders where id = 42;
select id, topic, key, sent_at, attempts from outbox order by id;

\echo ''
\echo 'One commit. The change and the record that an event is owed cannot'
\echo 'come apart, because they are rows in the same transaction. That is'
\echo 'the entire reason the outbox works, and ../10-dual-write-window/'
\echo 'enumerates the crash points to show it.'

----------------------------------------------------------------------
-- THE WORKER. A service, with its own deployment, lag metric and failure
-- mode - the first of the chapter's four honest costs.
----------------------------------------------------------------------
\echo ''
\echo '=== the worker: claim, deliver, mark ==='

-- Claim a batch. FOR UPDATE SKIP LOCKED is what lets two workers run
-- without coordinating; without it, a second worker blocks behind the
-- first and the whole design is single-threaded.
create function claim_batch(p_worker text, p_n int)
returns setof outbox language sql as $$
    update outbox set locked_by = p_worker, locked_at = now()
     where id in (select id from outbox
                   where sent_at is null
                     and (locked_at is null
                          or locked_at < now() - interval '1 minute')
                   order by id
                   limit p_n
                   for update skip locked)
    returning *;
$$;

select id, topic, key, locked_by from claim_batch('worker-1', 10);

-- Deliver. In a real worker this is a network call, and its result is the
-- one thing this whole design cannot make transactional - which is why the
-- next statement runs AFTER it and not with it.
\echo '  (the delivery itself happens here, outside any transaction)'

update outbox set sent_at = now(), attempts = attempts + 1
 where id in (select id from outbox where locked_by = 'worker-1');

select id, topic, sent_at is not null as delivered, attempts from outbox
 order by id;

\echo ''
\echo '=== the three remaining costs, as the queries that measure them ==='

-- COST 2: every consumer must be idempotent. That is a requirement on code
-- written by other teams, enforced by convention. What this database can do
-- is make the duplicate detectable: the key is stable, so a consumer can
-- refuse a repeat.
select
    'at-least-once' as guarantee,
    'the delivery succeeded and the mark did not' as how_a_duplicate_happens,
    'the consumer must refuse a repeat of (topic, key)' as whose_problem;

-- COST 3: the consumer's view trails. The lag is measurable, and measuring
-- it is not optional - it is the SLO this design has instead of a
-- guarantee.
select
    count(*)                                        as pending,
    coalesce(max(now() - created), interval '0')    as oldest_pending,
    count(*) filter (where attempts > 3)            as stuck
  from outbox where sent_at is null;

-- COST 4: the table is hot and append-mostly, and needs pruning - a second
-- job, with its own schedule and its own failure mode.
select
    count(*) filter (where sent_at < now() - interval '7 days') as prunable,
    count(*)                                                   as total_rows
  from outbox;

\echo ''
\echo 'Four costs, all honest, all the price of at-least-once. The chapter'
\echo 'does not count them against the outbox - it is the one on the list'
\echo 'that is correct - it counts them to answer the claim that the'
\echo 'application CAN carry the guarantee. What the outbox shows is'
\echo 'narrower: it carries the guarantee by putting the critical part back'
\echo 'inside a database transaction.'

drop schema ob cascade;
