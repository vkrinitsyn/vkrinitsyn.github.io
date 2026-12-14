---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "08"
order: 108
title: "Where eventual consistency stops being fine"
permalink: /cap/1/08-where-eventual-consistency-stops-being-fine/
---

# 8. Where eventual consistency stops being fine

> One rule, and the whole configuration story reduces to it. Eventual
> consistency is correct - not tolerable, correct - until one of two things is
> true: a read becomes an input to a write, or a constraint has to hold across
> more than one machine. Everything on the near side of that line is free.
> Everything on the far side has a price, and chapter 01 measured it.

## The rule, in one sentence

**Eventual consistency is fine until it reaches writes and constraints.**

That is claim 6, and it is the decision rule the rest of Part 1 keeps
returning to. It is worth stating what kind of sentence it is. It is not a
preference, and it is not a risk appetite. It is a *test* - something you can
apply to a specific table, in a specific product, and get an answer that does
not depend on how brave you feel about stale data.

The two triggers, separated:

1. **A read becomes an input to a write.** Something is read, a decision is
   made against what was read, and the decision is written down. If the read
   was stale, the decision was made against a world that no longer exists.
2. **A constraint has to hold across more than one machine.** The rule being
   enforced spans rows that do not live on one node, so no single node can
   evaluate it.

If neither is true, eventual is not a compromise - it is the correct
engineering choice, and paying for anything stronger is waste. If either is
true, eventual is not "slightly risky"; it is wrong, and the failure will not
announce itself.

<figure>
<img src="/cap/img/p1-08-the-line.svg" alt="the rule as one diagram">
<figcaption><b>Figure 1.08.1.</b>
The rule as one diagram: a read, and the two branches that cross the line -
into a decision, or into a constraint that spans machines - with the near side
shaded as free.
</figcaption>
</figure>

## Why the rule is about reads, not about staleness

The common framing is "how stale can we tolerate?", usually answered in
seconds, and it is the wrong question. Staleness is not harmful. Staleness
*entering a decision* is harmful.

A user looking at a list of their orders is looking at the past. The list was
assembled some milliseconds ago; by the time their eye reaches the screen it is
older still; if one order's status changed in between, the user sees the old
one and nothing whatsoever has gone wrong. They will refresh, or they will not,
and either way no state in the system is now inconsistent. The staleness was
absorbed by the fact that *looking does not change anything*.

Now the same staleness, with a decision attached. The user sees "3 remaining"
and clicks *Buy*. If the click's handler trusts the 3 - carries it forward,
subtracts one, writes 2 - then the staleness has been converted into a wrong
write, and the wrongness is durable. Chapter 03 is this case in full, with the
counter and the two parties, and its resolution is the one that matters here:
the displayed 3 is an observation and the constraint at commit is the promise.

So the question is never "how stale". The question is **"does anything decide
on this?"** - and that is a property of the code path, not of the data.

## The near side of the line

Where eventual is simply correct, and asking for more is spending money to
make a product slower:

| Read | Why eventual is correct |
|---|---|
| a list, a feed, a search result, a history | the user is looking at the past by definition; a later item appearing on refresh is the expected behaviour, not a defect |
| a dashboard, a report, a count, an aggregate | chapter 04's second population: these tolerate delay absolutely, and the stability window is a feature because a number that changes while you read it is worse |
| a profile, a description, a catalogue entry rendered to a page | read far more often than written, and a write is somebody editing their own thing, so the stale reader is almost never the writer |
| a notification or an audit view | a record of something that already happened; it cannot become less true |
| anything derived that can be recomputed | the derivation is the authority, not the stored copy |

Two things are worth noticing about that table. The first is how much of a
normal product it covers - which is chapter 02's measurement from the other
direction: four reads for every write, and the reads are overwhelmingly of this
kind. The second is that the right-hand column never says "and the risk is
acceptable". It says the staleness has nowhere to do damage.

