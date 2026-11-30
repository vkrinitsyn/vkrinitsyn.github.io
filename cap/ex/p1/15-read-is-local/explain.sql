-- 15-read-is-local/explain.sql - the same query, twice.
--
-- Illustrative: needs a cluster. Run on any node.
--
-- The chapter: "a read of a replicated table is an ordinary read of an
-- ordinary local table. The same planner chooses the same index, the same
-- buffers answer, the same visibility rules apply, and no byte leaves the
-- machine."
--
-- Two tables with identical contents and identical indexes, one configured
-- for replication and one not, and the same query against each. The plans
-- should be indistinguishable apart from the relation name, and the buffer
-- counts should match.
--
-- The honest caveat up front: this compares two tables on one node, which is
-- not quite the claim. A reader could object that the table is replicated and
-- the read still local - so what is really being tested is whether the
-- extension does anything on the read path, and triggers.sql is the stronger
-- version of that argument.
--
-- Run: psql -f explain.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool, never hand-written'
  \quit
\endif

\echo '=== setup: two tables, same shape, same rows, same indexes ==='

drop table if exists synced;
drop table if exists plain;

create table synced (
    id      bigint primary key,
    tenant  int    not null,
    note    text   not null,
    at      timestamptz not null
);
create table plain (like synced including all);

-- Identical contents, from the same generator, in the same order.
insert into synced (id, tenant, note, at)
select g,
       g % 500,
       'row ' || g,
       timestamptz '2026-01-01 00:00:00+00' + (g || ' seconds')::interval
  from generate_series(1, 200000) g;

insert into plain select * from synced;

create index synced_tenant_at on synced (tenant, at);
create index plain_tenant_at  on plain  (tenant, at);

-- Only one of the two is replicated. That is the only difference.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.synced', :'two')
on conflict (module, name) do update set value = excluded.value;

analyze synced;
analyze plain;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.synced'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo '=== the trigger lists, side by side ==='
\echo ''
-- This is the table to look at before the plans. The replicated table should
-- carry a row trigger for insert, update and delete; the plain one should
-- carry none. Neither can carry one for a read, because no such thing exists.

select c.relname                                      as table_name,
       count(t.tgname)                                as triggers,
       coalesce(string_agg(t.tgname, ', '), '-')      as names
  from pg_class c
  left join pg_trigger t
         on t.tgrelid = c.oid and not t.tgisinternal
 where c.relname in ('synced', 'plain')
 group by 1
 order by 1;

\echo ''
\echo '=== warm both caches, so the comparison is about plans ==='
-- A cold read of one and a warm read of the other would differ by the disk,
-- which is not what is being measured. Two passes each, and the EXPLAINs
-- below are the third.
select count(*) from synced where tenant = 42;
select count(*) from plain  where tenant = 42;
select count(*) from synced where tenant = 42;
select count(*) from plain  where tenant = 42;

\echo ''
\echo '=== the query, against the replicated table ==='
\echo ''
explain (analyze, buffers, verbose, costs off, timing off)
select id, note, at
  from synced
 where tenant = 42
   and at >= timestamptz '2026-01-01 00:00:00+00'
 order by at
 limit 20;

\echo ''
\echo '=== the same query, against the plain table ==='
\echo ''
explain (analyze, buffers, verbose, costs off, timing off)
select id, note, at
  from plain
 where tenant = 42
   and at >= timestamptz '2026-01-01 00:00:00+00'
 order by at
 limit 20;

\echo ''
\echo '=== and the timing, over enough repeats to mean something ==='
\echo ''
-- One EXPLAIN ANALYZE is a single sample, and the chapter is explicit that
-- its own read column does not sort because the differences are inside the
-- spread between single samples. So: many runs, and the median.

create temporary table read_timing (which text, ms double precision);

do $$
declare
    i int;
    t0 timestamptz;
    n bigint;
begin
    for i in 1..200 loop
        t0 := clock_timestamp();
        select count(*) into n from synced
         where tenant = (i % 500) and at >= timestamptz '2026-01-01 00:00:00+00';
        insert into read_timing
             values ('synced', extract(epoch from clock_timestamp() - t0) * 1000);

        t0 := clock_timestamp();
        select count(*) into n from plain
         where tenant = (i % 500) and at >= timestamptz '2026-01-01 00:00:00+00';
        insert into read_timing
             values ('plain', extract(epoch from clock_timestamp() - t0) * 1000);
    end loop;
end $$;

select which,
       count(*)                                               as runs,
       round(min(ms)::numeric, 4)                             as min_ms,
       round((percentile_cont(0.5) within group (order by ms))::numeric, 4)
                                                              as median_ms,
       round((percentile_cont(0.95) within group (order by ms))::numeric, 4)
                                                              as p95_ms,
       round(max(ms)::numeric, 4)                             as max_ms
  from read_timing
 group by 1
 order by 1;

\echo ''
\echo 'What to compare, in this order:'
\echo ''
\echo '  1. the trigger lists. One table has write triggers, the other has'
\echo '     none, and neither has anything a read would reach.'
\echo '  2. the two plans. Same node types, same index, same row counts.'
\echo '  3. the Buffers lines. Same shared hits means the same pages'
\echo '     answered, which is the strongest single line in the output.'
\echo '  4. the medians, LAST. If they differ by less than the gap between'
\echo '     each median and its own p95, the difference is the spread and'
\echo '     not the extension - which is what the chapter says about its own'
\echo '     read column, where nodes=0 came out FASTER than plain PostgreSQL.'
\echo '     A read that is twice as fast for having replication added to it'
\echo '     is the tell that the column is measuring noise.'
