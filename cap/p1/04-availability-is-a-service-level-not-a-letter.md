---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "04"
order: 104
title: "Availability is a service level, not a letter"
permalink: /cap/1/04-availability-is-a-service-level-not-a-letter/
---

# 04. Availability is a service level, not a letter

> CAP's A is a predicate: every request to a non-failing node gets a response.
> Nobody has ever been held to that, and nobody has ever wanted it - it is
> satisfied by a reply that arrives in a minute and broken by a single dropped
> packet. What an operator is actually held to is a service level, and what a
> service level is made of is a timeout and a retry. This chapter replaces the
> letter with the thing: the budget is a human attention budget, because
> production ends on a screen; one extra wait beats an error with a button on
> it; an occasional automatic retry is a feature and not a confession; and the
> one quantity that is never on the table is an acknowledged write. A system
> that can lose one when a master changes is disqualified, not tuned.

## What the letter says, and why nobody is held to it

Gilbert and Lynch define availability as: every request received by a
non-failing node must result in a response. Chapter 01 states that definition
precisely because the proof depends on it, and the proof is sound.

As an engineering target it is simultaneously too strong and too weak, and both
halves of that are worth being specific about.

It is **too strong** because a single unanswered request breaks it. Not a slow
one, not a degraded one - one request that times out and the system is, formally,
not available. By that standard no system anybody has ever operated has been
available for a single month, which makes the property useless for deciding
anything.

It is **too weak** because the definition says nothing about *when*. A response
after sixty seconds is a response. A system that answers every query eventually,
with no bound, satisfies CAP's A completely while being entirely unusable. Every
real argument about availability is an argument about latency, and the formal
definition has no latency in it at all.

This is the gap Kleppmann's 2015 critique drives through: CAP's availability is
the wrong variable, and delay-sensitivity is the right one. This book agrees and
goes one step further into the operational. The variable is not even latency in
the abstract - it is **a service level, as written down in an agreement, as
measured at the client, including the client's own timeout and retry.**

## What a service level is made of

Write out what an availability commitment actually contains and the letter
disappears entirely.

A service level is a percentage over a window, and the percentage buys you an
error budget:

| Target | Unavailable per 30-day month | Per week |
|---|---|---|
| 99.5% | 3 h 36 min | 50 min |
| 99.9% | 43.2 min | 10.1 min |
| 99.95% | 21.6 min | 5 min |
| 99.99% | 4.32 min | 1 min |

Three things about that table decide everything that follows.

First, the budget is **minutes per month**, not requests. It is a quantity you
spend, and the engineering question is what you spend it on. Spending four
minutes a month on a rolling restart that nobody notices is different from
spending four minutes on one incident in which five thousand people saw a red
box, even though the arithmetic is identical.

Second, it is measured **at the client**. What is on the contract is whether the
application could complete its work, not whether a particular node answered a
particular packet. A request that failed on the first attempt and succeeded on
an automatic second attempt 40 milliseconds later did not consume any budget,
because nothing upstream experienced an outage. That single observation is why
the author's definition puts "overall network timeout + retry" inside the
definition of availability rather than outside it as an implementation detail.

Third, the window is long and the increments are small. Four minutes a month is
240 seconds. A retry that costs 5 milliseconds can be spent forty-eight thousand
times inside the tightest commitment in that table without touching the budget.
Retries are cheap in exactly the currency that availability is denominated in,
and this is the central arithmetic of the chapter.

## The budget is a human attention budget

Chapter 03 established why the observer is the right vantage point: production
transactions end on somebody's screen, and the traffic that does not is
analytical and tolerates delay absolutely. Take that seriously for availability
and the latency targets stop being arbitrary.

The thresholds of human response-time perception have been stable in the
literature since Miller's 1968 paper and are usually quoted in Nielsen's form:

- **0.1 s** - the limit for an action to feel instantaneous, as though the
  interface reacted directly.
- **1 s** - the limit for a user's flow of thought to stay unbroken, though the
  delay is noticed.
- **10 s** - the limit of attention. Past this the user goes elsewhere, and on
  return has to re-establish what they were doing.

Now put the cluster's measured write latencies against that scale. From the
three-node round of Chapter 02: 2.577 ms at `nodes=0`, 4.410 ms for PostgreSQL
synchronous replication with two standbys, 18.257 ms at `nodes=half`.

