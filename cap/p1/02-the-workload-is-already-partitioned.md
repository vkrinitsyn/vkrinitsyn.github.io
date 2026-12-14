---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "02"
order: 102
title: "The workload is already partitioned"
permalink: /cap/1/02-the-workload-is-already-partitioned/
---

# 02. The workload is already partitioned

> The theorem reasons about an arbitrary workload. Yours is not arbitrary: it is
> read-dominated, and the writes inside it are scoped to one business entity at
> a time, which means the schema arrives at the cluster already split along lines
> somebody drew for business reasons years ago. This chapter measures that claim
> instead of asserting it - on a three-node cluster, at an 80/20 read-write mix -
> and then measures the thing that stops it from being a free lunch: an 80/20
> mix of *statements* is a 96/4 mix of *time*. Both numbers are needed. The first
> says the CAP trade-off is charged on a minority of your statements; the second
> says that minority is where all the money goes.

## The claim, and what would falsify it

The claim has two halves and they are usually stated together, which hides the
fact that they are independent.

The first half is about volume: in a transactional application, reads outnumber
writes heavily - four to one is the conventional shape, and worse ratios are
common in anything with a user interface. This half is unremarkable. Nobody
disputes it, every database vendor's benchmark page assumes it, and it is the
reason read replicas were invented.

The second half is the one that matters and it is almost never stated: the
writes are **disjoint**. Not "few", not "small" - disjoint. A write in a
transactional application is overwhelmingly scoped to a single business entity:
insert a row for this user, update this order, append this posting to that
account's ledger, set this device's last-seen timestamp. Two such writes,
belonging to two different users, have no row in common. They cannot conflict.
Partition the network between the machines holding them and nothing becomes
inconsistent, because there is no shared register for them to disagree about.

Put the halves together and you get the claim in the chapter title. The workload
does not need to be sharded; it **is** sharded, by a key the business chose
before anyone chose a database. All the cluster has to do is stop pretending
otherwise.

What would falsify it, concretely:

- a write mix where most statements touch a row that other entities also write
  - a global counter, a single-row rate limit, a shared sequence table, a queue
  whose head every worker updates;
- an entity whose rows are written by other entities as a matter of course - the
  kind of schema where a status change on one order rewrites three other orders;
- a read-write ratio near parity, which happens in ingestion and in anything
  whose primary job is to accumulate rather than to serve.

Those exist. The chapter ends on them, because a claim that cannot fail is not
worth measuring. But first the measurement.

<figure>
<img src="/cap/img/p1-02-entity-boundary.svg" alt="one schema fragment, three entities">
<figcaption><b>Figure 1.02.1.</b>
One schema fragment, three entities, the writes drawn as arrows inside each
entity's rows and the two arrows that cross - global uniqueness and the shared
counter - drawn in the colour reserved for statements that must be configured
deliberately.
</figcaption>
</figure>

## Counting your own workload, before believing anyone

The ratio is not a thing to assume. PostgreSQL will tell you what yours is, and
the answer takes two queries. The first gives the statement mix:

```sql
-- requires pg_stat_statements
SELECT
  CASE
    WHEN query ~* '^\s*(select|with)' THEN 'read'
    WHEN query ~* '^\s*(insert|update|delete|merge)' THEN 'write'
    ELSE 'other'
  END                                        AS kind,
  sum(calls)                                 AS calls,
  round(100.0 * sum(calls) / sum(sum(calls)) OVER (), 1) AS pct_calls,
  round(sum(total_exec_time)::numeric, 0)    AS ms_total,
  round(100.0 * sum(total_exec_time) / sum(sum(total_exec_time)) OVER (), 1)
                                             AS pct_time
FROM pg_stat_statements
GROUP BY 1
ORDER BY calls DESC;
```

Two columns, not one. `pct_calls` is the number everybody quotes; `pct_time` is
the number that decides what the cluster will cost you, and the gap between them
is the subject of the fourth section below. Run this on a production replica
before reading further, because the rest of this chapter is more interesting
when you know your own figures.

