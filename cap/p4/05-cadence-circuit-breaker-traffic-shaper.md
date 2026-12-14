---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "05"
order: 405
title: "Cadence, circuit breaker, traffic shaper"
permalink: /cap/4/05-cadence-circuit-breaker-traffic-shaper/
---

# 05. Cadence, circuit breaker, traffic shaper

> Chapters 02 to 04 ran a function and asked whether it worked. This chapter is
> about the function that keeps not working: a downstream that is down, one that
> is slow, and a producer that has stopped sending. `rppd` has three mechanisms
> for these, all per function and all off by default - a cadence watch that
> notices a queue gone quiet, a circuit breaker that stops calling a function
> that keeps failing and holds its events instead, and a traffic shaper that
> limits how many calls of a function run at once and how often. The reader
> should finish able to configure each one, say where a held event waits and
> what survives a restart, read the transitions from a queue and the state from
> a row, and say which parts of the adaptive limit were checked on a cluster and
> which only in unit tests.

## What a failing pipeline costs with none of this configured

Every column this chapter introduces defaults to off, and a function left at the
defaults behaves as follows. When a call raises, the exception goes to the
function's log row - with `fn_logging` on - and to the node's log, and the event
is done with. An etcd message that fired the call is acknowledged, which deletes
it from its queue, whatever the result. The next event of the function runs as
if nothing had happened. There is no retry. **Shipped**: `rppd.yaml` describes
`max_attempts = 0` as "the error is recorded and the event is done", and the
dispatcher acknowledges on that path.

So a downstream that is down for ten minutes costs every message handed to its
function in those ten minutes. The log rows record each one, and nothing runs
any of them again.

Nothing limits one function against another either. The bound on a node is
chapter 02's `max_db_connections`, the number of Python contexts it may hold;
the brake inside a function is `queue`, one event at a time per topic. A
function whose topic gives each row its own line, and whose downstream slows
down, takes a context for every event that arrives until it holds all of them,
and every other function on the node then waits behind it. **Derived** from the
executor: no other limit is consulted before a call.

## Cadence watches the producer, the breaker the consumer, the shaper the node

Each mechanism answers a different failure, and they share almost nothing but
the way they report.

| mechanism | the failure | configured on | evaluated by | off when |
|---|---|---|---|---|
| cadence | a producer stopped: nothing fails, nothing runs | a row of `rppd_cron` with `cadence = true` | the master, every 5 s | no such row |
| circuit breaker | a function's calls keep failing | columns of `rppd_function` | each node that runs the function | `breaker_fails = 0` |
| traffic shaper | too many calls of a function at once, or too often, for what it calls | columns of `rppd_function` | each node that runs the function | `max_parallel = 0` and `rate_per_sec = 0` |

All three are code in `rppd`, in the version on crates.io, 0.2.23, which is also
the commit the nightly run read below built into YT Cluster. **Shipped**. They
cover `rppd` functions and nothing else: a path of `ytserv`, the ClickHouse
sink in `ytserv`, or the `ch:` queue in `etcds` (chapter 11), is not a function
and has neither a breaker nor a shaper.

## What holds once configured: held is not lost, and no pipeline stalls another

The mechanisms keep five rules. The first one has a condition attached that the
rest of the chapter keeps returning to.

**A held event is not dropped.** A trigger fires after its commit and cannot be
refused, so the breaker and the shaper can only delay an event, never turn it
away; where a held event waits, and what of it survives a restart, is the
breaker's section below. **Shipped**. What is protected is the held event. The
event whose call failed is another matter: with `max_attempts` at 0 it is
acknowledged and gone, as in the first section, so "nothing lost" is a property
of a function configured for it, not of `rppd`.

**One function never stalls another.** An event that may not run yet waits in
its own function's breaker or shaper, outside the loop that picks the next
event, so the next function's events run. **Tested**: in the nightly run below,
a function capped at two calls per second built a backlog while a third
function's messages all ran at once.

**State lives in the database.** Each node writes its own rows of
`rppd_function_state` for the breaker and the shaper; cadence keeps its state in
the `rppd_cron` row. Both are readable with SQL and read back after a restart.
**Shipped**.

**The schema comes from one file.** Every column is declared in `rppd.yaml`, and
`rppd` applies it at startup to an existing install with SchemaGuard: what is
missing is added, nothing is dropped. **Tested**: the breaker's nightly script
creates `rppd`'s tables without the columns, and its first restart added the
seven breaker columns and `rppd_function_state` on every node; the shaper's
script found its six columns on every node.

