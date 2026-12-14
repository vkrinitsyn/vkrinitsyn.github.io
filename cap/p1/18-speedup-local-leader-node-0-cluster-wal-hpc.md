---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "18"
order: 118
title: "Speedup: local leader, node 0, cluster WAL, HPC"
permalink: /cap/1/18-speedup-local-leader-node-0-cluster-wal-hpc/
---

# 18. Speedup: local leader, node 0, cluster WAL, HPC

> Chapter 14 found that a cluster write costs sequential round trips, and that
> the largest avoidable one is the check-in. This chapter spends that finding.
> Three prices for the same check-in, measured against each other; the operator
> command that chooses, and the split-brain bug that had to be fixed before the
> command was usable; the lease that amortises the hop for every node that
> cannot have the leader; and two further levers that are shipped, switched off,
> and one of them off because it measured *worse*.

## What is actually being removed

Chapter 01's decomposition is the premise of everything here, so it is worth
one sentence rather than a repetition: of a round trip's transport time, about
half is the wire and about half is the local asynchronous stack, which means
buying a faster network buys half of a thing nobody wanted to pay for. What is
worth attacking is the *number* of sequential round trips, and chapter 14
counted them.

Among those trips the check-in is the one with the special shape. It happens
once per write statement rather than once per transaction; it always goes to
one particular node, the leader; and it carries almost nothing - a request for
a number. A round trip that exists to fetch a counter value is the most
annoying kind of cost there is, and there are exactly three things that can be
done about it:

- **remove the hop**: put the leader on the node that writes, and the call
  becomes a function call in the same process;
- **amortise the hop**: let a node take a block of numbers in advance, and most
  statements stop asking;
- **keep the hop and change the rest**: `nodes=0`, which is not a speedup of
  the same thing but a different guarantee, as chapter 16 insisted.

The first two are measured against each other below. The third is in this
chapter only because it is the one setting that removes *every* remote round
trip, which the numbers show plainly.

## Three prices for one check-in

One rig, one session, three leader placements. Three nodes with 0.75 ms between
them, the commit level at half, the cluster converged, the statement cache at
ten entries with a 98.4% hit rate, and the load generator running on node1 -
the node that originates every write:

| leader | transaction ms | tps | origin check-in |
|---|---|---|---|
| remote, no lease | 23.07 | 43.3 | 2,500 µs |
| remote, with lease | 20.77 | 48.2 | 650 µs |
| **node1 - the write origin** | **16.14** | **62.0** | **212 µs** |

Co-locating the leader with the writer is **+43%** on throughput against the
remote baseline and **+29%** against the lease, and it needs no lease at all.
In the same session's terms it moves the cluster from 18% of PostgreSQL's own
synchronous-replication throughput to 26%.

A separate session, with the leader pinned the same way and a different
configuration matrix, measured 18.257 ms for the same commit level, and broke
down where the rest of the time goes: with the leader local, a `half`
transaction makes **four** remote round trips - two fan-outs, a prepare and a
commit, about 13.6 ms of the 18.3 - while `nodes=0` makes **none**.

The two session figures, 16.14 and 18.257 ms, are not a contradiction and must
not be averaged: different runs, different matrices, different cache states.
What is comparable across them is the check-in column, because that is the
quantity the change was aimed at: 2,500 µs becomes 212, and the rest of the
transaction is unchanged by the move. The 212 µs sits inside the 120-270 µs
range chapter 12 quoted for a local counter out of a different session, which
is as much agreement as two independent runs in this book ever reach.

*Example: `ex/p1/18-three-checkins/`.*

<figure>
<img src="/cap/img/p1-18-three-prices.svg" alt="one write statement drawn three times">
<figcaption><b>Figure 1.18.1.</b>
One write statement drawn three times: the remote hop, the leased local mint,
and the in-process call.
</figcaption>
</figure>

## The cheapest one is an operator command

Moving the leader needs no code change and no restart. One call -
`yt_info('e:<node>')` - takes a node's uuid prefix, its host name or its
address. Run on the target it forces an election there; run anywhere else it
sends a promote request to the target. The request carries a force flag that
bypasses the receiver's anti-bouncing guard and the candidate's own eligibility
gate, and the automatic election path never sets that flag - which is the right
asymmetry: an operator saying "that node, now" should not be second-guessed by
a heuristic, and a node promoting itself should be.

It was verified the way an operator would use it: issued from a third node,
leadership moved to the intended one, and all three nodes agreed within 12
seconds and stayed stable.

