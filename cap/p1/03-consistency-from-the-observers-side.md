---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "03"
order: 103
title: "Consistency, from the observer's side"
permalink: /cap/1/03-consistency-from-the-observers-side/
---

# 03. Consistency, from the observer's side

> Ask what consistency protects and the answer is not "the number I just read".
> A stale read costs an observer nothing they can detect; a discarded commit
> costs them something they cannot recover. So the line this book draws is:
> eventual on read is acceptable right up to the point where it lets one writer
> throw away another's committed change. From that single rule three things
> follow, and they are the subject of this chapter. The arbiter of a conflict is
> the first commit, never a clock. The promise is the constraint checked at
> commit, never the value on the screen. And agreement is needed only among the
> nodes inside the transaction's own boundary - which, in the schema Chapter 02
> measured, is two.

## Why the observer is the right vantage point

An objection to everything that follows: why privilege what a user happens to be
able to detect? A database does not exist to satisfy anybody's perceptions.

Because of where production transactions end up. In a transactional system
nearly every write and nearly every read terminates on somebody's screen - a
form submitted, a list refreshed, a confirmation rendered, a figure read off a
page by a person who is about to decide something with it. The chain from
statement to pixel is short and there is a human standing at the end of it,
waiting. That is what production means in the workloads this system was built to
replace.

The traffic that does not end on a screen is analytical, and it has the opposite
profile: it tolerates delay absolutely. A report that aggregates yesterday, a
model trained on last week, a dashboard that refreshes every five minutes, a
reconciliation that runs at 02:00 - none of these is harmed by a stale read,
because each is already reading the past on purpose. Asking what consistency
guarantee an analytical read needs is close to a category error; the answer does
not change the design.

So the workload splits in two and both halves point the same way. Where there is
an observer, the observer's rules are the right rules, because they are the only
consequences anyone will ever experience. Where there is no observer, the
latency budget is loose enough that the consistency choice stops mattering -
which is why Chapter 28 sends that traffic to engines reading stabilised data,
where it never contends with the write path at all.

There is very little in between. A definition built on what an observer can
detect therefore covers production, and the case it does not cover does not need
covering.

## What an observer can actually detect

Start with what a user of a system can and cannot notice, because every
definition of consistency that gets argued about in architecture reviews is
really a claim about this and is almost never stated as one.

A reader cannot detect staleness. If a value was updated 40 milliseconds ago on
another machine and you are served the older one, there is nothing in the
response that distinguishes it from the current one. You would need a second
channel - another session, a colleague on the phone, a notification - to know
that what you are looking at is behind. Absent that channel, a stale read is
indistinguishable from a fresh read, and an undetectable difference is not a
correctness problem. It is a latency problem wearing correctness clothing.

A writer can detect two things, and both of them matter enormously.

The first is a **refusal**: the system told me no. That is visible, legible and
- this is the part architects routinely get wrong - often correct. A refusal is
information. It can be shown, explained, retried, escalated.

The second is a **silent loss**: the system told me yes, and later the change is
not there. Nothing about this is legible. There is no message, no error, no
retry prompt. The user believes a thing happened because the system said so, and
the system is now in a state where it did not. Everything downstream - a
receipt, a shipment, an entitlement, somebody's trust - was built on an
acknowledgement that turned out to be a lie.

That asymmetry is the whole of it. Staleness on read is invisible and cheap.
Refusal on write is visible and acceptable. Silent loss of an acknowledged write
is invisible and unacceptable, and no latency figure buys it back.

So the rule:

> **Eventual consistency on read is fine. It stops being fine at the exact point
> where it permits one writer to discard another writer's committed change.**

Everything else in this chapter is a consequence of taking that sentence
seriously, and the rest of Part 1 is the mechanism that makes it true.

<figure>
<img src="/cap/img/p1-03-observer.svg" alt="what a user can detect">
<figcaption><b>Figure 1.03.1.</b>
What a user can detect: stale read (invisible), refusal (visible, acceptable),
silent loss of an acknowledged write (invisible, unacceptable). Three panels,
one axis.
</figcaption>
</figure>

