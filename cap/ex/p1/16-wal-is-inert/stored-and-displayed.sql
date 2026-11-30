-- 16-wal-is-inert/stored-and-displayed.sql - the hazard, which is not the
-- missing behaviour.
--
-- Illustrative: needs a cluster node.
--
-- The chapter's blunt version:
--
--   A configuration field that is accepted, stored, displayed and ignored
--   is worse than a missing one: an operator who sets none plus `wal=half`
--   believes they have an ordered log on the peers, and they have nothing
--   at all. Until the field is wired, the only honest reading of `wal` is
--   that it is not a setting.
--
-- Four words in that sentence are checkable from SQL, and this file checks
-- them one at a time:
--
--   accepted   does writing it raise anything?            no
--   stored     is it in the row afterwards?                yes
--   displayed  does yt_info report it back?                yes
--   ignored    - not checkable here. bound.py and inert.sh
--
-- The first three are the hazard. A field that raised on write, or vanished
-- from the row, or was absent from the resolved view would warn its
-- operator. This one does none of those things.
--
-- Run: psql -f stored-and-displayed.sql -v none_wal_half="$CFG_NONE_WAL_HALF"

\set ON_ERROR_STOP off
\set VERBOSITY verbose
\pset null '-'

\if :{?none_wal_half} \else
  \echo 'STOP: pass -v none_wal_half=... from the operator tool: a'
  \echo '      configuration with cluster_commit none and wal half.'
  \echo '      Encode it there; do not hand-write it.'
  \quit
\endif

\echo ''
\echo '=== accepted: does writing none + wal=half raise anything? ==='
\echo ''

drop table if exists wal_probe;
create table wal_probe (
    id   uuid        primary key default gen_random_uuid(),
    at   timestamptz not null default clock_timestamp(),
    note text        not null
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.wal_probe',
             :'none_wal_half')
on conflict (module, name) do update set value = excluded.value;

\echo ''
\echo '--> no error above. The combination was accepted. Compare with'
\echo '    §Combinations the system now refuses, where placement with'
\echo '    half or all IS refused where the row is written, with the'
\echo '    reason and the mode to use instead. That guard exists. This'
\echo '    one does not, and the chapter says so: "Nothing in the system'
\echo '    warns that it is inert."'
\echo ''

\echo '=== stored: is it in the row? ==='
\echo ''

select module, name, value, length(value) as encoded_length
  from public.yt_config
 where module = 'A' and name like '%wal_probe';

\echo ''
\echo '=== displayed: does the resolved view report it back? ==='
\echo ''
-- If this prints a wal field with the value that was set, the operator has
-- every confirmation an operator normally gets. Nothing about this output
-- distinguishes a wired field from an unwired one, and that is the point.

select x.name                                      as field,
       x.value                                     as effective,
       case when x.name ilike '%wal%'
            then 'READ THE CHAPTER BEFORE TRUSTING THIS FIELD'
            else '' end                            as caveat
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.wal_probe'))
       as x(name text, module text, value text)
 order by (x.name ilike '%wal%') desc, 1;

\echo ''
\echo '=== and the two fields side by side, which is the whole problem ==='
\echo ''
-- cluster_commit and wal take the same five values and sit on the same row.
-- One of them decides who commits before the client is answered. The other
-- decides nothing. From the row, from the resolved view, and from the
-- operator tooling, they look alike.

select x.name                                      as field,
       x.value                                     as effective,
       case when x.name ilike '%wal%'      then 'does nothing'
            when x.name ilike '%commit%'   then 'decides the commit'
            else '' end                            as what_it_does
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.wal_probe'))
       as x(name text, module text, value text)
 where x.name ilike '%wal%' or x.name ilike '%commit%'
 order by 1;

\echo ''
\echo '=== one write, and then go and look at the peers ==='
\echo ''

insert into wal_probe (note) values ('none + wal=half, written once');

select count(*) as rows_on_this_node from wal_probe;

\echo ''
\echo 'On every OTHER node, now and in ten minutes:'
\echo ''
\echo '    select count(*) from wal_probe;    -- expect 0, and 0 later'
\echo ''
\echo 'Zero is `none` behaving exactly as documented - the table is'
\echo 'registered and not replicated. What `wal=half` was supposed to add'
\echo 'is not a row but a log entry, which is not visible from SQL on any'
\echo 'node, and that is precisely why the field could sit unwired without'
\echo 'anybody noticing. inert.sh times the transaction instead, because a'
\echo 'push that happened would have cost something.'