All three are between **one five-hundredth and one fifth of the smallest
threshold on the list.** The entire spread that Part 1 spends chapters
accounting for - a seven-fold difference in write latency - is invisible to a
human being inside a single transaction. It matters enormously for throughput,
for how much hardware the workload needs, for what happens under concurrency,
and those are real engineering concerns worth every microsecond of Chapter 14's
attention. But as a *user-facing availability* question, a 16-millisecond
difference per statement is not one.

What is visible on that scale is a timeout. A client that gives up after 5
seconds and shows an error has spent half the attention budget and then thrown
the work away. That is the event an availability commitment is actually about,
and it is three orders of magnitude away from anything in the latency table.

*Example: `ex/p1/04-budget/`.*

<figure>
<img src="/cap/img/p1-04-two-scales.svg" alt="one logarithmic axis from 0.1 ms to 10 s">
<figcaption><b>Figure 1.04.1.</b>
One logarithmic axis from 0.1 ms to 10 s, with the three measured write
latencies clustered at one end and the human perception thresholds and a
client timeout at the other. The point of the figure is the emptiness between
them.
</figcaption>
</figure>

## One extra wait beats an error with a button on it

Here is the author's position stated flatly, and then the reason it is right
rather than merely humane.

Given a transient failure - a packet lost, a node restarting, a leader being
reassigned - the system has two options. It can wait and try again, and return a
success a little later than usual. Or it can return an error and let the
application put a *Retry* button in front of the user.

The second is worse, and not by a little.

The cost of the wait is bounded and small. One extra round trip on a path that
costs single-digit milliseconds is single-digit milliseconds. Even a generous
backoff - retry after 50 ms, then 200 ms - keeps the whole exchange inside the
0.1 second band where the interface still feels direct.

The cost of the error is unbounded, because it is paid in human time and human
doubt. The user has to notice the message, read it, decide whether to trust it,
and act. They have to re-establish what they were doing. If the operation was a
form, they may have to re-enter it. And then the part that no amount of interface
design fixes:

**An error after a write is ambiguous. A wait is not.**

When a write fails with a network error, neither the user nor the application
knows whether it landed. The request may have been lost on the way out, in which
case nothing happened. It may have been lost on the way back, in which case
everything happened. A *Retry* button in that state is an invitation to submit
the operation twice, and the user pressing it has no way to know which case they
are in. This is where duplicate orders come from, and duplicate payments, and
the support ticket that says "I only clicked once".

A wait has none of that structure. The operation is still in flight; the answer
is still coming; there is exactly one attempt in the system. The ambiguity is
never created, so it never has to be resolved.

And there is a dependency here worth making explicit, because it is the reason
this chapter can only be written after Chapter 03. **An automatic retry is only
safe in a system that refuses duplicates rather than merging them.** If
conflicting writes are resolved by last-write-wins, a retry can overwrite
something; if the arbiter is commit order and a conflicting second write is
refused, a retry is harmless - at worst it is told no, which is the outcome
Chapter 03 established as correct and legible. The availability argument rests on
the consistency definition. Taking a weaker C to buy a bigger A would take away
the property that makes the retry safe in the first place.

So: **an occasional automatic retry is a feature, not a confession.** It should
be in the client, it should be bounded, it should be logged so the rate is
visible, and it should not be surfaced to the user at all unless it fails.

*Example: `ex/p1/04-retry/`.*

<figure>
<img src="/cap/img/p1-04-wait-vs-error.svg" alt="two timelines for the same transient failure">
<figcaption><b>Figure 1.04.2.</b>
Two timelines for the same transient failure: wait-and-retry ending in one
success, error-and-button ending in a user decision, a resubmission and an
ambiguous outcome.
</figcaption>
</figure>

## The quantity that is never on the table

Everything above is a trade. This is not.

**An acknowledged write must not be lost.** Not under failover, not under
partition, not under a rolling upgrade, not under a power cut on one node. If the
system said yes, the data is there. This is the floor beneath the whole book, and
unlike the latency numbers it is not a setting.

The author's note is blunt about the consequence, and the bluntness is
deliberate: *existing systems with a possible data loss on master switch is not
acceptable and must not tolerate.* That is a disqualification, not a tuning
parameter, and it rules out a configuration that an enormous number of production
deployments are running right now.

