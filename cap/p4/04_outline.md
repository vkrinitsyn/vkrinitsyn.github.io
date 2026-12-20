---
published: false
---

# 4.04 Testing a function, and `test(level)` - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **A server function has nowhere to be tested**
   Settles why this chapter is needed before any mechanism: a function's code
   is a body, not a module - no def, no main, and its names (DB, ID, TRIG,
   TOPIC, TABLE, ETCD, CH, DF, SECRET) are injected by rppd at call time, so
   the file cannot be imported or run anywhere else; rppd/test.py is the
   hand-made harness that proves the point by copying the body into a run()
   with psycopg2 and ID = 1 written by hand. Sources: rppd/test.py,
   rppd/test_fn.py, rppd/README.md §Python samples (kwargs) and §python
   example.

2. **The check is a second entry point in the same file**
   Settles the shape of the feature: the code may define `def test(level: int
   = 0) -> int`; an event runs the body and never test(), a check runs test()
   and never the body, so one file carries two entry points and the test may
   use nothing the body computed. Sources: rppd/README.md §Test a function:
   `test(level)` (opening paragraph), rppd/test_health_fn.py (its header
   comment states the two-parts-one-file rule, and its body duplicates the
   setup for exactly that reason).

3. **What a check actually executes: the definitions, and nothing else**
   Settles the exact slice of the file that runs on a check - top-level
   imports, def/async def, class, and literal constants assigned to plain
   names as ast.literal_eval reads them - and the two traps that follow: an
   import under a top-level `if` or `try` is never made (put it plain at the
   top or inside test), while what a definition evaluates does run
   (decorators, default arguments, annotations, class bodies). Sources:
   rppd/rppd/src/py.rs (TEST_RUNNER: KEEP, named(), literal(), definitions()),
   its unit tests a_check_runs_test_and_never_the_body and
   a_check_keeps_literals_and_takes_every_test, rppd/README.md §Test a
   function bullet "Not run on a check".

4. **What the check hands the test, and what it withholds**
   Settles the test's environment: DB, ETCD, DF, CH, SECRET, TOPIC and TABLE
   are bound exactly as for a call (SECRET only for a function whose
   secret_names lists any), while TRIG, the trigger keys and VALUE are absent
   - so a test cannot stand in for an event; the signature may be test(level),
   test(), test(*, level=0) or an async def awaited; print goes to the check's
   own buffer rather than the process-wide sys.stdout every call shares, and
   the namespace is emptied afterwards. Sources: rppd/rppd/src/py.rs
   (PyContext::test and TEST_RUNNER run()), unit tests
   a_check_leaves_its_namespace_empty and
   a_check_keeps_literals_and_takes_every_test, rppd/README.md §Test a
   function bullet "What it is given".