**Off unless configured.** A function with the columns at 0 or NULL passes both
gates without stopping, and without the columns in the table both stay off. That
is the first section's behaviour, kept on purpose. **Shipped**.

## Cadence: the event is the message that did not arrive

A pipeline process - `rppd`'s name for a producer feeding an etcd queue - is
expected to send on a cadence. A row of `rppd_cron` with `cadence = true`
watches it instead of scheduling a job. From `rppd/README.md` §Cadence:

| column | on a cadence row |
|---|---|
| `fn_id` | the function consuming the queue; its `schema_table`, a `/q/` path, is the queue watched |
| `cron` | the expected cadence |
| `watch_min` | minutes on watch before the deadline; 0 sends the deadline message at once |
| `retry_sec` | how often the watch message repeats while on watch; 0 sends it once |
| `watch_q`, `deadline_q` | the `/q/` queues the messages go to; NULL sends none |
| `state`, `last_seen`, `since`, `attempt` | kept by `rppd`: `ok`, `watch` or `deadline` |

The cron expression is a cadence, not a schedule: a message is due by the end of
the first full cron period after the last one seen, which is the second time the
expression fires after it. With `*/5 * * * *`, a message at 12:01 is due by
12:10, so a producer need not be aligned with the clock; with `0 9-17 * * 1-5`,
hourly in business hours, a message on Friday afternoon is not missed over the
weekend. A queue that has never had a message counts from the moment the master
started.

A message overdue moves the row to `watch`, with `attempt` 1 and a message to
`watch_q`, repeated every `retry_sec` with `attempt` counting up. After
`watch_min` minutes the row moves to `deadline` and sends one message to
`deadline_q`, never repeated. The next message on the watched queue brings the
row back to `ok` and sends an `ok` message, carrying the state it left and how
long the queue was down, to the queue of that state: `watch_q` if it left
`watch`, `deadline_q` if it left `deadline`. A row whose function does not
consume a `/q/` queue, or whose cron does not parse, gets `error_msg` and is
never evaluated. **Shipped**.

The messages are JSON on producer keys `<q>/producer/<pp id>-<epoch ms>`, and in
a cadence message `pp` is the cadence row's id, not the function's:

```json
{"pp": 3, "queue": "/q/orders", "fn_id": 7, "state": "watch", "due_at": "...", "last_seen": "...", "late_sec": 42, "attempt": 1}
{"pp": 3, "queue": "/q/orders", "fn_id": 7, "state": "ok", "was": "deadline", "down_sec": 960, "last_seen": "..."}
```

`yt-cluster-lite/tests/topology/92c_rppd_cadence.sh` drives the walk from outside,
putting messages with a third-party etcd client and recording what reaches the
watch and deadline queues. In the nightly run `20261204-175924`, with
`* * * * *` and a message every 40 s, the row stayed `ok` for three minutes.
When the feed stopped, the watch began 113 s after the last message - after the
second fire, not the first - and repeated 30 s later at `attempt` 2. The
deadline came 120 s after the watch began (`watch_min = 2`), once. One message
brought the row back to `ok` in 5 s, with the `ok` message on the deadline queue
only. A row with `watch_min = 0` went straight to `deadline`, and the two bad
rows carried `RPPD-E090` and `RPPD-E092` and sent nothing. **Tested**, 62
passed, 0 failed.

## Cadence needs `rppd_cron` to be a synced table

The arrivals and the evaluation happen on different nodes. A queue message goes
to one consumer, which can be on any node, and the watcher there notes the
arrival: it writes `last_seen` to its node's `rppd_cron` row, at most every 5 s,
never moving it backwards. The master evaluates every 5 s, and on each tick it
re-reads the rows as stored, merges in `last_seen`, and writes the state when it
moves. **Shipped**.

In YT Cluster every node has its own PostgreSQL. An arrival noted on a follower
lands in the follower's row, and the master never sees it unless the row
replicates. The README states the requirement: with the consuming function on
several nodes, `rppd_cron` must be a synced table for their arrivals to reach
the master. Without it, a queue that is busy on a follower reads as silent on
the master, which sends watch and deadline messages for a producer that is
working. `rppd` does not register the table for sync; the operator does. The
nightly script registers it itself, and its header says that with sync off its
failover check cannot pass. **Shipped**, and the consequence **derived**.

