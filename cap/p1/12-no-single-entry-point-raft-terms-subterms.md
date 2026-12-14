---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "12"
order: 112
title: "No single entry point: RAFT, terms, subterms"
permalink: /cap/1/12-no-single-entry-point-raft-terms-subterms/
---

# 12. No single entry point: RAFT, terms, subterms

> Every node takes writes, so no node is *the* node. Something still has to
> arbitrate - who leads, who is in, what order applies - and the design's
> answer is that the arbiter assigns numbers and settles disputes without the
> data passing through it. This chapter says what a term is, what a subterm
> is - the name of a cluster transaction - where the one genuinely serialized
> point sits, and what it costs.

## What has to be arbitrated, and what does not

A primary-and-replicas system has one entry point by construction: the primary
is where writes go, so the question "who decides?" and the question "where
does the data flow?" have the same answer, and failover has to move both at
once.

Separate those two questions and the picture changes. These need a single
answer across the cluster:

- **Who leads** - exactly one node, for a bounded stretch of time.
- **Who is in** - the membership a majority is counted against.
- **What order applies** - a sequence every node can replay to the same state.

And these do not:

- **Where a write is issued.** Any node. The application connects to the
  nearest one.
- **Where the row lives.** On every node that replicates the table.
- **Which path the data takes.** From the node that took the statement to the
  nodes that hold the table, directly.

The whole of this chapter is in that split. The arbiter answers the first
three. The data never passes through it to satisfy the second three.

<figure>
<img src="/cap/img/p1-12-two-questions.svg" alt="who decides and where data flows, as one arrow in a primary-based system and two in this one">
<figcaption><b>Figure 1.12.1.</b>
Who decides and where data flows, as one arrow in a primary-based system and
two in this one.
</figcaption>
</figure>

## Terms and subterms: cluster transactions

Two counters, at two very different rates.

A **term** is a leadership epoch. It increments when a leader is elected and
does not increment again until the next election, so on a healthy cluster it
is one number for hours or weeks. Its job is to make stale authority
recognisable: a message carrying an old term is from a node that has not
noticed it lost, and it is refused on that basis alone, without any inspection
of what it says.

A **subterm** is a write-ordering ticket inside a term. The leader holds a
counter, and a transaction takes a subterm at its first statement. Every node
applies transactions in subterm order, which is what makes the replay
deterministic: two nodes that have seen the same set of subterms are in the
same state, and a node can say exactly how far behind it is by naming the
highest subterm it has closed.

Which is to say: a subterm *is* a cluster transaction. The pair - the term it
was issued in, and the subterm inside that term - is the transaction's name
everywhere in the cluster, and the rest of the bookkeeping follows from its
having one. The position just named is a transaction's number. A term's
write-ahead log is the record of its subterms. The prepared transaction of
chapter 06 that was left with no record of its subterm was a cluster
transaction with no name to decide it under, which is why the decision could
not find it. Chapter 13's leader measures a node's age against its own ring of
closed subterms, and chapter 14's apply order is transaction order for this
reason and no other.

Two things other than an election end a term. A term holds at most 131,070
subterms, and the number is a constant rather than a setting: a cluster
writing hard enough opens a new term when one fills, with no election and no
change of leader. The author adds a limit by elapsed time as well, which this
book carries as his statement and not as read code. Either way the consequence
is the one the later chapters need: a new term is not by itself evidence that
anything went wrong.

There is also a third number under the subterm. A repair or a replay applies
in `(term, subterm, version)` order, where `version` separates the statements
inside one transaction - two writes to the same row in the same transaction
differ by it, so a sequence on one key lands last-writer-wins. This book
treats the triple as the apply key, which is what the recovery material
states; whether `version` is still the per-statement number it began as is one
of the open questions listed in `VERIFY.md`.

And a subterm is the unit the *data version* is built from - the part of the
story this chapter deliberately leaves open. With sequential consistency off,
a node's data version is not a number but a list: per term, what is complete,
what is missing, the least and the last. That list is exactly what an observer
can and cannot conclude from a stale read, so chapter 15 is where it belongs,
and chapter 16 is where the field that turns it into a list is set.

The rule that keeps it honest is the refusal at the edge. A write arriving
with a lower subterm after a higher one has already committed on that node is
refused with `40001`, and the origin retries with a higher subterm. That is
the same serialization failure a single PostgreSQL raises, reaching the
application through the same code path the application already has for it -
which is the point of chapter 05's argument that the retry belongs in the
driver.

| | Increments | Rate on a healthy cluster | What it rejects |
|---|---|---|---|
| **term** | on election | once per leader change | a message from a node whose authority has lapsed |
| **subterm** | per transaction, at its first statement | thousands per second | a write that would apply out of order |

*Example: `ex/p1/12-subterm-order/`.*