5. **Passed is 0; every other outcome is a failure with a name**
   Settles the verdict and where it is written: 0 returned is passed; another
   number is its failure code, None included (RPPD-E149 "test(level) returned
   %{value}, not 0"), an exception is its text and traceback, no test in the
   code is RPPD-E148, and the master's log line is RPPD-E170; each run is one
   rppd_function_log row with test_level set, took_ms -1 while it runs, then
   its time, output and error_msg. Sources: rppd/rppd/locales/en.yml
   (py.no_test, py.test_code, test.passed, test.failed), rppd/rppd/src/py.rs
   unit test a_check_fails_on_anything_but_0 (a syntax error fails the check
   too), rppd/rppd/rppd.yaml (rppd_function_log.test_level), rppd/README.md
   §Test a function table.

6. **Levels are the author's convention, not rppd's rule**
   Settles that rppd passes the integer through and gives it no meaning: the
   ladder a reader will copy - 0 cheap and without side effects, safe on a
   timer; 1 the dependencies answer; 2 a round trip with test data, rolled
   back - and the failure codes 1 to 4 live only in the example's own header
   comment. Sources: rppd/test_health_fn.py (header comment and its return
   codes), rppd/rppd/rppd.yaml (rppd_function.test_level description: the
   level, nothing about what a level means), rppd/README.md §Test a function.

7. **When a test runs: the deploy, the stamp, and the minute**
   Settles the trigger for a deploy-time check - test_level set with
   test_timestamp NULL, evaluated on the master's tick only - and the honest
   consequence of how the stamp is written: STAMP_TEST binds the code that ran
   and takes the row `for update skip locked` so rppd never waits on a writer,
   test_still_due lets the row decide and runs when there is no answer, so a
   deploy-time test is at-least-once rather than exactly-once; standalone rppd
   sees a change of rppd_function within seconds by the extension's trigger
   and reloads its tables whole every minute, while in YT Cluster there is no
   rppd_event trigger at all, so a deploy is a restart or that minute.
   Sources: rppd/rppd/src/rd_test.rs (test_tick, test_still_due, STAMP_TEST,
   TEST_STILL_DUE and their comments), rppd/README.md §Test a function table
   and its closing paragraph, yt-cluster-lite/tests/topology/92e_rppd_test.sh
   header, yt-cluster-lite/tests/topology/92_rppd.sh header ("the trigger form is
   pgrx-era", on_commit_python instead).

8. **A test on a schedule: the cron row that checks instead of calling**
   Settles the health-check use: a rppd_cron row with test_level set runs its
   function's test at that level on the schedule instead of the UPDATE that
   would fire the function, its started_at, finished_at and error_msg read
   like a job's, its log row names the cron in trig_value {"cron": "<id>"}, a
   cadence row does not use the column, and only the master runs jobs while
   the other nodes keep their schedules moving. Sources: rppd/rppd/rppd.yaml
   (rppd_cron.test_level), rppd/rppd/src/rd_test.rs (test_cron, CRON_STARTED,
   CRON_FINISHED), rppd/README.md §Test a function table and §Overall
   architecture, yt-cluster-lite/tests/topology/92e_rppd_test.sh assertion T6.

9. **A test is not a call: no breaker, no shaper, nothing acknowledged**
   Settles the isolation and its price: no event, nothing acknowledged, no
   breaker, shaper or cadence state touched; one test at a time per rppd
   instance (test_slots is a semaphore of one) and never two of the same
   function (the `testing` set answers "is being tested already - this test is
   not run"); the test gets a Python context of its own, made on a thread of
   the runtime's own and closed after, which is one database connection more
   while it runs and none taken from the events; a restart does not replay a
   test's log row as an event. Sources: rppd/rppd/src/rd_test.rs (module doc,
   test_fn, test_run), rppd/rppd/src/rd_config.rs (test_slots:
   Semaphore::new(1)), rppd/rppd/locales/en.yml (test.busy), rppd/README.md
   §Test a function bullet "Not a call" and table.

10. **What the seven-node run proves, assertion by assertion**
    Settles the evidence level by listing what is actually asserted against a
    real cluster: 92e_rppd_test.sh on the docker fixture checks a level-2 row
    finished with test's own output and no error (T1), that the body did not
    run and what the test wrote was rolled back (T2), the stamp (T3), a test
    returning 5 failing with RPPD-E149 (T4), a commit running the body as a
    call whose log row has test_level NULL (T5), the cron test and the stamped
    function not retested on the node that stamped it (T6), and SchemaGuard
    adding required_version at start (T7); below it, rppd's own unit layer (a
    throwaway PostgreSQL per test, the master tick taking only due tests, a
    slow test waited for) and a CI matrix of seven feature sets with a
    line-coverage gate of 36% measured 2026-10-29. Sources:
    yt-cluster-lite/tests/topology/92e_rppd_test.sh,
    rppd/rppd/src/rd_test_cov_test.rs, rppd/.github/workflows/ci.yml.

11. **The three things a run teaches that no check can**
    Settles the limit of in-process checking with defects that only a running
    pipeline produced: a node missing from rppd_config, or a master not set,
    refuses every event with RPPD-E122 (ytserv now mirrors the roster and
    points master at the leader, standalone you set it); a read-only function
    that never commits leaves the reused connection idle in transaction
    holding ACCESS SHARE, enough to block TRUNCATE or DDL indefinitely;
    yt_info() returns JSON under YT Cluster, so the record-set form fails -
    and the two executor defects (the drive-token leak that stopped a node
    once its in-flight work drained, and Python run synchronously on the async
    runtime) were found by running the chain, not by any check. Sources:
    rppd/examples/README.md §§Three things these examples encode, Executor
    notes, Verified.

12. **The rest of the maintainability surface, and how much of it is
    enforced**
    Settles what else the function row carries and who honours it: checksum is
    the sha256 that refreshes rppd's cache; fn_logging, verbose_debug and
    cleanup_logs_min decide whether there is a log to read and for how long;
    required_version (V, R, B) and the two schema columns are kept by rppd and
    read by none of it - "forcing them is up to the deploy"; the rppd-git
    columns (source_git, source_git_ref with its moving-HEAD warning,
    source_git_file, script_tag, source_secret_name) are declared in rppd.yaml
    and no Rust in rppd reads them; the `sign` column exists while "Python
    function code sign, approve and verify on call" is still a TODO item; a
    Monty-runtime function's test(level) is "to rewrite in Rust". Sources:
    rppd/rppd/rppd.yaml (rppd_function columns), rppd/README.md §What a
    function requires of the schema and §TODO, rppd/monty.md (side-by-side
    table row for test(level)), rppd/TODO.md.

13. **Where the argument fails**
    Concedes what the mechanism does not do: the rollback is DB's alone -
    py.rs calls rollback on the psycopg2 connection only, so a level-2 test's
    ETCD.put and delete, a CH insert or an outgoing HTTP call leave real
    effects (test_health_fn.py's probe key is exactly that), while rd_test.rs
    assumes "a test is harmless" when the row cannot be read; a test still
    running after 60 s (or a cron row's timeout_sec) is said in the log and
    not stopped, and it holds the instance's single slot while it hangs; the
    body - the half of the file that runs on every event - is exercised by no
    check at all, and no source offers a pattern for testing it; there is no
    harness outside a running rppd, so rppd/test.py is a hand-copied body that
    drifts from the deployed one; nothing in rd_test.rs gates a function on
    its test, so a failed check records a row and the function still runs; in
    YT Cluster rppd_function is each node's own, so a verdict and a stamp are
    per node; and the nightly list in yt-cluster-lite/tests/topology/README.md does
    not name 92e although run_a.sh runs it, so no recorded pass accompanies
    the assertions. Sources: rppd/rppd/src/py.rs (PyContext::test rollback),
    rppd/rppd/src/rd_test.rs (SLOW, test_still_due), rppd/test_health_fn.py,
    yt-cluster-lite/tests/topology/92e_rppd_test.sh and topology/README.md,
    rppd/test.py.

14. **What follows**
    Hands over to the chapters that own the state a test deliberately does not
    touch: 4.05 for cadence, circuit breaker and traffic shaper (the breaker
    that probes at once on an UPDATE of the code is the deploy path's other
    half), 4.03 for the bindings a test is handed, and 4.09 onward for the
    queues a cron test's notices land in. Sources: cap/PLAN.md §4 Part 4 rows
    03, 05, 09; rppd/README.md §§Circuit breaker, Traffic shaper, Cadence.

## What no source provides

- No measured timing for a check anywhere: took_ms is recorded per run, but no
  source states how long a level 0/1/2 test takes, so the chapter can print
  the column and not a number.
- No recorded pass of 92e_rppd_test.sh: run_a.sh and its run_all list include
  it, topology/README.md's table and its nightly paragraph do not mention it,
  and no nightly report or release note names it - the chapter can cite its
  assertions as written, not as passed on a date.
- Nothing shows a function's code tested before the UPDATE that deploys it: no
  CI, lint, staging step or promotion path for Python function bodies exists
  in any source, so the only check in the book is the one that runs after the
  code is already live.
- No pattern for testing the body. test_health_fn.py duplicates the body's
  setup inside test() instead of factoring it into a def both call, and no
  source recommends the factoring - a working engineer will ask and the
  chapter has no sourced answer.
- No quality measure of function code at all: rppd's 36% line-coverage gate is
  for its own Rust. Nothing measures or reports coverage, complexity or
  regression rate of the Python that runs in production.
- Whether a failed check raises anything beyond a log row is unstated: no
  source connects test_level to an internal note, to an internal note's monitor,
  or to notify_q the way the breaker and shaper connect to it.
- No stated ceiling or registry for levels, and no per-level timeout: a
  deploy-time test has only the 60 s notice, a cron test its row's
  timeout_sec, and neither stops the run.
- Nothing on Python dependency discipline: psycopg2, etcd3, clickhouse_connect
  and ballista are required per binding and a missing package is only logged
  (CH left unbound), with no pinning, verification or check that a deployed
  function's imports exist on the node that will run it.
- No story of a regression that test(level) caught. The defects on record
  (examples/README.md's executor notes, problems.md R1) were found by running,
  which makes the chapter's own case for the feature thinner than its
  specification.

## In the contract, in no source read

- The plan's thesis word "discipline" implies a process - review, promotion,
  rollback of a bad deploy - and no source describes one. There is no sourced
  procedure for what to do when a newly deployed function fails its test;
  rd_test.rs writes the log row and the stamp and gates nothing, so "the bad
  code stays out" cannot be claimed and the chapter must say the opposite as
  derived from the code path.
- "Maintainable" as an outcome is unmeasured: no source offers defect counts,
  mean time to diagnose, or any before/after figure for functions with
  test(level) against functions without it. Any such claim would be asserted,
  so the chapter makes none.
- Testing a Monty (RustSandbox) function is design only - monty.md lists
  test(level) as "to rewrite in Rust" - so the chapter cannot describe how a
  sandboxed function is checked.
- A signed-and-approved deploy path (rppd_function.sign, and "code sign,
  approve and verify on call" in TODO.md) and the git-sourced body (source_git
  and friends, kept in rppd.yaml, read by no Rust in rppd) are columns and
  plans, not behaviour: the chapter names them as not built rather than
  describing a workflow around them.
- The level ladder's third rung as policy: test_health_fn.py's level 2 writes
  and rolls back in PostgreSQL and puts, reads and deletes a key in etcd,
  which is not rolled back - so "a level 2 test leaves nothing behind" is
  unsupported in general and only holds for DB.

## On the sources

The plan names one source for 04 - rppd/README.md §Test a function - and it
exists: rppd/README.md lines 237-282 (the full 20.6K README, not the abridged
site copy). It is dense but short, roughly 4.5 K characters, so it alone would
support a 10-12 K chapter. The rest of the projection comes from ground truth
in the same repo and in yt-cluster-lite/tests, all read for this skeleton:
rppd/test_health_fn.py (the worked example the README links, with the level
ladder and failure codes in its header), rppd/test.py, test_fn.py,
test_etcd.py (the hand-made harness and the body it copies),
rppd/rppd/src/rd_test.rs (225 lines: test_tick, test_still_due, test_cron,
test_fn, test_run, the four SQL statements and the 60 s SLOW),
rppd/rppd/src/py.rs (TEST_RUNNER's ast filter, PyContext::test, and the unit
tests that fix the contract), rppd/rppd/src/rd_test_cov_test.rs (the
throwaway-PostgreSQL tests), rppd/rppd/rppd.yaml (the column descriptions for
rppd_function.test_level/test_timestamp, rppd_function_log.test_level,
rppd_cron.test_level, and the rppd-git and required_version columns),
rppd/rppd/locales/en.yml (RPPD-E148, E149, E170 and the test.* log lines, with
five more languages beside), rppd/.github/workflows/ci.yml (seven-feature
matrix, the 36% gate measured 2026-10-29, its own coverage badge),
rppd/examples/README.md (the three lessons and the two executor defects),
rppd/monty.md and TODO.md (test(level) for the sandbox: to rewrite),
rppd/problems.md (R1, fixed - not a test-path problem), and
yt-cluster-lite/tests/topology/92e_rppd_test.sh (163 lines, assertions T1-T7 on the
seven-node docker fixture) with 92_rppd.sh's header for the YT Cluster
dispatch path and topology/README.md plus run_a.sh for where 92e sits in the
suites. Worth flagging for the author: grep finds no mention of test_level in
any an internal note, so the feature has no cluster-side documentation at all -
its only YT Cluster description is the e2e script's header comment. Nothing in
the plan's row is missing; the shortfall is on the process half of the thesis,
which is why adequacy is sufficient rather than abundant. The Examples,
Figures and Sources blocks of the chapter template (PLAN.md §3) follow the
fourteen sections above and are not counted among them.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Серверную функцию негде тестировать
2. Проверка - это второй вход в тот же файл
3. Что проверка действительно исполняет: только определения
4. Что тесту дают, а что от него скрыто
5. Пройден - это ноль; остальное - отказ, у которого есть имя
6. Уровни - соглашение автора, а не правило rppd
7. Когда тест запускается: деплой, отметка времени и минута
8. Тест по расписанию: строка cron, которая проверяет вместо вызова
9. Тест - не вызов: ни предохранителя, ни шейпера, ни подтверждения
10. Что доказал прогон на семи узлах, проверка за проверкой
11. Чему учит прогон и не научит тест
12. Остальная оснастка: что объявлено, а что действительно соблюдается
13. Где аргумент не работает
14. Что дальше
