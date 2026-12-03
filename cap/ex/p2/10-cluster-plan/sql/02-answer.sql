-- 10-cluster-plan, step 2: the row's answer, and each node's own part.
--
-- Pass the id step 1 returned:
--   psql -v id=42 -f 02-answer.sql
--
-- A refused row and a row marked done put NOTHING on sge_notify_queue, so a CI
-- polls the row it wrote. A check ends within ten minutes by its own limit
-- (CHECK_LIMIT); a roll has no deadline, so the only limit is the job's.

\set ON_ERROR_STOP on

-- -------------------------------------------------------------------------
-- the operator's row: while it still says yt:plan the check is going.
-- -------------------------------------------------------------------------
-- It ends as one of:
--   yt:same
--   yt:differs <nodes>; no answer: <nodes>; failed: <node> <why>
--   yt:failed <why>                  refused: a roll is going, halted, pending
-- The nodes named differ from most of them, and on a tie from the origin. A
-- node that does not answer within 30 seconds is "no answer", never the same.
--
-- ok stays false whatever it says: a check is not a version in anybody's
-- history, and sge counts none of these rows.
select id, source, target, version, msg, script_tag, ok, executed_on
  from public.sge_history
 where id = :id;

-- -------------------------------------------------------------------------
-- each node's own answer, with its text.
-- -------------------------------------------------------------------------
-- One row per node, on the node the request was written on. state is 'same',
-- 'differs', 'no answer', 'refused' or 'failed'.
select node, state, md5, size
  from public.sge_history_check
 where history_id = :id
 order by node;

-- The whole of one node's plan, to read as a reviewer would:
-- select body from public.sge_history_check where history_id = :id and node = '<uuid>';

-- -------------------------------------------------------------------------
-- what is kept, and for how long.
-- -------------------------------------------------------------------------
-- The last 20 checks, each with its row in the history. Older ones go, or they
-- would push a roll's own rows out of what a node reads.
select count(distinct history_id) as checks_kept
  from public.sge_history_check;

-- And a check stops nothing: a row saying yt:differs does not hold back a
-- later yt:roll.
select version, msg, script_tag
  from public.sge_history
 where source in ('check', 'ci') and msg like 'yt:%'
 order by id desc
 limit 20;
