-- 03-history-table: the history table read as what it is - an ordinary table
-- that a declaration in this format created.
--
-- The schema and table move with --schema and --table, so they are two \set
-- lines rather than literals. sge.cfg beside this file sets both, so these
-- match it.
\set hist_schema sge
\set hist_table  sql_history

\echo '-- the seventeen columns, in the order the declaration gives them'
select ordinal_position, column_name, data_type,
       character_maximum_length as len, is_nullable, column_default
  from information_schema.columns
 where table_schema = :'hist_schema' and table_name = :'hist_table'
 order by ordinal_position;

\echo '-- how many columns, which is the number the declaration has'
select count(*) as columns from information_schema.columns
 where table_schema = :'hist_schema' and table_name = :'hist_table';

\echo '-- the comments, which a declaration description becomes'
select obj_description(format('%I.%I', :'hist_schema', :'hist_table')::regclass)
         as table_comment;
select a.attnum, a.attname, col_description(a.attrelid, a.attnum) as comment
  from pg_attribute a
 where a.attrelid = format('%I.%I', :'hist_schema', :'hist_table')::regclass
   and a.attnum > 0 and not a.attisdropped
   and col_description(a.attrelid, a.attnum) is not null
 order by a.attnum;

\echo '-- the primary key and the sequence behind id, which serial brought with it'
select c.conname, pg_get_constraintdef(c.oid)
  from pg_constraint c
 where c.conrelid = format('%I.%I', :'hist_schema', :'hist_table')::regclass
   and c.contype = 'p';
select pg_get_serial_sequence(format('%I.%I', :'hist_schema', :'hist_table'),
                              'id') as id_sequence;

\echo '-- and the one row prepare leaves: the baseline, version `baseline`,'
\echo '-- checksum empty, there being no file to digest'
select id, source_type, version, source, ok, times,
       coalesce(checksum, '<null>') as checksum,
       coalesce(target, '<null>') as target
  from :hist_schema.:hist_table
 order by id;
