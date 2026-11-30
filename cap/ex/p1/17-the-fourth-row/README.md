# 17-the-fourth-row - what one column costs

**Class: Simulated** - `cost.py` is a self-contained program, no cluster, run
on the authoring machine, and the output below is its real output. Every
number entering it is published in this book. `measure.sh` and the three
pgbench scripts need a cluster, were **not run**, and show no output.
**Requires:** Python 3 for `cost.py`. `measure.sh` needs a cluster node,
`pgbench`, and two encoded levels from the operator tool - `CFG_ZERO` for
`nodes` count 0 with sequential consistency off, and `CFG_ONE_SC` for `nodes`
count 1 with it on.

**Chapter:** 1.17, *Choosing a level per table*
**Supports:** §The rule the procedure cannot express, and must - the
transaction table, and specifically its fourth row: *sign in, and touch
`accounts.last_seen`* runs at `nodes` 1 with sequential consistency on, so
"the session row has just become an expensive write". The chapter calls that
row the one to put on a wall and then declines to price it, because the cost
of `nodes` count 1 "is not measured anywhere in this book".

## What it shows

**The inference the chapter names and leaves undone, with its bounds.** The
party shrinks from a majority to one peer, so the party stages - fan-out,
prepare, complete - get smaller, and nothing in the book says by how much.
Two models bracket it: either those stages are one hop deep and one peer
costs what several do, or their cost is proportional to the peers and one peer
costs half of two. On the lab the stage table comes from, that puts `nodes`
count 1 between **12.922 and 18.257 ms**.

**And then the number for the wall.** Stamping one last-seen column makes a
sign-in cost between **14.7 and 21.5 ms instead of 2.577** - a factor of
**5.7 to 8.3**. As throughput, which is how it gets noticed: 388 sign-ins per
second per connection becomes 46 to 68. Nothing about the session row changed
and nothing about its configuration changed.

**One free cross-check fell out of it.** `1000 / 2.577 = 388.05` against a
published 388.0 tps, so chapter 01's latency and throughput columns are
reciprocals of each other to three figures at c=1 - they came from one run
rather than from two.

**And one honest flag.** The stage table is per write statement *on the
origin* and does not sum to chapter 01's end-to-end figures: one statement's
stages come to 10.98 ms against a measured 18.257, which would need about
three write statements in that pgbench transaction to reconcile, and how many
it had is not published. So `cost.py` works in **differences from a measured
point** rather than in sums - it takes the 18.257, removes the party stages
and puts back a smaller party. `ex/p1/14-statements-not-transactions` found
the same stage sums agreeing to 2.4% for the remote-leader two-statement
case, so the table is sound; it is the statement count behind 18.257 that is
unknown.

## `cost.py`, as run

```

==========================================================================
PART 1 - where `nodes` count 1 sits, and why nobody knows
==========================================================================

On the three-node lab these figures come from, `nodes` count 1
and `half` may be the same party. `half` is 'a majority of the
cluster's followers': with two followers that reads as two, and
`all`'s floor is 'a majority of the node set', which reads as the
origin plus one. The two sentences do not have to agree and on
three nodes they do not, so count 1 is somewhere in here:

    nodes=0, measured                               2.577 ms
    nodes count 1                                       ?
    nodes=half, measured                           18.257 ms

The stage table is what narrows it. At `half` with a local
leader, the stages whose cost depends on the party are:

    fan-out                            2.95 ms  per statement
    prepare                            3.62 ms  per transaction
    complete                           4.10 ms  per transaction
                                      10.67 ms

and the stages that do NOT depend on the party - checkin at
0.27 ms and set_data at 0.04 - are the leader's business, which
chapter 18 is about and this file holds fixed.

  model                                                            count 1
  party addressed in parallel - one peer costs what a majority c 18.257 ms
  cost proportional to peers - one peer costs half of two        12.922 ms

  So: `nodes` count 1 is between 12.922 and 18.257 ms on this lab,
  which is a bracket and not a number. The chapter said as much;
  this is the bracket it implies.

==========================================================================
PART 2 - the fourth row, priced in both models
==========================================================================

A sign-in writes one row to `sessions`, at `nodes=0`.
A sign-in that also stamps `accounts.last_seen` writes two rows,
and the transaction runs at the stronger level - `accounts`'s.

                                                  one stmt two stmts
  sessions alone, nodes=0, measured                  2.577         -

  party addressed in parallel - one peer costs what a majority costs
    sign-in at nodes count 1                        18.257    21.517
    against the unstamped sign-in                               8.35x

  cost proportional to peers - one peer costs half of two
    sign-in at nodes count 1                        12.922    14.707
    against the unstamped sign-in                               5.71x

  THE NUMBER FOR THE WALL:

    stamping one last-seen column makes a sign-in cost between
    14.7 and 21.5 ms instead of 2.577 - a factor of 5.7 to 8.3.

==========================================================================
PART 3 - the same thing as throughput, which is how it is noticed
==========================================================================

Latency is what the arithmetic produces and throughput is what
an operator sees. At c=1, one connection's rate is 1000/latency:

                                                        ms       tps
    sign-in, sessions alone                          2.577     388.0
    sign-in, stamped, cheaper model                   14.7      68.0
    sign-in, stamped, dearer model                    21.5      46.5

    the measured nodes=0 figure for reference  388.0 tps

  1000 / 2.577 = 388.05 against a measured 388.0 tps, which is a free
  cross-check on the inputs: at c=1 the two published columns are
  reciprocals of each other to three figures, so they came from
  one run and not from two.

  A sign-in path that served 388 sign-ins per second per
  connection serves 46 to 68 after one column is added to the
  transaction. Nothing about the session row changed. Nothing
  about its configuration changed. The chapter's fix is the only
  one available: stop writing the two tables in one transaction.

==========================================================================
PART 4 - what this is not
==========================================================================

The stage table is per write statement ON THE ORIGIN, and it does
not sum to chapter 01's end-to-end figures. At the local leader,
one statement's stages come to 10.98 ms against a measured 18.257 -
which would need about three write statements in that pgbench
transaction to reconcile, and how many it had is not published.
ex/p1/14-statements-not-transactions found the same sums agreeing
to 2.4%% for the remote-leader two-statement case, so the stage
table is sound; it is the statement count behind 18.257 that is
unknown.

This file therefore works in DIFFERENCES from a measured point,
not in sums: it takes the measured 18.257 ms, removes the party
stages, and puts back a smaller party. That is the narrowest
arithmetic that answers the question, and it still rests on
whether the party stages scale with the number of peers, which
is why both answers are printed instead of one.

What survives all of it: the ratio. The cheaper model, the dearer
model, and anything between them put the stamped sign-in at
6 times the cost of the plain one or more. The fourth row does
not need the bracket to be narrowed to be worth a wall.

all assertions passed

```

