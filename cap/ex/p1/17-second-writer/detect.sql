-- 17-second-writer/detect.sql - the assumption nothing enforces, enforced.
--
-- Illustrative: the pattern and the constraint run on any PostgreSQL; the
-- cluster is what makes them interesting.
--
-- The chapter's most dangerous change:
--
--   Question 3's "one source" is an application property, and nothing in
--   the database enforces it: a new feature that writes `sessions` from a
--   background job, or a connection pool reconfigured to balance across
--   nodes, converts rows to two-source silently. The symptom is not an
--   error at the time of the change; it is rows blocked for manual
--   resolution later, under load, with no obvious cause. If a table is at
--   `nodes` count 0, the single-source assumption deserves a comment in the
--   schema and a line in the runbook.
--
-- A comment and a runbook line are what you write when the database cannot
-- help. This file is the argument that it can, in three steps of increasing
-- commitment:
--
--   1 RECORD      two columns, and the assumption becomes visible
--   2 DETECT      one query, and a routing change becomes a report
--   3 REFUSE      one check constraint, and it becomes an error at the
--                 moment it happens - which is the thing the chapter says
--                 is missing
--
-- Step 3 has a real cost and it is stated rather than buried.
--
-- Run: psql -f detect.sql

\set ON_ERROR_STOP off
\set VERBOSITY verbose
\pset null '-'

\echo ''
\echo '=== 1. record: two columns that say who wrote this row ==='
\echo ''
-- `first_by` is set by the default on INSERT and never touched again.
-- `last_by` is set explicitly on every write. Both are evaluated AT THE
-- ORIGIN - chapter 14's value-not-delta result is what makes this work: the
-- row image ships, so every node sees the origin's address rather than its
-- own. ex/p1/14-value-not-delta is where that is established, and this
-- pattern is useless if it is not true.

drop table if exists sessions;

create table sessions (
    client_id bigint      primary key,
    seen_at   timestamptz not null,
    first_by  inet        not null default inet_server_addr(),
    last_by   inet        not null default inet_server_addr()
);

-- The upsert an application actually writes. Note what it does NOT do:
-- it leaves `first_by` alone.
insert into sessions (client_id, seen_at) values (1, clock_timestamp())
on conflict (client_id) do update
   set seen_at = excluded.seen_at,
       last_by = inet_server_addr();

select client_id, first_by, last_by,
       first_by = last_by as still_single_source
  from sessions;

\echo ''
\echo '--> on one machine these are equal and the column looks pointless.'
\echo '    Run the same upsert from a second node and it stops being.'
\echo ''

\echo '=== 2. detect: one query, run on a schedule ==='
\echo ''
-- This is the report. A row where the inserting node and the last writing
-- node differ is a row question 3 was answered wrongly about - and the
-- answer changed without anybody editing a configuration.

select count(*)                                        as rows_total,
       count(*) filter (where first_by <> last_by)      as two_source_rows,
       count(distinct first_by)                         as distinct_inserters,
       count(distinct last_by)                          as distinct_updaters
  from sessions;

select client_id, first_by, last_by, seen_at
  from sessions
 where first_by <> last_by
 order by seen_at desc
 limit 20;

\echo ''
\echo '--> empty is the answer you want, and it is worth alarming on. The'
\echo '    chapter says the symptom of this change is "rows blocked for'
\echo '    manual resolution later, under load, with no obvious cause".'
\echo '    This query is the obvious cause, available before the load.'
\echo ''

\echo '=== 3. refuse: the constraint the chapter says does not exist ==='
\echo ''
-- And now the step the chapter stops short of. If one source is a
-- requirement, say so in the schema and let the database refuse the second
-- writer - at the origin, locally, before anything replicates.

alter table sessions
  add constraint single_source check (first_by = last_by);

\echo ''
\echo '-- the same node writing again: fine.'
insert into sessions (client_id, seen_at) values (1, clock_timestamp())
on conflict (client_id) do update
   set seen_at = excluded.seen_at,
       last_by = inet_server_addr();

select client_id, first_by, last_by from sessions;

\echo ''
\echo '-- and a second writer, simulated by writing an address that is not'
\echo '-- this one. On a cluster the second node does this by existing.'
update sessions
   set last_by = '203.0.113.7'::inet,
       seen_at = clock_timestamp()
 where client_id = 1;

\echo ''
\echo '--> expect 23514 check_violation. That is the error the chapter says'
\echo '    is missing: it arrives at the moment the routing changes, on the'
\echo '    node that changed it, naming the table - instead of arriving'
\echo '    later as a blocked row with no obvious cause.'
\echo ''

\echo '=== what step 3 costs, which is not nothing ==='
\echo ''
-- Four things, and a reader should decide rather than copy.
--
-- * A ROW BECOMES UNWRITABLE when its client legitimately moves to another
--   node. The constraint cannot tell a misconfiguration from a failover.
--   Every table that takes this needs a documented reset - for `sessions`
--   that is `delete from sessions where client_id = ?`, which is free
--   because a client signs in again. For a table where the row cannot be
--   discarded, this is the wrong tool.
--
-- * IT COSTS A COLUMN AND AN INDEX-FREE SCAN. Two inet columns is 2 x 7 or
--   2 x 19 bytes per row, on a table the chapter describes as "rewritten on
--   nearly every request". On the most voluminous table in a schema that is
--   a real decision and not a free safety net.
--
-- * IT DOES NOT CATCH THE FIRST WRITE. Two nodes inserting the same key
--   concurrently both set first_by = last_by, each from its own address, and
--   neither violates the check. What happens then is the cluster's
--   business: under `nodes` count 0 the copy with the higher subterm from
--   its own source wins and the row is blocked until the copies agree.
--   two-writers.sh is that case, and no constraint reaches it.
--
-- * IT IS A LOCAL CHECK ON A GLOBAL PROPERTY. It refuses a write whose
--   origin differs from the recorded one, which is a good proxy for "two
--   sources" and is not the same statement. A single application writing
--   through a proxy that changes address has not changed sources.
--
-- The honest summary: step 2 should be on every `nodes` count 0 table, and
-- step 3 on the ones whose rows can be discarded.

select conname                                         as constraint_name,
       pg_get_constraintdef(oid)                        as definition,
       'refuses a write whose origin differs from the inserting node'
                                                        as what_it_buys
  from pg_constraint
 where conrelid = 'sessions'::regclass
   and contype = 'c'
 order by 1;
