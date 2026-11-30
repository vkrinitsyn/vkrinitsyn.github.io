-- 12-subterm-order/setup.sql - a table whose apply order is readable afterwards.
--
-- Illustrative: needs a cluster of three or more nodes.
--
-- The chapter's claim is that every node applies transactions in subterm
-- order. To check it, the order each node applied in has to be visible on
-- that node after the fact, without trusting any log and without asking the
-- cluster what it thinks it did.
--
-- An append-only table gives it for free. PostgreSQL appends new rows to the
-- heap, so for a freshly truncated table with no updates and no deletes,
-- `order by ctid` IS the order this node inserted them in - which on a
-- replica is the order it applied them in. The caveat is real and is in the
-- README: the moment anything updates or deletes a row, free space gets
-- reused and ctid stops meaning arrival.
--
-- The primary key is (origin, n) rather than a sequence, so no node needs to
-- coordinate with another to pick an id, and the key says who wrote it and
-- which of its writes it was. That keeps the example about ordering and
-- nothing else.
--
-- Run: psql -f setup.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool. Hand-written encodings'
  \echo 'are how a table ends up behaving as something other than it reads.'
  \quit
\endif

drop table if exists ordered_write;

create table ordered_write (
    origin  text   not null,       -- which node issued it
    n       int    not null,       -- which of that node's writes it was
    at      timestamptz not null default clock_timestamp(),
    primary key (origin, n)
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.ordered_write', :'two')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.ordered_write'))
       as x(name text, module text, value text)
 order by 1;

-- The same table, for the second question this example asks. Here rows ARE
-- updated, so ctid means nothing on it - and nothing in one-key.sql reads
-- ctid. It is about the third number under the subterm, not about order of
-- arrival.
drop table if exists one_key;

create table one_key (
    k text primary key,
    v text not null
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.one_key', :'two')
on conflict (module, name) do update set value = excluded.value;

insert into one_key (k, v) values ('x', 'initial');

\echo ''
\echo 'ready. Run this on ONE node only; the tables replicate to the rest.'
