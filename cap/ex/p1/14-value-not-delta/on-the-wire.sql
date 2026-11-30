-- 14-value-not-delta/on-the-wire.sql - what the receiving node wrote.
--
-- Illustrative: needs a cluster. Run this on a node that is NOT the origin.
--
-- ex/p1/08-read-as-input/on-the-wire.sql does this on a single PostgreSQL to
-- make a point about reads as inputs. This one is the receiving side of a
-- CLUSTER write, and the question is different: when the origin runs
-- `amount = amount - 10`, what does this node write when it applies?
--
-- One caveat, stated here because it changes what the output proves. A
-- logical replication slot sees what THIS node's own backends write - so the
-- apply path's write, not the bytes that crossed the network. That is one
-- step removed from the wire. It is still decisive: an apply that writes
-- `amount[bigint]:70` received a value, because a node applying a delta would
-- have to read the old value first, and the image would then show the
-- arithmetic's input as well as its output.
--
-- Run (on a non-origin node): psql -f on-the-wire.sql

\set ON_ERROR_STOP on

\echo '=== a slot on this node, watching its own apply ==='

select case when exists (select 1 from pg_replication_slots
                          where slot_name = 'wire_14')
            then 'slot exists, reusing'
            else 'creating' end as slot;

select pg_create_logical_replication_slot('wire_14', 'test_decoding')
 where not exists (select 1 from pg_replication_slots
                    where slot_name = 'wire_14');

-- Drain whatever is already queued, so the next read is only the write under
-- test. Without this the output is the history of the table.
select count(*) as drained
  from pg_logical_slot_get_changes('wire_14', null, null);

\echo ''
\echo '=== now, on the ORIGIN node, run: ==='
\echo ''
\echo '    update accounts set amount = amount - 10 where id = 7;'
\echo ''
\echo '=== then come back here and read the slot ==='
\echo ''

\prompt 'Press Return when the origin has committed. ' ignored

select lsn, xid, data
  from pg_logical_slot_get_changes('wire_14', null, null)
 order by lsn;

\echo ''
\echo 'Read the `data` column. For a table whose primary key is id, a row'
\echo 'image looks like:'
\echo ''
\echo '    table public.accounts: UPDATE: id[integer]:7 amount[bigint]:70 ...'
\echo ''
\echo 'The number in it is the RESULT. There is no subtraction anywhere in'
\echo 'the change stream, and nothing in it names 10.'
\echo ''
\echo 'Which is the whole of the chapter claim, and the reason the three'
\echo 'consequences follow:'
\echo ''
\echo '  the deciding node must not be behind - it computed 70 from the'
\echo '  amount IT held, and 70 is what everyone else now has'
\echo ''
\echo '  apply order is load-bearing - a peer holding a value cannot'
\echo '  re-derive or repair it, so two images for one row applied in the'
\echo '  wrong order leave the wrong value, permanently'
\echo ''
\echo '  the delta setting is about retries, not the wire - see delta.sh,'
\echo '  which runs the same write with it on and off and compares both the'
\echo '  change stream and the error code'

-- Tidy up. A forgotten logical slot holds WAL until the disk fills, which is
-- a much more expensive mistake than this example is worth.
select pg_drop_replication_slot('wire_14');
