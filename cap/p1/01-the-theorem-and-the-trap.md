---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "01"
order: 101
title: "The theorem, and the trap"
permalink: /cap/1/01-the-theorem-and-the-trap/
---

# 01. The theorem, and the trap

> The CAP theorem is true, narrow, and almost never the thing that decided your
> architecture. What decided it was a habit: resolving the trade-off once, for a
> whole product, and inheriting that resolution in every table you later create.
> This chapter states the theorem precisely enough to stop arguing about it,
> separates it from the three folk theorems that travel under its name, and then
> names the actual engineering question - on this table, how many other machines
> must a commit wait for - which the rest of Part 1 answers in microseconds.

## What Brewer conjectured, and what Gilbert and Lynch proved

Eric Brewer put the conjecture in a PODC keynote in 2000. A distributed data
store, he said, can offer at most two of three desirable properties:
consistency, availability and tolerance of network partitions. The slide was a
triangle. Two decades later the triangle is on whiteboards in companies that
have never read the paper that proved it.

The proof arrived in 2002, from Seth Gilbert and Nancy Lynch, and it is worth
knowing exactly what it establishes because the exact version is narrower and
more useful than the triangle. In the asynchronous network model - no clocks, no
bound on message delay, messages may be lost - it is impossible to implement a
read/write register that is both *available* and *atomically consistent* in all
executions. The argument takes four lines. Partition the network into halves.
Write a new value on one side; the write must terminate, because the system is
available. Read on the other side; the read must terminate too, and it cannot
have seen the write, because no message crosses. Two clients, one register, two
different answers: not atomic. Nothing about the system's cleverness enters the
proof, which is why no amount of engineering escapes it.

Gilbert and Lynch also proved the more operationally interesting partially
synchronous version, where every node has a clock and message delay is bounded.
There, too, atomic consistency and availability cannot both be guaranteed when
messages may be lost - but a weaker and precisely stated guarantee can be:
consistency that holds for executions in which the network is behaving, and
degrades in a known way when it is not. That second result, not the triangle, is
the one this book builds on. It says that the interesting design space is not
"which two" but "what, exactly, degrades, and when, and by how much".

*Example: `ex/p1/01-cap-partition/`.*

<figure>
<img src="/cap/img/p1-01-partition-proof.svg" alt="the four-step impossibility argument, one panel per step">
<figcaption><b>Figure 1.01.1.</b>
The four-step impossibility argument, one panel per step.
</figcaption>
</figure>

## Three words that do not mean what they look like

Nearly every unproductive CAP argument is a vocabulary problem. The three terms
are technical and none of them means its ordinary English sense.

**Consistency, in CAP, is linearizability** - the strongest single-object
guarantee there is. Every operation appears to take effect at one instant between
its invocation and its response, and every client sees one order. It is *not* the
C in ACID, which is about a transaction preserving declared invariants and has
nothing to do with distribution; a single-node PostgreSQL has ACID's C and CAP's
C is not in question because there is nothing to be inconsistent with. It is also
not serializability, which is about multi-object transactions and says nothing
about real time. A system can be serializable and not linearizable, and the
difference is exactly the stale read a reader is likely to care about.

**Availability, in CAP, means every request to a non-failing node terminates with
a non-error response.** Every request. A system that answers 99.99% of requests
and returns an error on the rest is, in the theorem's sense, not available - the
theorem has no vocabulary for 99.99%. This is why "we chose AP" and "we have four
nines" are statements about different universes, and why a sentence like "CAP says
you must sacrifice availability" is usually describing something no operator
would recognise as a sacrifice. Martin Kleppmann's 2015 critique makes this
point at length: CAP's availability is a binary property of an idealised
execution, and the thing practitioners actually trade is latency.

**Partition tolerance is not a feature you choose.** A partition is a message
that does not arrive. Networks drop messages, switches fail, cables are
unplugged by contractors, a kernel upgrade reorders a bond, a cloud provider's
internal DNS stops resolving. You do not opt out of this; you only choose what
your system does when it happens. The honest reading of the triangle is therefore
not "pick two of three" but "P is given, so pick what happens to C and A during
the partition". Systems described as CA are either single-node, or are claiming a
network that does not lose messages, which is a procurement claim and not an
architectural one.

Brewer said as much himself, twelve years after the keynote, in a retrospective
whose title is a confession: *CAP Twelve Years Later: How the "Rules" Have
Changed*. Three of its conclusions matter here. "Two of three" is misleading.
Partitions are rare, so a system that sacrifices consistency full-time to buy
availability it only needs during partitions has mispriced the trade. And - the
sentence this book is in some sense a long footnote to - the properties are more
continuous than binary, and decisions about availability and consistency can be
made many times within one system, at very fine granularity.

