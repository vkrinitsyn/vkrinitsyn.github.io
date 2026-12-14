---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "10"
order: 110
title: "Not in the application"
permalink: /cap/1/10-not-in-the-application/
---

# 10. Not in the application

> The rule that leaves the database does not disappear - it is rewritten as
> infrastructure. A shard router, a dual write, a saga, an outbox, a
> reconciliation job: five distributed-systems algorithms, written once per
> service, each correct only under assumptions nobody wrote down. This chapter
> prices them in code, in correctness and in the next engineer's week, against
> the same rule declared once beside the data.

## The second half of chapter 09

Chapter 09 ended on a sentence that needs the other half: a rule the business
can say out loud is either enforced by something that cannot be bypassed, or it
is not enforced. That is true, and on its own it sounds like an accusation
against teams who did the work. They did do the work. The rule that left the
database did not vanish into negligence - it was reimplemented, carefully, in
the service layer, and the artefacts have names that appear on architecture
diagrams and in job descriptions.

This chapter is about those artefacts. Not whether they are competent - they
usually are - but what they cost, and against what.

The honest comparison is not "a saga against a magic absence of distributed
systems". It is: this algorithm, implemented in application code by a team
whose subject is insurance claims or freight or payroll, against the same
algorithm implemented once inside the database and configured per table. Both
sides have a cost. One of them is a configuration field, and the other is a
subsystem with a maintainer.

## The five, and what each one replaces

| The pattern | What it stands in for | What it costs in code | What it costs in correctness |
|---|---|---|---|
| **shard router** | the database knowing where a row lives | a topology map in the application, a client per shard, a key-to-shard function duplicated in every language the shop uses | a cross-shard statement has no transaction; the map and the topology drift |
| **dual write** | one atomic commit across two stores | a second client, a retry loop, an error path per store | there is no window in which both writes are known to have happened; a crash between them is undetectable afterwards |
| **saga** | a transaction that spans services | one compensating action per step, a state machine, a persistent instance per workflow | compensation is not rollback: between the step and its undo the wrong state was visible, and some steps have no undo |
| **outbox** | the commit and its notification being one event | an events table, a delivery worker, a consumer idempotency key | correct, and at-least-once: every consumer must be written to see each event twice |
| **reconciliation job** | the constraint | a nightly diff, a report, a repair script, somebody to read it | the invariant is not enforced; it is *measured*, after the fact, with a window the length of the schedule |

Every row of that table is a real engineering answer to a real problem, and
four of the five are the standard answer. None of them is a mistake. The
argument of this chapter is narrower and, I think, harder to dismiss: each one
moves a *database* concern into *application* code, where it is written once
per service, differently each time, and where nothing holds it to the rule it
came from.

<figure>
<img src="/cap/img/p1-10-five-rewrites.svg" alt="the five patterns as one picture">
<figcaption><b>Figure 1.10.1.</b>
The five patterns as one picture: what each one puts in the application, drawn
against the one declaration it replaces.
</figcaption>
</figure>

## The shard router

The pattern: the application computes which node holds a row, opens a
connection to that node, and sends the statement there. A routing table, or a
hash function, or a tenant-to-shard map in configuration.

What it buys is real - it is often the only way to get a large table onto
several machines at all. What it costs is in three places.

**The map is a second source of truth.** The topology is in the infrastructure
and a copy of it is in the application, and the two are updated by different
people at different times. A shard split is now a deployment, and the window
between the two deployments is a window in which reads and writes land on the
wrong node. Nothing in either system knows that: the statement is valid SQL
against a database that exists.

**The key function spreads.** A key-to-shard function is small and easy. It is
also needed by the web service, the batch importer, the analytics exporter and
the operations script, which are often in three languages. Every copy must
agree on the hash, the number of buckets, the handling of a NULL key and the
rounding. They do, until one of them is upgraded.

**A cross-shard statement stops being a statement.** The single hardest cost
is not the routing but what the routing forbids: two rows on two shards can no
longer be written in one transaction. Whatever invariant held between them is
now the application's, which is where this chapter started. So a shard router
usually arrives with a saga or a dual write behind it, and the costs compose.

*Example: `ex/p1/10-write-from-every-node/`.*

## The dual write

The pattern: the application writes to the database and then to the other
system - a cache, a search index, a queue, a second database.

