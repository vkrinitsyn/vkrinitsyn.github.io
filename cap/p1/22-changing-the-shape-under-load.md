---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "22"
order: 122
title: "Changing the shape under load"
permalink: /cap/1/22-changing-the-shape-under-load/
---

# 22. Changing the shape under load

> Three things can change while the cluster is serving: a table's placement
> moves, a zone becomes a cluster of its own, two clusters become one. All
> three run on one job layer, under one invariant - never two writers, never
> none - and all three turn on the same question: what evidence justifies the
> switch? The answer that survived contact with a running cluster is *content*,
> not position. This is also the chapter chapter 15 handed the hard problem to:
> switching a live workload from one shard to another when there is no single
> writer to stop.

## The invariant, and why the rest follows from it

**Never two writers for a shard.** A placement change is a dual write: the
nodes that will own the rows join the fan-out as followers, the current owner
stays the only committer, and ownership flips when the new side demonstrably
holds the rows. Nothing in the protocol has a window where both sides commit,
and nothing has a window where neither does.

The restriction is at group level rather than node level, which matters for
reading the rule correctly: two nodes inside the owning group may both write if
the configuration says so - that is ordinary multi-master. What may not happen
is two *groups* committing the same rows while ownership is in motion.

Everything else in this chapter is a consequence. The backfill exists because
the new side has to hold the rows before it can own them. The flip signal
exists because "demonstrably" needs a definition. The job layer exists because
a dual write that survives a restart needs to be a durable record rather than a
variable in a process.

## A job is a row

Every shape change is a row in a replicated table, with a kind, a target
table, a scope, parameters, a state, an owner, who requested it, who approved
it, a reason, timestamps, and a history column that every state change is
appended to. Operators read it with `SELECT`, which is chapter 29's subject.

Four properties of that choice do real work:

- **Requested from any node.** The row replicates, so a restart or a leadership
  change resumes the job rather than losing it.
- **Approval is the leader's alone.** The transition from requested to approved
  happens only on the leader, after its checks; a follower never approves, it
  executes its part of an approved job. A refusal is recorded with its reason
  rather than disappearing into a log.
- **Locks are derived from the active rows**, not kept in a second structure
  that could disagree with them. At most one active job per table, checked by
  the leader at approval - so there is no race to arbitrate, because the one
  node that could approve two conflicting jobs is the one node that sees both.
- **States are explicit**: requested, approved, running, flipped, then done,
  failed or cancelled. A cancel is allowed up to the flip and rolls back to the
  old owner, which still holds everything. After the flip there is no rollback,
  and for a split the inverse is a combine rather than an undo.

## The move: keep the old rule until the new side has the rows

The version of this that shipped first wrote the new rule immediately and then
looked for evidence. On a *widening* move that works by luck - the old holders
are also targets - and on a disjoint move it moved nothing at all: with the new
rule already in force there was no holder outside the target set to compare
against, so the job probed the targets, found them empty, concluded the table
was empty, and flipped. The old holders kept every row; the new owners had
none. The first runs looked fine for a reason that is almost worse than the bug:
a separate defect made the targets pull the missed subterms once they held the
table, so the move was backfilled by accident, as far as the write-ahead log
still reached.

What runs now inverts the order, and the inversion is the whole fix: **the rule
in force stays until the targets hold the rows.**

- The **targets** are the nodes the new rule places the table on that the
  current rule does not - computed from the placement map, so every member
  derives the same set.
- Until the flip the old holders are the **only committers**. The targets
  receive every write through the fan-out and never through the party, which is
  chapter 19's union-versus-intersection in its original use.
- Each target **fills itself** from a live old holder, range by range: it
  compares its copy against the holder's, widening each frame over the gap
  before it, and replaces every range that differs in one local transaction,
  repeating every few seconds for as long as the move lasts.
- The leader compares each target against an old holder. Once all of them
  match it looks at each **once more**, and only then writes the new rule as a
  cluster transaction. The move ends when that rule is back as the table's
  configuration.

*Example: `ex/p1/22-disjoint-move/`.*