The same row is what carries a watch across a change of master. Chapter 01 said
mastership in `rppd` is a row rather than an election, and that a new master
does not fire the scheduled jobs it missed. Cadence does better, because its
state is not in the master's memory: a new master builds its view of each row
from the row as stored, so it continues a watch the old master started, with the
old `since` and the old attempt count, rather than starting a second one.
**Shipped**.

The nightly's sixth check is that case. With a row on `watch` (`watch_min = 3`)
and the state replicated, it stopped the leader for 30 s. A new leader took
over, its row was still on `watch` with the `since` the old master set, and the
deadline came 185 s after the original watch began, with exactly one watch
message and one deadline message across the change. **Tested** in run
`20261204-175924`. The script lowers `min_cluster_size` to a majority for this
check, because at the fixture's default the cluster tolerates no node loss.

## The breaker holds events, it does not drop them

A breaker is per function, on each node that runs it, and configured with these
columns of `rppd_function`:

| column | default | meaning |
|---|---|---|
| `breaker_fails` | 0 | failures in a row that open the breaker; 0 = no breaker |
| `breaker_slow_ms` | 0 | a call slower than this counts as a failure; 0 = off |
| `breaker_open_sec`, `breaker_open_max_sec` | 30, 900 | how long it stays open before one probe; doubles per re-open, up to the max |
| `max_attempts` | 0 | attempts per event; 0 = no retry |
| `notify_q` | NULL | a `/q/` queue for the transitions |
| `dlq` | NULL | a `/q/` queue for events that failed `max_attempts` times |

A failure is a Python exception, or, when `breaker_slow_ms` is set, a call that
took longer. `breaker_fails` failures in a row open the breaker; a success
resets the count. While it is open, the function's events are not called. After
`breaker_open_sec` it is half-open, and one event goes through as a probe. If
the probe succeeds the breaker closes and the held events go back to their
queue, oldest first. If it fails the breaker opens again for twice as long: at
the defaults 30 s, then 60, 120, 240 and 480, then 900 s for every re-open after
that. A call that was already running when the breaker opened counts towards
nothing. **Shipped**; `rppd`'s unit tests of the state machine fix each of these
transitions. **Tested** in the CI run named below.

Two operator actions move it. An `UPDATE` of the function's `code` - the fix -
half-opens an open breaker at once instead of after the back-off; the change
reaches `rppd` as chapter 04's deploy does, within seconds standalone and at the
minute's whole reload embedded. And setting `breaker_fails` to 0 closes an open
breaker and releases what it holds. **Shipped**; both are unit-tested, and no
cluster check exercises either.

Holding is in three places at once. The event waits in a list in the breaker, in
that node's memory, oldest first. An etcd message behind it stays unacknowledged
in its queue. A trigger event logged with `fn_logging` keeps `took_ms` NULL, so
a restart runs it again; without `fn_logging` it exists only in that list, and a
restart loses it. **Derived** from the README's condition, "a logged trigger
event", and the dispatcher.

On a restart the node reads its rows of `rppd_function_state` back: a breaker
that was open stays open until its back-off ends, and one that was half-open,
whose probe died with the process, probes again at once. **Shipped**.

`yt-cluster-lite/tests/topology/92b_rppd_breaker.sh` runs it on the seven-node
fixture with `breaker_fails = 3` and `breaker_open_sec = 20`, against a function
that raises while a flag table says its downstream is down. Four messages opened
the breaker: an `open` notice reached the notify queue a second later, carrying
the three failures and the function's error, and the node's state row said
`open`. Six more messages put while it was open did not run. When the flag was
cleared, the probe closed the breaker and all ten messages - four from before it
opened, six from while it was open - were processed within 4 s, with one
`closed` notice and no state row left open. **Tested** in run `20261204-175924`,
22 passed, 0 failed.

## Retry, dead letter, and the idempotence the function author owes

With `max_attempts` set, an event whose call raised goes back to the head of its
line and is tried again. If the breaker is open by then, the retry is held with
the rest and goes when the breaker lets events through. After the last attempt
the event is dead-lettered: a message carrying its key, its value, its trigger
columns, its last error and its attempt count goes to `dlq`, and only then is
the etcd message acknowledged. While an event is being retried its log row keeps
`took_ms` NULL, so a restart still has it, and all its attempts share that one
row. **Shipped**.

