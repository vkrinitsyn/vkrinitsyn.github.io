-- 06-prepared/inspect.sql - the record, the locks, and the blocked writer.
--
-- Illustrative. Run from any session, including a fresh one after a restart.
\set ON_ERROR_STOP on
\pset null '-'

\echo '=== the record ==='
select gid, prepared, owner, database from pg_prepared_xacts order by prepared;

\echo ''
\echo '=== what it holds - note that pid is null: there is no backend ==='
select l.locktype, l.relation::regclass as rel, l.mode, l.granted,
       l.pid, l.transactionid, x.gid
  from pg_locks l
  left join pg_prepared_xacts x
         on x.transaction = l.transactionid
 where l.pid is null
    or l.transactionid in (select transaction from pg_prepared_xacts)
 order by l.locktype, l.mode;

\echo ''
\echo '=== anything waiting, and who is blocking it ==='
select a.pid, left(a.query, 50) as waiting_on,
       pg_blocking_pids(a.pid)  as blocked_by,
       cardinality(pg_blocking_pids(a.pid)) as blockers
  from pg_stat_activity a
 where cardinality(pg_blocking_pids(a.pid)) > 0;

\echo ''
\echo 'If a writer is waiting and blocked_by is empty, the blocker is the'
\echo 'prepared transaction: a lock with no live session behind it. There is'
\echo 'nothing for pg_terminate_backend to aim at, which is why the resolution'
\echo 'has to be by name.'
