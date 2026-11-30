# 16-strongest-wins - the ceiling, priced, and one open question closed

**Class: Simulated** - `predict.py` is a self-contained program, no cluster,
run on the authoring machine, and the output below is its real output. Every
number entering it is published in this book; the only new things are the
arithmetic and the differences. `measure.sh`, `schema.sql` and the four
pgbench scripts were **not run** and show no output.
**Requires:** Python 3 for `predict.py`. `measure.sh` needs a cluster node,
`pgbench`, and four encoded levels from the operator tool in `CFG_NONE`,
`CFG_ZERO`, `CFG_HALF`, `CFG_ALL`.

**Chapter:** 1.16, *Consistency as configuration*
**Supports:** §A transaction takes the strongest level of its tables - "the
cheap table's configuration is not a discount that applies statement by
statement - it is a ceiling that the strongest table in the transaction
raises" - and the schema-design rule that follows it.

## What it shows

The chapter's claim is qualitative, and a measurement can confirm it without
being able to say whether the number it produced is the right one, because
there is nothing to compare it with. So the prediction comes first, out of the
book's own price list, and `measure.sh` is checked against it.

Three things came out of that.

**The claim, priced.** One ledger row at `nodes=half` and one telemetry row at
`nodes=0`. Writing them in one transaction costs **28.947 ms** with the leader
local against **20.834 ms** for the same two writes in two transactions, and
the telemetry row - whose own level says 2.577 ms - costs **10.690 ms** in
there, a factor of **4.15**.

**The penalty does not depend on the uncertain number.** The fixed part
cancels: `mixed - split` is `stmt - cheap`, which is **8.113 ms** in both
leader conditions and under any intercept. That is the same shape
`ex/p1/14-statements-not-transactions` found for its own advice - the
conclusion survived every fit because it never needed the intercept.

**And it closes that example's open question.** Chapter 14's example reported
the per-statement slope as solid three ways and the intercept as
irreproducible: 13.98 and 12.01 from chapter 24's points, 8.16 from the stage
table, 11.0 published. The reason is that **the fits and the stage table are
measurements of two different conditions**. Solving each condition for its own
fixed part gives 7.567 ms with the leader local - near the stage table's 8.16 -
and 12.910 ms with it remote, near the two fits. The gap is 5.343 ms, and the
book's own two recorded effects predict 4.50 to 5.92: the checkin difference of
2.38 ms per statement, plus the 9-15% across-the-board offset between the two
rounds that chapter 01 records as a caveat. The intercept was never unstable.
It is condition-dependent, and the published 11 ms sits between the two
conditions because it spans both.

## `predict.py`, as run

```

==========================================================================
PART 1 - the fixed part each condition implies
==========================================================================

A cluster transaction costs a fixed part plus 10.69 ms per
statement. One measured one-statement transaction per condition
is therefore enough to solve for that condition's fixed part.

  condition                           measured  - 1 stmt   = fixed
  nodes=half, leader local              18.257     10.69     7.567
  nodes=half, leader remote             23.600     10.69    12.910

  and the gap between them: 5.343 ms

==========================================================================
PART 2 - which closes chapter 14's open question
==========================================================================

ex/p1/14-statements-not-transactions reported the per-statement
slope as solid three ways and the INTERCEPT as irreproducible:

    least squares over chapter 24's points   13.98 ms
    first-to-last slope over the same points 12.01 ms
    chapter 14's stage table, the two phases 8.16 ms
    published                                11.00 ms

It stopped there, with '11 sits between them'. Part 1 says why.
The two fits come from chapter 24's points, whose one-statement
value is 22.70 ms - the leader-REMOTE round. The stage table is
the leader-LOCAL round. They are measurements of two different
conditions, so they were never going to agree.

Does the difference account for itself? Two effects, both
recorded in chapter 01:

    checkin, remote minus local, per statement    2.38 ms
    the rounds' across-the-board offset, 9-15%    2.12 - 3.54 ms
                                                 ----------------
    predicted gap                                 4.50 - 5.92 ms
    observed gap (part 1)                         5.34 ms

    the observed gap is INSIDE the predicted range

So the intercept is not unstable. It is condition-dependent, and
the two conditions differ by about the amount the book's own two
recorded effects predict. The published 11 ms is between them
because it is a planning figure spanning both, which is a
reasonable thing for a planning figure to be and still not a
number to plan one configuration against.

==========================================================================
PART 3 - the chapter's claim, priced
==========================================================================

One ledger row at nodes=half, one telemetry row at nodes=0.
Four ways to write them, in each condition.

  leader local
                                                        ms
    telemetry alone, nodes=0                         2.577
    ledger alone, nodes=half                        18.257
    BOTH in one transaction                         28.947
    both, two separate transactions                 20.834

    the telemetry row, written inside the ledger
    transaction, costs                              10.690
    the same row, written in its own transaction     2.577
    factor                                            4.15x

    mixing them costs, over splitting them           8.113 ms
    as a share of the split cost                      38.9%

  leader remote
                                                        ms
    telemetry alone, nodes=0                         2.577
    ledger alone, nodes=half                        23.600
    BOTH in one transaction                         34.290
    both, two separate transactions                 26.177

    the telemetry row, written inside the ledger
    transaction, costs                              10.690
    the same row, written in its own transaction     2.577
    factor                                            4.15x

    mixing them costs, over splitting them           8.113 ms
    as a share of the split cost                      31.0%

==========================================================================
PART 4 - the part that does not depend on the uncertain number
==========================================================================

The penalty for mixing came out at 8.113 ms in both conditions.
That is not a coincidence and it is the useful finding here.

    mixed   = fixed + 2 x stmt
    split   = (fixed + stmt) + cheap
    penalty = stmt - cheap

    10.69 - 2.577 = 8.113 ms

The fixed part cancels. So the cost of writing a cheap row inside
an expensive transaction does not depend on the intercept that
part 2 just spent half a page on, nor on where the leader is, nor
on any figure this program is uncertain about. It is one
statement at the strong level, minus the whole cheap transaction
you could have had instead.

Which is the same shape as chapter 14's example found for its own
advice: the conclusion survived every fit because it never needed
the intercept.

==========================================================================
PART 5 - what to check the measurement against
==========================================================================

measure.sh runs four pgbench scripts. The predictions:

  1. cheap alone is the smallest number on the page.
  2. both-in-one-transaction is LARGER than ledger alone by about
     one statement at the strong level - 10.69 ms - and not by
     anything resembling 2.577 ms.
  3. both-in-one-transaction is larger than the two transactions
     run separately, by about 8.113 ms.
  4. changing the TELEMETRY table's level changes none of the
     above, because the strongest level in the transaction is the
     ledger's. This is the one prediction that is a claim about
     the system rather than arithmetic, and it is the one worth
     running: it says there is no configuration of the cheap
     table that makes it cheap inside the expensive transaction.

  For reference, PostgreSQL's own synchronous replication to two
  standbys measured 4.410 ms in the same round as the local
  figures, which is the number a reader comparing against
  single-node practice will want beside these.

all assertions passed

```