**And it did not work the first time, for a reason worth the paragraph.** When
the cluster confirmed a new leader, the incumbent repointed its idea of who
leads - and never changed its own state. So the old leader went on believing it
was the leader, logging a discrepancy, indefinitely: two nodes each holding the
same term. The defect was not new. Automatic elections almost never reach it,
because the leader that is being replaced is usually down and not logging
anything; an operator handover reaches it every single time, because the old
leader is healthy by construction. The fix is one sentence - an incumbent steps
down when the cluster confirms someone else - and the lesson is the one
chapter 25 generalises: a feature that walks an existing path in a new order is
the cheapest bug-finder a project has.

This command is also the mechanism behind chapter 12's planned leader move: an
election happens, but nothing is lost while it does, because the current leader
is serving until the cluster confirms its successor.

*Example: `ex/p1/18-move-the-leader/`.*

## The lease, and what it refuses

The leader is one node. In a workload where every node originates writes, at
most one of them can have a local check-in, and the rest need the second
option: take the numbers in advance.

The heuristic that decides a node is a candidate for that - the *heuristic
pre-check-in* - watches for a pattern rather than being asked. A non-leader
node qualifies when its last ten check-ins in a row, inside a two-second
window, were for the same tables - up to four of them in a transaction, each
with a primary-key column - and no other node modified those rows or tables in
that window. Each threshold is a configurable default.

What it will and will not lease is decided by the statement and the key type,
and the list is narrower than the idea:

| statement | primary key | leased |
|---|---|---|
| `DELETE` | any | never |
| `UPDATE` | integer | a frame of keys, with subterms estimated to cover about twenty seconds |
| `UPDATE` | uuid or text | a capped set of actual keys, up to a hundred |
| `UPDATE` | anything else | no |
| `INSERT` | integer | an estimated block of subterms for the same horizon |
| `INSERT` | anything else | no |

Two bounds apply to every grant: the twenty-second horizon, and no more than
half the subterms remaining in the current term. A lease that would run past
the term's own end is refused rather than truncated silently.

What a lease is, in one paragraph: a set of subterms pre-assigned on the leader
to one holder under a uuid, blocked from ordinary issue while the lease stands,
with the holder recording the condition it was granted under - the tables, and
the frame or the set of keys. The holder mints from that block without calling
anyone. It reports each use to the leader in the background, with no wait: a
report that cannot be sent is kept and goes with the next one, or on the next
ping tick if no write follows. Before the horizon runs out the holder asks to
extend, and if it does not the leader expires it on its own clock. At a term
change or a new election every unused lease is withdrawn as a force majeure,
and the withdrawal hands back the subterms that were in use or finished but
unreported.

Two edges matter more than the mechanism.

**A write outside the lease's agreement.** If the holder writes a table the
lease does not cover, it must ask the leader to amend the lease
synchronously - and if that transaction already sits in another subterm, the
two are mutually exclusive: neither may commit if the other has. The decision,
taken deliberately in October 2026, is that this ends in a **rollback** and the
caller retries outside the lease. Waiting, or a wound-wait ordering, would
trade a rare case for a longer critical path on every write.

**There are two kinds of lease, at two levels.** A shard's lease is available
from sequential consistency upwards; the key-frame lease the heuristic grants
needs the third level, the one chapter 16 described as sitting above sequential
consistency. The reason is the one chapter 16 gave: a lease makes the leader's
conflict scan blind to the holder's writes, which is only sound where
conflicting writes are refused outright. The knob that used to arm this
feature globally was removed, and arming it is now a property of the table.

A gap inside a lease's run is normal, and it closes: the leader goes on issuing
numbers to transactions that do not touch the leased rows, so the leased
subterms are used out of sequence with them, and each one ends used or
withdrawn.

*Example: `ex/p1/18-lease-refused/`.*

<figure>
<img src="/cap/img/p1-18-lease-life.svg" alt="a lease from grant to withdrawal, with the background acknowledgements and the extension point marked">
<figcaption><b>Figure 1.18.2.</b>
A lease from grant to withdrawal, with the background acknowledgements and the
extension point marked.
</figcaption>
</figure>

## `nodes=0` is not on this list, and belongs here anyway

Setting the commit level to the origin alone is not a cheaper way to buy the
same thing; it is a different guarantee, and chapter 16 is emphatic about the
conditions it carries. But the measurements put it here, because it is the only
configuration in the system that makes the count of remote round trips zero.
2.577 ms against 18.257 for the same workload is not a tuning result, it is the
price of the agreement that `half` buys and `nodes=0` does not.

