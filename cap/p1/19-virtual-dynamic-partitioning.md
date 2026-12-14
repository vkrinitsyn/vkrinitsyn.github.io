---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "19"
order: 119
title: "Virtual dynamic partitioning"
permalink: /cap/1/19-virtual-dynamic-partitioning/
---

# 19. Virtual dynamic partitioning

> Every claim in this part about "only the nodes that could conflict" has been
> drawing on one mechanism without naming it. Here it is: the set of nodes a
> write statement involves is derived at the moment the statement runs, from
> the table it writes and the row it writes, as the intersection of two rules -
> and the number the commit level is measured against is the size of *that*
> set, not the size of the cluster. Getting those two to agree was a defect
> that made every scoped write fail, which is the best possible argument that
> they are the same question.

## The party, and three things it decides

The *party* is the set of peers one write statement involves. It is computed
per statement, on the leader, from configuration every node already holds, and
it decides three separate things:

- **who is a candidate** - a peer outside the set is not offered a slot;
- **whether the write may happen at all** - a write originating where the table
  may not be written is refused;
- **what happens to a record that arrives anyway** - it is dropped rather than
  stored and hidden.

Three enforcement points rather than one is what makes the feature real instead
of decorative. A rule checked only at the sender is a rule that a stale sender
breaks; a rule checked only at the receiver is a rule that wastes a round trip
to break. This system checks at the party, at the gate and at the apply.

Two things the party is not. It is not PostgreSQL's declarative partitioning,
which chapter 05 separated out: that splits a table's rows across *local* child
tables, and this splits them across *nodes*. And it is not a lock. The project
carries a warning about this in its own design notes - there are three distinct
things in the codebase called "shard", one of which is a lock granularity and
one of which is a transaction boundary type - and this book uses the word for
placement only, which is chapter 21's subject.

*Example: `ex/p1/19-party-per-statement/`.*

## The derivation is an intersection

Two rules compose, and a node has to pass both:

| rule | question it answers | chapter |
|---|---|---|
| zone routing | which *nodes* may hold this table | 20 |
| shard placement | which of them holds this *row* | 21 |

The node set is the zone scope intersected with the shard scope, peers only.
That is the whole definition, and the reason to state it this plainly is that
everything else in the chapter is a consequence of it.

The unconfigured case matters as much as the configured one. A table with no
zone rule and no shard rule resolves to flat: every node, exactly as if the
feature did not exist. The design rule the project set itself is that the
unconfigured path is *the same code* rather than a parallel branch - a cluster
that never names a zone must not execute a line of scope resolution - and the
scope function collapses to flat for an unconfigured table or an unzoned node,
which is what makes that rule true rather than aspirational.

<figure>
<img src="/cap/img/p1-19-intersection.svg" alt="zone scope, shard scope and the node set as their intersection, with the fan-out drawn as a superset during a move">
<figcaption><b>Figure 1.19.1.</b>
Zone scope, shard scope and the node set as their intersection, with the
fan-out drawn as a superset during a move.
</figcaption>
</figure>

## The denominator is the node set, and getting that wrong broke every scoped write

For a while the party was drawn from the node set and sized from the cluster.
Both halves were written by people who knew what they meant; they meant
different things, and the gap only opened when somebody configured a zone.

Ten nodes, a table routed to one zone that holds two of them, the default
commit level of half. The arithmetic sized the party against the whole cluster
and asked for five peers. The scope offered one. The party filled its one slot,
found four unfilled, and aborted the write with a message that said the cluster
did not have enough working nodes - which was false, and which named a
requirement that the table's own configuration had already made impossible.

So zone routing and shard placement shipped unusable: **every write to a scoped
table failed.** It was latent rather than a regression, because an unconfigured
table has no scope to disagree with, and the flat path was unchanged.

The same mistake lived one phase later, which is the part worth keeping. Even
with the party fixed, the prepare and the commit sized their *acknowledgement*
thresholds from the peer list too - so a correctly built party of one would
have gone on to wait for five acks and hung. One bug reported at party
selection concealed a second one at the commit, and fixing the visible half
would have produced a cluster that built the right party and then waited
forever.

