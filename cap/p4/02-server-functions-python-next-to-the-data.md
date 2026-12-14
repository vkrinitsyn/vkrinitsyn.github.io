---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "02"
order: 402
title: "Server functions: Python next to the data"
permalink: /cap/4/02-server-functions-python-next-to-the-data/
---

# 02. Server functions: Python next to the data

> Chapter 01 gave `rppd` a line in a table: functions and schedules are rows,
> mastership is a row, delivery is at least once. This chapter opens the line
> up. A server function is a row in a table `rppd` defines; a change to a row of
> another table, or a message on a queue, fires it; the function gets a database
> connection and a handful of names, and runs in an interpreter inside the
> node's own process. There are two ways an event reaches it, and they are not
> the same contract: standalone, a row trigger fires inside the writing
> transaction; in YT Cluster there is no such trigger, and the event is sent
> after the cluster commit. The reader should finish able to register a
> function, say which path fires it and what that path guarantees about the row
> it is told about, name everything a call is handed, and say what a function
> demands of the schema - including the part of that demand which nothing yet
> enforces.

## A function is a row, and its tables come from one file

`rppd`'s whole state is five tables. A function's definition does not live in a
file on a node, a deployment manifest or a separate registry.

| table | one row is |
|---|---|
| `rppd_config` | a node: its address, a readable name, `max_db_connections`, and the `master` flag |
| `rppd_function` | a function: its code, the table or queue that fires it, its topic, and the switches for logging, retries, the breaker and the shaper |
| `rppd_function_log` | one call, when the function has `fn_logging` on |
| `rppd_cron` | a recurring invocation of a function, or a cadence watch on a queue |
| `rppd_function_state` | a function on one node: its breaker's state and its shaper's current limit |

The tables have one definition, `rppd.yaml`, a SchemaGuard schema in the `rppd`
repository. At startup `rppd` applies it to an existing install: missing tables
and columns are added, nothing is dropped, triggers are left to the extension,
and a difference that would need something destroyed is skipped. The file's own
rule is that absence means unchanged - a column an installed database has and
the file does not mention is left alone - so a newer `rppd` against an older
database adds what is missing and touches nothing else. There is no hand-written
`CREATE` or `ALTER` in `rppd`. **Shipped**.

In YT Cluster the same file does the creating. With `serve_rppd` on, `ytserv`
builds the tables from `rppd.yaml` in the database `rppd` uses - tables and
columns, never a trigger. `serve_rppd` is off by default, deliberately: a node
does not start executing code that some tool wrote into a table until an
operator says it may. The nightly asserts on all seven nodes of its docker
fixture that the five tables exist, using a column only `rppd.yaml` declares,
`secret_names`, as the witness that the schema file made them. **Tested** in the
nightly of 2026-12-04.

## Two dispatch paths, and the cluster build has only one

How an event gets from a changed row to a function depends on which build is
running, and the difference is the most important thing in this chapter.

**Standalone `rppd`** ships a PostgreSQL extension in C, `rppd-pg-c`, which
provides a trigger function, `rppd_event()`, and status functions,
`rppd_info()`. The operator puts the trigger on the table:

```sql
CREATE TRIGGER src_event AFTER INSERT OR UPDATE OR DELETE ON src
  FOR EACH ROW EXECUTE PROCEDURE rppd_event();
```

The trigger runs inside the writing transaction and sends the event over gRPC to
the `rppd` master. `rppd`'s own four tables carry the same trigger, which is how
a running service learns within seconds that a function or a node row changed.
Setting `rppd.node = 'local'` in a session turns trigger processing off, for
local development. **Shipped**; the extension, two `rppd` processes and a
function fired by this trigger are run by `rppd`'s own end-to-end workflow.
**Tested** in its run of 2026-12-04.

That trigger is part of the write. When the master cannot be reached, the
trigger fails the statement that fired it, so an event is never lost silently -
and a write to a table with an `rppd_event()` trigger is therefore only as
available as the `rppd` master. The one exception is `rppd_config` itself, whose
events only inform the nodes: one not delivered is a warning, so a node can
still take the master role over from a stopped master. **Shipped** in `rppd`
0.2.23.

