---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "20"
order: 120
title: "Zones, tiers and the shape as data"
permalink: /cap/1/20-zones-tiers-and-the-shape-as-data/
---

# 20. Zones, tiers and the shape as data

> A zone is a string. A tier is an integer. Both live in ordinary
> configuration rows that replicate the way every other row replicates, which
> means the cluster's shape is data rather than deployment - and a shape that
> is data can be read by the same code that reads a commit level, changed by a
> job, and audited with a `SELECT`. This chapter is the first half of
> chapter 19's intersection: which *nodes* may hold a table.

## The shape is rows, not deployment

A node knows one thing about itself from its own instance configuration: the
name of the zone it is in. Everything else about the shape comes from
configuration rows that replicate inside the cluster - one row per node saying
which zone that node is in, and one row per zone saying which tier it sits on.
Every node therefore builds the same placement map from the same rows, without
asking anyone and without a new protocol.

That choice is worth dwelling on, because the obvious alternative was taken
first and abandoned. The design originally called for a zone to be a field on
the peer record, filled in as nodes met each other - which needs a wire field,
a gossip path, and a reconciliation story for when two nodes disagree. What
shipped instead routes the shape through the configuration table that already
replicates, already resolves at read time (chapter 16), and already has a
recovery story. Three per-node fields from the original design are still in the
tree, unwired, and the decision recorded about them is to delete them: a dead
field beside a live map is the confusing half-state, not a fallback.

Per table, the routing rule is one field with four parts: the zones that hold
the table, the zones that may *originate writes* to it, and two booleans that
say whether its rows may travel up or down a tier. It is read from the same A
row as everything else in chapter 16, with the same sparse-plus-default
resolution, and it is inert when absent.

*Example: `ex/p1/20-map-from-rows/`.*

<figure>
<img src="/cap/img/p1-20-shape-as-rows.svg" alt="the two kinds of row on the left, the placement map each node builds on the right">
<figcaption><b>Figure 1.20.1.</b>
The two kinds of row on the left, the placement map each node builds on the
right.
</figcaption>
</figure>

## Three enforcement points, again

The same three points chapter 19 named, now with their zone meaning:

| point | what it does with zones |
|---|---|
| party scoping | a peer in a zone that does not hold the table is not a candidate |
| the write gate | the leader refuses a write that originates in a zone that may not write this table |
| the apply | a record that arrives at a node outside the routing is dropped, not stored and hidden |

The middle one is the interesting one. "Which zones may write" is a different
question from "which zones hold the rows", and a system that only had the
second would let any holder originate a change - which is exactly what a
read-only downstream mirror must not do. The third one is the cheap insurance:
a node that receives a record it should not hold does not quietly keep it where
a later read could serve it.

## "Up" had to be defined before it could be enforced

The two booleans - do not go up, do not go down - existed on the wire long
before they meant anything, for a simple reason: nothing in the system defined
which direction was up. A zone was a label, and labels have no order.

A tier gives them one. Zones carry a tier number, zero is the top, and from
that three things follow mechanically:

- a **direction** from this node to any other - up, down, or neither;
- a **crossing test** that is membership *and* the tier hop together, so a
  record is filtered only when both the zone rule and the direction say so;
- the scope computation calls that test per peer, so the two cannot drift apart
  - which is the same lesson as chapter 19's denominator, learned once and
  applied here without a defect to teach it.

The default is the important part: the direction is *neither* for a node in the
same zone, for an unzoned node and for an untiered zone. A flat cluster can
therefore never be filtered by accident. Nothing about tiers can bite a
deployment that has not opted into tiers, because the question "which way is
up" has no answer there and the rules that depend on it do not fire.

*Example: `ex/p1/20-tier-direction/`.*

<figure>
<img src="/cap/img/p1-20-direction.svg" alt="two tiers, a table marked 'do not go up', and the three points that refuse it">
<figcaption><b>Figure 1.20.2.</b>
Two tiers, a table marked "do not go up", and the three points that refuse it.
</figcaption>
</figure>

## What the rules are for

Three shapes come out of two rules, and they are the three the design set out
to serve.

