-- 15-how-far-behind/setup.sql - one table, configured, on every node.
--
-- Illustrative: needs a cluster. Run on ONE node; the table arrives on the
-- others by the ordinary schema path.
--
-- The table is deliberately not `pulse`: ex/p1/11-paused-node uses that name
-- with a different shape, and the two examples are run against the same
-- database often enough that sharing a name would cost somebody an hour.
--
-- Run: psql -f setup.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool, never hand-written'
  \quit
\endif

drop table if exists gap_rows;

create table gap_rows (
    origin   text        not null,   -- which node wrote it
    seq      int         not null,   -- its own counter, not a shared sequence
    phase    text        not null,   -- which part of gap.sh wrote it
    payload  text        not null,   -- the bytes, so size can be measured
    at       timestamptz not null default clock_timestamp(),
    primary key (origin, seq)
);

-- (origin, seq) rather than a sequence, for the reason chapter 12's example
-- gives: a shared sequence makes every insert ask another node for a number,
-- and the point here is to write as fast as one node can.

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.gap_rows', :'two')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.gap_rows'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo 'Confirm on every other node before running gap.sh:'
\echo ''
\echo '  select count(*) from gap_rows;   -- 0, and no error'
\echo ''
