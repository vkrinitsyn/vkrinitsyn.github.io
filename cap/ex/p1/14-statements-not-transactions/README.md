# 14-statements-not-transactions - the shape of the bill, re-derived

**Class: Simulated** - `fit.py` is a self-contained program, no cluster, run
on the authoring machine, and the output below is its real output. Every
number entering it is published in the book; the only new things are the fits
and the differences. `measure.sh` and the pgbench scripts beside it were
**not run** and show no output.
**Requires:** Python 3 for `fit.py`. `measure.sh` needs a cluster, `pgbench`,
and the encoded level from the operator tool.

**Chapter:** 1.14, *The write path, statement by statement*
**Supports:** §What the accounting says to do, first row - "cost is ~11 ms
fixed plus ~10.7 ms per statement, so one statement added costs nearly as much
as the entire two-phase commit" - and §Per statement, per transaction, whose
table is the same model from the other direction.

## What it does

Chapter 24 gives the three points the fit came from: 22.70 ms for one
statement, 39.31 for two, 44.08 for three, and says the fixed part is the two
phases. Chapter 14 reaches the same conclusion through its per-stage table,
where three stages are per statement and two are per transaction - which makes
that table a fixed-plus-variable model too. This program does both directions
and compares them.

A fit of three points is not much of a fit, and saying so is one of the
findings rather than an aside.

## The output

**Part 1 - the three points on their own:**

```
  statements    measured ms        marginal ms
           1          22.70                  -
           2          39.31              16.61
           3          44.08               4.77
```

**Part 2 - fits of them:**

```
                                       fixed ms    per statement
      least squares over all three        13.98            10.69
     first-to-last slope, then n=1        12.01            10.69
                      as published        11.00            10.70
```

**Part 3 - chapter 14's direction, the stages added up:**

```
         configuration       fixed ms   per statement ms     2 statements
               nodes=0           0.09               0.16             0.41
    half, local leader           7.72               3.26            14.24
   half, remote leader           8.16               5.44            19.04
```

The last column against the measurement: chapter 14 reports the origin waiting
**19.50 ms** for a two-statement transaction in the remote-leader session, and
the stages predict **19.04**, 2.4% low.

**Part 4 - the claim the advice actually rests on:**

```
                                     per stmt      the 2PC      ratio
             ch24, least squares        10.69        13.98      0.76x
              ch24, as published        10.70        11.00      0.97x
       ch14 stages, local leader         3.26         7.72      0.42x
      ch14 stages, remote leader         5.44         8.16      0.67x
```

## What to look for

- **The per-statement figure is the solid one: 10.69 ms, three ways.** Least
  squares over all three points and the first-to-last slope agree with each
  other and with the published 10.7. That is the coefficient the advice rests
  on and it is reproducible from the published points.
- **The intercept is not.** Neither reading of chapter 24's points gives 11:
  the slope-and-one-point reading gives 12.0, least squares 14.0, and both are
  above it, while chapter 24's own description of the fixed part - the two
  phases - is 8.16 ms in chapter 14's table, below it. 11 sits between those,
  which is a reasonable thing for a planning figure to do and is worth
  labelling as a planning figure rather than as either measurement. The claim
  is on `VERIFY.md`'s list as **measured, with the fit derived by the project**,
  and this is what checking it looks like.
- **The two marginal costs are 16.61 ms and 4.77 ms - a factor of 3.5 apart**,
  from one measurement each. A linear model has to average them. That is why
  `measure.sh` runs each point many times: the question the book cannot answer
  from three single runs is whether the second statement really costs three
  times the third, or whether one of those runs was noise.
- **The two directions agree on the conclusion and not on the scale.** Chapter
  24's points give 10.69 ms per statement; chapter 14's stages give 5.44 with a
  remote leader and 3.26 with a local one. A factor of two, and the chapter
  states the reason - two sessions, with absolute figures that differ for that
  reason alone, which is chapter 18's subject. What transfers between sessions
  is the comparison *inside* each.
- **Part 3's cross-check is the reassuring one.** Adding up the stages for two
  statements gives 19.04 ms against 19.50 measured. The per-stage table and the
  end-to-end measurement are consistent to 2.4%, which is worth knowing before
  trusting either.
- **Part 4 is the answer to "so does the advice survive".** It does, under
  every set of numbers in the book: a statement added costs between about two
  fifths and the whole of the two-phase commit. "Nearly as much as" is a fair
  way to say that. `nodes=0` is excluded on purpose - there is no two-phase
  commit at that level, so the ratio would be one rounding error over another.
- **So the lesson about the fit is a general one.** The intercept is the
  coefficient nobody should plan against, and the conclusion drawn from it does
  not depend on it. Three points cannot pin an intercept, and they did not need
  to.
- **Later note: the intercept was not unstable, it was condition-dependent.**
  `ex/p1/16-strongest-wins/predict.py` solves each measured round for its own
  fixed part and gets 7.567 ms with the leader local - near the 8.16 of the
  stage table above - and 12.910 with it remote, near the 12.01 and 13.98 this
  file fits from chapter 24's points. The two sets of numbers were measurements
  of two different conditions. The 5.343 ms between them sits inside the 4.50
  to 5.92 predicted by the checkin difference of 2.38 ms per statement plus the
  9-15% across-the-board offset chapter 01 records between the rounds. The
  published 11 ms sits between the two conditions because it spans both, which
  does not change what this file says about planning against it.

## What it cannot show

- **It measures nothing.** Every input is a figure published in chapters 14 and
  24, and the output is arithmetic over them. If one of those figures is wrong,
  this program is confidently wrong in the same direction - it is an audit of
  the book's internal consistency, not of the cluster.
- **`measure.sh` was not run**, and the authoring machine has no cluster, no
  `pgbench` and no PostgreSQL. It is the harness with the chapter's conditions
  written into its header, so that re-measuring is a matter of having a rig.
- **It cannot establish the conditions those conditions require.** The wipe of
  the cluster WAL, the synchronised restart, the fresh election and the
  verified-converged resync are the operator tool's, and the script prompts for
  them rather than doing them. Without that, the first point carries whatever
  catch-up was outstanding and the three are not comparable to each other -
  which matters more than matching the book's absolute numbers, since the
  entire output is a difference between the points.
- **Concurrency 1, in the book and in the harness.** What queues behind the one
  serialized subterm counter at concurrency 8 or 80 is not derivable from any
  of these numbers, and the chapter says so in its own §Where the argument
  fails.
- Three separate tables, one per statement, so that the statement count is the
  only thing varying. Four writes to one row would also vary the lock
  contention and the `version` inside the apply key, so the figures would not
  be measuring what their label says.
- It says nothing about the **local share** - the four unix-socket calls per
  transaction, about 1.7 ms, which is inside every one of these numbers and is
  the one item no level or placement reduces. `ex/p1/14-local-socket-cost` is
  that.

## Source

The three points, the published fit, the per-stage table, the 19.50 ms
two-statement transaction and the statement that the fixed part is the two
phases are all the book's own - chapter 14 §Per statement, per transaction and
§What the accounting says to do, chapter 24's cost-shape paragraph, and
`VERIFY.md`'s entry for that claim. The least-squares arithmetic, the marginal
costs, the stage sums and the ratio table are **derived** here. The pgbench
scripts and the conditions in `measure.sh` are written for the book from the
chapter's own account of how its figures were taken.
