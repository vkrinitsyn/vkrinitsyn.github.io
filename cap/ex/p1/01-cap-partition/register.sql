-- 01-cap-partition/register.sql - the register, and its two rules.
--
-- Illustrative: run on node 1 of a three-node lab, after the cluster is up and
-- a leader is elected.
--
-- The per-table rule lives in one configuration row, module 'A', named
-- '<database>.<schema>.<table>'. Its value is an encoded structure, not text:
-- the operator tool produces it, and the information call reads the effective
-- rule back in plain columns. Produce the two values first -
--
--   ytctl --encode-table-cfg ...                  (cheapest level, see ch16)
--   ytctl --encode-table-cfg ...                  (majority level,  see ch16)
--
-- - and pass them in, rather than writing a base64 string by hand:
--
--   psql -v cfg_cheap="$CHEAP" -v cfg_half="$HALF" -f register.sql
--
-- Nothing here hand-writes an encoded value, because a wrong one is accepted
-- and then behaves as something else. Chapter 29's lint pass exists for the
-- same reason.

\set ON_ERROR_STOP on

create table if not exists register (
    id       int primary key,
    value    bigint      not null,
    changed  timestamptz not null default now()
);

insert into register (id, value) values (1, 100)
    on conflict (id) do update set value = 100, changed = now();

-- The cheapest level: the origin commits alone, peers receive the row by the
-- asynchronous apply. Strong on write, eventual on read - chapter 16.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.register', :'cfg_cheap')
on conflict (module, name) do update set value = excluded.value;

-- Read the rule back as the cluster resolves it, with the source of every field
-- that came from a fallback rather than from this row (chapter 29).
select * from json_to_recordset(
         yt_info('a:' || current_database() || '.public.register'))
    as x(name text, module text, value text);
