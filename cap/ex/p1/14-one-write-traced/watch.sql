-- 14-one-write-traced/watch.sql - one node's record of what it saw, when.
--
-- Illustrative: needs a cluster. Run on EVERY node, including the origin,
-- starting before the write and finishing after it.
--
-- Three stages of the five are observable on a party member with nothing but
-- standard PostgreSQL, which is why this file needs no product internals:
--
--   the modify fan-out   the row's new value becomes visible to this node's
--                        own apply transaction - but NOT to anyone else,
--                        because that transaction is still open
--   prepare              a row appears in pg_prepared_xacts. This is
--                        PostgreSQL's own two-phase commit, so the prepare
--                        stage is a catalogue view rather than a log line.
--   complete             the prepared row disappears and the new value
--                        becomes visible to everybody
--
-- Checkin and set_data happen between the origin and its local daemon, and
-- are not visible from SQL at all. The origin's own timestamps in trace.sh
-- bracket them.
--
-- Sampling is EDGE TRIGGERED: a row is written only when something changes,
-- so the table holds the transitions and not the polling.
--
-- Run: psql -f watch.sql -v seconds=20

\set ON_ERROR_STOP on
\if :{?seconds} \else
  \echo 'STOP: pass -v seconds=<how long to watch>'
  \quit
\endif

-- Not replicated: each node's record of its own observations. A replicated
-- trace table would be answering a different question, and would also put
-- the thing being measured inside the measurement.
create table if not exists trace (
    seen_at   timestamptz not null,
    node      text,
    prepared  int,
    gid       text,
    amount    bigint,
    note      text
);
truncate trace;

do $$
declare
    deadline  timestamptz := clock_timestamp()
                             + (:'seconds' || ' seconds')::interval;
    me        text := current_setting('yt.node', true);
    p_now     int;
    g_now     text;
    a_now     bigint;
    p_last    int := -1;
    g_last    text := '!';
    a_last    bigint := -1;
begin
    insert into trace values (clock_timestamp(), me, null, null, null,
                              'watch started');
    while clock_timestamp() < deadline loop
        -- Each statement inside a function takes a fresh snapshot under READ
        -- COMMITTED, which is the only reason this loop can see anything
        -- change while sitting in one transaction.
        select count(*), min(gid) into p_now, g_now
          from pg_prepared_xacts where database = current_database();
        select amount into a_now from accounts where id = 7;

        if p_now is distinct from p_last
           or g_now is distinct from g_last
           or a_now is distinct from a_last then
            insert into trace values (
                clock_timestamp(), me, p_now, g_now, a_now,
                case
                  when p_now > coalesce(p_last, 0) then 'PREPARED appeared'
                  when p_now < coalesce(p_last, 0) then 'prepared resolved'
                  when a_now is distinct from a_last then 'amount changed'
                  else 'change'
                end);
            p_last := p_now;
            g_last := g_now;
            a_last := a_now;
        end if;
    end loop;
    insert into trace values (clock_timestamp(), me, null, null, null,
                              'watch ended');
end $$;

select seen_at, node, prepared, gid, amount, note
  from trace
 order by seen_at;
