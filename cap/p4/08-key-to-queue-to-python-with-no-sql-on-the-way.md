---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "08"
order: 408
title: "Key to queue to Python, with no SQL on the way"
permalink: /cap/4/08-key-to-queue-to-python-with-no-sql-on-the-way/
---

# 08. Key to queue to Python, with no SQL on the way

> Pillar 13 promises that a queued message reaches a Python function without SQL
> or a database in between, and so without their latency. The promise makes two
> claims. The first is about what is absent from the path, and it can be checked
> against the code: it holds for the queue, and it holds for the runtime once
> its conditions are stated. The second is about time, and no source measures
> it. What is measured is the cost the path avoids; what is counted is the
> network hops it pays; what is published is timeouts. The reader should finish
> able to follow a message from a put to a function call and back to its
> acknowledgement, name every statement and every hop on the way, and say which
> latency claims the sources support and which they do not.

## The claim in one line, and what would falsify it

The pillar, as written on the project's site:

> A message written to a queue reaches your Python function with no SQL and no
> database on the way, so none of their latency.

The structural half is falsified by one thing found between the put and the
call: a statement parsed, a page written to disk, a commit waited for. The
temporal half is falsified only by a measurement, and a measurement needs a
clock at the producer and a clock at the function. Chapter 01 deferred the
argument to this chapter so that it could be "measured rather than asserted".
This chapter keeps that promise in one sense only: the cost the path removes is
measured, in Part 1's tests. The path itself has never been timed, and section
10 says what that means.

## The path, call by call

Chapter 07 took the queue apart. Here it is one stage of seven, read from
`rppd`'s source in the build YT Cluster embeds (`rppd` 0.2.23 inside
`ytserv-all`, `etcds` 0.25.2):

| step | what happens | where |
|---|---|---|
| 1 | an `rppd_function` row whose `schema_table` is a `/q/` path makes the node's `rppd` watch `/q/<name>/consumer/<uuid>` | in-process, `new_watcher` |
| 2 | a producer puts `/q/<name>/p/<key>` | any etcd client, any node |
| 3 | the dispatcher hands the oldest message to the first consumer that accepts | chapter 07 |
| 4 | the PUT event becomes a message - key and value - on an in-memory channel | `rppd`, same process |
| 5 | the message is matched to its functions, a call is prepared and queued by topic | `rppd`'s executor |
| 6 | a Python context runs the code | CPython, `block_in_place` |
| 7 | the call ends; the key the event carried is deleted - the acknowledgement | in-process `delete_range` |

`new_watcher` is the embedding call `etcds` documents as "the same protocol as
the gRPC Watch", served in the same process: requests and responses travel on
channels, not on a socket. **Shipped**. A node whose writes would be refused
opens no watcher at all (`consume` off), so the queue never hands it a message
to lose.

The call is handed the globals chapter 02 listed. Two of them are specific to
this path: `KEY`, the delivered key, and `VALUE`, the message as bytes. `TABLE`
is the queue path from `schema_table`, and `TRIG` is 4, which `rppd`'s protocol
calls `dual`, "from etcd message" - not one of the four row operations. In YT
Cluster an `rppd` instance can carry a database tag; its queues are then
`/q/<tag>/<name>` on the wire, its functions still name `/q/<name>`, and `KEY`
keeps the key as delivered, because that is the key the acknowledgement deletes.
**Shipped**, read from `rd_rpc.rs`, `py.rs` and `arg_config.rs`.

The acknowledgement comes after the call, not after the delivery. With
`max_attempts` set it waits for the last retry or the dead-letter put (chapter
05). So a function that commits its own work commits before its message is
deleted, which is the order chapter 07 asked of every consumer.

The pipeline test in `yt-cluster-lite/tests` uses the path as one link of a chain. A
committed row fires `fn1` through `on_commit_python`; `fn1` puts
`/q/analytics/producer/<id>`; the queue fires `fn2`, which writes to ClickHouse.
Only the middle link is the path this chapter is about. `fn1` is fired by a
cluster commit, and `fn2` writes through a client of its own.

## What is not on the path: no WAL, no fsync, no 2PC, no SQL parse

The queue's half is exact. Chapter 01 published the store's contract: keys in a
map in memory, messages in the dispatcher's memory, nothing written to disk, the
storage settings accepted and ignored. A put is forwarded at most once to the
dispatcher and kept there. There is no planner, no parse, no WAL record, no
fsync and no commit. The latency that is absent can be named rather than
measured, and so can the durability bought with it: the message is in one node's
memory until the consumer deletes it.

`rppd`'s half has three statements in it, and each has a switch.

