---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "14"
order: 114
title: "The write path, statement by statement"
permalink: /cap/1/14-the-write-path-statement-by-statement/
---

# 14. The write path, statement by statement

> One `UPDATE`, from the trigger that sees the row to the commit that releases
> it: five stages, every participant named, and every microsecond accounted
> for. Chapter 01 gave the totals and claim 16 in summary. This chapter is the
> itemised bill - including the two items the totals hide, where the arithmetic
> runs and what the local socket costs.

## Who takes part

Five participants, and the reason to name them before any timing is that each
one is a different kind of cost.

| | What it is | What it costs |
|---|---|---|
| **the origin backend** | the PostgreSQL process running the client's statement | the client's own latency: everything below is inside its wait |
| **the local daemon** | `ytserv` on the same box, reached over a unix socket | no network, and more than nothing - see the local share below |
| **the leader** | the node holding the subterm counter of chapter 12 | one round trip per write statement, unless it is this node |
| **the party** | the nodes the per-table level names - all, half, or none | the fan-out, the prepare and the commit |
| **the remaining members** | every other node replicating the table | nothing the client waits for: they apply afterwards |

The leader is in that list once, for a number. The party is in it three times,
for the data. That asymmetry is chapter 12's design showing up as line items.

## The five stages

**Checkin.** The origin tells the leader it is about to write, names the rows'
boundary at the configured level, and gets back a subterm. The leader - or,
for a sharded table, the node holding that shard - walks the writes in its
cache that the origin has not yet applied and compares them against the
boundary. A collision is refused `40001` immediately, and the origin never
pulls the missing rows inside a statement: the refusal goes to the
application, which retries, and that is the whole collision protocol. Chapter
03's boundary levels are the vocabulary; here it is one round trip per *write
statement*.

**`set_data`.** The row images from the trigger are handed to the local daemon.
Local, cheap, and the stage that makes the next one possible: by the time the
fan-out starts, the daemon already holds what is to be sent.

**The modify fan-out.** The party members are sent the row images and each
applies them synchronously, inside its own transaction, which it leaves open.
This is the stage that scales with party size and with row count, and it is
the single largest remote item in the bill below.

**Prepare.** The origin's commit begins. Each party member is asked to
`PREPARE TRANSACTION` its open transaction - PostgreSQL's own two-phase
commit, which is why chapter 11 needs `max_prepared_transactions` set - and
answers that it is ready, or refuses.

**Complete.** Every party member is told the outcome, commits or rolls back
its prepared transaction, and the origin's own commit returns to the client.
Afterwards, the remaining members receive the committed row images
asynchronously and apply them in subterm order.

Two stages per statement, two stages per transaction. That split is the whole
reason cost scales with statements, and chapter 01 measured the scaling before
this chapter explained it. It is also where chapter 11's argument about the
trigger's position in the transaction's life turns into arithmetic: of the
19.50 ms the origin waits below, 11.34 goes on the first three stages, while
the transaction is still open and the client has not said `COMMIT` yet, and
8.16 on the commit itself. The commit is the smaller half, because by then the
data has already been sent and applied.

*Example: `ex/p1/14-one-write-traced/`.*

<figure>
<img src="/cap/img/p1-14-five-stages.svg" alt="the five stages as a sequence diagram across origin, daemon, leader, party and remaining members">
<figcaption><b>Figure 1.14.1.</b>
The five stages as a sequence diagram across origin, daemon, leader, party and
remaining members, with per-statement and per-transaction stages visibly
separated.
</figcaption>
</figure>

## Where the arithmetic runs

The stage list above hides a correctness fact that no timing will show, and it
is the one thing in this chapter a reader must not get wrong.

`UPDATE accounts SET amount = amount - 10 WHERE id = 7` is evaluated **once**,
on the node that holds the row and is running the statement. What goes into
`set_data`, out through the fan-out and on to the remaining members is the
**result** - `amount` is now 70 - and not the instruction to subtract 10. The
cluster moves row images, not operations.

Three consequences, and they are the spine of several later chapters:

- **The deciding node must not be behind.** A node computing `amount - 10`
  against a stale `amount` produces a wrong number, and that number is what
  propagates. Chapter 09's severe finding is exactly this, and chapter 03's
  per-table setting - a node serving stale reads still blocks before writing
  those rows - is what prevents it.
