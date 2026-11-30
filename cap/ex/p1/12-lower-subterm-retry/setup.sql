-- 12-lower-subterm-retry/setup.sql - one row two nodes will fight over.
--
-- Illustrative: needs a cluster of three or more nodes.
--
-- Run: psql -f setup.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool. An encoding written by'
  \echo 'hand is how a table ends up behaving as something else - chapter 29.'
  \quit
\endif

drop table if exists ledger;

create table ledger (
    id       int    primary key,
    balance  bigint not null,
    -- Not part of the mechanism. It makes the end state readable: who touched
    -- the row last, and in which attempt.
    last_by  text,
    attempts int    not null default 0
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.ledger', :'two')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.ledger'))
       as x(name text, module text, value text)
 order by 1;

insert into ledger (id, balance) values (1, 1000);

\echo ''
\echo 'ready. Balance 1000 on row 1. Run this on ONE node only.'