## The promise is the constraint, not the number on the screen

If a read cannot be trusted to be current, what is a displayed value for?

It is an **observation**, and it should be treated as one. The balance on the
screen, the seat count, the stock level, the remaining licence seats: each is a
statement about what was true at some node at some moment, and each is already
out of date by the time it reaches a human eye - on a single-node PostgreSQL
too, because the time between `SELECT` and the user's decision is far longer
than any replication lag the cluster will ever introduce. A number shown to a
user has never been a promise. Distributing the database does not weaken that
promise; it makes visible a looseness that was always there.

The promise is somewhere else. It is the **constraint, evaluated at commit**.
`CHECK (balance >= 0)` is a promise. A unique index is a promise. A foreign key
is a promise. An exclusion constraint on a time range is a promise. These are
the statements the database will enforce or refuse, and they are enforced at the
moment of the write, against the state as of that moment, not against whatever
was rendered in a browser some seconds earlier.

That relocation has a practical consequence for the people building on top, and
it is the most common design error this book argues against: **do not write
application logic that treats a read as authorisation for a write.** Not

```sql
-- read, decide, then write: the decision is already stale
SELECT balance FROM account WHERE id = $1;      -- 100
-- application: 100 >= 70, so this is allowed
UPDATE account SET balance = balance - 70 WHERE id = $1;
```

but

```sql
-- let the constraint decide, at the only moment it can be decided
UPDATE account SET balance = balance - 70
 WHERE id = $1 AND balance >= 70;
-- 0 rows updated means: refused, and tell the user why
```

The second form is correct on one machine and correct on a cluster, and it is
correct for the same reason in both cases: the condition is evaluated where and
when the write happens. The first form is a race on one machine and a race on a
cluster; the cluster did not introduce the bug, it only widened the window
enough that the bug started showing up in production. Chapter 07 is about this
at the level of schema, and Chapter 09 is about what it costs when it is left in
place.

*Example: `ex/p1/03-read-then-write/`.*

## Clocks are the wrong arbiter

Now the question that decides everything else: when two writes conflict, which
one wins?

The intuitive answer is "the earlier one", and the intuitive implementation is a
timestamp. Last-write-wins is the default conflict resolution in a long list of
distributed stores, and it is attractive because it needs no coordination at all:
each node stamps the write, the larger stamp survives, convergence is guaranteed.

It is also the surest way to build the one failure mode this chapter forbids.

Two problems, and the second is worse than the first.

The practical problem is that the clocks are not the same clock. Machine clocks
drift, NTP corrects in steps that can move time backwards, virtualised clocks
stall, and the skew between two nodes is a number you can bound only by
measuring it continuously and then not trusting the bound. Google's Spanner
treats this seriously enough to build the uncertainty into its API - TrueTime
returns an interval rather than an instant - and pays for it with GPS receivers
and atomic clocks in every datacentre. That is the engineering cost of making a
clock trustworthy enough to order transactions with. It is not available on
hardware you own in a rack, and this book's whole premise is hardware you own in
a rack.

The fundamental problem is that even a perfect clock answers the wrong question.
A timestamp records when a node *began* something, or when it *decided* to stamp
it. Correctness depends on which write was *committed* first - which is a fact
about the system's agreed history, not about anybody's wall clock. Two writes
can be stamped a microsecond apart and be committed in the other order, and the
timestamp will then authorise discarding the one that actually won. The user who
was told "yes" loses their change, with no message, because a quartz oscillator
somewhere was running slightly fast.

Last-write-wins is therefore not a conflict resolution strategy. It is a
procedure for choosing which acknowledged write to throw away, with the choice
delegated to hardware that has no idea what a transaction is.

*Example: `ex/p1/03-lww-loss/`.*

## First committed wins

The arbiter this book uses is **commit order**: of two conflicting writes, the
one that committed first wins, and the second is refused rather than overwritten.

This is a much better foundation than a timestamp for three reasons.

