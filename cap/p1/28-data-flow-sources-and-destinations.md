---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "28"
order: 128
title: "Data flow: sources and destinations"
permalink: /cap/1/28-data-flow-sources-and-destinations/
---

# 28. Data flow: sources and destinations

> Everything hangs off one event: a row committed here. Functions run from it,
> an analytical store receives it, a key-value surface exposes it, blobs leave
> for object storage because of it, and a query engine plans against the layout
> that made it possible. All of that is governed by a single rule applied in
> both directions - **analytics must never be able to block a transaction, and
> an analytical sink must never become back-pressure on the write path** - and
> the two mechanisms that enforce it are mirror images.

## One boundary, enforced in both directions

Chapter 19's partition layout is produced by an index scan over the whole key.
The state-machine consumer that serves cluster calls is strictly serial by
default, so running that scan inline would stall **every cluster commit** behind
it for its duration. So the layout handler is the only handler of its kind that
*spawns*: the caller still waits on its channel, and the state machine does not.

Point the same instinct the other way and you get the analytics sink. Committed
rows are queued for the analytical store, and that queue is **bounded at ten
thousand rows and drops rather than grows**. A sink that grew would eventually
apply back-pressure to the transactional path, which is the thing the sink
exists to stay out of.

Those two decisions are the chapter. A long read must not stop a commit; a slow
destination must not stop a commit either. Everything below is an instance of
one of them.

<figure>
<img src="/cap/img/p1-28-both-directions.svg" alt="the spawning layout handler and the dropping sink queue, as one rule applied twice">
<figcaption><b>Figure 1.28.1.</b>
The spawning layout handler and the dropping sink queue, as one rule applied
twice.
</figcaption>
</figure>

## Commit is an event

A table declares what should happen when one of its rows commits, and the
cluster dispatches it. No polling, no external change-capture process, no second
copy of the schema to keep in step with the first.

Four fields on the table's configuration row - chapter 16 listed them and
deferred them here - name four destinations: a stored function, the key-value
surface, a queue, and the analytical store. They fire on rows **this node has
locally committed**, which matters more than it looks: the shard rule of chapter
21 and the zone rule of chapter 20 have already decided what this node holds, so
a sink sees a correctly filtered stream without knowing that either rule exists.

That is also why the services around the cluster stay cluster-level and are not
sharded again. Their input is already partitioned by the layer beneath them.
Partitioning them a second time would not be redundant; it would be wrong.

*Example: `ex/p1/28-commit-as-event/`.*

<figure>
<img src="/cap/img/p1-28-destinations.svg" alt="a committed row and its four destinations, with what each does and does not carry">
<figcaption><b>Figure 1.28.2.</b>
A committed row and its four destinations, with what each does and does not
carry.
</figcaption>
</figure>

## A function, not a service

The first destination is a stored function in the sense the serverless platforms
made familiar, and the distinction from "code that happens to run on the server"
is the whole point: functions are **stored** in the cluster, versioned by
checksum, bound to a table and a topic, given a queue and a priority, and
invoked by the event rather than called by anyone.

You deploy a function, not a service. Nothing to provision, nothing to scale,
and - the part that matters for this book - **no separate deployment that can
drift from the schema it reads**. A function and the table it is bound to are
rows in the same cluster, changed by the same mechanism, replicated by the same
rules.

One binding inside that runtime closes a loop worth naming. A function that
receives a committed row can turn around and query the *whole* cluster through
the analytical engine, using the partition layout of chapter 19: a transactional
event goes in, an analytical answer comes out, and neither engine has left its
lane. Part 4 owns the runtime itself. This chapter owns the boundary it sits on.

## The analytical side, and three choices worth stealing

Committed rows are converted to JSON and posted to the analytical store's HTTP
interface as an insert in its row-per-line JSON format. Three implementation
decisions around that are more instructive than the mechanism:

- **A node-level switch** decides whether this node feeds the analytical store,
  so one node can be designated the feeder rather than every node duplicating
  the same write.
- **The HTTP client is the one already compiled in** through the cluster's own
  remote-call stack, so the sink adds no dependency at all. A sink that pulls in
  a library pulls in that library's release schedule.
- **The queue is bounded and drops**, as above.

And the semantics, which are not a replication's and must not be mistaken for
one. An insert and an update both **append** a row, so a table that needs only
the latest version needs the right engine on the analytical side to collapse
them. A delete and a truncate **do not travel at all**, because there is nothing
to append. A failed send is logged and is **never fatal** - by the time it runs,
the cluster transaction has already committed.

