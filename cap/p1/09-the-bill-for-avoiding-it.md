---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "09"
order: 109
title: "The bill for avoiding it"
permalink: /cap/1/09-the-bill-for-avoiding-it/
---

# 9. The bill for avoiding it

> Solve the business nature of the problem, or it comes back as a business
> problem. The invariant that was not enforced anywhere does not evaporate: it
> turns into a double booking, an oversell, a second account on one address, or
> a write that was acknowledged and is gone. This chapter names the five shapes
> the bill arrives in, and matches each one to the mechanism that refuses it.

## The bill always arrives

Chapter 08 priced the setting. This chapter prices its absence, which is the
harder number, because the price of a correct configuration is paid in
milliseconds by one team and the price of a missing one is paid in money by
another.

The structure of the argument, stated once: a rule the business can say out
loud is either enforced by something that cannot be bypassed, or it is not
enforced. There is no third state. If it is not enforced, then every write that
would have violated it goes through, and a write that goes through becomes a
row, and a row becomes a fact the business has to deal with. The fact is now a
customer in a seat that someone else also holds, or an item sold twice, or two
accounts that cannot be merged, or a payment the user received a receipt for
and the database has never heard of.

None of those are database problems. Every one of them is a business problem,
and it arrives with a department attached to it: support, finance, legal,
sometimes the regulator. That is claim 5 in its operational form, and it is why
the three preceding chapters insisted that the schema, the transaction and the
boundary are business objects before they are technical ones.

What follows is the catalogue. Five failures, with what the user sees, what the
data looks like afterward, and the mechanism that would have refused the write.

## Five shapes

| What the business sees | What the data shows | Who pays |
|---|---|---|
| **a double booking** - two customers hold one room, one seat, one slot | two rows, both valid, both committed, neither one wrong on its own | support first, then whoever is compensated; the cost is a refund plus a reputation item |
| **an oversell** - more units sold than exist | a quantity that went negative, or a count of orders exceeding a count of stock | fulfilment and finance; the cost is procurement, cancellation or an apology at scale |
| **a second account on one address** - the uniqueness that was supposed to be a uniqueness | two rows with the same key, both referenced by other rows, so neither can simply be deleted | the user, immediately; then whoever has to merge two histories by hand |
| **the acknowledged write that is gone** - a receipt was issued and there is no row | nothing. There is no error, no log line and no anomaly to query for; only a user holding evidence | the business, and it cannot even count how often this happened |
| **the operation that never returns** - a screen that hangs, a row nobody else can touch | a transaction left prepared, its rows locked, no decision recorded | every customer queued behind that row; the cost is an outage, charged as availability |

The fourth row is the one to dwell on, and the rest of this chapter keeps
returning to it. The first three are visible: somebody notices, there is a
ticket, the bad data can be found with a query, and the business can at least
measure the size of its problem. The fourth is invisible by construction - a
lost write leaves no trace of itself, so the only instrument that detects it is
a customer with a receipt. This is why claim 13 treats losing an acknowledged
write as **disqualifying rather than tunable**: it is the one failure whose
rate the business cannot measure, and an unmeasurable failure cannot be
budgeted for.

And the fifth is the reason chapter 04 insisted that availability is a service
level. A hang is a bill too. It is just that it is charged to a different
account.

<figure>
<img src="/cap/img/p1-09-five-shapes.svg" alt="the five failures as one plate">
<figcaption><b>Figure 1.09.1.</b>
The five failures as one plate: what the user sees, what the row looks like,
and which department receives the bill.
</figcaption>
</figure>

## Matched to the mechanism that refuses it

The same five, with what actually stops each one. Every mechanism named here is
examined in Part 1's second half; this table is the index.

| Failure | The mechanism that refuses it | Where |
|---|---|---|
| double booking | an exclusion constraint on the range, enforced at commit on the node holding the row; and, where the bookings are spread, agreement among the nodes that hold them | ch 07, ch 16 |
| oversell | the decision moved inside the write - `SET qty = qty - 1 WHERE qty >= 1` - plus a check constraint as the floor; the first commit wins and the second is refused | ch 08, ch 10 |
| second account on one address | a unique index, and a cluster write path that treats a member's refusal of an `INSERT` as a veto rather than as noise | ch 07, ch 14 |
| acknowledged write that is gone | a durable point of no return that is recorded before the acknowledgment leaves, and a decision that still goes out when the record cannot be written | ch 06, ch 14, ch 24 |
| operation that never returns | a bounded wait that ends in an error the application can retry, instead of a lock with no timeout | ch 04, ch 12 |

