-- 11-three-rolls/history.sql - the three rolls as the history table records
-- them, read on one node.
--
-- Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
-- directory.
--
-- Run it on every node in turn - psql -h $NODEn -d app -f history.sql - and
-- read the four results together. Each node's history holds THAT NODE'S part
-- only: there is no cluster-wide table to read, which is why this file is run
-- once per node rather than once.
--
--   psql -X -h "$NODE1" -d app -f history.sql
--   psql -X -h "$NODE2" -d app -f history.sql
--   psql -X -h "$NODE3" -d app -f history.sql

\echo
\echo '1. the roll rows: the operator'\''s (empty target) and this node'\''s own'

select id, coalesce(nullif(target, ''), '(operator)') as target,
       source, version, msg, executed_on
  from public.sge_history
 where msg like 'yt:%'
 order by id;

-- What to read in it. The operator's row for 1.1 and for 1.3 should both say
-- yt:done, and each node should have a row of its own naming itself, also
-- yt:done. A yt:pending row on a node with no run going is abandoned, and a
-- leader takes it up. A yt:failed row blocks the next migration by design.
-- There is no row at all for phase 2 of roll.sh, because phase 2 is not a
-- roll: the application's release leaves no trace in this table, and that
-- absence is the reason the third roll's safety cannot be read here.

\echo
\echo '2. the scripts themselves, by version, with their checksums'

select source_type, version, source, ok, times, took_sec, executed_on
  from public.sge_history
 where source_type in ('S', 'V', 'R', 'P')
 order by id;

-- Two rows matter and they are different in kind. S1_1__orders.yaml is a
-- declaration: sge generated the statements for what the database did not
-- have, so what ran is not in the file and is read from the plan or the log.
-- V1_3__orders_drop_city.sql is the text that ran, and its checksum is
-- recorded, so this row is the record that this exact drop ran on this node.
-- That asymmetry is why the contract step is a V script.

\echo
\echo '3. which revision this database is on'

select distinct script_tag from public.sge_history where ok order by 1 desc;

\echo
\echo '4. anything blocking the next migration on this node'

select id, target, msg from public.sge_history where msg like 'yt:failed%';
