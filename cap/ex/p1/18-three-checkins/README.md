# 18-three-checkins - what the three prices explain, and what they do not

**Class: Simulated** - `prices.py` is a self-contained program, no cluster, no
database, run on the authoring machine, and the output below is its real
output. Every number entering it is published in this book; the arithmetic and
the differences are the only new things. `measure.sh` and the three pgbench
scripts were **not run** and show no output.
**Requires:** Python 3 for `prices.py`. `measure.sh` needs a cluster of three
or more nodes, `pgbench`, an operator who can move leadership, and two encoded
levels from the operator tool in `CFG_HALF` and `CFG_HALF_LEASE`. Hosts come
from `NODES` in the environment.

**Chapter:** 1.18, *Speedup: local leader, node 0, cluster WAL, HPC*
**Supports:** §Three prices for one check-in - the table of three leader
placements - and §Where the argument fails, whose first paragraph is "the three
prices come from two sessions, and only one column travels".

## What it shows

The chapter's caution is right and is weaker than the facts support. It says
the transaction totals come from two sessions and must not be averaged. True.
But the three rows of the *first* session cannot be reconciled with each other
either, under the one model their own check-in column invites - and that is a
finding about the table rather than about the sessions.

Four things came out of it, in rising order of interest.

**The easy ones first, because they hold.** The latency and throughput columns
are the same measurement twice: 1000 / ms reproduces the tps column to 0.11%,
so both came from one run. The published gains reproduce exactly: +43.2% and
+28.6% against a stated +43% and +29%. Chapter 17 found the same thing about
chapter 01's table, and two tables built the same way are easier to trust
together.

**Which PostgreSQL the percentages are against.** The chapter says the leader
move takes the cluster from 18% to 26% of PostgreSQL's own
synchronous-replication throughput, without saying whose PostgreSQL. Solving
for it from each percentage gives **240.6 and 238.5 tps** - one number, to
0.9%, which is a good sign about the two percentages. It is **5.6% above**
chapter 01's independently measured 226.8 tps, which for this book counts as
agreement between two sessions. The practical consequence is for the reader:
divide by chapter 01's number instead and you get **19% and 27%**, not 18% and
26%. The percentages are session A's, against session A's own baseline, and
are not a figure to carry to another rig.

**The model that does not fit, which is the finding.** The check-in happens
once per *write statement*; everything else in a transaction happens once per
*transaction*. So if moving the leader changes nothing but the check-in, then
`total = fixed + s x checkin` for a transaction of s write statements, and any
two of the three rows give s. Three rows give three estimates of one number:

| pair | d total | d check-in | implies s |
|---|---|---|---|
| remote -> lease | 2.30 ms | 1.850 ms | 1.24 |
| remote -> local | 6.93 ms | 2.288 ms | 3.03 |
| lease -> local | 4.63 ms | 0.438 ms | 10.57 |

**8.5x apart**, which is not noise. The model is wrong, and the direction says
something: the lease row saves *less* of the transaction than its check-in
column suggests - a lease is granted, acknowledged in the background and
checked against on every write, none of which is free - and the local-leader
row saves *more*. Taking the widest pair as the estimate, s = 3.03, about three
write statements, and then the lease-to-local gain splits into **1.33 ms the
check-in explains and 3.30 ms it does not**. That residual is 24% of the 13.6
ms the second session attributes to four remote round trips, which is where
there is room for it. What is *not* claimed is that the residual **is** part of
those trips: the leader is also a party member, so a fan-out, a prepare or a
commit becoming an in-process call is the obvious candidate, and nothing
published says so.

**What is left to win, with a number.** With the leader local the check-in is
0.212 ms per statement, so three statements cost 0.642 ms of a 16.14 ms
transaction. A *free* check-in - not a faster one, a free one - would buy
**+4.1%**. That is the entire remaining budget on this axis, and it is the
chapter's own closing point ("nothing here removes the four round trips") with
a ceiling attached. Beside it, the configuration that removes the trips rather
than the check-in is **+608%**, and chapter 16 insists that one is a different
promise and not a speedup. The chapter's whole argument fits on one screen:
+4.1% from tuning, +608% from changing what you promise.