**YT Cluster** has no `rppd_event()`. Its extension, `ytpgc`, exports
`yt_complete`, `yt_info`, `yt_synchronize`, `yt_diff_apply` and their
companions, and no `rppd` trigger. The event comes instead from a per-table
flag, `on_commit_python`, in the table's configuration row. `ytserv`'s comment
on the flag is the design in one line:

> Use this flag instead of RPPD trigger for every row, so data will be available

After the cluster commit of a table with the flag, `ytserv` turns the committed
row into an event - the table, the operation, the row's columns and, with
OpenTelemetry on, the committing transaction's trace - and hands it to the
`rppd` it embeds. The commit does not wait for the function. The nightly sets
the flag with `ytctl --encode-table-cfg 'on_commit_python'`, commits one row,
and asserts that the function ran and wrote its marker. **Tested** in the
nightly of 2026-12-04.

So `rppd`'s README describes the standalone product, and the cluster product is
the other path, as chapter 01 says: a trigger on the target table is the
first, a hand-over after the commit is the second, and everything below says
which one it is about.

## The row is visible, because the commit already happened

Chapter 01 left a wart behind for this chapter: `rppd`'s README warns that
selecting the row by its id from inside an `INSERT` trigger can find nothing,
because depending on the isolation level the row may not be visible yet, and
suggests sleeping a second at the top of the function. That is a property of the
trigger path. The event is sent from inside a transaction that has not
committed, so a function on another connection that reads quickly enough reads
the database as it was before the write.

The on-commit path answers it by construction: the event is sent after the
commit, so on the node that committed, the row is there to be read. It is
narrowed rather than removed. The function runs on the `rppd` master, which in
YT Cluster is the cluster leader, and the leader need not be the node that took
the write. A committed row reaches the other nodes by the cluster's apply, and a
function that reads it on a node whose apply has not landed yet finds nothing.
The pipeline test's first function is written for exactly that, and checks
rather than assumes:

```python
if len(rows) == 0:
    # the cluster commit landed but this node has not materialised the row yet
    print("fn1: no row for ID", ID)
```

A function on this path is told about a row; it is not handed a guarantee that
the row is visible where it runs. **Shipped**, as the test's own code.

Two consequences follow from the event being sent after the commit, and no
source says either in a sentence. A function that fails cannot roll back the
write that fired it: that transaction is over before the function starts. And
the function's own writes are a separate transaction, on its own connection,
that commits or not on its own. **Derived** from where the event is sent.

## What a call is handed, and what it is not

A call runs the function's code as the body of a module: the names below are its
globals, the code's own `def`s see them and its imports, and the namespace is
cleared after the call. The README lists most of them; the complete set is in
`rppd`'s source (`py.rs`, where a call is invoked), and this table is read from
there.

| name | what it is | when it is there |
|---|---|---|
| `DB` | a `psycopg2` connection to the node's database | always |
| `TOPIC` | the function's `topic` | always |
| `TABLE` | the function's `schema_table` | always |
| `TRIG` | the operation: `UPDATE` 0, `INSERT` 1, `DELETE` 2, `TRUNCATE` 3; a call fired by a queue message gets 4 (`dual`) | always |
| one name per column the event carries, upper-cased | that column's value - `ID` for a key column `id` | when the event carries columns |
| `VALUE` | the event's value | when the event carries one |
| `ETCD` | an `etcd3` client on the node's etcd | when it connects |
| `CH` | a `clickhouse_connect` client | when ClickHouse is configured and reachable |
| `DF` | a Ballista session context | in a build with the `datafusion` feature, with `df_url` set |
| `TRACE` | the call's own W3C `traceparent` | when the committing transaction carried a trace |
| `SECRET` | the secret store, for the names in `secret_names` | when the function lists any |

The code also reads its runtime from the environment,
`os.environ['RPPD_RUNTIME']`, which is `CPython` here. A `print` goes to
`rppd_function_log.output` only when the function has `fn_logging` on; without
it, standard output is not captured. **Shipped**; the list is **derived** from
the source, because no document carries all of it.