| statement | when | where it runs |
|---|---|---|
| `update rppd_cron set last_seen ...` | at most once every 5 s per queue, before the call is queued | the receiving node's database |
| `insert into rppd_function_log ...` | before the call, only with `fn_logging` on | same |
| `update rppd_function_log set took_ms ...` | after the call, only with `fn_logging` on | same |

The first is cadence (chapter 05) noting that a message arrived. It runs whether
or not a cadence watch exists; it changes a row only for a queue that one names.
Where `rppd_cron` is a synced table, as chapter 05 requires for cadence across
nodes, a changed row is a write to a synced table. The second and third are the
execution log. With `fn_logging` off neither runs, and the call is tracked by a
UUID in memory. The pipeline's functions set `fn_logging` on; the nightly's
shaper check sets it off. **Derived** from `cadence.rs` and `rd_config.rs`; no
document lists these statements.

One cost is not a statement. A call needs a Python context, and a context holds
a database connection. Chapter 03 showed that an idle context is retired after a
second, so under light load a call often builds a new one and opens a connection
before the first line runs. **Derived** from the executor.

So "no SQL on the way" is exact for the queue, and exact for the runtime when
the function has `fn_logging` off, its queue has no cadence watch to update, and
its node's contexts are warm. Otherwise the way has a statement on it, against
the local database, at most three per call.

## The latency is counted in hops, and there are two of them or none

Chapter 07 gave the route's cost in peer calls per round trip of a request/reply
pair: 2(N-1) for the broadcast fallback, 4 with a third-party dispatcher, 2 with
the dispatcher at an endpoint, 0 with producer, dispatcher and consumer on one
node. One way, the endpoint row is one peer call and the co-located row none.
The unit test `the_cost_model_holds` asserts the table as arithmetic over the
routing function and passed in `etcds` CI run 47381468400 of 2026-12-04.
**Tested** as arithmetic.

What the test settles is a count. A broadcast creeping back into the route fails
it. The time a peer call takes is a different quantity, and nothing in the crate
or the cluster's suites measures it for a queue message. The hop model therefore
says that this path pays one network crossing or none on the way in, and says
nothing about how long either takes.

## The dispatcher is an endpoint, and co-location is the ordinary case

For this path the zero-hop row is the common one, by construction rather than by
luck. Every node whose `rppd` has the function's row and takes messages
registers a consumer. A consumer's node claims a queue at its first watch and
takes it over from a dispatcher that hosts none. The dispatch loop offers each
message to the consumers on its own node before any other, and hands it to
another node by one unicast only when none of its own accepts. The cluster's
etcd-into-Postgres route (chapter 07) relies on the same order. **Shipped**, as
`etcds`' own documentation states it.

The receiving end does not leave the process either. The watch is `new_watcher`.
The executor of the embedded build runs the call on the node that received the
message: the ranking that would forward a call to another `rppd` node is
compiled out with `lib-embedded`, the feature `ytserv` builds `rppd` with. The
acknowledgement is a `delete_range` on the same in-process node. **Derived**
from `rd_etcd.rs`, `rd_monitor.rs` and `ytserv`'s build features.

A function that produces the next message reaches the store differently. `ETCD`
is a plain `etcd3` client on the node's own port, so a put from Python is a gRPC
call over a local socket: a local hop, not a network one, and then at most one
forward to the dispatcher.

Two consequences follow from the order and are written down nowhere. While the
dispatcher's own `rppd` keeps accepting, every message of a queue runs on the
dispatcher's node; the other nodes' consumers receive only what it does not take
within the dispatch timeout. And that node's `rppd` accepts while its channels
have room, so it can hold a backlog that the executor works through at its own
ceiling of `max_db_connections`. **Derived**; no source or test says how a
queue's calls spread across nodes.

## The cost that is not paid, and that one is measured

What the path removes is a cluster commit, and Part 1 measured one.
`cluster-test3.md`, 2026-09-14: three nodes, `pgbench` write-only at concurrency
1, ICMP round trip 0.75 ms, the leader pinned local to the writing node, the rig
an Intel Core i5-4670 (`peak_tflops = 0.2176`), and `wal=half` in every label
measured inert, so the runs are `nodes=0` and `nodes=half` with the WAL setting
ignored.

| per transaction | ms |
|---|---|
| PostgreSQL synchronous replication, two standbys flushing (baseline) | 4.410 |
| `nodes=0, sc=0` - strong on write, eventual on read | 2.577 |
| `nodes=half, sc=0` - synchronous cross-node commit | 18.257 |

