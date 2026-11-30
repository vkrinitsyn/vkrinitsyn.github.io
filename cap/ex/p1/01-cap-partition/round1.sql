-- 01-cap-partition/round1.sql - the cheapest level, under a partition.
--
-- Illustrative. Run the WRITE half on node 1 (majority side) and the READ half
-- on node 3 (minority side), while partition.sh has node 3 isolated.
--
--   psql -v half=write -f round1.sql      # on node 1
--   psql -v half=read  -f round1.sql      # on node 3
--
-- Two observers, one register, two answers at the same moment.

\set ON_ERROR_STOP on
\if :{?half}
\else
  \echo 'pass -v half=write or -v half=read'
  \quit
\endif

select current_setting('yt.node', true) as this_node, now() as at;

\if :'half' = 'write'
    begin;
    update register set value = 42, changed = now() where id = 1;
    commit;
    \echo '--- committed on the majority side'
    select id, value, changed from register where id = 1;
\else
    \echo '--- read on the minority side, which cannot hear that write'
    select id, value, changed from register where id = 1;
    \echo '--- and what this node believes about the cluster'
    select * from json_to_recordset(yt_info('E')) as x(name text, value text);
\endif
