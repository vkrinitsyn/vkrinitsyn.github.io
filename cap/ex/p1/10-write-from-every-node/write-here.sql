-- 10-write-from-every-node/write-here.sql - a write, wherever you are.
--
-- Illustrative: run on a cluster of your own. The point is what the file does
-- NOT contain: there is no node name, no key range, no hash, no map, and no
-- question of which node owns this row.
--
-- Run on each node in turn:
--   psql -h node1 -v who=node1 -f write-here.sql
--   psql -h node2 -v who=node2 -f write-here.sql
--   psql -h node3 -v who=node3 -f write-here.sql
--
-- and then read-back.sql everywhere.

\set ON_ERROR_STOP on
\if :{?who} \else \set who 'somewhere' \endif

create table if not exists note (
    id       bigint generated always as identity primary key,
    written_by text not null,
    written_at timestamptz not null default now(),
    body     text not null
);

-- The write. Note the shape of it: ordinary SQL, against the table, with no
-- routing decision anywhere in the statement or around it.
insert into note (written_by, body)
     values (:'who', 'written at ' || :'who' || ', with no router consulted')
  returning id, written_by, written_at;

-- What this node thinks the whole table says, right now.
select id, written_by, written_at from note order by id;

\echo ''
\echo 'This node accepted a write to a table it does not own, because no'
\echo 'node owns it. Compare the router.sql in this directory, which is what'
\echo 'the application would have had to contain instead.'
