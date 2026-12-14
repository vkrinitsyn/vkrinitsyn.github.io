---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "15"
order: 115
title: "The read path, and what 'eventual on read' costs"
permalink: /cap/1/15-the-read-path-and-what-eventual-on-read-costs/
---

# 15. The read path, and what 'eventual on read' costs

> Of everything this part describes, the read path is the one the cluster does
> not touch. A read fires no trigger, calls no daemon and waits for no other
> machine: it costs what PostgreSQL costs. So eventual consistency is not
> charging for latency here. It charges in what a reader is entitled to
> conclude, and this chapter says exactly what that is - the three promises the
> design makes, the two it refuses, and the number a node will give you if you
> ask how far behind it is.

## The read path is the one that was left alone

Chapter 11 described the extension's boundary as row triggers plus one
transaction callback plus a handful of SQL functions. Read that list again from
the reader's side: a row trigger fires on `INSERT`, `UPDATE` and `DELETE`, and
the transaction callback runs when a transaction ends. Nothing in it fires on
`SELECT`.

So a read of a replicated table is an ordinary read of an ordinary local table.
The same planner chooses the same index, the same buffers answer, the same
visibility rules apply, and no byte leaves the machine. There is no quorum to
assemble, no leader to consult, no version to reconcile at read time - the
things that make reads expensive in systems that reconcile on read simply do
not exist in this one. A reader pays PostgreSQL's price because a reader *is*
talking to PostgreSQL.

That is worth measuring rather than asserting, because the claim is easy to
make and easy to get wrong - a system can touch reads accidentally, through a
lock the writer holds or a background job competing for buffers. The rig is the
one chapter 01 describes, with its capacity index, and the numbers are the
80/20 mix of chapter 02 at one client, on three nodes, with 0.75 ms between
them:

| configuration | overall tps | read ms | write ms |
|---|---|---|---|
| no trigger - plain local PostgreSQL | 2360.3 | 0.153 | 1.471 |
| cluster, `nodes=0` | 1509.3 | 0.075 | 2.686 |
| PostgreSQL synchronous replication, 2 standbys | 932.7 | 0.196 | 4.366 |
| cluster, `nodes=half` | 263.2 | 0.179 | 16.134 |

Read the read column first and notice that it does not sort. Plain PostgreSQL
reads in 0.153 ms; the cluster at its most expensive write setting reads in
0.179 ms; PostgreSQL's own synchronous replication - which does nothing to
reads either - reads in 0.196 ms, slower than both; and the cluster at
`nodes=0` reads in 0.075 ms, faster than the engine with no extension installed
at all. The last of those is the tell. No design makes a read twice as fast by
adding replication to it. What the column is showing is the spread between
single samples on a warm cache, and the cluster's effect on reads is somewhere
inside that spread - which is the same thing as saying it is not there.

The write column, for the same four rows, spans 1.471 to 16.134 ms. That is the
subject of chapters 14, 16 and 18, and the contrast is the point of this one.

*Example: `ex/p1/15-read-is-local/`.*

<figure>
<img src="/cap/img/p1-15-read-path.svg" alt="the write path of chapter 14 and the read path drawn on the same node">
<figcaption><b>Figure 1.15.1.</b>
The write path of chapter 14 and the read path drawn on the same node, with
everything the read does not touch greyed out.
</figcaption>
</figure>

## An 80/20 mix is not an 80/20 time mix

Here is the arithmetic an operator needs before reading another latency table,
and it is the reason the 80/20 profile is not the consolation it looks like.

Take a hundred statements in the measured shape - eighty reads, twenty writes -
at `nodes=half`:

- reads: 80 x 0.179 ms = **14 ms**
- writes: 20 x 16.134 ms = **323 ms**

The eighty reads are 4% of the elapsed time. The twenty writes are **96%**. The
same sum for PostgreSQL's synchronous replication puts writes at 85% of
elapsed time, and for plain local PostgreSQL with no replication at all, 71%.
In every configuration that replicates anything, the minority of statements is
the majority of the clock, and the more the write path costs the more complete
that inversion becomes.

