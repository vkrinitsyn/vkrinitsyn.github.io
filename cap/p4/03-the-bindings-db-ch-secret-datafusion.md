---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "03"
order: 403
title: "The bindings: `DB`, `CH`, `SECRET`, DataFusion"
permalink: /cap/4/03-the-bindings-db-ch-secret-datafusion/
---

# 03. The bindings: `DB`, `CH`, `SECRET`, DataFusion

> Chapter 02 listed what a call is handed. This chapter says what each of those
> names reaches, who decides that it is there, and what stops it from reaching
> further. For most of them the answer is the node: a database connection, an
> etcd client and, where the node is configured for them, a ClickHouse client
> and a DataFusion session are built with an execution context and are the same
> for every function the node runs. One binding belongs to the function:
> `SECRET`, which opens only the names the function's own row lists. The reader
> should finish able to say, for each name, where it comes from and what its
> absence means, write a function that survives a binding that did not connect,
> and say which parts of "what a function must not reach" the platform
> enforces - two - and which it leaves to whoever writes the code.

## A call runs in one namespace, as a module does

Chapter 02 said a call runs the code as the body of a module. In `rppd`'s
source that is literal. For each call it builds one dictionary, puts the
bindings in it, adds `__builtins__` and sets `__name__` to `"__main__"`, and
runs the code with that dictionary as its globals. Three consequences follow
for the code an author writes.

- **A `def` sees the bindings.** A function defined in the code, a lambda, or a
  callable handed to a thread pool resolves `DB`, `ETCD` and the rest at call
  time, as the top-level statements do, and `if __name__ == "__main__":` is
  true. **Shipped**.
- **Nothing in the namespace survives the call.** The dictionary is cleared
  after the run, because the code's own functions hold it as their globals and
  would otherwise keep the connection and the clients alive until Python's
  collector got to them. A module-level cache in the code is built again on
  every call. An imported module is a different matter: it belongs to the
  interpreter, which every call on the node shares, so it stays loaded and so
  does anything stored on it. **Shipped**; the second half is **derived** from
  there being one interpreter.
- **`print` is captured through the process.** With `fn_logging` on, `rppd`
  replaces the interpreter's `sys.stdout` with a capture object for the call
  and reads it back afterwards; it does not put the previous one back. Chapter
  02's ceiling allows several calls at once on one interpreter, so two logged
  calls running together share one `sys.stdout`, and the output of a call
  without `fn_logging` goes wherever the last capture left it. **Derived** from
  the code. `rppd` gives `test(level)` a buffer of its own for this reason - its
  source calls `sys.stdout` the stream "which every call of the process shares".
  A function whose output matters writes it to a table.

## Every binding, and the condition each one is there under

Chapter 02's table said when each name is present. The question this chapter
needs answered is who decides it, and the answer splits the names in two.

| name | built from | decided by | there when |
|---|---|---|---|
| `DB` | `psycopg2.connect` on `rppd`'s own connection URL | the node | always; without `psycopg2` no context is built and no call runs |
| `ETCD` | `etcd3.client` on the node's etcd host and port | the node | the client was built; without the `etcd3` package no context is built |
| `CH` | `clickhouse_connect.get_client` on `ch_url` | the node's configuration | `ch_url` is set, the package imports, the client is built |
| `DF` | `ballista.BallistaSessionContext` on `df_url` | the build and the node's configuration | the `datafusion` feature, `df_url` set, the package imports, the scheduler answers |
| `SECRET` | the function's `secret_names` | the function's row | the column lists at least one name |
| `TOPIC`, `TABLE` | the function's row | the function's row | always |
| `TRIG`, the columns, `KEY`, `VALUE` | the event | the event | per event kind, below |
| `TRACE` | the event and the call's span | the event and the tracer | per event, section 13 |

The first four are built once per execution context, and contexts are pooled
by runtime, not by function: a call takes whichever free CPython context the
node has. So `DB`, `ETCD`, `CH` and `DF` are the node's, identical for every
function on it, and none of them can be granted to one function or withheld
from another. `SECRET` is the exception: it is built for each call from the
row of the function being called. **Derived** from the context pool and
`invoke`.