*Example: `ex/p1/08-find-the-inputs/`.*

## The far side: the two triggers, with tests

**Trigger one: the read is an input to a write.**

The test is mechanical. Follow the value from the read to the next write in the
same logical operation. If the value, or anything computed from it, appears in
a `WHERE`, a `SET`, a conditional that chooses whether to write, or a quantity
being written - the read is an input.

```sql
-- an input: the read value decides and is carried into the write
SELECT balance FROM account WHERE id = $1;        -- 100
-- application decides: 100 >= 30, so allow
UPDATE account SET balance = 70 WHERE id = $1;    -- the 70 came from the read
```

```sql
-- not an input: the database re-reads and re-decides inside the write
UPDATE account SET balance = balance - 30
 WHERE id = $1 AND balance >= 30;
```

The second form is the same business decision with the read moved *inside* the
write, where it is evaluated against the current row under a lock. It needs no
cluster-wide agreement to be correct for a single account, because the node
holding the row decides against the row. This rewrite does more work than
anything else in the chapter, and it converts a large share of apparent
strong-consistency requirements into ordinary cheap writes.

One thing the second form does *not* do, and it matters as much as what it
does: it does not turn the change into a delta on the wire. The arithmetic runs
once, on the node that evaluated the statement against its own copy of the row,
and what reaches the other nodes is the **result** - `balance` is now 70 - not
the instruction to subtract 30. Two things follow from that. The node that
decides has to be the node holding the current row, because one that is behind
computes against a smaller world and the number it computes is what
propagates, which is chapter 09's severe finding in a sentence. And the copies
cannot re-derive the value or repair it, which is why the order in which
changes are applied is load-bearing rather than an optimisation - chapter 09's
zero-row apply defect, and the ordered-apply fix that closed it.

What holds it together is the setting chapter 03 quotes: at `nodes=0` the
cluster is eventual on reads and strong on writes, and a peer serving stale
reads still blocks before writing those rows. That block is what keeps the
deciding node from deciding against a smaller world. So the rewrite is
necessary and not sufficient - it buys correctness at the deciding node, and
the per-table setting is what makes the deciding node the right one.

**Trigger two: the constraint spans machines.**

The test is chapter 05's step 4: can one statement, or one invariant, touch
rows belonging to two different boundary instances - and do those instances
live on different nodes? Global uniqueness is the common case; a shared
quantity between two parties is the other; a dictionary that everyone reads is
the third. Chapter 07's isolation table is where the line falls precisely: a
constraint on the row being written is enforced locally and costs nothing
extra; an invariant that must read other rows, elsewhere, is this trigger.

*Example: `ex/p1/08-read-as-input/`.*

<figure>
<img src="/cap/img/p1-08-read-inside-write.svg" alt="the rewrite">
<figcaption><b>Figure 1.08.2.</b>
The rewrite: the decision moving from the application into the `WHERE` clause,
with the window that closes when it does, and the computed value - not the
delta - leaving for the other nodes.
</figcaption>
</figure>

## The same read, twice

The sharpest version of the rule, because it shows that the property belongs to
the use and not to the query.

One query: `SELECT seats_left FROM event WHERE id = 42`.

| Used for | Trigger? | Correct setting |
|---|---|---|
| rendering "12 seats left", "about 10 left" or "hurry - only 2 left" on a page | no - nobody decides, the user does | eventual; the cheapest read available |
| rendering any of those and enabling a *Book* button | still no - the button's handler is where the decision happens, and the handler must not trust the number | eventual for the display, and the write must re-decide |
| deciding in application code whether to insert a booking | **yes** - trigger one | either move the decision into the write, or pay for agreement |
| enforcing "no more bookings than seats" where bookings live on several nodes | **yes** - trigger two | the per-table setting, and chapter 24's price |