The configuration in question is asynchronous replication with automatic
promotion. A primary accepts a write, commits it locally, acknowledges it to the
client, and streams it to a standby afterwards. If the primary fails in the
window between the acknowledgement and the standby receiving it, and the standby
is promoted, those transactions are gone - acknowledged, invisible,
unrecoverable without replaying from the old primary's disk, which in a real
incident is exactly what nobody has. PostgreSQL's own documentation is clear
about this; it is not a defect, it is the stated semantics of the mode. The
defect is choosing it and then describing the result as highly available.

The usual answer is synchronous replication, and it works - at the price
Chapter 02 measured. PostgreSQL synchronous commit to two standbys costs
**4.410 ms and 226.8 tps** - 1,042 tps per TFLOP of the rig - with both standbys
flushing WAL to disk before the primary returns. It is a genuine disk-sync
two-node baseline and it does not lose acknowledged writes. What it gives you is
**one node that can accept a write and two that cannot**, which is the shape of
the availability problem: the data is safe, and your write capacity is a single
machine with two expensive understudies.

Against that, the measured alternative from the same round is `nodes=0` at
**2.577 ms and 388.0 tps**, 1,783 per TFLOP - and the report's own framing is
the one to quote: three writable nodes at 388 tps against one writable node at
227 tps. Faster, and every node accepts writes, and what is given up is read
freshness on the peers rather than write safety.

## There is nothing to promote

The reason those two rows differ is structural rather than clever, and it is the
availability argument of Part 1 in one sentence: **a cluster in which every node
accepts writes has no promotion event.**

Think about what failover actually is in the primary-standby model. It is a
procedure with a decision in the middle of it. Something must notice the primary
is gone; something must decide it is really gone rather than briefly unreachable;
something must choose a standby; something must promote it; something must
redirect the clients; and if two somethings disagree you have two primaries and
a much worse problem than an outage. Every one of those steps is a place for the
availability budget to be spent, and the data-loss window described above lives
inside the gap between them.

Where there is no dedicated master, none of that sequence exists. There is
nothing to detect, nothing to promote, nothing to redirect. A node being gone is
not an event that changes the cluster's shape; it changes how many copies are
reachable, which the per-table configuration already has an answer for.
Arbitration still happens - Chapter 12 is about RAFT terms, subterms, and a
coordinator that assigns without sitting on the write path - but arbitration is
not the same thing as a write path with a single entrance.

This is why availability, in this design, reduces to the author's two words:
**timeout and retry**. The client's question is no longer "has a new primary been
elected yet" but "is the node I am talking to up, and if not, is another one" -
and the answer to the second is yes by construction, because the others accept
writes too.

*Example: `ex/p1/04-async-failover/`.*

<figure>
<img src="/cap/img/p1-04-no-promotion.svg" alt="the primary-standby failover sequence with its decision points and its data-loss window marked">
<figcaption><b>Figure 1.04.3.</b>
The primary-standby failover sequence with its decision points and its
data-loss window marked, beside a multi-writer cluster where the same node
loss removes a copy and triggers no sequence at all.
</figcaption>
</figure>

## What is not available, stated honestly

A chapter arguing that availability is a service level owes the reader the part
of the service level that says no.

**At `nodes=half`, a minority partition refuses writes.** If the cluster splits
and your node is on the small side, writes to tables configured for a majority
are refused until the split heals. This is correct - the alternative is two
sides both accepting conflicting writes, which is the lost-update failure
Chapter 03 forbids - and it is a refusal in Chapter 03's sense: visible,
immediate, legible, safe to retry. It must appear in the SLA. A table configured
this way has deliberately bought consistency with availability, and the customer
is entitled to know which tables those are.

**At `nodes=0`, reads during a partition may be stale.** The node answers - so
availability in the service-level sense is intact - but what it answers with may
be behind. For the great majority of reads this is the correct trade and
invisible per Chapter 03. For a read that is about to become an input to a write
it is not, which is exactly the line Chapter 08 draws.

**A write to a boundary whose nodes are all unreachable fails.** No
configuration conjures a copy that is not there. What the design controls is how
large that boundary is and how many copies it has, which is Chapter 05 and
Chapter 21.