## How to run it

```sh
python3 cost.py                    # needs nothing

export NODE=host-a
export PGDATABASE=... PGUSER=...
export CFG_ZERO=... CFG_ONE_SC=...
./measure.sh                       # T=60 ./measure.sh for tighter figures
```

## What to look for

- **The ratio, not the bracket.** The bracket is 12.9 to 18.3 ms wide because
  a published figure is missing; the ratio is 5.7 to 8.3 under both ends of
  it, and the chapter's wall does not need the bracket narrowed to be earned.
- **`measure.sh`'s verdict says whether the measured ratio lands inside the
  predicted bracket**, and has a middle band for *outside the bracket but the
  same story*. That middle band is where a real cluster will usually land, and
  it is not a failure of either the arithmetic or the chapter.
- **The split script is the one to show a colleague.** It holds both writes,
  so it is not a measurement of doing less work - it is the same work in two
  transactions, which is the fix the chapter names. If split comes out close
  to stamped, the fix is not worth the lost atomicity on that cluster, and
  that is worth knowing as well.
- **The trade in the split script is stated rather than skipped.** If the
  second transaction fails, a client is signed in whose account was not
  stamped. For a last-seen time that is the right trade; the point is that it
  *is* a trade and somebody has to make it.
- **The setup block prints both levels as they are in effect, before any
  measurement.** If they come back the same, the run has nothing to say, and
  `ex/p1/16-levels-side-by-side/written-vs-effective.sql` is the file to go to
  rather than the numbers.
- **The failure notes name a specific second suspect**: `accounts` with
  sequential consistency *off* and a merge rule configured can take the merge
  path, which is a different price and a different guarantee. A ratio near 1.0
  usually means the two tables are at the same level.

## What it cannot show

- **`measure.sh` was not run.** The authoring machine has no cluster, no
  PostgreSQL and no `pgbench`. Only `cost.py` ran.
- **`cost.py` measures nothing**, and the bracket is not a measurement that
  got wider. It is two models of an unpublished behaviour, and if the party
  stages scale some other way - with the logarithm of the party, with the
  slowest peer only - the bracket is wrong in a way nothing here would catch.
  What makes it usable is that both ends give the same advice.
- **It cannot say what `nodes` count 1 costs on three nodes**, because the
  book's two sentences about `half` and `all` do not agree on three nodes:
  "a majority of the cluster's followers" reads as two of two, while `all`'s
  floor of "a majority of the node set" reads as the origin plus one. The file
  says so instead of picking.
- **Two write statements are assumed in the stamped transaction.** An ORM that
  also reads the account row, or writes a second column separately, makes it
  three or four, and chapter 14's per-statement figure is about 10.7 ms each
  at a majority. The failure notes list that first.
- **c=1**, as everywhere in this chapter's examples, to match the price list.
- It says nothing about whether stamping `last_seen` is a good idea. The
  chapter's position is narrower and is about where the write goes: the fix is
  not a configuration change.

## Source

§The rule the procedure cannot express, and must is the chapter's own,
including the transaction table, the fourth row, the wall, the fix, and the
statement that the cost of `nodes` count 1 is not measured anywhere in this
book - which this directory treats as an invitation to bracket rather than as
a gap to fill. The stage table - checkin 0.27, `set_data` 0.04, fan-out 2.95
per statement, prepare 3.62 and complete 4.10 per transaction at the local
leader, and the `nodes=0` column beside them - is chapter 14's. The end-to-end
2.577 and 18.257 ms and the 388.0 tps are chapter 01's measured round. The
2.4% stage-sum agreement is `ex/p1/14-statements-not-transactions`. The two
party models, the bracket, the throughput restatement and the reciprocal
cross-check are written for the book and are **derived** rather than measured.