That is not a dissent from the theorem. It is the theorem's author pointing out
that the triangle was a slide, not an architecture.

## What the theorem does not say

Four things, each of which gets asserted somewhere every week.

It does not say that a distributed database must be eventually consistent. It
says that during a partition you cannot have both linearizability and total
availability for the partitioned data. Outside a partition it says nothing at
all.

It does not say the choice is made once, at the level of a product. Nothing in
the proof is about products. The impossibility is about a single register in a
single execution, and the proof is indifferent to whether the register next to
it made the same choice.

It does not say the choice is made at the level of a cluster. A cluster is a
deployment artifact, invented by vendors, and it appears nowhere in the
mathematics.

And it does not price anything. The theorem tells you an outcome is impossible;
it has nothing to say about what the possible outcomes cost in milliseconds,
which is the only question an engineer with a service-level objective can act on.
A theorem cannot tell you that a two-phase commit across three nodes costs 18.3
ms on a 0.75 ms network while the same cluster, configured differently, commits
in 2.6 ms. Only a measurement does that, and this book is largely measurements.

## PACELC: the trade you make on a normal Tuesday

Daniel Abadi supplied the missing half in 2012, and the acronym is ugly enough
to be memorable: **PACELC**. If there is a **P**artition, trade **A**vailability
against **C**onsistency - that is CAP. **E**lse - which is to say, almost always -
trade **L**atency against **C**onsistency.

The second clause is the one that shows up in a dashboard. Partitions are
occasional; latency is every request. If a commit must be acknowledged by a
machine on the other side of a switch before it returns, the commit costs a
round trip, and no configuration, consensus protocol or marketing position
removes a round trip from a network that has one. What a design can do is choose
*how many* round trips, *to whom*, and *for which data* - and that is a cost
model, not a dichotomy.

A Dynamo-style store is PA/EL: it stays up during partitions and keeps latency
low afterwards, paying in staleness both times. Spanner is PC/EC: it refuses to
be inconsistent, pays the latency, and buys back enough of it with atomic clocks
and a private wide-area network that Google can describe the result as effectively
available. Both are coherent. Both are also fixed: the row you insert tomorrow
gets the same trade as the row you inserted last year, whether or not it deserves
it.

This book is about the third column of that table - a system where the letters
are chosen per table, declared as a rule, and rewritten while the table is being
written to. The theorem is untouched. What changes is the granularity at which
the trade is made, and - because the trade is now a cost model rather than an
architecture - the obligation to publish what each setting costs.

<figure>
<img src="/cap/img/p1-01-triangle.svg" alt="the triangle, and the same diagram redrawn as PACELC's two sequential decisions">
<figcaption><b>Figure 1.01.2.</b>
The triangle, and the same diagram redrawn as PACELC's two sequential
decisions. The point of the pair is that the second has an "else" branch and
the first does not.
</figcaption>
</figure>

## The trap: a fixed point, chosen once

Here is the shape of the problem as it actually arrives.

A team picks a database. The choice is made at the moment of least information:
early, under time pressure, by whoever has the strongest opinion, from a
shortlist assembled out of conference talks. Embedded in that choice is a
resolution of the CAP trade - usually not discussed, because at that point there
is one table and no load.

Four years later there are four hundred tables. A ledger, which must never lose a
committed write and would rather refuse service than take an unconfirmed one. A
session store, where a stale read costs a user nothing and a refused write costs
a login. A product catalogue, read constantly, written weekly. A telemetry
firehose. A table of personal data whose rows must not leave a jurisdiction, for
reasons that will be explained by a lawyer rather than an architect. Every one of
these has a different correct answer, and all four hundred have the answer that
was picked in year zero for the first one.

The workarounds are familiar because everyone has built them. A second database
beside the first, for the part that needed a different trade, plus the
synchronisation code between them, which is now the least-tested and most
load-bearing component in the system. Caching in front, which converts a
consistency problem into an invalidation problem. Queues to defer the writes that
cannot afford the synchronous path, and the reconciliation job that handles the
cases the queue dropped. A read replica whose staleness is undocumented, which
some endpoints use and others must not. None of this is incompetence. It is what
a fixed point on the triangle forces, once the data stops being homogeneous -
which it does immediately.

And the fixed point is sticky in a specific, expensive way: it is embedded in a
product you cannot change without a migration, and in operational practice you
cannot change without retraining. That is the trap. Not the theorem.

