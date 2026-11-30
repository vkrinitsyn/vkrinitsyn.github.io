-- 18-move-the-leader/who-leads.sql - what to read before moving leadership,
-- and what to read after.
--
-- Illustrative: needs a cluster node. Run it on EVERY node, not one.
--
-- Two jobs, and the second is the one an operator skips.
--
--   after a handover   did leadership actually move, and does exactly one
--                      node think it leads? The defect the handover feature
--                      found was two nodes each holding the same term, and
--                      that state is READABLE - stepdown.py is the model of
--                      how it arises.
--
--   before a handover  is the target a reasonable leader? The promote
--                      request's force flag bypasses the candidate's own
--                      eligibility gate, so the operator is the only thing
--                      checking. The chapter says the asymmetry is right,
--                      and it is; it does not say that the check moves to
--                      the operator, and it does.
--
-- Nothing in this file is parsed. ex/p1/13-roster-rows says why: which field
-- carries leadership, state or position depends on the build, so a script
-- that greps for one name is a script that can report the wrong answer
-- confidently. Read the output.
--
-- Run: psql -f who-leads.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo ''
\echo '=== 1. who this node is, and who it thinks leads ==='
\echo ''

select current_setting('yt.node', true)                  as this_node,
       inet_server_addr()                                as this_address;

select x.module, x.name, x.value
  from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text)
 where x.name ilike '%lead%' or x.name ilike '%term%'
    or x.name ilike '%node%' or x.name ilike '%role%'
    or x.name ilike '%state%'
 order by 1, 2;

\echo ''
\echo 'Run this on every node and put the answers side by side. Two things'
\echo 'to look for, and the second is the interesting one:'
\echo ''
\echo '  * every node names the SAME leader. Until they do, the handover is'
\echo '    still settling - the chapter measured about twelve seconds.'
\echo '  * exactly ONE node names ITSELF. Two nodes naming themselves, at'
\echo '    the same term, is the defect the handover feature uncovered: a'
\echo '    confirm used to repoint the pointer without standing the'
\echo '    incumbent down. It is fixed; it is also the single most useful'
\echo '    thing to check after a handover, because it is the state that'
\echo '    does not resolve itself.'
\echo ''

\echo '=== 2. the whole payload, because the filter above is a guess ==='
\echo ''
-- The filter in section 1 matches on field names, and field names are a
-- build detail. This section is the same payload unfiltered, so that a
-- field this file does not know about is still in front of the reader.
select x.module, x.name, x.value
  from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text)
 order by 1, 2;

\echo ''
\echo '=== 3. is this node a reasonable leader? ==='
\echo ''
-- The eligibility gate the force flag bypasses is the candidate's own. A
-- node that is behind would refuse to nominate itself and can still be
-- promoted. So before promoting a node, read how far behind it is.
--
-- ex/p1/15-how-far-behind is the file about this payload and about what
-- "behind" does and does not mean. The short version: a node that is
-- paused is not behind, it is outside, and promoting it is a different
-- mistake from promoting one that is merely lagging.
select x.module, x.name, x.value
  from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text)
 where x.name ilike '%complete%' or x.name ilike '%missing%'
    or x.name ilike '%least%'    or x.name ilike '%last%'
 order by 1, 2;

\echo ''
\echo 'A node with anything missing is a node that would have refused'
\echo 'itself. Promote it and the cluster has a leader that has to catch up'
\echo 'before it can do the job - chapter 12 is what that costs, and this'
\echo 'book publishes no measurement of it.'
\echo ''

\echo '=== 4. and its standing in the roster ==='
\echo ''
-- Chapter 13's roster is a table, which is the point of chapter 13. The
-- two columns that matter here are whatever carries state and position;
-- `rank` is in the payload and ships frozen behind two configuration gates
-- that default off, so it is not an answer to anything today.
select *
  from roster
 order by 1;

\echo ''
\echo '=== 5. one line per node, for comparing them ==='
\echo ''
-- Run on every node. These should all be the same except for `this_node`.
-- A node whose digest differs holds a different roster, which is
-- ex/p1/13-minority-cannot-elect's whole subject and a reason to stop
-- before promoting anything.
select current_setting('yt.node', true)                  as this_node,
       count(*)                                          as roster_rows,
       md5(string_agg(uuid || '=' || endpoint, ',' order by uuid))
                                                         as roster_digest
  from roster;