- **Apply order is load-bearing.** Because peers receive values rather than
  operations, they cannot re-derive or repair one. Two row images for the same
  row applied in the wrong order leave the wrong value, permanently. The next
  section is what the project built for that.
- **The delta setting is about retries, not about the wire.** A session may
  declare that its statements are increments (`yt_cluster.delta = on`, off by
  default), and that changes the refusal code for a changed row from `55409`
  to the retryable `40001`. It does not change what crosses the wire. Chapter
  11 lists the refusals; this is what they mean here.

*Example: `ex/p1/14-value-not-delta/`.*

<figure>
<img src="/cap/img/p1-14-value-not-delta.svg" alt="the statement evaluated once, and the computed value leaving for the peers">
<figcaption><b>Figure 1.14.2.</b>
The statement evaluated once, and the computed value leaving for the peers,
with the wrong version - a delta on the wire - drawn beside it and marked as
not what happens.
</figcaption>
</figure>

## Apply order, and the high-water mark

Chapter 09 told the first version of this story as a cost of getting
coordination wrong: applies dispatched concurrently had no order among
themselves, a predicated apply arriving early matched no row, the zero-row
result was swallowed, and 298 of 300 applies did nothing. The fix was to give
applies a single ordered path.

A later run found the sharper form of the same defect and measured it exactly.
One inversion - one subterm applied before its predecessor - at position 253
of 351 applies, and the run lost **98** rows: 351 minus 253, every write to
that row afterwards failing too. One reordering, and everything after it in
that row's history is gone.

What closed it belongs here as mechanism, because it says something about the
write path that the stage list does not. Each node keeps, per term, a
contiguous high-water mark of the subterms it has actually materialised. An
arriving subterm waits until every subterm before it has landed; a bounded
timeout then applies it anyway and says so loudly, so that a genuine hole is
noisy rather than silent.

The full key that order is taken on is `(term, subterm, version)` - chapter
12's triple - and the mark is per term because the subterm counter is. What a
node has, expressed in that key, is its *data version*: per term, which
subterms are complete, which are missing, the least and the last. That record
is read by two different readers later in the book. A repair diffs it against
a peer's to decide what to pull, which is chapter 23; and an observer reads
its bound to know how stale a read may be, which is chapter 15.

The subtlety is the part that matters here: the mark has to be set from
**both** paths a subterm can reach a node - the asynchronous apply *and* the
synchronous party modify of the fan-out stage. At the `half` level a given
peer receives any particular subterm through exactly one of the two, so
marking only the apply path leaves permanent holes that stall everything
behind them. The two paths of the stage list are not alternatives inside one
node's bookkeeping; they are two doors into the same ledger.

Per-row ordering - waiting only on what actually conflicts, which would allow
more parallelism - is deliberately not attempted, and is **design**.

## Per statement, per transaction

The numbers. All of them come from the project's three-node rig: 1 Gb/s NICs,
ICMP round-trip time 0.75 ms, `pgbench` write-only at concurrency 1, every run
from a wiped cluster WAL with a synchronised restart, a fresh leader election
and a verified-converged resync, on hardware whose capacity index is
`peak_tflops = 0.2176` - the full rig table is in chapter 01 and is not
repeated here. Two sessions are involved: the decomposition round with the
leader on a *remote* node, and a later round with the leader *local*. Absolute
figures differ between them for that reason alone, which is the subject of
chapter 18. One configuration label needs a caveat: the runs are written
`wal=half`, and that field was measured inert - chapter 01 records it as **not
built**, so these are `nodes=0` and `nodes=half` with the WAL setting ignored.

Per write statement on the origin, in milliseconds:

| stage | `nodes=0` | `nodes=half`, local leader | `nodes=half`, remote leader |
|---|---|---|---|
| **`cluster_save` total** | **0.16** | **3.26** | **5.44** |
| - checkin | 0.12 | 0.27 | **2.50** |
| - `set_data` | 0.03 | 0.04 | 0.28 |
| - fan-out | 0.00 | 2.95 | 2.64 |
| `cluster_prepare`, per transaction | 0.00 | 3.62 | 3.05 |
| `cluster_complete`, per transaction | 0.09 | 4.10 | 5.11 |