<figure>
<img src="/cap/img/p1-01-fixed-point.svg" alt="one resolution inherited by four hundred tables, and the workarounds it grows">
<figcaption><b>Figure 1.01.3.</b>
One resolution inherited by four hundred tables, and the workarounds it grows:
second store, cache, queue, reconciliation job.
</figcaption>
</figure>

## And the workload is not the one the theorem worries about

The theorem's adversary is arbitrary, and deliberately so: any two operations
may touch the same register, and any pair of nodes may be cut off from each
other at the worst possible moment. That is the right way to state an
impossibility result. If it holds against an arbitrary workload it holds against
yours, and no amount of knowing your own traffic lets you out of it.

What is usually drawn from it is stronger than what follows. A real schema's
writes are not arbitrary. Count them on a production system and two facts turn
up together. The first is the mix: reads dominate, four to one or more, and this
book's own measurements use an 80/20 read/write profile because that is what the
workloads being replaced looked like. The second is the more useful one. The
writes in that remaining fifth are almost all scoped to a single business entity
- insert a row for this user, update this order, append this posting to that
account's ledger. Two writes belonging to different users do not conflict with
each other, and no partition between them can make them inconsistent, because
there is no shared register for them to disagree about.

The consequence is a question of accounting. The trade-off CAP describes is
charged per statement that crosses an entity boundary, not per database and not
per table. A single product-wide resolution charges every statement the price of
the worst one in the schema, and in most schemas the worst one is rare. That is
the second half of the trap: the choice is not only made once and inherited, it
is made on behalf of a workload that mostly did not need it.

None of which makes the boundary-crossing statements disappear, and they are
where the real work of this book is. Global uniqueness - one account per e-mail
address across the whole cluster - crosses by definition. So does a sequence
that must not skip, a report that aggregates across entities, and any constraint
whose scope is the cluster rather than the row. Those statements have to be
found, named, and paid for on purpose. Finding them in somebody's actual schema
is Chapter 05's job; deciding what each one costs is Chapter 08's.

Two qualifications, before the argument is leaned on. "Already pre-partitioned"
is an observation about schemas, not a law about them: it holds for the
entity-shaped workloads this system was built for, and it fails for a schema
whose every write touches one global counter. Chapter 02 measures it instead of
asserting it. And 80/20 is a profile chosen for measurement, not a constant of
nature - Chapter 15 gives read latency at other mixes, and the numbers move.

## Prior art, stated fairly

The claim that consistency should be tunable is not new, and a book that
pretended otherwise would deserve the scepticism it got. Tunable consistency has
shipped, in several shapes, for fifteen years.

| System | What is tunable | At what granularity |
|---|---|---|
| Dynamo, Cassandra, Riak | read and write quorum levels (`ONE`, `QUORUM`, `LOCAL_QUORUM`, `ALL`) against a replication factor | per operation |
| MongoDB | write concern (`w:1`, `w:majority`), read concern (`local`, `majority`, `linearizable`) | per operation |
| Azure Cosmos DB | five named levels from strong to eventual | account default, overridable per request |
| YugabyteDB | strong writes with optional follower reads | per session or request |
| PostgreSQL itself | `synchronous_commit`: `off`, `local`, `remote_write`, `on`, `remote_apply` | **per transaction**, against a standby list set per cluster |

That last row deserves emphasis, because it is the honest baseline for everything
in this book. PostgreSQL has had per-transaction control over how far a commit
must travel for years. What it does not have is any way to vary *who may write*,
or *where a row may live*. `synchronous_standby_names` names a fixed set of
standbys behind one primary, in one configuration file, on the primary; changing
the shape means editing configuration and reloading, and there is exactly one
node that may accept a write at any moment. The tunable part is durability scope.
The topology is a deployment.

So the distinction this book draws is narrower than "tunable consistency", and it
is worth stating precisely in four parts:

1. **Every node accepts writes**, on unforked PostgreSQL - not one primary with
   adjustable durability. There is no dedicated master, so there is nothing to
   promote and no promotion gap to survive.
2. **The rule belongs to the table**, declared as a row in a configuration table,
   and it says more than an acknowledgement count: which zones hold the table,
   which may originate writes for it, whether it may cross a tier boundary, how
   its rows are placed.
3. **The rule can be rewritten while the table is being written to**, and the
   cluster migrates itself to match. The shape is data, so changing it is a
   write, not a deployment.
4. **Both numbers are published.** Each setting has a measured cost, with its
   conditions, and the expensive setting is printed next to the cheap one.