What closed it was not a patch at each site but a single definition in each of
two places: one function that answers "which nodes may this table's rows go
to", lifted out of party selection so that the size and the filter cannot
drift; and one copy of the threshold arithmetic - `party_size_for` - replacing
the four private copies that four call sites each carried. Four call sites
became four calls.

*Example: `ex/p1/19-denominator/`.*

<figure>
<img src="/cap/img/p1-19-denominator-bug.svg" alt="the ten-node example">
<figcaption><b>Figure 1.19.2.</b>
The ten-node example: five asked for, one eligible, the abort - and the same
picture after the fix.
</figcaption>
</figure>

## Pinned at the first statement, and the minimum across tables

A transaction can touch several tables, and the tables can have different node
sets. Two decisions follow, and they go in opposite directions on purpose.

The set is **pinned at the first statement** and travels with the transaction,
so the prepare asks for the number that check-in sized the party to. Recomputing
it later would let two phases of one transaction disagree about who is
participating, which is the defect above in a slower form.

Pinning costs something, and it is worth naming what. A holder that leaves
between the first statement and the prepare leaves a pinned transaction asking
for an acknowledgement its surviving set can no longer give, where one that
recomputed would have committed by asking nobody. That is the stronger argument
for pinning: not that the two phases agree, but that when they cannot, the
disagreement surfaces instead of being settled quietly in favour of the weaker
promise.

Across tables, the transaction takes the **minimum** node set. The
acknowledgement count has to be one that *every* table in the transaction can
satisfy; demanding more hangs the commit rather than strengthening it.

Set that beside chapter 16's rule and the pair reads as a single principle. A
transaction takes the **strongest level** of its tables and the **smallest node
set** of its tables, and both choices are the safe direction: the level decides
how careful to be, so the most careful table wins; the denominator decides how
many nodes must answer, so the table with the fewest available holders wins.
Take the maximum in the second case and the transaction cannot commit at all;
take the minimum in the first and a table silently loses the guarantee it was
configured for.

*Example: `ex/p1/19-min-across-tables/`.*

## The one mode that can outrun its scope

Of the five commit levels, four are relative - they are a fraction of the
holders, or all of them, and a fraction cannot exceed its own denominator. One
is absolute: *n* nodes, counted. An operator can ask for three nodes on a table
that is routed to two.

The decision there is deliberate and worth stating because it is the opposite
of what a purist would do: the count is **capped at the holders and a warning
is filed**, not refused. Refusing makes the routing rule unusable - the
operator who asked for three nodes on a two-node zone gets a cluster that
works and a warning that says what it did, rather than a configuration the
cluster declines to run.

That is the same reasoning as chapter 16's placement guardrail, from the other
side. A *placed* table asking for `half` or `all` is refused where the
configuration row is written, because those levels promise durability across a
failure that placement cannot deliver. A placed table asking for *n* nodes is
capped, because *n* nodes is an instruction the cluster can partially honour.
Refuse the promise it cannot keep; cap the instruction it can only partly
follow.

## The subtlety at no peers, and why it has a test of its own

When the node set contains no peer at all - a single-node cluster, or a table
whose only holder is this node - two numbers that look like one number have to
differ.

A party slot floors at one: with no eligible peer, the party is this node
itself, because a transaction must have somewhere to be. An acknowledgement
threshold floors at zero: there is nobody to acknowledge, and waiting for one
ack from an empty set is waiting forever.

Folding those two into one arithmetic - which is exactly what consolidating
four copies into one invites - makes a sole-holder node hang on every write.
The shared function therefore carries a flag that keeps them apart, and there
is a unit test whose name is the assertion: that the slot count and the ack
count diverge *only* there.

This is the kind of detail that justifies writing the consolidation down. The
four copies were a bug; two of them were also right about something the other
two had not noticed.

## The fan-out is a union: in the party, out of the denominator

The counting set is an intersection. The set a record is *sent* to is not
always the same set, and the difference is what makes a shape change safe.

While a table's placement is moving, the incoming node joins the fan-out -
it receives the records - and stays **out of the quorum denominator** until a
content comparison proves it holds the rows. So the new holder is being
written to before it is being counted on. That is the same shape as
chapter 13's Spare: a member that receives everything and decides nothing,
promoted by evidence rather than by configuration. Chapter 22 is where the
protocol around it lives.