That last clause is the asymmetry stated exactly: the write path cannot be
allowed to fail because a destination did, which also means a destination can
silently fall behind the truth. A reader who wants both must build the
reconciliation themselves, because chapter 23's repair does not look at the
analytical copy and never will: it is not a replica.

The operational half is small and shows the book's favourite pattern again. The
analytical store's own cluster definition is a configuration row: edit it once,
and every node's store picks up the change **without a restart**, with the
per-node outcome readable as written, unchanged, refused, or off. The secret
that goes with it lives in an encrypted configuration row, and Part 3 owns that
subject.

*Example: `ex/p1/28-one-feeder/`.*

## A standard interface instead of a bespoke one

The key-value surface is the deliberately unglamorous choice with the largest
payoff: the cluster speaks the etcd protocol on its own port. That protocol is
already spoken by an enormous amount of existing software, so cluster state and
queues are addressable without inventing - or asking anyone to adopt - a bespoke
client. A queue prefix maps onto an analytical table, so a writer that knows only
how to put a key can feed the analytical store.

It is the same instinct as keeping topology in configuration rows rather than a
deployment manifest, and the project states the principle better than a summary
would: **a software-defined system whose control plane needs a custom client has
moved the deployment problem rather than solved it.**

## Blobs leave, and nothing comes back

Blob offload to object storage is built, and tested against an implementation
that is not the original service - which is the useful kind of test, because it
proves the cluster is a client of a protocol rather than of a vendor.

It is deliberately one-way: blobs go out, nothing flows back, and applications
read them through the store's own API by the computed key. A blob is a byte
column of a synchronised table. Large objects are out of scope for a reason that
explains the whole boundary in one line: **they are not rows a synchronisation
trigger sees.**

Each blob column gets a mode, and the mode *is* the durability contract:

| Mode | To other nodes | To the store | When | Waits for the acknowledgement | Kept in the database |
|---|---|---|---|---|---|
| ignore | no | no | - | no | only where it was written |
| sync | yes | no | - | no | on every node |
| copy | yes | yes | outside the transaction | no | on every node |
| move | no | yes | inside the transaction | yes | nowhere |
| quick | no | yes | outside the transaction | yes | nowhere |

Two of those rows carry stated risks rather than guarantees, and the honesty is
the point:

- **`quick` can lose a committed blob.** The client does not wait; if the node is
  lost before the acknowledgement, or a reboot clears the spill directory, the
  blob is gone although its row committed. Whoever chooses `quick` accepts that,
  and the result tickets record it.
- **`move` can leave an orphan object.** A write that rolls back *after* the
  acknowledgement has put an object in the store with no row behind it. The
  cluster deletes it ten seconds later, but only when every member says it has
  no row of that key, no write of that key is under way here, and **the object is
  still the one this write sent** - each write names itself on its object.
  Because a row can commit with this node left out, or with its commit lost on
  the way back, and the object is then the only copy, that check cannot be
  shortened.

Two more details are design lessons rather than configuration. The credentials
are **not** settings - a setting names a secret and the keys never appear in a
configuration value, which is Part 3's subject. And the spill file that `move`
and `quick` use is plain content on a filesystem that may be memory, so the
directory is the database user's own, the file is removed after the
acknowledgement, and the feature refuses to start if it cannot read back a test
file. A size limit counts what is waiting *and* what is in flight, and the
statement fails with a clear error rather than dropping a file.

*Example: `ex/p1/28-blob-modes/`.*

<figure>
<img src="/cap/img/p1-28-blob-modes.svg" alt="the five modes as a matrix of who holds the bytes when">
<figcaption><b>Figure 1.28.3.</b>
The five modes as a matrix of who holds the bytes when.
</figcaption>
</figure>

## The handoff to a query engine

What the cluster publishes to a planner, and what it refuses to do, are both
deliberate.

**It publishes two surfaces.** The partition layout of chapter 19 - equal-row
ranges with executable predicates, a plan header carrying the table's own
filter, its ignored columns, its source database, its stability window and
whether the dimension is plannable at all. And a placement surface: which nodes
can answer, together with a flag saying **whether that answer is authoritative**.

That flag is the field a planner must actually check, and the reason is the
sharpest sentence in the source material: a planner that scans a node not
holding the table reads the empty result as *no matching rows* rather than *not
here*, and under-reports **without a single error**. A catalogue that cannot say
"I am not sure" is worse than no catalogue - and it is the same principle as
chapter 23's third verdict and chapter 25's dangerous zero, arriving for the
third time in this part from a different direction.