The event part differs by what fired the call. A row event gives `TRIG` 0 to 3
and one upper-cased name per column it carries, as chapter 02 showed. A message
on an etcd queue is not a row event. It gives `KEY`, the message's key as a
string, passed as if it were a column of that name; `VALUE`, the message's
value as bytes, which the shipped queue example decodes before parsing it; and
`TRIG` = 4, the value `rppd`'s protocol names `dual`. **Shipped**. `rppd`'s
README lists `TRIG` only up to `TRUNCATE` = 3, and its list of names leaves out
`KEY`, `VALUE`, `SECRET` and `TRACE`. A function that branches on `TRIG` must
know about 4, and the only complete statement of the namespace is the code.

## A binding that failed to connect is a name that is not there

Three bindings fail the same way. When the etcd client, the ClickHouse client
or the DataFusion session cannot be built, `rppd` writes one line to the node's
log - `RPPD-E140` for etcd, `RPPD-E141` for the DataFusion/Ballista scheduler,
`RPPD-E142` for ClickHouse - and builds the context without that name. The call
runs. The function meets the absence as a `NameError` at the first use, which
is what its log row records, and the cause is in a different log on the node
that built the context. **Shipped**; `rppd` has a unit test that builds a
context with `ballista` and `clickhouse_connect` absent and etcd refusing, and
runs a call in it.

Two bindings fail the other way. `psycopg2` and `etcd3` are imported without a
fallback, so a node missing either package builds no context at all and runs
no function. **Derived** from the code. The YT Cluster package declares those
two. It cannot declare `clickhouse_connect` or `ballista`: both come from PyPI
only, which `94_clickhouse.sh` in `yt-cluster-lite/tests` gives as the reason the
product documents `CH` as optional. A node that lacks one has no `CH` or `DF`
however it is configured, and a function runs on whichever node `rppd`
dispatches it to, so the package belongs on every node that may run it.

`98_mpp_df.sh` sets out the trap in full for `DF`. Three things have to line up
and each fails separately: the URL setting reaching the running node, the
package importing, and the scheduler answering. A setting that never loaded
leaves `DF` out because `rppd` was given no URL; the other two leave it out
with a line in the log. From inside the function all three look the same. The
test's function therefore records whether `DF` is bound before it does
anything with it:

```python
try:
    ctx = DF
except NameError:
    ctx = None
cur.execute(INS, ("df_bound", "yes" if ctx is not None else "no"))
```

`rppd`'s README does the same for `TRACE` with `'TRACE' in dir()`. The rule
generalises: a function that uses `CH`, `DF`, `ETCD` or `TRACE` tests for the
name first, and says in its own output which one was missing, because the
event log will otherwise show a `NameError` and nothing about why.

## `DB`: one connection, reused, and the transaction is yours to end

`DB` is a `psycopg2` connection, opened when the context is built, on `rppd`'s
own connection URL with the user and password that URL names. Embedded in YT
Cluster, `ytserv` hands `rppd` its own database connection URL, so `DB`
connects as `ytserv`'s database role. **Shipped**; the role is **derived** from
the hand-over.

Chapter 02 gave the rule that follows from reuse: a function that only reads
still ends its transaction, or the connection sits `idle in transaction`
holding locks. Sharing widens it. Because contexts are pooled by runtime, the
connection a call gets was last used by any function on the node, and whatever
that call left on the session is still there: a `SET`, a temporary table, a
prepared statement, an open transaction. **Derived** from the pool. The rule is
therefore to leave the session as it was found - end the transaction, `RESET`
what was set, drop what was created.

How long one connection lives is not something to build on. A context idle for
more than a second is retired the next time the executor finds its queue empty
or the pool full, and the next call builds a new one with new clients. Under
light load a function usually gets a fresh connection; under steady load the
same one lives on. **Derived** from the executor.

The sandbox runtime does this differently, and the contrast shows what CPython
leaves to the author: its `DB` gives the connection back reset after every call,
with the call's uncommitted work rolled back. **Shipped**, in a build YT
Cluster does not use (chapter 02).

## One database, one role: there is no caller inside a function

