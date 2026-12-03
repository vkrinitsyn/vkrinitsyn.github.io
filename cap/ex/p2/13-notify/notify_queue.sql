-- Wiring the notification, and reading the three-step contract from SQL.
--
-- All of it shipped, yt-cluster/sge_worker.md sections 2 and 5. Run on one
-- node, through the sync path, so it reaches every node.

-- 1. the queue a roll's finish or failure goes on. A `C` row: the cluster's
--    own setting, not one sge is told. Empty - which is the default - the
--    outcome is logged and nothing more, and a FAILED roll is always logged.
begin;
delete from yt_config where module = 'C' and name = 'sge_notify_queue';
insert into yt_config (name, module, value)
values ('sge_notify_queue', 'C', 'deploys');
select yt_complete(true);
commit;

-- 2. read it back as each node has it
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'cfg.sge_notify_queue';

-- The cluster worker puts the message on the queue ITSELF rather than through
-- an on-commit hook, and the reason is this whole chapter's: sge_history is
-- node-local and not synced, and an on-commit hook fires only for a synced
-- table (shipped, section 5). There is no way to get the message by watching
-- the table.
--
-- From the queue, the etcds bridge can send it on - to Kafka, or to a CI over
-- HTTPS with its token in the secret store. That is not SQL and not this
-- file: etcd/bridge.md, and Part 4 is its subject.
--
--   bridge_queue     = deploys
--   bridge_to        = https://bearer@ci.example.com/hook
--   bridge_to_secret = ci_token

-- ------------------------------------------------------------------------
-- The three-step contract, as SQL. Step 2 is the only one with a choice in
-- it.
-- ------------------------------------------------------------------------

-- step 1, BEFORE the app: the row, with the version the release needs.
--   Only a backward-compatible change goes before the app. The contract step
--   that removes what the old code used is its own roll afterwards: chapter
--   12 carries that rule, chapter 11 the plan and the approval.
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.4', 'yt:roll')
returning id;

-- step 2, WAIT. With a bridge, on its call. With no way to receive one, by
--   asking any node these two things. A CI polls THE ROW IT WROTE, on the
--   node it wrote it on - the rows are node-local, so "any node" means any
--   one node, consistently.
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';
-- off | idle | rolling <db> version <v>: <n> of <m> nodes | halted ...

select msg
  from public.sge_history
 where id = 42;          -- the id step 1 returned
-- yt:roll     still going, or waiting its turn
-- yt:done     every node has it
-- yt:failed   refused, or halted: the reason is in the same column

-- step 3, THEN deploy the app. A `failed` message - or a yt:failed row -
--   stops the release. Nothing below is SQL.

-- ------------------------------------------------------------------------
-- What a refusal does NOT do, which is the half a CI has to be written for:
-- a row refused, or marked done because nothing was left to run, puts
-- NOTHING on the notify queue. A CI polls the row it wrote (shipped,
-- section 5). A receiver waiting only for a message would wait forever for
-- exactly the cases that were answered fastest.
-- ------------------------------------------------------------------------

-- undo: the setting removed, the outcome is logged and nothing more.
begin;
delete from yt_config where module = 'C' and name = 'sge_notify_queue';
select yt_complete(true);
commit;
