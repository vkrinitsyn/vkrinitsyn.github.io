-- 10-cluster-plan, step 3: each distinct plan once, with the nodes that make
-- it.
--
--   psql -v id=42 -f 03-groups.sql
--
-- The view <history table>_check_groups has one row per distinct md5 of a
-- check. It is replaced in place, made again only where it must be, and never
-- a reason a roll or a check stops.
--
-- The md5 a node is compared on is NOT the md5 of its text. It is taken from
-- the plan's statements plus, out of the digest, what each script does to that
-- node's schema and what could not be read. Three things are left out
-- deliberately:
--
--   the DML row counts  - a plan counts rows in the database as it is now, and
--                         under writes no two nodes count the same; a count of
--                         0 drops its line from the digest entirely
--   the plan's title    - it names a host
--   the folder          - the directory a script was read from
--
-- The text kept on the node has all of it. Only the comparison is narrowed,
-- which is why one group can hold several texts - hence the `texts` column.

\set ON_ERROR_STOP on

select md5,
       array_to_string(nodes, ', ') as nodes,
       count,          -- how many nodes have it
       reference,      -- the one most nodes have: the diff's left-hand side
       texts           -- how many distinct texts this one md5 covers
  from public.sge_history_check_groups
 where history_id = :id
 order by reference desc, count desc;

-- The reference group's text, which is what a reviewer reads first.
select body
  from public.sge_history_check_groups
 where history_id = :id and reference
 limit 1;

-- Where a group covers more than one text - a plan whose nodes counted
-- different numbers of rows - every node's own text is in the check table:
select node, body
  from public.sge_history_check
 where history_id = :id
   and md5 = (select md5 from public.sge_history_check_groups
               where history_id = :id and reference limit 1)
 order by node;