**Configuration flows down and does not come back.** A top-tier cluster holds
the dictionaries, the catalogues, the rate cards. They are written once at the
top and read everywhere below. Marking them "do not go up" costs nothing
because nothing below writes them; marking the edge's own tables the same way
is what matters.

That last clause needs a qualification, because the marking only bites where a
crossing exists. An edge table marked "do not go up" and held nowhere above its
own zone has nothing to refuse: the crossing test reads no upward peer and the
rule filters nothing, which is the shape of a table whose whole point is to
stay put. Three shapes, and only the third is what the sentence is about.

- **Held in its own zone only** - the marking is redundant. Membership already
  refuses every candidate above, and the direction rule never gets a say.
- **Held in every zone** - the direction rule is the only thing stopping the
  climb, because membership admits the whole cluster.
- **Held in its own zone and above** - the marking is the point. Membership
  admits the upward peer and direction is what withholds the record from it.

`ex/p1/20-tier-direction` counts a fixture where the edge event table reads
three upward peers by membership and zero by direction, which is the first
shape wearing the second's clothes.

**Big tables do not climb.** An edge cluster's event table, its device
telemetry, its per-user history - these are the tables whose whole point is
that they stay where they are generated. Without a direction rule, a table
replicated to a zone that happens to be a tier above is a table being copied
upward forever. With one, it is refused at three points.

**A zone owns its users' rows.** The per-user case - a zone per tenant, per
device owner, per region - is placement by zone plus the write-origin rule: the
rows live in that zone, and only that zone may write them. Chapter 21 is the
version of this that decides *per row* rather than per table.

*Example: `ex/p1/20-zone-write/`.*

## What the live checks prove

Three of the topology suite's checks exist for exactly these rules, on a
six-node fixture:

| check | what it asserts |
|---|---|
| zone placement | a write originating in a minority zone is accepted, lands on both nodes of that zone, and reaches none of the other four |
| tier direction | the "do not go up" rule keeps a lower-tier table off the top tier |
| write origin | a zone holds the table, and only the permitted zone may originate writes to it |

The first one is the one to read twice. "A minority-zone write is accepted" is
not a weakening of anything: the zone is the table's whole world, so two nodes
out of six are not a minority of the table's holders - they are all of them.
That is chapter 19's denominator rule doing visible work. A reader who expects
a two-of-six write to be refused is applying a cluster-wide majority to a table
that was never cluster-wide.

## Creating and deleting a zone is a job, and the delete is the hard one

Adding a zone is a configuration row, and it applies live: the row replicates,
every node rebuilds its map, and the zone exists. Wrapped as a job, it waits
until every member - and every linked cluster holding the catalogue - reports
the zone in its own map, so "created" means *known everywhere* rather than
*written once*.

Deleting one was a runtime gap, and the shape of the gap is instructive: a
deleted configuration row arrives at the other nodes as its key alone, and the
placement map kept the entry until the next restart. So a deleted zone went on
existing, in memory, on every node that had not been restarted - which is the
worst kind of stale, because nothing was obviously wrong. The fix rebuilds the
map from the rows on any configuration delete, which is the same thing the
roster already did for node rows.

The precondition is the useful part. A zone with a node still placed in it, or
a table still routed to it, is **refused** - and the refusal names the nodes
and the tables, so the operator knows what to move first. There is a force
flag, and it is narrow: only for a zone whose nodes are all gone. That ordering
is not fussiness. A zone deleted under a live table is a table whose routing
rule names something that no longer exists, and chapter 16's read-time
resolution would then quietly resolve it to a default.

The flag is narrower still than that sentence sounds, and enumerating the
states is what shows it. Where no table is routed to the zone, the plain delete
already succeeds and the flag is not needed. Where the nodes are still up, the
flag is for a different situation by its own definition. One state is left -
nodes gone, table still routed - and it is exactly the state the paragraph
above calls dangerous. So the sentence has two readings: if the flag bypasses
the node half of the precondition only, the table half still binds, the delete
is still refused, and the flag's one honest job is clearing the configuration
rows of decommissioned hardware; if it bypasses whatever remains once the nodes
are gone, it is a way to reach the state this chapter forbids. What is missing
is not that the flag is narrow but **which of the two preconditions it
narrows**.

*Example: `ex/p1/20-zone-delete-refused/`.*

