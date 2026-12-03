-- 03-s-every-pass: the history row for a schema file, read after each pass.
--
-- The schema and table the history lives in move with --schema and --table, so
-- they are two \set lines here rather than literals. sge/examples/tag/test.cfg
-- is the shipped instance that moves both.
\set hist_schema public
\set hist_table  sge_history

\echo '-- every row, with the two timestamps apart'
select id, source_type, version, source, ok, times, checksum,
       created_on, executed_on
  from :hist_schema.:hist_table
 order by id;

\echo '-- the schema row alone: times, and the digest nothing reads back'
select source_type, version, source, times, checksum,
       executed_on - created_on as between_first_and_last
  from :hist_schema.:hist_table
 where source_type = 'S' and version <> 'baseline'
 order by id;

\echo '-- and the table the file declares'
select ordinal_position, column_name, data_type
  from information_schema.columns
 where table_schema = 'app' and table_name = 'orders'
 order by ordinal_position;

\echo '-- for the two-at-one-version run: which of the two tables exists'
select table_name from information_schema.tables
 where table_schema = 'app' and table_name in ('first_only', 'second_only')
 order by table_name;
