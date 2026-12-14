---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "23"
order: 123
title: "Divergence, and how a copy is repaired"
permalink: /cap/1/23-divergence-and-how-a-copy-is-repaired/
---

# 23. Divergence, and how a copy is repaired

> Two copies of one row can differ. This chapter is what notices, what finds
> which row, what decides which copy is right, what writes the fix - and what
> happens when there is no right answer, which is that the row is blocked
> rather than guessed. The most useful thing in it is not the repair. It is
> that a divergence detector which is *wrong* costs almost exactly what one
> that is right earns, and four of the six lowest-severity findings in this
> project's published test suite are the detector crying wolf.

## Why a divergence is possible at all

It follows from chapter 16. Below the strongest commit level a node can miss a
write and be told nothing; the apply drops rows the routing does not place on
it; a node killed between its database commit and its own log record comes back
holding rows it has no record of. None of that is a defect. It is the designed
consequence of being strong on write and eventual on read.

What has to be true is narrower and harder: the difference must be **found**,
**bounded** while it is open, and **closed** - and where it cannot be closed
honestly, it must be refused rather than resolved by a guess.

## Detection is the apply, not a scanner

Nothing scans for divergence first. The detector is the write path: a
replicated write carries the value it expects to be overwriting, and a copy
that does not match it is a miss. Both paths raise it - the ordinary apply on a
follower, and the party member's modify - which matters because a system that
checked only one of them would be blind exactly where the load is.

A miss is not a log line. It becomes a response the cluster handles: the row
goes under repair, which is the rest of this chapter.

## The descent: bounds, frames, rows

Finding *which* row differs, without comparing every row, is a descent:

1. **Bounds.** The key range the table actually occupies.
2. **Frames.** The range split into buckets over the ordered key. Each frame
   carries its low and high bound, a row count, two folded checksums - an
   exclusive-or and a sum - and the newest timestamp it saw, so a handful of
   numbers stands for a bucket.
3. **Compare.** The frames are exchanged with the peers. Equal checksums end
   the question for that bucket.
4. **Descend.** A differing bucket is split again, and again, until the
   comparison names rows.
5. **Vote.** The peers answer for the row, and a majority decides.

The split is the same ordered split chapter 19's layout surface uses, and the
cost is the same: a full index scan over the key. That is the honest price of
not keeping a Merkle tree maintained on the write path, and it is why the sweep
runs on an interval rather than continuously.

*Example: `ex/p1/23-corrupt-and-heal/`.*

<figure>
<img src="/cap/img/p1-23-descent.svg" alt="bounds, frames, the differing frame, the descent, the row">
<figcaption><b>Figure 1.23.1.</b>
Bounds, frames, the differing frame, the descent, the row.
</figcaption>
</figure>

## Three decisions inside one frame

Each of the three is a place where the obvious implementation is wrong, and all
three matter more than the folding function anyone would argue about first.

**The per-row basis is the row as a document, minus the ignored columns - not a
text rendering of it.** A text cast depends on column order, so two nodes whose
table grew the same column at different times would differ on *every row* while
holding byte-identical content. A comparison that is sensitive to the physical
layout of a table is not comparing data.

**Both folds are commutative** - exclusive-or and addition - because two nodes
never scan in the same physical order. A checksum that depended on the order
rows came back in would report every frame as different, which is the same
failure as the one above, arrived at from the other side.

**The split is by equal row count, not equal key width.** Real primary keys are
gappy: deletes, sequence caches, per-node allocation ranges. Splitting the key
*range* into equal parts gives wildly unequal row counts - one frame holding
almost everything, several holding nothing - and a descent into the heavy frame
is then the whole table. Splitting by ordered position gives equal cardinality
and exact boundaries in one index pass. Chapter 19's partition surface turns out
to rest entirely on this same decision, which is the clearest case in the book
of verification machinery paying for itself twice.

## The skip rule: do not call a moving target divergent

A row written seconds ago will legitimately differ between nodes. A detector
without a rule for that is a false-alarm generator, so two independent
conditions defer the verdict rather than producing one:

- **Temporal.** The row was seen inside a stabilisation window, configured as a
  multiple of the statement timeout.
- **Structural.** The last writer's subterm is incomplete, so the cluster itself
  has not finished with the row.

After five deferrals the row is reported as **unverifiable under load** - a
state distinct both from *verified identical* and from *known divergent*.
Collapsing those three into two is how a checker starts lying, and it is worth
saying plainly which lie each collapse tells: fold *unverifiable* into
*identical* and the checker hides real divergence; fold it into *divergent* and
it blocks healthy rows under load.

One bug lived exactly here. Re-queuing a skipped row reset its settle clock, so
a row under steady write pressure could be deferred forever without ever
reaching the five-deferral threshold - silent, and indistinguishable from a row
that was simply fine. Re-queue and first-queue are now separate operations.

## The checksum that overflowed at sixteen rows

The sum half of the frame checksum was a sum of 60-bit row hashes cast to a
signed 64-bit integer. It passes the signed maximum at about **sixteen rows per
frame**.

So no table of more than a few hundred rows could be frame-compared at all.
Every comparison, every fill and every move of such a table failed with an
out-of-range error, which the driver surfaced as the string "db error" -
chapter 22's diagnostic lesson, met again. A whole mechanism was unusable at
any realistic size, and the symptom was a three-word message.

The fix wraps the sum modulo the unsigned 64-bit range, and the sentence that
makes it a safe fix is the one worth copying: **below the signed maximum the
value is unchanged, so nodes on either side of the upgrade agree.** A checksum
is a wire format, exactly as chapter 21's placement hash is, and changing one
is a compatibility event unless the old and new definitions coincide on the
values already in flight.

## The vote, the repair, and the row that is blocked

A round votes across the peers that hold the row. If a majority agrees, the
minority copy is rewritten from it - delete then insert, locally, under a lock
the leader can see.

If there is no majority, the row is **blocked cluster-wide**: writes to it are
refused with the dedicated SQL state from chapter 16, the condition is filed as
a critical alert, the row is re-checked every minute, and it is released when
the copies agree. Blocking a row is not a failure of the mechanism; it is the
mechanism refusing to invent an answer. A cluster that guesses is a cluster
that destroys the evidence an operator needs.

The live check for the unrepairable case is a deliberate three-against-three
split on a six-node cluster: two distinct values across six nodes, no majority,
the row blocked for writes and filed as critical.

Recovery's two shapes, as the live checks exercise them: a node's copy repaired
from the majority - rows it lacks, the newest row above its own maximum, a row
only it has, an ignored column kept as it was - and a row no majority decides,
blocked everywhere and recorded, released once the copies agree.

*Example: `ex/p1/23-split-vote-blocked/`.*

<figure>
<img src="/cap/img/p1-23-vote.svg" alt="a majority repair beside a split vote, with the block and the re-check loop">
<figcaption><b>Figure 1.23.2.</b>
A majority repair beside a split vote, with the block and the re-check loop.
</figcaption>
</figure>

## The repair had never once run

This is the centrepiece, and it is a story about surfaces rather than about
repair.

Two parameter-binding defects stood in the way, and the second was only
reachable once the first was fixed - a sequence no amount of code reading
produces.

**The key-columns query.** It bound a text value to a parameter the query cast
to a table reference, so the driver inferred the *parameter's* type from the
cast and every call failed to serialize. That query is on the path of every
repair round that needs the key columns, which is all of them. So the repair
half of self-healing **had never run, once, in the product's life.**

It was invisible for a reason worth memorising: the operational surface read
*zero rounds, zero rows checked* - which is indistinguishable from *nothing
needed repair*. A healthy-looking zero is the most dangerous number in an
operational interface.

**The repair write.** With rounds finally running, the repair itself died on
the same trap one layer down: the insert bound a text value to a parameter the
query cast to a document type, and failed to serialize in the same way. The
signature in the surface was *three divergent, zero repaired, one blocked*.

And then the part that makes this a design lesson. The blocking behaviour hid
the defect **correctly**: after three failed repairs the row is blocked and a
critical alert filed, which is the right response to a repair that will not
take. But "blocked because the repair failed" and "blocked because the cluster
cannot agree" look identical in the surface. **A cluster whose repair is
entirely broken therefore presents as a cluster doing its job.**