```
BEGIN;  UPDATE orders SET state = 'paid' WHERE id = 42;  COMMIT;
index.update(42, state: 'paid');     -- and if this never runs?
```

There is no sequence of two independent commits with the property that either
both happen or neither does. That is not an implementation detail to be fixed
with a better client library; it is the thing two-phase commit exists for, and
it is why chapter 24 can state precisely when 2PC is required: when one
user-visible decision spans data on more than one node and a constraint must
hold across them.

The dual write's failure mode is particularly unkind because it is
**invisible after the fact**. A crash between the two writes leaves the
database correct, the index wrong, and no record anywhere that the pair was
ever intended. The only way to find it later is a reconciliation job, which is
the fifth row of the table. The dual write does not remove the need for the
constraint; it converts the constraint into a scheduled search.

*Example: `ex/p1/10-dual-write-window/`.*

<figure>
<img src="/cap/img/p1-10-dual-write-window.svg" alt="two commits on a timeline with the interval between them shaded, and the three states a crash can leave">
<figcaption><b>Figure 1.10.2.</b>
Two commits on a timeline with the interval between them shaded, and the three
states a crash can leave.
</figcaption>
</figure>

## The saga

The pattern: a long-running business operation is modelled as a sequence of
local transactions, each with a compensating action, and a coordinator that
runs the compensations backwards when a step fails.

A saga is a legitimate and well-studied design, and for a workflow that really
does span organisations - a payment provider, a carrier, a credit bureau - it
is the correct shape. The problem is the cases where it is chosen because a
transaction was unavailable inside one system that could have provided one.

Three costs, in increasing order of how much they hurt.

**Compensation is not rollback.** A rollback leaves no trace; a compensating
action is a new, visible event. The seat was booked and then unbooked; the
money was taken and then refunded; the e-mail went out. Between the step and
its compensation, the wrong state was real, and anything that read it - a
person, a report, another service - acted on it. Chapter 03 makes the same
point from the observer's side: an acknowledged value that is later withdrawn
is the failure mode the whole definition of consistency exists to prevent.

**Some steps have no undo.** Sending a message, calling an external API that
charges, printing a document, releasing a key. For those, the saga's answer is
to order the steps so the irreversible one is last - which works, and is
exactly the design discipline that a transaction would have given for free.

**The state machine is now a product.** A saga needs durable instances, a
scheduler, timeouts, retries, idempotent steps, an operator view of stuck
workflows, and a migration path for in-flight instances when the business
process changes. That is a subsystem. It will be maintained by the team whose
actual subject is freight.

<figure>
<img src="/cap/img/p1-10-saga-vs-rollback.svg" alt="a rollback and a compensation on the same timeline">
<figcaption><b>Figure 1.10.3.</b>
A rollback and a compensation on the same timeline, with the interval in which
the wrong state was visible marked on the second.
</figcaption>
</figure>

## The outbox

The pattern: the event is written into an `outbox` table in the *same*
transaction as the business change, and a separate worker reads that table and
delivers.

The outbox is the one on the list that is actually correct, and this chapter
should say so plainly. It works because it refuses to be a dual write: there is
one commit, and the thing that must be atomic with the business change - the
record that an event is owed - is a row in the same database. Everything after
that is delivery, which is allowed to be late.

Its costs are honest ones, and they are the price of at-least-once:

- the worker is a service, with its own deployment, lag metric and failure mode;
- every consumer must be idempotent, which is a requirement on code written by
  other teams, enforced by convention;
- the event is delivered after the commit, so the consumer's view trails;
- the table is hot, append-mostly, and needs pruning, which is a second job.

Chapter 06 ends on the same shape from the other direction - the append-only
log - and chapter 08's figure for this is the reference row: the write that
decides should be the write that is enforced. The outbox satisfies that. It is
on this list because it is frequently cited as evidence that the application
*can* carry the guarantee, and what it actually demonstrates is narrower and
more interesting: it carries the guarantee **by putting the critical part back
inside a database transaction**.

*Example: `ex/p1/10-outbox-vs-cluster-tx/`.*

## The reconciliation job

The pattern: a scheduled process compares two systems, or a table against
itself, finds the rows that disagree, and reports or repairs them.

