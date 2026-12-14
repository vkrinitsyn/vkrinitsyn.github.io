---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "21"
order: 121
title: "Sharding, and placement you can plan against"
permalink: /cap/1/21-sharding-and-placement-you-can-plan-against/
---

# 21. Sharding, and placement you can plan against

> Chapter 20 decided which nodes may hold a table. This chapter decides which
> of them holds a *row*, and there are exactly two ways to decide it: the row
> says who owns it, or a hash does. The first is plannable and the second is
> not, which turns out to be the most consequential sentence in the chapter -
> and the reason the hash is hand-written rather than borrowed is that a hash
> used this way is a wire format.

## Two strategies, and the difference is not performance

| strategy | how the owner is found | plannable |
|---|---|---|
| the column names the owner | a column's value *is* the owner - a zone name, a full node identifier, or a short identifier prefix | yes |
| the ring | rendezvous hashing over the key and the live nodes, taking the top scorer or scorers | no |

The first is declarative placement. The application, or the schema's own
semantics, already knows where a row belongs - this tenant's rows live in this
tenant's zone, this device's rows live on this device's node - and the column
carries that fact. Nothing has to be computed, nothing moves when the cluster
changes size, and a planner can read the column and know where to look.

The second is arithmetic placement. Nobody declares anything; the owner is
derived from the key and the set of live nodes, and the useful property of
rendezvous hashing is that **removing a node moves only the keys that node
owned** - there is a unit test whose name says exactly that. It spreads evenly
without a coordinator and it rebalances minimally.

And it cannot be planned against, for a reason chapter 19 already drew out: the
ring is built from the live peer set, so a node arriving or leaving re-scores
keys, and a plan made a moment ago may name a node that no longer owns the
slice. The first strategy's owner is a value in a row; the second's is a
function of the cluster's current membership. Only one of those is stable
enough to write a query plan against.

*Example: `ex/p1/21-column-owner/`.*

<figure>
<img src="/cap/img/p1-21-two-strategies.svg" alt="the declarative column and the ring side by side, with a node joining and what each one does about it">
<figcaption><b>Figure 1.21.1.</b>
The declarative column and the ring side by side, with a node joining and what
each one does about it.
</figcaption>
</figure>

## Why the hash is hand-written, and why borrowing one is a bug

The ring uses a hand-written FNV-1a hash rather than the standard library's
default hasher, and the reasoning deserves to be stated as a general rule
because it generalises well beyond this project.

The standard library makes no guarantee that its default hash produces the same
value across releases. For a hash table that is irrelevant - the values are
recomputed from scratch inside one process - and for a placement ring it is
catastrophic. The hash's output decides which node owns a key. If two nodes
compiled against different library versions score the same key differently,
they disagree about ownership silently: each is certain, both are wrong about
the other, and rows start being refused or dropped at the apply with no error
that points at a hash. Worse, upgrading one node's toolchain relocates every
row's owner from that node's point of view.

So: **a hash whose output crosses a process boundary is a wire format**, and a
wire format needs a version-stable definition written down, not a convenience
borrowed from a standard library that reserves the right to change it. This is
the same class of mistake as chapter 19's hash-based partition fallback, which
is honest about being stable only within one PostgreSQL major version - and it
is the reason that fallback says so out loud.

<figure>
<img src="/cap/img/p1-21-hash-wire-format.svg" alt="two nodes scoring one key with two hash versions, and the row with two owners that results">
<figcaption><b>Figure 1.21.2.</b>
Two nodes scoring one key with two hash versions, and the row with two owners
that results.
</figcaption>
</figure>

## One shape for several spellings

Placement can be written two ways in the configuration - a short form with a
handful of flags, and a longhand field with the full rule - and there is one
function that folds both into a single internal shape. Every decision
downstream consults that shape and none of them knows which spelling the
operator used.