Points 1 to 3 are what the rest of Part 1 describes and what the public test
estate exercises. Point 4 is an editorial commitment, and it is the one worth
checking the book against.

## CAP as a data-classification problem

Once the rule is per table, the question stops being architectural and becomes
clerical, in the good sense: somebody has to go through the schema and say what
each table is for. That is a tractable afternoon's work, and it is work that
produces an artifact a reviewer can argue with - which the architecture decision
it replaces never did.

The classification that falls out of real schemas looks roughly like this, and
Chapter 17 turns it into a procedure:

| Class | Example | What it cannot tolerate | What it will trade |
|---|---|---|---|
| Ledger | balances, double-entry postings, order state | a lost or invisible committed write | latency, and availability during a partition |
| Session | tokens, carts, presence, feature flags per user | a refused write | staleness of seconds |
| Catalogue | products, prices, dictionaries | a stale read at checkout | write latency - it is written rarely |
| Telemetry | events, metrics, logs, audit trail | backpressure onto the application | ordering, exactness, and occasionally a row |
| Residency-scoped | personal data under a jurisdiction | a copy on a machine outside the region | throughput, and cross-region read latency |

Five classes, five different correct answers, one cluster. The ledger waits for a
majority and refuses when it cannot get one. The session store commits locally
and converges afterwards. The catalogue is replicated everywhere because reads
dominate and writes are rare enough that their cost does not matter. Telemetry
is asynchronous and allowed to drop under pressure rather than to grow unbounded.
The residency-scoped table carries a zone rule that the write path enforces,
so a row that would leak out of its region is refused rather than audited after
the fact.

None of that requires a second database, a cache, a queue or a reconciliation
job. It requires five rows in a configuration table, and an engineer who has
decided which table is which.

*Example: `ex/p1/01-classification/`.*

## Two numbers, always together

The reframing above is only worth anything if the costs are known, so here is the
headline measurement, in the form every measurement in this book takes. These
four lines come from one test session on one rig - three nodes, 1 Gb/s NICs,
ICMP round-trip time 0.75 ms, `pgbench` write-only at concurrency 1, every run
started from a wiped cluster WAL, a synchronised restart, a fresh leader
election and a verified-converged resync.

| Configuration | Latency | Throughput | tps/TFLOP | Against the baseline |
|---|---|---|---|---|
| PostgreSQL built-in synchronous replication to 2 standbys | 4.410 ms | 226.8 tps | 1,042 | 1.0x, the baseline |
| `nodes=0, wal=half, sc=0` - strong on write, eventual on read | **2.577 ms** | **388.0 tps** | **1,783** | **1.7x faster, 171%** |
| `nodes=half, wal=half, sc=0` - synchronous cross-node two-phase commit | 18.257 ms | 54.8 tps | 252 | **4.1x slower, 24%** |

The baseline is a real one: `synchronous_standby_names = FIRST 2 (node2, node3)`
with `synchronous_commit = on`, so both standbys flush write-ahead log to disk
before the primary returns. On the 80/20 read/write mix that most workloads
actually have, the same two configurations give 1509.3 tps against the baseline's
932.7 - 1.6x, 162% - and 263.2 tps respectively; per TFLOP, 6,936 against 4,286
and 1,210.

The fourth column divides the measured throughput by the capacity of one node,
in the unit the project's own benchmark tooling uses: transactions per second
per teraflop of peak double-precision capacity. It is there because these are
small absolute numbers taken on old hardware, and a reader needs to be able to
separate that fact from the ratios, which are the claims. *And the machine they
came from*, below, says what the capacity is and what dividing by it does and
does not buy.

Two things about that table set the tone for the book.

The first is that the second and third rows are the same cluster, the same
hardware and the same schema, differing in one configuration field. That is the
thesis, expressed as a measurement rather than an argument.

The second is that the third row is printed at all. A cluster that commits
through full two-phase commit across every node is four times slower than
PostgreSQL's own synchronous replication on this rig, and saying so is not a
concession - it is the only way the first number means anything. Full synchronous
two-phase commit exists for the tables that require it, and it is not the
default. A vendor page that showed you 171% and left out 24% would be selling
you the ledger's price list for your telemetry.

One more detail, in the spirit of the thing: in that same run `wal=half` was
measured to be **inert**. The internal write-ahead-log push fired zero times in
every configuration, because that configuration field was not yet wired to
anything. Both runs were therefore really `nodes=0` and `nodes=half` with the
`wal` setting ignored. It was recorded as a finding and not fixed in that
session. Wherever this book quotes a configuration, it says which fields were
actually in effect.