## How to run it

```sh
python3 predict.py                 # needs nothing

export NODE=host-a
export PGDATABASE=... PGUSER=...
export CFG_NONE=... CFG_ZERO=... CFG_HALF=... CFG_ALL=...
./measure.sh                       # T=60 ./measure.sh for tighter figures
```

## What to look for

- **Phase 2 is the reason this directory exists.** Phase 1 can be predicted
  with arithmetic, and `predict.py` predicts it. Phase 2 changes the *cheap*
  table's level three times and re-measures the mixed transaction, and the
  prediction is that nothing moves. That is a claim about the system rather
  than about addition.
- **The `none` row in phase 2 is the sharp one.** A `none` table is not
  replicated at all - nothing leaves the machine for it, ever - and the mixed
  transaction should still be expensive, because the transaction's level is
  not that table's.
- **`tx-split.sql` is the only script with two transactions in it**, and
  pgbench reports one latency per script execution, so its figure is the pair.
  That is what makes it the right comparison for `tx-both.sql`.
- **The trade in `tx-split.sql` is real and the file says so.** The two writes
  are no longer atomic with each other. A reader whose telemetry row must
  exist if and only if the ledger row does cannot take that option, and should
  read the 10.69 ms as the price of atomicity rather than as waste.
- **No sequence on either table**, for the reason
  `ex/p1/16-levels-side-by-side` gives: a cluster number per insert is a round
  trip on some levels and none on others, and the measurement would then be of
  two things at once.

## What it cannot show

- **`measure.sh` was not run.** The authoring machine has no cluster, no
  PostgreSQL and no `pgbench`. Only `predict.py` ran.
- **`predict.py` measures nothing.** It is arithmetic on published figures,
  and every figure it uses carries the condition it was measured under. Its
  part 2 finding is a **reconciliation of existing measurements**, not a new
  measurement, and if either published figure is wrong the reconciliation goes
  with it.
- **The two rounds it reconciles are not a controlled experiment**, which
  chapter 01 states and this program repeats rather than quietly dropping.
  The 9-15% offset is the author's own caveat about them, and using it as a
  term in a prediction is reasonable only because the result lands inside the
  range rather than needing the range stretched to reach it.
- **There is no measured figure for `all` anywhere in this book**, so phase 2's
  `all` row has nothing to be checked against. It is in there to vary the cheap
  table's level, which is the point, and not to price `all`.
- **It cannot show the claim for a transaction that touches three levels**, or
  for one where the expensive table is written second, or where the cheap write
  is a thousand rows. One ledger row and one telemetry row is the chapter's own
  example and is the narrowest case that shows the effect.
- **c=1 throughout**, to match the price list. Under concurrency the whole
  picture changes shape, and `ex/p1/08-concurrency-curve` is that measurement.
- It says nothing about *why* the strongest level wins, which is a recovery
  rule rather than a latency rule: the chapter's §The two questions a level
  answers is where that is argued, and §Three runs a configuration cost is the
  Jepsen run that put the rule there.

## Source

§A transaction takes the strongest level of its tables is the chapter's own,
including the telemetry-inside-the-ledger example, the ceiling framing and the
schema rule. The price list - 2.577, 18.257, 23.6 and 4.410 ms, the 0.12 and
2.50 ms checkin figures, and the 9-15% offset between the two rounds - is
chapter 01's measured rounds. The 10.69 ms per statement is chapter 14's fit
over chapter 24's three points, reproducing a published 10.7. The 8.16 ms stage
figure and the 13.98 and 12.01 intercepts are
`ex/p1/14-statements-not-transactions`. `pgbench` wrapping a script in one
transaction unless told otherwise is documented PostgreSQL. The four-way
comparison, the cancellation in part 4 and the two-condition reconciliation in
part 2 are written for the book and are **derived** rather than measured.
