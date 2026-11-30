-- 20-map-from-rows/map.sql - the same inputs on every node, and a digest
-- that says whether the outputs agree.
--
-- Illustrative: needs a cluster node. Nothing here was run for the book.
--
-- The chapter: every node builds the same placement map from the same rows,
-- without asking anyone and without a new protocol. gossip.py argues about
-- what that bought against the design that was abandoned. This file is the
-- check on the claim itself, and it is built around one distinction that
-- matters more than anything else it prints:
--
--   DIFFERENT ROWS, different map            replication is behind. Ordinary,
--                                            bounded, and it fixes itself.
--
--   THE SAME ROWS, a different map           the rebuild differs. That is a
--                                            defect, and chapter 20 already
--                                            records one of its shapes - a
--                                            deleted row that left its entry
--                                            in the map until a restart.
--
-- So the file prints two digests, one over the inputs and one over the
-- outputs, and the useful reading is the pair rather than either one.
--
-- Run it on EVERY node and compare:
--
--   for h in host-a host-b host-c; do
--     echo "== $h"; psql -X -h "$h" -f map.sql
--   done
--
-- or, to compare just the two digests:
--
--   for h in host-a host-b host-c; do
--     printf '%-20s ' "$h"
--     psql -X -h "$h" -At -f map.sql | grep -E 'digest'
--   done

\set ON_ERROR_STOP off
\pset pager off
\pset null '-'

\echo ''
\echo '======================================================================'
\echo '1. who this is'
\echo '======================================================================'
\echo ''
\echo 'The identity payload, unfiltered, so the digests below can be'
\echo 'attributed. A node knows one thing about itself from its own instance'
\echo 'configuration - the zone it is in - and gossip.py part 3 is about that'
\echo 'being a second source for a fact the rows also carry.'
\echo ''

select x.name, x.value
  from json_to_recordset(yt_info('E')) as x(name text, value text)
 order by 1;

\echo ''
\echo '======================================================================'
\echo '2. the inputs: every configuration row, and a digest over them'
\echo '======================================================================'
\echo ''
\echo 'These rows are the map input. If two nodes digests differ here, they'
\echo 'are holding different configuration and everything below will differ'
\echo 'for a reason that has nothing to do with the map - read chapter 16 on'
\echo 'how a configuration row replicates, and give it time.'
\echo ''

select module, count(*) as rows
  from public.yt_config
 group by module
 order by module;

\echo ''

select md5(coalesce(
           string_agg(module || '|' || name || '|' || value,
                      chr(10) order by module, name), '')) as input_digest,
       count(*) as rows
  from public.yt_config;

\echo ''
\echo '======================================================================'
\echo '3. the outputs: what this node resolves, per table'
\echo '======================================================================'
\echo ''
\echo 'One row per table that has a configuration row of its own, with the'
\echo 'whole resolved payload. This is the map doing its job: the same rows'
\echo 'went in on every node, so the same values should come out.'
\echo ''
\echo 'The payload is printed, not parsed. Which field carries the holding'
\echo 'zones and which carries the writing zones depends on the build, and'
\echo 'ex/p1/13-roster-rows is where that convention comes from.'
\echo ''

with tbl as (
    -- Table rules are named for the table they govern, so the tail of the
    -- name is the table. Anything that does not look like a table rule is
    -- left out of section 3 and is still counted in section 2.
    select name,
           split_part(name, '.', 4) as table_name
      from public.yt_config
     where module = 'A'
       and name like '.' || current_database() || '.public.%'
)
select t.table_name,
       x.name as field,
       x.value
  from tbl t
 cross join lateral json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || t.table_name))
       as x(name text, module text, value text)
 order by t.table_name, x.name;

\echo ''
\echo '--- and the digest over all of it'
\echo ''

with tbl as (
    select split_part(name, '.', 4) as table_name
      from public.yt_config
     where module = 'A'
       and name like '.' || current_database() || '.public.%'
),
resolved as (
    select t.table_name, x.name as field, x.value
      from tbl t
     cross join lateral json_to_recordset(
             yt_info('a:' || current_database() || '.public.' || t.table_name))
           as x(name text, module text, value text)
)
select md5(coalesce(
           string_agg(table_name || '|' || field || '|' || coalesce(value, ''),
                      chr(10) order by table_name, field), '')) as map_digest,
       count(distinct table_name) as tables,
       count(*) as fields
  from resolved;

\echo ''
\echo '======================================================================'
\echo '4. how to read the pair'
\echo '======================================================================'
\echo ''
\echo 'Run this on every node and put the two digests side by side.'
\echo ''
\echo '  input same, map same          the claim of this chapter, holding.'
\echo '                                Every node built the same map from the'
\echo '                                same rows.'
\echo ''
\echo '  input DIFFERENT, map          replication is behind on at least one'
\echo '  different                     node. Expected, bounded, and it clears'
\echo '                                by itself - wait and run it again'
\echo '                                before concluding anything.'
\echo ''
\echo '  input same, map DIFFERENT     the interesting one. The same rows'
\echo '                                produced different maps, so the'
\echo '                                rebuild is where to look. Chapter 20'
\echo '                                records one shape of this already: a'
\echo '                                deleted row that replicated as its key'
\echo '                                alone and left its entry in the map'
\echo '                                until the next restart.'
\echo '                                ex/p1/20-zone-delete-refused is that'
\echo '                                file, and its part 4 counts how'
\echo '                                divided a cluster gets.'
\echo ''
\echo '  input DIFFERENT, map same     possible and not alarming: the rows'
\echo '                                that differ do not affect any table'
\echo '                                rule, which is most of them.'
\echo ''
\echo 'And one thing worth doing before any of that. Run it twice on the same'
\echo 'node, a minute apart. If the map digest moves while nothing is being'
\echo 'configured, the map is being rebuilt from something other than these'
\echo 'rows, and every reading above is void.'
\echo ''
\echo '======================================================================'
\echo '5. what this file cannot read'
\echo '======================================================================'
\echo ''
\echo 'The map. It reads what a node RESOLVES, which is downstream of the map'
\echo 'rather than the map itself - two nodes could resolve the same value'
\echo 'from different maps, and a node could hold a zone in its map that no'
\echo 'table rule names, so nothing here would show it. This book names no'
\echo 'call that returns the placement map a node built, and it is the single'
\echo 'read surface that would make this chapter central claim checkable in'
\echo 'one query instead of a digest and a loop.'
\echo ''
\echo 'The zone of any node but this one, independently of the rows. Section 1'
\echo 'is this node own view of itself; there is no way here to ask node B'
\echo 'what node B believes its own zone to be and compare that with what the'
\echo 'map says about node B. gossip.py part 3 is why that pair matters and'
\echo 'part 4 is what it costs when they disagree.'
\echo ''
\echo 'Whether the three unwired per-node fields hold anything. They are named'
\echo 'in the chapter as present and read by nothing, and a field read by'
\echo 'nothing is a field this file cannot find.'
\echo ''
\echo 'And how long any of this is true for. A digest is a reading at a'
\echo 'moment, and a cluster that is quiet while you take it is not evidence'
\echo 'about a cluster under configuration changes.'
\echo ''
