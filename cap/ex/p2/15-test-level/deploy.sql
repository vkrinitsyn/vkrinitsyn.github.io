-- 15-test-level: the deploy that arms the test, and the three things to
-- read afterwards.
--
-- The statement is rppd's own documented one:
--
--   update rppd_function set code = :'code', test_level = 1,
--          test_timestamp = null where id = 12;
--
-- `test_level` set with `test_timestamp` NULL is what makes the master run
-- the code's test(level) on this deploy. Nothing else in the product
-- fires on a deploy, and this one refuses nothing.
--
-- Inputs:
--   :fn_id   the function's id
--   :code    the body, read by \set code `cat fn_missing_column.py`
--   :tbl     the table whose commit fires it
--   :level   the level to run the test at
--
-- Timing: in a YT Cluster rppd has no rppd_event trigger, so this UPDATE
-- is picked up when rppd starts or at its next whole-table reload a
-- minute later. Standalone, the extension's trigger marks the table and
-- the monitor reloads within seconds.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown in this file.

\set ON_ERROR_STOP on

-- ---- 0. the database deliberately one column short ---------------------
-- `settled_at` is left out on purpose. This is the expand step of
-- expand / deploy code / contract with the expand not yet rolled, which
-- is exactly the window min_schema_version would be for.
create table if not exists tl_t (id bigint primary key, ref_code text);
create table if not exists tl_sink (id serial primary key, data text);

select column_name
  from information_schema.columns
 where table_name = 'tl_t'
 order by ordinal_position;

-- ---- 1. the deploy -----------------------------------------------------
-- First install, then the UPDATE form for every deploy after it. The
-- three schema-requirement columns are set as well, so that the row
-- carries its declaration beside the test - and so that it is visible
-- afterwards that nothing read them.
insert into rppd_function (id, code, checksum, schema_table, topic,
                           fn_logging, verbose_debug,
                           test_level, test_timestamp,
                           min_schema_version, schema_git_tag,
                           required_version)
values (:fn_id, :'code', encode(sha256(:'code'::bytea), 'hex'),
        :'tbl', '.id', true, true,
        :level, null,
        '1.4', 'v1.4-r7', 'B')
on conflict (id) do update
   set code           = excluded.code,
       checksum       = excluded.checksum,
       test_level     = excluded.test_level,
       test_timestamp = null;

-- Now wait for the load. Then read the three things below, in order.

-- ---- 2. the failing log row --------------------------------------------
-- Each run of a test is a rppd_function_log row with test_level set:
-- took_ms is -1 while it runs, then its time; `output` is the test's own
-- print; `error_msg` carries the failure. A test returning a non-zero
-- value fails with RPPD-E149 and the value in it
-- (rppd/locales/en.yml, py.test_code).
select id, test_level, took_ms, output, error_msg, trig_value
  from rppd_function_log
 where fn_id = :fn_id
   and test_level is not null
 order by id desc
 limit 1;

-- a call's row has test_level NULL, which is how the two are told apart
select count(*) filter (where test_level is not null) as test_runs,
       count(*) filter (where test_level is null)     as calls
  from rppd_function_log
 where fn_id = :fn_id;

-- ---- 3. the stamp, written anyway --------------------------------------
-- rppd writes test_timestamp after updating the log row, with no
-- reference to the outcome (rppd/rppd/src/rd_test.rs). So a stamp means
-- "the test ran" and says nothing about how it went. The stamp is also
-- of the code that ran - the UPDATE carries `and code = $2` - so a deploy
-- that landed meanwhile stays due.
select test_level,
       test_timestamp,
       test_timestamp is not null as stamped,
       error,
       left(checksum, 12)         as checksum_head
  from rppd_function
 where id = :fn_id;

-- and the declaration, which nothing read
select required_version, min_schema_version, schema_git_tag
  from rppd_function
 where id = :fn_id;

-- ---- 4. nothing was written by the test --------------------------------
-- What a test leaves open in DB is rolled back, so the row it inserted
-- into tl_sink is not there. Expect zero.
select count(*) as test_wrote
  from tl_sink
 where data like '%test wrote%';

-- ---- 5. and then the body runs -----------------------------------------
-- The function stays loaded, and the next event runs its body against
-- the same database that just failed the test. This is the non-event the
-- directory exists for: there is no refusal, no hold-back and no reason
-- written anywhere.
begin;
insert into tl_t (id, ref_code) values (1, 'abc');
select yt_complete(true);
commit;

-- after a few seconds
select data from tl_sink order by id;

select id, test_level, took_ms, error_msg
  from rppd_function_log
 where fn_id = :fn_id
 order by id;

-- ---- 6. test again, without changing the code --------------------------
-- Setting test_timestamp NULL alone re-arms the test: with new code, or
-- on its own. This is the one lever a deploy has, and it is the lever
-- 92e_rppd_test.sh T6 exercises from the other side - a stamped function
-- is NOT tested again on a restart.
update rppd_function set test_timestamp = null where id = :fn_id;

-- ---- cleanup -----------------------------------------------------------
-- delete from rppd_function_log where fn_id = :fn_id;
-- delete from rppd_cron where fn_id = :fn_id;
-- delete from rppd_function where id = :fn_id;
-- drop table if exists tl_sink; drop table if exists tl_t;
