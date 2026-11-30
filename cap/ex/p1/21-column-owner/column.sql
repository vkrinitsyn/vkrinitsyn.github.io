-- 21-column-owner/column.sql - a placed table, read from one node, and the
-- one half of the claim a node can check about itself.
--
-- Illustrative: needs a cluster node. Nothing here was run for the book.
--
-- The chapter's live check is a table placed by the column that names the
-- owner, with each row present only in its owner's zone. That check runs from
-- outside, with every node in view. This file is what one node can say, and
-- the useful part is that the two halves of the claim are not equally
-- visible from here:
--
--   PRESENT AND NOT MINE     a node can see this by itself. Every row it
--                            holds is in front of it, and the owner column
--                            says whose it is.
--
--   MINE AND MISSING         a node cannot see this at all. A row it never
--                            received is indistinguishable from a row that
--                            was never written.
--
-- So one node answers half the question, and the other half needs either
-- every node (the loop below) or the write side, which is owner.py part 4.
--
-- Run it on EVERY node and compare:
--
--   for h in host-a host-b host-c; do
--     echo "== $h"
--     psql -X -h "$h" -v tbl=tenants -v col=zone -f column.sql
--   done
--
-- owner.py is the same subject with no cluster: three spellings of the owner
-- column, the copy count each one produces, and the two policies.

\set ON_ERROR_STOP off
\pset pager off
\pset null '-'

\if :{?tbl} \else
  \echo 'ERROR: pass the table and its owner column, for example'
  \echo '  psql -v tbl=tenants -v col=zone -f column.sql'
  \echo 'The owner column is the one whose VALUE is the owner - a zone name,'
  \echo 'a node identifier, or an identifier prefix.'
  \quit
\endif
\if :{?col} \else
  \echo 'ERROR: pass col= as well, the name of the owner column.'
  \quit
\endif

\echo ''
\echo '======================================================================'
\echo '1. who this is, and what it knows about itself'
\echo '======================================================================'
\echo ''
\echo 'Unfiltered. A node knows its own identity and its own zone; it does'
\echo 'not know the live ring, which is why there is no pre-check at the'
\echo 'origin. Section 4 below leans on the zone and on nothing else.'
\echo ''

select x.name, x.value
  from json_to_recordset(yt_info('E')) as x(name text, value text)
 order by 1;

\echo ''
\echo '======================================================================'
\echo '2. the configuration rows, by module'
\echo '======================================================================'
\echo ''
\echo 'This book names no module letter for placement rows, so they are not'
\echo 'filtered for here. Find the module your build uses for placement, and'
\echo 'read its rows for this table: there are two spellings of a placement'
\echo 'rule, a short form with flags and a longhand field, and one function'
\echo 'folds both into the shape section 3 reads back.'
\echo ''

select module, count(*) as rows
  from public.yt_config
 group by module
 order by module;

\echo ''
\echo '--- and every row whose name mentions this table, any module'
\echo ''

select module, name, value
  from public.yt_config
 where name like '%' || :'tbl' || '%'
 order by module, name;

\echo ''
\echo '======================================================================'
\echo '3. the resolved rule for this table'
\echo '======================================================================'
\echo ''
\echo 'The whole payload, printed and not parsed. Which field carries the'
\echo 'placement rule, and which carries the non-owner policy, depends on'
\echo 'the build - ex/p1/13-roster-rows is where that convention comes from.'
\echo ''
\echo 'Two fields decide how to read section 4. The non-owner policy is the'
\echo 'one to find first: under reject-the-outsider a row that is not mine'
\echo 'should not be here at all, and under consume-the-outsider every row'
\echo 'is here by design and section 4 proves nothing.'
\echo ''