And one cross-check that went better than expected. The chapter says the
check-in column is the one that travels between sessions. It travels further
than that: chapter 14's stage table and session A give the **same 2.50 ms** for
a remote check-in, from two documents; and chapter 12's published 120-270 µs
range for a local counter turns out to be chapter 14's own two local figures,
endpoint for endpoint - `nodes=0` at 120 and `half` with a local leader at 270 -
with session A's independent 212 µs landing 61% of the way up it. So a local
check-in is a band rather than a figure, and it is wide because the same
counter really does cost more at `half` than at `nodes=0` on the same node.

## `prices.py`, as run

```

==========================================================================
1. the two columns that are each other
==========================================================================

A latency column and a throughput column measured in the same run are
the same number twice. If they are, 1000 / ms is tps, and the check
costs nothing to make.

  placement                      tx ms       tps   1000/ms     diff
  ------------------------------------------------------------------
  remote leader, no lease        23.07      43.3     43.35    0.11%
  remote leader, with lease      20.77      48.2     48.15    0.11%
  local leader (node1)           16.14      62.0     61.96    0.07%

  worst disagreement: 0.11%

  So the two columns come from one run and not from two. That is worth
  one line because chapter 17's own cross-check on chapter 01 found
  the same thing (1000 / 2.577 = 388.05 against a published 388.0),
  and two tables built the same way are easier to trust together.

==========================================================================
2. the published gains
==========================================================================

  local vs remote     43.3 ->   62.0 tps    +43.2%  published +43%
  local vs lease      48.2 ->   62.0 tps    +28.6%  published +29%

  Both reproduce to the rounding. Nothing surprising, which is the
  point: this is the part of the chapter that is arithmetic.

==========================================================================
3. which PostgreSQL the percentages are against
==========================================================================

The chapter says the move takes the cluster from 18% to 26% of
PostgreSQL's own synchronous-replication throughput. It does not say
which PostgreSQL. Solving for it twice should give one number.

  from 18% and 43.3 tps:     240.6 tps
  from 26% and 62.0 tps:     238.5 tps
  mean                        239.5 tps  (spread 0.9%)

  chapter 01's measured PostgreSQL sync rep to two standbys:
                              226.8 tps  at 4.410 ms
  session A's own baseline is +5.6% of that.

  Two consequences, one reassuring and one practical.

  Reassuring: two independent sessions measured the same PostgreSQL
  configuration within 6%, which for this book is agreement.

  Practical: a reader who divides by chapter 01's number instead gets
  19% and 27%, not 18% and 26%:
    43.3 / 226.8 = 19.1%
    62.0 / 226.8 = 27.3%
  The percentages are session A's, against session A's baseline. They
  are not a figure to carry to another rig.

==========================================================================
4. the model that does not fit - and this is the finding
==========================================================================

The check-in happens once per WRITE STATEMENT. So if the leader move
changes nothing but the check-in, then for a transaction of s write
statements

    total = fixed + s * checkin

and any two rows give s. Three rows give three estimates of one
number, which is a test rather than a calculation.

  pair                                d total  d checkin implies s
  ----------------------------------------------------------------
  remote -> lease                        2.30      1.850     1.24
  remote -> local                        6.93      2.288     3.03
  lease -> local                         4.63      0.438    10.57

  three estimates of one quantity: 1.24, 3.03, 10.57
  ratio of largest to smallest:    8.5x

  An 8x disagreement is not noise. The model is wrong, and the way it
  is wrong says something:

  * The LEASE row saves less of the transaction than its check-in
    column suggests. A lease is not free - it is granted, it is
    acknowledged in the background, and every write is checked
    against what it covers. The check-in falls to 26% of remote
    and the transaction falls by 10.0%.
  * The LOCAL LEADER row saves more. Going lease -> local would need
    a 10.6-statement transaction to be check-in alone.

  Take the widest pair - remote to local, the largest signal - as the
  estimate: s = 3.03, so about three write statements, which is what
  a transaction that posts to two tables and stamps a third looks
  like. Then the lease -> local gain splits:

    measured gain                       4.63 ms
    explained by the check-in           1.33 ms  (3.03 x 0.438)
    residual                            3.30 ms  (71% of the gain)

  3.30 ms of the local leader's win is not the check-in.
  Session B accounts for 13.6 ms of an 18.257 ms transaction as four
  remote round trips - two fan-outs, a prepare and a commit - so there
  is room for it there: the residual is 24% of that 13.6 ms.

  What is NOT claimed: that the residual IS part of those four trips.
  The leader is also a party member, so a local leader plausibly makes
  part of a fan-out, a prepare or a commit in-process - but nothing
  published says so, and the two sessions are different runs. This is
  a residual with a size and a plausible home, not a mechanism.

==========================================================================
5. what is left to win on the check-in
==========================================================================

  With the leader local the check-in costs 0.212 ms per statement,
  so 3.03 statements cost 0.642 ms of a 16.14 ms transaction: 4.0%.

  A free check-in - not a faster one, a free one - would give:
    16.14 ms -> 15.50 ms,  62.0 -> 64.5 tps,  +4.1%

  That is the whole remaining budget on this axis. The check-in is
  finished as a target once the leader is local, which is the
  chapter's own closing point - nothing here removes the four round
  trips - with a number attached: +4.1% is the ceiling.

  For comparison, the configuration that removes the round trips
  rather than the check-in:
    18.257 ms -> 2.577 ms,  +608%   (half -> nodes=0, session B)
  which chapter 16 insists is a different guarantee and not a
  speedup. The two lines above are the chapter's argument in one
  screen: +4.1% from tuning, +608% from changing the promise.

==========================================================================
6. three documents on the cost of one counter
==========================================================================

The check-in column is the one the chapter says travels between
sessions. It does, and further than the chapter claims.

  remote leader, chapter 14's stage table     2.50 ms
  remote leader, session A                    2.50 ms
  -> the same figure, from two documents.

  And the local case, where the range comes from:
    chapter 14, nodes=0                      120 us
    chapter 14, half with a local leader     270 us
    chapter 12's published range             120-270 us
    session A, local leader                  212 us

  Chapter 12's range IS chapter 14's two local figures, endpoint for
  endpoint. Session A's independent 212 us lands 61% of the way up
  it. So a local check-in is a 120-270 us band and not a figure, and
  the band is wide because the quantity really does vary that much -
  the same counter costs more at `half` than at `nodes=0` on the same
  node, which is the party's bookkeeping and not the counter.

  The remote check-in against a bare hop:
    chapter 01, one hop's transport           1.46 ms
      of which wire 0.76, async stack 0.70
    the remote check-in                       2.50 ms
    difference                                1.04 ms

  So 42% of a remote check-in is not the round trip. Chapter 18's
  rig has 0.75 ms between nodes, close to chapter 01's 0.76 ms wire,
  and the remaining 1.04 ms is the leader's own work and whatever
  queues in front of it. Buying a faster network buys the 0.76.

==========================================================================
7. what to measure to settle part 4
==========================================================================

One run would close it, and measure.sh beside this file is that run:
the three placements again, on one rig, in one session, with the
statement count SET rather than solved for - one, two and three write
statements, nine points, a line through each placement's three.

  the slope      is the per-statement cost, and the check-in is in it
  the intercept  is the per-transaction cost, and it is not

So the residual becomes a yes or a no rather than an inference:

  intercept flat across the three placements
        the 3.30 ms was an artifact of comparing two sessions, and the
        check-in column explains the published table once s is known
  intercept falls when the leader becomes local
        a local leader is cheapening something charged once per
        transaction - a fan-out, a prepare or a commit becoming an
        in-process call - and the chapter is understating its own
        best lever: it sells the move as a cheaper check-in, and it
        would also be a cheaper commit

Until then the chapter is right to publish the check-in column and
warn about the totals - and the warning is stronger than it looks,
because the totals do not merely come from different runs, they are
mutually inconsistent under the model the check-in column invites.

all assertions hold.
```

