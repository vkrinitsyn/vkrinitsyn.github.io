-- Three rows in the history table that start no roll. Read with trigger.sql:
-- each of the three is one line of that trigger, or the absence of one.
--
-- Run on one node. The first is safe to run and the test runs it; the other
-- two are shown as the statements a worker and sge make, not as things to
-- type.

-- 1. A yt:pending row naming a node that is not in the cluster.
--    Tested: W3g of yt-cluster-lite/tests/topology/38_sge_worker.sh writes exactly
--    this, waits 8 s, and asserts that no row for this node's own uuid at
--    version 0.1 appeared. A pending row is a LOCAL worker's word about
--    itself; nothing treats one as an instruction, so a target no node
--    answers to is inert rather than a roll to nowhere.
insert into public.sge_history (source, target, source_type, version, msg)
values ('roll', 'nobody', 'Y', '0.1', 'yt:pending');

-- what W3g asserts afterwards, on the node that wrote it:
select count(*)
  from public.sge_history
 where target = (select value from json_to_recordset(yt_info('E'))
                   as x(name text, module text, value text)
                  where name = 'self')
   and version = '0.1';
-- expected: 0

delete from public.sge_history where target = 'nobody';

-- 2. A row a worker writes. The local worker's own rows are written with
--    sge.rolling set, and the trigger's guard
--    `coalesce(current_setting('sge.rolling', true), '') <> '1'` skips them.
--    Shipped: the guard constant is sge::dbm_yt::ROLLING_GUARD, and the unit
--    test the_trigger_wakes_for_an_operators_row_alone asserts the trigger
--    text carries it. The shape, not to be typed:
--
--      set local sge.rolling = '1';
--      insert into public.sge_history (...) values (..., 'yt:pending');
--
--    Without that guard a worker marking its own row would wake itself, and
--    every per-node row a roll writes would look like a new roll.

-- 3. The rows sge writes for its own scripts. An ordinary sge run records
--    each script in the same table, and none of those rows says yt:roll -
--    `msg like 'yt:%'` is exactly what separates the worker's vocabulary from
--    sge's own history. Shipped, sge_worker.md section 5: "The rows sge
--    writes for its scripts never say yt:roll, so a roll cannot fan out."
--    This is the statement that shows the separation:
select msg, count(*)
  from public.sge_history
 group by msg
 order by 1;
-- The yt:% rows are the roll's; everything else is sge's own deploy history,
-- and a node's `script_tag` is read out of the latter:
--   select distinct script_tag from public.sge_history where ok order by 1 desc;

-- Why this matters more than it looks: the write side of the operator
-- interface is an insert into a table that an application may also hold a
-- connection to. If any row of it could start a roll, the interface would be
-- unsafe to leave in a shared database. These three cases are what make the
-- trigger's one condition the whole of the entry point.