Only a call that raised is retried. A call slower than `breaker_slow_ms` counts
against the breaker, but it did its work and is not run again. **Shipped**.

The README states the consequence in its own words: "That is at-least-once
delivery: **a function with retries must be idempotent.**" A function that
inserts a row and then fails on the next line inserts it again on the retry.
Nothing in `rppd` detects or prevents that; the idempotence is the author's, as
chapter 01's table of contracts already said for the queue.

Two edges are worth knowing before relying on it. With no breaker, nothing
spaces the retries: a failed event returns to the head of its line and runs
again as soon as it is picked, so `max_attempts` without `breaker_fails` is a
burst of attempts against a downstream that is down. And with `max_attempts` set
but `dlq` NULL, the last failure goes to the node's log and the message is
acknowledged - the event is recorded and gone. **Derived** from the dispatcher.

The nightly's fifth check is the poison message: `max_attempts = 3`, a `dlq`,
and one message that always raises among good ones. It reached the dead-letter
queue carrying its key, its three attempts and its last error, its log row was
done with its error, and the good messages around it were processed. **Tested**
in run `20261204-175924`.

## One breaker per node, because that is where the failures are seen

The breaker is evaluated on the node that runs the function. That node sees each
failure without a round trip, and it keeps working when the master is
unreachable, which is when failures tend to come together. Each node's state is
its own row of `rppd_function_state`, whose primary key is `(fn_id, node_id)`; a
node writes only its own rows, so two nodes never overwrite each other, and
every message carries the node's id. **Shipped**.

The other side of that choice is that nothing steers events away from a node
whose breaker is open. Standalone, the master forwards an event to a node by the
weight its monitor keeps for each node, not by its breakers; embedded in YT
Cluster, an event runs where it arrives. Events keep arriving at the open node
and are held there, while a node with a closed breaker for the same function
might have run them. Skipping a node whose breaker is open, and preferring the
node with the most headroom under its shaper, is **not built**: embedded, there
are no node weights to steer by, so the event already runs where it arrives.

The nightly asserts the plural - one `open` notice and one open row per node
that ran the function - but in run `20261204-175924` the messages ran on one
node. **Tested** for one breaker; several opening at once on several nodes is
**shipped** and was not seen in that run.

## The shaper steers by the function's own latency, and the hard caps sit on top

The shaper keeps an adaptive limit `L` per function per node: how many calls of
the function may run at once there. `L` follows the function's own latency,
which is its downstream's latency as the function sees it. On each completion:

| the call | `L` becomes |
|---|---|
| failed, as the breaker counts it | `L` halved, not below `min_parallel` |
| slower than the target | `L` less 10%, not below `min_parallel` |
| within the target, with `L` calls in flight | `L + 1/L`, not above `max_parallel` |

Each decrease happens at most once per round, where a round is `ceil(L)`
completions since the last decrease: the calls already running when `L` came
down cannot have seen it, so they do not bring it down again. One slow call
therefore costs 10%, not half. The target is `target_ms`, or with
`target_ms = 0` twice the 10th percentile of the last 100 completions, learned
once ten have finished; until then only failures lower `L`. The number of calls
allowed is `L` rounded down, and never less than one. **Shipped**.

The limit is on concurrency rather than rate because a Python call holds a
context for its whole duration, so concurrency is what fills both the downstream
and the node's pool of contexts, and the rate follows from it. A downstream that
slows down lowers `L` before it starts failing, and the breaker is the last line
rather than the first. **Derived** from how a call holds its context.

On top of the adaptive limit sit fixed ones, from `rppd/README.md` §Traffic
shaper:

| column | default | meaning |
|---|---|---|
| `max_parallel` | 0 | the ceiling `L` climbs back to; 0 = no adaptive limit |
| `min_parallel` | 1 | the floor `L` never goes under |
| `target_ms` | 0 | the latency `L` steers by; 0 = learned |
| `rate_per_sec`, `burst` | 0, 1 | a hard cap of calls per second, as a token bucket; 0 = none |
| `max_backlog` | 0 | calls waiting over this send one backlog notice; 0 = none |