The second query asks whether the writes are entity-scoped, which the statistics
views cannot answer directly - they count tuples, not predicates. What they can
do is point at the suspects:

```sql
SELECT relname,
       n_tup_ins + n_tup_upd + n_tup_del AS writes,
       n_live_tup                        AS live_rows,
       round((n_tup_upd + n_tup_del)::numeric
             / greatest(n_live_tup, 1), 2) AS churn_per_row
FROM pg_stat_user_tables
WHERE n_tup_ins + n_tup_upd + n_tup_del > 0
ORDER BY churn_per_row DESC
LIMIT 20;
```

A table with a high write count and a tiny row count is a shared register
wearing a table's clothes: the counter, the lock row, the queue head, the
`settings` table somebody writes on every request. Those are the rows that
cross entity boundaries, and in most schemas there are between two and six of
them. The rest of the list - the big tables with churn well under one - is the
entity-scoped majority. Chapter 05 turns this from a suspect list into a
boundary.

## What the mix actually looks like, measured

The numbers below come from the third of three cost tests on a three-node
cluster: node1 originating writes with PostgreSQL 16 on port 5434, node2 and
node3 as peers, ICMP round-trip time 0.75 ms between them, every run starting
from a wiped WAL, a synchronised restart, a resync and a verified-converged
state. The leader is pinned onto the originating node, which removes the
`checkin` round trip rather than optimising it - Chapter 18 is about that
handover and what it is worth.

Four configurations, one concurrent client, an 80/20 read-write mix:

| configuration | overall tps | tps/TFLOP | read ms | write ms |
|---|---|---|---|---|
| no trigger - plain local PostgreSQL, one node | 2360.3 | 10,847 | 0.153 | 1.471 |
| yt `nodes=0` - eventual on reads, strong on writes | 1509.3 | 6,936 | 0.075 | 2.686 |
| PostgreSQL synchronous replication, 2 standbys | 932.7 | 4,286 | 0.196 | 4.366 |
| yt `nodes=half` - synchronous cross-node 2PC | 263.2 | 1,210 | 0.179 | 16.134 |

tps/TFLOP is the measured throughput divided by one node's capacity index -
`peak_tflops = 0.2176` for a 2013 desktop quad-core, defined with its four
caveats in Chapter 01. The first row is one machine and the rest are three, which is why
the node count travels with every figure.

Read the second row against the third, because that is the comparison an
operator actually faces. Both give you a cluster that survives losing a machine.
The synchronous-replication row gives you one node that can accept a write and
two that cannot; the `nodes=0` row gives you three nodes that can all accept
writes, at 1.6x the throughput, and what it trades away is read freshness on the
peers rather than write safety. That framing - three writable nodes at 388 tps
against one writable node at 227 tps on the write-only test - is the honest one,
and it is the single most load-bearing measurement in Part 1.

The fourth row is the price of refusing to believe the disjointness claim. At
`nodes=half` every write waits for a majority of the cluster whether or not any
other statement in flight could possibly have touched the same row. It is not a
badly implemented configuration; it is a correctly implemented configuration
doing work that the workload above did not require. It exists because some
tables do require it, and Chapter 08 is about telling the two apart.

*Example: `ex/p1/02-mix/`.*

## An 80/20 transaction mix is not an 80/20 time mix

Here is the finding that keeps this chapter from being an advertisement.

Take the `nodes=half` row and spend the statements. Eighty reads at 0.179 ms is
14.3 ms. Twenty writes at 16.134 ms is 322.7 ms. The reads are **4% of the
elapsed time** and the writes are **96%** of it. The transaction mix is 80/20;
the time mix is 4/96.

That ratio is not an artefact of the slow configuration. It is the general shape:

| configuration | write share of elapsed time, 80/20 mix |
|---|---|
| no trigger - plain local PostgreSQL | 71% |
| PostgreSQL synchronous replication | 85% |
| yt `nodes=half` | 96% |

