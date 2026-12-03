-- 15-version-check, step 1 of 4: read every node's version and revision,
-- BEFORE the roll.
--
-- Two instruments, and both are the cluster's own (yt-cluster/sge_worker.md
-- section 7):
--
--   A. a check row, which polls every node and answers same or different.
--      It is REFUSED outright while a roll runs, is halted or has left a
--      node pending - the nodes differ by design then - which is why this
--      step is a pre-roll step and not a deploy-time one.
--   B. each node's own sge_history, which holds that node's part only: a
--      node writes rows with `target` naming itself and reads only rows
--      naming itself. There is no cluster-wide version anywhere, so the
--      per-node answers have to be gathered one connection at a time.
--
-- Run A on one node (`gate.sh read` writes it on $ORIGIN). Run B on EVERY
-- node: the lowest version and the shared tag are what step 2 compares
-- against, and a node left out of the gathering is a node the gate does
-- not cover.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown anywhere in this
-- file.

\set ON_ERROR_STOP on
\timing off

-- -- 0. is a check even allowed right now? -------------------------------
-- `yt_info('E')`'s sge row says off, idle, rolling <db> version <v>:
-- <n> of <m> nodes, or halted. Anything but off or idle and the check
-- below will come back yt:failed with the reason that the nodes differ
-- by design.
select value as sge_state
  from json_to_recordset(yt_info('E')::json) as x(name text, value text)
 where name = 'sge';

-- any halted or failed roll row on this node blocks the next migration
-- by design, and is to be resolved or abandoned, never cleared
select version, msg, executed_on
  from public.sge_history
 where msg like 'yt:failed%'
 order by id desc
 limit 5;

-- -- 1. the check row: a snapshot, which compares the schema text --------
-- A snapshot covers tables and columns, their defaults, keys and owners.
-- It answers SAME or DIFFERENT, never which version each node is on -
-- that is what step B below is for.
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '0', 'yt:snapshot')
returning id as check_id;

-- poll the row until it ends. yt:same, or yt:differs <nodes>; no answer:
-- <nodes>; failed: <node> <why>. A node that does not answer in 30
-- seconds is no answer and is never counted as the same.
-- \set check_id <the id returned above>
select msg
  from public.sge_history
 where id = :check_id;

-- which nodes hold which text, if it differs
select node, state, md5, size
  from public.sge_history_check
 where history_id = :check_id
 order by node;

select md5, nodes, reference, texts
  from public.sge_history_check_groups
 where history_id = :check_id
 order by reference desc nulls last;

-- -- 2. this node's own deployed version and revision -------------------
-- Run this on EVERY node, on that node's own connection. sge reads a
-- database's version as the highest its history holds for that target
-- (sge/src/dbm_log.rs), so `max` is the right aggregate and `version` is
-- a varchar(80) that `max` orders as TEXT - which order.py Part 2 is
-- about. Take the raw strings away and let step 2 order them.
select target,
       catalog,
       version,
       script_tag,
       ok,
       executed_on
  from public.sge_history
 where version <> 'baseline'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 order by executed_on desc, id desc
 limit 20;

-- the two facts a function's two columns declare, for this one node
select max(version)  as version_by_text_order,
       count(distinct script_tag) as distinct_tags
  from public.sge_history
 where version <> 'baseline'
   and coalesce(msg, '') not like 'yt:%'
   and ok;

-- the tag the R scripts last ran with on this node
select version, script_tag, executed_on
  from public.sge_history
 where source_type = 'R'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 order by executed_on desc, id desc
 limit 5;
