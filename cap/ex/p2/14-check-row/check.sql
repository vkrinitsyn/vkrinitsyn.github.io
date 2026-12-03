-- 14-check-row: the whole interface of a cross-node check, in four statements.
--
-- One row asks every node the same question. It reads only and applies nothing.
-- Run it on any node; that node is the check's origin and the texts stay there.
--
-- Pick ONE of the three inserts. Keep the id it returns: everything after it
-- reads by that id.

-- ---------------------------------------------------------------------------
-- 1. ask. Three kinds, and the version matters only for a plan.
-- ---------------------------------------------------------------------------

-- what a roll to 1.4 would do to each node's own database
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '1.4', 'yt:plan') returning id;

-- the schema as sge snapshot sees it: tables, columns, defaults, keys, owners
-- insert into public.sge_history (source, source_type, version, msg)
-- values ('check', 'Y', '0', 'yt:snapshot') returning id;

-- the whole schema, by pg_dump --schema-only --no-subscriptions
-- insert into public.sge_history (source, source_type, version, msg)
-- values ('check', 'Y', '0', 'yt:dump') returning id;

-- A CI without rights on the history table asks through the function instead,
-- and gets the same id back. The role is the one named in `C sge_role`.
-- select public.yt_sge_request('yt:plan', '1.4', '<commit>');

-- ---------------------------------------------------------------------------
-- 2. the verdict. `yt:same`, or yt:differs with up to three clauses.
-- ---------------------------------------------------------------------------
\set id 42

select msg, ok, script_tag, executed_on
  from public.sge_history
 where id = :id;

-- `ok` is false on a check row, always: a check applied nothing and no version
-- counts it. A row still saying yt:plan, yt:snapshot or yt:dump has not been
-- answered yet.

-- ---------------------------------------------------------------------------
-- 3. one row per node: that node's state, md5, size and text
-- ---------------------------------------------------------------------------
select node, state, md5, size
  from public.sge_history_check
 where history_id = :id
 order by node;

-- the five states a row can carry:
--   same                     this node's md5 is the reference
--   differs                  it answered, and otherwise
--   no answer                it did not answer in 30 s - never `same`
--   failed: <why>            it answered with an error of its own
--   refused                  the check itself was refused: ONE row, no node

-- ---------------------------------------------------------------------------
-- 4. the groups: one row per distinct md5, for a reader
-- ---------------------------------------------------------------------------
select md5, count, nodes, reference, texts, length(body) as body_len
  from public.sge_history_check_groups
 where history_id = :id
 order by reference desc, count desc;

-- ex/p2/14-groups/ is this view at length, including why a node that gave no
-- answer appears in step 3 and in no group here.