Two further facts complete it. The repair's unit tests all passed, and always
had - none of them can bind a parameter against a real PostgreSQL, so the
entire defect class is invisible to them, which is chapter 25's thesis arriving
early. And nothing drove the repair against a live cluster until the shape
change of chapter 22 needed it: the feature that found the bug was a different
feature.

## Self-healing was write-driven, not time-driven

Found while answering a plain question - *is stale data recoverable
eventually?* The answer was yes, but only if something writes to the table
again.

The due-work scan iterated the **queue**, and the queue holds rows written on
*this* node. A node that merely *missed* rows - it was down, or an apply failed
- has nothing queued for that table, so no round ran and no sweep happened. The
sweep would have found the gap, because frames cover the whole key range and
the repair works. Nothing triggered it.

So a quiescent table stayed stale indefinitely, and the staleness was invisible
by the same zero that hid the repair.

The fix makes a second pass over *configured* tables rather than only queued
ones: a table whose queue is empty becomes due on an age trigger with an empty
row list, and the frame sweep contributes whatever actually differs - so a
round has work precisely when there is work. Two details carry their own
reasons:

- **First sight starts the clock** rather than sweeping immediately, because
  otherwise every restart would sweep every table at once: a thundering herd at
  the moment the cluster is least settled.
- **A queue-driven round stamps the clock too**, so a busy table is not swept
  twice - once on its rows, again on its age - for no gain.

The live check for this is built so it can only pass for the right reason: the
row-count trigger is set out of reach so that *only* the age path can fire, and
the table is never written again after a row is corrupted out of band. The
result reads sweep, split, one divergent, one repaired, nothing else disturbed.

*Example: `ex/p1/23-quiescent/`.*

## The same difference, as a tool

Everything above happens inside the cluster, on the cluster's schedule, and
reports a count afterwards. There is a second way to ask the question, and it
is a published library rather than a feature of this pipeline.

`diff_data` is the project's data-diff - a Rust crate and a command line,
called as a library by `ytctl` and by the schema tool `sge` - and what it
produces is the `INSERT`, `UPDATE` and `DELETE` that make a target database's
rows match a reference's. The data only: it reads just enough of a schema to
do the job, that the target has each reference column and which key a row is
matched by, and comparing the schemas themselves is `sge`'s work. Chunking is
chosen per table, from a timestamp column where one exists.

Two of its properties matter to the argument above.

**The output is SQL, before it is an action.** A reader can look at the
statements, count them, and decide; the sweep's answer is a repair that has
already happened and a number in the surface. Those are different kinds of
answer, and the section before this one is the reason to want the first kind
available: a cluster whose repair is entirely broken presents as a cluster
doing its job, and the only way out of that is a second opinion that does not
come from the same code.

**It orders what it emits.** Tables go parents first by their foreign keys,
and every delete comes after every insert and update, children first - so the
script applies as written, rather than needing the dependency order to be
rediscovered by whoever runs it at two in the morning.

So the division is by question rather than by mechanism. The sweep answers *is
this table drifting, and fix it*, continuously and without being asked.
`diff_data` answers *make this table match that one, now, and show me the
statements first* - which is the question asked during a migration, after a
restore, and by anybody who does not yet trust the answer to the first.

## Four false alarms, and one that fired three hundred times

The project's published Jepsen suite records 51 findings, every one fixed and
retested, none critical. Six are in the lowest severity class - *no data
difference* - and **four of those six are false divergence reports.** That
distribution is the most interesting fact in the suite.

**Killed between the commit and the record.** A node killed after an apply's
database commit but before its own log record came back holding the rows with
no record of them; the pull applied the subterm again over its own rows, missed,
and reported a divergence for copies that were equal. The fix made the apply
prepare the transaction, write its record, then commit it - so a node killed in
between comes back with a prepared transaction, and either the pull's commit
finishes and records it or the restart commits it.

**A two-phase step cut off by its deadline** produced the same false report
through a different door.

