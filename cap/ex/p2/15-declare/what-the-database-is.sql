-- 15-declare, the other side: what the database this node runs actually
-- is, read from the only table that records it.
--
-- Run on ONE node, and on every node in turn. Each node's sge_history
-- holds that node's part only - a node writes rows with `target` naming
-- itself and reads only rows naming itself - so there is no query here
-- that answers for the cluster, and nothing anywhere computes one.
--
-- Two facts, which are exactly the two the function's row declares:
--
--   the highest version its successful history rows hold  ->  the V side
--   the revision those rows name (script_tag)             ->  the R side
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown in this file.

\set ON_ERROR_STOP on

-- -- 1. the V side: the highest version this node has deployed ----------
-- sge reads a database's version as the highest its history holds for
-- that target and catalog (sge/src/dbm_log.rs, `load_ok`), skipping the
-- baseline row and the cluster's own yt: rows, which are not versions:
-- their `ok` stays false and sge counts none of them.
--
-- `max(version)` below is TEXT order, because `version` is a varchar(80)
-- - which is the ordering ex/p2/15-version-check/order.py shows is the
-- wrong one. It is printed here as what the column gives for free, not as
-- the answer: see that directory for the rule to copy instead.
select target,
       catalog,
       max(version)           as highest_by_text_order,
       count(*)               as successful_rows,
       max(executed_on)       as last_applied
  from public.sge_history
 where version <> 'baseline'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 group by target, catalog
 order by target, catalog;

-- the V rows themselves, newest first: the version the function's
-- min_schema_version is a claim about
select version, source, script_tag, executed_by, executed_on
  from public.sge_history
 where source_type = 'V'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 order by executed_on desc, id desc
 limit 10;

-- -- 2. the R side: which repeatable scripts ran, and at what revision --
-- A repeatable R script runs again on a node whenever its content has
-- changed, and its content can change inside one version. So a version
-- number cannot say which R ran, and the tag is the only thing that can:
-- one value orders, the other identifies. That is why the declaration is
-- two columns and not one.
select version, source, script_tag, times, executed_on
  from public.sge_history
 where source_type = 'R'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 order by executed_on desc, id desc
 limit 10;

-- the one revision this node's R scripts last ran with, if there is one
select coalesce(script_tag, '<none>') as r_tag_now
  from public.sge_history
 where source_type = 'R'
   and coalesce(msg, '') not like 'yt:%'
   and ok
 order by executed_on desc, id desc
 limit 1;

-- -- 3. the pair, side by side, on this node ----------------------------
-- The declaration and the fact, in one row, with nothing joining them in
-- the product: the left half is written by whoever deploys the function,
-- the right half by whoever rolls the schema, and they are not the same
-- person.
select f.id,
       f.required_version,
       f.min_schema_version                 as wants_version,
       (select max(version) from public.sge_history
         where version <> 'baseline'
           and coalesce(msg, '') not like 'yt:%' and ok)
                                            as node_version_text_order,
       f.schema_git_tag                     as wants_tag,
       (select script_tag from public.sge_history
         where source_type = 'R'
           and coalesce(msg, '') not like 'yt:%' and ok
         order by executed_on desc, id desc limit 1)
                                            as node_r_tag
  from rppd_function f
 where f.id = :fn_id;

-- -- 4. what the body depends on, which neither side records ------------
-- The columns the body selects are named inside a Python string inside
-- the `code` column. Grep is the only instrument there is:
select id,
       position('ref_code' in code) > 0   as mentions_ref_code,
       position('settled_at' in code) > 0 as mentions_settled_at
  from rppd_function
 where id = :fn_id;

-- and whether this node's schema has them at all
select column_name, data_type, is_nullable
  from information_schema.columns
 where table_name = 'dec_t'
   and column_name in ('ref_code', 'settled_at')
 order by column_name;
