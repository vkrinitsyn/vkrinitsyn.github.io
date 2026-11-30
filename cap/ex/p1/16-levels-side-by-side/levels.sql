-- 16-levels-side-by-side/levels.sql - set one level, then prove it is set.
--
-- Illustrative: needs a cluster node. Called once per level by run.sh.
--
-- The point of the file is the second half. Setting a level is one upsert.
-- Confirming that the level you set is the level in effect is the part the
-- chapter says people skip, and the part that cost real debugging time.
--
-- Run: psql -f levels.sql -v label=half -v lvl="$CFG_HALF"

\set ON_ERROR_STOP on
\if :{?lvl}   \else \echo 'STOP: -v lvl=... from the operator tool' \quit \endif
\if :{?label} \else \echo 'STOP: -v label=...' \quit \endif

\echo ''
\echo '================ level: :label ================'
\echo ''

-- No sequence anywhere in this table, deliberately. A `bigserial` would
-- make every insert take a cluster number through `yt_nextval`, which is a
-- round trip of its own on some levels and none on others - and the timing
-- below would then be measuring two things at once. `gen_random_uuid()` is
-- evaluated at the origin and shipped as a value, like any other default.
create table if not exists level_probe (
    id      uuid        primary key default gen_random_uuid(),
    level   text        not null,
    origin  inet        not null default inet_server_addr(),
    at      timestamptz not null default clock_timestamp()
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.level_probe', :'lvl')
on conflict (module, name) do update set value = excluded.value;

\echo '-- what is in effect NOW, not what was written:'
\echo ''

select x.name                                   as field,
       x.value                                  as effective
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.level_probe'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo '-- the mode and the count, which are the two halves of a level:'
\echo ''
-- The chapter: "The commit level is one small message: a mode, and a node
-- count that parameterises it. The count includes the originating node
-- itself, and a count of zero means it was not configured rather than
-- meaning zero nodes."
--
-- So a count of 0 beside mode `nodes` is the one-writable-node level, and a
-- count of 0 beside `all` means the maximum. Those are different sentences
-- and the row does not say which it is - the mode does.

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.level_probe'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'  or x.name ilike '%sequential%'
 order by 1;

\echo ''
\echo '-- and one write at this level, timed:'
\echo ''

\timing on
begin;
insert into level_probe (level) values (:'label');
commit;
\timing off

select count(*)                          as rows_here,
       count(*) filter (where level = :'label') as rows_at_this_level
  from level_probe;
