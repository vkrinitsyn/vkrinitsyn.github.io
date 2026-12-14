---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "04"
order: 404
title: "Testing a function, and `test(level)`"
permalink: /cap/4/04-testing-a-function-and-test-level/
---

# 04. Testing a function, and `test(level)`

> Chapters 02 and 03 put a function's code in a row and its names in a
> namespace only `rppd` builds. That makes the code hard to test anywhere else,
> and `rppd`'s answer is to test it where it runs: the same file may define
> `test(level)`, which a check runs and an event never does. This chapter says
> exactly what a check executes, what it is handed, how its verdict is written,
> when it runs - on deploy and on a schedule - and what it cannot see. The
> reader should finish able to write a function with a test that is safe to run
> on a live node, deploy it so the test actually runs, read the result, and say
> which failures a check will never catch and which effects of a test are not
> rolled back.

## A server function has nowhere to be tested

A function's code is the body of a module, not a module with an entry point.
It has no `main` and nothing to import: it uses `DB`, `ID`, `TRIG` and the
other names of chapter 02's table without defining them, because `rppd` puts
them in the namespace at call time. Run under a plain interpreter, the first
line that touches one raises `NameError`. **Derived** from how a call is built.

`rppd`'s repository shows what testing it outside `rppd` takes. `test.py` is a
hand harness: a `run()` that opens its own `psycopg2` connection, sets `ID = 1`
by hand, and below the comment "this is a function code start" carries a copy
of a function body. The copy is the README's short sample - read a row, write
it to a sink - while `test_fn.py`, the function the README registers beside
it, also writes and reads an etcd key and sleeps when the row is not there yet.
The harness already tests something other than the file it stands for.
**Derived** from comparing the two files.

So a test either runs where the names are, inside `rppd`, or runs a copy.
`rppd` takes the first: the test lives in the function's own code and `rppd`
runs it.

## The check is a second entry point in the same file

The function's code may define `def test(level: int = 0) -> int`. An event
runs the body, as always, and never calls `test`. A check calls `test` and
never runs the body. One file therefore carries two entry points, deployed in
one row by one `UPDATE`, so the test cannot drift from the code it is deployed
with the way `test.py` does. **Shipped**.

The worked example, `test_health_fn.py`, states the rule in its header as two
parts in one file, and states the consequence: `test()` "uses nothing the body
computes". A check does not run the statements that open the body's cursor or
read its row, so the test sets up everything it needs itself, from what `rppd`
hands it. The example's test opens its own cursor and repeats the body's table
names as constants both halves read. Whatever the body computes at top level
is invisible to the test.

## What a check actually executes: the definitions, and nothing else

A check does not run the file. `rppd` parses it with Python's `ast`, keeps a
fixed slice of the top-level statements, compiles that slice, runs it in the
check's namespace, and then calls `test`. The slice:

| top-level statement | on a check |
|---|---|
| `import x`, `from x import y` | run |
| `def`, `async def`, `class` | run, with their decorators |
| a literal assigned to plain names: `LIMIT = -1`, `TABLES = ('a', 'b')`, `A, B = 1, 2`, `N: int = 5` | run |
| an assignment of anything `ast.literal_eval` does not read: `SIDE = BODY.append('ran')`, `SEP = os.sep` | dropped |
| `if`, `try`, `for`, `with`, an expression, a call | dropped, with everything under it |

**Shipped**; `rppd`'s unit tests fix it - a body that would raise
`SystemExit` does not run, a constant built by a call is absent from the
namespace, and a negative number, a tuple, a dict and a pair of names are
kept. **Tested**: `rppd`'s `ci` run of 2026-12-02 ran them in every job that
builds the CPython runtime, with no failure.

Two traps follow from the table. An import under a top-level `if` or `try` is
never made on a check, so the common `try: import x except ImportError:` leaves
`x` undefined in the test; the README's advice is to put the import plain at
the top or inside `test`. In the other direction, what a kept definition
evaluates does run: a decorator, a default argument value, an annotation and a
class body all execute on every check. A class whose body opens a connection
opens it on every check.

