# 19-layout - four decisions, and the key sequence that makes three of them matter

**Class: Simulated** - `layout.py` is a self-contained program, no cluster, no
database, run on the authoring machine, and the output below is its real
output. `plan.sql` runs on **any PostgreSQL** and needs no cluster, but it was
**not run** either, because the authoring machine has no PostgreSQL.
**Requires:** Python 3 for `layout.py`. `plan.sql` needs a PostgreSQL with a
table in it, and three arguments: `-v tbl=`, `-v col=`, `-v parts=`.

**Chapter:** 1.19, *Virtual dynamic partitioning*
**Supports:** §Describing the slices: the layout surface - the four decisions
"worth more than the format", the two refusals and their fallbacks, and the
stated cost - and §Why a table with no placement rule is the easy case.

## What it shows

The chapter lists four decisions inside the layout format and says the
decisions are worth more than the format. Three of the four are checkable
without a database, and all three are about the same thing: **a gappy key
sequence**. That is what a cluster's identity columns actually look like,
because chapter 12 issues numbers in blocks - dense inside a block, absent
between blocks - so a rule that is right on `1, 2, 3, …` and wrong on a gappy
sequence is a rule that passes its tests and loses rows in production.

**Why the split is an ordered scan and not two aggregates.** On five blocks of
unequal size at irregular strides, the equal-count split gives `[250, 250, 250,
250]` and the equal-range split gives `[550, 0, 20, 430]` - one empty partition
and one holding over half the table. The ordered scan costs a full index scan,
which the chapter states plainly; the cheap alternative is the wrong answer for
any planner that is going to schedule the slices, because the slices are the
thing being balanced. Conversely the key *widths* under an equal-count split are
wildly unequal - **634x** between the widest bounded partition and the narrowest
at eight partitions - which is the same fact seen from the other side.

**Decision one, counted: 4 of 4.** Four keys arriving after the plan was made -
two below the old minimum, two above the old maximum - land in a partition under
unbounded ends and in **none at all** under min-to-max bounds. And the failure
mode is why this is decision number one: the row exists, the plan is complete
and self-consistent, the sum of the partitions is less than the table, and
nothing raises.

**Decision two, counted on the gaps it was made for.** At four partitions, one
of the three interior boundaries falls in a gap 450 keys wide; the other two
fall inside a block, where both rules agree. Writing into the real gap: the
next-min rule places it, the this-max rule drops it. On a dense sequence every
gap is of width zero and **no test distinguishes the two rules at all** - which
is exactly why the decision is worth writing down.

**Holes, not overlaps.** None of the four plans overlaps, which is the easy
half: consecutive half-open intervals cannot. Both of the chapter's decisions
are about holes, and a hole is the failure that returns a smaller answer
instead of an error.

**And the two decisions this file cannot test, named rather than skipped.** That
the layout is *not* the repair's frame sweep is a statement about two code paths
- the repair folds a hash per row, the layout carries minimum, maximum and count
only - and the nearest thing to a check here is that nothing in parts 1 to 4
needed a hash. That the handler runs the scan *off the serial path* is
scheduling, and `plan.sql` ends with how to observe it: run a layout request
against a live write workload and see whether the writes stall for as long as
the `\timing` figure.

`plan.sql` is the same split in SQL - `ntile` for the buckets, `lead` for the
next bucket's first key, so both boundary candidates and the gap between them
are columns - which makes it runnable against a table whose keys are real. It
does **not** call the product's layout surface: the chapter describes what that
surface returns and does not name the call, and inventing a name would be worse
than computing the same answer honestly.

## `layout.py`, as run

