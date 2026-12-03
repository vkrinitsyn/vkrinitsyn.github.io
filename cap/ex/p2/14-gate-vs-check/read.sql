-- 14-gate-vs-check: the two signals, read side by side on ONE node.
--
-- Run it on the DRIFTED FOLLOWER, never on the leader. The gate returns Clear
-- without asking anyone when this node is the leader - there is no reference
-- document to fetch, because it IS the reference - so a read taken on the
-- leader shows a clean bill of health on a cluster that has just been broken.
--
-- Read only.

-- ---------------------------------------------------------------------------
-- SIGNAL 1: the gate. Continuous, per table, cached, and it runs before it
-- answers, so it does not report a cluster nothing has looked at.
-- ---------------------------------------------------------------------------

\echo '-- every row yt_info(''W'') gives'
select name, left(value, 200) as value
  from json_to_recordset(yt_info('W')::json) as x(name text, value text)
 order by name;

-- What the names mean:
--   checked                 ONE row, and no table is blocked:
--                           "<n> table(s), no schema discrepancy"
--   <schema.table>          that table is blocked:
--                           "schema differs; suggested ignore_col: [<cols>]"
--   <schema.table>.fragment the SchemaGuard fragment that would converge it
--   <schema.table>.diff     the diff hunks behind it
--   ignore_sg               the gate is switched off cluster-wide
--   ignore_sg (<db>)        one database overrides it

\echo '-- the fragment and the hunks for one table, in full'
select value
  from json_to_recordset(yt_info('W')::json) as x(name text, value text)
 where name = 'public.sb_t.fragment';

select value
  from json_to_recordset(yt_info('W')::json) as x(name text, value text)
 where name = 'public.sb_t.diff';

-- The `W` report has a defect worth knowing before parsing any of this: the
-- extension spliced name, value and module into JSON with a bare `%s`, and
-- `W`'s own values are diff hunks that are themselves JSON plus a YAML
-- fragment full of newlines - so `W` had been emitting invalid JSON since the
-- gate was built. The fix is an RFC 8259 escaper and needs a rebuilt extension
-- library. Until that is deployed, read `W` as TEXT:
--
--   select yt_info('W');

-- ---------------------------------------------------------------------------
-- SIGNAL 2: a check row. On demand, whole-schema, and it stops nothing.
-- ---------------------------------------------------------------------------

\echo '-- ask every node for its whole schema'
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '0', 'yt:dump') returning id;

\set id 42

\echo '-- the verdict, and which nodes it names'
select msg from public.sge_history where id = :id;

\echo '-- which node differs, and what its text holds'
select node, state, md5, size
  from public.sge_history_check
 where history_id = :id
 order by node;

select md5, count, nodes, reference, texts
  from public.sge_history_check_groups
 where history_id = :id
 order by reference desc;

-- ---------------------------------------------------------------------------
-- The two answers are about different things, and neither replaces the other.
-- ---------------------------------------------------------------------------
--   the gate      every SYNCED table, continuously, columns and the primary
--                 key only, judged against the leader's document - and it DOES
--                 hold that table out of row comparison
--   a check row   every node's whole schema, once, when asked, nothing held
--                 back and no roll stopped
--
-- Three ways they part company, and each one is a reading an operator needs:
--
--   1. clear at the gate, named by a dump check: an index, a constraint, a
--      trigger, a function, a view, a grant or a policy is outside the gate's
--      scope entirely. ex/p2/14-three-depths/ blocks B and C.
--   2. clear at the gate, named by a snapshot or a dump check: ONE WIDENED
--      COLUMN. The gate judges it Amendable - SchemaGuard would extend the
--      size - so it is no drift to act on, while the text differs and a check
--      names the node.
--   3. the gate answers during a roll; a check row does NOT. A check is
--      refused outright while a roll runs, is halted or is left pending,
--      because the nodes differ by design then. In a mixed window the gate is
--      the only one of the two that will speak.