The consequence is measured too. Against the no-trigger baseline, the
cluster's degradation at `nodes=half` improves from **-91.7%** on a write-only
workload to **-86.9%** on the 80/20 mix. Five points. A reader who hoped that a
realistic read-heavy profile would dilute an expensive write setting gets five
points of dilution, because the reads it adds are nearly free and therefore add
nearly nothing to the denominator.

This is the point at which chapter 02's claim has to be stated precisely, or it
will be misused. The workload being already partitioned is a claim about *which
statements are exposed to the trade-off* - a minority of writes, crossing a
minority of boundaries - and not a claim that the cost of those writes is
diluted by the reads around them. The first is true and load-bearing. The
second is arithmetic, and the arithmetic says no.

For the operator the conclusion is unusually clean. There is no read tuning to
do in this system, because there is nothing on the read path to tune. Every
lever that matters is on the write path: which nodes a commit waits for
(chapter 16), per which table (chapter 17), and where the leader sits
(chapter 18).

<figure>
<img src="/cap/img/p1-15-time-mix.svg" alt="a hundred statements as a bar of time rather than a bar of counts">
<figcaption><b>Figure 1.15.2.</b>
A hundred statements as a bar of time rather than a bar of counts: 4% reads,
96% writes, at three configurations.
</figcaption>
</figure>

## What "eventual on read" actually promises

The design's goal is stated by its author in three parts, and the third is the
only one most readers expect:

- **No divergence in the end.** Every node's copy converges.
- **No divergence from writes of one row from different sources.** Where two
  writes to the same row conflict, one of them is refused - rolled back, for
  the operator to review, on the side that refused it. Never both standing.
  Never one silently lost.
- **A read sees its node's copy, which may be behind.** Stale reads, and what
  follows from them, are allowed.

The second is the one that separates this from the eventual consistency a
reader is likely to have met. The usual bargain is that concurrent writes to
one row are *merged* by a rule - last write wins, highest timestamp wins, a
vector clock and a resolver - and the loser's change is gone whether or not
anyone noticed. Here there is no merge rule for conflicting user writes.
There is a refusal, with a SQL state, on the node that refused it, with the row
left as the winner wrote it.

Chapter 03 stated that as claim 9: eventual on read is acceptable until it lets
one writer discard another's committed change. The second promise above is that
claim in mechanism form, which is why eventual *reads* are offered freely in
this system while eventual *writes* to one row are not offered at all.

## What a reader may conclude, and what it may not

The strongest configuration this part describes - sequential consistency on,
every online node in the commit, and the transaction's isolation level carried
to every party member - has been run against Jepsen's Elle checker, and the
result is published by the project. It is worth stating plainly, because it is
both better and worse than the marketing adjective.

Better: under that configuration the histories hold **snapshot isolation**,
which is stronger than the stated goal. The anomalies Elle prohibits in
`cursor-stability` - G0 write cycles, G1 aborted, intermediate and circular
reads, lost update, incompatible list order, duplicate elements - did not
appear. A refusal with `40001` or `55409` counts as a failed operation and
nothing worse.

Worse: the histories are **not serializable**, and the project says so and says
why. The anomaly that stands is cross-node write skew - Elle's G2-item: two
transactions on two different nodes, each reading a row the other is writing,
both committing. Each read was correct when it happened; the pair of them is
not a serial order. Closing it would mean checking every transaction's read set
at commit time against the writes committed since its snapshot - predicate
read locks, the `SIREAD` mechanism PostgreSQL uses for single-node
`SERIALIZABLE`. That is not the goal and is not planned.

So, as one sentence a reader can hold: **you may assume no lost update and no
dirty or intermediate read; you may not assume that a row you read is still
true, on another node, by the time you commit.**

Which turns straight into the practical rule chapters 07 and 24 carry. If a
decision depends on a row this transaction did not write, the thing that has
to hold the decision is a constraint in the database - evaluated at commit, on
the node that holds the row - or the two rows must be written in one
transaction at a level that makes both their nodes parties to it. What must not
hold the decision is the value the transaction read.

