-- 16-strongest-wins/schema.sql - the two tables the chapter names.
--
-- Illustrative: needs a cluster node.
--
-- "Writing one telemetry row inside a ledger transaction does not get
-- telemetry's cheap level; it gets the ledger's expensive one, for both
-- rows, for that transaction."
--
-- So: a ledger, configured at the expensive level, and a telemetry table,
-- configured at the cheap one. Both encoded values come from the operator
-- tool.
--
-- Run: psql -f schema.sql -v half="$CFG_HALF" -v zero="$CFG_ZERO"

\set ON_ERROR_STOP on
\if :{?half} \else \echo 'STOP: -v half=... from the operator tool' \quit \endif
\if :{?zero} \else \echo 'STOP: -v zero=... from the operator tool' \quit \endif

drop table if exists ledger_acct;
drop table if exists telemetry;

create table ledger_acct (
    id      int    primary key,
    balance bigint not null
);

-- No sequence: a cluster number per insert would be a round trip of its own
-- on some levels and none on others, and the measurement would then be of
-- two things at once. See ex/p1/16-levels-side-by-side for the same note.
create table telemetry (
    id   uuid        primary key default gen_random_uuid(),
    at   timestamptz not null default clock_timestamp(),
    note text        not null
);

insert into ledger_acct (id, balance)
select g, 1000000 from generate_series(1, 100) g;

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.ledger_acct', :'half')
on conflict (module, name) do update set value = excluded.value;

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.telemetry', :'zero')
on conflict (module, name) do update set value = excluded.value;

\echo ''
\echo '-- the two levels, as they are IN EFFECT, not as written:'
\echo ''

select 'ledger_acct' as table_name, x.name as field, x.value as effective
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.ledger_acct'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'
union all
select 'telemetry', x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.telemetry'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'
 order by 1, 2;

\echo ''
\echo 'Confirm the two are DIFFERENT before measuring anything. If they read'
\echo 'the same, the measurement that follows has nothing to say, and the'
\echo 'first place to look is ex/p1/16-levels-side-by-side/written-vs-effective.sql'
\echo 'rather than the numbers.'