It is **observable**. A commit is an event the system performs, not a reading it
takes. There is no uncertainty interval, no skew, no need for a correction
daemon. The question "did this commit, and did it commit before that one" has an
answer inside the system.

It is **agreed**. The ordering is established by the cluster's own arbitration -
the coordinator assigns, and the write path consults it - rather than inferred
independently by each node from a local reading. Chapter 12 is about the
coordinator and the important fact that it arbitrates without sitting on the
write path; Chapter 14 is where the arbitration shows up as a measured stage.

It is **cheap**, and this is the part that matters for the rest of the chapter.
Deciding who was first is not the expensive part of a distributed commit. In the
three-node measurements of Chapter 02, the `checkin` stage - where the write
announces itself and takes its place in the order - costs **0.12 ms** when the
arbitrating leader is the node originating the write, and **2.50 ms** when it is
a node away. The fan-out that waits for other copies to have the data costs
**2.95 ms** at `nodes=half` and **0.00 ms** at `nodes=0`.

Read those two numbers against each other, because the gap between them is the
argument of this chapter in microseconds:

| What you are paying for | Cost per write statement |
|---|---|
| deciding the order - who committed first | 0.12 ms local leader, 2.50 ms remote |
| waiting for other copies to hold the data | 0.00 ms at `nodes=0`, 2.95 ms at `nodes=half` |

Ordering is nearly free. Agreement about durability is what costs milliseconds.
They are separable, they are configured separately, and conflating them is why
"strong consistency" acquired its reputation for being slow. You can have an
arbiter without putting the whole cluster into a two-phase commit.

The shipped configuration that embodies exactly this is `nodes=0`, and the test
report describes it in terms worth quoting in full rather than paraphrasing: it
is **eventual on reads and strong on writes** - a peer serving stale reads still
blocks before writing those rows, whereas a PostgreSQL standby cannot accept a
write at all. The honest framing the report insists on is three writable nodes
at 388 tps against one writable node at 227 tps.

That sentence and the rule stated at the top of this chapter are the same
statement, once in English and once in a configuration table. Reads may lag.
Writes may not be lost, and a write that would discard somebody's committed
change is blocked before it happens.

## Alice, Bob, and one counter

Make it concrete, because the abstract version has been argued about for twenty
years and the concrete version takes a paragraph.

Alice and Bob draw on the same counter - a shared balance, a pool of 100 units.
Each wants to deduct 70. They are on different nodes, in different offices, and
they have no way to coordinate: nothing connects them except this system. Each
loads a page; each is shown 100; each presses the button.

What the naive reading of CAP says is supposed to happen here is that the system
must either serialise them globally - make both of them wait on a cluster-wide
agreement before either can be told anything - or risk the balance going to
minus 40.

Neither is what should happen.

Alice and Bob **cannot** know who was first. There is no communication channel
between them, so the ordering of their intentions is not a fact that exists
anywhere. Demanding that the interface show each of them a figure that accounts
for the other's not-yet-made decision is demanding something the physical
situation does not contain. Showing both of them 100 is not a bug. It is an
accurate report of the state before either acted.

What has to be true is narrower, and it is achievable:

1. Exactly one of the two deductions succeeds.
2. The other is **refused**, with a message that says why - not silently
   dropped, not applied and reversed later, not left to a reconciliation job.
3. The counter never goes below zero, at any point, as observed by anybody.
4. Neither user is told "yes" and then found to have been told wrong.

And that is all. The loser does not get a corrupted balance, they get a
sentence: *the balance changed while you were deciding; 30 remains; here is what
you can do.* This is a normal outcome, not an error condition, and an interface
that treats it as an exception - a red box, a stack trace, a retry button with no
explanation - is making a correct system feel broken.

Note what did *not* have to happen. Alice did not have to wait for Bob. Neither
of them waited on a cluster-wide quorum before being shown a page. The system
did not need a global clock to decide between them, and it did not need all of
its nodes in the commit path. It needed the two nodes that hold this counter's
boundary to agree on which deduction landed first, and it needed the constraint
evaluated at that moment rather than at render time.

