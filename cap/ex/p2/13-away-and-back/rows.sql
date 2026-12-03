-- Telling "every node I can reach has it" from "the roll is finished".
--
-- These are two different questions, and the difference IS the example. Run
-- them on one node; each node's sge_history holds that node's part only, so
-- statement 1 has to be asked of every node separately, while statement 2 is
-- the one row that answers for the roll.
--
-- All of it shipped, yt-cluster/sge_worker.md sections 5 and 7.

-- 1. this node's own part. `target` is the node's own uuid; a node reads only
--    rows naming itself, which is what makes a physical copy safe - the rows
--    a clone brings from the node it was copied from are not its own.
select target, source, version, msg, executed_on
  from public.sge_history
 where msg like 'yt:%'
   and target = (select value from json_to_recordset(yt_info('E'))
                   as x(name text, module text, value text)
                  where name = 'self')
 order by id;

-- 2. the operator's row: no target, one per roll, and the only row that says
--    whether the roll is over.
select id, version, msg, executed_on
  from public.sge_history
 where coalesce(target, '') = ''
   and msg like 'yt:%'
 order by id;
--
-- While a node is away this row stays `yt:roll` even though every node you
-- can reach says `yt:done`. That is not a stuck roll; it is the rule stated:
-- the roll is not finished until that node has it too. Tested - W6b asserts
-- this row reads `yt:roll` at the moment every other node's row reads
-- `yt:done`, and W6d asserts it reads `yt:done` after the absent node comes
-- back and applies its part.

-- 3. the live view, on the node whose cluster worker holds the roll
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';
--
-- It says `off`, `idle`, `rolling <db> version <v>: <n> of <m> nodes` on the
-- node holding the roll, or `halted ...`. The `<n> of <m>` is the count worth
-- writing down: a roll waiting on one absent node reads as n of m with n < m
-- and nothing failing.

-- 4. which version each node is actually on. Ask every node; nodes that
--    disagree about the last version done are themselves a roll to finish,
--    which is also how a node that joined later catches up (shipped,
--    section 5).
select distinct script_tag from public.sge_history where ok order by 1 desc;

-- 5. anything blocking the next migration, on this node. An away node blocks
--    nothing: it leaves the roll open, which is different.
select target, msg from public.sge_history where msg like 'yt:failed%';