```

============================================================================
1. the plan, at four partitions and at eight
============================================================================

  1000 keys in 5 blocks of 200, 50, 300, 20, 430,
  irregularly spaced from 1 to 90429 - the shape a block-issuing
  number generator produces.

  4 partitions:
     #          min          max    rows     width  where
  ----------------------------------------------------------------------
     0            1        10050     250 unbounded  id < 10501
     1        10501        10750     250       250  id >= 10501 and id < 10751
     2        10751        90179     250     79429  id >= 10751 and id < 90180
     3        90180        90429     250 unbounded  id >= 90180

  8 partitions:
     #          min          max    rows     width  where
  ----------------------------------------------------------------------
     0            1          125     125 unbounded  id < 126
     1          126        10050     125     10375  id >= 126 and id < 10501
     2        10501        10625     125       125  id >= 10501 and id < 10626
     3        10626        10750     125       125  id >= 10626 and id < 10751
     4        10751        90054     125     79304  id >= 10751 and id < 90055
     5        90055        90179     125       125  id >= 90055 and id < 90180
     6        90180        90304     125       125  id >= 90180 and id < 90305
     7        90305        90429     125 unbounded  id >= 90305

  Two things to read off those tables.

  The ROW COUNTS are equal by construction: [250, 250, 250, 250] at four.
  The KEY WIDTHS are not. At eight partitions the six bounded ones
  are [10375, 125, 125, 79304, 125, 125],
  a ratio of 634x between the widest and the narrowest.

  That is the whole reason the split is an ordered scan rather than
  arithmetic on the minimum and the maximum. Dividing the key RANGE
  into 4 gives partitions whose row counts differ by orders of
  magnitude on a sequence like this:

     #           from             to      rows
  ----------------------------------------------
     0              1          22608       550
     1          22608          45215         0
     2          45215          67822        20
     3          67822          90430       430

  equal-count split:  [250, 250, 250, 250]
  equal-range split:  [550, 0, 20, 430]

  One of those partitions is EMPTY and one holds 550 of the 1000 rows.

  The second is cheap - two aggregates - and it is the wrong answer
  for any planner that is going to schedule the slices, because the
  slices are the thing being balanced. The chapter states the cost of
  the first plainly: a full index scan, the same price the repair's
  sweep pays, which is why a planner should cache the layout for the
  life of a query rather than ask per fragment.

============================================================================
2. decision one: the whole integer line, or only what was there
============================================================================

The chapter: slicing the observed minimum to maximum would be correct
only for the instant it was planned, because a row inserted outside
that range afterwards falls into no partition and the query returns
fewer rows WITH NO ERROR ANYWHERE.

  Four keys arriving after the plan was made:

       new key         unbounded plan        min-to-max plan
  ------------------------------------------------------------
             0            partition 0                NOWHERE
            -5            partition 0                NOWHERE
         90430            partition 3                NOWHERE
        100429            partition 3                NOWHERE

  4 of 4 fall outside the min-to-max plan, and 0 of 4 fall outside
  the unbounded one. A key below the old minimum and a key above the
  old maximum are both ordinary: one is a backfill, the other is
  every insert from now on.

  And the failure mode is the reason this is decision number one. The
  row exists, the partition plan is complete and self-consistent, and
  the sum of the partitions is less than the table. Nothing raises.

============================================================================
3. decision two: the boundary is the NEXT bucket's first key
============================================================================

The chapter: the split function reports both, and the keys strictly
between one bucket's maximum and the next one's minimum are real and
addressable - with a gappy identity sequence that interval is wide.

  the two boundary rules, four partitions:

     #  max of bucket       next min        gap width
  ------------------------------------------------------
     0          10050          10501              450
     1          10750          10751                0
     2          90179          90180                0
     3          90429      unbounded                -

  450 keys sit in those gaps - addressable, legal, and in no partition
  at all if the boundary is cut at this bucket's maximum.

  Which rows actually get lost? Only ones written later, so the test
  is to write into the gaps and see where they land:

       new key      next-min boundary      this-max boundary
  ------------------------------------------------------------
         10276            partition 0                NOWHERE

  1 of 1 lost under the this-max rule, 0 of 1 under the next-min
  rule - and 2 of the 3 boundaries had no gap to probe at all,
  because the split fell inside a block.
  On a dense sequence - 1, 2, 3, ... - the two rules agree
  exactly, every gap is of width zero, and no test distinguishes
  them. That is why the decision is worth writing down: it is
  invisible until the keys are issued in blocks, and in this cluster
  they always are.

============================================================================
4. overlaps and holes: the property the plan must have
============================================================================

A partition plan is only useful if every key lands in exactly one
partition. Two ways to fail, and they are not symmetrical - an
overlap double-counts and a hole silently under-counts.

  plan                                 probes    holes overlaps
  --------------------------------------------------------------
  unbounded, next-min boundary           1006        0        0
  unbounded, this-max boundary           1006        1        0
  min-to-max, next-min boundary          1006        5        0
  8 partitions, as shipped               1006        0        0

  No plan here overlaps, which is the easy half - consecutive
  half-open intervals cannot. Both of the chapter's decisions are
  about HOLES, and holes are the failure that returns a smaller
  answer instead of an error.

============================================================================
5. the two decisions this file cannot test
============================================================================

* IT IS NOT THE REPAIR'S FRAME SWEEP. The repair folds a hash per row
  to build checksums; the layout runs the same ordered split with
  minimum, maximum and count only. Both are a full index scan and
  only one of them hashes - which is a statement about two code
  paths and is not something a model can check. What this file can
  say is that nothing in parts 1 to 4 needed a hash, which is the
  same observation from the outside.
* THE HANDLER RUNS THE SCAN OFF THE SERIAL PATH. With the default
  settings the state machine's consumer is strictly serial, so an
  ordered full index scan run inline would stall every cluster
  commit behind it. The caller still waits for its answer; the state
  machine does not. That is scheduling, and it needs the cluster -
  plan.sql is where it would be observed, by timing a layout request
  against concurrent commits.

And the refusals, which are the part of the surface a reader is most
likely to meet:

* A table with no single integer primary key is told so and given the
  HASH EXPRESSION that would slice it anyway - with the caveat that
  the hash is stable only within one PostgreSQL major version. A
  cluster mid-upgrade would slice inconsistently, which is chapter
  11's mixed-version window arriving somewhere nobody expected it.
* An unsynced table is pointed at the placement surface instead.

Neither refusal is modelled here. Both are in plan.sql as the shape
of what to run.

============================================================================
6. what this cannot show
============================================================================

* The key sequence is synthetic. Five blocks of unequal size at
  irregular strides, chosen because that is the shape chapter 12's
  block issue produces - not measured from any table. An even
  sequence of evenly spaced blocks makes the equal-range split
  accidentally correct, which is worth knowing if you reuse this
  file: the first version of it had exactly that flaw and part 1
  reported a 1x width ratio.
* The split is this file's implementation of the chapter's
  description, not the product's. Equal row counts, half-open
  intervals, unbounded ends: each is the chapter's own word, and the
  format - header, bounds, estimates, filter, ignored columns,
  stability window, sharded flag - is not reproduced, because the
  chapter says the decisions are worth more than the format.
* Row ESTIMATES are exact counts here. The real surface estimates,
  and an estimate that is wrong in a gappy region is a different
  subject from a bound that is wrong.
* Nothing here executes a partition. The chapter is explicit that
  the surface describes and does not execute, and that running the
  slices is an external engine's job - Part 2's subject.
* The cost is quoted, not measured: a full index scan. No timing
  appears in this file and none could without a cluster.

all assertions hold.
```

