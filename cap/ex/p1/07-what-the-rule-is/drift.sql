-- 07-what-the-rule-is/drift.sql - the same question, asked twice, and diffed.
--
-- Illustrative. The chapter's §The schema as a reviewed artifact describes a
-- schema tool with "a snapshot that writes the live database's schema back out
-- as YAML so the declaration can be compared with reality".
--
-- This is the smallest honest version of that: the rule inventory as a
-- function, a table to keep snapshots in, and a diff. Nothing here is the
-- project's tool - it is the one property of it that this chapter needs, which
-- is that a rule set can be compared with a previous rule set and the
-- difference is a list of rows rather than an argument.
--
-- Run: psql -f drift.sql

\set ON_ERROR_STOP on

-- Everything this file creates lives in one schema it owns, so the last line
-- can take it all away again. In real use you keep both of these: the
-- function is the question and the table is the record of its answers.
drop schema if exists ruleaudit cascade;
create schema ruleaudit;
set search_path = ruleaudit, public;

create or replace function rule_inventory(p_schema text)
returns table (kind text, obj text, name text, rule text)
language sql stable as $$
    select
        case contype when 'p' then 'primary key'
                     when 'u' then 'unique'
                     when 'f' then 'foreign key'
                     when 'c' then case when contypid <> 0
                                        then 'domain check' else 'check' end
                     when 'x' then 'exclusion' end,
        case when contypid <> 0 then format_type(contypid, null)
             else conrelid::regclass::text end,
        conname,
        pg_get_constraintdef(oid)
      from pg_constraint
     where connamespace = p_schema::regnamespace
       and contype in ('p', 'u', 'f', 'c', 'x')
  union all
    select 'unique (index only)', i.tablename, i.indexname, i.indexdef
      from pg_indexes i
     where i.schemaname = p_schema
       and i.indexdef like 'CREATE UNIQUE INDEX%'
       and not exists (select 1 from pg_constraint c
                        where c.connamespace = p_schema::regnamespace
                          and c.conname = i.indexname)
  union all
    select 'not null', c.oid::regclass::text, a.attname,
           a.attname || ' IS NOT NULL'
      from pg_attribute a join pg_class c on c.oid = a.attrelid
     where c.relnamespace = p_schema::regnamespace and c.relkind = 'r'
       and a.attnum > 0 and not a.attisdropped and a.attnotnull
  union all
    select 'trigger', t.tgrelid::regclass::text, t.tgname,
           pg_get_triggerdef(t.oid)
      from pg_trigger t join pg_class c on c.oid = t.tgrelid
     where c.relnamespace = p_schema::regnamespace and not t.tgisinternal
  union all
    select 'row policy', p.polrelid::regclass::text, p.polname,
           coalesce(pg_get_expr(p.polqual, p.polrelid), 'USING true')
      from pg_policy p join pg_class c on c.oid = p.polrelid
     where c.relnamespace = p_schema::regnamespace
$$;

create table rule_snapshot (
    label   text not null,
    taken   timestamptz not null default now(),
    kind    text not null,
    obj     text not null,
    name    text not null,
    rule    text not null,
    primary key (label, obj, name, kind)
);

----------------------------------------------------------------------
-- A worked drift. Point it at ../07-four-kinds/schema.sql's schema if you
-- have run that; otherwise this makes its own small one.
----------------------------------------------------------------------
drop schema if exists drifty cascade;
create schema drifty;

create table drifty.account (
    id    bigint generated always as identity primary key,
    email text not null,
    constraint account_one_email unique (email)
);
create table drifty.stock (
    sku   text primary key,
    qty   integer not null check (qty >= 0)
);

-- BEFORE.
insert into rule_snapshot (label, kind, obj, name, rule)
select 'before', kind, obj, name, rule from rule_inventory('drifty');

----------------------------------------------------------------------
-- Now something happens. Two of these three are the kind of change a
-- migration is reviewed for. One is the kind that happens at a prompt
-- during an incident and is never spoken of again.
----------------------------------------------------------------------
alter table drifty.stock drop constraint stock_qty_check;        -- the prompt
alter table drifty.account add column verified boolean not null default false;
create unique index account_one_verified
    on drifty.account (email) where verified;

-- AFTER.
insert into rule_snapshot (label, kind, obj, name, rule)
select 'after', kind, obj, name, rule from rule_inventory('drifty');

----------------------------------------------------------------------
-- The diff.
----------------------------------------------------------------------
\echo ''
\echo '=== what changed ==='

select
    case when b.name is null then 'ADDED'
         when a.name is null then 'REMOVED'
         else 'CHANGED' end                   as change,
    coalesce(a.kind, b.kind)                   as kind,
    coalesce(a.obj,  b.obj)                    as obj,
    coalesce(a.name, b.name)                   as name,
    coalesce(a.rule, b.rule)                   as rule
  from (select * from rule_snapshot where label = 'after')  a
  full join
       (select * from rule_snapshot where label = 'before') b
    on a.kind = b.kind and a.obj = b.obj and a.name = b.name
 where a.name is null or b.name is null or a.rule <> b.rule
 order by change, kind, obj, name;

\echo ''
\echo '=== and the one line that matters ==='

select
    count(*) filter (where change = 'ADDED')   as rules_added,
    count(*) filter (where change = 'REMOVED') as rules_removed
  from (
    select case when b.name is null then 'ADDED'
                when a.name is null then 'REMOVED'
                else 'CHANGED' end as change
      from (select * from rule_snapshot where label = 'after')  a
      full join
           (select * from rule_snapshot where label = 'before') b
        on a.kind = b.kind and a.obj = b.obj and a.name = b.name
     where a.name is null or b.name is null or a.rule <> b.rule
  ) d;

\echo ''
\echo 'A removed rule is the event worth an alarm. Nothing else in a system'
\echo 'reports it: the application still compiles, the tests still pass, the'
\echo 'schema file in the repository still says the rule is there, and the'
\echo 'data quietly starts to contain exceptions nobody has counted.'
\echo ''
\echo 'This query is three minutes of work and it is the difference between'
\echo 'finding that out tonight and finding it out from a report that does'
\echo 'not balance.'

drop schema drifty cascade;
drop schema ruleaudit cascade;      -- in real use, this is the line you omit
