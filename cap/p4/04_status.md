---
published: false
---

# 4.04 Testing a function, and `test(level)` - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A function's code is a module body using injected names (`DB`, `ID`, `TRIG`); under a plain interpreter the first use raises `NameError` | **derived** - `rppd/rppd/src/py.rs` `PyContext::invoke` (names put in the namespace per call); ch. 02/03 |
| `test.py` is a hand harness: own `psycopg2` connection, `ID = 1` by hand, a body pasted below "this is a function code start" | **shipped** - `rppd/test.py` (its connection literal not reproduced) |
| The pasted body is the README's sample; `test_fn.py` also writes/reads an etcd key and sleeps; the copy differs from the file it stands for | **derived** - `rppd/test.py` vs `rppd/test_fn.py` and `rppd/README.md` §python test example |
| A function may define `def test(level: int = 0) -> int`; an event runs the body and never `test`; a check runs `test` and never the body | **shipped** - `rppd/README.md` §Test a function: `test(level)`; `py.rs` `TEST_RUNNER` |
| One file, one row, one `UPDATE`: the test cannot drift from the code deployed with it | **derived** - from the row being the deploy unit (ch. 02) |
| `test_health_fn.py` header: two parts one file; `test()` "uses nothing the body computes"; sets up itself | **shipped** - `rppd/test_health_fn.py` header |
| The slice a check runs: imports, def/async def/class, literal assignments to plain names (incl. annotated, tuple of names) per `ast.literal_eval`; everything else dropped | **shipped** - `py.rs` `TEST_RUNNER` (`KEEP`, `named`, `literal`, `definitions`) |
| Unit tests: body raising `SystemExit` not run; `SIDE = BODY.append(...)` absent; `-1`, tuple, dict, `A, B` kept | **tested** - `py::skv_tests::a_check_runs_test_and_never_the_body`, `a_check_keeps_literals_and_takes_every_test` ok in `rppd` `ci` run 46928313824, 2026-12-02, jobs `test`, `test (--features datafusion)`, `test (--features lib-embedded)`, `test (--no-default-features --features etcd-provided,python --lib)`, `monty`, `coverage` (`gh run view 46928313824 -R vkrinitsyn/rppd --log`) |
| An import under a top-level `if`/`try` is not made; put it plain at the top or in `test` | **shipped** - `rppd/README.md` §Test a function bullet "Not run on a check"; `TEST_RUNNER` (`ast.If`/`ast.Try` not in `KEEP`) |
| Decorators, default argument values, annotations, class bodies run on a check | **shipped** - README same bullet; follows from executing kept `def`/`class` statements |
| A syntax error anywhere in the file, the body included, fails the check | **derived** - `TEST_RUNNER` `definitions` calls `ast.parse(code)` on the whole file; unit test `a_check_fails_on_anything_but_0` covers a syntax error inside `test` only |
| Sandbox picks the same statements without `ast` | **shipped** - `rppd/rppd/src/monty_rt.rs` `definitions`, `test_code`; `rppd/monty.md` §The sandbox at run time (`test(level)` bullet) |
| Sandbox unit tests (definitions kept, literal rule, call by signature, a test on the real worker) passed | **tested** - `monty_rt::tests::a_test_keeps_the_definitions_and_never_the_body`, `a_literal_is_what_literal_eval_reads`, `a_test_is_called_as_it_takes_its_level`, `a_test_runs_its_definitions_and_never_the_body` ok in run 46928313824, job `monty` (`RPPD_MONTY_WORKER` set by `ci.yml`) |
| A check binds `DB`, `TOPIC`, `TABLE`, and `ETCD`/`CH`/`DF` when built, `SECRET` when `secret_names` lists a name; never `TRIG`, columns, `KEY`, `VALUE`, `TRACE` | **shipped** - `py.rs` `PyContext::test` (no `TRIG`, column, `VALUE` or `TRACE` set); README bullet "What it is given" |
| Call by signature: `level` param -> `test(level=n)`; other param -> `test(n)`; none -> `test()`; coroutine awaited | **shipped** - `TEST_RUNNER` `run`; **tested** - `a_check_keeps_literals_and_takes_every_test` (keyword-only, async) in run 46928313824 |
| `print` goes to the check's own buffer via a `print` bound in the namespace; `sys.stdout` writes and prints from imported modules are not captured | **shipped** for the first half - `TEST_RUNNER` `own_print`, `py.rs` comment; second half **derived** - only the namespace's `print` is replaced |
| `__name__` is `rppd_test` on a check | **shipped** - `py.rs` `run_test` (`ns.set_item("__name__", "rppd_test")`) |
| The namespace is emptied after the check | **tested** - `a_check_leaves_its_namespace_empty` ok in run 46928313824; `TEST_RUNNER` `finally: ns.clear()` |
| Outcomes: 0 passed; other int -> RPPD-E149 "returned N, not 0"; None/other -> RPPD-E149 with repr; exception -> type, text, traceback; no test -> RPPD-E148; no context -> RPPD-E171 | **shipped** - `py.rs` `test_outcome`, `TEST_RUNNER` `run`; `rd_test.rs` `test_run` (`test.context`); `rppd/rppd/locales/en.yml` `py.no_test`, `py.test_code`, `test.context` |
| None fails; an exception carries its text and line; syntax error fails | **tested** - `a_check_fails_on_anything_but_0` ok in run 46928313824 |
| Master's log: `passed in N ms` or RPPD-E170 naming function, level, error | **shipped** - `en.yml` `test.passed`, `test.failed`; `rd_test.rs` `test_run` |
| Log row inserted at start: `test_level`, `trig_type` 4, `took_ms` -1, `trig_value` `{"cron": id}` for cron; updated at end with time, output, error | **shipped** - `rd_test.rs` `INSERT_TEST`, `UPDATE_TEST`, `test_run`; README §Test a function table |
| A restart does not run a test's row as an event; call rows have `test_level` NULL | **shipped** - README table row `rppd_function_log.test_level`; `rppd.yaml` `rppd_function_log.test_level` description |
| A test's row is written whether or not `fn_logging` is on; the only condition is the column existing | **derived** - `rd_test.rs` `test_run` (`table_columns(...).contains("test_level")`, no `fn_logging` check); 92e sets `fn_logging` true, so not run |
| rppd gives the level no meaning; no ceiling or registry; 0 is a level | **shipped** - `rppd/rppd/rppd.yaml` `rppd_function.test_level` description; `rd_fn.rs` unit test `a_test_is_due_on_deploy_only` ("level 0 is a level") |
| The ladder 0/1/2 and failure codes 1-4 | **shipped** - `rppd/test_health_fn.py` header and body |
| Two functions may mean different things by one level; only record is the file header | **derived** - from the two rows above |
| Due on deploy: `test_level` set and `test_timestamp` NULL | **shipped** - `rd_fn.rs` `test_due`; README table; `rppd.yaml` descriptions |
| An `UPDATE` of `code` alone keeps the stamp, so new code is not tested | **derived** - `test_due`; `rd_fn.rs` reload copies `test_timestamp` from the row; README ("set it NULL - with new code, or alone") |
| Due-rule unit tests passed | **tested** - `rd_fn::tests::a_test_is_due_on_deploy_only`, `rd_fn::cov_test::the_function_test_is_due_once` ok in run 46928313824, job `test` |
| Master only; marks stamped in memory; asks the row (NULL and same code); no answer -> runs ("a test is harmless") | **shipped** - `rd_test.rs` `test_tick`, `test_still_due`, `TEST_STILL_DUE` and comments |
| `STAMP_TEST` binds the code, `for update skip locked`; rppd has one connection; a writer may hold the row for minutes | **shipped** - `rd_test.rs` `STAMP_TEST` and its comment |
| Code changed during the test or row locked -> no stamp -> tested again; so at-least-once | **derived** - `STAMP_TEST`, `test_still_due`, reload copying `test_timestamp` (`rd_fn.rs`) |
| The stamp is written whether the test passed or failed; a failed deploy test is not retried | **derived** - `rd_test.rs` `test_run` (stamp under `by == TestBy::Deploy`, independent of `outcome`) |
| Standalone: trigger reload within seconds, whole reload every minute; YT Cluster has no `rppd_event()`, so a minute or a restart | **shipped** - README §Test a function closing paragraph; `yt-cluster-lite/tests/topology/92e_rppd_test.sh` header; `topology/92_rppd.sh` header; ch. 02 |
| `rppd_cron.test_level` runs the test instead of the UPDATE; `started_at`/`finished_at`/`error_msg`; `trig_value` names the cron; not used by a cadence row | **shipped** - `rppd.yaml` `rppd_cron.test_level`; `rppd/rppd/src/cron.rs` (test job branch); `rd_test.rs` `test_cron`, `CRON_STARTED`, `CRON_FINISHED` |
| `column_name` is NOT NULL; README's example fills it | **shipped** - `rppd.yaml` `rppd_cron.column_name`; README insert statement |
| Jobs on the master only; others move schedules on | **shipped** - `cron.rs` comment and branch; README §Overall architecture |
| `timeout_sec` replaces the 60 s report threshold | **shipped** - `rd_test.rs` `test_cron` (`slow`), `SLOW` |
| A scheduled run of a function already under test is skipped; cron row stays started with no `finished_at` | **derived** - `cron.rs` sets `started_at`, `finished_at = None`; `test_cron` writes `CRON_STARTED` then returns on `None` from `test_fn` before `CRON_FINISHED` |
| No event, nothing acknowledged, no breaker/shaper/cadence state; restart does not replay | **shipped** - `rd_test.rs` module doc; README bullet "Not a call" |
| Own context built via `block_in_place`, test on `spawn_blocking`, closed after; one connection more, none taken from the pool | **shipped** - `rd_test.rs` `test_run` and module doc ("none taken from the events"); `engine.rs` `new_context`; `py.rs` `PyContext::close` |
| One test at a time per instance (semaphore of one, waits); same function twice dropped with `test.busy` | **shipped** - `rppd/rppd/src/rd_config.rs` `test_slots: Semaphore::new(1)`, `testing`; `rd_test.rs` `test_fn`; `en.yml` `test.busy` |
| Busy and tick paths exercised against a started PostgreSQL | **shipped** - `rppd/rppd/src/rd_test_cov_test.rs` `test_columns_and_runs_on_a_real_install`, `the_master_tick_runs_only_the_due_tests`; ok in run 46928313824 but `Pg::start` returns early without PostgreSQL and the log does not show which, so not counted as evidence |
| A check exercises none of the queue, pool, breaker, shaper | **derived** - from the rows above |
| 92e: two functions registered on every node, restart, T1-T7 as listed | **tested** - `yt-cluster-lite/tests/topology/92e_rppd_test.sh`; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log` lines 249-271: T1-T7 OK, `17 passed, 0 failed`, `92e_rppd_test.sh: PASS (122 s)`; YT Cluster 1.21.11 for PostgreSQL 18 (log line 1), seven-node docker fixture |
| In the fixture `rppd_function` is each node's own; the stamp belongs to the node that tested | **shipped** - `92e_rppd_test.sh` comments ("rppd_function is a local table", "each node's rppd_function is its own here") |
| T6 took the leader-moved branch (n1 -> n4): new master's row never stamped, tested once on deploy | **tested** - same log, line 269 |
| A change of master is a new deploy-time test wherever `rppd_function` is per node | **derived** - from T6 and `test_due` |
| rppd's e2e workflow does not exercise `test(level)` | **derived** - no `test_level` or `test(level` under `rppd/e2e/` |
| CI coverage gate 36 percent of lines, on rppd's Rust | **shipped** - `rppd/.github/workflows/ci.yml` coverage job (`--fail-under-lines 36`) |
| E122 when node has no row or no master; ytserv mirrors the roster; standalone the operator sets it | **shipped** - `rppd/examples/README.md` §Three things these examples encode; ch. 02 |
| Tests run on the master only, so with no master no test runs | **derived** - `rd_test.rs` `test_tick` (returns unless `master`) |
| Read-only function idle in transaction holding ACCESS SHARE; a check uses its own connection, rolled back and closed | **shipped** for the first - `rppd/examples/README.md`; second **derived** - `PyContext::test` rollback, `test_run` close |
| `yt_info()` returns JSON under YT Cluster; a check catches it only if its test runs the same query | **shipped** for the first - `rppd/examples/README.md`; second **derived** |
| Stalled executor easy to read as a queue/delivery problem; throughput tracks `max_db_connections` | **shipped** - `rppd/examples/README.md` §Executor notes (closing paragraph) |
| `checksum` described as sha256 refreshing the cache; reload compares the code and copies `checksum`; nothing checks one against the other | **shipped** description - `rppd.yaml` `checksum`; **derived** behaviour - `rd_fn.rs` reload (`code_changed = f.code != self.code`, `self.checksum = f.checksum`) |
| `verbose_debug`: a failed call's error carries code and input | **shipped** - `rd_fn.rs` `err_msg` |
| `cleanup_logs_min` purge does not separate tests from calls | **derived** - `rd_fn.rs` `DELETE_LOG` (no `test_level` or `fn_logging` condition); `rppd.yaml` description says "only if fn_logging" - description and statement differ |
| `required_version` and the schema columns kept, read by nothing | **shipped** as storage - README §What a function requires of the schema; `rppd.yaml` ("rppd only keeps this column"); no reference in `rppd/rppd/src` |
| `[rppd-git]` columns declared, read by no code in rppd | **design** - `rppd.yaml` `[rppd-git]` block; no reference in `rppd/rppd/src` |
| `sign` json reserved; signing/approving/verifying on call planned | **not built** - `rd_fn.rs` comment ("reserved for future usage: approve sign"); README §TODO |
| The sandbox has `test(level)` with `TOPIC`, `TABLE`, `SECRET` and no event | **shipped** - `monty_rt.rs` `MontyContext::test` doc and code; `rppd/monty.md` §Built (`test(level)` in the sandbox, `monty_rt.rs`); **tested** - `monty` job rows above |
| After the test only `DB` is rolled back; etcd, CH, HTTP and a test's own `DB.commit()` keep effects; example's level 2 probe key | **derived** - `py.rs` `PyContext::test` (`rollback` on `py_db` only); `test_health_fn.py` level 2 |
| A failed test gates nothing; function keeps taking events; no alert or `notify_q` path | **derived** - `rd_test.rs` (no write to `error`, no state change, no queue put); absence across `rppd/README.md` and `rppd/rppd/src` |
| After 60 s or `timeout_sec` the log says the test still runs; not stopped; CPython test has no time limit; holds the single slot | **shipped** - `rd_test.rs` `SLOW`, `test_run` (`select!` then waits), `en.yml` `test.slow`; README bullet "Not a call"; slot from `test_fn` |
| The body is exercised by no check; no source offers a factoring pattern | **derived** - `TEST_RUNNER`; absence in `rppd/README.md`, `test_health_fn.py` (duplicates setup) |
| No harness or pre-deploy check of function bodies in any source | **not built** - absence across `rppd/`, `yt-cluster-lite/tests/topology/`, `rppd/.github/workflows/` |
| No timing of a check in any source; `took_ms` recorded | **derived** - absence; 92e's 122 s is the whole script, not a test |
| Hand-offs to 05 (breaker probes at once on code UPDATE), 03, 09+; a failed test sends nothing to a queue | **shipped** - README §Circuit breaker ("An UPDATE of the function's code - the fix - probes at once"); `rd_fn.rs` `breaker_code_changed`; the last clause **derived** from `rd_test.rs` |

## Notes for the editor

- `04_outline.md` is stale against the source in these places, and the
  chapter follows the source: (1) "no recorded pass of 92e" - 92e ran in the
  nightly `20261204-175924` (`topology-py`, 17 passed, 0 failed), so section 10
  is **tested**; (2) T6 in the outline is the "not retested on the same node"
  branch - the run took the other branch (leader n1 -> n4, the new master tested
  once on deploy), which the chapter reports; (3) the sandbox's `test(level)`
  is built and tested (`monty_rt.rs`, CI `monty` job), not "to rewrite in Rust" -
  `monty.md`'s side-by-side table row still says that and is out of date against
  its own §Built table; (4) section 11's executor defects are told as history in
  the examples README ("fixed here", "older rppd") - the chapter keeps only the
  current-tense lessons and drops the defect narrative; (5) the "pgrx-era"
  remark from `92_rppd.sh` is history and is not used; (6) the 2026-10-29 date of
  the coverage measurement is dropped (a date of a measurement, kept in the
  status only: `ci.yml` comment, 36.80%).
- New findings from the code, not in the outline: a failed deploy-time test is
  stamped and not retried; an `UPDATE` of `code` without `test_timestamp = null`
  is not tested; a test's log row is written without `fn_logging`; `DELETE_LOG`
  ignores `fn_logging` although `rppd.yaml` says "only if fn_logging"; a
  `checksum` that does not match the code is accepted; a skipped scheduled test
  leaves its cron row started with no `finished_at`.
- Chapter 02 (approved) says a function can "run it on deploy before it takes
  events". The code gates nothing: events run while and after a deploy test
  runs. Worth correcting in 02 (both editions); this chapter states the code's
  behaviour.
- `yt-cluster-lite/tests/topology/README.md` line 102 lists the server-function
  scripts without `92e` although `run_a.sh` runs it; a documentation gap there,
  not used in prose.
- `rppd/test.py` contains a local connection literal; not reproduced.
