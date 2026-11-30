-- 01-cap-partition/round2.sql - the same partition, the majority level.
--
-- Illustrative. Heal the partition first, change the rule, then isolate node 3
-- again and run the write on BOTH sides. Same schema, same partition, opposite
-- letter given up.
--
--   psql -v cfg_half="$HALF" -v half=rule  -f round2.sql   # node 1, healed
--   ./partition.sh isolate                                 # node 3
--   psql -v half=write -f round2.sql                       # node 1: commits
--   psql -v half=write -f round2.sql                       # node 3: refused
--
-- The encoded value comes from the operator tool; see register.sql's header.

\set ON_ERROR_STOP on

\if :'half' = 'rule'
    update public.yt_config
       set value = :'cfg_half'
     where module = 'A'
       and name = '.' || current_database() || '.public.register';
    \echo '--- the effective rule now, field by field, with its sources'
    select * from json_to_recordset(
             yt_info('a:' || current_database() || '.public.register'))
        as x(name text, module text, value text);
    \quit
\endif

select current_setting('yt.node', true) as this_node, now() as at;

-- Deliberately NOT wrapped in ON_ERROR_STOP's exit: the refusal is the result
-- this half of the example is here to produce.
\set ON_ERROR_STOP off
begin;
update register set value = 99, changed = now() where id = 1;
commit;
\set ON_ERROR_STOP on

\echo '--- what the row holds on this node afterwards'
select id, value, changed from register where id = 1;