`CH`, `DF` and `SECRET` are chapter 03's: what each reaches and what it must
not. Three gaps belong here. No source says what a composite or non-integer key
does to the upper-cased names beyond the loop that makes them. `TRIG = 3` is
`TRUNCATE` in the README's list, but a row trigger cannot fire on `TRUNCATE` and
the on-commit path is per row, and no source shows a truncate reaching a
function. And a call is not handed the row: it is handed the columns the event
carries and a connection, and reads anything else itself.

## `schema_table` decides what fires a function, `topic` decides what queues behind it

Registration is four columns of `rppd_function`, and `rppd.yaml` describes each.

| column | means |
|---|---|
| `schema_table` | the table whose events fire the function; a leading `/` makes the row an etcd watcher instead |
| `topic` | empty: one queue per table; `.column`: one queue per value of that column; any other name: a shared global queue |
| `queue` | default true: consecutive events of the same topic run in order |
| `priority` | default 1: the order among the rest |

The pipeline test registers both forms side by side:

```sql
INSERT INTO public.rppd_function
  (code, checksum, schema_table, topic,
   verbose_debug, fn_logging, cleanup_logs_min)
  VALUES (:'code', 'na', 'public.bench_src', '.id', true, true, 100);
INSERT INTO public.rppd_function
  (code, checksum, schema_table, topic,
   verbose_debug, fn_logging, cleanup_logs_min)
  VALUES (:'code2', 'na', '/q/analytics', '', true, true, 100);
```

The first fires on events of `public.bench_src`, and `.id` gives each row its
own line, so two events for one row run in order and events for different rows
do not wait on each other. The second watches the etcd queue `/q/analytics`: the
first function puts a message there, and the queue's delivery fires the second.
**Shipped**; the chain is chapter 08's.

The topic is the ordering contract. `.id` orders per row; an empty topic
serialises every event of the table; a shared name serialises every function
that uses it. A function whose topic is wider than it needs is slower than it
has to be, and one whose topic is narrower than its writes assume runs two
events for the same thing at once.

## Where it runs: one instance per database, and a master that is a row

`rppd` elects nothing. Its architecture note says the master is whichever node
manages to mark itself master in the configuration table, and the table makes
that a constraint rather than a contest: `master` is `true` or NULL with a
unique index, so a second `true` is a constraint violation. Only the master runs
scheduled jobs; the other nodes keep their schedules moving, so a new master
does not fire jobs it missed. Standalone, the master runs an event or forwards
it to another node, and when the master stops, another node takes the role over.
`rppd`'s end-to-end workflow starts a second node, stops the first, and asserts
that the second took the master role and ran a write through it. **Tested** in
its run of 2026-12-04.

Embedded in YT Cluster, nobody writes `rppd_config` by hand. On every heartbeat
`ytserv` mirrors the cluster's roster into it, one row per node keyed by its
host and named by its UUID, sets `master` on the cluster leader's row, and tells
each node's running `rppd` whether it is the master, so a handover is followed
without a restart. A forever spare is left out of the roster and consumes no
queue: it writes nothing, so a function run there could record nothing. The
nightly asserts six roster rows for the six nodes that are not spares, the spare
absent, and exactly one master. **Tested** in the nightly of 2026-12-04. The
pipeline test's notes record one forced change of leadership moving `master` to
the new leader within 15 s; that is one observation, not a bound.

A node that is not in `rppd_config`, or a table with no master, refuses every
event with `RPPD-E122 not started: still starting, or this node has no row in
rppd_config, or no master is set there`. Standalone, that is the first error a
new install meets; embedded, the roster sync is what prevents it.

YT Cluster runs one `rppd` per database that has `rppd`'s tables, each with its
own queues under `/q/<database>/` for a database that is not the default one,
and the cluster leader as the master of each. `yt_info('U')` names, per
database, the master its instance runs on. The nightly's cross-database script
lists a second users database for `rppd`, and asserts that `ytserv` created the
tables there on every node, every node started an instance for it, its function
ran once on the leader in its own instance, and the other database's instance
ran nothing for it. **Tested** in the nightly of 2026-12-04.

## Deploying a function: the code is pasted, the commit columns wait

