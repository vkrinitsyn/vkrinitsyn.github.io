-- The all-at-once mode: one configuration row, and a roll that names its
-- table.
--
-- It is a `C` row of yt_config, not a module `M` row, and that is the point
-- worth noticing first: module `M` is what sge is told, `C` is what the
-- cluster keeps for itself. sge NEVER SEES this setting. Shipped,
-- yt-cluster/sge_worker.md sections 2 and 5.
--
-- Run on one node, through the sync path, so it reaches every node.

-- 1. every roll goes all at once
begin;
delete from yt_config where module = 'C' and name = 'sge_all_at_once';
insert into yt_config (name, module, value) values ('sge_all_at_once', 'C', '*');
select yt_complete(true);
commit;

-- 2. or only the rolls of these tables. A roll names its table in its row's
--    `source` column, where an ordinary roll says `roll`.
begin;
delete from yt_config where module = 'C' and name = 'sge_all_at_once';
insert into yt_config (name, module, value)
values ('sge_all_at_once', 'C', 'public.orders, items');
select yt_complete(true);
commit;

-- 3. the roll that goes together, because its source names a listed table
insert into public.sge_history (source, source_type, version, msg)
values ('public.orders', 'Y', '1.5', 'yt:roll');

-- 4. and one that does not, because its source is the ordinary `roll`
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.6', 'yt:roll');

-- How the match is made, shipped and asserted by the unit test
-- all_at_once_by_cluster_or_table in ytserv/src/state/sge_worker_test.rs:
--
--   value ''                      source 'roll'           -> in turn
--   value '*'                     source 'roll'           -> together
--   value 'public.orders, items'  source 'public.orders'   -> together
--   value 'public.orders, items'  source 'PUBLIC.ORDERS'   -> together (case)
--   value 'items'                 source 'public.items'    -> together (bare name)
--   value 'public.orders'         source 'roll'            -> in turn
--   value 'public.orders'         source 'app.orders'      -> in turn (schema)
--
-- The last line is the one to read twice: the table is matched with its
-- schema, so the same table name in another schema is not the one listed.

-- 5. reading the setting back as each node has it. It travels by the sync
--    path, so a node that was away gets it late - run this on every node
--    before trusting a comparison of completion times.
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'cfg.sge_all_at_once';
-- The test waits for exactly this to read '*' on two nodes before it rolls,
-- which is a precaution worth copying: a roll started while half the cluster
-- still has the old value measures nothing.

-- 6. undo. The mode is off when the row is gone, and off is the default.
begin;
delete from yt_config where module = 'C' and name = 'sge_all_at_once';
select yt_complete(true);
commit;