## How to run it

```sh
python3 prices.py                  # no arguments, no dependencies

export NODES="origin-host other-host third-host"   # the origin first
export PGDATABASE=... PGUSER=...
export CFG_HALF=... CFG_HALF_LEASE=...
./measure.sh                       # a cluster, pgbench, and leadership
```

## What to look for

- **Part 4 is the file.** Everything before it reproduces published
  arithmetic, which is worth doing and is not news. Part 4 is where three
  measurements of one quantity disagree 8.5-fold, and the only way to get
  that is to write the model down.
- **The residual has a size, not a cause.** 3.30 ms. The file says twice that
  it is not claiming a mechanism, because a local leader plausibly cheapens
  several things at once and the two sessions are different runs.
- **`measure.sh` is built to settle it, and says which answer is which.**
  Three statement counts at each placement, nine points, a line through each
  placement's three. The slope carries the check-in; the intercept does not.
  An intercept that falls when the leader becomes local is the residual found
  rather than inferred - and would mean the chapter undersells its own best
  lever, because it sells the move as a cheaper check-in and it would also be
  a cheaper commit.
- **The middle row of `measure.sh` is the weak one, and the script says so in
  capitals.** Nothing in the book documents a read surface for the leader's
  lease registry, so a run where the heuristic never fired looks exactly like
  placement 1 repeated. Three identical slopes have either disproved the
  check-in column or failed to arm a lease, and the output cannot tell.