## How to run it

```sh
python3 layout.py                  # no arguments, no dependencies

psql -f plan.sql -v tbl=mytable -v col=id -v parts=8     # any PostgreSQL
```

## What to look for

- **The two row-count lists in part 1.** `[250, 250, 250, 250]` against
  `[550, 0, 20, 430]` is the whole argument for paying for an ordered scan.
- **The `width` column.** Equal counts mean unequal widths, by 634x here, and
  that is not a defect - it is what balancing rows on a gappy sequence looks
  like.
- **In part 3, the `gap width` column and the zero rows beside it.** Two of
  three boundaries have no gap at all, and on a dense sequence none would. A
  rule that only matters sometimes still has to be right.
- **That `lost2` counts only the gaps with room in them.** A zero-width gap has
  no key strictly inside it, so probing it would prove nothing either way; the
  file says how many boundaries it skipped and why.
- **In `plan.sql`, section 2's `gap` column is decision two in one query.**
  `lead(lo) - (hi + 1)` is the difference between the two boundary rules,
  computed per bucket against real keys.
- **Section 4's version caveat is not a footnote.** A hash stable only within
  one PostgreSQL major version means two nodes mid-upgrade put the same row in
  two different partitions.
- **`\timing` is on in `plan.sql` from the first line**, because the cost is
  part of the answer.

## What it cannot show

- **The key sequence is synthetic**, chosen for the shape chapter 12's block
  issue produces and not measured from any table. An even sequence of evenly
  spaced blocks makes the equal-range split accidentally correct - the first
  version of this file had exactly that flaw and reported a 1x width ratio, so
  the warning is from experience.
- **The split is this file's implementation of the chapter's description**, not
  the product's. Equal row counts, half-open intervals, unbounded ends: each is
  the chapter's own word. The format - header, estimates, filter, ignored
  columns, stability window, sharded flag - is not reproduced, because the
  chapter says the decisions are worth more than the format.
- **Row estimates are exact counts here.** The real surface estimates, and an
  estimate that is wrong in a gappy region is a different subject from a bound
  that is wrong.
- **Nothing here executes a partition.** The chapter is explicit that the
  surface describes and does not execute, and that running the slices is an
  external engine's job - Part 2's subject.
- **The cost is quoted, not measured.** A full index scan; no timing appears in
  `layout.py` and none could without a database. `plan.sql` would produce one.
- **Neither refusal is modelled**, only described: the hash fallback is printed
  by `plan.sql` as an expression, and the unsynced-table refusal needs a
  cluster.
- **The sharded flag and `ex/p1/19-layout` part of §Why a table with no
  placement rule is the easy case are untested here.** That a plan survives a
  node arriving when there is no shard rule, and does not when there is a
  ring, is a claim about the ring, and chapter 21 is where the ring lives.

## Source

The four decisions, the two refusals with the hash fallback and its
major-version caveat, the stated cost of the ordered split, the format of the
plan, and the scheduling claim about the serial path are chapter 19's
§Describing the slices: the layout surface. That a partition is a scheduling
decision rather than a placement fact when there is no shard rule is the same
chapter's §Why a table with no placement rule is the easy case. Identity
numbers issued in blocks are chapter 12's. The mixed-version window is chapter
11's. `ntile`, `lead`, `hashtext` and `pg_constraint` are documented
PostgreSQL. The key sequence, the equal-range comparison, the counted losses
and the hole-and-overlap sweep are this file's and are **derived**.