The generalisation is the point the author's note ends on, and it is worth
stating flatly: **this is not about money, and not about two parties.** The same
shape covers the last seat on a flight, the last unit in stock, a username being
claimed, a licence seat being taken, a time slot being booked, a rate limit being
spent, a promotional code with a hundred uses. Any number of parties, any
cardinality of resource. In every case the correct architecture is the same:
show the observation, enforce the constraint at commit, and make the refusal a
first-class part of the interface rather than an exception crawling out of a
stack trace.

*Example: `ex/p1/03-alice-bob/`.*

<figure>
<img src="/cap/img/p1-03-alice-bob.svg" alt="the sequence">
<figcaption><b>Figure 1.03.2.</b>
The sequence: both reads return 100, both writes arrive, one commits, one is
refused with a message, the counter never negative. No clock anywhere in the
diagram.
</figcaption>
</figure>

## First commit wins is only half the mechanism

The rule as stated so far - first commit wins, the second is refused - settles
who gets the resource. It does not settle the thing the second user experiences,
and in production that is the half that generates the support ticket.

So state the whole rule: **of two conflicting writes the first commit wins, and
the second must be properly told.** Not refused and logged. Not refused and
counted in a metric. Told, in a way that reaches the person who was about to act
on the old state.

What makes a notification proper is a question with an engineering answer:

1. **It arrives in the same interaction.** The user is still on the page, still
   holding the intention. A refusal that surfaces in an e-mail an hour later, or
   in a nightly reconciliation report, has been converted into a different and
   much worse problem.
2. **It carries the new state, not just the failure.** *30 remains* is
   actionable. *Conflict detected* is not. The system knows the value that made
   the constraint fail; withholding it makes the user guess.
3. **It says which decision is now open.** Deduct 30 instead, join a waiting
   list, pick another seat, abandon. A refusal with no next step is a dead end
   with a button on it.
4. **It is not an error.** The write was correctly refused by a constraint that
   was doing its job. Rendering that as a stack trace, a 500, or a red box
   teaches the user that the system is unreliable when in fact it just prevented
   a loss.

### Not every refusal needs a human

Here is the distinction that makes this implementable rather than a slogan,
and it is the one that connects this chapter to Chapter 04's automatic retry.
Two refusals look the same to the write path and are completely different to the
user:

| The refusal means | Who should see it | Why |
|---|---|---|
| the write is a **duplicate or a transient collision** - same intention, rejected because it arrived twice or lost a race it can simply re-run | nobody; the client retries, bounded, and the user sees one extra wait | the user's decision is still valid, so re-asking them is noise |
| the **premise of the decision changed** - the balance moved, the seat went, the code was spent, the price changed | the user, in this interaction | the decision was made against a state that no longer exists, and only they can make the new one |

The first class is why Chapter 04 can claim that one extra wait beats an error
with a button on it. The second class is why that claim has a floor: a retry
that silently succeeds against a changed premise is worse than the error, because
it commits the user to something they did not choose.

Getting the routing wrong in either direction is a defect. Escalating a
duplicate to the user produces an interface that cries wolf. Retrying a changed
premise produces a system that acts on the user's behalf without asking - and
that is the failure mode that the whole of this chapter's definition of
consistency exists to prevent, arrived at from the other end.

### Where the discrepancy outlives the interaction

Some conflicts cannot be resolved while the user waits, and honesty requires
saying so rather than pretending the four points above cover everything. A
cross-boundary discrepancy found by the reconciliation of Chapter 23, a divergent
copy, a row the repair path refuses to guess at: these are detected after the
fact, and there is no page still open to render them on.

The rule for those is different and narrower: the row is **blocked rather than
guessed**, the discrepancy is raised as an operator-visible alert rather than
resolved silently, and the user-facing path refuses the write it cannot honour
rather than serving a value it is not sure of. Chapter 23 is where that machinery
is described. What matters here is that it is the exception - the fallback for
the cases the boundary did not cover - and not the design. A system whose normal
mode of operation is after-the-fact reconciliation has given up on the
definition this chapter started from.

