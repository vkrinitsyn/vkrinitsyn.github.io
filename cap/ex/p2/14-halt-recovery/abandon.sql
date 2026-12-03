-- 14-halt-recovery: ABANDON. The migration was wrong, not the node.
--
-- Run step 1 on EVERY node that holds rows of that version, then fix the
-- migration and roll a LATER version. No node finishes an abandoned version.

-- ---------------------------------------------------------------------------
-- 1. on every node holding rows of the version
-- ---------------------------------------------------------------------------
update public.sge_history
   set msg = 'yt:abandoned', ok = false
 where msg like 'yt:%'
   and version = '1.4';

-- ---------------------------------------------------------------------------
-- 2. then a later version, from any node
-- ---------------------------------------------------------------------------
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.5', 'yt:roll') returning id;

-- ---------------------------------------------------------------------------
-- 3. deleting the rows is NOT an abandon, and must not be used as one
-- ---------------------------------------------------------------------------
-- Nodes that still held them would disagree with the nodes that do not, and a
-- leader reads that disagreement as a roll to finish - so a delete can restart
-- the migration you were abandoning.
--   delete from public.sge_history where version = '1.4';        -- no
--
-- Deletion has exactly one use: a node rebuilt from scratch, which picks the
-- migrations up again through the ordinary deploy path.

-- ---------------------------------------------------------------------------
-- 4. and what an abandon does not do
-- ---------------------------------------------------------------------------
-- It does not reverse anything already applied. Nothing in sge or in the worker
-- reverses an applied version: no down migration, no UNDO artifact. A version
-- that applied on every node and was wrong needs a new FORWARD script. See the
-- README of this directory for why that is a position rather than a gap.