**A later term's write over an older term's missing tail.** A node back from a
kill held an earlier term up to a point, the members held more of it, and a new
term was elected as the node began to catch up. A write of the new term reached
it before the older term's remainder: the row the older write had created was
not there, the apply matched nothing, and a divergence was recorded. The
existing deferral looked for a *hole* in what the node held of earlier terms -
and there was none, only a missing *end*, which only the members' data version
shows. The repair then rewrote the row from the majority, and the older writes
of that row missed in turn.

The fix is two rules with a shape worth noting. A node behind the members in an
earlier term rolls back a later term's write that misses its row and leaves it
to the catch-up, which brings it after the tail - not counted against the limit
on deferrals while that lasts. And **the repair waits**: a row is repaired only
on a node that holds what the members decided, with that row's last write
closed on the whole cluster and no transaction touching it. Plus a
self-resolution rule, by whole subterm: a gap whose every row a later
transaction has written resolves itself, while a gap with only some of them
stays a gap.

**Records held undecided read as held** was the fourth.

And the one that fired three hundred times: a node restarted from a kill took a
write *before it had read its own log files* - the listener opens first - and
that write created a second file for the term under a name of its own. The
load put the term's real file over it; killed again, the next start read the
two the other way round and kept the one with almost nothing in it. The node
had lost its record of nearly every subterm of that term, pulled them all again
over rows that already held them, and read each as diverged: **305 divergence
reports on one node and 25 rows blocked for audit.** Elle still found the
history valid and every copy equal at the end - the data was fine; the
*bookkeeping* was ruined. The fix refuses to create a term's log before start-up
has read the files, and a start that finds one term in two files keeps the
fuller one and moves the other aside, logged, never loaded again.

The lesson across all five: **a wrong detector is expensive in a specific
way.** It blocks rows that were fine, it files critical alerts, it consumes an
operator's attention, and it looks exactly like a detector that is right. None
of these were filtered or thresholded away; each was traced to the bookkeeping
error behind it.

*Example: `ex/p1/23-schema-gate/`.*

<figure>
<img src="/cap/img/p1-23-false-alarms.svg" alt="the four false-alarm paths, each ending in the same 'CLUSTER DIVERGENCE' that was not one">
<figcaption><b>Figure 1.23.3.</b>
The four false-alarm paths, each ending in the same "CLUSTER DIVERGENCE" that
was not one.
</figcaption>
</figure>

## What turning the repair off does not turn off

One warning-level finding is the reason the configuration cannot opt out of
this chapter. With the commit level at half and the repair setting off, a node
outside the party took every later write of a row it already held differently -
each one a miss - and nothing stopped it or repaired it. The row drew further
apart for the whole run.

The fix separates the sweep from the response: **every** divergence now puts the
row under recovery whatever the table's setting says. The leader blocks it
cluster-wide so the difference cannot grow, it is re-checked every minute,
repaired from a majority, and released once the copies agree. A table's
configuration can turn off the *looking*; it cannot turn off the *answer*.

## Where it surfaces

The operational surface reports rounds, sweeps, rows checked, divergent,
repaired, critical and blocked, together with each table's effective
configuration - which is chapter 16's point about stored versus effective
values, in the one place an operator looks when something is wrong.

Before any checksum there is a **schema gate**: it proves both sides have the
same columns and the same primary key first, so a column skew reports as one
schema difference instead of *N* divergent rows. A detector that reports a
thousand row divergences for one missing column is a detector nobody will read
twice. The gate also reports which ignore-column set would unblock the
comparison - and, the rule that matters most, **an unknown verdict never
blocks**: a checker that cannot reach a peer must not thereby refuse writes.

Alerts have one sink, shared with the health monitor. It logs first and
persists second - because the database may be the unhealthy thing - holds a
repeat back for five minutes per source, subject and key, marks a row
**resolved** rather than deleting it when the condition clears, and never fails
its caller. The table is node-local and not replicated, which is deliberate and
also a limit: see below.

A manual round is a configuration row that becomes a job, with its status
readable, which is the pattern chapter 22 generalised and chapter 29 operates.

