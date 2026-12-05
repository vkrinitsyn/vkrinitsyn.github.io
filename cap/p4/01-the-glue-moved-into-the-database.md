---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "01"
order: 401
title: "The glue moved into the database"
permalink: /cap/4/01-the-glue-moved-into-the-database/
---

# 01. The glue moved into the database

> Part 1 was about one thing a database does: keep rows, and keep them
> agreeing. This part is about everything a team usually bolts on beside it -
> a function runtime, a cache, a queue, a secret store, an analytics engine, a
> service registry - and what happens when those move inside. The reader should
> finish this chapter able to say which of the six are gone, what each
> replacement actually promises, and - the part that matters - why the
> guarantees of Part 1 do **not** come with them.

## The six, and what each one is there for

A PostgreSQL in production is rarely alone. Around it, in the deployment
diagrams of most teams that got past their first year, sit some subset of six
services, each solving a problem the database declined to solve.

| beside the database | the problem it solves | what it usually is |
|---|---|---|
| a function runtime | run code when a row changes, without a deploy | Lambda, Knative, a worker pool |
| a cache and key-value store | read something hot without a query | Redis, Memcached |
| a message queue | hand work to another process, in order | Kafka, RabbitMQ, SQS |
| a secret store | keep credentials out of the repository | Vault, a cloud KMS |
| an analytics engine | answer the questions OLTP indexes refuse | Spark, Presto, a warehouse |
| a service registry | let processes find each other | Consul, etcd, DNS |

The cost of each is not the licence. It is that every one of them is a second
place where a thing can be true. A row says the order shipped; the cache says
it has not; the queue has a message saying it did, delivered twice; the
warehouse has yesterday's answer. Part 1's chapter 09 priced that for one
narrow case - the application enforcing an invariant the schema would not - and
chapter 10 named the five patterns that grow out of it. This part is the same
argument on a wider base: six services, six places, and the integration code
between them, which is where the defects live.

This cluster puts five of the six inside the database, and the sixth - the
registry - becomes a rule about DNS rather than a process. That is pillars 10
through 17, and it is the reason this part exists.

It is also, stated that baldly, the most misleading sentence in the book.

## The sentence this chapter exists to prevent

Here it is, so it can be refused by name:

> *The cluster has consensus. The queue is inside the cluster. Therefore the
> queue is consistent.*

Every step is true except the conclusion. Part 1's consensus - terms,
subterms, the roster, the arbiter of chapter 12 - arbitrates **writes to
tables**. It is what makes `half` mean a majority of followers and `all` mean
every node online. The key-value store and the queue of this part run on the
same nodes, in the same process on each node, and they do not use any of it.

From the subsystem's own documentation, not from a reading of it:

> Replication is a broadcast, not consensus. A put or delete is applied on the
> node that took it and then sent to every peer, and the last write a node
> receives wins. There are no revisions: a watch starts from now, and `compact`
> answers and does nothing.

Last write wins. The arbiter that chapter 03 spent a chapter rejecting for
rows is the arbiter here, by design, for keys. A reader who carries Part 1's
habits across that line will be wrong in a way no error message corrects, and
the only honest place to say so is the first chapter of the part.

So the thesis of this part is not that the stack collapses into something
uniformly strong. It is narrower:

**The stack collapses. The contracts do not travel with it.** Each subsystem
has its own, and this chapter publishes all four side by side, in the same
spirit as chapter 01's rule that both numbers go together.

## What actually moved inside

Two programs carry almost all of it, and both are described honestly by their
own sources.

**`rppd`** is a PostgreSQL extension plus a service. Standalone, the extension
puts a trigger on a target table and the trigger notifies the service on
insert, update or delete; inside YT Cluster the cluster hands the change over
itself, after the commit (chapter 02). Either way the service runs a Python
function. Its configuration is rows in
tables the extension creates - which is the same shape as Part 1's `yt_config`
and the same operating language, SQL. The function receives the connection as
`DB`, the topic as `TOPIC`, the table as `TABLE`, the operation as `TRIG`, and
up to three trigger columns by name. Actions can also run on a schedule, which
is how a cron job is expressed without a cron.

**`etcds`** is an etcd v3 API server built on tonic. That choice is the whole
point of pillar 12: any etcd v3 client talks to it unchanged - the Rust
`etcd-client` crate, `python-etcd3`, a Go client - so there is no vendor API to
learn and no SDK to wait for. It does two jobs on that one API: a key-value
store with watches, replicated to every peer; and a queue under the keys `/q/`
and `/queue/`, ordered, one consumer per message, routed between nodes. With
one build feature it also writes a queue's messages straight into a ClickHouse
table.