The honest way for an operator to hold these two facts together: moving the
leader makes an expensive guarantee cheaper, and `nodes=0` makes a different
and weaker guarantee. Only the first is a speedup.

## The cluster WAL: an ordering record, not a shortcut

The cluster's own write-ahead log is one file per term, holding that term's
subterms and their outcomes. Chapters 12, 14 and 23 all lean on it: it is where
a node's position comes from, what a catch-up reads, and what a repair diffs
against.

The speedup the design wanted from it is a different thing, and it is the one
chapter 16 had to label inert. The idea was that a table which does not want a
synchronous commit could still want its writes in the peers' *logs* before the
commit, so that a crash leaves the peers able to replay rather than empty -
durability without agreement. The per-table field for that exists, is accepted,
is displayed, and is connected to nothing. A related piece, an RPC meant to
ship an entire WAL file in one go, was never built and has since been removed
from the design.

So "cluster WAL" appears twice in this book with two different statuses, and
the distinction is worth keeping straight: as the ordering and recovery record,
shipped and load-bearing; as a fast path that writes peers' logs ahead of a
commit, **not built**.

## Two levers that are shipped and switched off

Two protocol-level optimisations are in the tree, default off, and the reason
each is off is more instructive than the optimisation.

**One stream per peer instead of many calls.** Replacing the unary
request-per-operation pattern with one long-lived bidirectional stream per peer
is the obvious thing to try: fewer connections, no per-call setup, operations
delivered in order. It is implemented, it is correct for serial traffic - six
of six writes replicated in both directions, cluster healthy, nothing wedged -
and under back-to-back load it **diverged**. The follower's single stream task
was head-of-line blocked: the apply for one operation stalled on the same
serialized bottleneck chapter 14 measured on the local socket, so every
operation behind it timed out, the leader logged ten apply failures in a row,
the follower stayed at zero rows, and at thirty transactions the node wedged.

The conclusion recorded in the design is the valuable part: this is *worse* than
the unary path, not better, because a single ordered stream converts the
receiver's existing serialization into explicit head-of-line blocking, while
independent per-operation tasks at least fail independently. It stays in the
tree, gated off.

**One-phase commit.** Also present, also off, and waiting for the same thing: a
nightly A/B run showing a gain, with the WAL flush per commit watched. There
are no published numbers, so this book has nothing to say about what it is
worth.

The two of them together are chapter 14's local-share finding arriving from the
other direction. When 96% of a local call is spent inside the client library
and the receiver applies serially, the wire protocol is not the constraint, and
optimising it can make things worse by removing the accidental parallelism that
was covering for the real bottleneck.

*Example: `ex/p1/18-amend-rollback/`.*

<figure>
<img src="/cap/img/p1-18-head-of-line.svg" alt="the unary path and the single stream side by side, with the blocked operation and the ones behind it">
<figcaption><b>Figure 1.18.3.</b>
The unary path and the single stream side by side, with the blocked operation
and the ones behind it.
</figcaption>
</figure>

## What an operator should actually do

In order, with what each one costs:

1. **Put the leader on the node that originates writes.** One command, no
   restart, no code change, and the largest measured win in this part. Expect
   about twelve seconds of settling, and read chapter 13 on what else that node
   is now responsible for.
2. **If every node originates writes, arm the lease on the tables that
   qualify.** It is a per-table level now, not a global switch, and it only
   helps a node that is *not* the leader. Arming it is one field and it is not
   free: see §Where the argument fails before arming a table that other
   transactions also write.
3. **Expect no lease on deletes, on non-integer keys beyond the capped set, or
   on any table below sequential consistency.** The heuristic is narrow on
   purpose.
4. **Leave the stream and the one-phase commit off** until a nightly run says
   otherwise. One of them has already been measured as a regression.
5. **Read the per-table `wal` field as not a setting.** It is the one place in
   the configuration where doing nothing and setting something are the same
   thing.

## Where the argument fails

**The three prices come from two sessions, and only one column travels.** The
check-in figures - 2,500, 650, 212 µs - are what the change was aimed at and are
comparable. The transaction totals are not: 23.07 and 16.14 come from one
matrix, 18.257 from another, with a different cache state and a different set
of configurations. A reader who averages them gets a number that was never
measured.