<figure>
<img src="/cap/img/p1-01-cost-bars.svg" alt="the three measured configurations as horizontal latency bars against the PostgreSQL synchronous baseline">
<figcaption><b>Figure 1.01.4.</b>
The three measured configurations as horizontal latency bars against the
PostgreSQL synchronous baseline, from the table above and from no other
source.
</figcaption>
</figure>

## And the machine they came from

The fourth column is there because a throughput figure without its hardware is
not a measurement. It is a boast or an apology, depending which way it points,
and 388 transactions a second is a number that means nothing at all until you
know what it was running on. What it was running on is a **2013 desktop
quad-core**.

It is a 2013 part because this is where the saga begins. Work on this system
started about a decade ago, and that desktop was the development machine on the
day it started. It has stayed the reference machine since, and not out of
sentiment: there will always be newer hardware, and a baseline that moves every
time a faster part ships ends up measuring the part rather than the system. So
the figures in this book are close to the slowest the system has to give, which
is the direction a claim should err in, and the tps/TFLOP column is how a reader
carries them across to whatever they are actually buying. What a newer machine
does not change is the thing the section after this one measures: shrink the
local work and the round trips are still standing, and it is the round trips
that the configuration field decides.

The rig's capacity, computed the way this project's own benchmark tooling
computes it - `sockets x cores x GHz x double-precision FLOPs per cycle`:

| | |
|---|---|
| CPU | Intel Core i5-4670, 1 socket, 4 cores, 4 threads, 3.40 GHz |
| ISA | AVX2 with two FMA units, so 16 DP FLOPs per cycle per core |
| Capacity index | 4 x 3.40 GHz x 16 = 217.6 GFLOPS, i.e. **`peak_tflops = 0.2176`** |
| Network | 1 Gb/s NICs, ICMP RTT 0.75 ms - which the test report itself flags as 4-8x slower than a healthy gigabit LAN at 0.1-0.2 ms |
| Storage | `fsync = on`, `full_page_writes = on`, `synchronous_commit = on` |

Hence the tps/TFLOP column, and hence it appears beside every throughput figure
in this book rather than replacing one. The unit is the teraflop and not the
gigaflop because that is the unit `bench/calibration.json` records the capacity
in and the unit the benchmark's fitted constant is expressed in, so a figure here
and a figure in the tool's output need no conversion between them. Four limits
come with the column, and they are the reason it is a second column and not a
substitute.

**It is a capacity index, not a claim about floating point.** `pgbench` executes
no floating-point arithmetic whatsoever. Cores times clock times SIMD width is
used because it is the quantity that actually differs between the machines in a
rig, and because it is monotone in the parts that do matter. The project's tool
says this in its own first paragraph and refuses to print an absolute throughput
prediction until a measured anchor exists; this book inherits that discipline.

**It does not normalise away the network or the disk.** The per-statement floor
on this rig is a 0.75 ms round trip plus a write-ahead-log fsync, and neither
gets faster when the CPU does. A newer box will not turn the 18.257 ms row into
a fast one - what makes a row fast here is a different configuration, which is
the entire argument of Part 1. Dividing by capacity makes a number portable
between machine classes. It does not make it portable between networks.

**The denominator is one node.** A three-node row and a single-node row divided
by 0.2176 are both per-box figures, which is why the node count is printed beside
every one of them. Where the comparison is about machines bought rather than
machine class, divide by the deployment instead: on the write-only test, three
nodes at `0.6528` TFLOPS give `nodes=0` **594** against the
synchronous-replication baseline's **347** - a fair comparison, since both occupy
the same three boxes, and the same 1.7x.

**For the cluster rounds the denominator rests on one stated assumption.** The
capacity line above is recorded in full for the single-node calibration anchors
in `bench/calibration.json`. The three-node cluster reports record each node's
operating system, glibc, PostgreSQL version, NIC speed and round-trip time - but
not its CPU, and the benchmark plan's own checklist item for recording the rig in
the results header is still unticked. Every tps/TFLOP figure in this book
therefore assumes node1 is the machine those anchors were taken on. It is one
command from being settled, it is flagged wherever it is used, and until it is
run every such figure is an assumption rather than a measurement.

