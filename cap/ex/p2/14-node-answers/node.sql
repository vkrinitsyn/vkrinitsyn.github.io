-- 14-node-answers: everything ONE node will say about a roll.
--
-- Run it on one node at a time. It answers for this node and for nothing else:
-- each node's sge_history holds the rows whose `target` names that node, plus
-- the untargeted rows an operator and the cluster worker write there.
--
-- Nothing here writes. Safe on a running cluster.

\echo '-- 1. this node, by the uuid the service answers to, and its leader'
-- yt_info('E') is the detailed runtime report: `self` is this node's own uuid,
-- which is what `target` names in every row below, and `leader` names the node
-- a roll reaches last. yt_info('O') is the cluster in one line.
select name, value
  from json_to_recordset(yt_info('E')::json) as x(name text, value text)
 where name in ('self', 'leader', 'state', 'term');

\echo '-- 2. the worker: off, idle, rolling, halted, or checking'
-- the same report carries one row named `sge`. Its five values are the only
-- five the worker ever shows.
select value as sge_row
  from json_to_recordset(yt_info('E')::json) as x(name text, value text)
 where name = 'sge';

\echo '-- 3. this node''s part of every roll, oldest first'
select id, coalesce(target, '(no target)') as target, source, version, msg,
       executed_on
  from public.sge_history
 where msg like 'yt:%'
 order by id;

\echo '-- 4. anything blocking the next migration, on this node'
select target, msg
  from public.sge_history
 where msg like 'yt:failed%';

\echo '-- 5. which revision this database is on'
select distinct script_tag
  from public.sge_history
 where ok
 order by 1 desc;

\echo '-- 6. how full the window is: the node reads the last 200 yt: rows'
select count(*) as yt_rows,
       count(*) filter (where source = 'check') as check_rows,
       least(count(*), 200) as inside_the_window
  from public.sge_history
 where msg like 'yt:%';