The gate on the other side matches. The check that refuses a commit when too
much of the cluster is unavailable counts only the nodes inside the table's own
set - the same reasoning that already removed the switched-off, the paused and
the down from both sides of the ratio. A node a table is not routed to is not
part of that table's majority, and it was not supposed to be; the arithmetic
now says so.

## Describing the slices: the layout surface

The other half of "virtual" is the ability to *describe* a partitioning without
moving a row. Asking for a table and a number of partitions returns a plan: a
header with the table, the key column, the partition count, the row estimate,
the filter and ignored columns, the stability window, and a flag saying whether
the table is sharded - then one row per partition with its low and high bound,
an estimated row count, and the `WHERE` clause that selects it.

Four decisions inside that are worth more than the format.

**The partition set covers the whole integer line**, first partition unbounded
below and last unbounded above. Slicing the observed minimum to maximum would
be correct only for the instant it was planned: a row inserted outside that
range afterwards falls into no partition, and the query returns fewer rows with
no error anywhere.

**A boundary is the next bucket's first key, never this bucket's maximum.** The
split function reports both, and the keys strictly between one bucket's maximum
and the next one's minimum are real and addressable - with a gappy identity
sequence that interval is wide. Cutting at the maximum loses them.

**It is not the repair's frame sweep.** That folds a hash per row to build
checksums a planner has no use for; the layout runs the same ordered split with
minimum, maximum and count only.

**The handler runs the scan off the serial path.** With the default settings the
state machine's consumer is strictly serial, and an ordered full index scan run
inline would stall every cluster commit behind it. The caller still waits for
its answer; the state machine does not.

Refusals name the fallback rather than returning nothing: a table with no
single integer primary key is told so and given the hash expression that would
slice it anyway, with the caveat that the hash function is stable only within
one PostgreSQL major version - so a cluster mid-upgrade would slice
inconsistently, which is chapter 11's mixed-version window arriving somewhere
nobody expected it. An unsynced table is pointed at the placement surface
instead.

And the cost is stated rather than hidden: the ordered split is a full index
scan, the same price the repair's sweep pays, so a planner should cache the
layout for the life of a query rather than ask per fragment.

*Example: `ex/p1/19-layout/`.*

<figure>
<img src="/cap/img/p1-19-layout.svg" alt="a table sliced into partitions over the whole integer line, with the boundary taken at the next bucket's first key">
<figcaption><b>Figure 1.19.3.</b>
A table sliced into partitions over the whole integer line, with the boundary
taken at the next bucket's first key.
</figcaption>
</figure>

## Why a table with no placement rule is the easy case

The counter-intuitive result in the layout work is worth its own paragraph,
because it inverts the natural assumption that sharding helps a planner.

With no shard rule, every holder holds every row. A partition is then a
*scheduling* decision rather than a placement fact: any node can take any
slice, the partition count is independent of the node count, and a node joining
or leaving does not invalidate a plan. With ring-hash placement the opposite
holds - the ring is built from the live peer set, so a node arriving or leaving
re-scores keys and a plan made a moment ago may name a node that no longer owns
the slice. The flag in the header exists so a caller knows which world it is
in.

So "virtual" partitioning - rows replicated as usual, slices computed on
demand - is both the cheaper thing to build and the more plannable thing to
use. Physical placement buys storage and write locality; it costs plannability.

## What this buys, and the ceiling it does not move

This mechanism is what lets chapter 15 make a scaling claim at all. A write
that involves two nodes out of fifty is a write whose cost does not grow with
the fifty, and the derivation is what decides the two.

What it does not touch is who each node *dials*. Replication is scoped; the
mesh is not. Every node still connects to every other node, pings every other
node, and learns the cluster's state from all of them. The project's own
arithmetic for a thousand nodes at the default tick: about 999 connections per
node, roughly half a million sockets cluster-wide and on the order of 800
thousand ping calls a second, against 31 connections and about 26 thousand
calls a second for a two-tier arrangement in groups of thirty-two. Group size
around the square root of the node count balances the two degrees, and
per-node connections fall from linear in *n* to something much slower.

That is arithmetic from a design document, not a measurement, and the scoped
mesh is **not built**. It is also the honest root of the ceiling chapter 15
quotes: a hundred-node cluster is a hundred-node full mesh, and the way past it
in this design is not a bigger mesh but chapter 26's hierarchy.