<figure>
<img src="/cap/img/p1-12-term-subterm.svg" alt="a timeline with terms as wide bands and subterms as ticks inside them, drawn to scale so the rate difference shows">
<figcaption><b>Figure 1.12.2.</b>
A timeline with terms as wide bands and subterms as ticks inside them, drawn
to scale so the rate difference shows.
</figcaption>
</figure>

## The one serialized point, stated plainly

The subterm counter is a single increment on a single leader behind a
serialized call, and a write statement consults it. That is a global
serialization point, and it caps throughput however widely the rest of the
mesh is spread: adding nodes adds capacity for everything except this.

The product's own overview describes per-shard groups with no global
serialization bottleneck. That describes the design, not the code. Per-scope
terms - a counter per shard group, so that writes to unrelated shards never
queue behind each other - are specified and decided and **not written**.
Chapter 01's rule applies to the vendor as much as to anyone, so it is said
here in the chapter where the claim lives rather than left to the reader to
discover.

What *is* built is the other half of the answer: making the consultation
cheap. The counter is one `fetch_add`; the cost is almost entirely in getting
to it, and there are three prices, measured on the three-node rig of chapter 14
with its capacity index and configuration stated there:

| How the writer reaches the counter | Checkin cost | Built? |
|---|---|---|
| remote leader, asked per statement | ~2,500 µs | **shipped** - the default |
| remote leader, with an HPC lease held locally | ~650 µs | **shipped** |
| the leader is this node | 120-270 µs | **shipped** - placement, not a feature |
| per-scope counters, so unrelated shards never queue | - | **design**, no code written |

The lease is the interesting row. Instead of asking for one number per
statement, a node is granted a block of them and hands them out locally until
the block runs out, which turns a network round trip into a local increment
for the statements in between. It is an amortisation, not an escape: the block
still comes from the one counter, and a node that cannot renew its lease goes
back to asking.

*Example: `ex/p1/12-lower-subterm-retry/`.*

## Why the arbiter is not on the write path

Three things follow from the leader holding numbers rather than data, and they
are the reason the split is worth the complexity.

**Its traffic does not grow with payload size.** A batch that writes a hundred
megabytes consults the counter exactly as often as one writing a hundred bytes
- once per statement, and less often than that whenever a lease block is in
hand. The leader's load tracks statement count rather than data volume, and
under a lease not even that, so the one serialized point is also the one place
that does not care how big the rows are.

**A write is not a detour.** The node that took the statement sends the row
images to the nodes that hold the table. There is no leg through a primary and
back out, so the hop count in chapter 14's accounting is the hop count the
topology implies, and nothing more.

**Losing the leader does not lose the data path.** The successor is named in
advance, so the loss is a switch and not a contest - the next section - and in
the ordinary case nothing waits on a vote at all. What a change of leader can
interrupt is the assignment of new subterms; it does not interrupt the paths
between nodes, and it does not require a connection to move. Compare with a
primary: there, the thing that failed was also the thing every client was
connected to.

The cost of the split is that two failures are now distinguishable and both
have to be handled - losing the arbiter, and losing a data path - where a
primary-based system has one. Chapter 13 is the first; chapter 20 is the
second.

<figure>
<img src="/cap/img/p1-12-three-prices.svg" alt="the checkin cost as three bars">
<figcaption><b>Figure 1.12.3.</b>
The checkin cost as three bars: remote, leased, local, with the round trip
each one does or does not make.
</figcaption>
</figure>

## Electing one, and only one

Leadership moves in three ways, and only one of them is an election.

**Planned, with the current leader still serving.** Leadership can be moved
deliberately - to a better-placed or a less loaded node - without waiting for
anything to fail. The cluster agrees on the successor while the present leader
is still answering, and only then does the term advance. Nothing times out,
because nothing is missing, and no connection drops, because connections were
never to the leader in the first place. That is what makes chapter 14's advice
practical rather than theoretical: *put the leader where the writes are* is an
operation and not an outage, and chapter 18 is where it is spent.

**On a loss: a switch, not a contest.** The successor is named in advance. On
each ping tick the leader names a Backup and a Reserve, and every node learns
both - from the election confirm and from each ping - so when the leader goes,
every node already knows who is next. The Backup sends one Takeover to every
node, naming the next term, the position it holds and the leader it lost, and
a node grants it if all four of these hold:

- it no longer hears that leader either;
- the requester is the Backup its leader last named;
- the requester is not behind it;
- the term is new.

A voter that is satisfied grants at once - no bouncing guard, no rank, no
ordering of candidates. With a majority of grants the Backup is leader at the
new term immediately and names its own Backup and Reserve, and the switch
reaches each follower on its confirm rather than at the next tick. The view
from outside the cluster moves at the same moment and costs one load, because
that state was already in the store. No candidacy, no round of voting, no
waiting out a timeout that has not expired: the design's own name for this
path says it, *takeover without an election*.