This is the pattern that admits what happened. The constraint is not enforced,
so it is measured. A nightly job is a constraint whose window is twenty-four
hours wide and whose enforcement is a human reading a report.

It is not worthless. It is how a business discovers it has a problem, and
chapter 06 was careful about exactly this: a bank runs reconciliation after the
fact, deliberately, with a department, a regulator and a reversing entry -
because for a bank the normal mode of operation is that money moves between
institutions it does not control. The distinction that matters is whether
reconciliation is the *design* for an invariant that could have been enforced
at the write, or the *audit* of one that genuinely could not.

The cluster's own repair path is the same mechanism used for the second
purpose, and chapter 23 covers it: a row whose copies differ is blocked rather
than guessed, repaired from a strict majority where the table asks for it, and
reported where there is no majority. That is reconciliation as an audit of a
physical failure, not as a substitute for a constraint.

## What the five have in common

Set the five side by side and the shared shape is not "they are wrong". It is:

1. **Each is a distributed-systems algorithm.** Routing, atomic commit,
   compensation, reliable delivery, convergence. These have literature,
   failure modes and decades of adversarial testing behind them.
2. **Each is written once per service.** Not once per company - once per
   service, because the code lives with the service that needs it, and the
   next service writes its own with a different key function, a different
   retry policy and a different idea of what idempotent means.
3. **Each is correct only under assumptions that are not written down.** The
   map is current. The consumer is idempotent. The compensation is possible.
   The clock is roughly right. The job ran last night.
4. **None of them is reviewable as a rule.** Chapter 07's argument applies
   verbatim: the rule is no longer a line in a schema that six people can read
   in one sentence. It is an emergent property of several files, and there is
   nowhere to go to ask what the rule *is*.
5. **The business pays for the cost of enforcement twice** - once in the
   milliseconds a configured guarantee would have taken, and again in the
   engineering weeks the substitute takes, which do not show up in any latency
   table.

That fifth point is the one worth carrying. Chapter 08 measured the price of
crossing the line: 16.134 ms a write instead of 2.686 ms, on the three-node
rig of chapter 01, at concurrency 1, on the realistic 80/20 mix. Chapter 02
measured how rarely a real schema needs it: a handful of cross-boundary tables
out of hundreds. The substitutes on this list are chosen, repeatedly, to avoid
a cost that applies to a small minority of tables - and they are paid for on
all of them.

## The same rule, declared once

The alternative is not "a magic database". It is a narrow and testable claim:
the algorithm belongs in the engine, declared per table, so that the
application contains the business and nothing else.

What that looks like today, in this system, and what it does not yet look
like:

| Instead of | The declared form | Status |
|---|---|---|
| a shard router in the application | every node takes writes; a client connects to any node and writes any row the node holds | **shipped**, and chapter 02's measurement is of exactly this |
| a shard router for rows this node does *not* hold | the write is accepted through the table's view and lands at the owner | **design** - specified in detail, no code yet; chapter 27 |
| a dual write between two nodes | one cluster transaction, per-table `nodes` / `at_least` deciding how far it must reach | **shipped**, and measured in chapter 08 |
| a saga across nodes of one cluster | two-phase commit, entered only when the transaction's own boundary spans nodes | **shipped**; chapters 19 and 24 |
| a reconciliation job as a design | a row whose copies differ is blocked, repaired from a majority, or reported | **shipped**; chapter 23 |
| a key function in four languages | the boundary derived at runtime from the entity in the statement | **shipped**; chapter 19 |

Two of those rows are the whole of the second half of Part 1, and the next
chapter starts it from the most boring possible place, which is also the point:
the node is a PostgreSQL you already have.

## Where the argument fails

Four places, and they are not small.

**A real system boundary.** A payment provider, a carrier, a tax authority, an
e-mail service. There is no shared transaction to be had, the saga and the
outbox are the correct designs, and nothing in this book suggests otherwise.
The test is ownership: if both sides of the invariant are in databases the same
organisation runs, the pattern is standing in for a transaction. If they are
not, it is doing its job.

**Heterogeneous stores on purpose.** Rows in PostgreSQL, documents in a
document store, events in a log, objects in S3, because each is genuinely
better at its part. The dual write between them is a real dual write. Part 4
is about the versions of this the cluster absorbs - a queue, a bridge, an
analytical sink - and absorbing some of them does not absorb all of them.

