-- 14-check-row: the three assertions that a check applied nothing.
--
-- Run on EVERY node after a yt:plan check of a version whose script adds a
-- column. The repository's test makes exactly these three (W18d and W18e of
-- yt-cluster-lite/tests/topology/38_sge_worker.sh); this file is them by hand.
--
--   psql -X -v id=42 -v ver=90.0 -v col=pc -v tbl=sw_t -f nothing-applied.sql
--
-- The three must hold on every node. Any one of them failing means the check
-- was not a check.

\echo '-- 1. no node has the column the plan would add'
select count(*) as should_be_zero
  from information_schema.columns
 where table_name = :'tbl' and column_name = :'col';

\echo '-- 2. no node grew a history row of its own for that version'
select count(*) as should_be_zero
  from public.sge_history
 where version = :'ver'
   and coalesce(target, '') <> ''
   and msg like 'yt:%';

\echo '-- 3. the check row does not say applied'
select ok as should_be_false
  from public.sge_history
 where id = :id;

\echo '-- and the version it planned still rolls afterwards:'
\echo '--   insert into public.sge_history (source, source_type, version, msg)'
\echo '--   values (''roll'', ''Y'', :''ver'', ''yt:roll'');'
