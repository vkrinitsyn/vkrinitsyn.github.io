-- 07-what-the-rule-is/inventory.sql - ask the running database what its rules
-- currently are.
--
-- Illustrative. The chapter: "There is no single diff that changes the rule, no
-- review that sees all of it, and no way to ask the running system what the
-- rule currently is." This file is the question, asked of a database. The
-- answer is one result set, and no application can produce it about itself.
--
-- It is written against a schema name so it can be pointed at anything:
--
--   psql -v schema=public   -f inventory.sql
--   psql -v schema=fourkinds -f inventory.sql     (../07-four-kinds/schema.sql)
--
-- Run: psql -f inventory.sql

\set ON_ERROR_STOP on
\if :{?schema} \else \set schema public \endif

\echo '=== every rule in schema' :'schema' '==='

-- SIX places a rule can live. A query of pg_constraint alone finds three of
-- them, which is why so many "constraint inventories" are wrong.
with
constraints as (
    select
        case contype when 'p' then '1 primary key'
                     when 'u' then '2 unique'
                     when 'f' then '3 foreign key'
                     when 'c' then '4 check'
                     when 'x' then '5 exclusion'
                     else '9 ' || contype::text end  as kind,
        conrelid::regclass::text                     as "table",
        conname                                      as name,
        pg_get_constraintdef(oid)                    as rule,
        case when condeferrable then
                 case when condeferred then 'deferred' else 'deferrable' end
             else 'immediate' end                    as override
      from pg_constraint
     where connamespace = :'schema'::regnamespace
       and contype in ('p', 'u', 'f', 'c', 'x')
),
-- (1) Unique INDEXES that are not constraints: expression indexes and
--     partial indexes cannot be table constraints, so pg_constraint has
--     never heard of them. They are rules all the same.
unique_indexes as (
    select
        '2 unique (index only)'          as kind,
        i.tablename                      as "table",
        i.indexname                      as name,
        i.indexdef                       as rule,
        'immediate'                      as override
      from pg_indexes i
     where i.schemaname = :'schema'
       and i.indexdef like 'CREATE UNIQUE INDEX%'
       and not exists (select 1 from pg_constraint c
                        where c.connamespace = :'schema'::regnamespace
                          and c.conname = i.indexname)
),
-- (2) NOT NULL. The most common rule in any schema and the one nobody
--     counts. In PostgreSQL 17 and earlier it is not a row in
--     pg_constraint at all; it is a column attribute.
not_nulls as (
    select
        '0 not null'                     as kind,
        (c.oid::regclass)::text          as "table",
        a.attname                        as name,
        a.attname || ' IS NOT NULL'      as rule,
        'immediate'                      as override
      from pg_attribute a
      join pg_class c on c.oid = a.attrelid
     where c.relnamespace = :'schema'::regnamespace
       and c.relkind = 'r'
       and a.attnum > 0
       and not a.attisdropped
       and a.attnotnull
),
-- (3) Triggers. Where every rule that is not expressible as a constraint
--     ends up, including the deferred constraint triggers that enforce
--     "exactly one" and anything temporal.
triggers as (
    select
        '6 trigger'                            as kind,
        t.tgrelid::regclass::text              as "table",
        t.tgname                               as name,
        pg_get_triggerdef(t.oid)               as rule,
        case when t.tgdeferrable then 'deferrable'
             else 'immediate' end              as override
      from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
     where c.relnamespace = :'schema'::regnamespace
       and not t.tgisinternal
),
-- (4) Row-level security. A rule about who may see or write a row, which is
--     as much a business rule as any other and lives nowhere near the rest.
policies as (
    select
        '7 row policy'                   as kind,
        (p.polrelid::regclass)::text     as "table",
        p.polname                        as name,
        coalesce(pg_get_expr(p.polqual, p.polrelid), 'USING true')
            || ' / ' ||
        coalesce(pg_get_expr(p.polwithcheck, p.polrelid), 'WITH CHECK -')
                                         as rule,
        'immediate'                      as override
      from pg_policy p
      join pg_class c on c.oid = p.polrelid
     where c.relnamespace = :'schema'::regnamespace
),
-- (5) Domains. A rule attached to a type rather than to a column, so it is
--     enforced on every column of that type, present and future.
domains as (
    select
        '8 domain check'                 as kind,
        format_type(t.oid, null)         as "table",
        c.conname                        as name,
        pg_get_constraintdef(c.oid)      as rule,
        'immediate'                      as override
      from pg_constraint c
      join pg_type t on t.oid = c.contypid
     where c.connamespace = :'schema'::regnamespace
       and c.contype = 'c'
       and c.contypid <> 0
)
select * from constraints
union all select * from unique_indexes
union all select * from not_nulls
union all select * from triggers
union all select * from policies
union all select * from domains
order by "table", kind, name;


\echo ''
\echo '=== the same thing as a count, which is the number to watch ==='

select kind, count(*) as rules from (
    select case contype when 'p' then 'primary key'
                        when 'u' then 'unique (constraint)'
                        when 'f' then 'foreign key'
                        when 'c' then case when contypid <> 0
                                           then 'domain check'
                                           else 'check' end
                        when 'x' then 'exclusion' end                as kind
      from pg_constraint
     where connamespace = :'schema'::regnamespace
       and contype in ('p','u','f','c','x')
    union all
    select 'unique (index only)' from pg_indexes i
     where i.schemaname = :'schema'
       and i.indexdef like 'CREATE UNIQUE INDEX%'
       and not exists (select 1 from pg_constraint c
                        where c.connamespace = :'schema'::regnamespace
                          and c.conname = i.indexname)
    union all
    select 'not null' from pg_attribute a join pg_class c on c.oid = a.attrelid
     where c.relnamespace = :'schema'::regnamespace and c.relkind = 'r'
       and a.attnum > 0 and not a.attisdropped and a.attnotnull
    union all
    select 'trigger' from pg_trigger t join pg_class c on c.oid = t.tgrelid
     where c.relnamespace = :'schema'::regnamespace and not t.tgisinternal
    union all
    select 'row policy' from pg_policy p join pg_class c on c.oid = p.polrelid
     where c.relnamespace = :'schema'::regnamespace
) r
where kind is not null
group by kind
order by rules desc, kind;

\echo ''
\echo 'That number has four properties worth naming:'
\echo '  it is exact - not a sample, not a convention, not a wiki page;'
\echo '  it is current - it describes the database as it is right now;'
\echo '  it is complete - every writer is subject to every row of it;'
\echo '  it is diffable - run it before and after a migration.'
\echo ''
\echo 'Ask the same question of a rule that lives in application code and'
\echo 'there is no query, no count, and no way to know when the answer'
\echo 'changed. That asymmetry is the chapter, in one result set.'