## Where the argument fails

**The derivation reads configuration and a key, not a predicate.** It answers
"which nodes hold this row" per row, not "which nodes could this statement
possibly touch". A statement that writes many rows of a placed table resolves
per row, and nothing plans the statement as a whole.

**There is deliberately no check at the origin for placement.** The origin
knows its own identity but not the live ring the leader maintains, and a ring
the two disagree about is a row with two owners - so the refusal comes from the
leader after a round trip rather than locally and instantly. That is the right
trade and it is still a trade: a misrouted write costs a round trip to find
out.

**Ring-hash placement has one owner per key today.** The redundancy count is
fixed at zero in the policy that reads the configuration, so "one primary plus
*R−1* replicas" is the design and one owner is the code. Chapter 21 carries
what that means for durability.

**The layout surface describes and does not execute.** There is no
fragment-execution path in the cluster; running the slices is an external
engine's job, which is Part 4's subject. Describing partitions is useful before
any distributed execution exists, and it is not distributed execution.

**The thousand-node table is arithmetic.** Nothing in this book measures a
cluster above three nodes, the Jepsen runs at five and the topology fixtures at
six or seven. The mesh cost at a thousand nodes is a calculation from the
design, and the scoped mesh that would fix it has not been written.

## What follows

Chapter 20 takes the first half of the intersection: zones and tiers, how a
node's place in the shape is just data that replicates like any other
configuration, and the one-word rule that keeps a big table from climbing into
a cluster that does not want it.

## Examples

All four contain a **simulation** that ran, with its output in the directory's
`README.md`; everything needing a cluster is **illustrative*
and shows none. `ex/README.md` defines the classes. One paragraph of this
chapter was added because of what the third directory found, and three of the
four share one gap: the party, the resolved level and the resolved node set are
computed per statement and not one of the three is readable, so every claim
about them here is settled by arithmetic or by what a commit does, never by
asking.*

- `ex/p1/19-party-per-statement/` - three enforcement points, and the
  arithmetic that makes "three rather than one" a claim instead of a
  preference. Five ways a record can arrive where it may not, four places a
  check could live, every subset of them: **exactly one of the eight subsets
  catches all five cases, and it is the one that shipped**, with each of the
  three sites necessary - drop any one and a case gets through. The chapter's
  two justifying clauses become rows of the table. The stale origin, whose own
  check passes against the rule it last received, is why a sender-side check is
  not enough; the zone that changed while the statement was in flight is why a
  leader-side check is not enough; and no single site sees both. The round trips
  are in the right place too, and that is checked rather than asserted: 5 of 5
  caught, 2 of them after a round trip, and those 2 are exactly the cases **no
  free site can see**. Then the empty fourth site, which splits into two
  questions. Adding an origin check changes neither the catch count nor the
  cost, so what it would buy is not a round trip in the fan-out but the
  **latency to the error** - for zone routing a trade between fast and slow, and
  for placement a trade between slow and **wrong**, because two nodes each
  holding a ring the other has not caught up to both accept a write for the same
  key and the row has two owners. The asymmetry has a reason: a node's zone is a
  property *of that node*, and a key's owner is a property of a set the node
  does not hold.
- `ex/p1/19-denominator/` - the defect reproduced to the words, and then the
  number that makes "fixing the visible half" concrete. Ten nodes, a table
  zoned to two, level `half`: the shipped version aborts having asked 5 where
  the scope offered 1; the party-only fix builds the right party and then
  waits for 5 acknowledgements where 1 peer exists; one definition in each of
  two places commits. Over 264 combinations of cluster size, holder count and
  level the shipped version fails 67 and the party-only fix fails **the same
  67** - it repairs **none** of them, and converts an abort carrying a
  misleading message into a hang carrying no message at all. Why it shipped is
  checked rather than asserted: every unscoped table works in all three
  versions, so the flat path was untouched and the test estate was green while
  the feature was unusable. The unit test whose name is an assertion earns
  it - folding the slot floor and the acknowledgement floor into one hangs
  the write at **one holder and nowhere else**, which is a defect a three-node
  estate cannot see. And the cap is priced rather than waved through: an
  operator who asked for three copies on a two-node zone has two, the fraction
  went up, the count went down, and durability is counted in copies.
