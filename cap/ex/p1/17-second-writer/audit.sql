-- 17-second-writer/audit.sql - which tables the assumption applies to.
--
-- Illustrative: needs a cluster node.
--
-- The chapter asks for "a line in the runbook". A line in a runbook is a
-- memory, and a memory of which tables are at `nodes` count 0 is exactly
-- the kind of thing that is right when it is written and wrong six months
-- later. This produces the list instead.
--
-- Two populations, and the difference between them is the finding:
--
--   A  every table with a module A configuration row on this node
--   B  of those, the ones whose EFFECTIVE level is `nodes` count 0
--
-- B is the set of tables whose correctness rests on an application property
-- that nothing in the database enforces. It should be short, and every
-- table in it should be one somebody chose.
--
-- Run: psql -f audit.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo ''
\echo '=== every table with a configuration row, and its effective level ==='
\echo ''

with configured as (
    -- The stored rows, with the leading dot and the database name stripped
    -- back to a schema-qualified name. The name shape is chapter 16's
    -- §Where the argument fails: one lookup used the name without the dot
    -- and every field silently fell back to a default. This query is
    -- written against the shape the row actually has rather than against
    -- the shape it ought to have.
    select name                                        as stored_name,
           regexp_replace(name, '^\.' || current_database() || '\.', '')
                                                       as qualified
      from public.yt_config
     where module = 'A'
       and name like '.' || current_database() || '.%'
),
present as (
    select c.stored_name,
           c.qualified,
           to_regclass(c.qualified) is not null        as table_exists
      from configured c
),
levels as (
    select p.stored_name,
           p.qualified,
           p.table_exists,
           (select string_agg(x.name || '=' || x.value, ' ' order by x.name)
              from json_to_recordset(yt_info('a:' || current_database()
                                             || '.' || p.qualified))
                   as x(name text, module text, value text)
             where x.name ilike '%commit%' or x.name ilike '%node%'
                or x.name ilike '%count%'  or x.name ilike '%sequential%'
           )                                           as effective
      from present p
)
select qualified                                       as table_name,
       table_exists,
       coalesce(effective, 'NOTHING IN EFFECT')        as effective_level
  from levels
 order by 1;

\echo ''
\echo 'Two things to read before the levels themselves:'
\echo ''
\echo '  * a `false` in table_exists is a configuration row for a table'
\echo '    that is not here. Harmless and worth tidying - unless the table'
\echo '    is in another database, which `db_source` allows, in which case'
\echo '    it is correct and this query cannot tell the two apart.'
\echo '  * "NOTHING IN EFFECT" beside a row that exists is the chapter 16'
\echo '    failure: a row written and not read. That is the one to chase'
\echo '    before reading anything below it.'
\echo ''

\echo '=== and the population the single-source assumption rests on ==='
\echo ''
-- `nodes` count 0 is the level whose safety is an application property.
-- Every table in this list is one where a connection pool change or a new
-- background job silently converts rows to two-source, and where the
-- symptom arrives later as a blocked row.

with configured as (
    select regexp_replace(name, '^\.' || current_database() || '\.', '')
                                                       as qualified
      from public.yt_config
     where module = 'A'
       and name like '.' || current_database() || '.%'
),
levels as (
    select c.qualified,
           (select string_agg(x.name || '=' || x.value, ' ' order by x.name)
              from json_to_recordset(yt_info('a:' || current_database()
                                             || '.' || c.qualified))
                   as x(name text, module text, value text)
           )                                           as all_fields
      from configured c
)
select qualified                                       as table_name,
       all_fields,
       'single source is an APPLICATION property here'  as what_rests_on_it,
       case when to_regclass(qualified) is null then '-'
            when exists (
              select 1 from pg_attribute a
               where a.attrelid = to_regclass(qualified)
                 and a.attname in ('first_by', 'last_by')
                 and not a.attisdropped)
            then 'detect.sql pattern present'
            else 'no detector - see detect.sql' end     as detector
  from levels
 where all_fields is not null
   and all_fields !~* 'none'
   and (all_fields ~* 'count=0' or all_fields ~* 'nodes.*0')
 order by 1;

\echo ''
\echo 'If that list is empty, either no table is at `nodes` count 0 - which'
\echo 'is possible and means this file has nothing to say - or the field'
\echo 'names in the filter above do not match this build. Check one table'
\echo 'by hand against the first query before concluding the list is empty:'
\echo 'a pattern match over field names is the weakest part of this file,'
\echo 'and an empty result from a wrong pattern looks exactly like an empty'
\echo 'result from a well-configured cluster.'
\echo ''
\echo 'For each table that IS in the list, the chapter asks for two things:'
\echo 'a comment in the schema saying the assumption, and a line in the'
\echo 'runbook. detect.sql argues for a third - a constraint - and states'
\echo 'what it costs.'
