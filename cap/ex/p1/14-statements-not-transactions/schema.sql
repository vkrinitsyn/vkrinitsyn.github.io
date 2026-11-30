-- 14-statements-not-transactions/schema.sql - four tables, one per statement
-- the transactions will write.
--
-- Illustrative: needs a cluster.
--
-- Separate tables rather than one table written four times, so that the
-- statement count is the only thing that varies. Four writes to one row would
-- also be varying the lock contention and, inside one transaction, the
-- `version` of chapter 12's apply key.
--
-- Run: psql -f schema.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool, never hand-written'
  \quit
\endif

do $$
declare
    t text;
begin
    foreach t in array array['bill_a', 'bill_b', 'bill_c'] loop
        execute format(
            'drop table if exists %I', t);
        execute format(
            'create table %I (id int primary key, amount bigint not null)', t);
        execute format(
            'insert into %I select g, 1000 from generate_series(1, 10000) g',
            t);
    end loop;
end $$;

insert into public.yt_config (module, name, value)
select 'A', '.' || current_database() || '.public.' || t, :'two'
  from unnest(array['bill_a', 'bill_b', 'bill_c']) as t
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from unnest(array['bill_a', 'bill_b', 'bill_c']) as t,
       json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || t))
       as x(name text, module text, value text)
 where x.name in ('nodes', 'half', 'at_least', 'sc')
 order by 1, 2;

\echo ''
\echo 'ready. Three tables, 10000 rows each, same level on all three.'