<figure>
<img src="/cap/img/p1-22-dual-write.svg" alt="the old owner committing, the target in the fan-out and out of the denominator, and the flip at the frame match">
<figcaption><b>Figure 1.22.1.</b>
The old owner committing, the target in the fan-out and out of the
denominator, and the flip at the frame match.
</figcaption>
</figure>

## Three bugs between a backfill existing and a row moving

Building the copy path was the easy part. Three separate defects stood between
the mechanism existing and a single row arriving, and each one presented as
"the move simply did not happen".

**A three-way answer in a two-state variable.** The function that found a
reference copy returned "nothing" for two different facts: *this node holds it,
read locally* and *no reference exists*. The readiness check treated a missing
reference as local. The move monitor runs on the leader, and a leader very
often holds no zoned table at all - so it framed its own empty copy, counted
zero rows, and reported *the table is empty*, handing ownership to a node with
no rows. That is verbatim the failure the readiness check was written to
prevent, reached through the other door.

The fix is a four-state answer, and the split that matters most is between the
last two: *every holder answered and every one holds nothing* is a statement
about the cluster, so the flip is free; *nobody could be reached* is an absence
of evidence, so the move stays open. A system that cannot tell those apart will
eventually mistake silence for emptiness.

**The backfill raced its own peer list.** The monitor's first tick comes a few
seconds after start-up, so a move resumed from a still-present request fires
while the node's peer list is empty. Every target lookup returned nothing and
each copy task returned silently - on the one code path whose two other exits
both logged. So a move that skipped its entire backfill and a move with nothing
to copy were identical in the log. It now waits for the peer, with a bound, and
says so if the peer never arrives.

**The copy's own insert fired the replication trigger.** This is the one that
actually stopped rows moving, and it is worth stating slowly: the insert that
lands a copied row fires that table's replication trigger, which turns the
copied row into a *new cluster write* and sends it to the party - which is
precisely the set of nodes that already have it, because the copy exists to
fetch what they already hold. The peers answer with a unique-constraint
violation, the trigger's cluster write fails, and the local insert fails with
it. A forty-row backfill applied one row and died, and the source node logged
forty duplicate-key failures. Doing nothing on conflict does not help: the
conflict is on the *peer*.

The fix suppresses replication inside the apply transaction, and the detail
that makes it safe is that the suppression is **transaction-local**: the
connection comes from a pool, and a connection left with its triggers off would
silently stop replicating whatever ran on it next. The same pass made the apply
one transaction and one connection per chunk; it had been opening a connection
per row.

Two diagnostic lessons fell out of the same hunt, and they generalise. The
success line was logged below the level the nodes actually run at, so "*N* rows
copied" was invisible and its absence looked identical to a copy that never
started - a once-per-operation result that a test must read has to be logged at
a level the deployment keeps. And the database driver's error display was the
literal string "db error", so the entire diagnostic was `copy apply: db error`;
finding that the real message was a replication timeout meant reading the
database's own log on the right node at the right second.

## The flip signal is content, not position

The design specified the signal as the new group's applied mark reaching the
old owner's. That could not be built: the applied mark is node-local and never
goes on the wire. Three substitutes were available:

| signal | cost | what it proves |
|---|---|---|
| put the applied mark on the wire | a new field on the ping or the repair call | subterms were applied |
| reuse the position that already travels on the ping | nothing - it is already there | a position was reached |
| compare the repair's frames over the moving range | reuses the comparison wholesale | **the rows are actually there** |

The third was chosen, and the reason is the sentence this chapter is built
around: a position proves that a node processed a sequence, and content proves
that the rows exist. For an ownership handover only the second claim is worth
anything. A node can be at the right position and still be missing rows -
chapter 19's dropped-record paths are exactly how - and a handover justified by
position would hand ownership to a node that had faithfully applied everything
it was sent and held none of what it needed.

The asymmetry that makes this safe is chapter 19's: the incoming node is **in
the fan-out and out of the quorum denominator** until the frames match. It
receives everything and counts for nothing, which is chapter 13's Spare in a
different costume.

*Example: `ex/p1/22-cancel-before-flip/`.*