`DB` reaches one database: the one its `rppd` instance serves. YT Cluster runs
one instance per database that has `rppd`'s tables, and chapter 02 cited the
nightly check that a function in one database's instance runs nowhere else.

Inside that database it acts as one role, the service's. The event that fires
a function carries the table, the operation, the row's columns and the trace;
it does not carry the role that committed the row. A function cannot act as
the writer, and whatever the writer's role was not allowed to see or change,
the function's role may be. **Derived** from what the event carries. Whether a
function's statements meet the cluster's access control, and under which
identity, is answered by no source read for this chapter; it is Part 3's
question.

## `ETCD` is the whole key space, and only convention narrows it

`ETCD` is a plain `etcd3` client on the node's etcd, with no account and no
prefix. `etcds` can check users and roles against `signon`'s accounts when it
is built with that feature; without it the Auth service answers
`unimplemented`, and the cluster build does not turn it on. **Shipped**, as
`etcds`' own documentation states it. So a function can read, write and delete
any key the node's etcd serves to a caller at its address, including keys other
functions, other services and the cluster itself use.

The queue path is the clearest case of convention standing in for permission.
A message is a key under `/q/<name>/producer/<n>`, and the shipped example says
why the shape matters: a key that is not under `producer/` is not delivered as
a message. Nothing stops a function from writing it; it simply never arrives.
The same holds for every naming rule in the key space - a function is expected
to honour it, not held to it.

An `ETCD` limited to key prefixes is the first open item on `rppd`'s list, for
the sandbox: no prefix rule exists to apply yet, and the sandbox's `ETCD`
reaches what CPython's reaches. **Not built**.

## `/secret/` cannot be reached through `ETCD`, and that is the design

Part 3 chapter 05 has the secret mirror: with the store on, `/secret/` is local
to each node, answered to a caller on that node only, and written by `ytserv`
alone, and what it holds is ciphertext. What a function author needs from it is
one line. `ETCD` dials the node's own address, and where that address is a LAN
address the mirror refuses it as not local; where it does reach the mirror, it
reads envelopes it has no key to open. SQL returns names and versions, never a
value. `SECRET` is the only path from a function to a secret's value, by
construction rather than by rule. **Shipped**; the dial-address case is
**derived** from how the client is built.

## `SECRET`: four methods, one column, three refusals

`SECRET` exists only in a call of a function whose `rppd_function.secret_names`
lists at least one name; the column is split on commas and whitespace, and it
holds names, never values. Its methods:

| call | returns |
|---|---|
| `SECRET.get(name)` | the value as `str` |
| `SECRET.get_bytes(name)` | the value as `bytes` |
| `SECRET.check(name, presented)` | `True` when a presented `str` or `bytes` is the secret's value |
| `SECRET.names()` | the names this function may open |

The refusals are distinct, so a function can tell them apart:

| condition | raises | text |
|---|---|---|
| the name is not in `secret_names` | `PermissionError` | `RPPD-E144` |
| no secret store in this host: `rppd` outside `ytserv`, or a `ytserv` without one | `RuntimeError` | `RPPD-E145` |
| the store's own answer: no such secret, or it failed | `KeyError` | the store's message |
| `get` on a value that is not UTF-8 text | `ValueError` | `RPPD-E146`, naming `get_bytes` |
| `check` given something other than `str` or `bytes` | `TypeError` | `RPPD-E147` |

The first three are the policy's, the same whichever runtime a function is in;
the last two are about the call's arguments. The list check happens before the
store is asked, so a name that is not listed is refused without the store
learning that it was requested. **Tested**: `rppd`'s CI run of 2026-12-02 ran
the policy's unit tests - listed, not listed, no store, the store's answer, the
messages - and the Python class's, which call `get`, `get_bytes` and `check`
from Python and catch the `PermissionError` and the `TypeError`, with no
failure.

Who decides what a function may open is Part 3 chapter 05's subject: whoever may
write `rppd_function`, because the code and its list of names sit in one row
that replicates. One consequence belongs here. The list is read from the row as
`rppd` has it loaded when the call starts, so a change to `secret_names` takes
effect when `rppd` reloads the row, on the schedule chapter 02 gave.
**Derived**.

## Rotation: check a presented value, never compare it

