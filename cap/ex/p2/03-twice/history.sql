-- 03-twice: what the history has to say about the three applies.
--
-- The schema and table the history lives in move with --schema and --table, so
-- they are two \set lines here rather than literals. sge/examples/tag/test.cfg
-- is the shipped instance that moves both.
\set hist_schema public
\set hist_table  sge_history

\echo '-- every row, and what times says'
select source_type, version, source, ok, times, size,
       length(coalesce(checksum, '')) as checksum_len
  from :hist_schema.:hist_table
 order by id;

\echo '-- and the table the file declares, as the catalog has it'
select ordinal_position, column_name, data_type,
       character_maximum_length as len, is_nullable
  from information_schema.columns
 where table_schema = 'public' and table_name = 'e2e_items'
 order by ordinal_position;

select indexname, indexdef from pg_indexes
 where schemaname = 'public' and tablename = 'e2e_items'
 order by indexname;