<figure>
<img src="/cap/img/p1-22-flip-signals.svg" alt="the three candidate signals against what each one proves">
<figcaption><b>Figure 1.22.2.</b>
The three candidate signals against what each one proves.
</figcaption>
</figure>

## What a move does not do: delete

No data is deleted by a placement change unless the job is explicitly told to
purge. That is the owner's rule, and the mechanics follow it closely.

After the flip the old holders are **detached by the routing itself** - once
the rule changes they are outside the fan-out, so they stop receiving the
table's updates - and they keep their rows. A separate cleanup job reports how
many stale rows exist, summed across members, and purges them only when asked:
each member deletes its own stale rows locally, so nothing replicates.

The rule inside the purge is the one worth remembering: **a purge never deletes
the last copy.** A stale row goes only once a live holder inside the table's
scope answers with the same checksum for that key. A row no other node holds is
kept and counted in the job's reason. A purge is refused while the table is
moving, and a node purges nothing while a move of that table is open there.

Stale is also defined narrowly rather than by intuition: a row on a node the
routing does not place it on, and on a holder with the rejecting policy, the
rows it does not own. An unsharded table in scope and a consuming mirror keep
their rows by design, so they are not stale and a cleanup does not touch them.

*Example: `ex/p1/22-purge-keeps-last-copy/`.*

## The gap that is known and open

A fill can lose a race with a write. A range copied just before a write commits
on the holder can land on the target just after that write's apply, carrying
the row back one version. The next fill round finds the range different and
copies it again, and the leader looks at every target once more before it
writes the rule - but a write arriving in that last moment can still reach the
flip unrepaired. The repair of chapter 23 finds it after the move.

This is recorded as known and not fixed, and it is the honest shape of the
whole design: the move is eventually correct because a second mechanism
converges it, not because the handover is atomic.

## The multi-master shard switch

Here is the problem chapter 15 handed forward. Moving a workload from one shard
to another is easy when there is a single writer: stop it, drain, repoint,
start. In multi-master there is no single writer to stop - every node
originates - so there is nothing to pause that would make the cluster quiet.

The answer is to cut the **order** rather than stop the writers, and the order
is the one thing the cluster already agrees on: chapter 12's terms and
subterms. A split - the zone that becomes a cluster of its own - runs like this:

1. **The cut.** The leader refuses writes to the tables that are moving, lets
   in-flight work settle, and fixes a position *P*. It then waits until every
   node of the moving set is complete through *P*; each ping carries the
   sender's contiguous mark, so completeness is observable without a new
   mechanism. The position is taken **once** - an earlier version took it anew
   each tick, and under load the nodes applying behind the leader never reached
   a position that kept moving.
2. **The switch.** Each node of the zone installs its new configuration - a new
   cluster identity, a roster of its own nodes, a catalogue naming the cluster
   it is leaving - drops its write-ahead log, seeds at *P* as a physical copy
   would, closes the jobs it leaves behind, and starts again in its own process.
   Every node that stays sets its relay cursor for the new cluster at *P*. From
   here a cancel is refused: there is no undo, and the inverse of a split is a
   combine.
3. **Done** once every node of the zone names the new cluster on its pings. The
   old cluster records the new one, the shared tables resume, the new cluster
   elects, signs in, and the relay carries the shared tables both ways from *P*.

So the switch is a **position in the agreed order**, consistent on both sides
because both sides agree about the order before either changes identity. There
is no moment with two writers, because writes to the moving tables are refused
through the cut; there is no moment with none, because everything else keeps
committing and the moving tables resume the instant the new cluster stands.

The preconditions are refusals rather than warnings, and they are worth
listing, because they are the shape of what the operation cannot survive: the
leader must be outside the moving zone; both sides must keep their minimum
cluster size; every node of the zone must be up; and every routed table the
zone holds must either go with it - held nowhere else - or cross the relay
every way it is written. A table held on both sides that never crosses in some
direction it is written is **named and refused**, which is the only honest
answer: that table would diverge the moment the cut completed.

