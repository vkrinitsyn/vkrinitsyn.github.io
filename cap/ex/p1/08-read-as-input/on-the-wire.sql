-- 08-read-as-input/on-the-wire.sql - what actually leaves the node.
--
-- Illustrative. The chapter makes a claim about the rewritten form that is
-- easy to read past:
--
--   "it does not turn the change into a delta on the wire. The arithmetic
--    runs once, on the node that evaluated the statement against its own copy
--    of the row, and what reaches the other nodes is the RESULT - balance is
--    now 70 - not the instruction to subtract 30."
--
-- That claim can be checked on one machine, with no cluster, because the same
-- property holds for PostgreSQL's own logical decoding: the write-ahead log
-- carries row images, not statements.
--
-- Requires: wal_level = logical, and the test_decoding plugin (contrib).
--   ALTER SYSTEM SET wal_level = logical;   then restart
--
-- Run: psql -f on-the-wire.sql

\set ON_ERROR_STOP on

select current_setting('wal_level') as wal_level
     , case when current_setting('wal_level') = 'logical'
            then 'ok' else 'STOP: set wal_level = logical and restart' end
       as state;

drop table if exists account;
create table account (
    id       bigint primary key,
    balance  bigint not null,
    note     text
);
insert into account values (1, 100, 'start');

-- A slot, so we can read the log back as rows. In a cluster the equivalent
-- stream is what the peers consume.
select case when exists (select 1 from pg_replication_slots
                          where slot_name = 'wire_demo')
            then pg_drop_replication_slot('wire_demo')::text
            else 'no slot to drop' end as cleanup;

select slot_name, lsn
  from pg_create_logical_replication_slot('wire_demo', 'test_decoding');

-- Drain whatever setup produced, so the next read is only our statement.
select count(*) as discarded
  from pg_logical_slot_get_changes('wire_demo', null, null);


\echo ''
\echo '=== the rewritten form: a delta in the statement ==='

update account set balance = balance - 30 where id = 1 and balance >= 30;

\echo ''
\echo '=== and what left the node ==='

select data from pg_logical_slot_get_changes('wire_demo', null, null);

\echo ''
\echo 'Read the UPDATE line. It says balance[bigint]:70 - the RESULT. The'
\echo 'words "balance - 30" are nowhere in it, and nothing downstream can'
\echo 'recompute them.'
\echo ''
\echo 'Three consequences, and the chapter states all three:'
\echo ''
\echo '1. The node that decides must be the node holding the current row.'
\echo '   One that is behind computes against a smaller world, and the'
\echo '   number it computes is what propagates. That is chapter 09 severe'
\echo '   finding, in one sentence.'
\echo '2. The copies cannot re-derive the value, so they cannot repair it'
\echo '   either. The ORDER in which changes are applied is load-bearing'
\echo '   rather than an optimisation - chapter 09 zero-row apply defect and'
\echo '   the ordered-apply fix that closed it.'
\echo '3. Two deltas are commutative and two row images are not. This one'
\echo '   line of output is why last-write-wins can lose a write and why'
\echo '   ../03-lww-loss/ has the numbers.'

\echo ''
\echo '=== two deltas, to make point 3 concrete ==='

update account set balance = balance - 30 where id = 1 and balance >= 30;
update account set balance = balance - 10 where id = 1 and balance >= 10;

select data from pg_logical_slot_get_changes('wire_demo', null, null);

select balance as this_node_reached from account where id = 1;

\echo ''
\echo 'Two statements that each subtract. Two complete row images: 40, then'
\echo '30. This node is at 30.'
\echo ''
\echo 'Now apply those two images in the other order: 30, then 40. The row'
\echo 'ends at 40 and ten units are gone - not delayed, gone, with no error'
\echo 'and nothing in the stream that could detect it.'
\echo ''
\echo 'Subtracting 30 and subtracting 10 commute. Writing 40 and writing 30'
\echo 'do not. That is the whole of point 3, and it is why ../03-lww-loss/'
\echo 'can count the losses and why the write-ordering fix in chapter 09 was'
\echo 'a correctness fix rather than a performance one.'

select pg_drop_replication_slot('wire_demo');
drop table account;