Even on plain local PostgreSQL with no cluster at all, 20% of the statements
consume 71% of the time. Adding a cluster does not create this asymmetry, it
sharpens it - and the sharper it is, the more completely a write-path decision
determines the behaviour of the whole system.

Two consequences follow, and they point in opposite directions, which is why
both have to be said.

The first is a warning. "Most of my traffic is reads" is not a defence against a
badly chosen write configuration. The same test measures degradation against
plain local PostgreSQL at −91.7% for a write-only workload and −86.9% at the
80/20 mix. Moving from an all-write workload to a realistic one recovered under
five percentage points. If you were hoping the read majority would dilute a 16 ms
write, it will not: it dilutes it by almost exactly nothing.

The second is the reason the rest of Part 1 is shaped as it is. If writes are
96% of the time, then write-path engineering is 96% of the available
improvement, and everything the cluster does to a read is in the noise. That is
why Chapter 14 takes a single write statement apart stage by stage and accounts
for every microsecond, and why Chapter 18 is about three different ways to pay
for one of those stages. Reading chapters get less space in this part not
because reads are unimportant to the application, but because they are nearly
free to the cluster - which is the next section.

*Example: `ex/p1/02-time-share/`.*

<figure>
<img src="/cap/img/p1-02-statements-vs-time.svg" alt="two stacked bars side by side">
<figcaption><b>Figure 1.02.2.</b>
Two stacked bars side by side: the 80/20 statement mix against the 4/96 time
mix at `nodes=half`, with the 71% and 85% write shares marked on the same
scale for plain PostgreSQL and synchronous replication.
</figcaption>
</figure>

## Reads are nearly free; the bill is a write-path bill

Compare the read column across the four configurations and the whole range is
0.075 to 0.196 ms. Plain local PostgreSQL reads at 0.153 ms. With `nodes=half`
the same read costs 0.179 ms - 26 microseconds more, on an operation that was
already under a fifth of a millisecond.

The `nodes=0` read figure of 0.075 ms is *below* the no-trigger figure, which
deserves a flag rather than a victory lap. A read that is faster with the
cluster than without it is not a result anybody should bank, and the test report
says so itself: the 80/20 figures came in 9-15% under the previous round's
measurements, and a single sample cannot separate that from run-to-run variance.
What the number supports is the weak claim, not the strong one: cluster
membership does not make reads meaningfully more expensive. It does not support
the claim that it makes them cheaper, and this book does not make that claim.

The weak claim is enough. If reads are unaffected and writes carry everything,
then the CAP question - what does a commit wait for - is a question about a
minority of statements that happens to own the majority of the clock. That is a
much more tractable problem than "choose a consistency model for your
application", because a minority of statements can be enumerated, classified and
configured one at a time. A whole application cannot.

## Disjointness has a signature, and it shows up under concurrency

Everything so far has been single-client. One client at a time cannot tell a
disjoint workload from a contended one, because there is nothing to contend
with. Raise the concurrency and the difference becomes visible.

| workload | `nodes=0` | `nodes=half` |
|---|---|---|
| multi-row, c=1 (three runs) | 378 / 345 / 333 tps | 54.3 / 52.4 / 54.2 tps |
| hot-row, c=1 | converged | 54.0 tps |
| multi-row, c=4 | **496.8 tps** | 60.9 tps |
| multi-row, c=8 | **577.8 tps** | 57.2 tps |

Normalised against the rig's `peak_tflops = 0.2176`, that is 1,530-1,737
tps/TFLOP at one client, 2,283 at four and 2,655 at eight, against a flat
250 → 280 → 263 for `nodes=half`. The curve is the finding, and dividing by the capacity index does
not bend it.

Under `nodes=0` throughput climbs with concurrency: 333-378 tps at one client,
496.8 at four, 577.8 at eight. The writes are landing on different rows, so
adding clients adds work in parallel rather than adding contention. That is what
a disjoint write set looks like from the outside, and it is as close to a direct
measurement of the chapter's claim as a benchmark can get.