That is worth a sentence because the alternative is the thing that actually
happens in configuration-heavy systems: two spellings, two readers, and a
divergence that only appears when somebody uses the old one. Here the short
form's flags are the non-owner policy - what a node that does *not* own a row
does with it - and one of them, a signature-ignoring flag, has been **refused
when written** since October 2026 rather than being silently honoured. A flag
that cannot be made safe is better removed than left as a trap.

The policies that remain:

| policy | what a non-owner does |
|---|---|
| reject the outsider | it refuses rows it does not own; arriving rows are dropped |
| consume the outsider | it keeps a copy of every row, owned or not, and keeps taking updates |

The second narrows nothing. A table with that policy is placed for *ownership*
and not for storage: every node still holds every row. It exists because
ownership is also about who may *decide* a row, which chapter 19's write gate
enforces, and a full local copy is sometimes exactly what a reader wants.

## The same three points, and no check at the origin

Placement is enforced at the same three points as zones - party scoping, the
leader's write gate, the apply - and composes with them as an intersection: the
zone rule says which nodes may hold the table, the placement rule says which of
them holds this row, and a node must pass both.

What is deliberately missing is a fourth point, at the origin. A node knows its
own identity but not the live ring the leader maintains, so the origin cannot
pre-check its own write. The reason is sharp: a ring that two nodes disagree
about is a row with two owners, and a local pre-check is exactly the mechanism
by which they would come to disagree. The cost is a round trip to learn that a
write was misrouted; the alternative is a divergence nobody notices.

The live check for this is one of the simplest in the suite and one of the most
convincing: a table placed by the column that names the owner, and each row
present only in its owner's zone.

## One owner per key, which is the code and not the design

The design describes a replication factor: one primary plus *R−1* replicas per
key, with placement constraints so replicas avoid landing together. The code
fixes that count at zero extra copies. **A ring-hash table has one owner per
key.**

Everything a reader should take from this chapter about durability follows from
that sentence.

A key's single owner means node loss is row loss for the keys that node owned,
unless something outside the placement rule is holding them - and the placement
rule is what decides who holds them. It also means the commit levels that
promise several nodes cannot be honoured: the party for a row of such a table
*is* its one owner, so a `half` or `all` configuration commits on one node and
the other nodes receive the row by the asynchronous apply afterwards. That is
chapter 16's guardrail seen from its root cause, and it is why the refusal
lands where the configuration is written rather than at commit time.

The column-names-the-owner strategy is different, and it is the escape hatch
worth knowing. When the column names a *zone* rather than a node, the row's
holders are every node of that zone - so redundancy comes back, expressed as
the zone's population rather than as a replication factor. An operator who
needs placed rows *and* more than one copy of them names a zone with two nodes
in it, and the cluster's minimum-size warning (chapter 20) is the thing that
will complain if that zone shrinks.

*Example: `ex/p1/21-one-owner/`.*

<figure>
<img src="/cap/img/p1-21-zone-as-redundancy.svg" alt="a column naming a node against a column naming a two-node zone, and the copies each produces">
<figcaption><b>Figure 1.21.3.</b>
A column naming a node against a column naming a two-node zone, and the copies
each produces.
</figcaption>
</figure>

## What a placed table costs when the shape changes

Two consequences of placement show up only when the cluster or the rule
changes, and both belong here even though chapter 22 owns the protocol.

**The ring is the live set.** Only healthy, participating peers score, so an
owner going down moves its keys to another live node - which may not hold those
rows at all. The ring converges on an answer immediately and the data does not
follow immediately; that gap is what repair (chapter 23) and the shape-change
job (chapter 22) exist to close.

**Nothing is deleted when ownership moves.** After a rule change the old
holders keep their rows. A reject-the-outsider holder keeps them as a stale
copy and drops new writes as they arrive - while still being sent them. A
consume-the-outsider holder goes on taking every update, forever. The move's
job records those nodes as stale holders, detaches them automatically so they
stop receiving the table's updates, and deletes nothing unless an operator
explicitly asks for a purge. Chapter 22 has the ordering rules; the point here
is that **a placement change is not a data migration** and the system is honest
about not pretending otherwise.