One property is useful rather than a trap. The whole file is parsed before
anything runs, so a syntax error anywhere - including in the body, which a
check never executes - fails the check with `SyntaxError`. **Derived** from the
parse; the unit test exercises a syntax error inside `test` itself.

The sandbox runtime of chapter 02 has no `ast`, so `rppd` picks the same
statements out of the code itself, by the same rule. **Tested**: the sandbox's
unit tests - the definitions kept and the body never, a literal being what
`literal_eval` reads, the call made as the test takes its level, and a test run
on the real `monty` worker - passed in the `monty` job of the same CI run.

## What the check hands the test, and what it withholds

A check builds the namespace a call would get, minus the event.

| name | in a call | in a check |
|---|---|---|
| `DB`, `TOPIC`, `TABLE` | yes | yes |
| `ETCD`, `CH`, `DF` | when the client was built (chapter 03) | the same |
| `SECRET` | when `secret_names` lists a name | the same |
| `TRIG`, the upper-cased columns (`ID`), `KEY`, `VALUE` | per event | never |
| `TRACE` | per event | never |

**Shipped**, read from `PyContext::test`. A test therefore cannot stand in for
an event: there is no row to be told about. A test that wants to exercise the
body's query supplies its own key.

`rppd` calls the test the way it is written: `test(level=n)` when it has a
parameter named `level` (so `test(*, level=0)` works), `test(n)` when it takes
some other parameter, `test()` when it takes none, and an `async def test` is
awaited. `print` inside the file goes to a buffer of the check's own: `rppd`
binds a `print` of its own in the namespace, so the file's `def`s resolve it.
Output written to `sys.stdout` directly, or printed by code in an imported
module, does not reach that buffer. **Derived** from the runner. `__name__` is
`rppd_test`, not `"__main__"`. When the check ends the namespace is emptied, so
nothing the test made outlives it. **Tested**, by the unit tests of the
previous section's CI run.

## Passed is 0; every other outcome is a failure with a name

The verdict is binary and is written in one row of `rppd_function_log`.

| the test | `error_msg` |
|---|---|
| returns `0` | empty: passed |
| returns another integer | `RPPD-E149 test(level) returned 4, not 0` |
| returns `None` or any other value | `RPPD-E149`, with the value's `repr` |
| raises, or the file does not parse | the exception's type and text, then its traceback |
| the code defines no `test` | `RPPD-E148 no test(level) in the function's code` |
| no context could be built for it | `RPPD-E171`, with the reason |

A test that falls off its end returns `None` and fails; the unit tests assert
exactly that. On the master's own log a run ends with a `passed in N ms` line
or with `RPPD-E170`, naming the function, the level and the error. **Shipped**.