Read the right-hand column of that table as a claim about where correctness
lives: four of the five mechanisms are ordinary relational features, and the
cluster's job is not to invent them but to **avoid breaking them**. Chapter 10
is about exactly that, and it is why this chapter's evidence comes from a test
suite whose purpose was to break them on purpose.

*Example: `ex/p1/09-the-refusal/`.*

## The second account on one address

The mechanism is a unique index, which is the most boring guarantee in
relational databases and the one every engineer assumes is free. Chapter 07
has the evidence in full: in the published Jepsen record, **a duplicate insert
committed although every party member refused it**. The constraint worked
perfectly on every node. The refusals were correct, unanimous, and discarded.

The business consequence of that single defect is this chapter's point. Two
accounts on one e-mail address is not a row to delete. By the time anyone
notices, both rows are referenced - orders, permissions, consents, audit
entries - and the merge is a manual project whose cost scales with how long the
duplicate existed. A uniqueness failure is expensive not when it happens but
when it is discovered, and the gap between those two moments is where the bill
compounds.

The fix was three-part, and the shape of it is worth keeping: a member holding
the key refuses the insert as a conflict; the leader checks an `INSERT` the same
way it checks an `UPDATE`; and a transaction that lost every one of its
participants is vetoed rather than allowed to proceed on its own authority. All
three are about carrying a refusal to the decision - which is the sentence
chapter 07 ends on.

*Example: `ex/p1/09-duplicate-account/`.*

<figure>
<img src="/cap/img/p1-09-node-behind.svg" alt="the constraint evaluated correctly against a smaller world">
<figcaption><b>Figure 1.09.2.</b>
The constraint evaluated correctly against a smaller world: two nodes, one
missing the row that would have said no.
</figcaption>
</figure>

## The double booking

The shape: two parties both read that the slot is free, and both write. The
classic resolution in a single database is an exclusion constraint - overlapping
ranges for the same resource are rejected at commit - and it is exact, cheap and
local, provided the rows being compared live where the comparison happens.

In a cluster there is a second way to produce the same business event, and it
has nothing to do with the constraint: a node that is **behind** can write on
data it does not have. The published record has this as a severe finding - a node
back from a restart, or one that joined a term late, wrote and joined commits on
state it lacked, producing stale writes and read skew. Its constraint was
evaluated correctly against the rows it held. It simply did not hold the row
that would have said no.

Of the five shapes, this is the one to understand, because it breaks an
intuition that most engineers rely on: *the constraint is in the database,
therefore the constraint is enforced*. The constraint is enforced against the
data the evaluating node has. A node that is behind has a smaller world, and in
a smaller world the invariant is satisfied. The fix is the only one available -
a node that is behind is **refused** until it holds what the members hold - and
it is a refusal, not a repair, which is the pattern of almost every fix in this
chapter.

*Example: `ex/p1/09-double-booking/`.*

## The oversell

The shape: a shared quantity, decremented by many parties, where the sum of what
was sold must not exceed what exists. The counter of chapter 03, with inventory
attached to it.

The failure class has a name in the literature - a **lost update**: two
transactions read the same value, both compute from it, and the second
overwrites the first's result, so one decrement vanishes and one unit is sold
twice. The near-side rewrite of chapter 08 is the whole defence - move the
decision inside the write, let the node holding the row decide against the row,
and the first commit wins while the second is refused.

The published record is blunt about what this looked like before the work: on
the pre-fix build **every run was invalid**, with lost updates among the named
anomalies, alongside incompatible list orders, divergence, a cluster left
without a leader, and sessions holding locks for good. The target the suite was
held to afterwards is the precise statement of what an oversell is not allowed
to be: Elle's `cursor-stability`, which permits a stale read and permits nothing
else - **no lost, duplicated or diverging write**. Stale reads are allowed on
purpose, because chapter 08's rule says they are harmless until they enter a
decision; lost writes are not allowed at all, because an oversell is exactly a
lost write with a price tag.

*Example: `ex/p1/09-oversell/`.*

## The acknowledged write that is gone

This is the failure with no symptom, and the evidence for it is the most
instructive measurement in Part 1.

