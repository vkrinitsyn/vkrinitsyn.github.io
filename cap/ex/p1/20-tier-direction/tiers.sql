-- 20-tier-direction/tiers.sql - the shape read out of the rows, and the
-- direction rule computed from them in SQL.
--
-- Illustrative: needs a cluster. Nothing here was run for the book.
--
-- The chapter's claim is that the cluster's shape is DATA: one row per node
-- saying which zone it is in, one row per zone saying which tier it sits on,
-- and every node building the same map from the same rows. A claim about data
-- is a claim a SELECT can check, which is what this file is.
--
-- It is in two halves and they are different in kind.
--
--   Sections 1 and 2 READ. They print what this node knows about itself and
--   every configuration row it holds, and they parse nothing - which field
--   carries a zone and which module carries the zone rows depends on the
--   build, and this book names neither.
--
--   Sections 3 and 4 COMPUTE. They are the direction rule and the crossing
--   test written again, in SQL, from a zone-to-tier map YOU fill in out of
--   section 2. That is the point of them: a second independent reading of
--   three sentences of prose, which can be checked against direction.py and
--   against what the cluster actually does with a record.
--
-- Run:
--   psql -X -h <node> -f tiers.sql
--   psql -X -h <node> -v hold=eu,hub -v noup=yes -v nodown=no -f tiers.sql
--
-- Defaults are set below, so it runs with no variables at all.

\set ON_ERROR_STOP off
\pset pager off

\if :{?hold} \else
  \set hold 'eu,hub'
\endif
\if :{?noup} \else
  \set noup 'yes'
\endif
\if :{?nodown} \else
  \set nodown 'no'
\endif

\echo ''
\echo '======================================================================'
\echo '1. what this node knows about itself'
\echo '======================================================================'
\echo ''
\echo 'The whole identity payload, unfiltered. A node knows one thing about'
\echo 'itself from its own instance configuration - the name of the zone it is'
\echo 'in - and everything else about the shape comes from rows. Find the zone'
\echo 'in here, and the term and node number beside it.'
\echo ''
\echo 'Read it, do not grep it: which field carries the zone depends on the'
\echo 'build, and ex/p1/13-roster-rows is where that rule comes from.'
\echo ''

select x.name, x.value
  from json_to_recordset(yt_info('E')) as x(name text, value text)
 order by 1;

\echo ''
\echo '======================================================================'
\echo '2. every configuration row this node holds'
\echo '======================================================================'
\echo ''
\echo 'One row per node saying which zone that node is in, one row per zone'
\echo 'saying which tier it sits on, and the table rules beside them. This file'
\echo 'does NOT know which module letter carries which of those, because the'
\echo 'chapter does not say - so here is all of it, grouped by module, and the'
\echo 'zone and tier rows are in there to be found by eye.'
\echo ''
\echo 'Two things to look for while you are in here. Whether a module you did'
\echo 'not expect carries zone or shard rows, which is the leader-restriction'
\echo 'gap in the chapter section about where the argument fails. And whether'
\echo 'any node names a zone that has no tier row of its own - that node is'
\echo 'untiered, and direction.py part 3 is what the two wrong defaults would'
\echo 'do with it.'
\echo ''

select module,
       count(*) as rows,
       min(length(value)) as min_len,
       max(length(value)) as max_len
  from public.yt_config
 group by module
 order by module;

\echo ''
\echo '--- and the rows themselves, shortened to keep the width honest'
\echo ''

select module,
       name,
       case when length(value) > 48
            then substr(value, 1, 45) || '...'
            else value end as value
  from public.yt_config
 order by module, name;

\echo ''
\echo '======================================================================'
\echo '3. the direction rule, computed in SQL'
\echo '======================================================================'
\echo ''
\echo 'EDIT THE MAP BELOW from what section 2 showed, then read the matrix.'
\echo 'Zero is the top. A zone with no tier is written as null here, on'
\echo 'purpose: the whole claim of the chapter rests on what happens to it.'
\echo ''
\echo 'Every pair should answer up, down or neither, and the chapter says'
\echo 'neither is the answer for a same-zone peer, for an unzoned node and for'
\echo 'an untiered zone. Count the rows that are not neither - on a flat'
\echo 'cluster that count has to be zero.'
\echo ''

with zone_tier(zone, tier) as (
    -- ======================= EDIT THIS BLOCK ============================
    values ('eu',  1),
           ('us',  1),
           ('hub', 0),
           ('lab', null)        -- a zone that exists and carries no tier
    -- ====================================================================
),
pairs as (
    select a.zone as from_zone, a.tier as from_tier,
           b.zone as to_zone,   b.tier as to_tier
      from zone_tier a, zone_tier b
)
select from_zone,
       to_zone,
       coalesce(from_tier::text, '-') as from_tier,
       coalesce(to_tier::text, '-')   as to_tier,
       case
         when from_zone = to_zone            then 'neither'
         when from_tier is null              then 'neither'
         when to_tier   is null              then 'neither'
         when to_tier < from_tier            then 'up'
         when to_tier > from_tier            then 'down'
         else 'neither'
       end as direction
  from pairs
 order by from_zone, to_zone;

