-- 03-on-create-only: everything the five declarations claim to set, read out
-- of the catalog. Run it after before.yaml and again after after.yaml, and
-- compare the two by eye - or keep both outputs and diff them.
--
-- The point of the file is that four of the five rows are identical between
-- the two runs, while `phone` - a column the second file created - carries
-- every key the second file gave it.

\echo '-- defaults and nullability'
select ordinal_position, column_name, data_type,
       character_maximum_length as len, is_nullable, column_default
  from information_schema.columns
 where table_schema = 'app' and table_name = 'customers'
 order by ordinal_position;

\echo '-- column comments: what a description became, and when'
select a.attnum, a.attname, col_description(a.attrelid, a.attnum) as comment
  from pg_attribute a
 where a.attrelid = 'app.customers'::regclass and a.attnum > 0
   and not a.attisdropped
 order by a.attnum;

\echo '-- the table comment, which is the exception: written whenever the table changed'
select obj_description('app.customers'::regclass) as table_comment;

\echo '-- CHECK constraints: what a column sql suffix became'
select c.conname, pg_get_constraintdef(c.oid)
  from pg_constraint c
 where c.conrelid = 'app.customers'::regclass and c.contype = 'c'
 order by c.conname;

\echo '-- the primary key, and how many columns are in it'
select c.conname, pg_get_constraintdef(c.oid),
       array_length(c.conkey, 1) as columns_in_key
  from pg_constraint c
 where c.conrelid = 'app.customers'::regclass and c.contype = 'p';

\echo '-- and what a new row actually gets, which is the default that is really there'
-- read-only check: no row is inserted. The default above is the answer.
select column_name, column_default
  from information_schema.columns
 where table_schema = 'app' and table_name = 'customers'
   and column_default is not null
 order by ordinal_position;