*Example: `ex/p1/15-write-skew-across-nodes/`.*

## The staleness bound is a number, not a clock

"Eventually" is the word that makes an operator uneasy, and rightly: an
unbounded promise cannot be alarmed on. What makes it manageable here is that
the bound is observable, and that it is a position rather than a duration.

Each node keeps, per term, what chapter 12 named: which subterms are complete,
which are missing, the least and the last. That record is the node's **data
version**, and `yt_info` renders it on request. A node that was cut off for a
while shows the gap as a list of missing subterms in the term it was cut off
during, not as an estimate.

Three things follow, and one does not.

**No clock is involved.** The question "how far behind is this node?" is
answered by subtracting positions, not timestamps, which is the read-side
counterpart of chapter 03's claim 10: the arbiter of a conflict is commit
order, and the measure of staleness is the same order. Two nodes whose clocks
disagree by a second disagree about nothing that matters here.

**The honest staleness alarm is the missed count.** Chapter 29's operational
surface exposes it, chapter 23's repair consumes it, and chapter 04's service
level is where the threshold belongs: an application that cannot tolerate a
node being *n* transactions behind has a number to alarm on, which is more than
"eventually" gives anyone.

**A term-sized hole reads as a term.** Because the record is per term, a node
that missed an entire leadership epoch does not report a very large number of
missing rows; it reports a term it does not hold. That is the shape a catch-up
takes, and it is why chapter 13's Spare pulls by subterm rather than by row.

What the number does not tell you is how much *data* those subterms carry. One
missing subterm can be a single-row update or a hundred-megabyte batch, so the
position bound is a bound on transactions and not on bytes, and sizing a
catch-up from it is guesswork.

*Example: `ex/p1/15-how-far-behind/`.*

<figure>
<img src="/cap/img/p1-15-data-version.svg" alt="one node's per-term record with a hole in it, annotated with least, last, completed and missed">
<figcaption><b>Figure 1.15.3.</b>
One node's per-term record with a hole in it, annotated with least, last,
completed and missed.
</figcaption>
</figure>

## Reading your own write

On the node you wrote to, you will see your write, and the reason is chapter
11's trigger position rather than any read-side mechanism: the origin's
transaction commits locally, so the row is in its own tables before the client
is told the commit succeeded. There is no window in which your own node denies
your own write.

On the other nodes it depends on the level, which is the whole of chapter 16 in
one line:

| level | which nodes hold it when the client is answered |
|---|---|
| `nodes=0` | the origin alone |
| `nodes` at least *n* | the origin and *n* others |
| `half` | a majority of the cluster |
| `all` | every node online at that moment |

A client that writes through one node and then reconnects to another can
therefore read a state older than the one it just created. That is not a defect;
it is the definition of eventual on read, and it is the behaviour every node
being writable buys.

Two things a reader might look for are not here. There is no sticky-session or
read-your-writes routing in the system - holding the connection is the
mechanism, and an application that cannot hold one has to read the position
above and wait for it. And there is **no read consistency level**: the project's
own architecture note describes a configurable choice between reading from the
leader replica and reading from any replica, and the per-table configuration
has no such field. The absence is not an oversight to work around; it is the
same fact as this chapter's first section. A read that could be routed to the
leader on request would be a read the cluster touches, and then it would cost
what a write costs.

## Linear until about a hundred nodes, and then you shard

Put this chapter's finding together with the next few and a scaling claim falls
out of them. A read never leaves its node. A write involves only the nodes the
statement's own entity selects, and chapter 19 derives that set at runtime
rather than taking the whole cluster. So a node added to the cluster adds read
capacity outright, and adds write capacity for every entity whose party does
not already include the nodes that are busy. That is horizontal scaling in the
ordinary sense of the phrase, and the author's position is that it is
**linear**.

One thing in the design is not per-entity, and it belongs here because it is
the obvious objection. The subterm counter is one node's, and every write
statement consults it - and a point that every write passes through is exactly
what caps linear scaling. The answer is chapter 18's: a lease hands a node a
block of numbers so that most statements stop asking, and a local leader
removes the hop for the node that writes most. In a scaling argument those two
are not tuning details; they are the reason the one shared counter does not set
the ceiling.