The combine is the inverse and pauses on both sides until the relay has
carried nothing either way for a round past the settle - where "drained" had to
be redefined once, because a round that moves no position is not the same as a
round that carries no rows, and a cluster under load moves its position on
every round through tables that never cross. Then the joining cluster's nodes
take the admitting cluster's configuration, job table and position, drop their
logs, seed there, and join as any node joining at runtime does; their leader
goes last.

*Example: `ex/p1/22-split-and-combine/`.*

<figure>
<img src="/cap/img/p1-22-cut-at-p.svg" alt="the split">
<figcaption><b>Figure 1.22.3.</b>
The split: refuse, settle, fix *P*, complete through *P*, switch, resume, with
the relay cursor starting at *P*.
</figcaption>
</figure>

## Approval from above, and locks on the participants

A shape change that spans clusters cannot be approved by the cluster that wants
it, for a reason worth stating plainly: a leader approving what it could do on
its own box adds nothing. So a flat cluster, or the top of a group, decides for
itself; otherwise the leader asks its direct uppers by zone name until one
approves, reached through a regular node there that relays to its leader - the
path a sign-in already uses, so nothing new is dialled, and a lower cluster is
never dialled from above's side of the conversation. An upper answers only for
a cluster it holds as a lower one, so nothing further up can approve by
accident; it records its approval as a row in its own job table; it refuses
while it is itself taking part in a group job on that table; and if no upper
answers within a minute, the job is refused.

Locks live on the participants rather than in one place, and the reason is a
small proof: two different upper clusters can each approve without seeing the
other, so no single node could hold a group lock correctly. Each participating
cluster records its participation as a row in its own job table, which holds
the table there under the ordinary one-job-per-table rule. Participation is
taken in zone-name order, all or none, and released on the first refusal - so
two jobs racing for the same clusters meet at the same first cluster and
exactly one of them gets it, with the loser refused and the holder named.
Measured, in the suite: two jobs requested within ten milliseconds, the loser
refused at its own lock, and done on a retry. Asked again for the same job - a
new leader resuming - a participant answers yes, which is what makes resumption
work.

## What the fault suite proves

The jobs are exercised under faults on a multi-cluster layout under load, and
the list reads like a catalogue of the ways an operator finds out this is hard:
a move loses a target to a restart mid-fill; a move back loses its leader for a
minute; a group job loses its own cluster's leader, then a participant's; a
split loses a node of its zone during the cut; the cluster that split off loses
its leader during the combine back; and a second split loses the leader of the
cluster it is splitting, during its cut.

The assertion in every case is the same, and it is the right one: each job
resumes and ends as it would have, every job row on every cluster finishes with
a reason, and no lock is left behind.

The counts, as the project records them: the job-layer suites at 41, 44, 49 and
54 checks all passing, the fault suite at 155, and the placement move's own
live check at 9 of 9 - a table moved from one zone to two on a six-node
cluster, with no row lost and none duplicated. Three of those nine assertions
exist because the earlier version of the test could not have told the
difference: the comparison is guarded against comparing two empty tables, the
backfill count proves the copy moved something rather than finding the rows
already there, and the flip's *reason* is read, so a real frame comparison is
distinguishable from the "table is empty" shortcut.

## What the shape change found elsewhere

A new operation walking old paths in a new order is the cheapest bug-finder a
project has - chapter 18 said it about the leader handover, and the shape
change proves it at a larger scale. Three of its finds were defects in the
write path that had nothing to do with topology:

**A non-holder's log had a gap at every write it was not routed.** The apply
side dropped rows the node was not routed, but recorded nothing about the
subterm - so the gap was never filled: a pull brought the rows and the same
filter dropped them again. One gap marks every synced table behind on that
node, and on a leader that meant the whole cluster refused writes. A subterm
whose rows were all dropped is now recorded as committed without rows, and the
fan-out sends members outside the party the subterm without its rows, which
they record the same way when their own routing agrees - and otherwise they
record nothing and pull the rows, so a node whose view of a moving table
differs from the writer's never skips rows it should hold.

**The origin skipped the fan-out when the party was the table's whole node
set** - the usual case for a small zone. The members outside it never heard of
the subterm, the leader's check-ins waited on the gap, and writes timed out;
and a move's targets, which are in the fan-out and never in the party, missed
every write. A scoped write now always fans out to the members outside its
party.