A function is deployed by writing its row. `code` is the Python body and stays
`NOT NULL`, so a row that has not got its code yet and a row that is
deliberately empty can never be the same state. `checksum` is the body's sha256,
and `rppd` refreshes its cached copy when it changes; the tests write `'na'`
because each row is new. **Shipped**.

`rppd` notices a change of its tables within seconds when the extension's
triggers tell it, and reloads every table whole once a minute regardless - for a
writer that commits after those ticks, and for YT Cluster, whose tables have no
such trigger. A function written into a running cluster is therefore picked up
within the minute. The nightly does not wait for that: it restarts every node
after registering. **Shipped**.

`rppd.yaml` also declares where a body could come from instead of being pasted:
`source_git`, `source_git_ref` (NULL is the remote's moving `HEAD`, so pin it
for anything that matters), `source_git_dir`, `source_git_file`,
`source_git_depth`, `source_secret_name` - a name in the secret store, never a
value, because `rppd_function` replicates and a password in it is published to
every node - and `script_tag`, the commit the code was installed from, written
by the cluster. The columns exist on every install. Nothing in `rppd` or
`ytserv` reads them: neither fetches a body from git, and no node writes
`script_tag` for a function. **Design**. Today a body reaches the row by being
pasted into it, as every test does with psql's `\set code` and a file.

A function can carry its own check, `test(level)`, which runs once on deploy
and on a schedule; it does not hold the function's events back while it runs.
That is chapter 04.

## `required_version`: what a function demands of the schema

A function is code against tables, and the tables have versions. `rppd_function`
carries two columns that say which schema the body was written for, and a third
that says which of them a deploy must meet.

| `required_version` | a deploy must meet |
|---|---|
| NULL | nothing |
| `V` | `min_schema_version`: the database's version from its `V` scripts |
| `R` | `schema_git_tag`: `R` scripts are repeatable and their content can differ within one version, so the tag says which ran |
| `B` | both |

The `R` row is the reason the second column exists. A version is ordering: 41 is
after 40, and "at least 40" is a meaningful demand. A repeatable script changes
without the version moving, so a body written against one revision of a view or
a function can meet the version and still find the wrong definition. A tag is
identity, not ordering, and the only demand it supports is "exactly this one".

Who enforces it is the open seam. `rppd`'s README says it keeps these columns
and reads none of them, and that forcing them is up to the deploy; the column's
description in `rppd.yaml` says an unmet `min_schema_version` means the function
is not installed, with the reason in `rppd_function.error`. The README describes
the code: `rppd` stores `required_version` and reads nothing from it, and no
component in the sources read for this chapter checks it. **Shipped** as
storage; the refusal is **design**, and who should refuse a mismatch is Part 2
chapter 15's question.

The `error` column the description points at does carry one refusal today: a
function whose runtime this `rppd` is not built with, which is the next-but-one
section.

## The execution log, and the error a node without its row gives

`rppd_function_log` is the operator's window into a call, and it is closed by
default: a row per call is written only for a function with `fn_logging` on.

| column | carries |
|---|---|
| `node_id`, `fn_id` | where and what ran |
| `trig_value`, `trig_type` | the event: its columns as JSON and its operation |
| `started_at`, `took_ms` | when it started and how long it took; `took_ms` stays NULL until the call ends |
| `output` | what the call printed |
| `error_msg` | the exception, when it raised |
| `test_level` | NULL for a call; set for a `test(level)` run |

`cleanup_logs_min` purges a function's rows after that many minutes, and only
applies with `fn_logging` on; 0 keeps them. A logged event whose `took_ms` is
still NULL - one the breaker of chapter 05 is holding - is run again after a
restart, so the log is also where an unfinished call survives one. **Shipped**.

The nightly turns `fn_logging` on precisely to get a witness that does not
depend on the function's own code: after the commit it asserts both the sink row
the function wrote and a log row whose `error_msg` is empty. **Tested** in the
nightly of 2026-12-04.

The log has one blind spot worth knowing first. An event refused before any call
- the `RPPD-E122` of the previous section - is refused for every function alike,
and the message names three possible causes rather than one. Read `rppd_config`
before reading the function.

## CPython is the process; the sandbox is another build