The ceiling the author does name is about **a hundred nodes in one cluster**.
This book cannot confirm the figure. Every measurement in it was taken on three
nodes, with the Jepsen runs at five, so the number is carried as his statement
and as nothing more.

The useful part is that a limit of a hundred does not have to be approached.
Past the point where one cluster is the wrong shape, growth is horizontal in a
second sense: shard, and run more than one cluster. Chapter 21 is where a shard
set is placed so that it can be planned against, and chapter 26 is where
clusters become each other's neighbours rather than each other's members.

And the hard part of that is not the sharding. It is the **switch** - moving a
workload from one shard to another while both are live, under multi-master,
where there is no single writer to stop and no moment when nobody is writing.
That problem has its own chapter: chapter 22, whose entire contract is that
there is never an instant with two writers and never an instant with none.

## Where a read does leave the node

Two exceptions, both deliberate, both elsewhere.

A view with `INSTEAD OF` triggers over `yt_pullshard()` lets a node read and
write rows it does not hold, by fetching them from the node that does. That is
chapter 27, it costs a round trip of the kind chapter 14 priced, and the
staleness story changes there because the row arrives from its owner rather
than from the local copy.

And the repair of chapter 23 is a background job, not a read-time merge.
Nothing in this system does read repair: reading a stale row does not cause it
to be refreshed, and no amount of reading makes a diverged copy converge. The
mechanism that does that runs on its own schedule, on settled rows, and this
chapter's bound is what tells it where to look.

## Where the argument fails

**The read measurements are single samples at one client.** They are good
enough to settle the question they were asked - whether the cluster is on the
read path at all - and not good enough for a latency budget. A read-heavy
workload at high concurrency on a node that is also applying a write stream is
not measured here, and it is the case where a cost could appear: the apply
competes for the same buffers, the same locks and the same CPU as the reads.
That is an inference, not a measurement.

**The 80/20 figures carry a known uncertainty.** The project's own note records
that these numbers sit 9-15% below the measurements taken before the ordering
fix of chapter 14, and that single samples cannot separate a real regression
from run-to-run variance. The ratios in this chapter survive that margin
comfortably; a capacity plan built on the absolute figures would not.

**Nothing enforces a maximum lag on a serving follower.** Chapter 13's
admission threshold bounds how far behind a *Spare* may be before it is let
back in. A node that is a full member and merely slow is not throttled, not
taken out of rotation, and not refused reads: it serves whatever it has. The
bound is observable, which is what makes an alarm possible, but it is the
operator's alarm and not the system's refusal.

**The linearity is a design claim, not a curve.** Nothing in this book is
measured above three nodes. A hundred-node ceiling, a linear slope up to it and
the behaviour of the ping round at that width are all the author's account,
and the one number this part does measure - a cluster write's round trips -
does not change with node count only while the derived party stays small.
A schema whose entities all touch the same rows puts every node in every party,
and there the slope is flat no matter what the protocol does. Chapter 02's
premise is doing the work in this argument, and it is a premise about schemas
rather than about code.

**A reader who wants leader reads has to route for themselves. With no
read-level field, "always read the freshest copy" is an application or
connection-pool decision, and the pool does not know which node is freshest.
Chapter 18's advice to put the leader where the writes are helps the write
path; it does nothing for a reader.

## What follows

Chapter 16 turns the levels in this chapter's one-line table into the
configuration that sets them, per table, with what each refuses and what one of
them never did. Chapter 17 is the procedure for choosing among them on a real
schema. Chapter 18 returns to the write path with the three prices of the one
remaining round trip that can be removed.

## Examples

All three are **illustrative**: two need a cluster, and the files that need
only a PostgreSQL were not run either, because the authoring machine has none.
No output is shown anywhere in this chapter's examples, and `ex/README.md`
defines the classes.