The row is inserted when the run starts, with `test_level` set, `trig_type` 4
(`rppd`'s "no table event"), `took_ms` -1 and, for a cron's run,
`trig_value` `{"cron": "<id>"}`; it is updated at the end with the time, the
output and the error. A restart does not take a row with `took_ms` -1 for an
unfinished event. Rows of calls carry `test_level` NULL. `rppd` writes a test's
row whether or not the function has `fn_logging` on - its only condition is
that the column exists. **Derived** from `rd_test.rs`; the nightly's function
has `fn_logging` on, so no run shows the other case.

## Levels are the author's convention, not rppd's rule

`rppd` passes the integer through and gives it no meaning. `rppd.yaml`
describes `test_level` as the level the test runs at; nothing defines a
ceiling, a registry or a per-level behaviour, and 0 is a level like any other.
**Shipped**.

The ladder a reader will copy comes from the example's header, and only from
there:

| level | `test_health_fn.py` checks | failure codes |
|---|---|---|
| 0 | the database answers and both tables exist; cheap, no side effects, "safe on a timer" | 1 source missing, 2 sink missing |
| 1 | and etcd answers: a read of the key the body writes | |
| 2 | and a round trip: a row written, read back and rolled back; an etcd key put, read back and deleted | 4 round trip, 3 etcd wrong |

Each level includes the ones below it, and the return codes say which check
failed. It is a good convention and it is only that: two functions on one node
may mean different things by level 1, and the only record of what a level
means is the file's own header. Writing that header, as the example does, is
the discipline; nothing enforces it.

Level 2 also shows where "rolled back" stops, which section 13 takes up: the
row is rolled back, the etcd key is not.

## When a test runs: the deploy, the stamp, and the minute

A test is due on deploy when the function's `test_level` is set and its
`test_timestamp` is NULL - a new function, or one whose row was written with
`test_timestamp = null`. The README's deploy statement does both at once:

```sql
update rppd_function set code = :'code', test_level = 1, test_timestamp = null
 where id = 12;
```

An `UPDATE` of `code` alone leaves the previous stamp in place, and new code
deployed that way is not tested. **Shipped**; `rppd`'s unit tests of when a
test is due passed in the CI run above. **Tested**.

The master looks for due tests on its scheduler tick, and only the master.
For each one it marks the function stamped in memory, so the next tick does
not start it again, and asks the row before running: is `test_timestamp` still
NULL, and is the code still the code it holds? A reload can be a minute
behind, so the row decides. If the row cannot be read, the test runs anyway -
the source's comment is that "a test is harmless". When the test ends `rppd`
writes the stamp with one statement:

```sql
update rppd_function set test_timestamp = current_timestamp
 where id = $1 and code = $2
   and id in (select id from rppd_function where id = $1
              for update skip locked)
```

Two conditions can leave the stamp unwritten, and each means the test runs
again:

| at the stamp | what happens |
|---|---|
| the code changed while the test ran | `code = $2` matches nothing; the row stays NULL and the new code is tested |
| a writer holds the row | `skip locked` skips it rather than wait - `rppd` has one connection for its own tables, and a writer may hold a row for minutes; the next reload reads NULL and tests again |

So a deploy-time test runs at least once, not exactly once. A test that does
something more than read must be safe to repeat. **Derived** from `rd_test.rs`.

The stamp is written whether the test passed or failed. A failed deploy-time
test is not retried; it is recorded. **Derived**: the stamp statement does not
look at the outcome.

How soon the master sees the deploy is chapter 02's rule: standalone, the
extension's trigger on `rppd_function` makes the next ticks reload it, within
seconds, and every table is reloaded whole once a minute. YT Cluster has no
`rppd_event()` trigger, so a deploy there is picked up by that minute's reload
or by a restart - which is what the nightly's test does.

## A test on a schedule: the cron row that checks instead of calling

A `rppd_cron` row with `test_level` set runs its function's test at that level
on its schedule, instead of the `UPDATE` of the target row that would fire the
function. The row's `started_at`, `finished_at` and `error_msg` read as a
job's do, and the run's log row names the cron in `trig_value`. A cadence row
does not use the column. **Shipped**.

```sql
insert into rppd_cron (fn_id, cron, column_name, test_level)
  values (12, '*/10 * * * *', 'id', 0);   -- every ten minutes, level 0
```

`column_name` is `NOT NULL` in the table even though a test row updates no
target; the README's example fills it. Jobs run on the master only, and the
other nodes move their schedules on without firing, as chapter 02 said, so a
scheduled test runs once per period per instance. A cron row's `timeout_sec`,
where it has one, replaces the 60 s after which a running test is reported.

A health check on a timer is what level 0 is for: cheap, read-only, and failing
with a code that says which dependency is gone. One case reads badly in the
row. When the same function is already being tested - a deploy-time run still
going, or a slow previous run - the scheduled run is skipped, and the cron row
stays marked started with no `finished_at`. **Derived** from `test_cron`.

## A test is not a call: no breaker, no shaper, nothing acknowledged

A check runs outside everything that handles events. It has no event, so
nothing is acknowledged and nothing is retried. It touches no breaker, shaper
or cadence state. Its log row is not an unfinished event to a restart.
**Shipped**.

It also has a Python context of its own. `rppd` builds one for the test - a
`psycopg2` connection and the clients - on a thread the async runtime sets
aside for blocking work, runs the test on its blocking pool, and closes the
context after. That is one database connection more while the test runs, not
one taken from the pool that `max_db_connections` bounds, so a test does not
compete with events for a context. **Shipped**.

Concurrency is limited twice. One test at a time per `rppd` instance: a
semaphore of one, so a second test waits for the first. And never two of the
same function: a test of a function already being tested is not queued but
dropped, with the log line "is being tested already - this test is not run".
**Shipped**; the second limit is exercised by `rppd`'s own tests against a
PostgreSQL they start.

The price of the isolation is that a check exercises none of the machinery an
event goes through: the topic queue, the context pool, the breaker, the shaper.
A test that passes says the function's code and dependencies answer; it says
nothing about how its events will run. **Derived**.

## What the seven-node run proves, assertion by assertion

`yt-cluster-lite/tests/topology/92e_rppd_test.sh` runs `test(level)` on YT Cluster's
seven-node docker fixture. It registers two functions on every node, both with
`test_level` set and never tested, restarts the cluster, and checks:

| check | asserted |
|---|---|
| T1 | the master ran the first function's test at level 2: a log row finished, no error, and the output is the test's own |
| T2 | the body did not run (no "body ran" in the sink), and the row the test inserted at level 2 is not there: rolled back |
| T3 | `rppd` stamped `test_timestamp` |
| T4 | the second function's test, which returns 5, failed with `RPPD-E149` and 5 |
| T5 | a committed row on the first function's table ran the body, as a call: its log row has `test_level` NULL |
| T6 | a cron row with `test_level` 0 ran the test on its schedule, its log row names the cron row, and the cron row finished with no error |
| T7 | `rppd`'s start added `required_version` to an existing table |

**Tested** in the nightly run `20261204-175924`, suite `topology-py`, YT
Cluster 1.21.11 for PostgreSQL 18: 17 passed, 0 failed.

T6 ends in one of two branches, and the run took the more informative one.
Each node's `rppd_function` is its own table in this fixture - the script
writes the rows on every node - so the stamp belongs to the node that ran the
test. If the restart before T6 keeps the same master, the script asserts it
does not test the function on deploy again. In this run the leader moved, from
`n1` to `n4`, and the script asserted the other branch: the new master's own
row had never been stamped, so it tested the function once on deploy. A change
of master is a new deploy-time test wherever `rppd_function` is per node.

Below the cluster test sits `rppd`'s own CI. The checks of the runner - the
definitions kept and the body not run, every outcome but 0 failing, every
signature taken, the namespace emptied - and the rule for when a test is due
ran with no failure in run 46928313824 of 2026-12-02, and the sandbox's in its
`monty` job. **Tested**. Two further tests drive the master's tick, a deploy's
test, a cron's test and a slow test against a PostgreSQL they start
themselves, and return early where none is installed; they passed in that run,
and its log does not say whether they found one. **Shipped**. `rppd`'s
end-to-end workflow does not exercise `test(level)`. The CI's coverage gate,
36 percent of lines, measures `rppd`'s Rust, not any function's Python.

## The three things a run teaches that no check can

`rppd`'s examples README lists three things that trip a pipeline of functions.
Each one is a property of running, and a check is placed so it does not meet
any of them. **Derived** in each case from where the check runs.

**A node with no row in `rppd_config`, or no master set, refuses every event**
with `RPPD-E122`. Embedded in YT Cluster, `ytserv` mirrors the roster and sets
the master; standalone, the operator does. Tests run on the master only, so
with no master no test runs either. The check is silent in exactly the state
in which every event fails.

**A read-only function must still end its transaction**, or the reused
connection sits `idle in transaction` holding `ACCESS SHARE`, enough to block
`TRUNCATE` or DDL on what it read. A check runs on a connection of its own,
rolls it back and closes it. The body's leak happens on the shared connection
of calls, where the check never runs.

**Under YT Cluster, `yt_info()` returns JSON**, and the record-set form of the
query fails. This one a check can catch, but only if the test runs the same
query the body runs. A test that checks that tables exist will pass with a
body that fails on its first call.

The same holds for the executor. The examples README warns that a stalled
executor is easy to read as a queue or delivery problem, and that throughput
tracks `max_db_connections`. A check runs outside the executor's queue and
pool, so nothing it reports bears on either. What `test(level)` checks is the
function's dependencies; the pipeline is checked by running it, as the nightly
does with real commits.

## The rest of the maintainability surface, and how much of it is enforced

`rppd_function` carries more columns that look like operating discipline. What
each does, read from the code:

| column | what it does |
|---|---|
| `checksum` | described as the body's sha256, which refreshes `rppd`'s cache. A reload compares the code itself and copies `checksum` beside it; nothing checks one against the other. **Derived** |
| `fn_logging` | a log row per call. A test's row is written without it. **Derived** |
| `verbose_debug` | a failed call's error message carries the code and the event's input. **Shipped** |
| `cleanup_logs_min` | the purge deletes a function's log rows older than this many minutes, 0 keeps them; the statement does not separate tests from calls. **Derived** |
| `required_version`, `min_schema_version`, `schema_git_tag` | kept, read by nothing in `rppd`; the deploy is to enforce them (chapter 02). **Shipped** as storage |
| `source_git`, `source_git_ref`, `source_git_file`, `source_secret_name`, `script_tag` | declared in `rppd.yaml`, read by no code in `rppd` (chapter 02). **Design** |
| `sign` | `json`, reserved in `rppd`'s source for approving a signed body; signing, approving and verifying code on call is on the README's list of planned work. **Not built** |

The one column on this list that `rppd` acts on for testing is `test_level`,
with `test_timestamp` beside it. `checksum` is the closest thing to a deploy
identity and nothing verifies it, so a log row cannot be tied to a version of
the code beyond its time.

The sandbox runtime has `test(level)` too, built the same way: the
definitions, then the call as the test takes its level, with `TOPIC`, `TABLE`
and `SECRET` and no event. **Tested**, in the CI's `monty` job.

## Where the argument fails

**The rollback is `DB`'s alone.** After the test `rppd` calls `rollback` on
the `psycopg2` connection, and on nothing else. An etcd `put` or `delete`, a
ClickHouse insert, an HTTP call and anything else outside that connection keep
their effects; so does a test that calls `DB.commit()` itself. The example's
level 2 puts and deletes a probe key, which is a real write to the node's etcd.
And the deploy path runs a test at least once, and runs it anyway when the row
cannot be read. A test with effects outside `DB` must be written to be
repeated.

**A failed test gates nothing.** `rd_test.rs` writes the log row and the stamp
and stops there: the function keeps taking events, and a failed deploy-time
test is not run again. No source connects a failure to an alert, to a
`notify_q` message the way the breaker's transitions are, or to anything but
the row and the master's log line. Whoever deploys reads the row.

**A hung test is reported and not stopped.** After 60 s, or the cron row's
`timeout_sec`, the log says the test still runs. A CPython test has no time
limit, and while it runs it holds the instance's only test slot, so every
other test waits behind it.

**The body is tested by nothing.** The half of the file that runs on every
event is exercised by no check. No source offers a pattern for testing it -
the example duplicates the body's setup in `test` rather than factoring it
into a `def` both call - so whether that factoring is the answer is the
reader's judgement, not a sourced practice.

**There is no harness outside a running `rppd`.** No source shows a
function's code checked before the `UPDATE` that deploys it: no CI, lint or
staging step for function bodies. The only check this book can describe runs
after the code is live.

**The verdict is per node where the table is.** With `rppd_function` and its
log local to each node, as in the nightly's fixture, the result of a deploy
test is on whichever node was master then, and a change of master tests the
function again on the new one, as T6 shows.

**Nothing times a check.** `took_ms` is recorded per run; no source states how
long a test at any level takes, so this chapter can name the column and not a
number.

## What follows

Chapter 05 owns the state a test deliberately does not touch: the cadence
watch, the circuit breaker and the traffic shaper. The breaker's half of the
deploy path is there - an `UPDATE` of a function's code makes an open breaker
probe at once. Chapter 03 is the namespace a test is handed. Chapters 09
onward are the queues the breaker's notices land in; a failed test sends
nothing to any of them.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `rppd` repository):