A function with `runtime = 'CPython'`, the default, runs in CPython through
pyo3: the full language, the host's Python version, its standard library and its
pip packages. There is no sandbox. In `rppd`'s own words, a function runs as the
`rppd` process - and embedded in YT Cluster, that process is the node's
`ytserv-all`. There is no per-call limit on time or memory; the breaker and the
shaper of chapter 05 count failures and calls, and neither stops one.
**Shipped**.

Two operating consequences follow. Packages are the interpreter's, installed
system-wide - `sudo python3 -m pip install psycopg2-binary etcd3
clickhouse_connect`, in the pipeline test's instructions, not a virtual
environment - and no source says how a cluster keeps them in step across nodes,
or what a node missing one does to a function registered everywhere. And the
boundary for what code runs is who may write `rppd_function`: its GRANTs decide.
Signing a body, approving it and verifying it on call is on `rppd`'s list of
planned work, and the `sign` column that exists in `rppd.yaml` has no
description and nothing reading it. **Not built**.

The other runtime is `RustSandbox`: Monty, a Python 3.14 subset written in Rust,
run in separate worker processes. `rppd` 0.2.22, on crates.io, builds it behind
the `monty` feature, off by default. A sandboxed call gets the same names as a
CPython one, with `DB`, `ETCD`, `CH` and `DF` as Rust objects that implement the
common part of each client; any other OS call - a file, the network - is
refused, and its time, memory, workers, output and result size are limited from
`RPPD_MONTY_*` (30 s and 256 MB by default). The worker runs as `rppd`'s own
user with its environment cleared, so Monty's isolation is the boundary.
**Shipped**; `rppd`'s end-to-end workflow runs a sandboxed function fired by the
trigger. **Tested** in its run of 2026-12-04.

It runs beside CPython rather than replacing it: Monty loads no pip packages, so
a function that needs `psycopg2` beyond the common part, `etcd3`'s watch, or
`ballista`'s DataFrame API stays on CPython. The column decides, not the code,
so an author cannot opt out of the sandbox from inside a function, and a row
whose runtime the loading `rppd` does not have is held back - not loaded,
`RPPD-E175` or `RPPD-E176` in `error` - until a build that has it loads it.
**Shipped**.

In YT Cluster, today, that is where it stops. `ytserv-all` builds `rppd` with
CPython and without `monty`, so a `RustSandbox` row there is held back with
`RPPD-E175`. **Derived** from its build. Packaging the worker and choosing the
embedded master by the runtimes a node has are open items on `rppd`'s own list.
**Not built**.

## The ceiling is `max_db_connections`, and the GIL sits under it

A call needs a context of its runtime, and a CPython context holds a database
connection. `rppd_config.max_db_connections`, default 10, is how many a node may
hold. A call that finds none free and the node at that count is put back in its
queue and driven again later; nothing is dropped, and nothing runs past the
count. So the number of calls running at once on a node is bounded by
`max_db_connections`, and from outside, a node at that ceiling looks like a slow
queue. It is not a queue problem. **Derived** from the executor's code.

Under that ceiling is one interpreter. CPython calls of every function on a node
share it, and their Python code queues on the GIL, so more connections do not
buy more Python. **Shipped**, as `rppd`'s own comparison of the two runtimes
states it.

The call itself runs synchronously, and `rppd` runs it with `block_in_place`,
which hands the rest of the async runtime to another thread for the duration. On
a one-core node that is the difference between one long function and a node that
stops answering gRPC, pings and applies while it runs. **Shipped**.

One rule follows from connection reuse, and it is the one a new function breaks
first. `psycopg2` opens a transaction on the first `execute`, and `rppd` gives
the same connection to the next call, so a function that only reads must still
end its transaction - `DB.commit()` or `DB.rollback()`. Without it the backend
sits `idle in transaction` holding `ACCESS SHARE` on whatever it read, which
blocks `TRUNCATE` and DDL on that table indefinitely. Both pipeline functions
commit after reading, with the reason in a comment. **Shipped**, as documented
by the examples.

Per function, the shaper's `max_parallel` sets a lower ceiling inside this one.
That is chapter 05.

## What is tested

Two public suites run server functions, one per dispatch path.