Per write statement, `cluster_save` is 0.16 ms at `nodes=0` against 3.26 ms at
`nodes=half`, and `nodes=half` adds 3.62 ms of `cluster_prepare` and 4.10 ms of
`cluster_complete` per transaction. Part 1 chapter 14 carries the table stage by
stage, and chapter 18 the three prices of one check-in: 2.5 ms with the leader
remote, 0.65 ms with the lease, 0.12 to 0.27 ms local. **Asserted** here as
recorded in the test document; Part 1 sets out the conditions in full.

Read against this path, those are the milliseconds a message does not wait for.
They are not a speed of the queue. The comparison holds only with its other half
stated: what the cluster commit buys - a write on a majority of nodes, refused
rather than lost on a split - is exactly what the queue does not provide.
Chapter 01's contracts table is that other half, and nothing in this chapter
changes it.

## Half a round trip is wire, the other half is gRPC and the scheduler

The queue's design note gives the one direct statement about the cost of its own
hop, as the reason for a change it has not made: on this stack roughly half of a
round trip is wire and half is gRPC, HTTP/2 and async scheduling, with protobuf
a rounding error. The measurement on disk with that shape is Part 1's:
`cluster-test1.md`, 2026-09-13, decomposed one round trip of the cluster's own
peer calls into 0.76 ms of wire, about 0.70 ms of tonic, HTTP/2 and tokio
scheduling, and 0.0022 ms of protobuf, 1.46 ms in all. Part 1 chapter 01 carries
it.

That round trip was the cluster's, not a queue message's. `etcds` moves a
message between nodes as one unary tonic call on the same kind of stack, so a
queue hop on the same lab plausibly costs about the same. **Derived**; nobody
measured it.

The current code removes one serialisation point. `peer_request` takes a clone
of the peer's client handle and releases both locks before the call, so
concurrent messages to one peer go out as concurrent HTTP/2 streams on one
channel. Its comment is plain that this changes no ordering: order comes from
the dispatcher's index, never from the order two calls complete in. Each call is
bounded by `PEER_RPC_TIMEOUT`, 5 s. **Shipped**.

The async half of each hop is still paid per message. One long-lived stream per
queue between the dispatcher and the consumer's node would pay the call preamble
once rather than per message. That stream is **design** (chapter 07); no node
opens a stream to a peer.

## The queue publishes timeouts, not percentiles

Every figure about time the subsystem publishes is a threshold at which
something is dropped:

| constant | value | what it bounds |
|---|---|---|
| `DISPATCH_TIMEOUT` | 5 s | a consumer on the dispatcher's node accepting one message |
| `REMOTE_DISPATCH_TIMEOUT` | 2 s | a consumer on another node accepting one, measured there |
| `NOTIFY_TIMEOUT` | 2 s | a plain key watcher taking one notification |
| `PEER_RPC_TIMEOUT` | 5 s | one call to a peer |
| `queue_down_timeout` | 300 s | a silent node keeping what its consumer holds |

Chapter 07 gave the consequences: a consumer that misses a dispatch timeout is
drained with `ETCD-E052` and keeps what it holds, a watcher that misses its
notification is cancelled with `ETCD-E085`. `rppd` answers a cancelled watch by
watching again on the same stream after a wait that grows while cancels repeat.
**Shipped**; the timeouts are **tested** by the queue's tests in run
47381468400, as chapter 07 listed.

None of these is a target. They bound the dispatcher's patience with one
consumer, not the age of a message. A message no consumer takes waits for as
long as its dispatcher's node runs; no source gives a bound on that wait, a
percentile of it, or an objective for it.

## A message nobody can take is looked at again, up to thirty seconds apart

A wake-up of the dispatch loop - a put, an acknowledgement, a local watcher -
walks the whole backlog at once, oldest first. The latency question is what
happens to a message that walk could not place. While the queue holds messages
the loop looks again on its own: 1 s after a wake-up or a delivery, and after
each look that finds nothing to do the wait doubles, up to 30 s (`REDISPATCH`,
`REDISPATCH_MAX`). A consumer that becomes known only through its registration
arriving from another node does not wake the dispatcher, and neither does a peer
coming back online. A message waiting for such a consumer reaches it at the next
look, up to 30 s after the consumer appeared. **Shipped**, from `src/queue.rs`.

That is the longest delay the sources name for a message whose consumer exists.
It is four orders of magnitude above the round trip of the previous section, and
it applies to a different case: the ordinary message is placed by the walk its
own put caused. Which of the two a given message met, nothing records.

## The instruments exist; no number has been published

The runtime already measures a call, in four places:

| instrument | what it holds | where |
|---|---|---|
| `rppd_function_log.took_ms` | milliseconds per call, with `fn_logging` on | a row per call |
| `rppd.pp.duration` | the same, as an OpenTelemetry histogram per function | embedded only, on the host's meter |
| `rppd.shaper.wait` | how long a call waited in its shaper | same |
| `took_ms_p50` | the median inside the shaper's `throttled` notice | `notify_q` |

`breaker_slow_ms` and the shaper's learned target are computed from the same
value (chapter 05). **Shipped**. The clock starts when the executor takes the
call and stops when it ends, so it includes acquiring or building a context and
excludes everything before: the put, the forward, the dispatch, the channel and
the topic queue. **Derived** from `rd_config.rs`. It times the function, not the
path.

Tracing does not close the gap. A function fired by `on_commit_python` is a span
in the committing transaction's trace, which the nightly checks. A function
fired by a queue starts with no parent: `etcds`' key-value message carries no
trace field, so `rppd` passes an empty one. **Shipped**, as `rd_etcd.rs` states
it. The producer's span and the function's span cannot be joined by trace id.

Against these instruments stands the record. `yt-cluster-lite/tests/BENCH.md` opens
with its own verdict: "A ToDo, not a result." None of its matrix has been run.
No document in the repository times a put-to-call delivery. The nearest
observation is coarse and comes from the nightly. In check D3 of
`topology/92d_rppd_shaper.sh`, three messages put one after another through a
command-line etcd client to a function that sleeps 50 ms had all run by the
script's first count, reported as `0s` at its whole-second resolution, in run
`20261204-175924`, suite `topology-py`, 10 passed, 0 failed. **Tested**, as a
check that the path delivers while another function is held back; not a latency
figure.

## What the pipeline test proves is losslessness, not latency

`yt-cluster-lite/tests/pipeline/README.md` records one run counted at every hop, on
2026-09-15 with `ytserv` 0.14.0 on the three-node lab and `pgbench -c 2 -j 2 -t
10`:

| stage | count |
|---|---|
| rows inserted | 20 |
| queue puts | 13 |
| dispatched | 13 |
| acknowledged | 13 |
| `fn2` executed | 13 |
| ClickHouse rows | 13 |

Every message that entered the queue came out at the far end. The same document
records 200 of 200 messages landing through the `ch:` route, which has no Python
on it (chapter 11). **Asserted**, as recorded; no run log was read.

The shortfall is upstream and on the SQL side: 13 of 20 committed rows fired
`on_commit_python` at all, under concurrent clients, and chapter 02 described it
as open. For this chapter the table is evidence that the queue and the executor
lose nothing on the happy path. It has no time column, and it is not the latency
result the pillar implies.

## The moment the function touches `DB`, Part 1's price returns

The pillar's second sentence - "when the function needs to save or load, the
`DB` binding is right there" - is where the path ends. `DB` is a `psycopg2`
connection to the node's database (chapter 03). A write to a table the cluster
synchronises is a cluster transaction at that table's level, and its
`DB.commit()` costs what section 6 measured for a `pgbench` transaction: about
2.6 ms at `nodes=0` and 18 ms at `nodes=half` on that rig, against nothing for
the message that triggered it. The queue saves the trip in, not the trip out.

The order of the two matters more than either price. The message is acknowledged
after the call returns, so a function that commits and then fails before the
acknowledgement has committed work behind a message the queue still holds. When
its stream closes, the message goes to the next consumer (chapter 07). A
function on this path that writes must be safe to run twice, and a function that
only reads must still end its transaction (chapter 02).

## Where the argument fails

**The pillar's number does not exist.** The chapter delivers a structural
argument and a measured avoided cost. There is no measured put-to-call latency,
no percentile of one, and no run that would produce one; the plan's word
"measured" is met in the second sense only. The measurement that would close
most of this needs no new code: the pipeline with `took_ms` read against the
producer's own clock, at concurrency 1 and under load, on the three-node lab.

**The hop model counts calls.** `the_cost_model_holds` is arithmetic over the
routing function. The step from one peer call to a duration rests on a round
trip measured for the cluster's own peer calls, not for a queue message.

**"No SQL" carries conditions.** With `fn_logging` on, with a cadence watch on
the queue, or with a cold context pool, statements and a connection setup are on
the path. They are local, not cluster commits, unless `rppd_cron` is synced and
a row changes.

**The lab is not a good network.** 0.75 ms of round trip on 1 Gb/s, which this
book counts at four to eight times a healthy gigabit LAN, on a 2013 desktop
processor. A figure from this rig would describe the rig, and the capacity index
does not normalise the wire.

