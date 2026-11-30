# 12-election-denominator - at most one, and what breaks it

**Class: Simulated** - a self-contained program, no cluster, run on the
authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else.

**Chapter:** 1.12, *No single entry point: Raft terms and subterms*
**Supports:** §Electing one, and only one - and the reason §What went wrong,
and what closed it is about the roster rather than the vote count.

## What it models, and what it does not

The guarantee is arithmetic, so it is proved by enumeration rather than
asserted. No messages, no timeouts, no votes actually cast: the program
computes who **could** elect, not who would. A side holding a majority may
still fail to elect for reasons this program knows nothing about.

That direction is safe. It over-counts leaders, so a proof that at most one is
possible is not weakened by it.

## The output

**Part 1 - the threshold by cluster size.** The argument for odd sizes, as
arithmetic:

```
 nodes   majority       can lose         worst even/odd split
     2          2              0            1-1 elects NOBODY
     3          2              1        2-1 always elects one
     4          3              1            2-2 elects NOBODY
     5          3              2        3-2 always elects one
     6          4              2            3-3 elects NOBODY
     7          4              3        4-3 always elects one
     8          5              3            4-4 elects NOBODY
     9          5              4        5-4 always elects one
```

Four nodes need three votes and tolerate one loss - the same as three, for the
cost of a fourth machine, plus a 2-2 split that elects nobody.

**Part 2 - every two-way cut of five nodes.** Fifteen cuts, `leaders` is 1 in
all fifteen, `maximum leaders over every cut: 1`.

**Part 3 - every cut into any number of pieces, 3 to 7 nodes:**

```
 nodes   cuts tried    max leaders   cuts with none
     3            5              1                1
     4           15              1               10
     5           52              1               26
     6          203              1              166
     7          877              1              652
```

1,152 cuts, maximum one leader in every single one.

**Part 4 - the same arithmetic with a stale roster.** Two nodes were added last
week and one side never saw the change, so it counts 3 where the other counts 5.
**Six of the fifteen cuts elect two leaders.**

## What to look for

- **Part 3's `cuts with none` column is the honest other half.** The guarantee
  is that *at most* one side elects, and that includes nobody - 652 of 877 cuts
  at seven nodes. A cluster cut into pieces none of which holds a majority stops
  taking writes, and that is the correct behaviour rather than a failure of it.
  It is chapter 01's trade-off arriving as a refusal.
- **Part 4 is the one to take away, and nothing in it is a bug.** Each side
  applied the inequality correctly to the roster it had. Three of a believed five
  is a majority; two of a believed three is also a majority; both are right.
- **So the guarantee does not live in the inequality.** It lives in every node
  agreeing on the **denominator**. That is the roster - chapter 13's subject - and
  it is why a roster change is itself a cluster decision rather than a
  configuration edit.
- **Part 1 is the practical one.** An even cluster size buys no extra tolerance
  and adds a split that elects nobody. That is a sizing decision somebody makes
  once and lives with, and it is arithmetic rather than taste.
- **1,152 cuts is not a sample.** Part 3 enumerates every set partition of up to
  seven labelled nodes. There is no likely-case selection in it, which is the
  one advantage this kind of example has over a test against a running cluster.

## What it cannot show

- **It models no protocol.** Real elections involve timeouts, candidate state,
  vote persistence, and a term number that makes stale authority recognisable -
  the chapter's actual mechanism. None of that is here. What is here is the
  counting argument the mechanism rests on.
- The split-brain case is **constructed**, not observed. It shows that the
  arithmetic permits two leaders when the denominators differ. It is not evidence
  that this system ever had that defect, and the chapter's own account of what
  went wrong is the record on that.
- It cannot show the cost of the single serialized point - the subterm counter
  being one `fetch_add` on one leader. That is the chapter's three measured
  checkin costs (~2,500 µs remote, ~650 µs with a lease, 120-270 µs when the
  leader is this node) and the per-scope counters that are **design with no code
  written**. Nothing here touches any of it.
- Seven nodes is where the enumeration stops, because set partitions grow
  faster than the result changes. The argument is general; the enumeration is not.

## Source

§Electing one, and only one is the chapter's own. The majority rule, the
odd-size argument and the roster as the denominator follow from it and from
chapter 13. The enumeration, the stale-roster construction and the counts are
written for the book and are **derived** rather than measured - no figure here
comes from the test record.