Read the rows, not the totals, and three things come out of it.

**The checkin row is the one that moves.** 0.12 to 2.50 ms - a factor of 20 -
and nothing else in the table changes nearly as much between the two
`nodes=half` columns. That row is chapter 12's three prices, and it is the
only row a deployment decision can change by that much.

**The fan-out does not care where the leader is.** 2.95 against 2.64 ms:
within the noise of two different sessions. It is paid to the party, and the
party is remote in both.

**`nodes=0` pays for exactly one thing.** 0.12 ms of checkin and nothing else
remote - no fan-out, no prepare, no party. With a local leader, the
`nodes=half` transaction is down to four remote round trips: two fan-outs,
prepare and commit, about 13.6 ms of the 18.3 measured. `nodes=0` has none.

*Example: `ex/p1/14-statements-not-transactions/`.*

## What the origin waits for

The same transaction seen from the other direction: not what each stage cost,
but what the client blocked on and what the remote nodes report having
actually spent. Two statements in one transaction, the remote-leader session,
in milliseconds:

| | `nodes=half` | `nodes=0` |
|---|---|---|
| checkin | 4.48 | 4.34 |
| modify | 6.86 | 0.02 |
| `PREPARE` | 3.05 | 0.14 (both XA stages) |
| `COMMIT` | 5.11 | - |
| **what the origin waited** | **19.50** | **4.50** |
| what the remote nodes worked | 11.20 | 1.54 |
| **the gap** | **8.30 = 34%** | **2.96 = 34%** |

The gap is the same percentage in both, and that is the finding: it tracks
round-trip count and nothing else - six crossings against two. Chapter 01
decomposes one crossing into wire, async stack and protobuf; what this table
adds is which stages the six are spent in.

Three readings worth making:

- **Checkin costs the same in both configurations** (4.48 and 4.34 ms),
  because it is the same single round trip per statement either way. In
  `nodes=half` it is 19% of the transaction; in `nodes=0` it is essentially
  the whole of it.
- **`modify` is 6.86 ms against 0.02.** The fan-out *is* the difference
  between the two consistency levels. Everything else is a rounding
  difference.
- **`COMMIT` costs more than `PREPARE`** - 5.11 against 3.05 - because
  completion both finishes the prepared transactions and closes the
  transaction's bookkeeping, where prepare only asks.

For the comparison that frames all of it: PostgreSQL's own synchronous
replication does the same durability job in **one** round trip, and ships to
both standbys in parallel, which is why one standby (4.03 ms) and two
(4.15 ms) are nearly identical. Six crossings to one, and 5.7 times the
latency; the ratio of round trips predicts the ratio of latencies almost
exactly.

<figure>
<img src="/cap/img/p1-14-waits-vs-work.svg" alt="the 19.50 of waiting against the 11.20 of work as two stacked bars, with the 8.30 gap labelled">
<figcaption><b>Figure 1.14.3.</b>
The 19.50 of waiting against the 11.20 of work as two stacked bars, with the
8.30 gap labelled.
</figcaption>
</figure>

## The local share nobody counts

One item in the bill crosses no network at all, and it is bigger than every
serialization cost in the chapter put together.

Measured with propagation switched off entirely, so that only the local path
runs, the trigger's own cost is **four unix-socket gRPC calls per transaction
at about 415 µs each**. One call, in microseconds:

| | |
|---|---|
| lock | 0.15 |
| setup | 7.9 |
| **the call itself** | **415** |
| post-processing | 1.3 |
| protobuf codec | 8.0 |
| **total** | **430** |

**96% of it is inside libcurl's `curl_easy_perform`** - about eleven syscalls
per call, a reuse-check preamble that asks the socket's own name twice and
polls it twice, and a split send for HTTP/2 headers and then data. gRPC over
HTTP/2 is a heavy way to say something to a daemon on the same machine over a
unix socket.