| what | where | run read |
|---|---|---|
| the extension, `rppd.yaml` applied at start, the master taken; an `INSERT` and an `UPDATE` running a CPython function through the trigger; a sandboxed function; a cron job firing the function and recording its start and end; a second node joining and taking over when the master stops | `rppd`'s `e2e/run.sh`, checks R1-R5 | the crate's `e2e` workflow, 2026-12-04: 13 passed, 0 failed |
| the five tables from `rppd.yaml` on every node; the roster `ytserv` wrote, without the spare; exactly one master; a committed row on an `on_commit_python` table running the function on the leader; a log row with no error; a Python 3.12 standard library beside the vendored `libpython3.12` | `yt-cluster-lite/tests/topology/92_rppd.sh`, in the nightly's `topology-py` suite | nightly of 2026-12-04, YT Cluster 1.21.11 for PostgreSQL 18, seven-node docker fixture: 11 passed, 0 failed |
| `rppd`'s tables in a users database; one instance per database, its function run once on the leader and nowhere else | `yt-cluster-lite/tests/topology/25_cross_db.sh`, checks 4 and 13 | same run: 185 passed, 0 failed |

The last check of the second row is there because a shared library is not an
interpreter. `ytserv-all` links `libpython3.12`, which the package vendors;
`Py_Initialize` needs the standard library as well, starting with `encodings`,
and without one every function fails before its first line. The check finds it
on the fixture's image, where the operating system supplies it.

What none of them measures is the subject of this chapter's next section, and of
the latency claim chapter 08 carries: nothing times a commit-to-function
dispatch or a call's overhead, and no nightly check counts dispatches against
commits under concurrent writers.

## Where the argument fails

**The on-commit path has missed rows under concurrent writers.** The pipeline
test's notes record a run on 2026-09-15 - `ytserv` 0.14.0, the three-node lab,
`cluster_commit = half`, `pgbench -c 2 -j 2 -t 10`, one `INSERT` per transaction
- in which 20 rows committed and only 13 fired `on_commit_python`. Every one of
the 13 then went through the etcd queue, was dispatched, acknowledged, executed
and landed in ClickHouse: the shortfall is upstream of the queue and of `rppd`,
in the cluster's on-commit notification. Serial inserts do not show it; the same
notes record runs of 30, 26 and 20 calls with no errors without saying which
were concurrent, and list the concurrent gap as open. No nightly check counts
dispatches against commits, so a fix would not be visible either. Until one
does, a function on this path is not a function on every committed row.

**A commit every node took part in may not fire at all.** The on-commit events
are sent from the step that applies a commit to the nodes outside it, and that
step returns early when there are none. Read in the code, not seen in a run; a
table whose commit party is the whole cluster is the case to test before relying
on the flag.

**The trigger path couples the write to `rppd`.** Standalone, a write to a fired
table fails when the master cannot be reached. That is the price of not losing
events, and it means the function runtime is in the write path of every table it
watches.

**Mastership by row leaves a gap, not a double.** A new master does not fire the
scheduled jobs it missed, so a handover is a window in which a job does not run.
Its length is how long the role takes to move - one 15 s observation embedded,
unmeasured standalone - and nothing records which firings fell into it.

**Delivery is at least once.** With `max_attempts` set, a failed event is
retried, and an etcd message is acknowledged once the event succeeded, went to
the dead-letter queue, or - with no dead-letter queue set - failed its last
attempt and was logged (chapter 05). A function with retries must be
idempotent.

**CPython is the node.** A function can read the node's files, open its sockets,
hold its memory and stop it, as the process it runs in. The sandbox exists and
is tested, in a build YT Cluster does not ship yet. Until it does, "Python next
to the data" in the cluster is Python inside the data's server, for code whoever
may write `rppd_function` has written.

**And a package can make the runtime absent.** A deb that vendors `libpython`
without a standard library cannot run a single function. That is a packaging
property rather than a design one, which is why the nightly checks it on every
run.

## What follows

