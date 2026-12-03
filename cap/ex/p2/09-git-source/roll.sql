-- 09-git-source step 2 and step 4 - the source as rows, the roll as a row,
-- and the commit read back off every node's row.
--
-- Run on: the node the roll starts from, for everything up to step 4. Step 4
-- is the same SELECT on every node, because each node's sge_history holds
-- that node's part only (yt-cluster/sge_worker.md section 7). There is no one
-- node that can answer for all of them.
--
-- Needs: a running cluster with the sge worker configured, and the repository
-- origin.sh built reachable from every node. Nothing here is run for the book.
--
--   psql -v repo=/tmp/sge_wg/repo -f roll.sql

\set ON_ERROR_STOP on
\set hist public.sge_history
\set cfg  public.yt_config
\set ver  '41.0'

-- ---------------------------------------------------------------------------
-- step 2: the source, as rows in the cluster's own configuration table
-- ---------------------------------------------------------------------------
-- Module 'M' is sge's. These rows replicate, which is the whole reason a
-- password is never one of them: db_password does not exist as a value here,
-- because the daemon connects with its own login. source_git_credentials and
-- source_git_ssh_key, when they are needed, hold a PATH - the file itself is
-- placed on every node and never replicates.
--
-- A URL of the form https://token@host/... is refused at this statement.
-- git names the URL in its error messages, and those messages reach a history
-- row and a queue message, so a login in the URL would be published by the
-- subsystem's own failure reporting. git@host:path carries no secret and is
-- accepted.

begin;
delete from :cfg where module = 'M';
insert into :cfg (name, module, value) values
    ('source_git',     'M', 'file://' || :'repo'),
    ('source_git_ref', 'M', 'rel');
select yt_complete(true);
commit;

-- The rows have to reach every node before the roll is started. Run this on
-- each node and compare: the same two rows everywhere, or the roll is being
-- started before the configuration has arrived.
--
-- Read from the table rather than through yt_info, which returns JSON in this
-- build ([{name,value,module},...]) and not a record set - the fixture's own
-- `set_source` reads the table for the same reason.
select coalesce(string_agg(name || '=' || value, '; ' order by name), '')
  from :cfg
 where module = 'M';

-- ---------------------------------------------------------------------------
-- step 3 is move.sh, run after the first node finishes
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- step 2b: the roll itself - one row, with no target
-- ---------------------------------------------------------------------------
-- source_type 'Y' and msg 'yt:roll' are what the trigger on sge_history wakes
-- for. No target: the worker fills a row in per node. No script_tag either -
-- leaving it empty is what makes the origin resolve `rel` to a commit and pin
-- it for every node. A CI that wants a particular commit puts it in
-- script_tag instead, and chapter 11 is that case.

insert into :hist (source, source_type, version, msg)
values ('roll', 'Y', :'ver', 'yt:roll');

-- how it is going, on this node
select target, source, version, msg, executed_on
  from :hist
 where msg like 'yt:%'
 order by id;

-- ---------------------------------------------------------------------------
-- step 4: the commit on this node's own row
-- ---------------------------------------------------------------------------
-- Run this on every node and compare the answers. One value, 40 hex digits,
-- the same everywhere: that is the deliverable. A short commit here would mean
-- a single-node run wrote the row rather than a roll.

select script_tag,
       length(script_tag)                        as digits,
       script_tag ~ '^[0-9a-f]{40}$'             as whole_commit,
       msg
  from :hist
 where version = :'ver'
   and coalesce(target, '') <> ''
 order by id desc
 limit 1;

-- and the schema the pinned commit produced: g1 from the commit the roll
-- resolved, g2 from the commit the branch moved to while it ran. The first
-- must be there and the second must not.
select count(*) filter (where column_name = 'g1') as g1,
       count(*) filter (where column_name = 'g2') as g2
  from information_schema.columns
 where table_name = 'sw_t';
