-- 15-read-is-local/triggers.sql - what fires, and on what.
--
-- Illustrative: runs on any PostgreSQL. A cluster makes it interesting, but
-- the decisive part of it does not need one.
--
-- The chapter's claim is that a read of a replicated table is an ordinary
-- read of an ordinary local table, because nothing in the extension's
-- boundary fires on SELECT. The usual way to support that is two identical
-- EXPLAIN plans, which is explain.sql in this directory.
--
-- This file makes the stronger and cheaper argument first. A PostgreSQL
-- trigger CANNOT fire on SELECT - there is no such event in the trigger
-- system, on any version. So no amount of trigger-based machinery can touch
-- a read, and that is a property of the engine rather than a promise from
-- the extension.
--
-- Which is worth knowing precisely, because it narrows what is left to
-- check: see what-could-touch-a-read.sql.
--
-- Run: psql -f triggers.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== 1. the events a trigger can be declared on ==='
\echo ''
-- tgtype is a bitmask. The four event bits are the whole vocabulary, and
-- there is no fifth for a read.
select 'INSERT' as event, 4 as bit union all
select 'DELETE',             8 union all
select 'UPDATE',            16 union all
select 'TRUNCATE',          32
 order by 2;

\echo ''
\echo 'Four events. SELECT is not among them and never has been, so a read'
\echo 'cannot be intercepted this way at all. Try it:'
\echo ''

\set ON_ERROR_STOP off
create table if not exists probe_read (id int primary key);
create or replace function noop_trigger() returns trigger
    language plpgsql as $$ begin return new; end $$;

-- This is a syntax error, not a privilege problem or a version difference.
create trigger cannot_do_this
    after select on probe_read
    for each row execute function noop_trigger();
\set ON_ERROR_STOP on

\echo ''
\echo '=== 2. what is actually declared on the tables here ==='
\echo ''

select c.relname                                   as table_name,
       t.tgname                                    as trigger_name,
       case when (t.tgtype & 4)  <> 0 then 'yes' else '-' end as on_insert,
       case when (t.tgtype & 16) <> 0 then 'yes' else '-' end as on_update,
       case when (t.tgtype & 8)  <> 0 then 'yes' else '-' end as on_delete,
       case when (t.tgtype & 32) <> 0 then 'yes' else '-' end as on_truncate,
       case when (t.tgtype & 1)  <> 0 then 'row' else 'statement' end
                                                   as level,
       case when (t.tgtype & 2)  <> 0 then 'before' else 'after' end
                                                   as timing
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_namespace n on n.oid = c.relnamespace
 where not t.tgisinternal
   and n.nspname not in ('pg_catalog', 'information_schema')
 order by 1, 2;

\echo ''
\echo 'On a cluster node, a replicated table has a row trigger here with'
\echo 'yes in the insert, update and delete columns and a dash in nothing'
\echo 'that a read would use - because there is no such column.'
\echo ''
\echo '=== 3. the rest of the boundary ==='
\echo ''
-- Chapter 11 describes the extension's boundary as row triggers plus one
-- transaction callback plus a handful of SQL functions. The first is above.
-- The third is below. The second is not visible from SQL and fires when a
-- transaction ends, which is not a thing a SELECT does on its own.

select p.proname                                   as function_name,
       pg_get_function_identity_arguments(p.oid)   as arguments,
       l.lanname                                   as language,
       p.provolatile                               as volatility
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  join pg_language l on l.oid = p.prolang
 where p.proname like 'yt%'
 order by 1;

\echo ''
\echo 'These are functions a statement calls by name. A read that does not'
\echo 'name one does not call one, which is a different and much weaker'
\echo 'guarantee than the trigger argument above - but it is checkable, and'
\echo 'explain.sql is where it gets checked.'
\echo ''

drop table if exists probe_read;
drop function if exists noop_trigger();