One thing the unit buys, and one thing it does not. `bench/tps_calc.py` fits a
model of the form `tps = A x peak_tflops x clients / (clients + c0)`, with
`A = 13,389 tps/TFLOP` and `c0 = 5.5` clients, and its three single-node anchors
on this same box came in at **5,327**, **8,485** and **9,751** tps/TFLOP.
Reporting this book's figures in the same unit puts them on that scale instead of
on no scale at all - the fastest clustered row above is 1,783. What the gap is
*not* is a like-for-like comparison, and it must not be read as one: the anchors
run `stream.sql` on a single node, while the cluster rounds run `s2.sql` - two
UPDATEs in one transaction - across three nodes with a network round trip in the
middle. The unit supplies a common denominator. The workload still has to match
before two numbers written in it can be subtracted.

What the column is finally for. The **ratios** between rows are the book's
claims, and they are unaffected by hardware, because every row in that table was
measured on the same rig in the same session within minutes of the others. The
**absolute** figures are small because the hardware is thirteen years old. A
reader on current hardware needs to be able to tell which of those two things
they are looking at, and one division does it.

**One alignment, not two.** Dividing by `peak_tflops` aligns the processor and
nothing else. The network is not aligned by it - and on this test environment
the network is not a configuration anyone would choose: 1 Gb/s interfaces and a
measured 0.75 ms round trip, four to eight times worse than a healthy gigabit
LAN. So a per-TFLOP figure from this lab is comparable to a per-TFLOP figure
from a different machine class, and not to one from a different network. On a
synchronous write the network is the larger term, which is why the next section
does that arithmetic instead of leaving it as a caveat.

## Most of the cost is round trips, and the wire is half of one

The section above says the capacity index does not normalise away the network.
That is a caveat, and a caveat is not an argument, so here is the arithmetic
that makes it one. It comes from the companion round in the same test estate -
the one with the leader on a *remote* node, 2026-09-13 - because that round
decomposed the cost instead of only reporting it. Its absolute figures are
therefore higher than the headline table's, and the reason they are is the
subject of Chapter 18.

**One round trip, measured.** The eventual configuration isolates a single hop
cleanly: the origin blocks for 2.21 ms while the remote leader reports 0.75 ms
of work actually done, so transport is 1.46 ms. Broken into its parts:

| component of one round trip | cost | share |
|---|---|---|
| wire, as measured by ICMP round-trip time | 0.76 ms | **52%** |
| the async stack - tonic, HTTP/2, tokio scheduling | ~0.70 ms | **48%** |
| protobuf encode and decode, all four operations of a hop | 0.0022 ms | 0.15% |
| **one round trip** | **1.46 ms** | |

Serialisation is a rounding error, and the report says so in those words after
measuring it directly. The split that matters is the other one: **half of a
round trip is wire, and half is this process's own asynchronous machinery.**

**How many round trips.** The test transaction is two UPDATEs in one
transaction - deliberately the worst case for row contention - and the
configurations differ in how many sequential crossings that implies:

| configuration | sequential round trips | latency |
|---|---|---|
| PostgreSQL synchronous replication, 2 standbys | **1**, and to both standbys in parallel | 4.15 ms |
| yt, eventual - only checkin is remote | **2**, one per write statement | 8.29 ms |
| yt, synchronous 2PC across the party | **6** - checkin and fan-out per statement, then PREPARE, then COMMIT | 23.6 ms |

Six round trips against one, and 5.7x the latency. The report's own heading for
the section is *Why: round-trip count, not any single slow component*, and the
model multiplies out: 6 x 1.46 ms predicts 8.76 ms of transport against
**8.30 ms** measured as the gap between what the origin waited and what the
remote nodes report having done. Two round trips predicts 2.92 ms against
**2.96 ms** measured. That gap is 34% of the transaction in *both*
configurations, because it tracks round-trip count and nothing else.

The model also predicts the scaling, and the scaling was measured directly.
Checkin is a round trip per *statement*, not per transaction, so a one-, two-
and three-statement transaction cost 22.70, 39.31 and 44.08 ms - about 11 ms of
fixed two-phase-commit cost plus 10.7 ms for each statement added. Cost scales
with statements - the one thing worth knowing before writing against a
synchronous cluster, and the reason Chapter 19 derives a transaction's
boundary from the entity rather than from the statement.

**So what would a faster network buy.** The lab runs 1 Gb/s NICs - not 10, not
40 - and its measured 0.75 ms round-trip time is four to eight times worse than
a healthy gigabit LAN at 0.1-0.2 ms, which the report flags about itself. Three
scenarios, all of them arithmetic on the table above:

| | wire per hop | transport per hop | the 6-hop transaction |
|---|---|---|---|
| this lab, as measured | 0.76 ms | 1.46 ms | 23.6 ms |
| a healthy gigabit LAN | ~0.15 ms | ~0.85 ms | **~20 ms** |
| the wire removed entirely - no fabric does this | 0 ms | 0.70 ms | **~19 ms** |