The rate cap stands on its own: a function with `rate_per_sec` set and
`max_parallel` at 0 is rate-limited and not concurrency-limited. A call's token
is dated from when the call actually starts, not from when it passed the gate,
so a call delayed while its node opened a database connection does not let the
next one start early. `max_backlog` counts the calls waiting in the shaper, so
it acts only for a function the shaper is on for, and it refuses nothing: one
`over` notice when the count passes it, one `under` when it is back below. `L`
at the floor for 100 completions sends one `throttled` notice, and `recovered`
once it is above again. The limit goes to the node's
`rppd_function_state.limit_now`, written at most every 5 s while it moves.
**Shipped**.

All of this is inside chapter 02's ceiling. A call the shaper admits still needs
a Python context, and when the node has none to give, the call returns its slot
and goes back to its queue. `max_parallel` lowers the ceiling for one function;
it never raises the node's.

`yt-cluster-lite/tests/topology/92d_rppd_shaper.sh` checks the fixed limits. With
`max_parallel = 2` and calls of one second, eight messages all ran and never
more than two at once on a node. With `rate_per_sec = 2`, ten messages all ran
and consecutive starts on a node were at least 500 ms apart. While that function
had a backlog, three messages to an uncapped function ran at once. And with
`max_backlog` over 3, the capped function sent one `over` notice and one
`under`, as many of each as nodes that went over. **Tested** in run
`20261204-175924`, 10 passed, 0 failed.

## Where a held call waits, and in what order

The two gates run in a fixed order: the shaper's first, then the breaker's.
**Shipped**.

A call the shaper may not start yet waits in its function's shaper, in order,
the way held events wait in the breaker. A later event of the function never
overtakes one that is waiting, so a function's own events keep their order, and
the loop that picks the next event is not involved: it moves on to other
functions. A waiting call is released when a call of the same function finishes
and frees a slot, or, under a rate cap, by a timer set for the next token, one
timer per function, so nothing spins. **Shipped**.

A call that passes the shaper and is then held by the breaker gives its slot
back, so the shaper never counts events that are not running. A call that passed
both gates and then found no Python context gives back its slot and, if it was
the probe, the probe's turn, so a half-open breaker is not left waiting for a
probe that never ran. **Shipped**; the gates' unit tests cover the slot
returned.

Under the gates, the pick loop walks priorities in order and, within one, takes
the first line with an event ready. A line busy with a running event does not
stop the others.

## Transitions are messages; the state is a row

Every mechanism reports the same way: a JSON message on a producer key
`<q>/producer/<pp id>-<epoch ms>`, sent on a transition, never once per event.

| kind | sent when | to |
|---|---|---|
| cadence `watch` | a message is overdue, and every `retry_sec` while on watch | `watch_q` |
| cadence `deadline` | `watch_min` has passed, once | `deadline_q` |
| cadence `ok` | a message arrives on a row not `ok` | the queue of the state it left |
| breaker `open`, `closed` | the breaker opens, or a probe closes it | `notify_q` |
| `dead` | an event failed its last attempt | `dlq` |
| `throttled`, `recovered` | `L` at the floor for 100 completions; above it again | `notify_q` |
| `backlog` `over`, `under` | waiting calls cross `max_backlog`, either way | `notify_q` |

The half-open state is in the state row and the node's log, and is not sent. A
queue column that is not a `/q/` or `/queue/` path sends nothing and logs a
warning. From the README, two breaker messages and a dead letter:

```json
{"pp": 7, "kind": "breaker", "state": "open", "node": 2, "fails": 3, "error": "ConnectionRefused: crm:443", "attempt": 1, "retry_at": "..."}
{"pp": 7, "kind": "breaker", "state": "closed", "node": 2, "down_sec": 184, "held": 52}
{"pp": 7, "kind": "dead", "node": 2, "key": "/q/orders/producer/991", "value": "...", "error": "...", "attempts": 5}
```

What acts on a message is deliberately left to whatever consumes the queue -
another `rppd` function or any etcd client. The README's list is "a wait, an
email, a self-healing API call, an escalation". No source carries one of those
through end to end, and chapter 09 is where a message that notifies is separated
from a message that is stored.

Beside the messages, `rppd_function_state` is the view for SQL: one row per
function per node with `state` (`closed`, `open` or `half`), `since`, `attempt`
(re-opens since the last close), `last_error`, `held` (events held at the last
transition), `limit_now` and `updated`. That is chapter 01's one operating
language again: what is wrong with a pipeline is a `select`.

