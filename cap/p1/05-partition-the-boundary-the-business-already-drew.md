---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "05"
order: 105
title: "Partition: the boundary the business already drew"
permalink: /cap/1/05-partition-the-boundary-the-business-already-drew/
---

# 5. Partition: the boundary the business already drew

> Partition tolerance is the letter nobody argues with, and that is why it is
> the one that gets wasted. Read as a property of the network it is a fact to
> survive. Read as a property of the schema it is a boundary the business drew
> before anyone chose a database - and a boundary you can find, write down and
> configure against. This chapter is the second reading.

## The letter nobody argues with

Of the three letters, P is the one every practitioner concedes immediately.
Networks drop packets. Switches reboot. A cable gets pulled during a rack
move. Nobody needs persuading, which means nobody spends any time on it, which
means the letter does its work entirely in the background: it is the thing you
must tolerate, so the only question left is which of C and A you give up when
it happens.

That framing is correct and it is also the whole trap, because it treats
partitioning as something that happens *to* the system. The system's own data
is already partitioned, by someone who never saw the network diagram. Four
reads for every write and writes that barely overlap, from chapter 02, is not
a statistical curiosity - it is the shadow cast by a boundary that exists in
the business before it exists in any database. A tenant. An account. An order.
A user. The writes cluster because the *work* clusters, and the work clusters
because people and organisations do.

So there are two different sentences that both start with the letter P, and the
book is about the second one:

| | |
|---|---|
| **Partition tolerance** | the network will split; the system must still have defined behaviour. A fact about failure. Chapter 04 is where its cost is paid. |
| **Partitioning** | the data is already divided along lines the business drew; the division is findable, writable and configurable. A fact about schemas. |

The first is a property you survive. The second is a property you exploit. CAP
reasons about the first and says nothing at all about the second, which is why
it can be entirely correct and still lead an engineer to give away far more
than the theorem asked for. If a schema's writes are already disjoint, then the
C-versus-A trade binds only where a statement crosses a boundary - and in a
normal schema that is a minority of statements, not all of them.

<figure>
<img src="/cap/img/p1-05-two-readings.svg" alt="the two sentences that start with P, side by side">
<figcaption><b>Figure 1.05.1.</b>
The two sentences that start with P, side by side: a network splitting against
a schema already divided, with the same cluster underneath both.
</figcaption>
</figure>

## The boundary is not yours to choose

The useful property of the business boundary is that it is not a design
decision. It was taken, and taken somewhere else:

- A **payments** system is divided by account. Money moves between accounts,
  but the balance, the statement, the limits and the history belong to one.
- A **SaaS product** is divided by tenant, and the division is contractual: the
  customer has a right to it, so it is enforced whether or not it is
  convenient.
- A **marketplace** is divided by order, and an order is a closure - items,
  addresses, payment, fulfilment state - that is written as a unit and read as
  a unit.
- A **medical** record is divided by patient, and the boundary is a legal one
  with penalties attached.
- A **telemetry** system is divided by device, and nothing a device reports has
  anything to do with what any other device reports.
- A **messaging** system is divided by conversation, which is the one case in
  this list where the boundary has two owners rather than one, and that matters
  later in this chapter.

None of those boundaries was invented by an architect. Each is a noun the
business already used in sentences before the schema existed, and each has a
property that makes it the right axis: **the unit of work and the unit of
ownership are the same noun**. A user changes their own profile. A tenant's
administrator configures their own tenant. An order's state advances through
its own lifecycle. The overwhelming majority of writes touch one instance of
one such noun, and the overwhelming majority of reads ask about one instance
too.

This is the content of claim 2, and it is stated as a position rather than a
measurement: *pre-sharded is the normal write profile, and business entities
are the boundary.* It is the author's position, drawn from building these
systems rather than from a survey, and chapter 02 gives the reader the
procedure for testing it against their own schema rather than taking it on
trust. What this chapter adds is the other half: once you believe the boundary
exists, you still have to find it.

## Finding it in a schema you did not design

The boundary is not usually documented. It is, however, visible in the shape of
the foreign keys, because a boundary that the business enforces gets encoded as
a reference whether or not anyone intended to encode it.

The procedure is mechanical, and it runs on the catalog rather than on
anybody's memory:

1. **List the tables that are written.** Not the tables that exist - the ones
   that take `INSERT`, `UPDATE` or `DELETE` in production. A schema of four
   hundred tables usually writes to a few dozen.
2. **Follow each one's foreign keys upward** until the references stop. Most
   write-heavy tables sit two to four hops below something that has no parent
   of its own.
3. **Count the arrivals.** The candidate boundary is the parentless table that
   the largest share of written tables transitively reference. In a payments
   schema it is `account`; in a SaaS schema it is `tenant`; in a marketplace it
   is split between `customer` and `order`, which is a real finding and not a
   failure of the method.
