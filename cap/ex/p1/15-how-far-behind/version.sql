-- 15-how-far-behind/version.sql - this node's position, and what it costs to
-- read it.
--
-- Illustrative: needs a cluster. Run on EVERY node and compare.
--
-- The chapter: each node keeps, per term, which subterms are complete, which
-- are missing, the least and the last. That record is the node's DATA
-- VERSION, and `yt_info` renders it on request. "The question 'how far behind
-- is this node?' is answered by subtracting positions, not timestamps."
--
-- This file prints the status payload as it comes back rather than parsing
-- it. Which field carries the per-term list depends on the build, and this
-- book does not document the field names - inventing one would make the file
-- unrunnable in the one way that matters. The four things to find in it are
-- named in the output below, and they are the chapter's own vocabulary.
--
-- What the file DOES compute is the second half of the chapter's point, and
-- it needs no product API at all: the number of missing subterms is a bound
-- on transactions and not on bytes, so the same gap can be one row or a
-- hundred megabytes. gap.sh measures both and the two do not correspond.
--
-- Run: psql -f version.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== who am I, and what do I think my position is ==='
\echo ''
\echo 'Read the payload below for the four things the chapter names, per term:'
\echo ''
\echo '    complete   the subterms this node has materialised'
\echo '    missing    the ones it does not hold - the honest staleness alarm'
\echo '    least      the lowest it holds in that term'
\echo '    last       the highest'
\echo ''
\echo 'A node cut off for a while shows the gap as a LIST OF MISSING'
\echo 'SUBTERMS in the term it was cut off during, not as an estimate. No'
\echo 'clock is involved anywhere in that, which is why two nodes whose'
\echo 'clocks disagree by a second disagree about nothing that matters here.'
\echo ''

select current_setting('yt.node', true) as i_am,
       current_database()               as db,
       clock_timestamp()                as read_at;

select x.name, x.module, x.value
  from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text)
 order by 2, 1;

\echo ''
\echo '=== the data side of the same gap, which needs no cluster API ==='
\echo ''
-- The chapter's closing caveat: "What the number does not tell you is how
-- much DATA those subterms carry. One missing subterm can be a single-row
-- update or a hundred-megabyte batch, so the position bound is a bound on
-- transactions and not on bytes, and sizing a catch-up from it is guesswork."
--
-- So: count the rows and measure the bytes this node holds, per table. Run
-- the same query on every node and the differences are the gap in the unit an
-- operator actually has to plan a catch-up in.

select c.relname                                        as table_name,
       (select count(*) from gap_rows)                     as rows_here,
       pg_size_pretty(pg_total_relation_size(c.oid))    as size_here,
       pg_total_relation_size(c.oid)                    as bytes_here
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname = 'gap_rows';

-- Per phase, so gap.sh's three snapshots can be compared directly. The
-- phase column is written by the writer, so a row this node is missing
-- simply does not appear.
select phase,
       count(*)                                        as rows_here,
       count(distinct origin)                          as origins_seen,
       pg_size_pretty(sum(octet_length(payload))::bigint) as payload_here
  from gap_rows
 group by phase
 order by 1;

\echo ''
\echo '=== and the digest, one line per node ==='
\echo ''
-- For comparing nodes without reading three long tables.

select current_setting('yt.node', true)                as node,
       count(*)                                        as rows,
       md5(string_agg(origin || ':' || seq, ',' order by origin, seq))
                                                       as content_digest
  from gap_rows;
