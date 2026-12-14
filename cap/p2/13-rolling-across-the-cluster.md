---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "13"
order: 213
title: "Rolling across the cluster"
permalink: /cap/2/13-rolling-across-the-cluster/
---

# 13. Rolling across the cluster

> One `insert` into a table starts a schema migration across every node of a
> running cluster. That row is the whole of the operator's write side: no HTTP
> way in, no coordinator to call, no scheduler to configure. This chapter
> delivers the mechanism chapter 01 handed forward - the row and the trigger
> that wakes a node, the two workers, the order that puts the origin first and
> the leader last, one history row per node written by that node, the halt
> recorded everywhere, the all-at-once mode and what it trades, and the one
> message a CI waits for. It also says what a roll costs, which is: unknown. No
> source publishes a per-node duration, and the controls that would decide
> whether a roll may start at all are specified and not built.

## A roll is one row, and any node will do

The entry point is an insert on any node, with no leader required:

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.4', 'yt:roll');    -- the target version
```

The node that row was committed on becomes the roll's **origin**, and the roll
is of the database the row was written in. A trigger named `yt_sge_roll` -
`AFTER INSERT` for each row on the history table - wakes that node's `ytserv`
once the commit lands. The trigger only saves time: each node also looks at its
own rows every 5 s, so a row written while its `ytserv` was down is still found.

Nothing happens at all until module `M` of `yt_config` holds a row. Empty, there
are no rolls and the worker is off; once it holds one, every node creates the
history table and its trigger in each of its databases, a node that joins later
too, and `yt_info('E')`'s `sge` row moves from `off` to `idle`. The table's name
is the `C sge_history` row, `public.sge_history` by default, the same in every
database. All of it is **tested**, by the nightly's `38_sge_worker.sh`.

Three kinds of row cannot start a roll. Only a `yt:roll` row starts one, never a
row written with `sge.rolling` set, as a worker writes; the rows `sge` writes
for its own scripts never say `yt:roll`, so a roll cannot fan out; and a
hand-written `yt:pending` naming a node outside the cluster starts nothing,
which the nightly stages and asserts.

So the write side of the operator interface is a database connection and an
`insert`. The read side is three things rather than one: the rows, the `sge` row
of `yt_info('E')`, and what nodes answer each other over gRPC. Chapter 14 reads
all three.

*Example: `ex/p2/13-one-row/`.*

## Two workers: one watches the cluster, the other runs sge

The two halves run in different places and know different things, and the rest
of the chapter depends on the split.

| | does what | where it runs |
|---|---|---|
| **cluster worker** | watches the cluster, chooses the next node, tells it to run, notifies at the end | one node: the origin, or the leader if the origin dies |
| **local worker** | the real `sge` run against its own node's database, and that node's history rows | every node, when it is told |

The local worker calls `sge::migrate` inside `ytserv`, on a thread of its own,
because `sge` shells out to a blocking `psql` - and to `git` for a git source -
so both binaries must exist on every node. The connection is the one setting
`ytserv` already connects by, so no node needs another node's database
credentials and no node sees another node's rows.

What nodes do need is to ask each other, over gRPC, and the **shipped** surface
is small enough to name in full: run your part, the roll is finished, fetch the
archive now ahead of your turn, the roll is halted and why, make a plan or a
snapshot here. A reply carries the roll this node's cluster worker drives, the
run its local worker has going, its `yt:` rows and its node id.

What this is not is replication of DDL, which is chapter 01's argument; where
the scripts come from is chapter 10's, and all this chapter needs from it is
that the same scripts reach every node and each node's row records which.

<figure>
<img src="/cap/img/p2-13-one-row-every-node.svg" alt="one insert on one node reaching every node, each running its own deploy against its own database">
<figcaption><b>Figure 2.13.1.</b>
One row on any node starts it: the trigger wakes that node's service, its
cluster worker tells the next node over gRPC, and each node's local worker runs
an ordinary deploy against its own database and writes its own history row. No
node reads another's rows, and no node holds another's credentials.
</figcaption>
</figure>

## The origin applies first, the leader last

The origin always applies first, then the followers, and the leader last. The
next node is chosen at each move rather than queued in advance, so a leader
change in the middle of a roll puts the new leader last if it has not applied
yet; and if the origin is the leader, the roll starts on the leader.

A leader taking DDL locks is the node whose stall is most expensive, and if the
migration turns out to be bad it is the node you least want broken; by the time
it is reached the change has applied successfully on every follower. Both halves
are **tested** by timestamp: the nightly reads each node's `executed_on` out of
its own history row and asserts the origin's at or before every other node's and
the leader's at or after every other node's, then rolls again from the leader and
asserts that it starts there.

That is the mechanism chapter 01 argues from: a roll is a row on any node, one
ordinary `sge` deploy per node against its own database, each node keeping its
own history rows, no node reading another's rows or holding another's
credentials, and the order origin, followers, leader.

<figure>
<img src="/cap/img/p2-13-origin-first-leader-last.svg" alt="two timelines of executed_on timestamps with the origin earliest and the leader latest, and a second case where the origin is the leader">
<figcaption><b>Figure 2.13.2.</b>
The order as the rows record it. Two assertions, not one: the origin's timestamp
is at or before every other node's, and every node's is at or before the
leader's. Below, the same rule when the origin is the leader - the roll starts
there, and the reason for the ordering does not apply.
</figcaption>
</figure>

## One row per node, and no node reads another's

An operator sees a request row with an empty `target` and, beside it, one row
per node. The per-node rows are not written up front by a coordinator: each
node's local worker creates its own `yt:pending` row, `target` naming that node,
when it is told, and marks the same row when its run ends. In turn, the rows
therefore appear one at a time as the roll moves; only the all-at-once mode has
every node told together, and a halt adds one further row per node with source
`halt`. The set of rows is grown by the nodes, not expanded by anything above
them.

The history table is node-local and not synced, so each node's `sge_history`
holds that node's part only. A node reads only rows naming itself - which is
what makes a physical copy safe, because the rows a clone brings from the node
it was copied from are not its own.

The `msg` column is the vocabulary, and chapter 14 reads it back:

| `msg` | meaning |
|---|---|
| `yt:roll` | the operator's row: start a roll to this version, or one still going |
| `yt:pending` | this node was told, and has not finished |
| `yt:done` | applied successfully; on the operator's row, on every node |
| `yt:failed <reason>` | applied and failed - the roll is halted |
| `yt:failed halted <node>: <reason>` | no target: the roll is halted, whoever failed |
| `yt:abandoned` | given up by an operator: no node finishes this version |

## Serial, not parallel, on purpose

One node migrates at a time, and the integration document states it as a
decision with two payoffs. Every node not currently migrating is up and serving.
And a failure halts the roll with a **known** number of nodes migrated rather
than an arbitrary one, which is what makes chapter 14's recovery possible: an
operator who knows which nodes applied can choose between retrying one node and
abandoning the version.

The price is arithmetic. A roll's wall-clock cost is the sum of the per-node
runs, not the maximum of them; how large that sum is on a real cluster is
published nowhere, and the upper bound belongs to the migration.

## A node that is away is waited thirty seconds, and the other clocks

Liveness here is one interval and one rule. The cluster worker waits 30 s for a
quick restart, then takes another node and returns to this one later. The rule
is that the roll is **not finished** until that node has it too: the request row
stays `yt:roll` while every other node's row says `yt:done`, which the nightly
asserts directly, and closes only once the absent node comes back and applies
its part. Nodes that disagree about the last version done are themselves a roll
to finish, which is how a node that joined later catches up.

A roll has six clocks and no document collects them. The collection below is
**derived**; each interval is stated where it matters, and the worker's own
constants carry the same six values.

| interval | what it bounds |
|---|---|
| 5 s | each node re-reads its own `yt:` rows, so a row written while it was down is still found |
| 30 s | the cluster worker waits for an away node before taking the next one |
| 30 s | a node stalled mid-transfer is dropped and another asked; with none sending for 30 s the node's row fails and the roll halts |
| 60 s | a node that cannot even write its row keeps answering with that failure |
| 15 s | a leader picks up a retry, or turns a `halted` row done once every node is done |
| 10 min | a cross-node check's own limit; a roll has none |

*Example: `ex/p2/13-away-and-back/`.*

## A failure halts the roll, and the halt is written on every node

The halt is a recorded fact rather than an in-memory one, and where it is
recorded is the design. The failed node's own row says `yt:failed <reason>`; the
request row says `yt:failed halted <node>: <reason>`, and so does a row on
**every other node**. The duplication has two reasons:
nothing moves on if the failed node then goes down and takes its own evidence
with it, and a roll of another version is refused by any node holding the halt.

The nightly stages exactly that. A script failing on one node halts the roll
there, the leader's row is asserted empty so the leader is never reached, a
second roll meanwhile is refused - and then the failed node is stopped with its
row inside it, after which the leader is asserted still to know the roll is
halted and still not to have applied.

The harder case is a node that cannot even write its row - no such database on
it, say. It answers with a failure for 60 s, which halts the roll, and the
reason reaching the request row is the database's own words: the nightly asserts
that the operator's row contains `does not exist`. Recovering - retry or
abandon, and the 15 s in which a leader takes either up - is chapter 14's.

*Example: `ex/p2/13-halt-written/`.*

<figure>
<img src="/cap/img/p2-13-halt-on-every-node.svg" alt="a halt recorded in three places, with the failed node switched off and the halt still standing">
<figcaption><b>Figure 2.13.3.</b>
A halt is a row, not a fact in one memory. The failed node's own row carries the
reason, the request row and a row on every other node carry the halt, and the
leader has no row for the version at all. Switch the failed node off and nothing
moves on: that duplication is what the drawing is for.
</figcaption>
</figure>

## A worker that dies, and what keeps a script from running twice

The leader enters a roll in one place only: when the cluster worker's own node
dies, the leader takes the roll over. A leader, including a new one after an
election, asks every node about a roll and gets one of two answers - **in
progress**, held in memory, or **abandoned**, a row in the table never updated
as completed - and takes over with itself as the origin. If the origin died
before any other node had been told, nothing else changed and its own row is
found when it returns. The nightly kills the origin mid-roll, asserts the others
finish, brings it back, and asserts that its own part still stands and its
request row closes.

The answer the heading asks for is honest rather than absolute. Four mechanisms
keep a script from running twice:

- a local run still going answers "in progress" and is not started again;
- `sge`'s lock on its history row keeps a second run off that node;
- an `ytserv` killed under its `psql` leaves that script running, and the next
  run ends it first, by `application_name` `sge-roll`;
- each script's row is committed as the script ends, so a node that runs again
  does not apply a recorded script a second time.

The exception is stated plainly in the source and is stated plainly here: a
script that **ended** with no `ytserv` left alive to write its row has no row,
so it runs again, and if it cannot run twice the roll halts there for its
operator. That is the whole of the at-most-once claim. The nightly kills
`ytserv` under its `psql` between two scripts and asserts that each script was
applied exactly once on every node, that the orphaned backend is gone, and that
no false failure was recorded.

## All at once shortens the mixed window; it does not remove it

The optional mode tells every node's local worker at the same time instead of
one by one. It is set in `yt_config`, so `sge` never sees it at all: the `C` row
`sge_all_at_once` holds `*` for every roll, or a list of tables, and a roll
names its table in its row's `source`.

```sql
insert into yt_config (name, module, value)
values ('sge_all_at_once', 'C', '*');    -- or 'public.orders, items'
```

A failure in this mode **stops nothing**: the other nodes finish, the worker
notifies, and the result is the operator's problem. That is the first thing the
mode gives up; the serial roll's known number of nodes migrated is the second.

The concession is in the integration document's own terms, and it is why the
mode is not a way around the compatibility rule. The schema is still mixed, only
for a shorter time. Every node takes the DDL locks together, so none serves
writes to that table while they do. And a bad migration reaches every node. What
it shortens is the interval during which writes fail once the first node has a
new column, and chapter 12 owns why they fail.

The nightly's figures here measure the mode, not the cost of a roll. On the
container fixture, whose node list `env.sh` supplies and defaults to six, with
each node's script a 6 s `pg_sleep`, an all-at-once roll's per-node completion
times are asserted within a 12 s spread; a named table goes together within 8 s
while an unnamed one is asserted at least 9 s apart. Those are tolerances
chosen to tell "together" from "in turn".

*Example: `ex/p2/13-all-at-once/`.*

<figure>
<img src="/cap/img/p2-13-serial-vs-all-at-once.svg" alt="the two modes on one unscaled axis, with what each gives up marked">
<figcaption><b>Figure 2.13.4.</b>
Serial against all at once, with no scale because none is published. In turn,
one node is locked at a time and a failure halts with a known prefix of the
order; together, the window is shorter, every node holds its DDL locks at once,
and a failure stops nothing - so the shorter window is bought with both of the
reasons the serial roll was chosen.
</figcaption>
</figure>

## What a roll row is refused for

A refusal carries its reason on the row. That is not politeness: it keeps a CI
from waiting for something that will never happen, and it is why nothing is
marked done that did not run. Six are documented, and each is a case where
proceeding would leave the history lying.

- **A roll while one is in progress, halted or abandoned.** The worker asks
  every node over gRPC first. Two rolls begun in the same moment are documented
  as the operator's to avoid.
- **A version already done on every node at another commit.** Name a later
  version. At the commit it is already done at, or with no commit named, the
  row is marked done instead, since nothing is left to run - so a change to
  `R__` or `P__` scripts alone needs a new version to roll.
- **A new row of a halted version**, before it is retried or abandoned.
- **Another commit of a version some node runs or ran.** On the origin, whose
  worker holds the roll, such a row is answered when the roll ends - with a
  refusal, not marked done along with it.
- **A commit `git` cannot fetch, or a version `sge` cannot read.** Caught on
  the origin before any node runs.
- **A row on a node that lacks the zip or the folder it names.**

Rows waiting their turn go oldest first, and one that waits holds none of the
rows behind it. A row refused, or marked done this way, puts nothing on the
notify queue: a CI polls the row it wrote. A cross-node check asked for during a
roll is refused too, since the nodes differ by design then.

The nightly's last assertion group walks the list, including the case an
operator is least likely to predict: a row naming another commit, written while
a roll was halting, is refused, is not halted with that roll, and is still
refused once the halted roll has finished.

## One message at the end, and how a CI waits for it

On finish or failure the cluster worker puts one JSON message on the etcd queue
the `C sge_notify_queue` row names:

```json
{"db":"app","version":"1.4","commit":"3fa9c1e...","outcome":"failed","nodes":[{"node":"<uuid>","reason":"..."}]}
```

`outcome` is `finished` or `failed`, and `commit` holds what the roll deployed -
a whole commit, or an archive's tag. The worker does this itself, for the reason
the whole chapter rests on: `sge_history` is local, and an on-commit hook fires
only for a synced table. With the setting empty the outcome is logged and
nothing more; a failed roll is always logged.

From there the etcds bridge - Part 4's subject - can send the message on to
Kafka, or to a CI over HTTPS with its token in the secret store. Two of its
properties bound what a receiver may conclude: delivery is at least once, and
the queue is memory only. So a receiver drops duplicates by version and outcome
and keeps a timeout of its own; the rows, not the message, are the record.

That gives an outside CI a three-step contract, and the order is the point:

1. **Before the app**, add the `yt:roll` row with the version the release needs.
2. **Wait** - on the bridge's call, or, with no way to receive one, by asking
   any node for `yt_info('E')`'s `sge` row and the history rows.
3. **Then deploy the app.** A `failed` message stops the release.

Only a backward-compatible change goes before the app; the contract step that
removes what the old code used is its own roll afterwards. Chapter 12 carries
that rule, chapter 11 the plan and the approval before step 1.

*Example: `ex/p2/13-notify/`.*

<figure>
<img src="/cap/img/p2-13-ci-waits.svg" alt="the three-step release contract with its two waiting paths and the case that sends no message">
<figcaption><b>Figure 2.13.5.</b>
The contract a CI is written to. Add the row before the app, wait - on the
bridge's call or by polling the row you wrote - then deploy, and a failure stops
the release. Delivery is at least once and the queue is memory only, so the rows
are the record and the message is only the prompt.
</figcaption>
</figure>

## The schema gate while the schema is mixed

For the length of a roll the cluster's consistency machinery does one useful
thing: the schema gate holds a synced table whose columns differ between nodes
out of row comparison and reports it through `yt_info('W')`, so a mixed window
presents as one schema difference rather than as every row looking divergent -
and it judges that difference by the same `C sg_migration` row `sge` applies its
`S` scripts under, so the cluster applies and checks by one setting.

One consequence is this chapter's: a roll started from the leader runs the gate
the other way round, the nodes not yet migrated holding the table out of
comparison until the roll is done - **tested** by `32_schema_change.sh`. The
gate itself is chapter 14's.

## Design: a roll that judges its change first

The cluster's half of the rollout is **design**. Before any node but a trial runs
a roll, the leader judges the change for backward compatibility, from a diff
found one of three ways: the roll's own `rollout-<version>.yaml` among its
scripts, written by a CI's `sge diff` on staging; the one kept from that roll's
last verdict; or a trial on a follower paused as a spare, which runs the
migration alone and has its snapshots before and after diffed. The leader will
not pause a trial that would leave fewer participants than `min_cluster_size`.

A compatible roll goes as before, in turn or all at once. An incompatible one is
refused on the operator's row with what is not compatible (YT-E1953), unless the
operator forces it with `yt:roll force`; a forced roll goes all at once, with
writes to the tables it changes refused meanwhile (YT-E1950). A roll with no diff
and no follower to try it on is refused (YT-E1954), or forced.

While the roll runs, a rollout gate held by every node, the cluster setting
`sge_rollout`, refuses a write that sets a column the roll adds to anything but
its constant default (YT-E1951), and on a node without the column yet applies a
row holding that default without it. So a write on a migrated node that leaves
the new column alone commits on every node, where without the gate the first node
with a new column fails every write naming it until the roll is done. The gate
closes when the roll is on every node. Chapter 17 lists what it does not judge.

## What this chapter cannot settle

Two limits, and the first bounds everything above it. **A roll is not ordered
against in-flight DML.** The design analysis the worker is a subset of calls
that the real correctness problem, and the roll described here does not order a
migration against the writes running during it. The instruction that follows is
blunt: do not roll a schema change through a cluster under heavy write load on
the tables the migration touches. Chapter 01 argues it, chapter 17 has the
status.

**What a roll costs is unknown.** No source publishes a per-node duration, a
node-to-node handoff interval, or how either scales with node count. The
tolerances above are the nightly's own, against `pg_sleep` scripts, and tell one
mode from another rather than pricing a migration. That container fixture is
also the only end-to-end evidence here: no log of a roll on a production-sized
cluster exists.

## What follows

Chapter 14 reads all of this the other way round, as a diagnostic surface: the
same rows, the `sge` line of `yt_info('E')`, the per-node `msg` vocabulary, the
cross-node plan, snapshot and `pg_dump` comparisons, and the retry-or-abandon
procedure for a halted roll. Chapter 15 is what an `rppd` server function
declares it needs of a schema; chapter 17 is what the nightly verifies and what
is not wired at all.

The integration document's own closing framing is the right one to end on. The
worker is the pragmatic subset: a trigger starts it, `ytserv` moves it, each
node runs an ordinary `sge` deploy. It is enough to roll a compatible schema
change across a running cluster safely, and not enough to order a migration
against concurrent writes, which is the part the design exists to solve. Two
chapters beyond this one are reserved for restricting a rollout to the cluster,
for checking that nodes and versions are compatible, and for what to do when
they are not.

## Examples

Four are **verified** from the cluster's own test estate: the whole write side
of the operator interface, a node stopped for a whole roll, where a halt is
recorded and what survives it, and the all-at-once mode as a row the migration
tool never sees. The fifth is **simulated** and ran here - a receiver written
to the notification contract's three rules, which drops duplicates by the
sender's own tuple and keeps a timeout of its own. `ex/README.md` defines the
classes.

- `ex/p2/13-one-row/` - module `M` set, the table and trigger appearing,
  `yt_info('E')` moving from `off` to `idle`, the insert, then the rows read
  back as they are grown, each node's `executed_on` putting the origin first and
  the leader last, and the three rows that start nothing beside them.
- `ex/p2/13-away-and-back/` - a node stopped mid-roll: the others finishing, the
  request row still `yt:roll` while every per-node row says `yt:done`, the roll
  closing when the node returns.
- `ex/p2/13-halt-written/` - a script that fails on one node: its reason, the
  `halted` row on every other node, the leader's row still empty, the halt
  surviving the node's stop.
- `ex/p2/13-all-at-once/` - the setting as `*` and as a table list, per-node
  completion times compared between the two, a failure that stops no other
  node.
- `ex/p2/13-notify/` - the message for a finished and a failed roll, and a
  receiver written to the contract: duplicates dropped by version and outcome,
  a timeout of its own, the rows as the record.

## Sources

Project material:

- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - this chapter's spine. Section 5 carries the roll itself; with
  it, section 1 for the two-worker split, section 2 for module `M` and the
  `C sg_migration` gate setting, section 7 for the `msg` vocabulary and the 60 s
  answer, section 8 for the 15 s a leader takes, sections 10 to 12 for the
  concessions.
- `yt-cluster-lite/tests/topology/38_sge_worker.sh`, 979 lines, assertion groups W1
  to W27, in the nightly - the evidence for nearly every claim above: W1, W3 and
  W7 the entry point and the order, W4 and W16 the halt, W5 the leader taking a
  dead worker over, W6 the away node, W8 and W9 all at once, W14 the
  at-most-once window, W22 and W27 the refusals. Beside it `topology/env.sh` is
  the fixture, and `32_schema_change.sh` (S3, S5, S9) the gate in a mixed
  window.
- `yt-cluster/ytserv/src/state/sge_worker.rs` - the trigger's name and form and
  the six intervals, which the code carries as constants;
  `ytcluster-types/protos/rg.proto` and `cluster.proto` - the two gRPC methods
  and the five things one node tells another.
- `yt-cluster/rdbm.md`, 8.9 K, 2026-09-19, headed "Analysis only - nothing here
  is implemented" - the design the worker is a subset of.
  `yt-cluster/alerts.md`, 2026-11-05, "Nothing here is built" - that `sge`
  results reach no alert sink, and that adding them is the fourth item of its
  order of work. `etcd/bridge.md` and `etcd/queue.md` - at-least-once delivery
  and a memory-only queue.
- `sge/rollout.md`, *Change request: a schema rollout across nodes*, 2026-12-01 -
  its *Today* section for what is shipped, its decision table for what is
  designed, and its closing *Built in sge (2.6.0, 2026-12-01, published
  2026-12-02)* section for the half built and tested in the tool. `sge` 2.6.0
  **shipped** on 2026-12-02, which `release-notes/2.6.0.md` and a `Cargo.toml` at
  that version carry, and `sge/version.md` line 1 is the released 2.6.0. Beside
  them `sge/e2e/run.sh` and `.github/workflows/e2e.yml` stand up a three-node
  cluster from the published image and assert `sge`'s history on every node -
  part of 2.6.0, run `46928947673` on its release push - but they drive `sge`
  directly rather than the worker this chapter describes.
- Part 2 chapter 01, which hands this chapter the roll mechanism.

To verify before publication: the length of a roll on a cluster of a stated
size, which no document gives, and with it any per-node or handoff figure - the
numbers here are test tolerances and say so. Whether two rolls in two databases
of one cluster may run at once, and how one migration is sequenced across
several databases. What a roll does beside a concurrent reshape, a stage job or
a reconciliation repair. Answered since this chapter was drafted: `sge` 2.6.0
**shipped** on 2026-12-02, so what is left of that question is whether the
integration document, whose status header still reads 2.3.0, has been re-read
against the released tool.

<!-- nav -->
*[&larr; 2.12 Why schema is the hard part of high availability](12-why-schema-is-the-hard-part-of-high-availability.md) &middot; [up: Part 2](00-part.md) &middot; [2.14 Checking state, and recovering a halted roll &rarr;](14-checking-state-and-recovering-a-halted-roll.md)*
<!-- /nav -->