**The fallback: the ordinary election.** It runs when no switch is available -
the Backup is down too, or the grants do not reach a majority, or the cluster
is starting cold. It is RAFT's shape with the roster as its denominator: a
candidate needs a strict majority of the roster, counting itself, and peers
are never dropped from the roster list by a node that cannot reach them. That
second clause is what makes a minority unable to elect; it cannot shrink the
denominator to fit. At a cold start the floor is a configured minimum rather
than a majority, which is chapter 13's business. And a voter refuses a candidate that is behind it -
position is compared, not just term, so a node missing writes the voter has
cannot win the voter's vote. Without that rule a cluster can elect a leader
which then assigns subterms from a state that has lost writes, and that is how
it was found: in the Jepsen run below.

The case worth checking is the leader that lost only its link to the Backup.
The Backup asks; the majority still hears the leader and refuses on the first
condition; the leader keeps its term. No second leader, and the switch declines
to fire exactly where it should.

The three paths do not share one status, which is worth saying here rather than
leaving to the table. The takeover was **built** on 2026-11-21 and
unit-tested, with the failover topology and the Jepsen runs belonging to the
nightly. The ordinary election and both its rules are **shipped**. The planned
move, with the current leader still serving, is the operator handover
chapter 18 describes: **shipped**, and verified on 2026-09-14 by moving
leadership from a third node, with all three nodes agreeing within 12 seconds
and staying stable. What it is not is measured under load.

*Example: `ex/p1/12-election-denominator/`.*

## What went wrong, and what closed it

Every one of these was found by the Jepsen suite against a running cluster,
every one is fixed and retested, and the project publishes them. They are
listed here because the failure modes are the shape of the problem: an arbiter
is only as good as the cases it refuses, and these are the cases it once did not.

| Finding | What happened | Severity | What closed it |
|---|---|---|---|
| 42 | two nodes held the same term and both issued subterms, so two orderings existed at once | severe | the vote path now refuses a duplicate grant within a term, and the position check below |
| 36 | a voter granted its vote to a candidate missing writes the voter held | severe | position compared on every vote |
| 13 | a term's WAL was opened twice and a commit was never sent | severe | the term's WAL is opened once, under the term's own guard |
| 4, 44 | a leader that had lost contact kept acting on its term | severe | a leader that cannot reach a majority stands down on its own clock |
| 33 | a cold start split the vote and no node asked again | warning | the retry is randomised, so a split does not repeat identically |
| 46 | a node became leader on two votes out of five, because a host whose state was unresolved was being left out of the majority count | severe | an unresolved host counts against the majority, not out of it |
| 11 | a packaged image set the minimum cluster size to the full node count on every node, so two halves could each seed a majority | warning | the setting is a cluster fact, not an image default |

Of the 51 findings in the suite, 24 are classified severe, and the
classification's own definition is worth repeating because it bounds what
these cost: the damage stays inside one row or one node. None was classified
critical. Chapter 09 used the same suite for a different purpose - the cost of
getting coordination wrong in the application - and chapter 27 is where the
suite itself is described.

<figure>
<img src="/cap/img/p1-12-takeover.svg" alt="the Backup's Takeover against the four grant conditions, with the lost-link-to-Backup case shown refusing">
<figcaption><b>Figure 1.12.4.</b>
The Backup's Takeover against the four grant conditions, with the
lost-link-to-Backup case shown refusing.
</figcaption>
</figure>

## `rank`: a hook, not a live number

One piece of honesty about the election path. Every ping carries a `rank`, and
the election path reads it, with the intent that a node under pressure can be
passed over. A node never updates its own, so what ships is a frozen `2` on
every node, and a veto that compares equal values never fires.

The live version - a composite from cpu, memory, disk, missed WAL subterms and
a penalty for a node not fully loaded, plus ordering the two-phase commit's
parties by it - is built behind two configuration gates, both **default off**,
and not in a release. Until they are on, `rank` is a field in the protocol and
nothing in the behaviour, and a reader who sees it in `yt_info` should read it
as a placeholder.

## Where the argument fails

**The serialized counter is real.** "No single entry point" is true of the
data path and of the connection, and not of the ordering. A workload of many
small write statements against one cluster is bounded by one counter on one
node, and the honest ceiling is set by its round trip: the lease amortises it
and a local leader nearly removes it, but neither makes it absent. Per-scope
terms are the designed answer and they are not built.

**Placement is doing work the architecture is credited with.** The
120-270 µs row in the table above is not a feature; it is what happens when
the writer and the leader are the same box. A deployment that lands the leader
far from the write-heavy node pays the 2,500 µs row with no code change
anywhere.

