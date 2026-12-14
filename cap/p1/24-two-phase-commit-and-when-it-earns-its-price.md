---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "24"
order: 124
title: "Two-phase commit, and when it earns its price"
permalink: /cap/1/24-two-phase-commit-and-when-it-earns-its-price/
---

# 24. Two-phase commit, and when it earns its price

> There is a real two-phase commit here, it is PostgreSQL's own, and it costs
> about what one more statement in the transaction costs. Chapter 03 gave the
> rule for when it is required; this chapter pays for it, builds it, and then
> opens the drawer where almost every severe defect in the published fault
> suite turned out to live: the cluster's *record* of a decision and the
> database's *prepared transaction* are two copies of one fact, and the code
> kept believing the cheaper one.

## The rule, costed

Chapter 03 stated it in one sentence: a two-phase commit is required when a
single user-visible decision spans data on more than one node *and* a constraint
has to hold across them. Otherwise it is not needed, and paying for it is a
mistake rather than a precaution.

Two rows of that chapter's table are the whole decision. The transfer - one
decision landing in two boundaries at once - is the case the mechanism exists
for: neither half may commit alone, because the constraint spans them. Writes to
different entities - different users, tenants, accounts - are the case it is
wrongly applied to: they cannot conflict, so there is nothing to arbitrate, and
a protocol that makes them wait is charging for a collision that was impossible.

Here is the price list that makes the rule more than hygiene. In the
September 2026 cost profile, a three-node cluster at `half`, a two-statement
transaction cost **23.6 ms at 42 transactions per second** - 5.7 times
PostgreSQL's own synchronous replication to two standbys on the same wire, 18%
of its throughput. Of the 19.50 ms the origin spends blocked, the two phases are
**3.05 ms of prepare and 5.11 ms of commit: 8.16 ms, 42% of all the waiting**.
The members' own reported work for those phases - 1.95 and 3.60 - is about half
of the 11.20 ms of work they report in total.

And the shape of the bill, which is what you plan against: the project fits its
measurements to about **11 ms fixed plus about 10.7 ms per statement**, from
22.70 ms for one statement, 39.31 for two and 44.08 for three. The fixed part is
the two phases. So **a statement added to the transaction buys roughly the same
bill as the whole two-phase commit does** - chapter 14 derives the same number
from the other direction, and chapter 19's advice to shape transactions around
entities is this arithmetic in prose.

<figure>
<img src="/cap/img/p1-24-cost-shape.svg" alt="11 ms fixed plus 10.7 ms per statement, with the three measured points on it">
<figcaption><b>Figure 1.24.1.</b>
11 ms fixed plus 10.7 ms per statement, with the three measured points on it.
</figcaption>
</figure>

## It is PostgreSQL's own two-phase commit

Each party member applies the write inside a transaction it leaves open, and the
origin's commit asks each one to `PREPARE TRANSACTION` it - the database's own
two-phase commit, not a protocol written over it. That is why chapter 11's node
needs `max_prepared_transactions` raised, and the apply path's connection pool is
sized from that same setting, with a floor of 32.

What the decision buys: prepared state that survives a crash without a bespoke
journal of in-flight writes, and a commit the database guarantees rather than the
cluster re-implementing it.

What it costs is this chapter's second half. A prepared transaction is a
**transaction with no session present**: it holds its rows locked, it is invisible
to readers, and it waits for a decision that has to arrive from somewhere else.
Its existence is recorded in two places - the database's own prepared-transaction
list and the cluster's record of the subterm - and those two can disagree.

## Six round trips, and why PostgreSQL's replication needs one

The latency is not a slow component. It is a count.

A two-statement transaction at `half` makes **six sequential remote round
trips**: a check-in and a modify fan-out for each statement, then prepare, then
commit. Transport measured on the isolated single-hop configuration is 1.46 ms
per round trip, of which the wire itself is 0.76 ms (52%) and the asynchronous
stack about 0.70 ms (48%); protocol-buffer encoding is 0.0022 ms, 0.15%, a
rounding error. The transport overhead is **34% of the transaction in every
configuration measured** - it tracks round-trip count and nothing else.