**A node routed its own rows by its cluster's name rather than by its own zone
row**, so every member read itself as being in the same place and a zone move
never flipped. Self-routing now takes the node's own zone row, and the
cluster-wide name is kept for cross-cluster identity only.

Two more - a checksum that overflowed on any table with more than about
sixteen rows to a frame, and a restarted node holding a hole no pull could fill
- belong to chapters 23 and 25, which carry them properly.

## Where the argument fails

**The flip is cleared locally rather than cluster-wide.** The request row is
consumed by the flipping node's own configuration, and it was observed live
that two nodes of six ended with the row cleared while four still had it set -
so the cluster disagreed about whether a move was pending, and the nodes that
had cleared it did not rejoin the move after a restart. The same note records
that the configuration table had no unique constraint on its natural key and a
node was observed holding two rows of the same name, which makes "which value
does the loader see" arbitrary. Whether the natural-key work of chapter 16
closed the second half is an open question in this book's verification list.

**One stuck run in nine has no explanation.** The move's own observability was
rebuilt because the tick's verdict was invisible; one failure survived that
rebuild unexplained, and it is recorded as such rather than rounded away.

**The repair and the move had to be taught about each other.** With repair
enabled, a widening move's new owners - still filling, and more numerous -
out-voted the old owner, and the repair "repaired" the old owner's rows away:
zero of forty rows on the side that had them all. A move deletes nothing and a
repair restores the majority, and they met. The repair now leaves a moving
table's divergent rows alone, says so once a round, and judges them again after
the flip. Two correct mechanisms with opposite jobs is a failure mode that
neither one's tests can find.

**The fill-versus-write race is open**, as above.

**Nothing moves a large table.** The fixtures move tens of rows. The copy's
chunking, its transaction size and its cost against a table under write load
are untested at any scale an operator would call a migration.

**Cross-cluster shape changes depend on machinery this part does not cover.**
Once the secret store and transport security are enabled, a split is refused
without them, and what a split does about keys is Part 3's subject. This
chapter describes the topology operation; it does not describe that half.

## What follows

Chapter 23 is the mechanism this chapter has been leaning on at every turn:
how a divergence is found, how a copy is repaired from the majority, and what
happens to a row the cluster cannot agree about - which is blocked rather than
guessed.

## Examples

- `ex/p1/22-disjoint-move/` - a table moved between two disjoint zones, with
  the targets filling, the comparison, and the flip's recorded reason.
- `ex/p1/22-cancel-before-flip/` - a move cancelled mid-fill, and the old owner
  still holding everything.
- `ex/p1/22-purge-keeps-last-copy/` - a cleanup with purge where one key has no
  other holder, kept and counted in the job's reason.
- `ex/p1/22-split-and-combine/` - a zone split into its own cluster at a
  position, then combined back, with the relay cursor at the cut.

## Sources

- `yt-cluster/topo-jobs.md` - the job layer and its rules; the move as a job
  with targets, fill and flip; the stale definition, the detach and the purge
  rule; split and combine with the cut, the switch and their preconditions;
  approval from above and participation locks; the phase findings, including
  the non-holder log gap, the skipped fan-out, the self-routing defect and the
  fill-versus-write race; and the fault suite.
- `yt-cluster/topology-todo.md` §2.2, §2.2b, §2.2c and §2.6f - the three bugs
  between the copy existing and a row moving; the flip-signal options and the
  reason content won; the locally cleared request row and the duplicate
  configuration rows; and the observability rebuild with its one unexplained
  run.
- `yt-cluster/topology.md` §Invariants - never two writers, the party spanning
  two groups during a move, and the collapse rule.
- `yt-cluster-lite/tests/topology/README.md` - the placement-move check and what its
  three added assertions exist to distinguish.

<!-- nav -->
*[&larr; 1.21 Sharding, and placement you can plan against](21-sharding-and-placement-you-can-plan-against.md) &middot; [up: Part 1](00-part.md) &middot; [1.23 Divergence, and how a copy is repaired &rarr;](23-divergence-and-how-a-copy-is-repaired.md)*
<!-- /nav -->