Rows one and two are the same screen, and they are where a number on a page is
most often mistaken for a promise. An exact "12 seats left", an approximate
"about 10 left" and a marketing nudge "hurry - only 2 left" differ in tone, not
in correctness class: not one of them holds anything. The product's contract
with the user is that nothing is reserved until the confirmation comes back,
and users read those lines that way already. A stale number there is wrong on a
screen for a moment and costs nothing - which is what the near-side table meant
by *the staleness has nowhere to do damage*. What has to be right is the
confirmation, and that is rows three and four.

The difference between row two and row three is not the data and not the
staleness - it is whether the application carried the number forward into a
decision. That is why this chapter's rule
can be applied by reading code rather than by estimating risk.

*Example: `ex/p1/08-same-read-twice/`.*

## What it costs to cross the line

Measured, on the three-node rig of chapter 01 - a 2013 desktop quad-core,
`peak_tflops = 0.2176`, 1 Gb/s NICs with an ICMP round-trip time of 0.75 ms,
`pgbench` at concurrency 1, the realistic 80/20 read/write mix:

| Configuration | Overall | tps/TFLOP | Read | Write |
|---|---|---|---|---|
| no cluster trigger at all - plain local PostgreSQL | 2360.3 tps | 10,847 | 0.153 ms | 1.471 ms |
| `nodes=0` - strong on write, eventual on read | 1509.3 tps | 6,936 | 0.075 ms | 2.686 ms |
| PostgreSQL built-in synchronous replication, 2 standbys | 932.7 tps | 4,286 | 0.196 ms | 4.366 ms |
| `nodes=half` - synchronous cross-node agreement | 263.2 tps | 1,210 | 0.179 ms | 16.134 ms |

Read the write column, because that is where the line is crossed. Staying on
the near side costs **2.686 ms** a write. Crossing it costs **16.134 ms** - six
times more, and the overall throughput falls from 1509 to 263, a factor of 5.7.
Note also that the near-side configuration is *faster than PostgreSQL's own
synchronous replication* on the same hardware, which is the thing that makes
the whole argument practical rather than merely principled: the cheap side of
the line is not a degraded mode.

One number in that table is not explained by the test report and is recorded
rather than interpreted: the `nodes=0` read latency of 0.075 ms is lower than
plain local PostgreSQL's 0.153 ms. Nothing in this book rests on it, and it is
left as recorded rather than given a mechanism it has not been shown to have.

<figure>
<img src="/cap/img/p1-08-price.svg" alt="the four configurations of the 80/20 table as paired bars, read and write latency">
<figcaption><b>Figure 1.08.3.</b>
The four configurations of the 80/20 table as paired bars, read and write
latency, with the 2.686 ms and 16.134 ms writes marked.
</figcaption>
</figure>

## And crossing the line does not scale with concurrency

This is the part that changes how the price should be read, and it is the most
useful thing in the test's convergence runs.

| Workload | `nodes=0` | tps/TFLOP | `nodes=half` | tps/TFLOP |
|---|---|---|---|---|
| multi-row, concurrency 1 (three runs) | 378 / 345 / 333 tps | 1,737 / 1,586 / 1,530 | 54.3 tps | 250 |
| multi-row, concurrency 4 | **496.8 tps** | 2,283 | 60.9 tps | 280 |
| multi-row, concurrency 8 | **577.8 tps** | 2,655 | 57.2 tps | 263 |

The near side of the line **scales**: 1.5x the throughput from one client to
eight, as concurrency fills the gaps between round trips. The far side is
**flat** - 250, 280, 263 per TFLOP, which is noise around a constant. Adding
clients to a workload that needs cross-node agreement on every write does not
add throughput, because the thing being waited for is sequential and shared.

So the cost of crossing the line is not "5.7x" as a one-off tax. It is 5.7x
*and* the loss of the ability to buy your way out with load. A workload on the
near side gets faster as it gets busier; a workload on the far side gets a
queue. That is the strongest practical argument in Part 1 for deciding this
per table instead of per cluster.