<figure>
<img src="/cap/img/p1-03-refusal-routing.svg" alt="the two refusal classes as a single decision">
<figcaption><b>Figure 1.03.3.</b>
The two refusal classes as a single decision: one write arrives, the
constraint refuses, and the branch is *duplicate or transient* to a bounded
client retry against *premise changed* to the user, with what each path
renders beneath it.
</figcaption>
</figure>

## How many nodes have to agree

Here is where the author's definition departs sharply from the way distributed
consistency is usually sold, and the departure is the reason this book exists.

If the arbiter is commit order, and the promise is a constraint at commit, then
the set of machines that must agree on a given transaction is the set of machines
that could hold a **conflicting** write. Not the cluster. Not a majority of the
cluster on principle. The machines inside this transaction's own boundary.

For a pre-partitioned schema - the subject of Chapter 02, and of Chapter 05's
procedure for finding the boundary - that set is small, and usually it is two.
Two is the number because two is what high availability requires: a second copy
that can serve and accept writes when the first is gone. Alice's row and Bob's
row, if they belong to different users, never enter the same set at all; they
cannot conflict, so there is nothing for them to agree about, and a protocol that
makes them wait on each other is charging for a collision that was impossible.

Stated as the author states it: **very few tables need more than two nodes in a
two-phase commit for high availability's sake.** The common case is two. And
`nodes=half` - a majority of the cluster, every write - exists not because most
tables need it but because a few do, and those few should be able to have it
without the other four hundred paying 18.257 ms per write for a guarantee they
never asked for.

### Where two-phase commit is required, and where it is not

The rule in one sentence, because implementations need one: **a two-phase commit
is required when a single user-visible decision spans data on more than one node
*and* a constraint has to hold across them. Otherwise it is not needed, and
paying for it is a mistake rather than a precaution.**

Worked through the cases a real schema actually contains:

| What is being written | Agreement required | Why |
|---|---|---|
| two writes that can touch the same row, or the same boundary | the boundary's nodes - ordinarily two | these are the only machines where a conflict can exist |
| writes to different entities - different users, tenants, accounts | **none between them** | they cannot conflict, so there is nothing to arbitrate and a protocol that makes them wait is charging for an impossible collision |
| one decision that must land in two different boundaries at once - the classic transfer | 2PC across both boundaries, and this is the case the mechanism exists for | the constraint spans them, so neither half may commit alone |
| a dictionary, catalogue or policy table every node reads | half the cluster or more | correctness here is "everyone sees the same version", and the write is monthly, so the price is affordable |
| a row that must exist in named zones for residency or HA | the nodes of those zones | placement is itself the constraint - Chapter 20 |
| append-only telemetry with no cross-row constraint | none | there is no invariant to break, which is why this class is configured asynchronous |
| an analytical read, however long it runs | none | it reads stabilised data and takes no part in the write path - Chapter 28 |

Two rows in that table are the whole argument. The transfer across boundaries is
real, 2PC is the right answer to it, and Chapter 24 is where it is built and
where the family of defects that live in prepared transactions is catalogued. The
row above it - writes to different entities - is the one that describes most
statements in most schemas, and its answer is *none*.

The cost of getting this wrong is in Chapter 02's table and bears repeating here
because it is the price of a definition, not of an implementation:

| Configuration | Write latency | Throughput | tps/TFLOP | What it buys |
|---|---|---|---|---|
| `nodes=0` | 2.577 ms | 388.0 tps | 1,783 | three writable nodes; eventual on read, strong on write |
| PostgreSQL synchronous replication, 2 standbys | 4.410 ms | 226.8 tps | 1,042 | one writable node, two that cannot accept a write |
| `nodes=half` | 18.257 ms | 54.8 tps | 252 | a majority confirms every write, conflict or not |

Three-node lab, one client, write-only, 0.75 ms RTT, 2026-09-14 - conditions in
full in Chapter 02 and in the source report. The seven-fold spread between the
first and last rows is what a single global consistency decision costs when it is
applied to tables that did not need it.

