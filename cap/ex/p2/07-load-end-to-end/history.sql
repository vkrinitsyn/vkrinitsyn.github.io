-- 07-load-end-to-end - what to read after each step of walk.sh.
--
-- Three questions, in the order they matter: what sge recorded, what the tables
-- hold, and where the sequences stand. Nothing here writes.
--
-- NOT RUN for the book: no output of this file appears in this directory.

\echo '-- the data files sge has recorded ------------------------------------'
-- A D row is matched on source alone - the file's name is its whole identity -
-- where every other source type is matched on target, source type and version
-- together (sge/src/dbm_log.rs). times counts the runs that found it changed.
select source, version, source_type, times, ok,
       left(coalesce(checksum, ''), 12) as checksum
  from sge_history
 where source_type = 'D'
 order by id;

\echo '-- every history row, for the order the three sources ran in ----------'
select id, source_type, source, version, times, ok
  from sge_history
 order by id;

\echo '-- test_table --------------------------------------------------------'
-- Read the test column twice: a SQL NULL and the four-character text NULL are
-- different rows here, and the snapshot spells them differently. tr is a
-- nullable int, so its NULL is an empty field in a CSV rather than a word.
select id, test, test is null as is_sql_null, tr
  from test_schema.test_table
 order by id;

\echo '-- test_ref_table ----------------------------------------------------'
select id, test, test is null as is_sql_null
  from test_schema.test_ref_table
 order by id;

\echo '-- the sequences -----------------------------------------------------'
-- After a load that inserted a row, the loader sets each key column's sequence
-- to coalesce(max(pk), 0), so the next versioned script's insert does not
-- collide with a key the CSV carried explicitly. is_called tells a sequence
-- that has been set from one that has never been used.
select sequencename, last_value, is_called
  from pg_sequences
 where schemaname = 'test_schema'
 order by sequencename;
