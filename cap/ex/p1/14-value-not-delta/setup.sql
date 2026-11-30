-- 14-value-not-delta/setup.sql - one row with a number on it.
--
-- Illustrative: needs a cluster of three or more nodes.
--
-- Run: psql -f setup.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool, never hand-written'
  \quit
\endif

drop table if exists accounts;
create table accounts (
    id      int    primary key,
    amount  bigint not null,
    -- Not part of the mechanism: it records which node's backend ran the
    -- statement, so the end state says where the arithmetic happened.
    last_by text
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.accounts', :'two')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.accounts'))
       as x(name text, module text, value text)
 order by 1;

insert into accounts (id, amount) values (7, 80);

\echo ''
\echo 'ready. Row 7, amount 80. Run this on ONE node.'