4. **Check the writes against the candidate.** For each written table, ask
   whether a single statement can touch rows belonging to two different
   instances of the candidate. If it can, note it: that table is the minority
   that pays for the trade-off, and naming it is the point of the whole
   exercise.

Step 4 is the one that produces the answer the configuration needs. Everything
that fails it is a candidate for a boundary-local consistency setting, which on
this system means a small `nodes` value and no cluster-wide agreement at all.
Everything that passes it is a candidate for the expensive settings, and there
are usually few enough of them to list on one page.

Two cautions, because the procedure is easy to over-trust. A schema with no
foreign keys at all - and they exist, usually where an ORM was allowed to own
the DDL - yields nothing, and the boundary has to be recovered from the
application's access patterns instead. And a schema where everything references
a `users` table, including a dozen `created_by` audit columns, yields `users`
as a false positive: a reference used for attribution is not a reference that
describes ownership. The query in this chapter's examples separates them by
asking whether the referencing column participates in the table's own primary
key or unique constraints, which is where ownership shows up and attribution
does not.

*Examples: `ex/p1/05-find-boundary/`, `ex/p1/05-crossing-statements/`.*

<figure>
<img src="/cap/img/p1-05-boundary-in-schema.svg" alt="a foreign-key graph with the arrival counts marked, the parentless candidate highlighted">
<figcaption><b>Figure 1.05.2.</b>
A foreign-key graph with the arrival counts marked, the parentless candidate
highlighted, and one attribution-only edge greyed out to show what the filter
removes.
</figcaption>
</figure>

## What sits inside the boundary, and what sits beside it

Once the candidate is found, every table in the schema falls into one of three
groups, and the groups are what the per-table configuration is for:

| Group | What it is | Writes | What it needs |
|---|---|---|---|
| **Entity-local** | rows that belong to exactly one instance of the boundary noun - the profile, the order lines, the device's readings, the tenant's settings | the bulk of all writes, and disjoint between instances | agreement with the nodes that could conflict, which is a small number |
| **Reference** | dictionaries, catalogues, rate tables, country lists, feature flags - read by everything, written rarely and by few | a trickle, often by an operator rather than by the product | agreement across a large share of the cluster, because a stale dictionary is read by everyone |
| **Cross-boundary** | ledgers, transfers, inventory, anything where one statement legitimately touches two instances | a minority, and the expensive minority | genuine cross-node agreement, which is chapter 24's subject |

The distribution of those three groups is the single most useful thing an
operator can know about their own schema, and it is why chapter 17 can talk
about choosing a level per table rather than per cluster. The three groups have
genuinely different needs, and a system that offers one consistency setting has
to price all three at the cost of the most expensive.

Note what the middle row costs. Reference tables need the *widest* agreement in
the cluster and they are the cheapest to give it to, because they are almost
never written. This is the asymmetry the whole configuration story rests on: in
a schema where writes are pre-partitioned, the tables that need half the
cluster to agree are the ones that will ask for it a handful of times a day.

*Example: `ex/p1/05-classify-tables/`.*

<figure>
<img src="/cap/img/p1-05-three-groups.svg" alt="entity-local">
<figcaption><b>Figure 1.05.3.</b>
Entity-local, reference and cross-boundary as three bands with their write
rates and their required agreement widths opposed: the band that needs the
widest agreement is the one written least.
</figcaption>
</figure>

## Three kinds that refuse to split

The boundary is real and it is also not total. Three kinds of requirement cross
it by their nature, and no amount of schema design makes them local. Naming
them is more useful than pretending they are rare:

**Global uniqueness.** One e-mail address, one username, one invoice number,
one SKU - unique across the whole product, not within a tenant. The constraint
is defined on a set that spans every boundary instance, so checking it is by
definition a cross-boundary read, and enforcing it is a cross-boundary write.
This is the kind that catches teams out most often, because it looks like a
small column with a `UNIQUE` on it and behaves like a distributed consensus
problem.

**A shared quantity.** Two parties drawing on one balance; a seat in one
aeroplane; the last unit in stock. Chapter 03 is built on this case - Alice,
Bob and one counter - and its resolution there is the whole argument of the
book's consistency story: the parties cannot avoid observing a stale value, and
they do not need to, because the constraint at commit is what refuses the
second withdrawal. But the constraint still has to be *evaluated* somewhere
that sees both writers, and that place is not inside either boundary.

**A dictionary everyone reads.** The middle row of the table above, viewed from
the other side. A currency rate, a tax table, a permission matrix. It refuses
to split because splitting it would mean two nodes disagreeing about what a
currency is worth, and there is no business boundary that makes such a
disagreement acceptable.

Each of the three has an answer in configuration rather than in application
code, and the answers are different:

| Kind | What it needs | Where it is settled |
|---|---|---|
| Global uniqueness | the constraint evaluated on a node set that spans the uniqueness scope | per-table consistency fields, chapter 17 |
| A shared quantity | the two writers inside the same agreement boundary, not the whole cluster | chapter 03, and the price in chapter 24 |
| A shared dictionary | wide agreement, paid for rarely | per-table consistency fields, chapter 17 |

That is claim 7 and claim 8 doing their work in a specific case: the answer to
each of the three is a line of configuration against a table, not an algorithm
in the application, and not a modification of the database to accommodate it.

## PostgreSQL's partitioning is a different thing

This needs saying plainly, because the vocabulary collides and the collision
has consequences for anyone reading both manuals.

PostgreSQL has had declarative partitioning since version 10: a parent table,
child partitions by range, list or hash, constraint exclusion and partition
pruning in the planner. It is excellent and it is entirely local. Every
partition lives in the same database on the same machine; the feature exists to
keep indexes small, to make bulk deletion a `DETACH` rather than a `DELETE`,
and to let the planner skip reading what it can prove is irrelevant.

AZ sharding - the cluster's vertical and horizontal filtering of what
propagates where - is about which *machine* holds a row. It exists to put
disjoint writes on different nodes, to scope a transaction's participants, and
to let a sub-cluster hold only the rows it owns.

| | PostgreSQL declarative partitioning | Cluster sharding and zones |
|---|---|---|
| Divides | one table's rows among child tables | rows among nodes, and nodes among groups |
| Lives in | one database, one machine | the cluster configuration |
| Declared as | DDL - `PARTITION BY`, `ATTACH`, `DETACH` | rows in the cluster's own configuration table |
| Solves | index size, planner pruning, cheap bulk removal | write placement, transaction scope, redundancy |
| Changes under load | `ATTACH`/`DETACH` are DDL and take locks | chapter 22's protocol, which never stops writers |
| Knows about the network | nothing | everything |

They compose rather than compete, and the composition is the normal case: a
table is sharded across nodes by tenant, and declaratively partitioned by month
*within* each node. Each feature solves the problem it was built for, and the
mistake to avoid is reaching for one to do the other's job - partitioning a
table by month will not reduce the number of round trips a commit makes, and
sharding by tenant will not stop an index from growing.

*Example: `ex/p1/05-pg-partition-and-shard/`.*

<figure>
<img src="/cap/img/p1-05-pg-vs-az.svg" alt="declarative partitioning inside one node against sharding across nodes, drawn to scale so the composition is obvious">
<figcaption><b>Figure 1.05.4.</b>
Declarative partitioning inside one node against sharding across nodes, drawn
to scale so the composition is obvious.
</figcaption>
</figure>

## A shard set is redundancy before it is capacity

Here claim 14, which is the part of this chapter most likely to be read as
marketing and is meant literally.

The usual reason given for sharding is size: the data no longer fits, or the
write rate no longer fits, so split it. That reason is real and it is second.
The first reason is that a shard set with redundancy greater than zero is a
*fault-tolerance* structure - closer to RAID 5 than to a size workaround. Each
partition has one primary owner and some number of additional owners; placement
constraints keep the copies apart; losing a node costs you a copy rather than a
partition.

Reading it that way changes what the three letters mean together. If P is a
boundary rather than an accident, and A is a service level rather than a
promise of a reply, and C is a per-table setting rather than a global mode,
then growth has a shape: **flat, inside boundaries, as far as the boundaries
go - and vertical, by aggregation, where they stop.** That is the sentence
"unbounded scale" is usually standing in for, and it is a sentence with
conditions rather than a slogan. Chapter 26 is where the vertical half is
built; chapters 19 to 22 are where the flat half is.

Now the honest part, and it is a large qualification. The *configuration
surface* for row-level partitioning exists in this system as two fields on a
table's cluster configuration - one for horizontal filtering by shard, one for
vertical filtering by node group. As of this writing those two fields are
booleans with no backing structure behind them, and no code path filters rows
by either. The design that gives them a structure - partition groups with a
hash, range, list or owner key; a mode that is either virtual, where every node
still stores everything and the key only builds disjoint query predicates, or
physical, where a node stores only what it owns; membership resolved on demand
from the live peer set rather than stored as a node list - is written down and
is a design document. The order it proposes is virtual first, because it does
not touch the replication path at all, then physical later with the same key
schema.

What *is* shipped and tested from this chapter's subject matter is the zone and
tier part: a node's zone, a numeric rank among zones, and the rule that keeps a
table from being written upward across that rank. That rule is enforced on the
write path and has its own passing case in the topology test suite, and it is
the same mechanism chapter 01's headline table was measured under. The row-level
shard story is not shipped, and this chapter says so wherever it uses it.

## Where the argument fails

Three shapes of business have no boundary to find, and an honest chapter about
partitioning has to name them rather than let a reader discover them in
production.

