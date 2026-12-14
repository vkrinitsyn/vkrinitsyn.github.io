-- One node's schema for ec_orders, as one digest and as text.
--
-- Lifted from yt-cluster-lite/tests/topology/32_schema_change.sh, whose SCHEMA_SQL
-- this is with its table name changed. "The same schema" here is what an
-- application and `to_jsonb(t.*)` see: every column with its type,
-- nullability, default and position, the constraints, and the indexes with
-- their names. Triggers are deliberately NOT compared - the cluster's sync
-- triggers are installed per node when a table is registered, so they differ
-- legitimately.
--
-- This is wider than the live schema gate, which keeps column names, types and
-- the primary key only. Compare across nodes by the md5 and read the text when
-- it differs.

-- the text, for the report
select coalesce((select string_agg(format('%s:%s %s null=%s default=%s',
            ordinal_position, column_name, data_type, is_nullable,
            coalesce(column_default, '-')), ', ' order by ordinal_position)
          from information_schema.columns
         where table_schema = 'public' and table_name = 'ec_orders'), '')
  || ' | ' || coalesce((select string_agg(pg_get_constraintdef(oid), '; '
            order by pg_get_constraintdef(oid))
          from pg_constraint where conrelid = 'public.ec_orders'::regclass), '')
  || ' | ' || coalesce((select string_agg(indexdef, '; ' order by indexdef)
          from pg_indexes
         where schemaname = 'public' and tablename = 'ec_orders'), '');

-- the digest, for comparing nodes
select md5((
select coalesce((select string_agg(format('%s:%s %s null=%s default=%s',
            ordinal_position, column_name, data_type, is_nullable,
            coalesce(column_default, '-')), ', ' order by ordinal_position)
          from information_schema.columns
         where table_schema = 'public' and table_name = 'ec_orders'), '')
  || ' | ' || coalesce((select string_agg(pg_get_constraintdef(oid), '; '
            order by pg_get_constraintdef(oid))
          from pg_constraint where conrelid = 'public.ec_orders'::regclass), '')
  || ' | ' || coalesce((select string_agg(indexdef, '; ' order by indexdef)
          from pg_indexes
         where schemaname = 'public' and tablename = 'ec_orders'), '')
));

-- A dropped column is gone from information_schema.columns, so the digest
-- above says nothing about the descriptor entry it left behind. To see that:
select attnum, attname, attisdropped
  from pg_attribute
 where attrelid = 'public.ec_orders'::regclass and attnum > 0
 order by attnum;
