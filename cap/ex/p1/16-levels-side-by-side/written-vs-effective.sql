-- 16-levels-side-by-side/written-vs-effective.sql - the two sentences.
--
-- Illustrative: needs a cluster node.
--
-- The chapter's sharpest sentence, and the one this file exists for:
--
--   Reading the stored row tells you what was WRITTEN. Only
--   `yt_info('a:<table>')` tells you what is IN EFFECT, and the difference
--   between those two sentences has cost real debugging time.
--
-- Three things are shown, in increasing order of how much they cost someone:
--
--   1 the same configuration read both ways, side by side
--   2 a field that reads 0 and is not off
--   3 a misfiled row, which is the failure class the chapter's §Where the
--     argument fails describes: "in a system where a missing field means a
--     default, a misfiled row and a correct row are indistinguishable from
--     the row"
--
-- Part 3 is a probe with two acceptable outcomes and both are worth having.
-- If the misfiled insert is REFUSED, the natural key the combined
-- configuration work introduced is doing its job and the class is closed -
-- which is what the chapter says, now observed rather than quoted. If it is
-- ACCEPTED, this node resolves a table's settings by a name that the stored
-- row does not match, and every field falls back to a default while the
-- operator reads a row that looks correct.
--
-- Run: psql -f written-vs-effective.sql -v two="$CFG_TWO"

\set ON_ERROR_STOP off
\set VERBOSITY verbose
\pset null '-'

\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool, never hand-written'
  \quit
\endif

\echo ''
\echo '=== a table, configured once, properly ==='
\echo ''

drop table if exists cfg_demo;
create table cfg_demo (id int primary key, v text);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.cfg_demo', :'two')
on conflict (module, name) do update set value = excluded.value;

\echo '--- 1a. what was WRITTEN: the row, as it sits in the table ---'
\echo ''
-- An encoded CfgTabl: a protocol-buffer message, base64 in a text column.
-- This is why the test documents show things like CggSAhACGgIQAQ== rather
-- than SQL - and why no value in any of these examples is hand-written.

select module,
       name,
       value,
       length(value)                            as encoded_length
  from public.yt_config
 where module = 'A'
   and name like '%cfg_demo'
 order by name;

\echo ''
\echo '--- 1b. what is IN EFFECT: the resolved view ---'
\echo ''
-- Resolution order, per the chapter: the table's own row, then the
-- database's override, then the catalog default, then the compiled-in
-- default. A field absent from 1a still has a value here.

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.cfg_demo'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo 'Count the rows in each. 1b should have MORE fields than 1a encodes,'
\echo 'and that difference is the whole of the resolution chain. A field in'
\echo '1b that is not in 1a came from a default, and it will change under'
\echo 'this table without the row being rewritten.'
\echo ''

\echo '=== 2. the field that reads 0 and is not off ==='
\echo ''
-- "A table whose stored `timeout_sec` reads 0 is not a table without a
-- timeout; it is a table timing out at whatever the default resolves to
-- today."
--
-- Which means the interesting number is not in the row at all. It is in the
-- catalog default, under whatever `def_sql_timeout_sec` resolves to - and
-- changing that there changes this table, silently, with nothing rewritten.

select x.name                                   as field,
       x.value                                  as effective_value,
       'came from the resolution chain, not necessarily from this table''s row'
                                                as caveat
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.cfg_demo'))
       as x(name text, module text, value text)
 where x.name ilike '%timeout%'
 order by 1;

\echo ''
\echo '=== 3. the misfiled row - the failure class, probed ==='
\echo ''
\echo 'The historical bug: the registration function wrote the name with a'
\echo 'leading dot and the lookup used the name without it. Nothing stripped'
\echo 'it, so every field fell back to a default while the row sat there'
\echo 'looking configured. Two outcomes below, and both are informative.'
\echo ''

-- Note what is NOT being done here: no value is invented. The same encoded
-- value is filed under a name that is wrong in exactly the historical way.
insert into public.yt_config (module, name, value)
     values ('A', current_database() || '.public.cfg_demo', :'two')
on conflict (module, name) do update set value = excluded.value;

\echo ''
\echo '--> if the statement above raised, STOP READING HERE and read the'
\echo '    error: the natural key refused a name that does not match the'
\echo '    shape the lookup uses. That is the fix, observed. Nothing below'
\echo '    will have changed.'
\echo ''
\echo '--> if it succeeded, there are now TWO rows for one table:'
\echo ''

select name,
       value = :'two'                           as same_encoded_value,
       case when name like '.%' then 'the shape the lookup uses'
            else 'A MISFILED ROW - stored, displayed, and never read' end
                                                as reading
  from public.yt_config
 where module = 'A'
   and name like '%cfg_demo'
 order by name;

\echo ''
\echo 'And the question that matters: did adding the second row change what'
\echo 'is in effect? Compare with 1b above, field for field.'
\echo ''

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.cfg_demo'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo '=== cleaning up the probe ==='
\echo ''
-- Leaving a misfiled row behind would be a poor thing to do to somebody's
-- cluster, and a worse thing to do to the next person who reads it.

delete from public.yt_config
 where module = 'A'
   and name = current_database() || '.public.cfg_demo';

select count(*) as rows_left_for_this_table
  from public.yt_config
 where module = 'A' and name like '%cfg_demo';

\echo ''
\echo 'One row should remain, the one with the leading dot. If two remain,'
\echo 'the delete matched nothing - check the name by hand before leaving.'