Neither runs as a separate deployment. `etcds` runs standalone as a binary or
embedded inside another tokio program, and both the cluster's server and `rppd`
embed it - the cluster's on its own gRPC port. The practical consequence is the
one pillar 30 claims: these are Rust binaries, there is no JVM to install, tune
or pause for collection, and the count of things with their own lifecycle goes
down rather than sideways.

## What the key-value and queue surface actually promises

Four facts, each of which contradicts something a reader of an etcd manual
would assume.

**It is memory only.** Keys live in a map in memory and a queue's messages in
its dispatcher's memory. Nothing is written to disk. The settings that would
control that - `data_dir`, `wal_dir`, `snapshot_count`, `heartbeat_interval`,
`election_timeout` - are *accepted and ignored*, which is worth stating twice,
because a configuration file that is honoured silently and a configuration
file that is read and discarded look identical from outside. A node starting
up loads the keys of the first peer that answers. **A cluster that stops
entirely starts empty.**

**Replication is a broadcast.** Quoted above, and the reason the first section
of this chapter had to come before the inventory.

**Delivery is at least once.** Two of the subsystem's own listed gaps say so
from different directions: a consumer's node down for less than the down
timeout keeps what it was handed, and after that the messages may run twice;
and a leader lost between a message's release and its record's deletion leaves
the message waiting with its count complete, so the next approval releases it
again. There is no exactly-once here and no claim of one.

**Nothing survives a restart.** Not the keys, if every node stops; not the
messages, if a dispatcher's node stops. There is also a narrower leak worth
knowing before it is met in production: a message forwarded from a producer on
another node arrives carrying that producer's own key, which has no index, so a
consumer on the dispatcher's own node deletes nothing when it acknowledges. The
message stays in memory, held for the stream it went to - chapter 07 says what
follows if that stream closes - and that queue is never reapable.

Two more, for the operator rather than the application author. Without a peer
token, a client that sets the peer header can pass for a peer. And without an
embedder's leader, nothing fences two leaders: a network split may have one on
each side, each granting leases and locks, and when it heals both lists stand.
Part 1's cluster supplies that leader, which is exactly why the gap is phrased
as a property of the library and not of the product - and why running `etcds`
standalone is a different risk profile from running it embedded.

## What the runtime actually promises

`rppd`'s own architecture note is unusually direct about its weakest point:

> No cluster leader election, but whoever be able to safe and undoubted updated
> self as master on configuration table.

Mastership is won by writing a row, not by an election. Only the master runs
scheduled jobs; the other nodes keep their schedules moving, so a new master
does not fire the jobs it missed - a deliberate choice, and the right one, but
it means a handover has a window in which a scheduled job does not run at all
rather than running twice.

There is also a wart that every reader will meet in their first hour, so it
belongs in the first chapter rather than the fourth: selecting the row by its
id inside an `INSERT` trigger can find nothing, because the row may not be
visible yet at the transaction's isolation level. The documented workaround is
to sleep a second at the top of the function. That is a real answer to a real
race and it is also a sleep in a hot path, and chapter 02 has to do better than
repeat it.

## The four contracts, side by side

This is the table to keep. Everything else in Part 4 is read against it.

| | tables (Part 1) | key-value | queue | Python functions |
|---|---|---|---|---|
| what arbitrates | the first commit, by term and subterm | the last write a node receives | the dispatcher that holds the queue | the row that says who is master |
| durability | PostgreSQL's, plus the level's node count | none - memory only | none - memory only | the configuration is in tables; a run is not |
| survives a full cluster stop | yes | **no** - starts empty | **no** | configuration yes, in-flight no |
| ordering | per statement, per transaction | no revisions; a watch starts from now | ordered, one consumer per message | by arrival at the function |
| delivery | committed or refused | - | **at least once** | at least once, with the master gap |
| what happens on a split | refused, with a SQL state, at `half` and `all` | the first put each side fails, the unreachable peers turn spare, then both sides accept and diverge | each side can claim its own dispatcher | two masters until one write wins |
| how it is configured | rows in `yt_config` | the same keys any etcd client uses | keys under `/q/` | rows in `rppd`'s tables |

The second column is not a failure. A cache that loses its contents on a full
stop is a cache behaving correctly, and a reader who wanted Redis would get
exactly this from Redis without persistence configured. The failure would be
believing the first column's guarantees apply to it because the two share a
process.

## What collapsing the stack actually buys

Three things, and the third is the one that is hard to get any other way.