**The planned move costs twelve seconds, not zero.** The deliberate move is a
built command and a verified one, and chapter 18 carries the mechanism. But
"without losing the current leader" means that no connection drops and no
write is refused - not that the switch is instantaneous. Three nodes took
about twelve seconds to agree, and nothing in the test estate measures that
handover while writes are running at full rate. A reader relocating a leader
under load should plan for a settling window and watch it.

**The fallback election still stalls writes.** Two of the three paths cost
nothing - a planned move is agreed before it happens, and a loss covered by
the named Backup is one round of confirmations - but where neither applies,
new transactions cannot take subterms while no leader holds the counter. That
is chapter 20's unavailability window, and it is real even though no
connection has to move.

## What follows

The arbiter needs something to count against, and chapter 13 is that: the
roster as rows, who may vote, who is spare, and how a node is admitted and
retired without a restart anywhere. Chapter 14 then takes the write path the
leader is deliberately not on, statement by statement, and spends the
microseconds - including the ones this chapter charged to a checkin.

## Examples

Two need a cluster and are **illustrative**; the third is a **simulation**
that ran, and its output is in its `README.md`. One file inside the second
runs on any PostgreSQL and is the one to read first. `ex/README.md` defines
the classes.

- `ex/p1/12-subterm-order/` - every node fires two hundred single-statement
  transactions at one append-only table at the same time, and afterwards each
  node is asked what order it applied them in. The order is read out of the
  heap - `order by ctid` on a table that is only ever inserted into is arrival
  order, and on a node that did not originate a row, arrival is apply - so no
  log is consulted and the cluster is never asked what it believes it did. The
  comparison is one digest per node, and they should be equal. Two things in it
  matter as much as the result: the file can report that the run **proved
  nothing**, because if the bursts did not overlap every node agrees for the
  trivial reason; and the writes go through `\gexec` rather than a `DO` block,
  because a loop inside a `DO` block is one transaction and takes **one**
  subterm. A second file writes three values to one row from two nodes at once,
  for the `version` claim.
- `ex/p1/12-lower-subterm-retry/` - a lower subterm arriving late needs no
  machinery, only a slow transaction: A takes its subterm at its first
  statement, B starts afterwards and commits first, A commits into a row a
  higher subterm has already closed. Then the half worth reading first, which
  needs no cluster at all. "The retry belongs in the driver" sounds like a
  preference until the alternative is tried, so the alternative is tried: a
  PL/pgSQL `EXCEPTION` handler is a subtransaction, and a retry loop built on
  one prints **one transaction id across three attempts**. It never leaves its
  transaction, so it never leaves its subterm, and a refusal for being out of
  order is a refusal every time. On a replicated table it is worse than
  useless - the savepoint is `0A000`, chapter 11's refusal arriving from the
  other side. The loop that does work is four lines and has nothing
  cluster-specific in it; `ex/p1/04-retry/retry.py` is its bounded form, and it
  is chapter 04's rather than chapter 05's, which argues where it belongs
  rather than carrying the code.
- `ex/p1/12-election-denominator/` - the guarantee is arithmetic, so it is
  **enumerated** rather than asserted: every cut of every cluster from three to
  seven nodes, 1,152 of them, maximum one leader in each. The `cuts with none`
  column is the honest other half - 652 of those 877 at seven nodes elect
  nobody, which is the correct behaviour rather than a failure of it. Then the
  part to take away: the same arithmetic with one side counting a roster of 3
  where the other counts 5 elects **two leaders in six of fifteen cuts**, and
  nothing in it is a bug, because each side applied the inequality correctly to
  the roster it had. The guarantee does not live in the inequality. It lives in
  every node agreeing on the denominator, which is why a roster change is
  itself a cluster decision.

## Sources

- `yt-cluster/arch1_22.md` - terms and subterms, the counter and where it runs,
  the lease, the election path and the Backup/Reserve takeover, and the
  per-scope design. Cited at mechanism level.
- `yt-cluster/health.md` - the roster as the election denominator, the position
  comparison on a vote, the ping cadence that carries `rank`, and the
  configuration gates the live-rank work sits behind.
- `yt-cluster-lite/tests/jepsen/` summary of findings - 42, 36, 13, 4, 44, 33, 46
  and 11 with their severities and fixes, and the 51/24/none-critical
  classification. Public, and fixed before publication.
- `yt-cluster-lite/tests/cluster-test3.md` §Where the time goes - the three checkin
  costs, per stage, on the rig chapter 14 describes in full.
- `cap.md` §2 - the overview's per-shard-groups claim, quoted here so that the
  difference between it and the current code is on the page.

<!-- nav -->
*[&larr; 1.11 A node is a PostgreSQL you already have](11-a-node-is-a-postgresql-you-already-have.md) &middot; [up: Part 1](00-part.md) &middot; [1.13 Roster, membership, rank &rarr;](13-roster-membership-rank.md)*
<!-- /nav -->