PostgreSQL's own synchronous replication does the same durability job in **one**
round trip, and ships to its standbys in parallel: one standby costs 4.03 ms and
two cost 4.15 ms, which is why the two numbers are nearly the same. Six round
trips against one is 5.7 times the latency, and that is the whole explanation.

The project's own conclusion is the honest one: the available tuning - one
check-in per transaction instead of per statement, and overlapping the check-in
with the fan-out, which are strictly sequential today - is worth 3 to 5 ms of the
23.6. **Matching a single acknowledgement round trip is a protocol change, not
tuning.** That sentence is the ceiling on this chapter's optimism, and chapter 18
is where the levers that do exist were measured.

*Example: `ex/p1/24-skip-complete/`.*

<figure>
<img src="/cap/img/p1-24-six-round-trips.svg" alt="the six sequential hops of a two-statement transaction beside PostgreSQL's one parallel hop">
<figcaption><b>Figure 1.24.2.</b>
The six sequential hops of a two-statement transaction beside PostgreSQL's one
parallel hop.
</figcaption>
</figure>

## The cheapest two-phase commit is the one that never runs

The largest win in that session was not making the phases faster. It was
noticing when they are unnecessary.

When a write registers nothing on the server - nothing to complete - the reply
now says so, and the trigger skips **both** the prepare and the commit round
trips. Measured back to back: **282 to 358 transactions per second at one client
(+27%), 803 to 1078 at eight (+34%)**, with 500 transactions producing 1000
modify calls and **zero** completion calls, and at `half` the flag correctly
staying off, all three nodes converging, no prepared-transaction leaks.

Three details of how that flag is built are worth more than the speedup:

- It is **stamped once** in a wrapper around the save, from the transaction map,
  rather than at each of the five early returns inside - so a return added later
  cannot forget it.
- The client **ORs it in and never clears it**: a transaction can touch several
  tables, and one statement that needs no completion must not cancel an earlier
  one that does.
- Its sense is deliberately negative, so the protocol default - false, "do call
  complete" - is the old behaviour, which is what makes it safe across a version
  skew. Chapters 21 and 23 made the same point about hashes and checksums; this
  is the flag-shaped version of it.

And the warning recorded beside it, which is chapter 23's dangerous zero again:
the peers' summed affected-row count **must not** be used to decide this,
because a legitimate zero-row apply is indistinguishable from nothing having
happened.

*Example: `ex/p1/24-different-entities/`.*

## The family of defects: the record and the database disagreed

Five of the suite's twenty-four severe findings are one shape. Each is a
different way for the cluster's record and PostgreSQL's prepared-transaction list
to fall out of step, and in each one the code trusted the record.

- **A prepared transaction left behind.** A member stopped right after its
  prepare, with the transaction prepared and its record not yet moved. The
  rollback that reached it later was only *recorded* - the prepared transaction
  held its rows for good. *The database is now asked.*
- **A prepared transaction with no record.** A member stopped repeatedly right
  after preparing, came back with no record of the subterm and the transaction
  still prepared; the decided write was then applied over the prepared one's
  locks and waited on them for good. *Transactions found prepared as the service
  starts are now looked up once and finished by the decision.*
- **A rollback that missed a prepared transaction.** The decision reached a
  member whose process no longer listed the transaction as prepared; the rollback
  was only remembered, and the row stayed locked. *A decision now finishes a
  prepared transaction by its name when the database holds it, listed or not.*
- **A prepared record closed as committed.** The origin, killed between its
  prepare and its commit, sent from its restart the call that closes a subterm; a
  member holding the transaction prepared closed its record as committed and
  never committed the transaction - the write invisible there, its rows locked,
  every later decision passing it by as settled. *A close now leaves a prepared
  record to its outcome, which the catch-up brings.*