## Three layouts were designed; one is built

The design offered three ways a zone could relate to the cluster, and they are
very different in cost:

| layout | what it means | state |
|---|---|---|
| a flat tag | a label used to scope rows; one election, one term | **shipped** |
| a sub-cluster with a relay | nodes share a zone, one of them relays for the group; still one election | **not built** |
| a zone that is its own cluster | its own term, its own leader, parent and child edges | **not built** |

The third one is where the honest ruling matters. A real per-zone sub-cluster
needs its own term counter and its own leader triad, and the owner's decision
was not to build it: *a node that needs its own leader and terms is a
neighbour cluster*, not a zone inside this one. Chapter 26 is what that
decision turned into - linked clusters, each with its own consensus, joined by
a relay rather than nested inside one election. A node may still take a lease
on a shard's subterms and issue them as a holder, which is chapter 18's lease
and not a leadership.

So this chapter's mechanism is the cheapest of the three on purpose, and it is
the one that covers the cases above. The two unbuilt layouts are not
prerequisites for anything in this part.

<figure>
<img src="/cap/img/p1-20-three-layouts.svg" alt="flat tag, relayed sub-cluster, zone as its own cluster">
<figcaption><b>Figure 1.20.3.</b>
Flat tag, relayed sub-cluster, zone as its own cluster, with the built one
marked and the other two labelled as neighbours' work.
</figcaption>
</figure>

## The guardrail's zone half

Chapter 16 stated the rule and chapter 19 explained the arithmetic behind it;
the zone-specific half belongs here. A table placed by zone must not ask for
`half` or `all`, and its holder count must not be below the cluster's minimum
size. The first is refused where the configuration row is written. The second
is a **warning** rather than a refusal, filed every five minutes while it
stands and resolved when it no longer does.

Two details of that warning are zone facts rather than general ones. It is the
leader's to file, because a node that has just started has met only some of the
members and would count wrongly. And it counts the members placed in the
table's zones **of this cluster** - the zones of a linked cluster that the rule
names are not holders of that table, because a linked cluster is reached by a
relay and does not sit in this cluster's quorum. A placed table is left out of
the second rule entirely, since its holders are a key's owners rather than a
zone's population.

## Where the argument fails

**Zone and placement rows are not leader-restricted.** The configuration
modules for cluster, node and table rows are restricted to the leader, and the
design's own comment says the zone and shard modules should be too - "write by
top only". They are not in that list. Closing it is named in the design as a
one-line change, and until it happens the shape's integrity rests on who can
write a row in a node's own database rather than on the cluster refusing the
write. In a deployment where that is already the operator's boundary this is
tidiness; where it is not, it is a gap, and it is stated here because the
rest of this chapter's confidence is built on those rows being right.

And the consequence is larger than tidiness, because the three points do not
read the same source. Party scoping and the write gate run on the leader,
against the map; the apply runs on the receiver, which knows its own identity
and its own zone. One row written where it should not have been is enough to
make those two sources disagree - and then the party counts the node, the gate
accepts the write, and the apply drops the record. Whether that drop is
reported to the prepare decides which of two failures follows: a commit holding
one copy fewer than it was promised with nothing saying so, or a commit waiting
on a peer that has decided not to answer. This book does not say which, and
chapter 19's own asymmetry says the second is the better one to have.

**Nothing measures a tier deeper than two.** The design's own numbers - two
tiers carrying a thousand nodes, three carrying ten thousand - are its
estimates, and the group split and merge thresholds it suggests are written
down as guesses rather than measurements. The live checks run on one tier
boundary, six nodes, one zone pair.

**The mesh is still flat.** This chapter scopes which nodes hold what. It does
not change which nodes dial each other, which is chapter 19's closing point and
chapter 26's subject. A zoned cluster of a hundred nodes is still a hundred-node
full mesh.

**A zone is a string with no validation worth the name.** Nothing checks that
the zone a node names in its own configuration is a zone the cluster knows
about; the map is built from the rows, and a node whose own label matches
nothing is simply unzoned - which collapses to flat, which is the safe
direction and also the silent one. A typo in a zone name does not fail; it
opts the node out of the rules it was meant to obey.