\echo ''
\echo '--- the same thing as four numbers'
\echo ''

with zone_tier(zone, tier) as (
    values ('eu', 1), ('us', 1), ('hub', 0), ('lab', null)
),
d as (
    select case
             when a.zone = b.zone     then 'neither'
             when a.tier is null      then 'neither'
             when b.tier is null      then 'neither'
             when b.tier < a.tier     then 'up'
             when b.tier > a.tier     then 'down'
             else 'neither'
           end as direction
      from zone_tier a, zone_tier b
     where a.zone <> b.zone
)
select direction, count(*) as pairs
  from d
 group by direction
 order by 1;

\echo ''
\echo '======================================================================'
\echo '4. the crossing test for one table'
\echo '======================================================================'
\echo ''
\echo 'Membership and the tier hop together. The direction half can only'
\echo 'withhold a record from a zone that would otherwise have received it, so'
\echo 'the two halves are reported separately and the column that stopped a'
\echo 'record is the interesting one.'
\echo ''
\echo 'Variables: hold is the comma list of zones that hold the table, noup'
\echo 'and nodown are yes or no. Current values:'
\echo ''

select :'hold' as hold, :'noup' as no_up, :'nodown' as no_down;

\echo ''

with zone_tier(zone, tier) as (
    values ('eu', 1), ('us', 1), ('hub', 0), ('lab', null)
),
rule as (
    select string_to_array(:'hold', ',') as hold_zones,
           (:'noup'   = 'yes')           as no_up,
           (:'nodown' = 'yes')           as no_down
),
step as (
    select a.zone as from_zone,
           b.zone as to_zone,
           b.zone = any (r.hold_zones) as holder,
           case
             when a.zone = b.zone  then 'neither'
             when a.tier is null   then 'neither'
             when b.tier is null   then 'neither'
             when b.tier < a.tier  then 'up'
             when b.tier > a.tier  then 'down'
             else 'neither'
           end as direction,
           r.no_up, r.no_down
      from zone_tier a, zone_tier b, rule r
     where a.zone <> b.zone
)
select from_zone,
       to_zone,
       holder,
       direction,
       case
         when not holder                          then 'stopped: membership'
         when direction = 'up'   and no_up        then 'stopped: direction'
         when direction = 'down' and no_down      then 'stopped: direction'
         else 'delivered'
       end as outcome
  from step
 order by from_zone, to_zone;

\echo ''
\echo '--- and which half did the work'
\echo ''

with zone_tier(zone, tier) as (
    values ('eu', 1), ('us', 1), ('hub', 0), ('lab', null)
),
rule as (
    select string_to_array(:'hold', ',') as hold_zones,
           (:'noup'   = 'yes')           as no_up,
           (:'nodown' = 'yes')           as no_down
),
step as (
    select b.zone = any (r.hold_zones) as holder,
           case
             when a.zone = b.zone  then 'neither'
             when a.tier is null   then 'neither'
             when b.tier is null   then 'neither'
             when b.tier < a.tier  then 'up'
             when b.tier > a.tier  then 'down'
             else 'neither'
           end as direction,
           r.no_up, r.no_down
      from zone_tier a, zone_tier b, rule r
     where a.zone <> b.zone
)
select count(*) filter (where not holder) as stopped_membership,
       count(*) filter (where holder
                          and ((direction = 'up' and no_up)
                            or (direction = 'down' and no_down)))
           as stopped_direction,
       count(*) filter (where holder
                          and not ((direction = 'up' and no_up)
                                or (direction = 'down' and no_down)))
           as delivered
  from step;

\echo ''
\echo '======================================================================'
\echo '5. what this file cannot read'
\echo '======================================================================'
\echo ''
\echo 'The map itself. Section 2 prints the rows and section 3 asks you to'
\echo 'transcribe them, because this book names no call that returns the'
\echo 'placement map a node built - and that is the gap, not an oversight of'
\echo 'this file. One call per node returning zone, tier and the direction to'
\echo 'every peer would make the chapter central claim checkable in one query'
\echo 'instead of three sections and a transcription.'
\echo ''
\echo 'Whether the other nodes agree. A map read on one node is one reading;'
\echo 'ex/p1/20-map-from-rows is the comparison across nodes, and it is the'
\echo 'claim that matters, because every rule here is computed from the map'
\echo 'and two nodes with different maps enforce different rules.'
\echo ''
\echo 'What the cluster actually does with a record. Sections 3 and 4 are the'
\echo 'rule as this file reads the chapter. They agree with direction.py'
\echo 'because both were written from the same three sentences, which is a'
\echo 'check on the reading and not on the code. Pointing a real record at a'
\echo 'tier boundary and seeing it withheld needs two tiers in a live cluster'
\echo 'and a table held on both sides of the boundary.'
\echo ''
\echo 'And a tier deeper than two. Nothing in this book measures one.'
\echo ''