Notice what those three say together: **the per-table setting that chooses
consistency also chooses availability for that table.** They are the same dial
seen from two sides. This is PACELC's point - that the trade in normal operation
is latency against consistency, not availability against consistency - made
concrete as a row in a configuration table. Chapter 16 is the reference for the
settings; Chapter 17 is the procedure for deciding which table gets which, and
after this chapter that procedure has a second column: what each choice commits
you to in an agreement.

*Example: `ex/p1/04-ambiguous-error/`.*

## One database, two populations

There is a sentence that sounds like a contradiction and is not: *the database
is accepting hour-long transactions, and the user-facing path is holding a
single-digit-millisecond service level.* Both at once, on the same database, on
the same tables.

It is not a contradiction because **the service level attaches to the class of
request, not to the database.** The analytical query that reads an entire
quarter, the maintenance job that rewrites a shard, the nightly export - these
are not slow violations of the user-facing SLA. They are a different contract
that happens to share storage. Measuring them against the same number is a
category error, and the usual consequence of making it is that somebody
"optimises" the analytical path by forbidding it, or defends the SLA by taking
the database offline for maintenance windows.

Two populations, written down separately:

| | User-facing | Analytical and maintenance |
|---|---|---|
| Latency target | single-digit to low-double-digit ms, per the table below | seconds to hours, by design |
| Who is waiting | a person on a screen | a scheduler, a report, an operator |
| Error budget | spent on their attention - Chapter 01's three thresholds | effectively none; a retry tomorrow is free |
| Correctness requirement | the constraint holds at commit | the result is consistent as of a declared point |
| Tolerable staleness | none where a read feeds a write | absolute |

The claim that makes this work is the one the author states flatly: production
use cases end on a user's screen, and what does not end there is analytical and
tolerates delay absolutely. There is no third population to design for, which is
why two columns are enough.

But stating it is not enough, and this is where the design has to carry weight
rather than the prose. A service level per class is only real if a long
transaction **cannot** consume the user-facing path's resources. Two mechanisms
in this book are what make that true, and both are load-bearing rather than
incidental:

- **Analytical reads do not join the write path.** They are served from
  stabilised data with the stability window declared in the plan, which is
  Chapter 28's subject. An hour-long read holding a boundary open would
  otherwise stall exactly the writes this chapter promises to keep fast.
- **Maintenance does not stop writers.** Changing the shape of the data under
  load runs as dual write, content-based gate, backfill and a flip - never two
  writers, never zero - which is Chapter 22. A maintenance window that refuses
  writes is the availability failure of this chapter wearing a change-control
  badge.

Where a long-running transaction *does* take the user-facing path - a report
written as a plain `SELECT` against live tables inside a transaction, a migration
run in one statement during business hours - the SLA is not protected by
declaring two populations. It is broken, by that query, and the honest way to
write the row is as an operational rule rather than a guarantee: the class is
enforced by where the query is routed, and routing it wrongly is an incident
whose cause is a query, not a cluster.

*Example: `ex/p1/04-classes/`.*

## Writing it down

The practical output of this chapter is a table an operator can put in front of
a customer, derived rather than asserted. One row per class of table, from
Chapter 01's classification, with the dictionary Chapter 03 added:

| Class | Configuration | Normal-operation latency | Under partition, minority side | Loss of an acknowledged write |
|---|---|---|---|---|
| Ledger, within a boundary | two nodes confirm | single-digit ms | writes refused, visibly | never |
| Session, cart, presence | `nodes=0` | ~2.6 ms measured | writes accepted, reads may be stale | never |
| Dictionary | half the cluster or more | ~18 ms, on a write that happens monthly | writes refused, visibly | never |
| Telemetry | asynchronous | sub-ms, backpressure refused rather than queued | accepted, may be dropped | **rows may be dropped under pressure, by design and by declaration** |
| Analytical reads | stabilised data, Chapter 28 | seconds to minutes, by design | served | not applicable |

The last two rows are the honest ones. Telemetry is the single place in this
scheme where data loss is permitted, and it is permitted because the alternative
is backpressure onto the application - and it is written into the row rather than
discovered during an incident. Analytical reads tolerate delay absolutely, which
is why they are not in the availability conversation at all.

Every other row says **never** in the last column, and that column is the one
this chapter exists to defend.

<figure>
<img src="/cap/img/p1-04-sla-rows.svg" alt="the service-level table above as a figure">
<figcaption><b>Figure 1.04.4.</b>
The service-level table above as a figure: class, setting, latency, behaviour
on the minority side, and the one column that is never a trade.
</figcaption>
</figure>