In the replication cost profile, at the cheap setting, **298 of 300 applies
logged zero rows affected and were accepted as success.** The nodes never
converged. The write was acknowledged to the client. On the originating node it
was there. On the other copies it was not, and nothing anywhere reported a
problem, because a statement that affects zero rows is not an error - it is a
statement that affected zero rows.

Three details make this the chapter's centrepiece.

**It was not a logic error.** The generated statement chain was perfectly
sequential: each apply's predicate matched the previous apply's new value
exactly, a clean chain of successive values. Read on paper, the code was right.

**With a two-second gap between transactions, the same path applied 100%
correctly,** verified step by step on all three nodes. The defect was invisible
at human speed and certain under load. Any test a developer runs by hand passes.
Any demo passes. It fails in production, on the day traffic arrives, which is
the day the business has the most to lose.

**The cause was ordering, and the fix cost nothing.** Every database command had
been dispatched concurrently, so applies had no order among themselves: apply
N+1 read the row before apply N committed, its optimistic predicate matched
nothing, and the zero-row result was swallowed. Giving applies a single ordered
consumer - awaited in sequence, while unrelated traffic stays concurrent - took
the zero-row applies from 298 of 300 to **0 of 300**, turned DIVERGED into
CONVERGED, and made the system *slightly faster*: 8.71 ms and 115 tps became
8.29 ms and 121 tps, because the ordering sits on the asynchronous apply path
rather than on the originating transaction's critical path.

And then it held under concurrency, which is where it had never held before:

| Configuration | 4 clients | 8 clients |
|---|---|---|
| `nodes=0` | 110.8 tps, CONVERGED | 93.3 tps, CONVERGED |
| `nodes=half` | 41.1 tps, CONVERGED | 42.7 tps, CONVERGED |

all with zero failed transactions. The invariant here is not a business rule but
the cluster's own promise - that a copy is a copy - and the bill for breaking it
would have been the invisible one: receipts without rows, at a rate nobody could
have measured.

There is a related failure with the same business face and a different
mechanism, from the fault-injection record: a node back from a pause opened a
term's log twice and kept the second, so a write's record went to the first log,
its commit found no record, and the final commit was never sent. Every member
held the transaction prepared, its rows locked indefinitely, the copies
different. One defect produced the invisible failure and the hanging failure at
the same time, which is a fair summary of why the point of no return has to be a
mechanism rather than an assumption.

*Example: `ex/p1/09-zero-row-apply/`.*

<figure>
<img src="/cap/img/p1-09-zero-row.svg" alt="the ordering defect">
<figcaption><b>Figure 1.09.3.</b>
The ordering defect: apply N+1 reading before apply N commits, its predicate
matching nothing, and the success returned anyway - with the 298-of-300 and
0-of-300 counts beside it.
</figcaption>
</figure>

## The operation that never returns

The fifth shape is the one engineers under-price, because no data is wrong.
Chapter 04's argument applies directly: the business does not experience this as
a consistency failure, it experiences it as an outage, and it charges it to
availability.

Two patterns from the published record, both severe. **Row locks held for good**:
a deadlock across two nodes, and sessions belonging to a transaction whose
origin had already decided but whose rollback never arrived - so the row stayed
locked with nobody left to unlock it. The fix is two refusals: a party session
that blocks a local writer yields, and a session whose origin has already
decided is ended. **A pull waiting for good**: the same disease in the catch-up
path, where the thing that should have been repairing a copy waited instead.

And the honest version of the same lesson, from a warning-class finding: a
leader that was behind on a table refused a write with an answer whose own
origin then waited inside the very statement holding the row the catch-up needed
to write. The client hung. The table stayed behind. The fix did not make the
write succeed - it made the client's transaction end with `40001`, a
serialization failure the application can retry, and let the catch-up land.

That is the pattern worth taking from this chapter. **The correct outcome of a
failure is an error.** Not a wrong answer, which is the first three shapes, and
not a wait with no end, which is this one. Claim 12 states it as a design
principle - a refusal with a message is a correct outcome - and the fix log
states it as engineering practice: again and again, the change is from silence
or a hang to a SQLSTATE the caller can act on.

## The ledger

What did these failures cost the business?

Nothing. Every one of them was produced in a harness built to produce them -
five nodes, two workloads, network partitions, processes killed and paused,
packets delayed and dropped - and the ledger is **51 findings, every one fixed
and retested, none critical**: 24 severe, 21 warning, 6 low. That ledger is the
chapter's actual argument about the bill. The bill was not avoided by being
lucky; it was paid in test rig time, at the cheapest rate available.