Those convergence runs are also where the correctness claim sits: after the
write-ordering fix, **14 of 14 runs converged**, across both configurations,
hot-row and multi-row workloads, concurrency 1, 4 and 8, and the 80/20 mix.
Eventual means eventual, and it was checked.

*Example: `ex/p1/08-concurrency-curve/`.*

<figure>
<img src="/cap/img/p1-08-flat-curve.svg" alt="throughput against concurrency for both sides of the line">
<figcaption><b>Figure 1.08.4.</b>
Throughput against concurrency for both sides of the line: one curve rising
from 1,737 to 2,655 tps/TFLOP, the other flat at about 260.
</figcaption>
</figure>

## Where the tables sit

Mapping the rule onto chapter 05's three groups:

| Group | Trigger? | Where it lands |
|---|---|---|
| **entity-local** - the bulk of writes, disjoint between boundary instances | usually neither, once reads are moved inside writes | the near side; the cheap setting, and it scales |
| **reference** - dictionaries, read by everything, written rarely | trigger two, every time: everyone reads it, so everyone must agree | the far side, and it is affordable precisely because the writes are rare |
| **cross-boundary** - ledgers, transfers, shared quantities | trigger two by construction, and often trigger one as well | the far side, paid for deliberately; chapter 24 |

The reference row is the one that makes the per-table approach pay. It needs
the widest agreement in the cluster and it asks for it a handful of times a
day, so the 16 ms write and the flat concurrency curve are charged against
almost no traffic. A system with one cluster-wide consistency setting cannot
make that trade: it must either weaken the dictionary or price every
entity-local write at the dictionary's cost.

*Example: `ex/p1/08-per-table/`.*

## The fields, and what each one answers

The settings are rows in the cluster's own configuration table, per table, and
each one answers a different question. Resolution happens at read time against
a sparse store, so changing a default changes every table's effective value
without rewriting any rows.

| Field | The question it answers |
|---|---|
| `nodes` | how many nodes must agree before this table's write commits |
| `half` | the quorum shorthand: a majority rather than a count |
| `at_least` | a floor on participants, independent of the quorum |
| `sc` | whether a read must be strongly consistent, or may be eventual - the read side of this chapter's line |
| `wal` | whether the cluster's own write-ahead log participates |

Two honesty notes carried from chapter 01, because the figures above are
labelled with these fields. In the session that produced them, `wal=half` was
measured as **not wired**: the internal write-ahead-log send fired zero times
in every configuration, because the field was not yet connected to anything. So
both measured runs were in effect `nodes=0` and `nodes=half` with `wal` ignored.
And the per-table resolution described above is a **design** document for the
combined configuration surface; what is shipped and measured is the per-table
consistency fields themselves.

## Where the rule is hard to apply

Three honest difficulties, because the rule is clean and its application is
not.

**You cannot always see the decision.** A read served over an API to a consumer
you do not control is a read whose use you do not know. Somebody downstream will
carry the value into a decision, and your table's setting was chosen on the
assumption that nobody would. The mitigation is not a stronger setting
everywhere; it is making the write side re-decide, so that a consumer's stale
read cannot produce a bad write no matter what they do with it.

**Derived data becomes an input later.** A roll-up built for a dashboard is on
the near side on the day it ships. Two quarters later a feature reads it to
decide whether to send a dunning e-mail, and the table crossed the line without
anyone changing it. This is the same failure as the append-only log at the end
of chapter 06, and the only real defence is that the decision rule is written
down where the next person will look - which is what this chapter is for.

**The rewrite is not always available.** Moving the read inside the write works
when the decision can be expressed as a predicate on the row being written. It
does not work when the decision needs a quantity assembled from many rows -
"the customer's total exposure across all accounts" - and that case is trigger
two whether you like it or not. Naming it early is cheaper than discovering it
when the aggregate disagrees with the constraint.

## What follows

Chapter 09 takes the other side: what the business actually sees when the
invariant is not enforced anywhere - the double booking, the oversell, the
second account on one address, the acknowledged write that is gone - with each
failure matched to the setting that refuses it. That closes the argument half
of Part 1.

