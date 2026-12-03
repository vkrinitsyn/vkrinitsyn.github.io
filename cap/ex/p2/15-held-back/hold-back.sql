-- 15-held-back: the gate that exists, driven by SQL instead of by cargo.
--
-- This is the same sequence as
-- rppd/rppd/src/rd_config_cov_test.rs::a_row_of_a_runtime_not_here_is_held
-- _back_with_its_reason (copied verbatim into held_back_cases.rs), issued
-- as statements on one node rather than as a Rust test driving the loader
-- in process. Every step below names the assertion it corresponds to.
--
-- One thing this file CANNOT see that the Rust test can: the node's own
-- map of loaded functions. The test reads `cl.fns` directly. From SQL the
-- only evidence that a row was not loaded is that its body never runs -
-- step 5 - which is weaker, and is why this half is marked as such in
-- README.md.
--
-- Timing. In a YT Cluster rppd has no rppd_event trigger, so a change to
-- rppd_function is picked up when rppd starts or at its next whole-table
-- reload a minute later. Standalone, the extension's trigger marks the
-- table and the monitor reloads it within seconds. Either way: wait, do
-- not poll in a tight loop.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown in this file.

\set ON_ERROR_STOP on

create table if not exists hb_t (id bigint primary key, v text);
create table if not exists hb_sink (id serial primary key, data text);

-- ---- 1. three rows, three runtimes --------------------------------------
-- rppd_function.runtime asks for CPython or RustSandbox. The column
-- decides, not the source. A fourth value is not a runtime at all.
delete from rppd_function where id in (1511, 1512, 1513);

insert into rppd_function (id, code, checksum, schema_table, topic,
                           fn_logging, verbose_debug, runtime)
values (1511, $fn$cur = DB.cursor()
cur.execute("insert into hb_sink (data) values (%s)", ("1511 ran",))
DB.commit()$fn$, 'na', 'public.hb_t', '.id', true, true, 'CPython'),
       (1512, $fn$cur = DB.cursor()
cur.execute("insert into hb_sink (data) values (%s)", ("1512 ran",))
DB.commit()$fn$, 'na', 'public.hb_t', '.id', true, true, 'RustSandbox'),
       (1513, $fn$cur = DB.cursor()
cur.execute("insert into hb_sink (data) values (%s)", ("1513 ran",))
DB.commit()$fn$, 'na', 'public.hb_t', '.id', true, true, 'Lua');

update rppd_function
   set checksum = encode(sha256(code::bytea), 'hex')
 where id in (1511, 1512, 1513);

-- Now wait for the load: a restart of the node, or a minute. Then:

-- ---- 2. the reason rppd writes ------------------------------------------
-- The Rust test's assertions, in order:
--   error(2) is RPPD-E175 where the sandbox is NOT built in
--   error(2) is NULL      where it IS   (the e2e runs --features monty)
--   error(3) is RPPD-E176 always: no such runtime, held back everywhere
--
-- The two codes are rppd/locales/en.yml `engine.none` and
-- `engine.unknown`:
--   RPPD-E175 function <id>: its runtime <runtime> is not built into this
--             rppd
--   RPPD-E176 function <id>: no runtime <runtime> - rppd_function.runtime
--             is one of <names>
select id, runtime, error
  from rppd_function
 where id in (1511, 1512, 1513)
 order by id;

-- which of the two, counted the way the chapter counts them
select count(*) filter (where error like 'RPPD-E175 %') as not_built_in,
       count(*) filter (where error like 'RPPD-E176 %') as no_such_runtime,
       count(*) filter (where error is null)            as installed
  from rppd_function
 where id in (1511, 1512, 1513);

-- ---- 3. only the master writes it, and only when it changes -------------
-- Nodes of different builds reading one table would each write their own
-- view, and the row's own trigger would flip it between them. So the
-- write is the master's alone, and it is skipped when the value is
-- already what it would be. Which node is the master:
select id, host, host_name, master, runtimes
  from rppd_config
 order by id;

-- ---- 4. a reason written by HAND into the same column -------------------
-- The contract in rppd.yaml names `error` as the place a version
-- refusal's reason goes, and rppd clears only its own two reasons - so a
-- reason put there by a deploy is never overwritten and never cleared.
-- The Rust test asserts exactly this, on the row that LOADS:
--   update ... set error = 'the deploy: schema 3.1 missing' where id = 1
--   ... assert_eq!(error(1), Some("the deploy: schema 3.1 missing"))
update rppd_function
   set error = 'the deploy: schema 3.1 missing'
 where id = 1511;

-- and the held-back row, set to a runtime this build has: its reason goes
update rppd_function set runtime = 'CPython' where id = 1513;

-- Wait for the load again, then read both:
select id,
       runtime,
       error,
       case
         when id = 1511 and error = 'the deploy: schema 3.1 missing'
              then 'kept: not rppd''s to write or clear'
         when id = 1513 and error is null
              then 'cleared: rppd''s own reason, and the row loads'
         else 'read it'
       end as what_this_shows
  from rppd_function
 where id in (1511, 1513)
 order by id;

-- ---- 5. what a held-back row does NOT do -------------------------------
-- The only SQL evidence that a row was not loaded: a commit to its table
-- runs the bodies that loaded and not the one that did not. Issue the
-- commit with step 1's rows still in place (re-run step 1 to get back to
-- it), wait, and count.
begin;
insert into hb_t values (1, 'go');
select yt_complete(true);
commit;

-- after a few seconds
select data, count(*) from hb_sink group by data order by data;

-- the function log is the other half: a held-back row has no row here
select fn_id, count(*) as calls, max(took_ms) as slowest_ms
  from rppd_function_log
 where fn_id in (1511, 1512, 1513)
 group by fn_id
 order by fn_id;

-- ---- 6. and rppd never selects `error` ----------------------------------
-- Which is the sentence this whole directory exists beside. The loader
-- reads ten columns always and seventeen where the table has them
-- (rppd/rppd/src/rd_fn.rs); `error` is in neither list, and so are
-- min_schema_version, schema_git_tag and required_version. So a reason
-- written into `error` by a deploy - including step 4's - holds nothing
-- back. Writing one is a record, not a gate.
select 'error is written by rppd and read by nobody' as note;

-- ---- cleanup ------------------------------------------------------------
-- delete from rppd_function_log where fn_id in (1511, 1512, 1513);
-- delete from rppd_function where id in (1511, 1512, 1513);
-- drop table if exists hb_sink; drop table if exists hb_t;