**The load lands on one node.** Read from the dispatch order, a queue's calls
run on its dispatcher's node while that node keeps up. No source measures what
that does to a busy queue, and no test checks how calls spread.

**No comparison with the services this replaces.** Whether this path is faster
than Redis pub/sub or a Kafka topic on the same hardware was not measured here,
and this book does not borrow a competitor's benchmark.

**The speed is the missing guarantee.** Memory only, at least once, no replay:
chapter 01's table, cited rather than restated. The milliseconds of section 6
are not paid because what they buy is not provided.

## What follows

Chapter 09 separates the two contracts this path can carry - a notification and
a stored message - and the timings here make the difference matter. Chapter 10
is the bridge to a durable log, which this path is not. Chapter 11 is the `ch:`
queue whose 200 of 200 appear above. The adaptive limits that bound this path
under load were chapter 05's.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution:

- `vkrinitsyn.github.io/yt/pillars.md` - pillar 13, quoted in full.
- `etcds` 0.25.2, commit `9cffb8e`: `etcd/queue.md` (Using a queue, Shortly, In
  detail); `etcd/queue-p2p-route.md` (Where it stands, Cost model, Phase 4,
  Phase 5, As built, The middle leg is not a stream); `etcd/agent.md` (What it
  is, Embedding it, Queues, In YT Cluster); `etcd/src/queue.rs`
  (`DISPATCH_TIMEOUT`, `REMOTE_DISPATCH_TIMEOUT`, `REDISPATCH`,
  `REDISPATCH_MAX`, the dispatch loop's look-again rule); `etcd/src/peer.rs`
  (`peer_request`, `PEER_RPC_TIMEOUT`); `etcd/src/srv/watch.rs`
  (`NOTIFY_TIMEOUT`). Test: `route::tests::the_cost_model_holds` and the queue
  tests listed in chapter 07, CI run 47381468400 of 2026-12-04 (`gh run view
  47381468400 -R vkrinitsyn/etcd --log`, `cargo test --all-features`).
- `rppd` 0.2.23, commit `6f4e781`: `rppd/README.md` (etcd test example, Traffic
  shaper, Tracing, End-to-end tests); `test_fn_etcd.py`; `rppd/src/rd_etcd.rs`
  (`watch_merge`, `consume`, `aks`); `rppd/src/rd_rpc.rs` (`message`);
  `rppd/src/rd_config.rs` (`prepare`, the executor, `queueing`);
  `rppd/src/cadence.rs` (`cadence_seen`, `PERSIST_SEEN_SEC`);
  `rppd/src/rd_breaker.rs` (`breaker_done`, `ack`); `rppd/src/rd_monitor.rs`
  (`pick_node`); `rppd/src/py.rs` (the call's globals, the `etcd3` client);
  `rppd/src/arg_config.rs` (`consume`, `db_tag`, `qkey`); `rppd/src/metrics.rs`;
  `rppd-common/protos/rppc.proto` (`DbAction`).
- `yt-cluster-lite/tests`: `cluster-test3.md` (Baseline, Results, Where the time
  goes), 2026-09-14; `cluster-test1.md` (Is the waste network, protobuf, or Rust
  async?), 2026-09-13; `pipeline/README.md` (the chain, Direct route, Results,
  Verified lossless, Still open); `BENCH.md` (its opening);
  `topology/92d_rppd_shaper.sh` check D3, nightly run `20261204-175924`, suite
  `topology-py` (`nightly/logs/20261204-175924/topology-py.log`: 10 passed, 0
  failed; suite 347 passed, 0 failed); `topology/91_otel.sh` checks O4-O6, same
  run.

Internal, read for mechanism and not reproduced: `ytserv`'s build features for
`rppd` (`etcd-provided`, `lib-embedded`).

Earlier chapters this one refers to: chapter 01 (the four contracts, the store's
memory-only contract), chapter 02 (the call's globals, the on-commit path and
its open shortfall), chapter 03 (`DB`, context lifetime), chapter 05 (cadence,
breaker, shaper, retries), chapter 07 (the queue, the route table, the
timeouts), Part 1 chapters 01, 14 and 18 (the round-trip decomposition, the
write path's stages, the check-in prices).

External: none.

<!-- nav -->
*[&larr; 4.07 Queues with order and delivery guarantee](07-queues-with-order-and-delivery-guarantee.md) &middot; [up: Part 4](00-part.md) &middot; [4.09 Notification or stored message? &rarr;](09-notification-or-stored-message.md)*
<!-- /nav -->
