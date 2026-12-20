-- Reading a roll from SQL. Every statement here is from an internal note section
-- 7, and each is run on ONE node: a node's sge_history holds that node's part
-- only, and a node reads just the rows naming itself.

-- 1. this node's part of a roll
select target, source, version, msg, executed_on
  from public.sge_history
 where msg like 'yt:%'
 order by id;

-- The messages, as section 7 tabulates them:
--
--   yt:roll                            the operator's row: start a roll to
--                                      this version, or one still going
--   yt:pending                         this node was told, and has not
--                                      finished
--   yt:done                            applied; on the operator's row, on
--                                      every node
--   yt:failed halted <node>: <reason>  no target: the roll is halted, whoever
--                                      failed
--   yt:abandoned                       given up by an operator: no node
--                                      finishes this version
--   yt:failed <reason>                 applied and failed - the roll is
--                                      halted. On an operator's row: refused

-- 2. the live view: the worker's own state on this node
select name || ' = ' || value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';

-- The sge row says `off`, `idle`, `rolling <db> version <v>: <n> of <m> nodes`
-- on the node whose worker holds it, or `halted ...`.

-- 3. anything blocking the next migration, on this node
select target, msg from public.sge_history where msg like 'yt:failed%';

-- 4. which revision is this database on
select distinct script_tag from public.sge_history where ok order by 1 desc;

-- 5. the operator's own row, which has no target
select id, version, msg
  from public.sge_history
 where coalesce(target, '') = ''
   and msg like 'yt:%'
 order by id;

-- 6. ending a script that never finishes. A roll has no deadline: a migration
-- can take hours, so a script that never ends keeps the roll `rolling`. On the
-- node that is running it:
--
--   select pg_terminate_backend(pid) from pg_stat_activity
--    where application_name = 'sge-roll';
--
-- The script fails, and the roll halts.