Chapter 03 is what a call can reach - `DB`, `CH`, `SECRET` and DataFusion - and
what it must not. Chapter 04 is `test(level)`: the check that runs a function's
definitions and never its body, on deploy and on a schedule. Chapter 05 is the
cadence watch, the circuit breaker and the traffic shaper, around a function
whose downstream keeps failing. Chapter 08 is the latency claim this part makes
for the queue path, and what of it is measured. And who refuses a function whose
`required_version` the schema does not meet is Part 2 chapter 15's question, not
this one's.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `rppd` repository):

- `rppd/README.md` - §Overall architecture (mastership by a row, the master's
  jobs), §Usage (the `INSERT` visibility note), §Python samples (the kwargs
  list, the test function and the trigger), §Runtime: CPython or the sandbox,
  §What a function requires of the schema, §Circuit breaker (`took_ms` NULL
  rerun after a restart, at-least-once), §Tracing (`TRACE`), §Schema, §TODO
  (signing a body), §Test a function (the reload within seconds and every
  minute).
- `rppd/rppd/rppd.yaml` - the header (one definition, absence means unchanged),
  and the column descriptions of `rppd_config`, `rppd_function` (`code`,
  `checksum`, `schema_table`, `topic`, `queue`, `priority`, the `[rppd-git]`
  columns, `min_schema_version`, `schema_git_tag`, `required_version`, `error`,
  `runtime`, `max_attempts`), `rppd_function_log`, `rppd_cron` and
  `rppd_function_state`.
- `rppd/rppd/src/py.rs` - `PyContext::invoke`, the names bound for a call;
  `rppd/rppd/src/rd_config.rs` - the executor at `max_db_connections`,
  `respawn_drive`, `block_in_place`; `rppd/rppd/src/rd_fn.rs` - the log
  statements; `rppd/rppd/locales/en.yml` - `RPPD-E122`, `RPPD-E175`,
  `RPPD-E176`; `rppd/rppd/Cargo.toml` - the `python`, `monty` and `lib-embedded`
  features.
- `rppd/monty.md` - the side-by-side table, §Built, §The sandbox at run time,
  §Open; `rppd/TODO.md`.
- `rppd/rppd-pg-c/README.md` - `rppd_event()`, `rppd_info()`, `rppd.node =
  'local'`.
- `rppd/examples/README.md` - §Three things these examples encode, §Executor
  notes.
- `rppd/release-notes/0.2.19.md` (`required_version` stored only, reloads),
  `0.2.22.md` (the runtime column, the sandbox), `0.2.23.md` (the trigger's
  failure on an unreachable master and its exception for `rppd_config`);
  crates.io lists 0.2.22 (2026-12-01) and 0.2.23 (2026-12-02).
- `rppd/e2e/run.sh` - R1 to R5; the `e2e` workflow's run of 2026-12-04, 13
  passed, 0 failed.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/92_rppd.sh` - the header (which dispatch path, `serve_rppd` off by
  default, the tables created by `ytserv`), R0, the roster, the spare, one
  master, the commit and its sink and log rows, the standard-library check;
  nightly run `20261204-175924`, suite `topology-py`, 11 passed, 0 failed.
- `topology/25_cross_db.sh` - checks 4 and 13 (one `rppd` per database); same
  run, 185 passed, 0 failed.
- `pipeline/README.md` - §Running it (system-wide packages), §Results
  (2026-09-15, with its conditions), §Verified lossless, §Still open, §Three
  traps (the roster sync, the 15 s handover, the read-only transaction);
  `pipeline/02_register.sh`; `pipeline/fn1_src_to_queue.py`.

Internal, read for mechanism and not reproduced: `yt-cluster/combined-config.md`
on one `rppd` per database, `serve_rppd` and `rppd_schema`, and `yt_info('U')`;
`ytserv`'s on-commit dispatch, its roster sync and its build of `rppd`;
`yt-cluster/llm/llm2.md` on the on-commit events and a commit party of every
node, a code reading.

External: none.

<!-- nav -->
*[&larr; 4.01 The glue moved into the database](01-the-glue-moved-into-the-database.md) &middot; [up: Part 4](00-part.md) &middot; [4.03 The bindings: `DB`, `CH`, `SECRET`, DataFusion &rarr;](03-the-bindings-db-ch-secret-datafusion.md)*
<!-- /nav -->