Embedded in YT Cluster with OpenTelemetry on, the same facts are also
instruments on the meter `ytserv` hands `rppd`: `rppd.breaker.state`,
`rppd.breaker.transitions`, `rppd.shaper.limit`, `rppd.shaper.wait`,
`rppd.pp.backlog` and `rppd.pp.calls` with `ok`, `error` and `dead`. A
standalone `rppd` has no meter and records none of them. **Shipped**; the
nightly's telemetry check asserts `rppd`'s context gauge on that meter and none
of these. A cadence instrument is **not built**: cadence has the row and the
messages only.

## What the queue guarantees underneath

The breaker and the shaper rest on four properties of `rppd`'s in-memory queue,
each one a way an event could otherwise stall or disappear without either
mechanism being at fault. **Shipped**, and **tested** by the queue's unit tests
in the CI run below.

| property | what it prevents |
|---|---|
| a `queue` line drops its in-progress mark when its event finishes | a line that runs one event and then holds the rest |
| a busy line makes the pick move to the next topic of the same priority | one running event serialising every topic of its priority |
| an event held by its breaker drops its mark on the line | the events a close drains back never running behind a mark |
| an event returned to a line that has been removed starts a new line | an event dropped because its line was cleaned up |

The third row is the one that ties the queue to the breaker: holding an event
takes it out of its line's way, so the close that drains the held events back
finds the line free.

## What the public checks prove, and what only the unit tests do

The cluster checks are the three scripts already quoted - `92b_rppd_breaker.sh`
(B1-B5), `92c_rppd_cadence.sh` (C1-C6) and `92d_rppd_shaper.sh` (D1-D4) - in the
nightly's `topology-py` suite on the seven-node docker fixture. Run
`20261204-175924` built YT Cluster 1.21.11 for PostgreSQL 18 with `rppd` 0.2.23,
and the suite passed 347 checks with none failed. **Tested**.

Two things are left out of the scripts on purpose, in their own words. The
adaptation of `L` - falling while calls slow down, climbing back, one outlier
not halving it, `throttled` and `recovered` - is left to unit tests over
scripted latencies, because "a live downstream that slows on cue would measure
the test's timing more than the shaper". And the code-change reset is not
exercised.

Below the cluster sits `rppd`'s CI. Its run 46928313824 of 2026-12-02, on the
0.2.23 commit, ran the pure unit tests in each of its nine jobs with no failure:
nine of the breaker's state machine, eleven of the shaper (a degrading
downstream bringing `L` down and a recovered one letting it climb back, failures
halving it once per round, the rate cap holding whatever the limit), sixteen of
cadence, and four of the queue's properties. **Tested**. The tests that drive
the dispatcher's gates, retries, dead letters and restored rows against a
PostgreSQL they start return early where none is installed; they passed, and the
log does not say whether they found one. **Shipped**. `rppd`'s end-to-end
workflow exercises none of the three mechanisms.

So the word adaptive rests on unit tests over scripted series. No source gives a
latency, throughput or convergence figure for any of the three mechanisms - what
`L` settles to against a real downstream, how many events a hold accumulates,
how long calls wait in a shaper - so no number in this chapter is a measurement,
and R3 has nothing to govern.

## Where the argument fails

**The default is still loss.** A function nobody configured acknowledges and
forgets every failed event. The three mechanisms protect the pipelines someone
chose to protect, and a failed event survives only with `max_attempts` set and a
`dlq` for it to go to.

**A call that hangs is not a failure.** No source gives a time limit on a
CPython call, and chapter 02 said none exists. `breaker_slow_ms` is measured
from `took_ms`, which a call has only when it ends, so a call that never returns
is never counted: it holds its context and its shaper slot, its line stays busy,
and no breaker opens. A downstream that hangs is covered by none of the three
mechanisms. **Derived** from the dispatcher.

**Nothing bounds the hold.** The breaker's list of held events has no limit, and
an open breaker at its 900 s back-off keeps adding to it for as long as events
arrive. Held trigger events without `fn_logging` are lost on a restart. An
unacknowledged etcd message is kept only by its queue's dispatcher, in memory,
so it survives an `rppd` restart and not the loss of the dispatcher's node -
chapter 01's contract for the queue, unchanged by the breaker.

**The breaker neither spaces retries nor steers.** `max_attempts` alone retries
at once against the downstream that just failed, and events keep arriving at a
node whose breaker is open.