**The lease has no workload measurement at all.** What is tested is the
leader's registry: a grant and its cap, the refusals, another node's live lease
blocking a grant, extension, hand-back, acknowledgement, withdrawal, who holds
a key, whether a write is covered, and the holder's own estimate. Those are
unit tests, dated and named. What the lease does to throughput under
contention, how often the amend path fires in a real schema, and what the
rollback-on-amend costs an application are unmeasured.

**A local leader is a single point of performance.** The advantage belongs to
one node, and it moves only when an operator moves it. A workload whose write
origin shifts - a failover, a load balancer change, a new region - loses the
advantage silently and gets it back only by someone noticing. And the node that
is both leader and hottest writer is the node whose loss hurts most, which is
why chapter 12's takeover matters here and why the twelve seconds of settling
is a number worth remembering rather than rounding away.

**The heuristic's thresholds are defaults with no sensitivity study.** Ten
calls, two seconds, four tables, a hundred keys, twenty seconds, half a term:
each is defensible and none is derived from a measurement published here.

**Arming a lease costs a level, and the advice above prices it as one field.**
The key lease needs the third consistency level, and chapter 16's rule is that
a transaction runs at the strongest level among the tables it writes - so
raising one table to arm its lease reprices *every transaction that writes that
table*, not just the ones that benefit. What the third level costs against the
second is measured nowhere in this book. So "arm the lease on the tables that
qualify" is a trade an operator cannot currently evaluate: a saving of about
1.85 ms per statement on one node, against an unmeasured increase on every
transaction touching the table from every node. Worked through on chapter 17's
schema it is three transactions of six, and `ex/p1/18-lease-refused` is where
that arithmetic is.

**Nothing here closes the four round trips.** Even with the leader local and
every lease granted, a `half` transaction still makes two fan-outs, a prepare
and a commit. Chapter 14 said that closing that is a protocol change rather
than tuning, and this chapter is the tuning. The protocol change is not in
this book.

## What follows

Chapters 19 to 21 turn to the other half of the cost model: not how long a
round trip takes, but which nodes a transaction has to involve at all.
Chapter 19 derives that set at runtime from the statement itself, which is the
mechanism behind every "only the nodes that could conflict" claim this part has
made.

## Examples

All four contain a **simulation** that ran, with its output in the directory's
`README.md`; everything needing a cluster is **illustrative** and shows none.
`ex/README.md` defines the classes. Two sentences of this chapter changed
because of what the third one found, and all four of them share one gap: the
lease is the only mechanism in this part that an operator can configure and
cannot observe.

- `ex/p1/18-move-the-leader/` - the handover command, and the defect only an
  operator could reach. The two confirm handlers differ by one sentence, so a
  state machine written from the paragraph above runs both over every way a
  leader can be replaced: the operator handover reaches the defect **at the
  time, every time**, because the node being replaced is healthy by
  construction, and exactly one automatic path reaches it **later** - the
  healed partition, where the incumbent never stopped running. Which is also
  why it survived: from the outside, a node coming back from a partition and
  logging a leadership discrepancy looks like a symptom of the partition. If a
  share q of automatic elections follow a crash, the automatic path reaches it
  at rate `1 - q` and the operator path at rate 1, for every q - one election
  in a hundred against first run, at q = 0.99. The cost of the defect was
  never the defect; it was the hundred elections. Beside it the force flag,
  both halves: a flapping node gets 2 of 8 nominations accepted instead of all
  8, and **the operator's command without the flag is dropped** - an operator
  moves leadership because something just happened, so the command arrives
  inside the guard window almost by definition. And the half the paragraph
  above leaves out, that the flag also bypasses the candidate's own
  eligibility gate, which moves that check to the operator;
  `who-leads.sql` section 3 is it, out of chapter 15's own payload.
- `ex/p1/18-three-checkins/` - §Where the argument fails is right and is
  weaker than the facts support. The transaction totals come from two sessions
  and must not be averaged; the three rows of the *first* session also cannot
  be reconciled with each other. The check-in happens once per write
  statement, so `total = fixed + s x checkin` and any two rows give s - and the
  three pairs give **1.24, 3.03 and 10.57**, one quantity measured three ways
  and disagreeing 8.5-fold. The lease row saves less of the transaction than
  its check-in column suggests, and the local-leader row saves more: taking the
  widest pair as the estimate, **3.30 ms of the 4.63 ms lease-to-local gain is
  not the check-in**, which is 24% of the 13.6 ms the second session attributes
  to four remote round trips. No mechanism is claimed for it. `measure.sh` is
  the run that would settle it - three statement counts at each placement, the
  slope carrying the check-in and the intercept not - and either answer is
  worth having, because an intercept that falls with the leader would mean this
  chapter undersells its own best lever. Also: a *free* check-in with the
  leader local would buy **+4.1%**, which is the whole remaining budget on this
  axis against `nodes=0`'s +608%; the 18% and 26% are against this session's
  own PostgreSQL, which solves to 239.5 tps and is 5.6% above chapter 01's
  measured 226.8 - divide by chapter 01's figure instead and the shares are
  19% and 27%; and chapter 12's 120-270 µs range for a local counter turns out
  to be chapter 14's own two local figures, endpoint for endpoint, with this
  session's independent 212 µs landing inside.
