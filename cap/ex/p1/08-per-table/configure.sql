-- 08-per-table/configure.sql - chapter 05's three groups, set in one go.
--
-- Illustrative. The chapter maps its rule onto three groups of tables and says
-- where each lands. This is that mapping as rows in the cluster's own
-- configuration table, with the effective value read back for each one.
--
--   entity-local    neither trigger, once reads are moved inside writes
--                   -> the near side, the cheap setting, and it scales
--   reference       trigger two every time: everyone reads it, so everyone
--                   must agree -> the far side, affordable because the
--                   writes are rare
--   cross-boundary  trigger two by construction, often trigger one as well
--                   -> the far side, paid for deliberately
--
-- Requires: a running cluster node, because yt_config and yt_info are the
-- cluster's. Nothing here is useful on a plain PostgreSQL.
--
-- Run:
--   psql -v cheap="$CFG_CHEAP" -v wide="$CFG_WIDE" -v strict="$CFG_STRICT" \
--        -f configure.sql
--
-- The encoded values come from the operator tool, as in
-- ../03-dictionary/configure.sql. Writing one by hand is how a table ends up
-- behaving as something else, which is what chapter 29's lint pass exists for.
--
--   CFG_CHEAP    nodes = 0           eventual on read, strong on write
--   CFG_WIDE     half                a majority must agree
--   CFG_STRICT   half, at_least 2, sc  a majority, a floor, strong reads

\set ON_ERROR_STOP on

\if :{?cheap} \else
  \echo 'STOP: pass -v cheap=... -v wide=... -v strict=... from the tool'
  \quit
\endif

----------------------------------------------------------------------
-- The tables, by group.
----------------------------------------------------------------------
create table if not exists order_line (          -- entity-local
    id          bigint generated always as identity primary key,
    customer_id bigint not null,
    sku         text not null,
    qty         integer not null check (qty > 0)
);

create table if not exists session_state (       -- entity-local
    session_id  uuid primary key,
    customer_id bigint not null,
    payload     jsonb not null,
    seen_at     timestamptz not null default now()
);

create table if not exists price_list (          -- reference
    sku         text primary key,
    cents       bigint not null check (cents >= 0),
    changed     timestamptz not null default now()
);

create table if not exists tax_rate (            -- reference
    region      text primary key,
    basis_point integer not null check (basis_point between 0 and 10000)
);

create table if not exists ledger_entry (        -- cross-boundary
    id          bigint generated always as identity primary key,
    account_id  bigint not null,
    delta       bigint not null,
    transfer_id uuid
);

create table if not exists account_balance (     -- cross-boundary
    account_id  bigint primary key,
    cents       bigint not null check (cents >= 0)
);

----------------------------------------------------------------------
-- The rules. Module 'A' is the consistency module; the name is the fully
-- qualified table; the value is the setting. Resolution happens at read
-- time against a sparse store, so a table with no row of its own takes
-- whatever the defaults above it say - which is why the entity-local rows
-- below are written anyway: an explicit cheap setting is a decision, and
-- an absent row is an assumption.
----------------------------------------------------------------------
insert into public.yt_config (module, name, value) values
  ('A', '.' || current_database() || '.public.order_line',      :'cheap'),
  ('A', '.' || current_database() || '.public.session_state',   :'cheap'),
  ('A', '.' || current_database() || '.public.price_list',      :'wide'),
  ('A', '.' || current_database() || '.public.tax_rate',        :'wide'),
  ('A', '.' || current_database() || '.public.ledger_entry',    :'strict'),
  ('A', '.' || current_database() || '.public.account_balance', :'strict')
on conflict (module, name) do update set value = excluded.value;

----------------------------------------------------------------------
-- Read every one of them back as the cluster resolves it, with the source
-- of each field. A field that came from a fallback is a field nobody chose,
-- and measuring against an assumed configuration is how a matrix becomes
-- fiction.
----------------------------------------------------------------------
\echo ''
\echo '=== the effective value per table, with the source of each field ==='

with t(grp, tbl) as (values
    ('1 entity-local',   'order_line'),
    ('1 entity-local',   'session_state'),
    ('2 reference',      'price_list'),
    ('2 reference',      'tax_rate'),
    ('3 cross-boundary', 'ledger_entry'),
    ('3 cross-boundary', 'account_balance'))
select
    t.grp,
    t.tbl,
    x.name   as field,
    x.value  as effective,
    x.module as source
  from t,
       lateral json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || t.tbl))
       as x(name text, module text, value text)
 order by t.grp, t.tbl, x.name;

\echo ''
\echo '=== and the same thing as the decision it encodes ==='

with t(grp, tbl, trigger_fired, why) as (values
    ('1 entity-local', 'order_line', 'neither',
     'writes are disjoint between customers; reads moved inside writes'),
    ('1 entity-local', 'session_state', 'neither',
     'one owner, no invariant with anything else'),
    ('2 reference', 'price_list', 'two',
     'read at every checkout, so everyone must agree on it'),
    ('2 reference', 'tax_rate', 'two',
     'same, and wrong here is a wrong invoice rather than a wrong page'),
    ('3 cross-boundary', 'ledger_entry', 'one and two',
     'a transfer touches two accounts that may live on two nodes'),
    ('3 cross-boundary', 'account_balance', 'one and two',
     'a balance is read, decided on, and written; and it is shared'))
select grp, tbl, trigger_fired, why from t order by grp, tbl;

\echo ''
\echo 'The reference row is the one that makes this pay. It needs the widest'
\echo 'agreement in the cluster and asks for it a handful of times a day, so'
\echo 'the 16 ms write and the flat concurrency curve are charged against'
\echo 'almost no traffic. A cluster with ONE setting cannot make that trade:'
\echo 'it must weaken the price list or price every order line at the price'
\echo 'list cost.'