**A genuinely global graph.** A social network whose core query is
friend-of-friend, a recommendation engine over everyone's behaviour, a fraud
model that must see every transaction at once. The entities exist but the work
does not cluster around them: the interesting reads deliberately cross every
boundary. Sharding such a system is still possible and it buys much less,
because the cross-boundary case is the product rather than the minority.

**A single contended resource.** A market's order book, a ticket release at a
fixed instant, an auction's final seconds. Everything is one row and everyone
wants it. No boundary exists to draw, the shared-quantity case is the entire
workload rather than a corner of it, and the honest answer is that this
workload wants one machine and a queue, not a cluster.

**A schema whose boundary is the wrong size.** A thousand tenants of which one
is sixty percent of the data. The boundary is real, the division is legitimate,
and the distribution makes it useless, because the largest instance does not
fit the machine the division was supposed to let you use. This one is common,
it is usually discovered late, and the remedy is a second boundary inside the
first rather than an abandonment of the idea.

In all three the theorem's own reading of P is the one that applies, and the
trade-off binds across the whole workload rather than at its edges. Claim 2 is a
claim about the *normal* case, and these are the cases where it is false.

*Example: `ex/p1/05-skew/`.*

## What follows

This chapter is the last of the three letters. Chapter 03 said what consistency
means from the side of the person who can observe it; chapter 04 said what
availability means to someone who is held to it; this one says that the
partition is already there, that it can be found by a procedure rather than a
guess, and that where it is absent the answer is to say so rather than to
configure around it.

What the rest of Part 1 does with it: chapters 06 to 09 finish the argument -
what a transaction actually buys, why the schema is not a suggestion, where
eventual consistency stops being fine, and what the bill looks like when the
invariant leaves the database. Then the mechanism: chapter 19 for the
transaction boundary derived at runtime, chapters 20 and 21 for zones, tiers
and placement, chapter 22 for changing the shape while the table is being
written to, and chapter 26 for the vertical half of the growth sentence above.

## Examples

All five are **illustrative**; four run on a plain PostgreSQL and the last
needs a lab. `ex/README.md` defines the classes.

- `ex/p1/05-find-boundary/` - the procedure in §*Finding it in a schema you did
  not design* as one file: written tables, a bounded recursive walk up the
  foreign keys, the arrival count that ranks the candidates, and the
  attribution-versus-ownership filter - printed twice, once with it and once
  without, so the filter's effect on the ranking is visible. It ends in a verdict
  that includes the chapter's own caution: a schema with no foreign keys yields
  nothing here, and says so.
- `ex/p1/05-classify-tables/` - every table sorted into entity-local, reference
  and cross-boundary by counting **distinct paths** to the boundary, with the
  three-group distribution as percentages and the cross-boundary tables listed by
  name. It states its own limit: it counts paths, not values.
- `ex/p1/05-crossing-statements/` - step 4 from two directions - what the schema
  makes *possible* and what the workload actually *does* - with the
  disagreement between them as the useful output, and a last section for the one
  shape that cannot be fixed afterwards: a cross-boundary `DELETE`.
- `ex/p1/05-skew/` - rows per boundary instance, approximate from planner
  statistics by default and exact behind a flag, with the max-to-median ratio,
  the top ten's share, and the empty tail. The output always says which method
  produced it.
- `ex/p1/05-pg-partition-and-shard/` - the composition: one table placed across
  nodes by tenant and declaratively partitioned by month within a node, writing
  from every node, showing the engine's answer and the cluster's answer side by
  side, then dropping a month under load to show that the placement rule names a
  column value rather than a child table and is untouched.

## Sources

- `shard.md` - partition groups, the four key strategies, virtual against
  physical mode, redundancy and placement, and membership resolved on demand.
  Read and cited as a **design document**: it states in its own text that the
  two configuration fields are unwired and that no code path partitions rows
  yet.
- `az.md` - zones as groups of nodes against shards as groups of rows, the
  three zone layouts, and write ownership for a downstream mirror. Also a
  design document for the membership API; the zone and tier enforcement it
  builds on is the shipped part.
- `combined-config.md` - the per-table cluster configuration surface, which is
  where all three table groups are actually settled.
- *Where Rows Live*, Part 02 - the public account of the same material.
- PostgreSQL documentation, *Table Partitioning* - declarative partitioning,
  pruning and constraint exclusion, for the distinction drawn above.
- `yt-cluster-lite/tests/` topology material - the zone and tier cases that make
  that claim **tested** rather than **asserted**.

<!-- nav -->
*[&larr; 1.04 Availability is a service level, not a letter](04-availability-is-a-service-level-not-a-letter.md) &middot; [up: Part 1](00-part.md) &middot; [1.06 Transactions are not about money &rarr;](06-transactions-are-not-about-money.md)*
<!-- /nav -->