Repairing the lab's own unhealthy gigabit link is worth about **15%**, and the
report computes that one itself. Removing the wire *completely* is worth about
**19%** - and that is the ceiling on what any network purchase can return here,
because the other 48% of every hop is this process's own async stack and no
network interface touches it. Nor is 19% available: past a healthy LAN the
remaining microseconds are switch, driver and scheduler latency rather than
bandwidth, so 10, 25 or 40 Gb/s buys a fraction of the fraction. Bandwidth was
never the constraint - a hop carries 149 bytes.

Set that against the other way of spending the same effort. The project's own
measurements make the per-statement checkin round trip the largest avoidable
cost in a cluster commit, and the way to avoid it is software: issue the right
to write without asking the leader for it. On this transaction checkin is
4.48 ms of the 23.6 - **19%**.

**Removing the entire physical wire and removing one round trip are worth the
same amount, and only one of them is possible.** That is the calculation this
section exists for, and it is why the book's headline table carries a
configuration field rather than a hardware recommendation.

It is also not hypothetical, because the headline table at the top of this
chapter *is* that round trip removed. Those measurements were taken a day later
with the leader local, where checkin costs 0.12 ms instead of 2.50 ms, and the
synchronous configuration lands at 18.257 ms against this round's 23.6 ms. The
two rounds are not a controlled experiment - test 3 came in 9-15% below test 1
across the board, which its author recorded as a caveat rather than a result -
but the direction and the rough size are what the round-trip model predicts.

**What the project therefore does not publish is a required interconnect.**
There is no "40 Gb/s or better" in the documentation, and the arithmetic above
is why there should not be. What the benchmark plan states instead is
procedural: a number from a 1GbE switch is not a number from 10GbE, so measure
the wire before measuring the database, and report the NIC and the round-trip
time beside the result. A result carrying its network keeps its meaning on
someone else's. A promised fabric commits the reader to the wrong variable.

Across zones the point sharpens rather than softens. The cluster's own DNS
design, choosing a read node by probing, uses 2 ms for a same-zone node against
15 ms for one across a zone as its worked example. Six sequential round trips at
a cross-zone 15 ms would be 90 ms of wire before the database has done anything.
That is why the zone and tier rules of Chapter 20 exist to keep a transaction's
participants inside one zone - not to make crossing one faster.

<figure>
<img src="/cap/img/p1-01-roundtrips.svg" alt="the round-trip accounting as a stacked bar per configuration">
<figcaption><b>Figure 1.01.5.</b>
The round-trip accounting as a stacked bar per configuration: one segment per
sequential hop, each split wire / async stack, with remote work shaded
differently and the 1, 2 and 6 hop counts labelled. The three network
scenarios go beside it as a second, shorter stack.
</figcaption>
</figure>

## What this book is not

It is not a proof of anything. The theorem stands; this is engineering downstream
of it.

It is not a claim to have beaten the literature. Tunable consistency is old,
Brewer himself proposed fine granularity in 2012, and the contribution here is
an implementation that takes granularity further than acknowledgement counts -
to placement, origination rights and online reshaping - on a database nobody has
to be talked into using.

It is not a comparison benchmark. There are no numbers here for CockroachDB,
YugabyteDB, Citus or Spanner, because none were run on this rig, and a number
that was not run on your own hardware against your own baseline is an
advertisement. Those systems are described from their public documentation, where
they are described at all.

And it is not a product tour. The system under discussion has shipped subsystems,
designed subsystems and abandoned ones, and the chapters say which is which. The
most useful pages in this book are the ones about defects: nine of them found
while proving that online reshaping worked, fifty-one found by Jepsen, and a
standing note that 231 passing unit tests caught none of the first nine. A
reader who wants to know whether to trust a distributed database should read its
bug list before its feature list, and this one is published.

What it is, then, in one line: an account of an **industry-proven** way of
building this rather than an academically distilled one. The distinction is not
a disparagement of the literature - the theorem is correct, the proofs are
correct, and this book leans on them. It is a statement about which
simplifications are allowed. A distilled treatment is free to assume one
consistency level, uniform objects, no schema, no operator and no user
interface, because those assumptions are what make the theory clean. An account
of production use cannot assume any of them, because every one of them is a
thing the reader has: four hundred tables with different requirements,
constraints that are business rules, an operator held to an SLA, an hour-long
report on the same database as a checkout, and a person waiting at the end of
it. Where the two readings disagree, this book follows the one with the user on
the screen.

