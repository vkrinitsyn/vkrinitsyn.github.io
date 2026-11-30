-- 01-classification/classify.sql - the judgement, written down as rows.
--
-- Illustrative: run on any node of a cluster after schema.sql, with the four
-- encoded rule values passed in. They come from the operator tool:
--
--   ytctl --encode-table-cfg ...        -> CHEAP   (origin commits alone)
--   ytctl --encode-table-cfg ...        -> TWO     (origin plus one peer)
--   ytctl --encode-table-cfg ...        -> HALF    (a majority)
--   ytctl --encode-table-cfg ...        -> ZONED   (placed, no majority asked)
--
--   psql -v cheap="$CHEAP" -v two="$TWO" -v half="$HALF" -v zoned="$ZONED" \
--        -f classify.sql
--
-- Chapter 16 says which fields those four values set and what each refuses;
-- chapter 17 walks the same six-table decision end to end. Nothing here writes
-- an encoded value by hand.

\set ON_ERROR_STOP on

-- The decision, as data. One row per table, so the judgement is reviewable
-- before it is applied - and so the next person can see why, not just what.
create temporary table decision (
    tbl      text primary key,
    class    text not null,
    rule     text not null,          -- which of the four values below
    because  text not null
);

insert into decision values
 ('account',       'ledger',     'half',  'a balance is an input to its own update'),
 ('posting',       'ledger',     'half',  'two rows must sum, and they are read back'),
 ('order_state',   'ledger',     'two',   'one writer per order; two copies is enough'),

 ('cart',          'session',    'cheap', 'a refused write is the only failure that shows'),
 ('cart_item',     'session',    'cheap', 'same, and it is written on every tap'),
 ('session_token', 'session',    'cheap', 'written once, read locally, expires anyway'),
 ('feature_flag',  'session',    'cheap', 'per customer, so one writer per row'),

 ('product',       'catalogue',  'two',   'rarely written; a stale name is harmless'),
 ('price',         'catalogue',  'half',  'a stale price at checkout is a refund'),
 ('tax_rate',      'catalogue',  'half',  'a stale rate is a regulator, not a refund'),
 ('country',       'catalogue',  'two',   'a dictionary that changes once a decade'),

 ('event',         'telemetry',  'cheap', 'nothing decides on it inside a write'),
 ('audit',         'telemetry',  'cheap', 'the record is the point; agreement is not'),

 ('patient',       'residency',  'zoned', 'rows may not leave their jurisdiction'),
 ('patient_note',  'residency',  'zoned', 'follows its patient, by the same rule');

-- How the fifteen fell out. Claim 2 on one schema: the expensive rule is bought
-- by name, for a minority.
select rule, count(*) as tables, string_agg(tbl, ', ' order by tbl) as which
  from decision group by rule order by count(*) desc;

-- The residency pair goes first, because placement is decided before the
-- commit level: a zoned table asking for a majority is refused where the row is
-- written (chapter 20), so the order of these two statements is not cosmetic.
insert into public.yt_config (module, name, value)
select 'A', '.' || current_database() || '.public.' || tbl,
       case rule when 'zoned' then :'zoned' end
  from decision where rule = 'zoned'
    on conflict (module, name) do update set value = excluded.value;

insert into public.yt_config (module, name, value)
select 'A', '.' || current_database() || '.public.' || tbl,
       case rule when 'cheap' then :'cheap'
                 when 'two'   then :'two'
                 when 'half'  then :'half' end
  from decision where rule <> 'zoned'
    on conflict (module, name) do update set value = excluded.value;

-- Read every rule back as the cluster resolves it, with the source of each
-- field. A table whose timeout came from a cluster default says so here, which
-- is the difference chapter 16 insists on between a stored and an effective
-- value.
select d.tbl, d.class, x.name, x.value
  from decision d,
       json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || d.tbl))
         as x(name text, module text, value text)
 order by d.tbl, x.name;
