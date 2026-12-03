-- 15-declare: one function row with all three schema-requirement columns
-- set, and the deploy statement that sets them.
--
-- The declaration is three columns of rppd_function (rppd/rppd/rppd.yaml,
-- rppd/README.md "What a function requires of the schema"):
--
--   min_schema_version  varchar(80)  the LOWEST sge schema version this
--                                    body runs against
--   schema_git_tag      varchar(80)  the EXACT sge schema revision this
--                                    body was written against. A tag is
--                                    identity, not ordering.
--   required_version    char(1)      which of them a deploy must meet:
--                                    NULL nothing, V the version, R the
--                                    tag, B both
--
-- rppd keeps these columns and reads NONE of them: forcing them is up to
-- the deploy. Its own release note calls required_version "a column of a
-- function: stored only", and the extension's column comment says the
-- same. So everything below is a declaration and not a guarantee, which
-- is the whole point of the directory.
--
-- Inputs:
--   :fn_id   the function's id
--   :code    the body, read by \set code `cat body.py`
--   :tbl     the table whose commit fires it
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown in this file.

\set ON_ERROR_STOP on

-- The sink and the source the body in this directory uses.
create table if not exists dec_t (id bigint primary key,
                                  ref_code text,
                                  settled_at timestamptz);
create table if not exists dec_sink (id serial primary key, data text);

-- -- the row, with all three columns set --------------------------------
-- A first install is an INSERT; everything after it is the UPDATE below.
-- `checksum` is the sha256 of the body that rppd watches to know when to
-- refresh its cache, so it is computed from the same text that is stored
-- and never typed.
insert into rppd_function
       (id, code, checksum, schema_table, topic,
        fn_logging, verbose_debug,
        test_level, test_timestamp,
        min_schema_version, schema_git_tag, required_version)
values (:fn_id,
        :'code',
        encode(sha256(:'code'::bytea), 'hex'),
        :'tbl',
        '.id',
        true, true,
        1, null,
        '1.4',        -- the lowest version this body runs against
        'v1.4-r7',    -- the exact revision it was written against
        'B')          -- both must be met: by the deploy, by nobody else
on conflict (id) do update
   set code               = excluded.code,
       checksum           = excluded.checksum,
       min_schema_version = excluded.min_schema_version,
       schema_git_tag     = excluded.schema_git_tag,
       required_version   = excluded.required_version,
       test_level         = excluded.test_level,
       test_timestamp     = null;

-- -- the deploy statement on its own ------------------------------------
-- rppd's documentation gives the whole statement in one line. No release,
-- no artifact and no version number is involved: deploying a server
-- function is an UPDATE of one column of one row.
--
--   update rppd_function set code = :'code', test_level = 1,
--          test_timestamp = null where id = 12;
--
-- The three columns are not in it, and nothing adds them. A body changed
-- without touching min_schema_version keeps whatever requirement the row
-- last carried, which may be the requirement of a body two deploys ago.

-- -- read the declaration back ------------------------------------------
select id,
       required_version,
       min_schema_version,
       schema_git_tag,
       test_level,
       test_timestamp,
       error,
       runtime,
       script_tag,
       left(checksum, 12) as checksum_head
  from rppd_function
 where id = :fn_id;

-- The flag's own shape, which the public cluster check asserts: one
-- character wide, NULL unless somebody sets it.
select data_type || ' ' || coalesce(character_maximum_length::text, '-')
         as required_version_column
  from information_schema.columns
 where table_name = 'rppd_function'
   and column_name = 'required_version';

-- An install made by the extension's CREATE-only script can hold
-- required_version - it has an ALTER for it - and NEITHER of the two
-- columns it points at, because that script cannot express an ALTER for
-- those and never grew one. rppd's startup pass over rppd.yaml adds them.
-- So this query can legitimately come back short, and a deploy that reads
-- the columns has to cope with their absence.
select column_name
  from information_schema.columns
 where table_name = 'rppd_function'
   and column_name in ('min_schema_version', 'schema_git_tag',
                       'required_version', 'error')
 order by column_name;