- `rppd/README.md` - §Test a function: `test(level)` (the rule, the four
  bullets, the column table, the reload paragraph, the deploy, read and cron
  statements), §python example and §python test example (the sample body),
  §Overall architecture (the master's jobs), §What a function requires of the
  schema, §Circuit breaker, §TODO (signing a body).
- `rppd/rppd/src/py.rs` - `TEST_RUNNER` (`KEEP`, `named`, `literal`,
  `definitions`, `run`), `run_test`, `test_outcome`, `PyContext::test` and
  `PyContext::close`; the unit tests `a_check_runs_test_and_never_the_body`,
  `a_check_fails_on_anything_but_0`,
  `a_check_keeps_literals_and_takes_every_test`,
  `a_check_leaves_its_namespace_empty`.
- `rppd/rppd/src/rd_test.rs` - the module doc, `INSERT_TEST`, `UPDATE_TEST`,
  `STAMP_TEST`, `TEST_STILL_DUE`, `CRON_STARTED`, `CRON_FINISHED`, `SLOW`,
  `test_tick`, `test_still_due`, `test_cron`, `test_fn`, `test_run`;
  `rppd/rppd/src/rd_test_cov_test.rs`.
- `rppd/rppd/src/rd_fn.rs` - `test_due` and its unit test, the reload's update
  of a cached function (code compared, `checksum` copied), `err_msg`,
  `DELETE_LOG`, the `sign` comment; `rppd/rppd/src/cron.rs` - a test job;
  `rppd/rppd/src/rd_config.rs` - `testing`, `test_slots`;
  `rppd/rppd/src/engine.rs` - `new_context`, `Engine::test`.
- `rppd/rppd/src/monty_rt.rs` - `MontyContext::test`, `test_code`,
  `definitions`; `rppd/rppd/src/monty_rt_test.rs`; `rppd/monty.md` - §Built,
  §The sandbox at run time.
- `rppd/rppd/rppd.yaml` - the descriptions of `rppd_function.test_level`,
  `test_timestamp`, `checksum`, `cleanup_logs_min`, the `[rppd-git]` columns,
  `required_version`; `rppd_function_log.test_level`;
  `rppd_cron.column_name`, `timeout_sec`, `test_level`.
- `rppd/rppd/locales/en.yml` - `py.no_test` (`RPPD-E148`), `py.test_code`
  (`RPPD-E149`), `test.passed`, `test.failed` (`RPPD-E170`), `test.context`
  (`RPPD-E171`), `test.busy`, `test.slow`.
- `rppd/test_health_fn.py` (the header, the ladder, the codes); `rppd/test.py`;
  `rppd/test_fn.py`.
- `rppd/examples/README.md` - §Three things these examples encode, §Executor
  notes.
- `rppd/.github/workflows/ci.yml` - the feature matrix, the `monty` job, the
  coverage gate; its run 46928313824 of 2026-12-02. `rppd/e2e/` - no
  `test_level`.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/92e_rppd_test.sh` - the header, T1 to T7, the two branches of T6;
  nightly run `20261204-175924`, suite `topology-py`, 17 passed, 0 failed.
- `topology/92_rppd.sh` - the header (no `rppd_event` in YT Cluster's
  extension); `topology/run_a.sh` - 92e in the server-function scripts.

Earlier chapters this one refers to: chapters 02 and 03 of this part.

External: none.

<!-- nav -->
*[&larr; 4.03 The bindings: `DB`, `CH`, `SECRET`, DataFusion](03-the-bindings-db-ch-secret-datafusion.md) &middot; [up: Part 4](00-part.md) &middot; [4.05 Cadence, circuit breaker, traffic shaper &rarr;](05-cadence-circuit-breaker-traffic-shaper.md)*
<!-- /nav -->