Set the two serialization numbers side by side, because the contrast is the
point. On the wire, protobuf is 0.0022 ms for all four operations of a round
trip - 0.15% of a hop, a rounding error the project measured directly on a
149-byte row message rather than assuming. On the local socket, the transport
around an equally small message is 415 µs. The expensive part of talking to
your own daemon is not the format; it is the protocol stack wrapped around it.

Four calls at 415 µs is about 1.7 ms per transaction, which is 7% of the
23.6 ms `nodes=half` transaction and 20% of the 8.3 ms `nodes=0` one - and
100% of what a single-node install with propagation off would pay. It is also
the one item on the bill that no network, no placement and no consistency
setting can reduce, which makes it the most interesting line in the table for
anyone deciding what to work on next.

*Example: `ex/p1/14-local-socket-cost/`.*

<figure>
<img src="/cap/img/p1-14-local-vs-wire.svg" alt="415 µs of local socket against 0.0022 ms of protobuf, to scale, which is the only way that contrast is legible">
<figcaption><b>Figure 1.14.4.</b>
415 µs of local socket against 0.0022 ms of protobuf, to scale, which is the
only way that contrast is legible.
</figcaption>
</figure>

## What the accounting says to do

The bill is only worth itemising if it changes decisions. Four follow from it,
in the order of what they return:

| Do this | Because | Where |
|---|---|---|
| Make transactions entity-shaped, not statement-shaped | cost is ~11 ms fixed plus ~10.7 ms per statement, so one statement added costs nearly as much as the entire two-phase commit | chapter 19 |
| Put the leader where the writes are | checkin falls from 2.50 to 0.12-0.27 ms per statement, and the transaction from six remote round trips to four | chapter 18 |
| Take a lease instead of asking per statement | the same round trip amortised into a local increment: 2,500 µs to 650 | chapter 18 |
| Choose the level per table, and mean `nodes=0` where it is allowed | 0.16 ms of stage cost against 3.26 or 5.44 | chapter 17 |
| **Do not buy a faster network first** | half of every hop is this process's own async stack, so removing the wire entirely is worth about 19% - the arithmetic is chapter 01's | chapter 01 |

Notice what is absent from that list: making the protocol more efficient on
the wire. It was measured, it is a rounding error, and the project says so
about its own code. Chapter 01's rule again - the measurement decides, and it
decided against the optimisation that would have been most fun to write.

## Where the argument fails

**Concurrency 1.** Every figure above is a single client. A real workload has
many, and what queues behind the one serialized counter of chapter 12 at
concurrency 8 or 80 is not derivable from these numbers. The throughput
figures at higher concurrency exist - chapter 01 carries some - but this
chapter's decomposition does not.

**Two sessions, one table.** The stage table's second and third columns come
from different runs, so the difference between them is a deployment change
*and* a session difference. The checkin row is a factor of 20 and survives
that caveat easily; the 2.95-against-2.64 fan-out difference does not mean
anything.

**The rig's network is poor.** 0.75 ms ICMP round-trip time on gigabit is four
to eight times worse than a healthy LAN, which the test report flags about
itself. Every absolute number here is therefore pessimistic in a way that the
*ratios* mostly survive, because the slow wire is paid by the baseline too.

**The local share was measured with propagation off.** 415 µs a call is the
local path in isolation. Under load, with the daemon also fanning out and
applying, it is not obviously the same number.

**One label is wrong on purpose.** The configurations say `wal=half`, and that
field does nothing. The numbers are real; the label is the project's own, and
chapter 16 is where the configuration surface gets told honestly.

## What follows

Writes are accounted for; reads are not. Chapter 15 takes the other path - what
a read costs, what "eventual on read" actually means at the client, and why
the cheapest read in this book is cheaper than a single-node PostgreSQL's.
Chapters 16 and 17 then turn the levels this chapter kept referring to into
the configuration surface they are, with the per-table choice stated as a
decision procedure rather than a setting.

## Examples

Two need a cluster and are **illustrative**; two are **simulations** that ran,
with their output in their `README.md`. One of those two also measures the
machine it runs on, which is not the product and says so. `ex/README.md`
defines the classes.