Part 3 chapter 05 has a value's rotation from the operator's side. From a
function's side it comes down to one rule. While `ytctl --rotate_key` runs,
`SECRET.get` returns the new value, and `SECRET.check` accepts the old and the
new one until the old one is discarded. A function that authenticates a client
by comparing what the client sent with `SECRET.get` refuses every client still
holding the old value from the moment the rotation starts:

```python
if not SECRET.check("api_key", presented):
    raise PermissionError("bad key")
```

`SECRET.get` exists for the function's own outgoing use - a password it logs in
with - and there the new value is the right one. **Shipped** in `rppd` 0.2.17.

The calls are also signals. Taking the new value with `get`, or a `check` that
matches it, is a use, and the first use starts the clock on discarding the old
value. A function that calls `SECRET.get` on every call whether it needs the
value or not therefore marks the new value used at its first call after the
rotation starts, and the old one goes a fixed interval later whether its
clients have moved or not. **Derived** from what counts as a use. A function
should open a value when it is about to use it.

## What the secret binding was actually measured to do

`yt-cluster-lite/tests/topology/36_skv_rppd.sh` drives `SECRET` end to end on a
cluster: a committed row on an `on_commit_python` table runs a function that
reads the name it lists, and the sink holds the value's SHA-256; a name it does
not list is refused with `PermissionError`; the plaintext is in no table on any
node - not the sink, not `rppd_function_log`, not the configuration table. It
then runs a rotation through a function: both values accepted by
`SECRET.check`, a replaced one and a wrong one refused, the function's match of
the new value counted as the use, the old value refused once its interval has
passed. **Shipped**: the script is public and its own inventory says it is not
in the nightly yet, and this chapter cites no run of it. The tested evidence
for `SECRET` is the unit tests of the previous section.

## `CH`: rows configure it, and the password is not in the URL

Standalone, `CH` comes from `ch_url`, an argument or a configuration key; a
bare `host:port` becomes `http://host:port`. In YT Cluster it comes from two
configuration rows, the node-level `serve_clickhouse` and `clickhouse_url`:
`ytserv` hands `rppd` the URL only on a node with `serve_clickhouse` on.
**Shipped**.

The URL never carries a password. Part 3 chapter 05 has the rule: a password
written into a URL setting is refused where it is used, and the password lives
in the secret store under a name a separate setting holds. On the `CH` side
that means a `clickhouse_url` with a password in it is not handed to `rppd` at
all, so `CH` is not bound, and a URL with only a user binds a client that logs
in as that user with no password - **derived** from what is handed over. A
function that needs the password lists the store secret that holds it in its
own `secret_names`, opens it with `SECRET`, and makes its own client.
**Shipped** as mechanism; no source shows that pattern worked through.

Two mechanisms share the ClickHouse name and are easy to confuse. The table flag
`on_commit_clickhouse` is `ytserv` posting committed rows as `JSONEachRow` from
Rust, with no Python. `CH` is a client inside a function, through a Python
package. Chapter 11 owns the first.

The nightly runs both halves. `94_clickhouse.sh` starts a ClickHouse server,
checks the sink, installs `clickhouse_connect` on the leader, commits a row on
a table whose function calls `CH.command`, and asserts the row the function
wrote. **Tested** in the nightly of 2026-12-04: 11 passed, 0 failed.

## DataFusion: a feature, a package, a scheduler - and a planner inside the function

`DF` is a `ballista.BallistaSessionContext`, which means DataFusion's planning
runs in the client - inside the function. It needs four things: `rppd` built
with the `datafusion` cargo feature, which the YT Cluster build that carries
`rppd` turns on; a scheduler address in `df_url`, normalised to `df://`, set in
YT Cluster through `datafusion_url` and not handed over when the URL carries a
password; the `ballista` package on every node that may run the function; and a
scheduler that answers. **Shipped**.

