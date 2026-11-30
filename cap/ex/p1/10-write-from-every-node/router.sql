-- 10-write-from-every-node/router.sql - the thing the other file does not have.
--
-- Illustrative. The first of chapter 10's five substitutes. Nothing here runs
-- against a cluster: it is a shard router written out in full, in SQL, so the
-- size of it can be compared with write-here.sql on the page.
--
-- Run: psql -f router.sql       (any plain PostgreSQL; it touches no cluster)

\set ON_ERROR_STOP on

drop schema if exists router cascade;
create schema router;
set search_path = router, public;

----------------------------------------------------------------------
-- 1. THE MAP. The first thing a router needs and the first thing to be
--    wrong. It has to live somewhere, be readable by every instance of
--    every service, and be updated atomically with a data move.
----------------------------------------------------------------------
create table shard (
    id        int primary key,
    host      text not null,
    writable  boolean not null default true,
    lo        bigint not null,       -- key range, inclusive
    hi        bigint not null,       -- exclusive
    version   int not null,
    constraint shard_range check (lo < hi)
);

insert into shard (id, host, lo, hi, version) values
  (1, 'shard-a', 0,          1000000000, 1),
  (2, 'shard-b', 1000000000, 2000000000, 1),
  (3, 'shard-c', 2000000000, 4000000000, 1);

----------------------------------------------------------------------
-- 2. THE LOOKUP. Every write and every read goes through this, in every
--    service, in every language any of them is written in.
----------------------------------------------------------------------
create function route(p_key bigint) returns text language plpgsql as $$
declare v_host text; v_writable boolean;
begin
    select host, writable into v_host, v_writable
      from shard where p_key >= lo and p_key < hi;
    if not found then
        -- Key outside every range. This happens the first time anybody
        -- uses a bigger id space than the map was written for.
        raise exception 'no shard for key %', p_key;
    end if;
    if not v_writable then
        raise exception 'shard for key % is not writable (a move is in '
                        'progress, or somebody forgot to set it back)', p_key;
    end if;
    return v_host;
end $$;

select 12345 as key, route(12345) as goes_to
union all select 1500000000, route(1500000000)
union all select 3000000000, route(3000000000);

----------------------------------------------------------------------
-- 3. THE CROSS-SHARD QUERY. The lookup above answers for one key. Every
--    question that is not about one key has to be decomposed, dispatched,
--    and recombined - by the application, in application code, with no
--    planner and no statistics.
----------------------------------------------------------------------
create function route_many(p_keys bigint[])
returns table (host text, keys bigint[]) language sql stable as $$
    select s.host, array_agg(k order by k)
      from unnest(p_keys) k
      join shard s on k >= s.lo and k < s.hi
     group by s.host
$$;

select * from route_many(array[12345, 67890, 1500000000, 3000000000]);

\echo ''
\echo 'Three hosts for four keys. The application now has three round trips,'
\echo 'three partial results, a merge, and - if the question had an ORDER BY'
\echo 'and a LIMIT - a merge that has to be correct about ordering across'
\echo 'results it fetched at three different instants.'
\echo ''
\echo 'And a JOIN between two tables sharded on different keys has no'
\echo 'decomposition at all. That is the point at which a shard router stops'
\echo 'being a routing problem and becomes a schema restriction: the'
\echo 'application may no longer ask certain questions.'

----------------------------------------------------------------------
-- 4. THE ASSUMPTION THAT IS NOT WRITTEN DOWN. The chapter's third shared
--    property: "Each is correct only under assumptions that are not
--    written down. The map is current."
----------------------------------------------------------------------
\echo ''
\echo '=== what happens when the map is stale ==='

-- Somebody moves key range 1000000000-1500000000 from shard-b to shard-c.
-- The map is updated.
begin;
  update shard set hi = 1000000000 where id = 2;
  update shard set lo = 1000000000, version = version + 1 where id = 3;
  update shard set version = version + 1 where id = 2;
commit;

select id, host, lo, hi, version from shard order by id;

\echo ''
\echo 'A service instance that cached the map five minutes ago still sends'
\echo 'key 1200000000 to shard-b. shard-b still HAS the row - a move copies'
\echo 'before it deletes - so the write succeeds and is lost at the next'
\echo 'clean-up. No error, on either side.'
\echo ''
\echo 'The fixes are all real work: a version in every request, a fence at'
\echo 'the shard that refuses writes below a version, a map push rather than'
\echo 'a poll, and a read-your-writes story for the instant after a move.'
\echo 'That is four mechanisms, and every one of them is a consensus'
\echo 'problem wearing ordinary clothes.'

\echo ''
\echo '=== the comparison ==='

select
    'write-here.sql'       as file,
    0                      as routing_tables,
    0                      as lookup_functions,
    0                      as assumptions_about_a_map,
    'ordinary SQL'         as what_the_application_contains
union all
select
    'router.sql (this one)',
    1,
    2,
    4,
    'a distributed-systems algorithm';

\echo ''
\echo 'Chapter 10 claim is not that a shard router is wrong - it is a real'
\echo 'design with real literature. It is that this file is written once per'
\echo 'service, by the team whose actual subject is freight, and that the'
\echo 'other file does the same job with a configuration field.'

drop schema router cascade;