**Fewer lifecycles.** Not fewer features - fewer things that start, stop,
upgrade, hold a certificate, and need a runbook. Part 1's chapter 11 already
charged this honestly for the cluster itself: *"A PostgreSQL you already have"
describes the engine, not the estate*, and the estate gains a daemon per node.
This part's claim is that the same daemon absorbs the next five services rather
than adding five more.

**One operating language.** Settings are rows, jobs are rows, status is a
`select`. Pillar 22 claims it for the cluster, and it extends here: `rppd`'s
functions and schedules are rows in tables its own extension created. An
operator who learned Part 1's chapter 29 has learned most of this part's
operations too.

**One standard interface instead of a bespoke one.** The key-value store and
the queue speak etcd v3, so a Go service, a Python worker and a Rust binary all
have a mature client already. This is the quiet reason the collapse is
tolerable at all: a built-in queue with a proprietary API buys a team one
dependency and costs it every language binding it does not have.

The latency argument - a message reaching a Python function with no SQL and no
database on the way, which is pillar 13 - is the real performance claim of this
part, and it is deferred to chapter 08, which says what of it is measured and
what is not.

## Where the argument fails

**If you need a durable log you can replay, this is not it.** Nothing here
keeps a message after its dispatcher's node restarts, and there is no offset to
rewind to. The honest answer for that workload is Kafka, and the answer this
cluster gives is the bridge of chapter 10 - an interface to the durable log you
are already running, not a replacement for it. A reader who deletes Kafka on
the strength of this chapter has misread it.

**If you need exactly-once, nothing in this part provides it.** At least once,
with a consumer that can be made idempotent, is the contract.

**If the key-value store is your source of truth, it is the wrong store.** It
is a cache and a discovery surface. The source of truth is a table, and a table
is what Part 1 was about.

**One node's stop is cheap; everyone's is not.** A single node restarting
reloads keys from the first peer that answers. A coordinated full restart - the
thing a maintenance window actually is - comes back with an empty store, and
whatever was in it has to be rebuilt by whatever wrote it. That is an operating
procedure, not a bug, and it is nowhere in a deployment diagram.

**And the sixth service did not move.** Service discovery became a set of
expectations about DNS, which is chapter 19. Expectations about DNS are still a
dependency on DNS.

## What follows

Chapters 02 to 05 are the runtime: what a function is, what it can reach
(`DB`, `CH`, `SECRET`, DataFusion), how it is tested with `test(level)`, and
the adaptive limits - cadence, circuit breaker, traffic shaper - that keep a
failing pipeline from becoming an outage.

Chapters 06 to 11 are the data plane: the etcd API as the cluster's key-value
store, queues with order and routing, the no-SQL-on-the-way latency claim,
notification against stored message as two different contracts, the bridge to
five wires, and ClickHouse as both a queue destination and a shadow cluster.

Chapters 12 to 19 are placement and shape: DataFusion planning against a
declared topology, SQLite for the embedded node, the lite node as a leaf
availability zone, hybrid clusters across engines, commuting patches and the
documents built on them, where data should live, and what the cluster expects
of the network.

Chapters 20 and 21 are the language model as glue, and the measured quality of
it with the refusals that are still design rather than code.

Each of those chapters inherits this one's discipline: say what the subsystem
promises, and say it before saying what it replaces.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

- `yt/pillars.md` - pillars 10-13 (serverless Python, the distributed cache and
  queue, the etcd API, key to queue to Python), 14 (secrets), 16 (MPP), 17
  (ClickHouse), 22 (operated through SQL), 27 (`agent.md` as the platform on one
  page), 30 (a Rust server, no JVM)
- `etcd/agent.md` §§*What it is*, *Supported API*, *Keys*, *Known gaps* - the
  broadcast-not-consensus statement, the ignored settings, the memory-only
  design, the at-least-once gaps, the unacknowledgeable forwarded message, the
  peer-token and two-leader gaps
- `rppd/README.md` §§*Top features*, *Overall architecture*, *Usage* - the
  extension-plus-service shape, the kwargs, the schedule, mastership by write
  rather than election, and the `INSERT` visibility caveat
- Part 1 ch. 11 (*A node is a PostgreSQL you already have*) for the estate
  argument this chapter extends, ch. 12 for what the cluster's consensus
  actually arbitrates, ch. 03 for the rejection of clock-ordered writes that
  the key-value store deliberately does not follow, and ch. 29 for the
  configuration-as-rows surface

<!-- nav -->
*[up: Part 4](00-part.md) &middot; [4.02 Server functions: Python next to the data &rarr;](02-server-functions-python-next-to-the-data.md)*
<!-- /nav -->
