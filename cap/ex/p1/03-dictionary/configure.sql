-- 03-dictionary/configure.sql - two tables, two rules, read back.
--
-- Illustrative: run on node 1 of a three-node lab.
--
--   psql -v two="$CFG_TWO" -v half="$CFG_HALF" -f configure.sql
--
-- The encoded values come from the operator tool. Writing one by hand is how a
-- table ends up behaving as something else (chapter 29's lint pass exists for
-- that reason).

\set ON_ERROR_STOP on

create table if not exists ledger (
    id       bigint primary key,
    account  bigint      not null,
    amount   bigint      not null,
    booked   timestamptz not null default now()
);

create table if not exists dictionary (
    sku      text primary key,
    price    bigint      not null,
    changed  timestamptz not null default now()
);

-- Something decides on the ledger inside a write, so conflicts are refused.
-- The ordinary answer: the origin plus one peer.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.ledger', :'two')
on conflict (module, name) do update set value = excluded.value;

-- The dictionary is read at every checkout and written once a quarter. A stale
-- read is a wrong price, so it takes the rare answer: a majority.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.dictionary', :'half')
on conflict (module, name) do update set value = excluded.value;

-- Read both rules back as the cluster resolves them, with the source of every
-- field that came from a fallback rather than from the row above. Measuring
-- against an assumed configuration is how a matrix becomes fiction.
select 'ledger' as tbl, x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.ledger'))
       as x(name text, module text, value text)
union all
select 'dictionary', x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.dictionary'))
       as x(name text, module text, value text)
 order by 1, 2;
