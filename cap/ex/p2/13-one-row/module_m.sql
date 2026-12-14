-- Turning the worker on, and reading that it is on. Nothing here starts a
-- roll: this is the state the cluster has to be in before the next file's
-- insert means anything.
--
-- Module M of yt_config is the switch. Empty, there are no rolls and the
-- worker is off; once it holds a row, every node creates the history table
-- and its trigger in each of its databases, a node that joins later too
-- (shipped, yt-cluster/sge_worker.md section 2). Tested: W1 of
-- yt-cluster-lite/tests/topology/38_sge_worker.sh waits for the trigger on every
-- node, and W1b reads the worker as `idle` afterwards.
--
-- Run this on ONE node. The rows go through the cluster's own sync path, so
-- they reach every node; that is what `yt_complete(true)` in the transaction
-- is for, and it is how the test writes them (its cfg_put and sge_put).

-- 1. before: the worker is off.
--    W2c asserts exactly this value before module M holds anything.
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';
-- expected: off

-- 2. the switch. One row per sge setting; here the script source directory.
--    A key sge does not know is refused at the statement, and so is one
--    ytserv sets per node - db_host, db_port, db_name, db_user, db_url, the
--    db_ssl* keys, db_target - or one that names where history lives
--    (schema, table), or db_password, which ytserv never takes from a row
--    because the row replicates. All shipped, section 2; tested by W2, W2b
--    and W2d, which assert the refusals come at the statement and that
--    nothing is applied by a refused one.
begin;
delete from yt_config where module = 'M';
insert into yt_config (name, module, value)
values ('source_dir', 'M', '/tmp/sge_w');
select yt_complete(true);
commit;

-- 3. after: on every node, the history table and its trigger exist.
--    One query per node - the table is node-local, so this is a question
--    asked of each node separately, never one node answering for the rest.
select count(*)
  from pg_trigger
 where tgname = 'yt_sge_roll'
   and tgrelid = to_regclass('public.sge_history');
-- expected: 1, on every node. That is W1's wait, statement for statement.

-- 4. and the worker says so.
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';
-- expected: idle. W1b.

-- The table's name is not fixed here: the `C sge_history` row names it, a
-- table, `schema.table` or `schema.`, the same in every database, and
-- `public.sge_history` is the default (shipped, section 2). Everything below
-- in this directory assumes the default.

-- 5. undo: emptying module M turns the worker off cluster-wide. It does not
--    drop the history table, and it does not undo an applied version -
--    nothing does (sge_worker.md section 8).
-- begin;
-- delete from yt_config where module = 'M';
-- select yt_complete(true);
-- commit;