`98_mpp_df.sh` shows what a planner inside a function can do. Its function
reads the cluster's partition layout for a table from
`yt_info('p:<table>/<n>')`,
extracts each partition to a CSV file and registers it with `DF`, runs one
partial aggregate per partition at once on a thread pool, and compares the sum
of the partials with PostgreSQL's aggregate over the whole table. A layout with
an overlap or a gap would still produce a number, which is why it compares
rather than checks that a number came back. The files are there because an
in-memory table cannot be handed to Ballista's executors, which need a source
they can resolve themselves; in the fixture the scheduler and an executor run
in each node's own container, beside the function. **Tested** in the nightly of
2026-12-04: four partitions of 500 rows, partials of 125250, 375250, 625250 and
875250, their sum 2001000 equal to PostgreSQL's; 14 passed, 0 failed. The test
asserts correctness and times nothing. The engine, the scheduler and where they
run are chapter 12's.

## `TRACE`, `RPPD_RUNTIME`, and two columns that reach nothing

`TRACE` is a W3C `traceparent` string. With a tracer configured, a call is a
span, and `TRACE` is that span's own: a child of the event's trace when the
event carried one - for an `on_commit_python` table, the committing cluster
transaction's - and the root of a trace of its own when it did not. A message
on an etcd queue carries no trace, because `etcds`' key-value record has no
field for one, so a queue-driven call never continues its producer's trace.
Without a tracer, `TRACE` is the event's own `traceparent`, present only when
the event carried one. **Shipped**; the parent-and-root case is **tested** by
the unit test `rppd`'s CI ran on 2026-12-02.

`RPPD_RUNTIME` in the environment is `CPython` here and `RustSandbox` in the
sandbox, so one source can branch on where it runs. It informs and gates
nothing; the runtime column decides, as chapter 02 said. **Shipped**.

Two columns of `rppd_function` look like bindings and are not. `env` is `json`,
which the extension's own comment reserves for a read-only connection pool and
a mapping of configuration names; `sign` is `json`, reserved for approving a
signed body. `rppd` does not read either when it loads a function. Connecting
to more than one database and signing code are both on the README's list of
planned work. **Not built**.

## There is no sandbox: what a function may do is what the process may do

Chapter 02 owns this: a CPython function runs as the `rppd` process, which in
YT Cluster is the node's `ytserv-all`, with no per-call limit. What it means for
the bindings is that they are conveniences, not boundaries. `DB` is a full
connection as the service's role. `ETCD` reaches the node's key space. Nothing
stops the code from importing a client of its own and opening any connection
the host can open - the README's own `TRACE` example posts to a URL with
`requests`. The bindings say what a function is given, not what it can reach.

The sandbox runtime builds the same names as policies in Rust: `DB` on the
node's database and role, reset after each call; `ETCD` over its common calls,
with the same reach as CPython's; `CH` over `http://` only; `DF` to a scheduler
on the same host only. Anything else the code asks of the host is refused.
**Shipped**, and not in the build YT Cluster ships (chapter 02).

## Where the argument fails

**"What it must not" is enforced in two places.** `secret_names` decides what
`SECRET` opens, and the secret mirror refuses a caller that is not on the node.
Everything else in this chapter is convention: a function with `ETCD` has the
node's key space, a function with `DB` has the service's role, and neither can
be narrowed for one function.

**One function's session is the next one's.** Contexts are shared across
functions, so a `SET`, a temporary table or an open transaction left by one
function is on the connection the next call gets, whoever wrote it. Nothing
resets it.

**A correct configuration can still give an unbound name.** Two of the four
clients depend on a package the distribution cannot declare, and three fail by
being absent. The node log says which; the function sees a `NameError`.

**A client lives as long as its context.** No source gives a reconnect or
invalidation policy for a client whose server went away after the context was
built. The only renewal is the context being retired after a second idle.

**The documentation is incomplete.** The README's list of names omits `KEY`,
`VALUE`, `SECRET` and `TRACE`, and its `TRIG` list stops at 3 although a queue
message dispatches with 4.

**Nothing measures a binding's cost.** No source times `SECRET.get`, a
`CH.insert` from a function against `ytserv`'s own sink, or a DataFusion
partial against the PostgreSQL aggregate it is compared with. The DataFusion
test checks a sum.

## What follows

