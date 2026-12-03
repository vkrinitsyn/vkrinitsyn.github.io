-- 14-halt-recovery: RETRY. The migration was right and the node was wrong.
--
-- Read the reason first, fix the node, then set its row back. A leader takes it
-- up within 15 s, the roll finishes, and the `halted` rows elsewhere close as
-- yt:done.
--
-- Three different statements, because there are three different halts. Run the
-- one that matches, and nothing else.

-- ---------------------------------------------------------------------------
-- 0. read the reason. On every node: each holds its own part only.
-- ---------------------------------------------------------------------------
select target, source, version, msg
  from public.sge_history
 where msg like 'yt:failed%'
 order by id;

-- ---------------------------------------------------------------------------
-- 1. the ordinary case: a node applied the migration and it failed there.
--    Run on THAT node, after fixing whatever the reason named.
--    The target is that node's own uuid, which is the `self` row of
--    yt_info('E'). It cannot be written by hand: a node's identity is
--    uuid5(namespace, host), the same on every node, and the service refuses
--    any other name.
-- ---------------------------------------------------------------------------
update public.sge_history
   set msg = 'yt:pending', ok = false
 where target = '<the failed node''s uuid>'
   and version = '1.4';

-- ---------------------------------------------------------------------------
-- 2. the node that could not write its row at all - no such database on it.
--    There is no row of that node's to set back, so the OPERATOR'S row goes
--    back to yt:roll instead. By its id, which `yt_info('E')` and the query in
--    step 0 both lead to.
-- ---------------------------------------------------------------------------
update public.sge_history
   set msg = 'yt:roll', ok = false
 where id = 0;      -- the operator's row for that version

-- Beside it the halt left a row of its own, source `halt`. Setting it back with
-- the same wider statement does no harm, and it ends done with the roll:
update public.sge_history
   set msg = 'yt:roll', ok = false
 where coalesce(target, '') = ''
   and version = '1.4'
   and msg like 'yt:%';

-- ---------------------------------------------------------------------------
-- 3. what NOT to do, and why. Three edits are never made.
-- ---------------------------------------------------------------------------
-- NEVER: mark a row done that did not apply. The history is the only record of
-- which nodes carry which schema, and a false entry is worse than the failure
-- it hides.
--   update public.sge_history set msg = 'yt:done' where ... ;    -- no
--
-- NEVER: clear a yt:failed row to unblock yourself. It is blocking on purpose.
--   delete from public.sge_history where msg like 'yt:failed%';  -- no
--
-- NEVER: start a roll while one is in progress, halted or abandoned. Ask first.
--   insert into public.sge_history ... 'yt:roll' ... ;            -- no
--
-- There is no sge subcommand behind any recovery here: the tool has six -
-- migrate, prepare, plan, snapshot, info, diff - and none treats the history as
-- an interface. Every statement above is hand-written SQL by someone who has
-- read those three rules.