- **A record closed for statements that never prepared.** The same close, from
  the other side: a member's statements that never reached a prepare there were
  closed anyway. *The record now goes back to its initial state and the catch-up
  brings the outcome.*

The shape, stated once: **a prepared transaction is the only piece of this
system's state that lives in two stores at once, and the authoritative copy is
always the database's.** Every fix above moves the code from the record to the
database - ask it, look it up at start-up, finish by name, leave the record
alone when the database still holds the transaction. A record is a convenience;
a lock is a fact.

<figure>
<img src="/cap/img/p1-24-two-stores.svg" alt="one prepared transaction recorded in two places, with the five ways they fell out of step">
<figcaption><b>Figure 1.24.3.</b>
One prepared transaction recorded in two places, with the five ways they fell
out of step.
</figcaption>
</figure>

## Every member is a participant, or it is not a protocol

One finding is not about bookkeeping but about the protocol's own integrity, and
it is the most instructive in the chapter.

A party member's participation in the two-phase commit had been treated as
**optional**. A member whose statement failed, or which never acknowledged its
prepare, was dropped and the rest went on; only an abandon notice - which a
network partition loses - kept that member's record from closing as committed.
Found through a node cut off mid-transaction that came back, read its subterm as
held, never pulled it, and ended the run with the inserted row missing and its
own version complete.

The fix states the rule: **every member of a party is a participant in that
transaction's two-phase commit.** A member's failed statement, or a prepare it
did not acknowledge, rolls the transaction back on every node - a plain rollback,
exactly as the strongest level already behaved.

Two companions from the same family. The suite's first finding was a duplicate
insert that committed *although every party member refused it* - fixed so that a
member holding the key refuses it as a conflict, the leader checks an insert the
way it checks an update, and **a party that has lost every member is vetoed**.
And the strongest level was redefined as every node *online*, so that a safe
restart is an ordinary event rather than a correctness question.

The principle underneath all three: **a two-phase commit with an optional
participant is a one-phase commit with extra latency.** It costs the full six
round trips and guarantees what a single round trip would.

## A lock with nobody holding it

Why this family is severe rather than inconvenient: every one of its failures
ends with rows locked by a transaction no session owns, and the damage spreads
outward from there.

Two findings show the spread. In the first, a catch-up's write of a row waited on
the lock of a transaction held prepared on that node - whose *outcome the same
catch-up had still to bring*. The catch-up never ended, no later one ran, and the
node stayed behind: a deadlock between a mechanism and itself. The fix is a
bounded wait - twice the statement timeout, then fail, roll back, and leave a gap
the next catch-up closes once the prepared transaction is finished - which is the
same shape as chapter 22's refusal to wait forever for a settled state.

In the second, row locks were held for good by party sessions whose origin's
rollback never arrived, and by a deadlock across two nodes. The fixes: a party
session that is blocking a local writer yields, and one whose origin has already
decided is ended - and the status call that was supposed to ask the origin, and
never answered, had itself to be fixed first. **A watchdog that does not answer
is worse than no watchdog, because the system waits for it.**

The operational consequence is a setting that stops looking like tuning:
`max_prepared_transactions` is the ceiling on how many of these can exist at
once, and the apply pool is sized from it. On a node where that ceiling is too
low, the failure is not slowness; it is a refused prepare in the middle of a
commit.

*Example: `ex/p1/24-stuck-prepared/`.*

## When it earns its price

Chapter 03's rule, now with the implementation's own facts attached:

| The write | What it needs | What the implementation does |
|---|---|---|
| one decision landing in two boundaries at once | a two-phase commit across both | this chapter's mechanism, at about 8 ms of the origin's waiting on this wire |
| writes to different entities | nothing between them | the party is derived per statement, so "two participants" is a computation, not a deployment - chapter 19 |
| a dictionary every node reads | half the cluster or more | the same mechanism, and the write is monthly, so the price does not matter |
| append-only telemetry | nothing | eventual: the two phases cost 0.14 ms together, because they do not happen |