Two things in that ledger deserve to be read precisely, because they bound the
claim.

**The severe class is bounded.** The project's own definition: one row whose
copies differ, where a committed write is lost or invisible, or the row is
locked; or one node's copy left behind while the cluster runs on - *the damage
stays in that row or that node*. That is a real guarantee and a modest one. It
says these failures do not spread. It does not say they are harmless: the second
account on one address was a severe finding, and chapter 07 described what
merging two histories by hand costs.

**The warning class is availability, not wrongness.** No leader, a node stalled,
writes refused and retried - with no data difference. Which means the published
ledger is mostly a ledger of the fifth shape and the first four's near misses,
and that is what a working system's defect profile should look like.

After the fixes, the suite's passing record is 16 runs across six case
definitions - the two workloads against partition, kill and pause at 60 and 300
seconds, and against packet faults - with nothing stuck, a leader on every node,
and every node's copy equal at the end.

<figure>
<img src="/cap/img/p1-09-ledger.svg" alt="the 51 findings by severity, with the project's own definition of each class as the caption">
<figcaption><b>Figure 1.09.4.</b>
The 51 findings by severity, with the project's own definition of each class
as the caption, and the 16 passing runs beneath.
</figcaption>
</figure>

## Who tells you

A failure that is refused announces itself: the caller gets a SQLSTATE. A failure
that is *not* refused announces nothing, which is why the fourth shape has no
symptom. So the operator-facing question is narrower than it looks: alerting can
tell you about conditions the system noticed, and the fourth shape is defined by
not being noticed.

What exists today is a single sink inside the cluster. Every component that
detects a condition hands it to one call, which logs it first and persists it
second, into a node-local table that is deliberately not replicated - because the
replication layer may be the thing that is unhealthy. It holds a repeat back for
five minutes, so a flapping condition files once rather than continuously, and it
never fails its caller: filing an alert cannot be allowed to break the operation
that filed it. The newest unresolved conditions are readable over SQL, which
means the monitoring interface is the same interface as everything else in this
book.

What does not exist, stated as plainly as the design states it: **delivery.**
Nothing leaves the node today - no webhook, no mail, no chat message. A design
exists for routing, grouping, repeat and resolution, and it is a design. Two
gaps in it are worth naming because they shape what an operator can rely on now:
a node that is simply **down files no alert at all**, since the sink is on the
node that would have filed it, and a peer's conditions are not visible from
other nodes. The design's answer to the hardest case is the honest one - a
cluster that is entirely down cannot report its own state, so something outside
has to look in, by resolving the nodes and asking each one over SQL, which also
proves that SQL still works.

That is the state of it: the floor is built and the delivery is drawn. A reader
deciding whether to run this should know which half is which.

## Where the argument fails

**None of these failures are unique to clusters.** The double booking, the
oversell and the duplicate account all happen on a single PostgreSQL instance,
to applications that moved enforcement into application code. Chapter 07's
check-then-act window produces all three without any distributed system
involved. This chapter is not an argument that clustering causes these failures;
it is an argument about what enforcement has to survive when a system has more
than one machine.

**The bill for a single node is a different bill.** One instance never has a
node behind, never has a copy that diverges, and never loses an apply - and it
also stops entirely when its disk does, and loses whatever was not replicated
when it does. The five shapes catalogued here are the cluster's failure modes;
the single node's failure mode is one shape, total, and chapter 11 is where that
trade is examined rather than assumed.

**This is a test ledger, not an incident report.** Every failure described here
was produced deliberately, under faults chosen to be harsher than production,
and found before release. No field incident data is published in this book, and
none should be inferred from these pages. The business costs attached to each
shape in the first table are the author's account of what such events cost
organisations generally - they are reasoning about consequences, not measured
losses from this system, which has not produced them.

**And the mechanisms that refuse these failures have a price.** It is the one
chapter 08 measured: 16.134 ms a write and a throughput curve that does not rise
with load, where cross-node agreement is required. A chapter that lists bills
owes the reader the reminder that the alternative is also a bill - just a
smaller, predictable one, charged in milliseconds to the team that can see it.

## What follows

That closes the argument half of Part 1. Nine chapters have said what the
problem is: the theorem and its misreading, the workload as it actually is,
consistency and availability defined from the observer's side, the boundary the
business already drew, transactions and the schema as business objects, the rule
about where eventual stops, and now the price of ignoring all of it.