- `ex/p1/18-lease-refused/` - the rules, encoded and run over chapter 17's
  seven tables. **Zero can hold the heuristic's key lease, and no two are
  refused for the same reason**: the ledger pair is one field short *and* is
  written from more than one node, `sessions` and `products` sit below
  sequential consistency where neither kind of lease exists, `events` is at
  `none` so there is no check-in to amortise at all, `rates` is at the right
  commit level and is written monthly, and `patients` is undecidable because
  chapter 17's table does not give that row's consistency field. Not a
  criticism - a measurement of what "narrow on purpose" means. Of the 36
  combinations of statement, key type and level, 32 are refused, 8 of them by
  the level alone; a `DELETE` is refused everywhere, the only row with no
  exceptions. Arming `accounts` does not rescue it, for the reason that was
  always the real one - more than one node writes it, which is routing and not
  configuration - and arming a table that *would* qualify costs the level
  §Where the argument fails now prices. And the bound that actually binds is
  none of the two named above: a hundred **distinct** keys is 0.53 s at the
  measured rate, short of the twenty-second horizon **by a factor of 38**, so
  an integer key's frame and a text key's capped set differ in kind rather
  than in degree.
- `ex/p1/18-amend-rollback/` - the number that would decide the decision of
  2026-10-16. Rollback against waiting is a break-even in p, the share of
  leased transactions writing outside their agreement: at a tenth of a
  millisecond of ordering per write, rollback wins unless **1.5% to 13.2%** of
  them amend, so the decision holds for any p that deserves the word "rare" and
  stops holding around one in a hundred. Wound-wait needs no measurement at
  all - it pays the per-write cost rollback avoids *and* the retry cost waiting
  avoids, from one mechanism. Underneath is a second break-even an operator
  actually faces: the lease itself stops paying at **9.97%**, so the policy
  question only matters in the band between the two. And then the part this
  chapter does not say: ten check-ins in a row is not only an entry condition,
  it is a **test on p**. With the locked-on shape a share f of traffic, the
  lease stops paying at f = 0.900 and the heuristic fires `f^10` - 35% of the
  time at the break-even, 10.7% at an 80/20 profile where the lease would be a
  clear loss. The threshold of ten, which §Where the argument fails calls a
  default with no study behind it, discriminates 3.3-fold between the two. Not
  optimal; not arbitrary. What cannot be had is c: the waiting policy was never
  built, so the comparison is permanently one-sided.

## Sources

- `yt-cluster-lite/tests/cluster-test2.md` §Appendix - the three leader placements
  with their check-in costs and throughputs, the tri-state consistency level,
  the handover command and its force flag, the split-brain defect and its fix,
  and the twelve-second settling.
- `yt-cluster-lite/tests/cluster-test3.md` - the local-leader run at the same commit
  level, the four remote round trips and their share of the total, and the
  `nodes=0` comparison.
- `yt-cluster/pre-checkin.md` - the heuristic's conditions and thresholds, what
  is and is not leased by statement and key type, the lease's life from grant
  to withdrawal, the amend rule and the decision behind the rollback, the two
  lease levels, and the dated unit tests.
- `yt-cluster/ytserv/REFACTOR-streaming.md` - the peer stream as shipped and
  gated, its serial pass, its divergence under load, and the conclusion drawn
  from it.
- `yt-cluster/TODO.md` - the two flags left off pending a nightly A/B.
- `yt-cluster/rdbm.md` - the cluster WAL as an ordering artifact, and the
  whole-file RPC that was never built.

<!-- nav -->
*[&larr; 1.17 Choosing a level per table](17-choosing-a-level-per-table.md) &middot; [up: Part 1](00-part.md) &middot; [1.19 Virtual dynamic partitioning &rarr;](19-virtual-dynamic-partitioning.md)*
<!-- /nav -->