- `ex/p1/14-one-write-traced/` - three of the five stages turn out to be
  observable on a party member with **nothing but standard PostgreSQL**,
  because the prepare stage is PostgreSQL's own two-phase commit: a row appears
  in `pg_prepared_xacts`, and then it goes away. The fan-out shows as the value
  becoming visible to the applying node's own open transaction. So the trace is
  an edge-triggered watcher on every node, merged into one log - and it has an
  honest hole in the middle, because checkin and `set_data` are invisible to
  SQL. The hole has a measured width rather than a guess: what the client
  waited, minus what the watchers saw. Clock offsets are printed first, with
  error bars, and deliberately **not** applied, because correcting by an
  estimate hides how big the estimate is.
- `ex/p1/14-statements-not-transactions/` - the audit this chapter invites,
  since the same model appears twice from different directions. The
  per-statement figure is solid: 10.69 ms from chapter 24's three points by
  least squares, 10.69 from the first-to-last slope, against the published
  10.7. The intercept is not. Neither reading gives 11 - they give 12.0 and
  14.0 - while chapter 24's own description of the fixed part, the two phases,
  is 8.16 ms in the table above. 11 sits between them, which is a reasonable
  thing for a **planning figure** to do and is worth labelling as one. And the
  conclusion survives all of it: a statement added costs between two fifths and
  the whole of the two-phase commit under every set of numbers in the book, so
  the advice never needed the intercept. The stage sums also cross-check the
  end-to-end measurement to 2.4%.
- `ex/p1/14-value-not-delta/` - the chapter calls this a correctness fact no
  timing will show, and `VERIFY.md` has it as **asserted**, so the useful thing
  is a way to check it. Reading 70 everywhere proves nothing - a delta-shipping
  system would produce that too - so the second statement writes
  `clock_timestamp()` and `inet_server_addr()` into the row. Those are
  evaluated where the statement runs. Identical on every node means the image
  was shipped; different per node means each node evaluated for itself. One
  query, two designs told apart. Then a `test_decoding` slot on a *receiving*
  node, and then the part that catches a real misreading: `yt_cluster.delta`
  changes the refusal from `55409` to `40001` and leaves the change stream
  untouched, which makes it a **promise** rather than a mechanism.
- `ex/p1/14-local-socket-cost/` - the chapter's figures checked against each
  other, and three things they say that it does not. 96% inside libcurl is
  **not** 96% in syscalls: 415 µs across about eleven of them is 37.7 µs each,
  and a syscall costs about one, so the thing to remove is a protocol and not a
  system call. The codec is 0.55 µs per operation on the wire and 8.0 µs inside
  a local call, a factor of fifteen for nominally the same encoding - and the
  one measurement taken on the authoring machine bears on it: a loopback round
  trip over a binary encode gives about 790x, the rig's local call over its
  *wire* codec 755x, and over its *local* codec only 52x. Two unrelated
  machines agree and the odd figure is the 8.0 µs, which is probably measuring
  more than encoding. Calling the protobuf figure 0.15% of a hop also pins a
  hop at 1.47 ms against an ICMP round trip of 0.75.

## Sources

- `yt-cluster-lite/tests/cluster-test1.md` §Why: round-trip count, not any single
  slow component - the per-transaction wait-and-work breakdown for both
  configurations, the 34% gap, the six round trips, the per-statement scaling,
  the PostgreSQL one-round-trip comparison with one and two standbys, and
  §The local (non-network) share for the four unix-socket calls and where
  their time goes.
- `yt-cluster-lite/tests/cluster-test3.md` §Where the time goes - the per-stage
  table with a local leader, the three checkin prices, and the four remaining
  round trips; §Findings and fixes for the ordering defect, its arithmetic and
  the high-water-mark fix, and for the inert WAL field.
- Chapter 01 - the rig table, the capacity index, the per-hop decomposition
  and the network-purchase arithmetic, none of which is repeated here.
- The project's own serialization benchmark - the per-message encode and decode
  costs, cited for the fact that serialization was measured rather than
  assumed.

<!-- nav -->
*[&larr; 1.13 Roster, membership, rank](13-roster-membership-rank.md) &middot; [up: Part 1](00-part.md) &middot; [1.15 The read path, and what 'eventual on read' costs &rarr;](15-the-read-path-and-what-eventual-on-read-costs.md)*
<!-- /nav -->