**It refuses to execute.** The cluster never forwards data for someone else's
query - chapter 26's rule - and never becomes a query router. Distributed
execution belongs to the engine, which exists precisely to do it. The division
is stated as deliberate rather than pending: even a fully meshed cluster should
not grow into a router.

**And one constraint governs the whole handoff.** The analytical path is for
stabilised data only, which is exactly why the stability window is published in
the plan header. A planner slicing a table that is still settling will read
in-flight divergence as fact. The cluster can say when a cut is safe; it cannot
stop a caller from ignoring that.

The status is honest and uncomfortable: the surfaces are built, the engine
integration is analysis - and analysis that has already been partly superseded
by the topology that got built underneath it. The client is not yet in the
distribution, so the binding stays inert until an engine is stood up beside it.

*Example: `ex/p1/28-plan-against-it/`.*

## Where the argument fails

**Nothing here is measured.** The sinks are shipped as fields and mechanisms;
this book has no numbers for any of them under load - not the dispatch cost, not
the analytical insert rate, not the blob upload.

**The dropping queue is correct and lossy.** Bounding it is the right decision,
and the consequence is that rows are discarded under pressure. This chapter
cannot tell you how a consumer learns that happened, which is a worse gap than
the loss itself.

**An analytical copy is outside every guarantee in this part.** The
reconciliation of chapter 23 does not check it, the commit levels of chapter 16
do not cover it, and deletes never travel - so the analytical side accumulates
rows the transactional side no longer has. That is an application's problem by
design, and the design says so.

**Two blob modes name their own failure.** A lost commit for `quick`, an orphan
for `move`. Both are documented and neither is prevented.

**The query engine is not in the distribution.** Every claim about parallel
analytics against this cluster is a claim about a published surface, not about a
running engine.

**The stability window is advisory.** The cluster publishes it; nothing enforces
it. A planner that ignores it gets wrong answers with no error.

**The services do not scale with the cluster.** The function runtime and the
key-value layer stay cluster-level, and chapter 26 recorded the project's own
statement that neither is designed for a thousand nodes.

## What follows

Chapter 29 is the operator's chapter: configuration as rows, information through
one function, jobs as rows, the command-line tool over the same surfaces - and
then the whole test estate laid out beside what it does not cover, which is the
last thing this part has to be honest about before it concludes.

## Examples

- `ex/p1/28-commit-as-event/` - one insert, four destinations, with the
  configuration row that names them.
- `ex/p1/28-one-feeder/` - the node-level switch, with and without, and what the
  analytical store receives in each case.
- `ex/p1/28-blob-modes/` - the same column in each mode, with what survives a
  node loss in each.
- `ex/p1/28-plan-against-it/` - the layout and placement surfaces an engine
  reads, including the flag that says the answer is not authoritative.

## Sources

- *Where Rows Live*, Parts 07 and 08 - the spawning layout handler and the
  bounded dropping sink as one rule in two directions; commit as an event; the
  stored-function runtime and its analytical binding; the analytical sidecar with
  its three implementation choices; the etcd interface and the principle behind
  it; the placement surface's authoritative flag with the under-reporting
  argument; and the stabilised-data constraint.
- `yt-cluster/clickhouse-cluster.md` - the analytical store's cluster definition
  as a configuration row, applied without a restart, with the per-node outcome
  and the encrypted secret beside it.
- `yt-cluster/s3.md` - the blob offload: its built status and the implementation
  it was tested against, the one-way scope and why large objects are excluded,
  the five modes with their acknowledgement and durability behaviour, the orphan
  deletion's three conditions, the credential rule, and the spill directory's
  constraints.
- `yt-cluster/df-todo.md` - the engine integration as analysis, its own record of
  what is no longer true after the topology was built, and the constraint that
  the live-peer-set hash has no stable query-time predicate.
- `cap/p1/16-consistency-as-configuration.md` - the four commit-time fields this
  chapter was handed.

<!-- nav -->
*[&larr; 1.27 Infinite DML: writing rows this node does not hold](27-infinite-dml-writing-rows-this-node-does-not-hold.md) &middot; [up: Part 1](00-part.md) &middot; [1.29 Operating it with SQL, and proving it &rarr;](29-operating-it-with-sql-and-proving-it.md)*
<!-- /nav -->