- `ex/p1/19-min-across-tables/` - the pair of rules enumerated, and the one
  result that came out against this chapter. Four transactions by four
  combinations: strongest level with the smallest node set is wrong on **0 of
  4**, strongest with the largest on 2 of 4, either weakest rule on **4 of 4**.
  The two failures differ in kind, and the difference is who finds out - a hang
  reports itself to the caller immediately, a silently weakened guarantee
  reports nothing, and reports nothing for exactly as long as the cluster stays
  healthy, which is the whole period in which the mistake is cheap to fix. Then
  pinning, modelled with a holder leaving between the first statement and the
  prepare: **the pinned transaction is the one that cannot complete**, and the
  one that recomputes commits - by asking nobody, having been sized for a
  majority of two a moment earlier. Pinning does not make the departure
  harmless, it makes it visible, which is the paragraph this chapter gained. A
  departure can reprice only `half` and `all`, the two levels that ask for a
  fraction of the holders, which is a second reason for chapter 16's refusal of
  exactly those two on a placed table. And one of the four rule combinations is
  observable without reading anything: a transaction over the nine-holder table
  at `half` and the two-holder table asks 1 acknowledgement under the minimum
  and 4 under the maximum, while 2 nodes hold both tables - so **if it commits
  at all, the minimum rule is in force**, and `mixed.sh` needs no
  instrumentation to show it.
- `ex/p1/19-layout/` - four decisions inside a format, three of them checkable
  without a database, and all three about the same thing: a gappy key sequence,
  which is what a cluster's identity columns actually look like, because chapter
  12 issues numbers in blocks. On five blocks of unequal size at irregular
  strides the equal-count split gives `[250, 250, 250, 250]` and the equal-range
  split gives `[550, 0, 20, 430]` - **one empty partition and one holding over
  half the table** - and the same fact from the other side is that key widths
  under an equal-count split differ **634-fold** at eight partitions. Decision
  one, counted: four keys arriving after the plan was made land in a partition
  under open ends and in **none at all** under min-to-max bounds, with the row
  present, the plan self-consistent, the partitions summing to less than the
  table, and nothing raising. Decision two, counted on the gaps it was made for:
  one of three interior boundaries falls in a gap 450 keys wide, where the
  next-min rule places a write and the this-max rule drops it - and on a dense
  sequence every gap is of width zero, so **no test distinguishes the two rules
  at all**, which is exactly why the decision is worth writing down. None of the
  four plans overlaps, which is the easy half; both decisions are about holes,
  and a hole returns a smaller answer instead of an error. `plan.sql` is the
  same split in SQL, runs against any PostgreSQL, and does **not** call the
  product's layout surface: the chapter describes what that surface returns
  without naming the call, and inventing a name would be worse than computing
  the same answer honestly.

## Sources

- `yt-cluster/topology-todo.md` §1 and §2.0 - the shipped zone, tier and
  placement enforcement points; the commit-threshold-versus-scope defect with
  its arithmetic; the single node-set definition and the shared threshold
  function; the pinned transaction set, the minimum across tables, the capped
  absolute mode and the no-peer subtlety.
- `yt-cluster/topology-todo.md` §2.6e - the partition layout surface, its four
  decisions, its refusals and its cost.
- `yt-cluster/topology.md` - the three default-off switches, the design rule
  that the unconfigured path is the same code, the invariants the later
  chapters spend, and the thousand-node mesh arithmetic.
- `yt-cluster/shard.md` - the three distinct meanings of "shard" in the
  codebase, the placement strategies and the redundancy model as designed.
- `yt-cluster/az.md` §Commit-mode guardrail - the node set as the party's
  denominator, read against the code, and what `half` and `all` mean on a
  placed table.
- `yt-cluster-lite/tests/topology/README.md` - the live checks behind the layout
  surface and the placement rules.

<!-- nav -->
*[&larr; 1.18 Speedup: local leader, node 0, cluster WAL, HPC](18-speedup-local-leader-node-0-cluster-wal-hpc.md) &middot; [up: Part 1](00-part.md) &middot; [1.20 Zones, tiers and the shape as data &rarr;](20-zones-tiers-and-the-shape-as-data.md)*
<!-- /nav -->
