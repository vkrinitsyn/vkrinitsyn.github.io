# 09-zero-row-apply - the failure with no symptom

**Class: Simulated** - a self-contained program, no database, no network, run
on the authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else.

**Chapter:** 1.09, *The bill for avoiding it*
**Supports:** §The acknowledged write that is gone - which the chapter calls
"the most instructive measurement in Part 1" - and its three claims about it:
that it was not a logic error, that a two-second gap made the same path apply
100% correctly, and that the cause was ordering and the fix cost nothing.

## What it models, and what it does not

A dict stands for one node's copy of one row. A lock stands for the storage
engine, so **every apply is atomic**: the predicate is checked and the row
written in one indivisible step. Nothing here is a race between a check and an
act - that is a different defect and `../07-the-window/` counts it.

The whole failure is in the *return value*, and in what the caller does with it.

A chain of 300 predicated updates is dispatched - `SET value = i+1 WHERE value =
i` - each one's predicate matching the previous one's new value exactly. Read on
paper, the chain is right.

## The output

```
chain length: 300 applies, each predicated on the previous value
work per apply before its write: 20 us
every apply is atomic; the only question is the ORDER they run in

dispatch           gap gap/work  applied  zero-row  errors  final value    verdict
----------------------------------------------------------------------------------
concurrent         0 us    0.00        3       297       0            3   DIVERGED
concurrent         5 us    0.25        7       293       0            7   DIVERGED
concurrent        10 us    0.50       14       286       0           14   DIVERGED
concurrent        20 us    1.00      300         0       0          300  CONVERGED
concurrent        50 us    2.50      300         0       0          300  CONVERGED
concurrent       100 us    5.00      300         0       0          300  CONVERGED
concurrent      1000 us   50.00      300         0       0          300  CONVERGED

ordered            0 us    0.00      300         0       0          300  CONVERGED
ordered            5 us    0.25      300         0       0          300  CONVERGED
ordered           10 us    0.50      300         0       0          300  CONVERGED
ordered           20 us    1.00      300         0       0          300  CONVERGED
ordered           50 us    2.50      300         0       0          300  CONVERGED
ordered          100 us    5.00      300         0       0          300  CONVERGED
ordered         1000 us   50.00      300         0       0          300  CONVERGED
```

297 of 300 against the session's measured 298 of 300, from a program that knows
nothing about the system - because the mechanism is not specific to it.

## What to look for

- **The `errors` column is zero in every row.** That is the entire point. A
  statement that affects zero rows is not an error; it is a statement that
  affected zero rows. The client was told the write succeeded, because on the
  originating node it had.
- **The chain is identical in all fourteen rows.** Same statements, same
  predicates, same atomicity. Only the order changes. The chapter's "it was not
  a logic error" is not a concession - it is the finding.
- **The threshold sits exactly at `gap/work = 1.00`,** and that is this
  example's one addition to the chapter. The defect needs applies to overlap, so
  it vanishes the moment the interval between them exceeds the work one apply
  does. Two seconds against a transaction taking 8.71 ms is a ratio of **230** -
  not a careful margin but three orders of magnitude past the threshold, which is
  why nobody found this by hand. It also says what a test would have to do to
  catch it: dispatch faster than the work takes, which no hand-run test ever does.
- **`DIVERGED` with a final value of 3.** Not "slightly behind": 297 of 300
  applies gone, and nothing in any log to count them by. The chapter's phrase is
  "receipts without rows, at a rate nobody could have measured."
- **The ordered block is boring, and that is the result.** One consumer, awaited
  in sequence. The measured session's fix went from 298 of 300 to 0 of 300 the
  same way.

## What it cannot show

- **It cannot show the fix being free**, which is a third of the chapter's
  claim. The measured run got *faster*: 8.71 ms and 115 tps became 8.29 ms and
  121 tps, because the ordering sits on the asynchronous apply path rather than
  on the originating transaction's critical path. There is no network here and no
  critical path, so this program has nothing to say about it. Those figures are
  the test record's.
- It has one copy, not three. Convergence here means "the single copy reached
  the chain's last value". The measured result - DIVERGED becoming CONVERGED
  across three nodes, holding at 4 and 8 clients with zero failed transactions -
  needs the nodes.
- The absolute percentages are this machine's thread scheduling. The pattern of
  which rows diverge is not.
- It says nothing about the related failure the chapter pairs with this one: a
  node back from a pause opening a term's log twice, so a commit found no record
  and every member held the transaction prepared with its rows locked. That is
  the prepared-transaction mechanism of `../../p1/06-prepared/`, with a network
  added, and it is reported rather than reproduced.

## Source

The measured figures - 298 of 300 zero-row applies, DIVERGED to CONVERGED, 8.71
ms and 115 tps becoming 8.29 ms and 121 tps, and the 4- and 8-client table - are
the chapter's own, from the replication cost profile in the project's test
record. The three claims this program checks are quoted from the chapter. The
`gap/work` threshold and the ratio of 230 are **derived** here and are this
example's, not the test record's. The program is written for the book.
