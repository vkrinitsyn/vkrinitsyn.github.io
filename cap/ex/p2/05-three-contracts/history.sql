-- 05-three-contracts/history.sql - the record of the three contracts.
--
-- Run it after each migration in run.sh. Nothing here was run for the book, so
-- no result of it appears in this directory.

\echo '-- 1. every row, in the order the scripts ran'
select id, source_type, version, source, ok, times, size, took_sec
  from sge_history
 order by id;

\echo '-- 2. the same file, how many rows and how many times'
select source, source_type, count(*) as rows, max(times) as times,
       count(*) filter (where not ok) as failures
  from sge_history
 group by source, source_type
 order by source;

\echo '-- 3. what the record says about the R body: the checksum, and nothing'
\echo '--    else. There is no column for a script body.'
select source, version, checksum, times, executed_on
  from sge_history
 where source_type = 'R';

\echo '-- 4. the body actually installed, which only the database knows'
select pg_get_functiondef('tc.lane_of(int)'::regprocedure);

\echo '-- 5. the columns, which is where an S edit shows up and a passed-over'
\echo '--    V edit does not'
select column_name, data_type, character_maximum_length, is_nullable
  from information_schema.columns
 where table_schema = 'tc' and table_name = 'job'
 order by ordinal_position;

\echo '-- 6. the rows, which is where the second insert of the edited V file'
\echo '--    would be if it had run'
select id, name, lane from tc.job order by id;
