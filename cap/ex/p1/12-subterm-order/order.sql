-- 12-subterm-order/order.sql - what order did THIS node apply them in?
--
-- Illustrative: needs a cluster. Run on every node and compare.
--
-- Three questions, in the order they are worth asking.
--
-- Run: psql -f order.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== 1. did the nodes actually overlap in time? ==='
\echo ''
-- If they did not, everything below is true and proves nothing: a node that
-- finished its burst before the next one started gives every node the same
-- order for the trivial reason. `switches` counts how often the origin
-- changes from one applied row to the next. Near zero means run it again.

with seq as (
    select origin,
           lag(origin) over (order by ctid) as prev_origin
      from ordered_write
)
select count(*)                                           as rows,
       count(distinct origin)                             as origins,
       count(*) filter (where prev_origin is distinct from origin
                          and prev_origin is not null)     as switches,
       case
         when count(distinct origin) < 2 then 'ONE ORIGIN - not a test'
         when count(*) filter (where prev_origin is distinct from origin
                                 and prev_origin is not null)
              < count(distinct origin) * 4
              then 'BARELY INTERLEAVED - run the bursts closer together'
         else 'interleaved'
       end                                                as verdict
  from seq;

\echo ''
\echo '=== 2. the order this node applied them in ==='
\echo ''
-- The digest is the whole point. It is the applied sequence of (origin, n)
-- in heap order, hashed, so two nodes can be compared by reading one line
-- each instead of diffing two long lists.

select current_setting('yt.node', true)                   as node,
       count(*)                                           as rows,
       md5(string_agg(origin || ':' || n, ',' order by ctid))
                                                          as apply_order_digest
  from ordered_write;

-- The first twenty, for a human to look at once and then stop looking.
select row_number() over (order by ctid) as applied_at,
       origin, n, at
  from ordered_write
 order by ctid
 limit 20;

\echo ''
\echo '=== 3. is each origin own order kept? ==='
\echo ''
-- The weaker property, and the one that must hold even if the digests differ:
-- a single node issued its own writes in a known order, one transaction each,
-- so its subterms were strictly increasing. If `own_order_kept` is false for
-- any origin, this node applied one node writes out of order - which is the
-- failure the 40001 of 12-lower-subterm-retry exists to prevent.

with seq as (
    select origin, n,
           lag(n) over (partition by origin order by ctid) as prev_n
      from ordered_write
)
select origin,
       count(*)                                           as rows,
       bool_and(prev_n is null or n > prev_n)             as own_order_kept
  from seq
 group by origin
 order by 1;

\echo ''
\echo 'Compare the digest in section 2 across nodes. Equal digests mean every'
\echo 'node applied the same transactions in the same order. If they differ,'
\echo 'say which nodes and keep the two orders - that contradicts the chapter.'