<figure>
<img src="/cap/img/p1-03-two-costs.svg" alt="the separation at the heart of the chapter">
<figcaption><b>Figure 1.03.4.</b>
The separation at the heart of the chapter: ordering at 0.12 / 2.50 ms against
durability agreement at 0.00 / 2.95 ms, drawn as two independent dials rather
than one slider.
</figcaption>
</figure>

## The dictionary is the other case

The author's note names the exception precisely, and it is worth a section
because it is the shape that justifies the expensive setting existing at all.

Some tables are read by everything and written almost never: currency codes,
tax rates, feature definitions, country lists, permission templates, routing
tables, the units of measure. Call them dictionaries. They have three properties
that together invert the usual calculation.

They are read from everywhere, so a stale copy is consulted by every part of the
system at once rather than by one user looking at one screen. They have no
entity boundary - a currency code does not belong to a customer - so there is no
partition that makes the writes disjoint. And they are written perhaps weekly,
perhaps when a regulator publishes something, perhaps twice a year.

So the dictionary should be configured the expensive way: **half the cluster or
more, confirmed on every write**. If that write costs 18 ms, nobody will ever
notice, because the write happens on a Tuesday afternoon in a change window and
the reads that follow it for the next six months are all local and all correct.
This is the table that pays for strong consistency and gets it almost free,
precisely because it is written almost never.

And it is the mirror image of the ledger. The ledger is written constantly within
a boundary and needs two nodes to agree. The dictionary is written almost never
across all boundaries and needs half the cluster to agree. One cluster, one
schema, two settings - and a single product-wide consistency decision gets both
of them wrong, which is the argument of Chapter 16 and the procedure of Chapter
17.

*Example: `ex/p1/03-dictionary/`.*

<figure>
<img src="/cap/img/p1-03-boundary-quorum.svg" alt="a six-node cluster with three transactions in flight">
<figcaption><b>Figure 1.03.5.</b>
A six-node cluster with three transactions in flight: two inside disjoint
entity boundaries needing two nodes each, one dictionary write needing four.
The nodes not involved in each are drawn unshaded, which is the whole point.
</figcaption>
</figure>

## Where this leaves the textbook definition

An honest accounting, because this chapter has been using a word that already
has a formal meaning and it would be dishonest to leave the two sharing it
silently.

CAP's C is **linearizability**, in the sense Herlihy and Wing gave it in 1990:
every operation appears to take effect at a single instant between its
invocation and its response, and every observer sees the same order. That is a
strong and useful property, and it is what Gilbert and Lynch proved cannot
coexist with total availability under partition. Chapter 01 states that proof
and does not dispute it.

What this chapter has defined is **not** linearizability, and saying so plainly
is better than blurring it:

| | CAP's C | This book's C |
|---|---|---|
| Reads | every read sees the latest committed write | a read may be stale, and the staleness is bounded and declared |
| Writes | ordered in one global sequence all observers share | ordered within each transaction's boundary, first commit wins |
| Conflicts | cannot arise - the order is total | arise, and are refused rather than resolved by overwriting |
| Lost updates | impossible | impossible |
| Scope | the whole system, one setting | per table, declared, changeable while running |

The two agree on the row that matters most and differ on the one applications
rarely need. Kleppmann's 2015 critique of CAP makes a neighbouring argument from
a different direction - that CAP's availability is the wrong variable and
delay-sensitivity a better one - and the two critiques are compatible: his says
the A is miscast, this chapter says the C is over-specified for what
applications actually require.

What this book's C is **not** is "eventual consistency". Eventual consistency, as
usually implemented, means convergence by last-write-wins, and last-write-wins
is the mechanism this chapter spent a section rejecting. A system that converges
by discarding one of two acknowledged writes satisfies "eventual consistency" and
violates the only rule stated at the top of this chapter. The two are not points
on the same axis.