Under `nodes=half` the same workload goes 54 → 61 → 57 tps. Flat, then slightly
down. The writes are still disjoint - nothing about the data changed between the
two columns - but the configuration serialises them anyway, because each one
waits on a cross-node fan-out whose cost is indifferent to whether any conflict
was possible. The per-stage breakdown shows where it sits: of the 3.26 ms the
test attributes to `cluster_save` at `nodes=half`, 2.95 ms is the fan-out and
0.27 ms is checkin, against a `cluster_save` total of 0.16 ms at `nodes=0`.
That is the whole mechanism of the flat line, and Chapter 14 accounts for the
rest of the statement around it.

The lesson is not "use `nodes=0`". It is that **a disjoint workload only pays
off under a configuration that admits the disjointness**. The data being
pre-partitioned is a property of your schema; exploiting it is a property of the
cluster. One without the other buys nothing, which is exactly the situation
application-level sharding leaves you in, and the subject of Chapter 10.

All fourteen convergence runs in this round converged - both configurations,
hot-row and multi-row, c=1, c=4, c=8, and the 80/20 mix. The throughput figures
above are therefore comparisons between configurations that both ended up with
the same data, which is the only kind of throughput comparison worth printing.

*Example: `ex/p1/02-disjointness/`.*

<figure>
<img src="/cap/img/p1-02-concurrency.svg" alt="throughput against client count, two lines">
<figcaption><b>Figure 1.02.3.</b>
Throughput against client count, two lines: `nodes=0` rising 333 → 497 → 578
tps, `nodes=half` flat at 54 → 61 → 57 tps. The divergence between the lines
is the signature of an admitted disjoint write set.
</figcaption>
</figure>

## Where the claim fails

Six places. They are listed here rather than in a later chapter because a reader
whose schema is mostly made of them should know by the end of this chapter that
the argument of Part 1 applies to them weakly.

**The shared counter.** A single row that every entity increments - a global
sequence kept in a table, a licence seat count, a rate limit, a stock level for
one SKU that every customer buys from. These do not pre-partition by anything,
because the business genuinely does have one of them. They need a cluster-wide
guarantee and they should get one; the point of per-table configuration is that
they can get one without the other four hundred tables paying for it.

**The queue table.** Every worker updates the head. Churn per row in the hundreds
or thousands. Technically a shared register, practically a contention point even
on one machine. Part 4's chapter on etcd as a queue surface exists partly
because this pattern belongs outside the relational tables it keeps colliding
with.

**Global uniqueness.** One account per e-mail address, across the whole cluster.
No entity owns the constraint, so the constraint crosses every boundary by
definition. This is the single most common reason a schema that looks perfectly
partitioned needs one strongly-configured index, and Chapter 07 is largely about
it.

**Cross-entity reporting.** A query - or worse, a write - that aggregates over
all entities: end-of-day totals, a leaderboard, a materialised view maintained
by trigger. Reads of this shape are what Chapter 28 routes to an analytics engine
instead; writes of this shape are a design decision to revisit.

**Ingestion.** A write-dominated pipeline has no 80% read majority to begin with,
and the time mix is simply the write mix. Nothing in this chapter is wrong there,
it is merely vacuous: the whole system is the 20%.

**The schema that writes sideways.** Some applications - older ERP schemas
especially - routinely update rows belonging to several entities in one
transaction, because a status change propagates. These schemas are not
pre-partitioned, and no cluster configuration will make them so. What they need
is the honest answer that their transaction boundaries are their real
boundaries, which is where Chapter 19's runtime-derived sets stop being an
optimisation and become the only correct description.

*Example: `ex/p1/02-suspects/`.*

## What follows for the rest of Part 1

Three things, and they are the agenda of the next six chapters.