The last row is the measurement that makes the rule concrete. At the eventual
level the entire two-phase apparatus costs a seventh of a millisecond, because
there is no party and nothing to prepare. The price of this chapter's mechanism
is not a property of the cluster; it is a property of the table you turned it on
for.

There is a cluster-level knob named for the obvious optimisation - a one-phase
commit, for the case with a single participant. It exists, it is off, and nothing
is published about it.

*Example: `ex/p1/24-transfer/`.*

## Where the argument fails

**Nothing here measures a two-participant transaction as such.** Every figure in
this chapter comes from a three-node cluster at `half`, which happens to be two
members of three. The claim that four hundred tables should not pay for what a
few need is arithmetic from chapter 03, not a measured comparison between a
two-node party and a larger one.

**The fixed cost is measured on one poor wire.** The 0.76 ms round trip is bad
for gigabit; on a normal local network the whole transaction would land near
20 ms rather than 23.6. It changes the number and not the ranking, because
PostgreSQL's replication crosses the same wire once.

**The streaming result points the other way here.** On this serial workload the
single-stream transport measured 8% better at `half` - 23.69 against 25.65 ms -
while the concurrency measurement in chapter 18 recorded it as a regression with
head-of-line blocking. One serial measurement is not a verdict, and the project's
recorded conclusion follows the concurrent one.

**The `wal` level was unwired in every configuration measured**, so nothing in
this chapter measures a two-phase commit at the log level; the paired
configurations were the same run twice.

**The defect family was found only under faults.** Kills, pauses and partitions
with a fault injector produced all of it; the unit tests passed throughout, which
is the subject of the next chapter.

**The one-phase knob is unexplored.** The cheapest case this chapter identifies -
a single participant - has a configuration flag and no published behaviour.

## What follows

Chapter 25 is the accounting: what a mutable topology actually costs to verify,
nine defects that only a live cluster could show, and why a suite of passing unit
tests was not evidence of anything the last three chapters needed.

## Examples

- `ex/p1/24-transfer/` - the case the mechanism exists for: one decision across
  two boundaries, with the constraint that spans them.
- `ex/p1/24-different-entities/` - the same workload shaped per entity, with the
  party derived to one node and the two phases gone.
- `ex/p1/24-skip-complete/` - a transaction that registers nothing, with the
  prepare and commit round trips absent from the trace.
- `ex/p1/24-stuck-prepared/` - a prepared transaction with no decision, what it
  locks, and how the decision finishes it by name.

## Sources

- `yt-cluster-lite/tests/cluster-test1.md` - the September 2026 cost profile: the
  headline comparison against PostgreSQL's own synchronous replication, the
  per-stage breakdown of the two phases, the round-trip count and transport
  split, the statements-not-transactions scaling, the completion-skip fix with
  its three design details and its A/B numbers, and the recorded list of what is
  left.
- `yt-cluster-lite/tests/jepsen/findings.md` - the severe findings in the prepared-
  transaction family with their fixes; the optional-participant finding and its
  rollback rule; the first finding's veto of a party that lost every member; the
  bounded wait that broke the catch-up deadlock; and the held row locks of party
  sessions whose origin never answered.
- `cap/p1/03-consistency-from-the-observers-side.md` - the decision rule this
  chapter costs, and the case table two of whose rows carry the argument.
- `cap/p1/14-the-write-path-statement-by-statement.md` - the five stages and the
  per-stage figures this chapter builds on rather than repeats.

<!-- nav -->
*[&larr; 1.23 Divergence, and how a copy is repaired](23-divergence-and-how-a-copy-is-repaired.md) &middot; [up: Part 1](00-part.md) &middot; [1.25 Nine defects and 231 passing tests &rarr;](25-nine-defects-and-231-passing-tests.md)*
<!-- /nav -->