- `ex/p1/15-read-is-local/` - the chapter supports "no byte leaves the machine"
  with a latency table it then admits does not sort, so this makes the argument
  the other way round, and the strongest file in it needs no cluster: **a
  PostgreSQL trigger cannot fire on `SELECT` at all**. The trigger type is a
  bitmask with four event bits - insert, delete, update, truncate - and no
  fifth. The file prints them, attempts `CREATE TRIGGER ... AFTER SELECT`,
  shows the syntax error, and then lists what the tables at hand actually
  carry. That is a property of the engine rather than a promise from the
  extension, which is the difference between "we do not touch reads" and "this
  mechanism cannot touch reads". Then the question a sceptic asks next - so
  what is left? - as five enumerated routes, four answerable from SQL and the
  fifth, a planner hook in a loaded library, left open explicitly rather than
  quietly. Then the plans: same rows, same indexes, one table replicated, both
  caches warm, with `Buffers` to compare before any millisecond and 200 timed
  reads, because one `EXPLAIN ANALYZE` is one sample and this chapter's own
  table is what happens when that is forgotten.
- `ex/p1/15-how-far-behind/` - the position record read on every node at four
  phases, and the caveat that closes §The staleness bound is a number, not a
  clock turned into two columns of one output: **two gaps of exactly the same
  size in subterms and a factor of 8192 apart in bytes**. The writer takes
  `rounds` and `blocks` separately - 100 transactions either way, 32 bytes or
  256 KB each - so a position-based answer to "how far behind is this node?"
  returns the same number for both, while one of them drains in a moment and
  the other moves twenty-five megabytes per writing node. That is not an
  argument against positions, which answer their own question with no clock
  anywhere; it is an argument against reading a catch-up *duration* off one.
  Two details are worth the glance: the payload is random hex rather than a
  repeated character, because a megabyte of one character compresses to a few
  hundred bytes and every size column would then be measuring
  compressibility - and the script refuses to write on the paused node, in
  capitals, because a write there would turn this chapter's gap into chapter
  23's divergence.
- `ex/p1/15-write-skew-across-nodes/` - the same pair of transactions four
  times, and the order of the rounds is the argument: one node at `REPEATABLE
  READ` (the anomaly), one node at `SERIALIZABLE` (refused, `40001`), two
  nodes at `SERIALIZABLE` (the anomaly again), then the cure. Rounds 1 and 3
  reach the same broken state by different routes, and that pair is the thing
  to take away - round 1 is plain PostgreSQL at the level most applications
  actually run, and what round 3 adds is that the one tool which fixes it does
  not cross a node boundary, because `SIREAD` locks live in one backend's lock
  table and nowhere else. The cure file then needs **no concurrency at all**,
  which is itself the point: the rule is about where the decision is held, not
  about overlap. A value a transaction read is a fact about the past on one
  machine too. It ends by answering the question a reader asks next instead of
  demonstrating it - a constraint trigger counting the predicate cures or
  diverges depending on whether it is evaluated before the origin commits, and
  that is a property of the configured level and not of the trigger.

## Sources

- `yt-cluster-lite/tests/cluster-test3.md` - the 80/20 mix at one client, the
  write-only comparison, the per-stage breakdown, the time-mix arithmetic and
  the note on how far these figures may be from the pre-fix measurements.
- `yt-cluster/ytserv/serializable.md` - the stated goal in its three parts,
  the configuration Jepsen runs it under, Elle's verdict of snapshot isolation,
  the cross-node write skew that stands, and the read-set check that is not
  planned.
- `yt-cluster/ytserv/recovery.md` - the per-term data version with its
  complete, missing, least and last, and the `yt_info` surface that renders it.
- `cap.md` §3.3 - the architecture note's read consistency level, cited here
  for the discrepancy rather than as a mechanism.

<!-- nav -->
*[&larr; 1.14 The write path, statement by statement](14-the-write-path-statement-by-statement.md) &middot; [up: Part 1](00-part.md) &middot; [1.16 Consistency as configuration &rarr;](16-consistency-as-configuration.md)*
<!-- /nav -->