- **`tx1.sql` explains why the three keys are distinct.** Writing one key
  three times in one transaction measures contention with the transaction's
  own earlier subterm, which is a different question.

## What it cannot show

- **`prices.py` measures nothing.** It is arithmetic over published numbers,
  and every input is cited at the top of the file. If a figure in the chapter
  is wrong, this file is wrong in the same direction and will not notice.
- **s = 3.03 is solved for, not observed.** The published table does not
  record the statement count, which is the whole problem; taking the widest
  pair as the estimate is a choice, and the other two pairs are what makes it
  necessary rather than arbitrary.
- **Nothing here was run against a cluster**, so the fork `measure.sh` sets up
  is still open. The authoring machine has no cluster, no PostgreSQL and no
  container runtime.
- **Three points leave one degree of freedom.** Enough for a slope and an
  intercept, not enough for curvature, and chapter 24's three points were not
  quite straight. If the per-statement cost is not constant the intercept
  absorbs the difference, so a moving intercept would have two candidate
  causes rather than one. Four or five statement counts separate them, and
  `measure.sh` says so rather than pretending three is sufficient.
- **The 12-second settling is taken on trust.** `measure.sh` waits 15 by
  default because the chapter measured about 12, and a measurement taken
  during an election would be a measurement of an election.
- **It says nothing about the lease under contention**, which the chapter
  itself records as absent from the test estate. `ex/p1/18-amend-rollback`
  prices the one decision inside the lease that *can* be reasoned about
  without a measurement.

## Source

The three placements with their transaction totals, throughputs and check-in
costs, the +43% and +29%, and the 18%-to-26% share are chapter 18's §Three
prices for one check-in, from `yt-cluster-lite/tests/cluster-test2.md`'s appendix.
The 18.257 ms at `half`, the four remote round trips and their 13.6 ms, and
the 2.577 ms at `nodes=0` are the same chapter's second session, from
`cluster-test3.md`. The stage table's check-in column - 0.12, 0.27 and 2.50 ms
- is chapter 14's. The 120-270 µs range is chapter 12's. PostgreSQL's 226.8
tps at 4.410 ms and the hop's 1.46 ms split into 0.76 wire and 0.70 stack are
chapter 01's. The lease's conditions, the per-table arming and the third
consistency level are chapter 18's §The lease, and what it refuses. The model,
the three estimates of s, the residual, the ceiling and the slope-intercept
design are this file's and are **derived**.