## Where the argument fails

**The repair writes through the cluster.** The repair's insert has the same
shape the broken copy apply of chapter 22 had - a plain write with no trigger
suppression - so every repair round-trips through the cluster as a fresh write.
It works, because the repair is delete-then-insert and the delete clears the
peer's row first. It is wasteful rather than broken, and it fails in exactly the
condition the repair exists for: a party too short to commit.

**Repair failure has no counter of its own.** The surface distinguishes
divergent, repaired and blocked, but not *blocked because the repair failed*
from *blocked because the cluster disagreed* - which is precisely the
distinction that hid a completely broken repair for the product's whole life
until then. It is named in the project's notes as worth surfacing. Whether it
has been is an open question in this book's verification list.

**A placed table has nothing to vote with.** Chapter 21's ring placement holds
one owner per key. A row with one copy cannot diverge from itself, and it also
cannot be repaired: there is no majority to repair from, and no second copy to
compare. Placement removes this chapter's problem and this chapter's safety net
in the same move, which is one more reason the guardrail refuses the commit
levels that imply several holders.

**The alert does not leave the node.** The table is node-local, a peer's alerts
are not visible to other nodes, and a node being *down* files no alert at all,
because no source files it. Delivery to a webhook, a chat channel or an email -
and the arrangement where the leader speaks for the cluster and a node falls
back to speaking for itself - is **designed and not built**. Chapter 29 is where
that boundary belongs.

**The sweep's cost is unmeasured at size.** A full index scan per table per
round is the stated price; nothing in the test estate runs it against a table
where that price would matter.

## What follows

Chapter 24 is the mechanism this part has deferred three times: real two-phase
commit, what it costs, the family of defects that live in prepared
transactions, and why the ordinary case needs two participants rather than the
whole cluster.

## Examples

- `ex/p1/23-corrupt-and-heal/` - a row corrupted out of band on one node, the
  sweep that finds it, the vote, the repair, and the counters before and after.
- `ex/p1/23-split-vote-blocked/` - a row no majority decides, blocked
  cluster-wide, the refusal an application sees, and the release.
- `ex/p1/23-quiescent/` - a table never written again after the corruption,
  healed on the age trigger alone with the row trigger out of reach.
- `ex/p1/23-schema-gate/` - one column missing on a node, reported as one
  schema difference rather than many divergent rows.

## Sources

- `yt-cluster/topology-todo.md` §1.4, §2.2b and §2.6c - the detection, sweep,
  repair, block and surfacing pipeline; the two parameter-binding defects with
  their signatures and why the second was only reachable after the first; and
  the write-driven-versus-time-driven defect with the two reasons behind its
  fix.
- `yt-cluster-lite/tests/jepsen/findings.md` - the published tally by severity;
  findings 28, 34, 38, 39 and 12 as the false-divergence family with their
  fixes; finding 47's 305 reports and 25 blocked rows; and finding 29, the row
  that drew further apart with the repair off.
- `yt-cluster/topo-jobs.md` - the frame checksum overflow and its
  compatibility-preserving fix, and the repair's interaction with a move.
- `yt-cluster/alerts.md` - the existing sink and its properties, the gaps
  (nothing leaves the node, no source for a node being down), and the designed
  delivery that is not built.
- `yt-cluster-lite/tests/topology/README.md` - the repair, alert, quiescent and
  recovery checks and what each asserts.
- *Where Rows Live*, Part 05 - the frame definition and the three decisions
  inside it, the skip rule with its third state and the settle-clock bug, the
  schema gate's unknown-never-blocks rule, and the published split-vote output.
- `diff-data/README.md` - the `diff_data` crate: the statements it emits, the
  division of labour with `sge` over schema against data, what it reads of a
  schema, the chunk strategy, and the dependency ordering of its output.

<!-- nav -->
*[&larr; 1.22 Changing the shape under load](22-changing-the-shape-under-load.md) &middot; [up: Part 1](00-part.md) &middot; [1.24 Two-phase commit, and when it earns its price &rarr;](24-two-phase-commit-and-when-it-earns-its-price.md)*
<!-- /nav -->