*Example: `ex/p1/21-ring-move/`.*

## Placement you can plan against

Pulling the chapter together into the advice its title promises.

A planner - a reporting query, an analytics engine, a batch job - needs two
things from placement: to know where rows are, and to still be right a minute
later. The cluster answers the first for every table through its placement
surface, which says where a table lives. It can only answer the second for the
declarative strategy.

So the rule is: **place by a column the schema already owns, and use the ring
only where no planner will ever need to know.** The ring is right for spreading
a large table's write load across nodes with no coordinator and no declared
mapping. It is wrong as the foundation of anything that has to be planned,
cached, or reasoned about across a membership change. And a table with no
placement rule at all remains the most plannable of the three, which chapter 19
derived and this chapter can only confirm.

## Where the argument fails

**The design document and the code have drifted.** The placement design was
written before the configuration shape it describes; its proposed messages no
longer match the configuration in the tree, and two overlapping shapes for the
same rule existed long enough to be noted as needing reconciliation. This
chapter describes the code's behaviour and the design's intent separately on
purpose, and a reader comparing them to the project's own documents will find
the older document saying things the code does not do.

**Redundancy is the biggest unbuilt thing in this part.** One owner per key is
a hard-coded zero, not a configuration choice. Everything the design says about
replica placement constraints - avoid the same failure domain, satisfy *R*
distinct holders - describes code that does not exist.

**No measurement of placement at scale.** The live checks prove the rules on
six nodes with a handful of rows. The ring's even spread, its minimal
rebalancing and its cost under a churning membership are properties of the
algorithm rather than measurements of this implementation.

**The placement surface describes; it does not route.** Knowing where rows live
does not make a query go there. Chapter 27 is how a node reads and writes rows
it does not hold, and Part 4 is where an engine plans against the layout. In
this part, placement is a replication rule with a reporting surface.

*Example: `ex/p1/21-stale-holder/`.*

## What follows

Chapter 22 is the hardest operation in this part: changing the shape while the
cluster is serving. Moving a table's placement with no moment of two writers
and no moment of none; the backfill that is not the repair; the content-based
signal that justifies the flip; and the multi-master shard switch, which is the
problem chapter 15 handed forward.

## Examples

- `ex/p1/21-column-owner/` - a table placed by a column naming a zone, with
  each row present only in its owner's zone.
- `ex/p1/21-ring-move/` - a node removed from a ring-placed table, showing that
  only the keys it owned changed owner.
- `ex/p1/21-one-owner/` - a ring-placed table under `half`, showing the commit
  landing on one node and the others receiving the row afterwards.
- `ex/p1/21-stale-holder/` - ownership moved, the old holder's rows still
  present, the detach, and a purge run on purpose.

## Sources

- `yt-cluster/topology-todo.md` §1.3 - the two shipped strategies, the
  hand-written hash and the reason for it, the policy-folding function, the
  three enforcement points and the deliberate absence of an origin-side check.
- `yt-cluster/shard.md` - the ring as a token space, the replication factor as
  designed, the use cases behind declarative placement, and the three distinct
  meanings of "shard" in the codebase.
- `yt-cluster/az.md` §Commit-mode guardrail - the holders of a placed row read
  against the code, the hard-coded redundancy, the live-ring consequence for
  durability, and what the consume policy does not narrow.
- `yt-cluster/topo-jobs.md` - stale holders after a move, automatic detach,
  manual purge, and the rule that no data is deleted without being asked.
- `yt-cluster-lite/tests/topology/README.md` - the placement check and the fixture.

<!-- nav -->
*[&larr; 1.20 Zones, tiers and the shape as data](20-zones-tiers-and-the-shape-as-data.md) &middot; [up: Part 1](00-part.md) &middot; [1.22 Changing the shape under load &rarr;](22-changing-the-shape-under-load.md)*
<!-- /nav -->
