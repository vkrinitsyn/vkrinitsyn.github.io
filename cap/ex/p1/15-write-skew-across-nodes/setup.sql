-- 15-write-skew-across-nodes/setup.sql - one invariant, two shapes.
--
-- Illustrative: the `on_call` half runs on any PostgreSQL; configuring either
-- table for replication needs a cluster.
--
-- The invariant is the oldest one in the isolation literature and it is the
-- right one here, because the chapter's practical rule is about exactly this
-- shape: a decision that depends on a row this transaction did not write.
--
--   At least one doctor must be on call for the night shift.
--
-- SHAPE 1, `on_call` - the invariant is over a PREDICATE. It is a property of
-- the set of rows matching `shift = 'night' and on_call`, and no single row
-- carries it. Nothing in the schema can refuse a write that breaks it,
-- because no write breaks it on its own.
--
-- SHAPE 2, `shift_cover` - the same invariant GATHERED ONTO ONE ROW, where a
-- CHECK constraint can see it. This is the chapter's first cure: "a constraint
-- in the database - evaluated at commit, on the node that holds the row".
--
-- Run: psql -f setup.sql                       (shape 1 only, any PostgreSQL)
--      psql -f setup.sql -v two="$CFG_TWO"     (both, replicated, on a node)

\set ON_ERROR_STOP on

drop table if exists on_call;
drop table if exists shift_cover;

create table on_call (
    doctor   text    primary key,
    shift    text    not null,
    on_call  boolean not null,
    last_by  text
);

create table shift_cover (
    shift     text not null primary key,
    on_call   int  not null,
    min_cover int  not null default 1,
    last_by   text,
    constraint cover_holds check (on_call >= min_cover)
);

\if :{?two}
  insert into public.yt_config (module, name, value)
       values ('A', '.' || current_database() || '.public.on_call', :'two')
  on conflict (module, name) do update set value = excluded.value;

  insert into public.yt_config (module, name, value)
       values ('A', '.' || current_database() || '.public.shift_cover', :'two')
  on conflict (module, name) do update set value = excluded.value;

  select x.name, x.value
    from json_to_recordset(
           yt_info('a:' || current_database() || '.public.on_call'))
         as x(name text, module text, value text)
   order by 1;
\else
  \echo ''
  \echo '(no -v two: tables created but not configured for replication.'
  \echo ' Rounds 1 and 2 of skew.sh work like this; rounds 3 and 4 do not.)'
\endif

\i reset.sql
