-- 11-deploy-gate/verify-db.sql - slot 2 of the four: verify the database.
--
-- Illustrative: needs a cluster, or at least the database a roll left behind.
-- NOT RUN. No output is shown anywhere in this directory.
--
-- READ THIS FIRST, because it is the whole caveat of this directory.
--
-- The four checks below are the author's, written for ONE DATABASE. The
-- article that names them names three failures to look for - locks,
-- constraints, uniqueness - and says to read the logs and the recorded version
-- besides. That is a design position and worked practice, under the product's
-- older name, with no cluster and no replication anywhere in it.
--
-- NO SOURCE SAYS WHAT VERIFYING THE DATABASE CONSISTS OF ACROSS SIX NODES, and
-- no source says what a CI should do with four nodes answering well and two
-- not. So this file is run once per node by db.yml, and the aggregation - the
-- question of what the job should decide when the nodes disagree - is left
-- open on purpose rather than answered by an invention. The rows it prints are
-- a person's to read.
--
--   psql -X -h "$NODE" -d app -v ON_ERROR_STOP=1 -f verify-db.sql
--
-- It writes nothing, takes no lock of its own worth naming, and is safe to run
-- under traffic.

\echo
\echo '1. the recorded version - which version and revision is THIS node on?'

-- The article's "check the logs and the version, by the journal". On a cluster
-- the history table is per node: this answer is about the node connected to
-- and no other, which is the first place the single-database frame shows.
select version, source, source_type, ok, executed_on
  from public.sge_history
 where ok
 order by id desc
 limit 10;

select distinct script_tag as revision
  from public.sge_history
 where ok and script_tag is not null and script_tag <> ''
 order by 1 desc;

\echo
\echo '2. the roll itself - did every node reach yt:done, and is anything halted?'

-- Not the article's: this half is the cluster's own, and it is the one check
-- here that is about more than one node. An operator's row has an empty
-- target; a node's own row names itself.
select coalesce(nullif(target, ''), '(operator)') as target, version, msg
  from public.sge_history
 where msg like 'yt:%'
 order by id desc
 limit 20;

select count(*) as blocking_rows
  from public.sge_history
 where msg like 'yt:failed%';

\echo
\echo '3. locks - is anything waiting, and on whom?'

-- The article's first named failure: "waiting on a lock". Its own remedy is a
-- quick restart of the application to release it, or killing the blocking
-- process - one process falls over rather than the whole application. On a
-- cluster that advice is untested and this query only reports.
select w.pid as waiting_pid,
       w.wait_event_type, w.wait_event,
       left(w.query, 60) as waiting_query,
       b.pid as blocking_pid,
       left(b.query, 60) as blocking_query,
       now() - w.query_start as waiting_for
  from pg_stat_activity w
  join unnest(pg_blocking_pids(w.pid)) as bp(pid) on true
  join pg_stat_activity b on b.pid = bp.pid
 where w.wait_event_type = 'Lock'
 order by w.query_start;

\echo
\echo '4. constraints - is any constraint on the database NOT VALID?'

-- The article's second named failure. A constraint added NOT VALID is not
-- enforced against the rows already there, so a migration that left one
-- behind has deferred its own failure to the VALIDATE that follows.
select n.nspname as schema, c.conrelid::regclass as relation,
       c.conname as constraint_name, c.contype, pg_get_constraintdef(c.oid) as definition
  from pg_constraint c
  join pg_namespace n on n.oid = c.connamespace
 where not c.convalidated
 order by 1, 2, 3;

\echo
\echo '5. uniqueness - is any index invalid, or any unique index not ready?'

-- The article's third named failure. In PostgreSQL a CREATE INDEX that failed
-- part way, including a unique index that met a duplicate, can leave the index
-- behind marked invalid: it is not used for queries and not enforced, and
-- nothing but a query like this one says so.
select n.nspname as schema, i.indrelid::regclass as relation,
       i.indexrelid::regclass as index_name,
       i.indisunique as is_unique, i.indisvalid as is_valid, i.indisready as is_ready
  from pg_index i
  join pg_class c on c.oid = i.indexrelid
  join pg_namespace n on n.oid = c.relnamespace
 where not i.indisvalid or not i.indisready
 order by 1, 2, 3;

\echo
\echo 'Nothing above is a verdict. Four of the five are one node answering'
\echo 'about itself; the fifth, section 2, is the only one that is about the'
\echo 'cluster. What a CI should conclude when the nodes disagree is not'
\echo 'written down anywhere, and is not decided here.'