That is true of the direction booleans, where an unzoned node simply falls
outside every crossing. The write-origin rule is less tidy, because it asks a
question an unzoned origin cannot answer: is this node in a zone permitted to
write this table? Two readings, and this chapter settles neither. Refusing an
unzoned origin makes the typo loud, at the price of locking a node out of
writes it was entitled to. Exempting it makes the typo silent, and what it
silently opts the node out of is then not the direction filter but the gate. So
the one unmatched label is safe in one of the two rules and unresolved in the
other, which is a smaller gap than the leader restriction and a sharper one -
nothing has to be written wrongly for it to be reached, only spelled wrongly.

## What follows

Chapter 21 takes the second half of the intersection: not which nodes may hold
a table, but which of them holds a given *row*. That is where the hash becomes
wire format, where a standard-library convenience is a genuine bug, and where
"one owner per key" is the code against a design that says otherwise.

## Examples

- `ex/p1/20-zone-write/` - the write-origin rule enumerated over a six-node,
  three-zone cluster, and the hole in it. **8 of 25** zoned pairs hold a table
  they may not write, which is the rule doing its job; `eu_events` reaches 2
  nodes of 6, so four never see it, and those 2 are all of its holders rather
  than a minority of them. Then the unmatched label: refusing an unzoned origin
  accepts 1 write of 5, exempting it accepts all 5, and nothing settles which.
  `zone-write.sh` asks every node directly whether it holds the row, which puts
  the apply point under test rather than the gate.
- `ex/p1/20-tier-direction/` - the direction function and the crossing test as
  two independent readings, one in Python and one in SQL. 30 ordered pairs
  resolve to up 3, down 3 and **neither 24**; a flat cluster is filtered 0 of
  12 as shipped and 12 of 12 under "unknown is up"; and the direction flag
  before the tier number filtered 0 of 30, so the tier was not a feature but an
  honest field. The last part counts the edge table's membership against its
  direction, 3 against 0, and derives the three shapes the marking can take.
- `ex/p1/20-zone-delete-refused/` - the precondition enumerated, the force flag
  reduced to its one reachable state, and the stale map counted through the
  rolling restart that was its only cure: **18 of 30 ordered node pairs
  disagree at three nodes restarted of six**, which is the midpoint, and
  nothing raises while they do. `drop-zone.sh` performs the raw delete
  underneath the job - the operation whose replication caused the gap - and
  reads the routing back from every node.
- `ex/p1/20-map-from-rows/` - the abandoned per-peer design priced, and the two
  belief columns come out **identical**: both mechanisms leave an observer
  holding what it last learned, and 5 observers of 5 can tell they are behind
  under rows against 0 of 5 under gossip. What the configuration table bought
  was an ordering, not a saved wire field. Then one fact with two sources and no
  stated precedence, and what the three enforcement points do when the two
  disagree. `map.sql` digests the inputs and the outputs separately, because
  the same rows producing different maps is a defect while different rows
  producing different maps is only lag.

## Sources

- `yt-cluster/az.md` - zones as node groups against shards as row groups; the
  three layouts and what each would cost; the per-table routing field; the
  commit-mode guardrail with its rules, its warnings and its zone-counting
  detail; and the note that the zone and placement configuration modules are
  not leader-restricted.
- `yt-cluster/topology-todo.md` §1.1-1.2 - the shipped zone tag and the three
  enforcement points; the tier row, the direction function and the crossing
  test; the unwired per-node fields and the decision to delete them.
- `yt-cluster/topology.md` - the three default-off switches, the collapse rule
  for an unconfigured cluster, the invariants, and the tier-depth estimates.
- `yt-cluster/topo-jobs.md` §1 and the owner's rules - zone create and delete
  as jobs, the delete gap and its precondition, and the ruling that separate
  leadership means a neighbour cluster.
- `yt-cluster-lite/tests/topology/README.md` - the zone, tier and write-origin
  checks, and the fixture they run on.

<!-- nav -->
*[&larr; 1.19 Virtual dynamic partitioning](19-virtual-dynamic-partitioning.md) &middot; [up: Part 1](00-part.md) &middot; [1.21 Sharding, and placement you can plan against &rarr;](21-sharding-and-placement-you-can-plan-against.md)*
<!-- /nav -->
