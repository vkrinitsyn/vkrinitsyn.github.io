-- 10-write-from-every-node/read-back.sql - what each node can see.
--
-- Illustrative: run on every node after writing on every node. The three
-- outputs together are the transcript.
--
-- Run: psql -h nodeN -v who=nodeN -f read-back.sql

\set ON_ERROR_STOP on
\if :{?who} \else \set who 'somewhere' \endif

\echo '=== as seen from' :'who' '==='

select
    :'who'                              as reading_node,
    count(*)                            as rows_visible,
    string_agg(written_by, ', ' order by id) as written_by,
    max(written_at)                     as newest
  from note;

select id, written_by, written_at from note order by id;

-- The one question worth asking of each node separately: is the row this
-- node wrote the only one it can see, or can it see the others?
select
    case
      when count(*) filter (where written_by = :'who') = 0
        then 'this node cannot see its own write - something is wrong'
      when count(distinct written_by) = 1
        then 'only this node''s own write is visible - still catching up,'
             ' or not replicating'
      else 'writes from ' || count(distinct written_by)
             || ' node(s) are visible here'
    end                                 as verdict
  from note;

\echo ''
\echo 'Run this on all three. Eventual means the three outputs converge, not'
\echo 'that they are identical at the instant you look - and the instant you'
\echo 'look is three different instants. ../../p1/01-cap-partition/ is where'
\echo 'the partition is forced; this is the unpartitioned case, and the only'
\echo 'claim being made is that every node took a write.'