Chapter 10 is the pivot - *not in the application* - which takes the obvious
objection to everything above. If the database must enforce these rules, and the
rules are business rules, why not solve it in the layer that knows the business
best? The answer is claim 7 and claim 8 together: do not hardcode the algorithm
into the application, and do not compromise the database to get it. After that,
the mechanism: chapter 11 begins the second half with a node that is a
PostgreSQL you already have.

## Examples

Two are **simulated** - programs with no database in them, run, with their
real output in the directories. Three are **illustrative**. This chapter is
about the bill, so where an earlier chapter already shows a mechanism, the
example here costs it instead. `ex/README.md` defines the classes.

- `ex/p1/09-double-booking/` - a booking table that has run for a year
  without the constraint, and the question of what is owed. The rule written as
  the report it should never have had to be, then the bill: clashing pairs,
  rooms affected, a refund floor, the revenue at risk if every affected customer
  asks, and the total time sold twice. Then the part that surprises people -
  `confirmed_at` gives an order and it settles nothing, because the later
  booking is as paid as the earlier one. Then the rule still cannot be declared.
- `ex/p1/09-oversell/` - **simulated.** Not whether, but how much. A hundred
  units, four hundred buyers, three forms, six concurrency levels.
  Read-decide-write oversells by 0 at one client and by the whole stock at
  eight - the row every manual test produces is the correct one. The alarming
  column is `qty left`: 49, after four hundred units were sold from a hundred,
  because a late buyer wrote an absolute value over a row others had driven to
  zero. It does not only lose decrements, it resurrects stock. And the check
  constraint changes the failure without touching the race: zero errors at every
  concurrency, because every value written to it is a legal absolute quantity.
- `ex/p1/09-duplicate-account/` - the merge nobody wants to write, itemised
  as seven decisions, three of which the data cannot answer: which name is
  right, what happens to two active subscriptions, and which permissions
  survive - where union grants admin nobody chose and intersection removes
  access in use. The mechanical part is four statements, two of which turn out
  to need a decision rather than a repoint. Afterwards the foreign keys are all
  valid, the database is consistent, and the customer record is wrong.
- `ex/p1/09-zero-row-apply/` - **simulated.** 297 of 300 applies matched
  nothing, against the session's measured 298 of 300, from a program that knows
  nothing about the system. Fourteen rows, the same 300 statements in every one,
  and the `errors` column zero throughout. Its one addition to the chapter is
  the threshold: the defect vanishes exactly where the interval between applies
  exceeds the work one apply does, so two seconds against an 8.71 ms
  transaction is three orders of magnitude past it - which is why no hand-run
  test could find it.
- `ex/p1/09-the-refusal/` - the catalogue of six refusals with what raises
  each, whether a retry is right, and which need the cluster. Two of the six are
  retryable, and that split is the whole of the client contract. Then a real
  `40001` produced on one machine by two serializable sessions claiming the
  first free seat. The file does not implement the retry and says why: a retry
  must re-run the read as well as the write, so it belongs in the caller.

## Sources

- `yt-cluster-lite/tests/jepsen/findings.md` and the project's published findings
  page - the severity ledger and its definitions, the before-and-after
  statement, the checker target, and findings 1, 2, 5 and 13 with their fixes.
  Published by the project, already fixed and retested.
- `yt-cluster-lite/tests/cluster-test1.md` - the replication cost profile: the
  zero-row apply, the 298 of 300 count, the sequential statement chain, the
  two-second-gap check on three nodes, the ordered-apply fix and its throughput
  effect, and the convergence results at 4 and 8 clients.
- `yt-cluster-lite/tests/cluster-test3.md` - the prices quoted from chapter 08, for
  the reminder that refusing these failures is itself a bill.
- `alerts.md` - the alert sink as it exists and the delivery design as it is
  drawn. Cited at mechanism level: what is built, what is not, and which gaps the
  design itself records.
- PostgreSQL documentation, *Constraints* - the exclusion constraint and the
  unique index, which are the first three shapes' refusals.

<!-- nav -->
*[&larr; 1.08 Where eventual consistency stops being fine](08-where-eventual-consistency-stops-being-fine.md) &middot; [up: Part 1](00-part.md) &middot; [1.10 Not in the application &rarr;](10-not-in-the-application.md)*
<!-- /nav -->