Chapter 04 takes the same namespace into `test(level)`, where a check gets
`DB`, `ETCD`, `DF`, `CH`, `SECRET`, `TOPIC` and `TABLE` and no event, and
whatever it leaves open in `DB` is rolled back. Chapter 05 is the failing
downstream these bindings reach, and the breaker and shaper around it. Chapters
11 and 12 take ClickHouse and DataFusion as subsystems rather than as names in
a dictionary. And what a function's SQL is allowed to see is Part 3's question,
which this chapter cannot answer.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `rppd` repository):

- `rppd/rppd/src/py.rs` - `new_py_context` (each client built, the failures
  logged), `PyContext::invoke` (the namespace, the bindings, the stdout
  capture), the `Secrets` class, `PyContext::test`, the unit tests in
  `skv_tests`; `rppd/rppd/src/py_cov_test.rs` - a context without the optional
  clients.
- `rppd/rppd/src/secret.rs` - the policy, `secret_names`, `SecretError`, and
  its unit tests.
- `rppd/rppd/src/engine.rs` - `pop_context` by runtime;
  `rppd/rppd/src/rd_config.rs` - `reap_contexts`, `TIMEOUT_MS`, the span per
  call; `rppd/rppd/src/rd_rpc.rs` - `message` (`KEY`, `DbAction::Dual`);
  `rppd/rppd-common/src/protogen/rppc.rs` - `Dual = 4`;
  `rppd/rppd/src/rd_etcd.rs` - a message carries no trace;
  `rppd/rppd/src/trace.rs` and its test; `rppd/rppd/src/rd_fn.rs` - `SELECT_FN`
  and the optional columns; `rppd/rppd/src/arg_config.rs` - `ch_url` and
  `df_url`; `rppd/rppd/locales/en.yml` - `RPPD-E140` to `RPPD-E147`;
  `rppd/rppd/Cargo.toml` - the `datafusion` and `tracer` features.
- `rppd/README.md` - §variables - kwargs, §ClickHouse client `CH`, §Secrets
  `SECRET`, §DataFusion / Ballista client, §Runtime, §Tracing, §TODO.
- `rppd/examples/README.md` - §Three things these examples encode;
  `rppd/examples/fn1_src_to_queue.py`, `fn2_queue_to_clickhouse.py`.
- `rppd/monty.md` - §CPython (pyo3) and Monty side by side, §The same
  services, §The services in the sandbox, §Open, §Decided; `rppd/TODO.md`.
- `rppd/rppd-pg-c/pg_setup.sql` - `env` and `sign` reserved.
- `rppd/release-notes/0.2.17.md` - `SECRET.check`; `0.2.23.md` - a connection
  URL's user and password.
- `rppd`'s `ci` workflow, run of 2026-12-02 - the unit tests of `secret.rs`,
  `py.rs` and `trace.rs`.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/98_mpp_df.sh` - the header's three failures, the checks;
  `topology/98_mpp_df.py` - the bound check, the layout, the partials;
  nightly run `20261204-175924`, suite `topology-py`, 14 passed, 0 failed.
- `topology/94_clickhouse.sh` - the header's two mechanisms, the PyPI-only
  package, the `CH` check; same run, 11 passed, 0 failed.
- `topology/36_skv_rppd.sh` - R1 to R10; `topology/README.md` - its inventory
  line, not in the nightly.

Public (the `etcd` repository): `etcd/agent.md` - §Supported API (Auth),
§In YT Cluster (the secret mirror), §Auth - not adopted yet.

Internal, read for mechanism and not reproduced: `ytserv`'s hand-over of its
configuration to `rppd` (the connection URL, `serve_clickhouse`,
`clickhouse_url`, `datafusion_url`, a URL with a password not handed over) and
its build of `rppd`; the secret store's design on who may read a value and why
the `ETCD` client is not the path.

Earlier chapters this one refers to: Part 3 chapter 05 (the secret mirror, the
grant, rotation, the URL rule), chapter 02 of this part.

External: none.

<!-- nav -->
*[&larr; 4.02 Server functions: Python next to the data](02-server-functions-python-next-to-the-data.md) &middot; [up: Part 4](00-part.md) &middot; [4.04 Testing a function, and `test(level)` &rarr;](04-testing-a-function-and-test-level.md)*
<!-- /nav -->
