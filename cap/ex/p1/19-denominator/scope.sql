-- 19-denominator/scope.sql - the denominator, read off a live cluster.
--
-- Illustrative: needs a cluster node. Nothing here was run for the book.
--
-- party.py encodes the chapter's threshold arithmetic in Python and
-- enumerates it. This reads the two inputs off a running cluster - the
-- roster, and a table's own configuration - and then does the same
-- arithmetic in SQL. Two independent implementations of one rule that agree
-- is a check on the reading of it.
--
-- What it CAN do: show the cluster's node list, show a table's whole
-- configuration payload, and compute what each commit level asks for at a
-- given holder count.
--
-- What it CANNOT do: show the party. The party is computed per statement on
-- the leader, and this book documents no way to read one back. So section 3
-- is the rules' answer and not the cluster's, exactly as
-- ex/p1/18-lease-refused is about its own subject.
--
-- Run: psql -f scope.sql -v tbl=mytable -v holders=2

\set ON_ERROR_STOP on
\pset null '-'

\if :{?tbl} \else
  \echo 'STOP: pass -v tbl=<table name in the public schema>'
  \quit
\endif
\if :{?holders} \else
  \echo 'STOP: pass -v holders=<how many nodes hold this table>'
  \echo '      Section 1 and 2 are how you find that number; section 3'
  \echo '      is what it costs. Pass the cluster size to see the flat case.'
  \quit
\endif

\echo ''
\echo '=== 1. the cluster, which is the number NOT to use ==='
\echo ''
-- Chapter 13's roster is a table, and the whole point of this chapter is
-- that its row count is the wrong denominator for a scoped table. It is
-- printed first because it is the number everybody reaches for.
select count(*)                                          as roster_rows
  from roster;

select *
  from roster
 order by 1;

\echo ''
\echo 'If a column above carries a zone, tier or group, the holders of a'
\echo 'zoned table are a subset of these rows. Which column that is depends'
\echo 'on the build - ex/p1/13-roster-rows is the file about reading this'
\echo 'payload rather than parsing it.'
\echo ''

\echo '=== 2. the table, whole payload, nothing filtered ==='
\echo ''
-- Deliberately unfiltered. The two rules this chapter composes - zone
-- routing and shard placement - are chapters 20 and 21, and this file does
-- not know which fields carry them. Printing everything is the honest
-- option and it is also the useful one: the fields are named in the
-- payload, so one read tells you what to look for next time.
select x.module, x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || :'tbl'))
       as x(name text, module text, value text)
 order by 1, 2;

\echo ''
\echo 'Two fields to find here, and they compose as an INTERSECTION - a node'
\echo 'has to pass both:'
\echo ''
\echo '  the zone rule   which NODES may hold this table       (chapter 20)'
\echo '  the shard rule  which of them holds this ROW          (chapter 21)'
\echo ''
\echo 'A table with neither resolves to flat - every node - and then the'
\echo 'holder count in section 3 is the roster count from section 1. That is'
\echo 'the case where the defect this directory is about could never appear,'
\echo 'and the reason it shipped unnoticed.'
\echo ''

\echo '=== 3. what each level asks for, at this holder count ==='
\echo ''

select :holders                                          as holders,
       greatest(:holders - 1, 0)                         as peers,
       level,
       slots,
       acks,
       case when acks > greatest(:holders - 1, 0)
            then 'IMPOSSIBLE - would wait forever'
            when slots > :holders
            then 'IMPOSSIBLE - cannot seat the party'
            else 'ok' end                                as verdict
  from (
    -- The chapter's five levels. `n` includes the origin and is capped at
    -- the holders with a warning rather than refused; `half` is a majority
    -- of the holders; `all` is every holder. A party slot floors at one
    -- because a transaction must have somewhere to be; an acknowledgement
    -- threshold floors at zero because there is nobody to acknowledge.
    select 'none'                        as level, 0 as slots, 0 as acks
    union all
    select 'nodes count 0', 1, 0
    union all
    select 'nodes count 1',
           greatest(least(1, :holders), 1),
           greatest(least(1, :holders) - 1, 0)
    union all
    select 'nodes count 3',
           greatest(least(3, :holders), 1),
           greatest(least(3, :holders) - 1, 0)
    union all
    select 'half',
           greatest(:holders / 2 + 1, 1),
           greatest(:holders / 2 + 1 - 1, 0)
    union all
    select 'all',
           greatest(:holders, 1),
           greatest(:holders - 1, 0)
  ) t
 order by case level when 'none' then 1 when 'nodes count 0' then 2
                     when 'nodes count 1' then 3 when 'nodes count 3' then 4
                     when 'half' then 5 else 6 end;

\echo ''
\echo 'Every verdict should read ok. A row saying IMPOSSIBLE means the'
\echo 'arithmetic above and the holder count you passed disagree, which is'
\echo 'this directory in miniature: pass the ROSTER count for a table that'
\echo 'is zoned to two nodes and watch which rows change.'
\echo ''
\echo 'Try exactly that - it takes one more run:'
\echo ''
\echo '  psql -f scope.sql -v tbl=... -v holders=2    the zone count'
\echo '  psql -f scope.sql -v tbl=... -v holders=10   the roster count'
\echo ''
\echo 'The second is the defect: `half` asks for five acknowledgements from'
\echo 'a set with one peer in it. party.py part 1 is that case worked'
\echo 'through, and the message the operator saw said the cluster did not'
\echo 'have enough working nodes - which was false.'
\echo ''

\echo '=== 4. and the one thing to remember about section 3 ==='
\echo ''
\echo 'It is arithmetic over a number you typed. The cluster computes the'
\echo 'real party per statement, on the leader, and nothing in this book'
\echo 'reads one back. So this file tells you what SHOULD happen at a given'
\echo 'holder count; it cannot tell you what did.'
\echo ''
\echo 'What would change that is small and is the same shape as the gap'
\echo 'ex/p1/18-lease-refused names: one function returning the last party a'
\echo 'statement drew - the table, the holders, the slots and the acks. The'
\echo 'arithmetic is already in one place, which the chapter says was the'
\echo 'whole fix; publishing what it returned is a different change from'
\echo 'making it correct.'