**Organisational boundaries that are not going to move.** Two teams, two
release trains, a contract between them. The architecture follows the
organisation whether or not that is efficient, and an engineer who proposes
one shared schema across that boundary is proposing a reorganisation, which
is not theirs to propose.

**The substitute is already built and works.** A saga that has run for three
years, is understood, and has an operator view is not worth replacing with a
configuration field. The argument here is for the next decision, not for a
rewrite. Chapter 08 said the same about moving a read inside a write: the
rewrite is not always available, and the honest advice when it is not is to
write down which rule is unenforced and where.

## What follows

The rest of Part 1 is the mechanism, and it is organised so that each chapter
answers "what replaces the thing I would have written". Chapter 11 is the
substrate - a node is a vanilla PostgreSQL, and the extension boundary is what
makes that claim checkable rather than rhetorical. Chapter 12 is the
coordinator, which arbitrates and assigns and is not on the write path.
Chapters 13 to 15 are membership, the write path to the microsecond, and the
read path. Chapters 16 and 17 are the configuration surface and the procedure
for choosing per table, which is where this chapter's table of substitutes
turns into six rows of a schema.

## Examples

One is **simulated** - a program with no database in it, run, with its real
output in the directory. Two are **illustrative**. `ex/README.md` defines the
classes.

- `ex/p1/10-write-from-every-node/` - the write, on each node in turn, and
  what each node can see afterwards. The interesting thing about that file is
  what it does not contain: no node name, no key range, no hash, no map. Beside
  it sits the router written out in full - the map, the lookup every service
  passes through, the cross-shard decomposition with no planner behind it, and
  the stale map whose write lands on the old shard and is discarded at the next
  clean-up with no error on either side. Closing that last one needs four
  mechanisms, and each is a consensus problem wearing ordinary clothes.
- `ex/p1/10-dual-write-window/` - **simulated.** The claim above is
  absolute, so it is tested exhaustively rather than sampled: five strategies,
  and each killed at every step boundary in turn. Reordering moves which store
  is wrong. A retry adds a step and therefore a crash point - it closes the
  window where the second write fails, not the one where the retrier dies.
  Compensation still splits, and when it does run the database's history reads
  `paid -> unpaid`, so the wrong state was real between two commits. The outbox
  is the only strategy with no split left after recovery, and it has one
  commit.
- `ex/p1/10-outbox-vs-cluster-tx/` - the same change written twice, with all
  four of the outbox's costs present as the code or the query that bears each
  one: the claim function with `SKIP LOCKED`, the stable key a consumer must
  refuse a repeat of, the lag and stuck counts, the prunable count. Then the
  same two statements against a cluster, where the configuration is two rows
  and nothing is in flight - followed by what is not being claimed, since the
  write is priced at the setting. Last, the eight questions a consumer actually
  asks, answered for both: `SKIP LOCKED` buys throughput and spends the
  ordering, and events in flight across a schema change are a migration with no
  type checking in it.

## Sources

- `cap.md` §§2 and 4 - the product's own statement that any node accepts
  writes and that clients connect to any node, which is the claim this chapter
  tests against the substitutes.
- `yt-cluster/infinite-dml.md` - writing rows this node does not hold: the
  view, the ephemeral copy tables, the pull call and the per-table settings.
  Cited as **design**; its own first line says analysis and architecture, no
  code yet. Chapter 27 carries it.
- `yt-cluster/arch1_22.md` - cluster-wide locks and sequences from SQL, as the
  shape of "declared once beside the data" rather than coordinated in the
  application. Cited at mechanism level.
- `yt-cluster-lite/tests/cluster-test3.md` - the prices quoted from chapter 08.
- `yt-cluster-lite/tests/jepsen/findings.md` - the blocking rule for a row whose
  copies differ, and its SQLSTATEs. Published by the project.
- PostgreSQL documentation, *Two-Phase Transactions* - `PREPARE TRANSACTION`
  and its guarantees, for the dual write's contrast.

<!-- nav -->
*[&larr; 1.09 The bill for avoiding it](09-the-bill-for-avoiding-it.md) &middot; [up: Part 1](00-part.md) &middot; [1.11 A node is a PostgreSQL you already have &rarr;](11-a-node-is-a-postgresql-you-already-have.md)*
<!-- /nav -->