select x.name as field, x.module, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || :'tbl'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo '======================================================================'
\echo '4. every row I hold, against the owner column'
\echo '======================================================================'
\echo ''
\echo 'The owner column names the owner, and this section needs one value'
\echo 'this file will not read out of a payload: the zone this node is in.'
\echo 'Take it from section 1 above and pass it back, the way'
\echo 'ex/p1/20-zone-delete-refused does - which field of the identity'
\echo 'payload carries it depends on the build, and a file that guesses the'
\echo 'field name is a file that reports the wrong thing confidently.'
\echo ''
\if :{?zone} \else
  \echo 'SKIPPED: re-run with the zone from section 1, for example'
  \echo '  psql -v tbl=tenants -v col=zone -v zone=eu -f column.sql'
  \echo ''
  \echo 'What it would print: every row this node holds, grouped by the'
  \echo 'owner column value, with each group marked mine or NOT MINE. One'
  \echo 'honest hole either way - a value naming no zone at all is not the'
  \echo 'same thing as a value naming somebody else, and owner.py part 5 is'
  \echo 'about what the cluster does with it.'
  \echo ''
\endif
\if :{?zone}

select case when r.:"col"::text = :'zone' then 'mine'
            else 'NOT MINE' end as verdict,
       r.:"col"::text as owner_value,
       count(*) as rows
  from public.:"tbl" r
 group by 1, 2
 order by 1, 2;

\echo ''
\echo '--- the same thing as one line'
\echo ''

select :'zone' as my_zone,
       count(*) as rows_here,
       count(*) filter (where r.:"col"::text = :'zone') as mine,
       count(*) filter (where r.:"col"::text <> :'zone') as not_mine
  from public.:"tbl" r;

\echo ''
\endif
\echo 'How to read it, once you know the policy from section 3.'
\echo ''
\echo '  reject-the-outsider, not_mine = 0     what the chapter claims, from'
\echo '                                        this node. Run every node to'
\echo '                                        get the other half.'
\echo ''
\echo '  reject-the-outsider, not_mine > 0     one of three things, and they'
\echo '                                        are worth separating:'
\echo '                                        a stale holder from a'
\echo '                                        placement change that moved'
\echo '                                        ownership and deleted nothing'
\echo '                                        (chapter 22, and nothing is'
\echo '                                        wrong); the apply failing to'
\echo '                                        refuse an outsider (which is'
\echo '                                        wrong); or rows written before'
\echo '                                        the rule existed.'
\echo ''
\echo '  consume-the-outsider                  not_mine is every row that is'
\echo '                                        not this zone, by design. The'
\echo '                                        table is placed for who may'
\echo '                                        decide a row, not for where'
\echo '                                        the bytes are, and owner.py'
\echo '                                        part 2 counts what that costs.'
\echo ''
\echo '======================================================================'
\echo '5. what this file cannot read'
\echo '======================================================================'
\echo ''
\echo 'A row that should be here and is not. That is the other half of the'
\echo 'chapter claim and it is invisible from one node: a row never received'
\echo 'looks exactly like a row never written. Only the loop at the top of'
\echo 'this file, or the write side, can see it.'
\echo ''
\echo 'Which spelling the operator wrote. Section 3 reads the folded shape,'
\echo 'which is the point of folding - every decision downstream consults'
\echo 'that shape and none of them knows which spelling produced it. It also'
\echo 'means this file cannot tell you whether the short form or the longhand'
\echo 'is in use, and cannot test that the two agree.'
\echo ''
\echo 'Anything about the ring. This file is the declarative strategy, where'
\echo 'the owner is a value in a row. The ring owner is a function of the'
\echo 'live peer set, this book names no call that returns it, and'
\echo 'ex/p1/21-ring-move is the ring with no cluster at all.'
\echo ''
\echo 'Whether a misrouted write is refused or routed. That decides what the'
\echo 'missing fourth point costs, owner.py part 4 states both readings, and'
\echo 'chapter 27 is where the second one lives.'
\echo ''
\echo 'And how long any of this is true for. A placement reading is a reading'
\echo 'at a moment; chapter 22 is what happens to all of it while the shape'
\echo 'is changing.'
\echo ''
