-- 14-groups: what a reviewer reads after a check, in four queries.
--
-- Run on the ORIGIN of the check - the node its row was written on. The texts
-- are local to that node, like the history itself.
--
--   psql -X -v id=42 -d app -h n1 -f groups.sql

\set id 42

\echo '-- 1. the verdict, and which kind of check this was'
select h.msg, h.ok, c.kind, count(*) as node_rows
  from public.sge_history h
  join public.sge_history_check c on c.history_id = h.id
 where h.id = :id
 group by h.msg, h.ok, c.kind;

\echo '-- 2. the groups: one row per distinct md5, reference first'
select md5,
       count                  as nodes_in_group,
       texts                  as distinct_texts_inside,
       reference,
       length(body)           as body_bytes,
       nodes
  from public.sge_history_check_groups
 where history_id = :id
 order by reference desc, count desc;

\echo '-- 3. the nodes that are in NO group, and why'
-- md5 is NULL for every state that produced no text, and the view filters those
-- out. A node here answered nothing, errored, or the check was refused.
select node, state
  from public.sge_history_check
 where history_id = :id and md5 is null
 order by node;

\echo '-- 4. how much reading the grouping saved'
select count(*)                       as texts_without_the_view,
       count(distinct md5)            as groups_to_read,
       sum(case when md5 is null then 1 else 0 end) as no_text_at_all
  from public.sge_history_check
 where history_id = :id;

\echo '-- the reference group''s text, to read first:'
\echo '--   select body from public.sge_history_check_groups'
\echo '--    where history_id = :id and reference;'
\echo '-- and the difference between groups is diff-groups.sh'