## Examples

Both are **illustrative**: they are written to run on a three-node lab, and no
lab was reachable from the machine this book was written on, so neither
carries output. `ex/README.md` defines the four classes and the rule behind
them - no output in that tree is invented.

- `ex/p1/01-cap-partition/` - the Gilbert and Lynch argument as two terminals:
  partition one node, write on the majority side, read on the minority side, and
  watch one register answer two different values at the same moment. Then the
  same partition with the table's rule changed to require a majority, where the
  write is refused and the read stays honest. Same schema, same partition,
  opposite letter given up - which is the chapter's point, that the trap is not
  the theorem but applying one answer to every table.
- `ex/p1/01-classification/` - the five-class table above applied to a
  fifteen-table schema, ending in the configuration rows it produces: eleven
  tables take the cheapest rule, three buy agreement by name, and two are a
  placement decision before they are a consistency one.

## Sources

Project material:

- `cap.md` - *Solving CAP: How YT Cluster Navigates the Impossible Triangle*, the
  article this book grows from; §1 and §3.3 in particular.
- `yt-cluster-lite/tests/cluster-test3.md`, 2026-09-14 - *forced leader: node1 as PG
  main AND yt leader*. Every number in this chapter, including the baseline, the
  80/20 mix and the `wal=half` finding.
- `yt-cluster-lite/tests/BENCH.md` §0a and `yt-cluster-lite/tests/bench/tps_calc.py`,
  with `bench/calibration.json` - the capacity index, the fitted
  tps-per-TFLOP model with `A = 13,389 tps/TFLOP` and `c0 = 5.5` clients, the
  three single-node anchors on the Core i5-4670 at 5,327 / 8,485 / 9,751
  tps/TFLOP, and
  the rule this book follows: report the normalised figure beside the raw one.
- `yt-cluster-lite/tests/cluster-test1.md`, 2026-09-13 - the same measurements with
  the leader remote, and §*Why: round-trip count, not any single slow component*,
  which is the whole source of the round-trip accounting above: the isolated hop,
  its three components, the hop counts, the statement-scaling measurement and the
  healthy-LAN estimate. Also §*The local (non-network) share*, which is where the 2500 µs checkin round trip comes from;
  taken apart in Chapter 18.
- *Where Rows Live*, ytserv 0.16 / ytpgc 0.5, six-node lab, 2026-09-20 - the 100
  live checks, 11 scenario tests, 231 unit tests and nine defects referred to
  above; Part 1's Chapters 20 to 25 draw on it throughout.
- `yt-cluster-lite/tests/jepsen/findings.md` - the 51 findings, reproduced in full in
  Appendix E.

Literature:

- E. Brewer, *Towards Robust Distributed Systems*, PODC keynote, 2000 - the conjecture.
- S. Gilbert and N. Lynch, *Brewer's Conjecture and the Feasibility of Consistent,
  Available, Partition-Tolerant Web Services*, ACM SIGACT News 33(2), 2002 - the
  proof, and the partially synchronous result this book builds on.
- E. Brewer, *CAP Twelve Years Later: How the "Rules" Have Changed*, IEEE
  Computer 45(2), 2012 - "two of three" called misleading by its author, and the
  argument for fine granularity.
- D. Abadi, *Consistency Tradeoffs in Modern Distributed Database System Design:
  CAP is Only Part of the Story*, IEEE Computer 45(2), 2012 - PACELC.
- M. Kleppmann, *A Critique of the CAP Theorem*, arXiv:1509.05393, 2015 - why
  CAP's availability is the wrong variable and delay-sensitivity is a better one.
- M. Herlihy and J. Wing, *Linearizability: A Correctness Condition for
  Concurrent Objects*, ACM TOPLAS 12(3), 1990 - what CAP's C actually means.
- G. DeCandia et al., *Dynamo: Amazon's Highly Available Key-value Store*, SOSP, 2007.
- J. Corbett et al., *Spanner: Google's Globally-Distributed Database*, OSDI, 2012.
- PostgreSQL documentation, *Synchronous Replication* and `synchronous_commit` -
  the per-transaction durability scope that is the honest baseline for this book's
  claims.

To verify before publication: the public cloud post-mortem cited on
dbinvent.github.io as an example of a transaction-isolation defect becoming a
global incident. It belongs in this chapter's opening, but only against the
primary document - not against a secondhand summary.

<!-- nav -->
*[up: Part 1](00-part.md) &middot; [1.02 The workload is already partitioned &rarr;](02-the-workload-is-already-partitioned.md)*
<!-- /nav -->