**Cadence watches for silence, not for correctness.** A producer that sends
wrong messages on time stays `ok`. And its arrivals reach the master only if
`rppd_cron` is synced, which nothing in `rppd` sets up.

**No source says what values to choose.** Every column here has a meaning and a
default and none has a recommendation: nothing says what `breaker_fails`,
`breaker_open_sec`, `max_parallel` or `max_backlog` should be for a given
downstream. Part 1 had a chapter on choosing a level per table; this part has no
counterpart.

## What follows

The queues these mechanisms watch and write to are the next chapters' subject.
Chapter 06 is the etcd API that carries every `notify_q`, `dlq`, `watch_q` and
`deadline_q` message; chapter 07 is ordered delivery and acknowledgement, the
at-least-once contract that makes a retried function's idempotence its author's
job rather than the runtime's. Chapter 09 separates a notification from a stored
message, and a breaker's `open` notice in a memory-only queue is a concrete case
of the first. Chapter 11 is the ClickHouse sink in `ytserv` and the `ch:` queue
in `etcds`, covered by none of this chapter's mechanisms.

This closes the runtime block that chapter 01's "What follows" opened: what a
function is, what it can reach, how it is checked, and what happens around it
when it keeps failing.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `rppd` repository, version 0.2.23, commit
`6f4e781`):

- `rppd/README.md` - §Cadence (the columns, the due rule, the walk, the
  messages, the synced table), §Circuit breaker (the columns, holding, the
  code-change probe, retries, `dlq`, the at-least-once sentence, the messages),
  §Traffic shaper (the columns, the law, the notices), §Schema.
- `rppd/rppd/rppd.yaml` - the breaker and shaper columns of `rppd_function`
  (`max_attempts = 0`, `max_backlog`), the cadence columns of `rppd_cron`,
  `rppd_function_state`.
- `rppd/rppd/src/` - `breaker.rs`, `rd_breaker.rs` (the state machine, the hold,
  retry, dead letter, acknowledgement, restore); `shaper.rs`, `rd_shaper.rs`
  (the law, the token bucket, the backlog, parking and release); `cadence.rs`
  (the due time, the walk, the arrival writes, the new master's view);
  `rd_queue.rs`; `rd_config.rs` `execute` (the gate order, no time limit on a
  call) and `reload_stale`; `rd_monitor.rs` `pick_node`; `metrics.rs`.
- `rppd`'s CI, run 46928313824 of 2026-12-02
  (`gh run view 46928313824 -R vkrinitsyn/rppd --log`): the unit tests of
  `breaker`, `shaper`, `cadence` and `rd_queue`, nine jobs, no failure.
  `rppd/e2e/run.sh`, which exercises none of the three.
- crates.io lists `rppd` 0.2.23.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/92b_rppd_breaker.sh` - the header and B1-B5, including what it
  leaves out; nightly run `20261204-175924`, suite `topology-py`, 22 passed, 0
  failed.
- `topology/92c_rppd_cadence.sh` - the header (the due rule, the synced
  `rppd_cron`, `CAD_SYNC`, the quorum note) and C1-C6; same run, 62 passed, 0
  failed.
- `topology/92d_rppd_shaper.sh` - the header and D1-D4, including what it leaves
  out; same run, 10 passed, 0 failed.
- `topology/91_otel.sh` - O4, `rppd.contexts` on the meter; same run.
- `nightly/results.yaml` and `nightly/logs/20261204-175924/topology-py.log` -
  the suite, 347 passed, 0 failed, YT Cluster 1.21.11 for PostgreSQL 18.

Internal, read for mechanism and not reproduced: the YT Cluster design note on
the breaker, the shaper and telemetry - the scope of the three mechanisms, the
reasoning for a per-node breaker and for a concurrency limit, and the steering
that is not built.

Earlier chapters this one refers to: chapter 01 (the queue's contract,
mastership by a row, one operating language), chapter 02 (`max_db_connections`,
the execution log, no limit on a call), chapter 04 (how a deploy reaches
`rppd`).

External: none.

<!-- nav -->
*[&larr; 4.04 Testing a function, and `test(level)`](04-testing-a-function-and-test-level.md) &middot; [up: Part 4](00-part.md) &middot; [4.06 etcd API v3 as the cluster's key-value store &rarr;](06-etcd-api-v3-as-the-clusters-key-value-store.md)*
<!-- /nav -->