If most statements do not cross an entity boundary, then the interesting work is
finding the boundary. That is Chapter 05: not the hash the infrastructure
chooses, but the entity the business already chose, and how to recognise it in a
schema you did not design.

If the minority that does cross owns 96% of the clock, then the decision of
which statements get a cluster-wide guarantee is the highest-leverage decision in
the system - and it has to be made per table, with a rule rather than a taste.
Chapters 06 to 08 build the rule: what a transaction is actually for, what a
constraint actually is, and the single condition under which eventual
consistency stops being correct.

And if the data is pre-partitioned but the configuration has to admit it, then
the question of *where* the partitioning logic lives is not a matter of taste
either. Chapters 10 and 11 are the two answers this system rejects - in the
application, and in a forked database - and why what is left is an extension and
a daemon beside an engine nobody modified.

## Examples

All four are **illustrative**: they run as printed, but nobody has run them
for the book, so none carries output. `ex/README.md` defines the classes.

- `ex/p1/02-mix/` - the two `pg_stat_statements` queries above, with the top
  statements inside each kind and the one-line summary of how far the statement
  mix and the time mix diverge. That gap is the lever arm.
- `ex/p1/02-suspects/` - the churn-per-row query extended into a search for each
  of the six shapes from §Where the claim fails, with a confidence column -
  including the one shape that **cannot** be found from table statistics at all,
  because it is a property of the application's transactions.
- `ex/p1/02-disjointness/` - the concurrency matrix reduced: the same workload at
  one, four and eight clients against two rules, run twice - once where each
  node owns its own key range and once where all three write the same rows. The
  disjoint input is the repository's own benchmark file, lifted unchanged; the
  contended twin is written for the book. Read the two slopes, not the twelve
  numbers.
- `ex/p1/02-time-share/` - the write share of elapsed time on the reader's own
  system, then the same mix re-costed at three write latencies, which is how a
  reader decides whether a cluster's write cost is a rounding error on their
  workload or the whole clock.

## Sources

Project material:

- `yt-cluster-lite/tests/cluster-test3.md`, 2026-09-14 - *forced leader: node1 as PG
  main AND yt leader*. Every measured number in this chapter: the 80/20 table,
  the write-only baseline, the concurrency matrix, the per-stage breakdown,
  finding 3 (three writable nodes against one) and finding 4 (the time mix).
- `yt-cluster-lite/tests/BENCH.md` §0a and `yt-cluster-lite/tests/bench/tps_calc.py`,
  with `bench/calibration.json` - the capacity index, the fitted
  tps-per-TFLOP model, the three single-node anchors on the Core i5-4670, and
  the rule this book follows: report the normalised figure beside the raw one.
- `yt-cluster-lite/tests/cluster-test1.md`, 2026-09-13 - the same measurements with a
  remote leader, which is where the 2.50 ms checkin stage comes from; the
  contrast is Chapter 18's subject.
- `yt-cluster/shard.md` - shard and virtual partition design. Use case 1,
  partition by `user_id` for a set of nodes, is the design document's own first
  example of an entity boundary.
- `cap.md` §1 - *Solving CAP: How YT Cluster Navigates the Impossible Triangle*,
  for the framing this chapter narrows.

External:

- PostgreSQL documentation, `pg_stat_statements` and the cumulative statistics
  views - the two queries in §Counting your own workload use nothing else.

To verify before publication: whether the 80/20 figures hold on a repeated run,
given the report's own note that they came in 9-15% below the previous round and
that single samples cannot be separated from variance. The argument of this
chapter does not depend on the exact values - it depends on the ratio between
the statement mix and the time mix, which is robust to that spread - but the
table should be re-measured rather than reprinted.

<!-- nav -->
*[&larr; 1.01 The theorem, and the trap](01-the-theorem-and-the-trap.md) &middot; [up: Part 1](00-part.md) &middot; [1.03 Consistency, from the observer's side &rarr;](03-consistency-from-the-observers-side.md)*
<!-- /nav -->
