-- 15-read-is-local/what-could-touch-a-read.sql - the remaining routes.
--
-- Illustrative: runs on any PostgreSQL. A cluster makes the answers
-- interesting; the enumeration is the same either way.
--
-- triggers.sql establishes that a trigger cannot fire on SELECT, which
-- removes the obvious route. This file is the follow-up question a sceptical
-- reader should ask next: then what IS left?
--
-- Five routes by which a read could become more than a local read, and what
-- each one looks like from SQL:
--
--   1 a rule or a view rewriting the query        pg_rewrite - checkable
--   2 a row security policy adding a predicate    pg_policies - checkable
--   3 a generated or default expression that
--     calls a function during a read              it cannot - a read
--                                                 evaluates no defaults
--   4 a planner or executor hook in the
--     extension's shared library                  NOT checkable from SQL
--   5 a lock the writer holds, or buffers the
--     writer is competing for                     pg_locks, pg_stat_* -
--                                                 checkable while it happens
--
-- Four of the five can be answered here. The fourth cannot, and saying so is
-- the point: the chapter's claim is supported by the boundary chapter 11
-- describes plus the plans in explain.sql, and not by this file ruling
-- everything out.
--
-- Run: psql -f what-could-touch-a-read.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== 1. rules and views: is this table what it says it is? ==='
\echo ''
-- A SELECT rule on a table turns a read into whatever the rule says. The
-- `_RETURN` rule is how a view is implemented, so a plain table should show
-- nothing here at all.

select c.relname                       as object,
       c.relkind                       as kind,
       r.rulename                      as rule_name,
       case r.ev_type
         when '1' then 'SELECT' when '2' then 'UPDATE'
         when '3' then 'INSERT' when '4' then 'DELETE' end as on_event,
       case when r.rulename = '_RETURN' and c.relkind in ('v', 'm')
            then 'the view itself - expected'
            when r.rulename = '_RETURN'
            then 'A SELECT RULE ON A TABLE - look at this'
            else 'rewrites a write' end as reading
  from pg_rewrite r
  join pg_class c on c.oid = r.ev_class
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname not in ('pg_catalog', 'information_schema')
 order by 1, 3;

\echo ''
\echo '=== 2. row security: is a predicate being added to every read? ==='
\echo ''

select n.nspname || '.' || c.relname    as table_name,
       c.relrowsecurity                 as rls_enabled,
       c.relforcerowsecurity            as forced_for_owner,
       count(p.polname)                 as policies
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  left join pg_policy p on p.polrelid = c.oid
 where c.relkind = 'r'
   and n.nspname not in ('pg_catalog', 'information_schema')
 group by 1, 2, 3
having c.relrowsecurity or count(p.polname) > 0
 order by 1;

\echo ''
\echo '(no rows above means no table here adds a predicate to a read. Part 3'
\echo 'is where row security becomes a subject in its own right.)'
\echo ''
\echo '=== 3. defaults and generated columns are a write-time thing ==='
\echo ''
-- Listed for completeness, because a reader who has seen a generated column
-- may wonder. A default is evaluated on INSERT and a stored generated column
-- on INSERT and UPDATE. Neither is evaluated on a read, so a function call
-- hiding in one cannot reach the read path.

select c.relname                                   as table_name,
       a.attname                                   as column_name,
       case when a.attgenerated = 's' then 'generated, stored'
            when d.adbin is not null  then 'has a default'
            else '-' end                           as kind,
       pg_get_expr(d.adbin, d.adrelid)             as expression,
       'evaluated on write only'                   as when_evaluated
  from pg_attribute a
  join pg_class c on c.oid = a.attrelid
  join pg_namespace n on n.oid = c.relnamespace
  left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
 where c.relkind = 'r'
   and a.attnum > 0 and not a.attisdropped
   and n.nspname not in ('pg_catalog', 'information_schema')
   and (a.attgenerated <> '' or d.adbin is not null)
 order by 1, 2;

\echo ''
\echo '=== 4. the route this file cannot check ==='
\echo ''
\echo 'A shared library loaded into the backend may install planner and'
\echo 'executor hooks, and those are invisible from SQL. What IS visible:'
\echo ''

select name,
       setting,
       case when setting = '' then 'nothing loaded this way'
            else 'these libraries can install hooks' end as reading
  from pg_settings
 where name in ('shared_preload_libraries',
                'session_preload_libraries',
                'local_preload_libraries')
 order by 1;

\echo ''
\echo 'The extension is in that list on a cluster node, and no query here can'
\echo 'say whether it hooks the planner. What supports the chapter instead is'
\echo 'chapter 11 naming the boundary - row triggers, one transaction'
\echo 'callback, a handful of SQL functions - plus the two identical plans in'
\echo 'explain.sql. An identical plan with identical buffer counts is weak'
\echo 'evidence about hooks and strong evidence about effects, which is the'
\echo 'thing a reader actually cares about.'
\echo ''
\echo '=== 5. the route that is real, and is not about the read path ==='
\echo ''
-- The one way a read on this system genuinely slows down because of
-- replication: a writer is holding something the reader needs, or competing
-- for the same buffers. That is PostgreSQL's ordinary behaviour and not a
-- read-path cost, but it is what an operator will actually see.
--
-- Run this WHILE a write is in flight for it to show anything.

select l.locktype,
       l.mode,
       l.granted,
       a.state,
       a.wait_event_type,
       a.wait_event,
       left(coalesce(a.query, ''), 60)             as query_head
  from pg_locks l
  join pg_stat_activity a on a.pid = l.pid
 where l.pid <> pg_backend_pid()
   and l.relation is not null
 order by l.granted, 1, 2
 limit 40;

\echo ''
\echo '(empty on an idle database. Run it during a write-heavy pgbench to'
\echo 'see the only read-side cost replication really imposes, and note that'
\echo 'it is a cost of the WRITES, which chapters 14, 16 and 18 price.)'