The name for what is being described, if a name is wanted: **eventual on read,
arbitrated on write, enforced at the constraint.** It is weaker than CAP's C by
exactly the amount an observer cannot detect, and stronger than eventual
consistency by exactly the amount that matters.

## Examples

One of the four ran; the other three need a database or a lab that the
authoring machine did not have, and carry no output. `ex/README.md` defines
the classes.

- `ex/p1/03-read-then-write/` - **illustrative**, one plain PostgreSQL and two
  sessions: the two forms from §The promise is the constraint, stepped by hand
  through the interleaving that matters. Form A leaves the balance at −40 with no
  error raised anywhere; form B refuses with a row count of zero. No cluster is
  involved in either.
- `ex/p1/03-alice-bob/` - **illustrative**, a three-node lab: two clients on two
  nodes, both shown 100, both deducting 70, the refusal code printed rather than
  swallowed, and the invariant asserted after each of a hundred rounds at varying
  offsets. The README says plainly what a hundred rounds can and cannot
  establish.
- `ex/p1/03-lww-loss/` - **simulated**, and it ran: the same two writes merged
  by timestamp with the second clock correct, thirty milliseconds behind and
  thirty ahead. Three runs, three different survivors, and in each one a write
  that had been acknowledged no longer exists. Merged by commit order instead,
  the answer does not move at all - and the loser is refused rather than
  acknowledged.
- `ex/p1/03-dictionary/` - **illustrative**, a three-node lab: a ledger at two
  nodes and a dictionary at a majority, in one schema, with four measurements and
  the ratio between them - because the ratio travels to other hardware and the
  latencies do not.

## Sources

Author's definition:

- The statement of C, A and P from the user's side, 2026-11-28, kept verbatim in
  [the outline](../part_plan.md) §Part 1 and in [the plan](../PLAN.md) §4. This
  chapter is the C paragraph; Chapter 04 is the A paragraph and Chapter 05 the P
  paragraph.

Project material:

- `yt-cluster-lite/tests/cluster-test3.md`, 2026-09-14 - *forced leader: node1 as PG
  main AND yt leader*. The write-only and 80/20 tables, the per-stage breakdown,
  and finding 3, whose wording this chapter quotes rather than paraphrases.
- `yt-cluster-lite/tests/cluster-test1.md`, 2026-09-13 - the remote-leader
  measurements, source of the 2.50 ms `checkin`.
- `combined-config.md` - `nodes`, `half`, `at_least`, `sc`, `wal` as per-table
  settings; the reference chapter is 16.
- `cap.md` §3.3 - per-table consistency as the article states it.
- `yt-cluster-lite/tests/jepsen/findings.md` - the 51 findings. The ones bearing on
  ordering, conflict refusal and 2PC are cited in the chapters that cover those
  mechanisms (14, 16, 23, 24) rather than here, where the argument is about
  definitions.

Literature:

- M. Herlihy and J. Wing, *Linearizability: A Correctness Condition for
  Concurrent Objects*, ACM TOPLAS 12(3), 1990 - what CAP's C actually requires.
- S. Gilbert and N. Lynch, *Brewer's Conjecture…*, ACM SIGACT News 33(2), 2002.
- M. Kleppmann, *A Critique of the CAP Theorem*, arXiv:1509.05393, 2015 - the
  neighbouring critique, aimed at A rather than C.
- J. Corbett et al., *Spanner*, OSDI 2012 - TrueTime, and the hardware bill for
  making a clock trustworthy enough to order transactions with.
- G. DeCandia et al., *Dynamo*, SOSP 2007 - last-write-wins and vector clocks as
  the alternative this chapter argues against.
- PostgreSQL documentation, *Transaction Isolation* and *Explicit Locking* - the
  single-node semantics the read-decide-write example violates.

<!-- nav -->
*[&larr; 1.02 The workload is already partitioned](02-the-workload-is-already-partitioned.md) &middot; [up: Part 1](00-part.md) &middot; [1.04 Availability is a service level, not a letter &rarr;](04-availability-is-a-service-level-not-a-letter.md)*
<!-- /nav -->