## Examples

One of the five ran; the rest need a database, two instances or a lab.
`ex/README.md` defines the classes.

- `ex/p1/04-classes/` - **illustrative**: the two populations as one query
  against `pg_stat_activity`, grouped by age and by the path they arrived on,
  with what each long transaction is holding - and a last line that says whether
  any path is carrying both populations at once, which is the breach rather than
  slowness.
- `ex/p1/04-budget/` - **illustrative**: the error-budget arithmetic as three
  columns - a target in and minutes out, what one extra wait spends at your own
  request rate, and how many retries the budget absorbs - ending with the
  failure it deliberately cannot price.
- `ex/p1/04-retry/` - **simulated**, and it ran: twenty thousand writes through
  a server that sometimes fails after committing, with a bounded retry and an
  assertion that no logical write applied twice. 1.04% of requests retried and
  spent 5.5% of a 99.99% month; of those retries, 137 found their own earlier
  write and were refused as duplicates while 71 had written nothing at all. The
  two look identical to the client, and only the first is dangerous.
- `ex/p1/04-ambiguous-error/` - **illustrative**: a payment committed and the
  connection killed before the answer arrives, then resubmitted - once against a
  table where the business identity is not declared, where it is accepted and the
  customer is charged twice with no error anywhere, and once where it is
  declared, where the resubmission is refused `23505`.
- `ex/p1/04-async-failover/` - **illustrative**: a write acknowledged on a
  primary whose asynchronous standby has not received it, then the ordinary
  stop-and-promote, after which the row is absent. Run again with a synchronous
  standby, the same sequence keeps it. Plain PostgreSQL throughout - the baseline
  this chapter's disqualification is argued against.

## Sources

Author's definition:

- The statement of C, A and P from the user's side, 2026-11-28, kept verbatim in
  [the outline](../part_plan.md) §Part 1 and in [the plan](../PLAN.md) §4. This
  chapter is the A paragraph, together with the note that production use cases
  end on a user's screen while analytical ones tolerate delay absolutely.

Project material:

- `yt-cluster-lite/tests/cluster-test3.md`, 2026-09-14 - the measured latencies and
  throughputs, the synchronous-replication baseline and its settings, and
  finding 3.
- `resilience.md` - cadence, circuit breaker and traffic shaper: the adaptive
  limits around a pipeline that keeps failing. Part 4 covers them; they are the
  server-side counterpart to this chapter's client-side retry.
- `health.md` - what the cluster considers a healthy node, and the rank and
  membership questions that replace promotion. Chapter 13.
- `alerts.md` - what an operator is told, and when.

Literature:

- S. Gilbert and N. Lynch, *Brewer's Conjecture…*, ACM SIGACT News 33(2), 2002 -
  the formal definition of availability this chapter sets aside.
- M. Kleppmann, *A Critique of the CAP Theorem*, arXiv:1509.05393, 2015 - why
  CAP's availability is the wrong variable.
- D. Abadi, *CAP is Only Part of the Story*, IEEE Computer 45(2), 2012 - PACELC,
  and the observation that the normal-operation trade is latency against
  consistency.
- R. B. Miller, *Response Time in Man-Computer Conversational Transactions*,
  AFIPS 1968; S. Card, G. Robertson and J. Mackinlay, *The Information
  Visualizer*, CHI 1991; J. Nielsen, *Usability Engineering*, 1993 - the three
  response-time thresholds.
- PostgreSQL documentation, *Log-Shipping Standby Servers*, *Synchronous
  Replication* and `synchronous_commit` - the semantics of asynchronous
  promotion, and the synchronous mode that avoids it.

To verify before publication: an end-to-end measurement of the client-visible
recovery time when a node is lost under each configuration. The architecture
removes the promotion sequence, and the per-stage costs are measured, but the
figure a service-level agreement would actually quote - how long a client waits
on the statement that was in flight when a node vanished - is not yet in any
public test report, and this chapter must not imply that it is.

<!-- nav -->
*[&larr; 1.03 Consistency, from the observer's side](03-consistency-from-the-observers-side.md) &middot; [up: Part 1](00-part.md) &middot; [1.05 Partition: the boundary the business already drew &rarr;](05-partition-the-boundary-the-business-already-drew.md)*
<!-- /nav -->