Then the mechanism. Chapter 15 is the read path and what eventual-on-read
actually costs; chapter 16 turns this chapter's rule into configuration;
chapter 17 is choosing the level per table with this chapter's three groups in
hand; chapter 18 is the speed-ups that move the near-side numbers; and chapter
24 is the far side priced in full.

## Examples

All five are **illustrative**. Three run on a plain PostgreSQL; two need a
cluster and say so. `ex/README.md` defines the classes.

- `ex/p1/08-read-as-input/` - trigger one applied to eight read/write pairs,
  four of which are inputs. The useful ones are the three that write no column
  they read - including the form whose read value appears in no statement at
  all, only in the `if` that chooses whether to write. Then the claim about the
  rewrite, checked on one machine with logical decoding: the decoded line says
  `balance[bigint]:70`, and the words `balance - 30` are nowhere in it. Two
  subtracting statements leave two images, 40 and 30; apply them in the other
  order and the row ends at 40 with ten units gone.
- `ex/p1/08-find-the-inputs/` - every `UPDATE` the database has seen,
  classified per assignment: near side when the value comes from the row's own
  columns, suspect when it comes from a parameter. The seeded workload carries
  one deliberate false negative and one deliberate false positive, both kept,
  and the file names the three forms no query over statements can ever find.
  The deliverable is the count and the calls behind it - whether trigger one is
  a morning's reading or a quarter's work.
- `ex/p1/08-same-read-twice/` - the four uses as four statements, then the
  two halves of the claim made visible. A `REPEATABLE READ` snapshot stands for
  an eventual read, so the page says twelve while the other terminal sells all
  twelve. The handler that re-decides inside one data-modifying CTE refuses,
  correctly. The handler that carries the page's number forward produces
  thirteen bookings for a twelve-seat event **and** a counter that now invites
  eleven more - two faults from one carried value, and the second outlives the
  incident.
- `ex/p1/08-per-table/` - six tables, two per group, each given its group's
  setting and then read back as the cluster resolves it with the source of every
  field. The entity-local rows are written explicitly rather than left to a
  default, because an explicit cheap setting is a decision and an absent row is
  an assumption. `wal` is left unset: in the measured session it was recorded as
  not wired.
- `ex/p1/08-concurrency-curve/` - the sweep, written for a cluster of the
  reader's own, with no host or path from any lab in it. Two settings, three
  client counts, three repeats, one CSV, and the effective value read back
  before each block so the figures are not measuring an assumption. A failed run
  is written as a row with an empty `tps` rather than dropped, because a sweep
  that skips its slowest cells reports the wrong shape. A hot-row workload ships
  beside the multi-row one: the near side scales on the second and not on the
  first, and saying only the second would be an overclaim.

## Sources

- `yt-cluster-lite/tests/cluster-test3.md` - the write-only and 80/20 results, the
  read and write latency columns, the concurrency sweep, and the 14 of 14
  convergence runs after the ordering fix. The source of every figure in this
  chapter.
- `yt-cluster-lite/tests/BENCH.md` - the measurement discipline, including reporting
  a normalised figure beside raw throughput, and the rig's capacity index.
- `combined-config.md` - the per-table configuration surface and read-time
  resolution against a sparse store. Cited as a **design** document for the
  combined cross-database layout; the per-table consistency fields themselves
  are shipped.
- `cap.md` §3.3 - the project's own framing of per-table synchronisation rules
  as a data-classification problem. Cited for the framing; its illustrative SQL
  is not the shipped configuration surface.

<!-- nav -->
*[&larr; 1.07 The schema is not a suggestion](07-the-schema-is-not-a-suggestion.md) &middot; [up: Part 1](00-part.md) &middot; [1.09 The bill for avoiding it &rarr;](09-the-bill-for-avoiding-it.md)*
<!-- /nav -->
