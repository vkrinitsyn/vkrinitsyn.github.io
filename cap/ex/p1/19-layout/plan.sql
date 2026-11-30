-- 19-layout/plan.sql - the ordered split, in SQL, against a real table.
--
-- Illustrative: runs on **any PostgreSQL**, no cluster needed - but nothing
-- here was run for the book, because the authoring machine has no
-- PostgreSQL either.
--
-- layout.py beside this file implements the chapter's four decisions over a
-- synthetic key sequence. This does the same split in SQL so it can be run
-- against a table whose keys are real, which is the only way to find out
-- what shape that table's gaps are.
--
-- What this file does NOT do is call the product's layout surface. The
-- chapter describes what that surface returns - a header with the table,
-- the key column, the partition count, the row estimate, the filter and
-- ignored columns, the stability window and a sharded flag, then one row
-- per partition - and does not name the call. Inventing a name would be
-- worse than computing the same answer honestly, so this computes it.
--
-- Run: psql -f plan.sql -v tbl=mytable -v col=id -v parts=8

\set ON_ERROR_STOP on
\pset null '-'
\timing on

\if :{?tbl} \else
  \echo 'STOP: pass -v tbl=<table> -v col=<integer key column> -v parts=<n>'
  \quit
\endif

\echo ''
\echo '=== 1. is this table sliceable at all? ==='
\echo ''
-- The refusal the chapter names first: a table with no single integer
-- primary key. It is not refused with nothing - it is told so and given the
-- hash expression that would slice it anyway.
select c.relname                                         as table_name,
       count(k.attnum)                                   as pk_columns,
       string_agg(t.typname, ',' order by k.ord)          as pk_types,
       case
         when count(k.attnum) = 1
          and min(t.typname) in ('int2', 'int4', 'int8')
           then 'sliceable on the primary key'
         else 'NOT sliceable on the key - see section 4 for the fallback'
       end                                               as verdict
  from pg_class c
  join pg_namespace n  on n.oid = c.relnamespace
  left join pg_constraint p
         on p.conrelid = c.oid and p.contype = 'p'
  left join unnest(p.conkey) with ordinality as k(attnum, ord) on true
  left join pg_attribute a
         on a.attrelid = c.oid and a.attnum = k.attnum
  left join pg_type t on t.oid = a.atttypid
 where n.nspname = 'public'
   and c.relname = :'tbl'
 group by c.relname;

\echo ''
\echo '=== 2. the ordered split: equal ROW COUNTS, not equal key ranges ==='
\echo ''
-- `ntile` over the ordered key is the ordered split: n buckets of equal row
-- count. The cost is the full index scan the chapter names - the same price
-- the repair sweep pays - and \timing above is how you see it.
--
-- The important column is `next_min`, computed with `lead`: the boundary is
-- the NEXT bucket's first key and never this bucket's maximum. Both are
-- printed, which is what the chapter says the split function does, and the
-- `gap` column is the difference between the two rules.

create temporary view layout as
with ordered as (
    select (:'col')::bigint                              as k,
           ntile(:parts) over (order by (:'col')::bigint) as bucket
      from public.:"tbl"
     where (:'col')::bigint is not null
),
buckets as (
    select bucket,
           min(k)                                        as lo,
           max(k)                                        as hi,
           count(*)                                      as rows
      from ordered
     group by bucket
)
select bucket,
       lo,
       hi,
       rows,
       lead(lo) over (order by bucket)                   as next_min,
       lead(lo) over (order by bucket) - (hi + 1)        as gap
  from buckets;

select * from layout order by bucket;

\echo ''
\echo 'Read the `gap` column. A zero means the split fell inside a dense run'
\echo 'of keys and the two boundary rules agree. Anything above zero is'
\echo 'keys that are real, legal and addressable, and that fall into NO'
\echo 'partition if the boundary is cut at the maximum of this bucket.'
\echo ''
\echo 'On a cluster, gaps are the normal case rather than the exception:'
\echo 'chapter 12 issues identity numbers in blocks, so the keys of a'
\echo 'table are'
\echo 'dense inside a block and absent between blocks.'
\echo ''

\echo '=== 3. the bounds, with the ends opened ==='
\echo ''
-- Decision one: the partition set covers the whole integer line, first
-- partition unbounded below and last unbounded above. Slicing the observed
-- minimum to maximum is correct only for the instant it was planned.
select bucket,
       case when bucket = 1 then 'unbounded'
            else lo::text end                            as lower_bound,
       case when next_min is null then 'unbounded'
            else next_min::text end                      as upper_bound,
       rows,
       case
         when bucket = 1 and next_min is not null
           then format('%s < %s', :'col', next_min)
         when next_min is null
           then format('%s >= %s', :'col', lo)
         else format('%s >= %s and %s < %s', :'col', lo, :'col', next_min)
       end                                               as where_clause
  from layout
 order by bucket;

\echo ''
\echo 'A row inserted below the old minimum of the first partition, or'
\echo 'above the old maximum of the last one, lands in a partition under'
\echo 'these bounds and'
\echo 'in none at all under min-to-max bounds. The second case is every'
\echo 'insert from now on, and it raises nothing: the plan stays complete'
\echo 'and self-consistent, and the sum of the partitions is less than the'
\echo 'table. layout.py part 2 is that case counted.'
\echo ''

\echo '=== 4. the fallback, and the caveat that comes with it ==='
\echo ''
-- The chapter: a table with no single integer primary key is told so and
-- given the hash expression that would slice it anyway, with the caveat
-- that the hash function is stable only within one PostgreSQL major
-- version.
select 'hashtext(' || :'col' || '::text) & 2147483647'   as slice_expression,
       :parts                                            as partitions,
       current_setting('server_version')                 as this_version;

\echo ''
\echo 'The caveat is not a footnote. A hash that is stable only within one'
\echo 'major version means a cluster mid-upgrade slices INCONSISTENTLY -'
\echo 'two nodes on two major versions put the same row in two different'
\echo 'partitions. That is the mixed-version window of chapter 11,'
\echo 'arriving'
\echo 'somewhere nobody expected it, and it is a reason to prefer an'
\echo 'integer key for any table a planner will slice.'
\echo ''
\echo 'And the other refusal, which this file cannot show: an unsynced'
\echo 'table is pointed at the placement surface instead of being sliced.'
\echo 'That needs a cluster, and so does the one scheduling claim -'
\echo 'that the handler runs the scan off the serial path, so an ordered'
\echo 'full index scan does not stall every cluster commit behind it. To'
\echo 'see that, run this file against a cluster node while a write'
\echo 'workload is going and watch whether the writes stall for as long as'
\echo 'the \timing figure above.'
