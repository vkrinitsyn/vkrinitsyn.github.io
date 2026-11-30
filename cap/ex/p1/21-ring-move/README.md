# 21-ring-move - the property that is tested, and the one that is not

**Class: Simulated** - both files are self-contained: FNV-1a and rendezvous
hashing written out from the chapter's description and run over ten thousand
keys, no cluster, no database, on the authoring machine. The outputs below are
their real outputs.
**Requires:** Python 3. `spread.py` imports `hashlib` from the standard
library for its control and nothing else.

**Chapter:** 1.21, *Sharding, and placement you can plan against*
**Supports:** §Two strategies - the ring half, and "it cannot be planned
against"; §Why the hash is hand-written; §One owner per key.

## What it shows

**The unit test the chapter names asserts the property that is robust, and
nothing asserts the one that is fragile.** Removing a node moves only the keys
that node owned: verified over ten thousand keys, for each of six nodes, with
nothing moving elsewhere - and verified for two different hash constructions,
because that property needs the hash to be *deterministic* and needs nothing
else from it. The even spread needs good mixing, and a ring with no mixing
passes the test that exists while spreading two to one.

| property | needs | tested |
|---|---|---|
| removing a node moves only its keys | determinism | yes, by name |
| the spread is even | good mixing | no |

**And "FNV-1a over the key and the live nodes" is not a specification, which
is the finding.** It leaves open which input goes first and whether the output
is mixed before it is compared. Four readings of that one sentence, ten
thousand keys, six nodes, where an even spread is 1667 each:

| construction | sequential keys | scattered keys |
|---|---|---|
| the node last | **2.00** | **1.97** |
| the node first | **2.42** | 1.09 |
| two hashes, exclusive-or | **3.91** | **3.94** |
| the node last, mixed | 1.05 | 1.08 |
| SHA-256, the control | 1.09 | 1.04 |

The control is what makes the table readable: a hash whose distribution nobody
doubts gives about 1.08 on both key sets, which is the sampling noise of ten
thousand keys over six nodes. Everything above that is the construction, and
the mechanism is the same in all three bad rows - FNV-1a builds its state left
to right and finishes with a multiply by a constant near 2^40, so the high bits
of the output are carried by the *start* of the input. Put the node name last
and all six candidates for one key share their high bits; put it first and the
node dominates every comparison it is in; combine two hashes with exclusive-or
and both structures survive intact.

**The second row is the one to ship least.** It is close to even on scattered
keys and two and a half to one on sequential ones - so it looks correct in a
test written with realistic-looking identifiers and skews on a table whose
primary key is a sequence, which is the commonest key there is.

**One mixing step fixes all of it, and does not touch the chapter's
reasoning.** Two multiplies and three shifts put the same FNV-1a on the
control's number. The hash is still hand-written, still version-stable, still
fast enough for a hot path: a finalizer written down is as stable as the loop
above it. So the chapter's rule survives intact and gets longer - **a hash
whose output crosses a process boundary is a wire format, and naming the
function does not specify the format.** Which input goes first, what separates
them, and whether the result is mixed are all part of it. Two builds that agree
on the sentence can disagree about every owner, which is the failure the
chapter leads with; and two builds that agree completely can still put a
quarter of the table on one machine.

**Because the ring is also the durability rule, the skew is where the rows
are.** A ring-hash table has one owner per key, so a node's share of keys is
its share of the data, and "removing a node moves only the keys it owned" and
"losing a node loses only the keys it owned" are one count read twice - which
one you are reading depends on whether the node was removed on purpose. The
worst single-node loss over this fixture:

| ring | worst single-node loss, as a share of the table |
|---|---|
| no finalizer | **25.0%** |
| one finalizer | 17.2% |

Nearly eight points of the table, decided by one line inside the hash. **So the
hash construction is a durability parameter** - not a performance detail and
not a style question - and no document in this book records the choice.

**Then "cannot be planned against", as numbers, and they are small.** A plan
made a moment ago is 25% wrong after one departure under the plain ring, 16.5%
under the mixed one. A plan that is 100% wrong is noticed in the first minute;
a plan that is a quarter wrong looks like a bug in the data - most keys found
where they were expected, a scattered minority not, and nothing in the shape of
the failure saying the membership changed. The uneven ring adds a second
problem to it: the blast radius depends on *which* node left, 25.0% for one and
12.5% for another, so the operation has no single cost and an operator who
measured a node removal once has measured one node.

**And a number the test name does not cover.** An arrival is the same property
mirrored - every key that moves moves to the new node and none between two old
ones - but a *replacement*, which is what a hardware refresh actually is, moves
about twice what a removal does: the departure re-scores one node's worth of
keys and the arrival takes a share of all of them. 25.0% of the table against
12.5%. Arithmetic rather than a defect, and it is the number to plan with.

## `ring.py`, as run

```

============================================================================
1. the unit test name, checked over ten thousand keys
============================================================================

Remove one node. The claim is that only the keys that node owned move,
so `moved elsewhere` - a key that changed owner although its own owner
is still live - should be zero. Both rings, because the point of
running both is that this property does not care which one you have:

  removed  plain: owned/moved mixed: owned/moved      elsewhere
  --------------------------------------------------------------
  n1              2502 / 2502        1647 / 1647              0
  n2              1249 / 1249        1723 / 1723              0
  n3              1251 / 1251        1658 / 1658              0
  n4              1249 / 1249        1675 / 1675              0
  n5              1249 / 1249        1656 / 1656              0
  n6              2500 / 2500        1641 / 1641              0

  Owned and moved are equal in every row of both rings, and nothing
  moved elsewhere. The test name is the property and the property
  holds - and it holds because rendezvous re-scores each key against
  the survivors independently, which needs the hash to be DETERMINISTIC
  and nothing else.

  Which is the first thing worth taking from this directory. A test
  that asserts minimal movement passes with a hash that distributes
  badly, because movement and distribution are different properties of
  the same function. spread.py is the one that is not tested.

============================================================================
2. the direction the test name does not cover
============================================================================

Add a node. Nothing in the chapter says what that costs, and it is the
same property mirrored - every key that moves should move TO the new
node, and none between two nodes that were there all along:

                                  plain        mixed
  --------------------------------------------------
  keys that moved                  1249         1463
  moved to the new node            1249         1463
  moved between old nodes             0            0
  share of the table              12.5%        14.6%
  one seventh, for scale          14.3%        14.3%

Then the operation an operator actually performs - replacing a node,
which is not the sum of a removal and an addition:

                                  plain        mixed
  --------------------------------------------------
  n3 out, n7 in: moved             2500         2876
  n3 owned before                  1251         1658
  share of the table              25.0%        28.8%

  About twice a removal, because the departure re-scores one node
  worth of keys and the arrival takes a share of all of them. Not a
  defect - arithmetic - but it is the number for planning a hardware
  refresh, and it is not the number the test name suggests.

============================================================================
3. the same count, read from the durability side
============================================================================

Part 1 is the ring behaving well. Here is the identical number with
one sentence from the chapter added: a ring-hash table has ONE OWNER
per key, a hard-coded zero extra copies.

  node         plain: owns / lost     mixed: owns / lost
  --------------------------------------------------------
  n1                  2502 / 2502            1647 / 1647
  n2                  1249 / 1249            1723 / 1723
  n3                  1251 / 1251            1658 / 1658
  n4                  1249 / 1249            1675 / 1675
  n5                  1249 / 1249            1656 / 1656
  n6                  2500 / 2500            1641 / 1641

  The two numbers in each cell are the same number. "Removing a node
  moves only the keys it owned" and "losing a node loses only the keys
  it owned" are one fact, and which one you are reading depends only
  on whether the node was removed on purpose.

  worst single-node loss, share of table          25.0%        17.2%

  And there is the thing nobody would look for. The two rings differ
  by one mixing step inside the hash, and that step moves the worst
  case by 8 points of the table - because the biggest owner loses
  the most rows, and how big the biggest owner is IS the spread.

  So the hash construction is a durability parameter. Not a
  performance detail, not a style question: the choice of how the key
  and the node are fed to the hash changes how much of the table one
  machine takes with it. Nothing in this book records that choice, and
  spread.py is the measurement that makes the point.

============================================================================
4. "cannot be planned against", as a number
============================================================================

A plan is a set of (key, where to look) pairs made at a moment. The
membership changes. How much of the plan is now wrong:

  after                          plain: wrong           mixed: wrong
  ------------------------------------------------------------
  n1 leaves                             25.0%                  16.5%
  n2 leaves                             12.5%                  17.2%
  n3 and n4 leave                       25.0%                  33.3%
  n7 joins                              12.5%                  14.6%
  n3 out, n7 in                         25.0%                  28.8%

  The chapter says the ring cannot be planned against, and the reason
  these numbers are worth printing is that they are small. A plan
  that is 100% wrong is noticed in the first minute. A plan that is
  25% wrong looks like a bug in the data: most keys are found where
  they were expected, a scattered minority are not, and nothing in
  the shape of the failure says the membership changed.

  Notice also that the first two rows differ from each other in the
  plain ring and barely in the mixed one. Under an uneven ring the
  blast radius depends on WHICH node left, so the same operation has
  no single cost - and an operator who measured a node removal once
  has measured one node.

  Which is the chapter's closing advice reached from the other end:
  place by a column the schema already owns, and use the ring only
  where no planner will ever need to know. A column value does not
  move when the cluster does.

============================================================================
5. what this cannot show
============================================================================

* This is not the product's code. Rendezvous over FNV-1a and one owner
  per key are the chapter's; the implementation here is written from
  that description, and the concatenation order and the presence or
  absence of the mixing step are choices this file makes because the
  book does not record them.
* So part 3's two columns are not a claim about the build. They are a
  claim about the choice: whichever the build makes, the worst-case
  single-node loss is one of these two numbers, and the book does not
  say which.
* The keys are sequential, which is the friendliest input a hash gets
  and also the shape of most primary keys. spread.py measures a second
  key distribution; neither is a real application's.
* Nothing is timed, and the cost of a rebalance is not the number of
  keys that move. What moving a key costs is chapter 22's backfill,
  and chapter 23 is the repair that is not a backfill.
* Part 3 counts copies, not failures. Whether the keys of a dead node
  are recoverable from outside the placement rule is a question about
  the deployment - and the placement rule is what decides who holds
  them.
* Part 4 counts how much of a plan is wrong, not what a wrong plan
  does. Whether a read at the wrong node is refused, routed, or
  answered from a stale copy is chapter 27 and chapter 22.
* And nothing here is about two nodes disagreeing about the hash
  itself, which is the chapter's own reason for writing it by hand -
  the section on why the hash is hand-written. That failure needs
  two builds and is not modelled in this directory.

all assertions hold.
```

## `spread.py`, as run

```

============================================================================
1. four constructions of one sentence
============================================================================

Each row is a way of reading "rendezvous hashing over the key and the
live nodes" with a hand-written FNV-1a. Ten thousand keys, six nodes,
so an even spread is 1667 keys each and a perfect ratio is 1.00:

  sequential, k00000 up
  construction               lowest  highest    ratio     hash
  --------------------------------------------------------------------
  the node last                1249     2502     2.00         
  the node first                950     2300     2.42         
  two hashes, xor               646     2526     3.91         
  the node last, mixed         1641     1723     1.05         
  SHA-256, the control         1584     1728     1.09  control

  scattered, no visible order
  construction               lowest  highest    ratio     hash
  --------------------------------------------------------------------
  the node last                1260     2478     1.97         
  the node first               1571     1717     1.09         
  two hashes, xor               645     2539     3.94         
  the node last, mixed         1604     1736     1.08         
  SHA-256, the control         1627     1696     1.04  control

  The control is the line that makes the rest readable. A hash with a
  distribution nobody doubts gives about 1.08 on both key sets, which
  is the sampling noise of ten thousand keys over six nodes and not a
  property of anything. Every ratio above that is the construction.

============================================================================
2. what each row is
============================================================================

**The node last.** The obvious reading, and it spreads about two to
one on both key sets. FNV-1a builds its state left to right and the
final multiply is by a constant near 2^40, so the top bits of the
output are carried almost entirely by the start of the input. With the
node name at the end, all six candidates for one key share their high
bits, and the comparison that decides the owner falls through to the
low ones - where a one-byte difference does not reach far enough.

**The node first.** Better on scattered keys (1.09) and no better on
sequential ones (2.42). Same mechanism from the other side: now the
node name carries the high bits, so for a fixed key the ordering of
the six scores is largely fixed too, and one node wins far more often
than its share - until the keys themselves vary enough to disturb it.
Which is the worst of the four to ship: it looks correct in a test
written with realistic-looking keys and skews on a table whose primary
key is a sequence, and a sequence is the commonest key there is.

**Two hashes, exclusive-or.** The tidiest-looking of the four and the
worst measured: 3.91 and 3.94. XOR of two values preserves the
structure in both of them rather than destroying it, so the node's own
hash dominates every comparison it is part of.

**The node last, mixed.** The same FNV-1a with one finalizer -
two multiplies and three shifts - and it lands on the control: 1.05
and 1.08. So the fix is not a different hash, not a slower one, and
not a coordinator. It is one line, and the chapter's reason for
hand-writing the hash is untouched by it: a finalizer written down is
as version-stable as the loop above it.

============================================================================
3. why no test would have caught this
============================================================================

The chapter names one unit test, and its name is the minimal-movement
property: removing a node moves only the keys that node owned.
ring.py part 1 verifies that property for two of the constructions
above and it holds for both, exactly, with nothing moving elsewhere.

  property                           needs              tested
  ----------------------------------------------------------------------
  removing a node moves only its keys determinism        yes, by name
  the spread is even                 good mixing        no

  Those are different properties of the same function, and only one of
  them is asserted anywhere. A ring built on any of the three unmixed
  constructions above passes the test that exists, spreads two to four
  to one, and says nothing about it - and because the ring is also the
  durability rule, that skew is where the rows are. ring.py part 3 is
  that number: one mixing step moves the worst single-node loss by
  about eight points of the table.

  Which is the general form of the chapter's own rule, one step
  further on. A hash whose output crosses a process boundary is a wire
  format; and a wire format is not specified by naming the function.
  The construction is part of the format: which input goes first, what
  separates them, and whether the result is mixed before anybody
  compares it. Two builds that agree on "FNV-1a over the key and the
  node" can still disagree about every owner, which is the failure the
  chapter describes - and two builds that agree completely can still
  put a quarter of the table on one machine.

============================================================================
4. what this cannot show
============================================================================

* Which construction the product uses. The chapter names the hash and
  the algorithm and not the arrangement, so this file measures four
  readings of one sentence rather than reporting on the build. If the
  shipped construction includes a finalizer, the fourth row is the
  measurement of it and the first three are the argument for recording
  that fact in the design.
* Nothing here is the product's code, and nothing is timed. The cost
  of the finalizer is two multiplies and three shifts per score, which
  is a real cost in a hot path and is not measured here either.
* Two key sets are not a survey. Sequential integers and scattered
  hexadecimal are the two shapes a primary key usually has; composite
  keys, timestamps, tenant prefixes and natural keys are not measured
  anywhere in this book.
* Six nodes. The skew of an unmixed construction over sixty nodes is
  not measured, and there is no reason from the mechanism to expect it
  to improve.
* The explanations in part 2 are this file's reading of why FNV-1a
  behaves this way. The numbers are measurements; the mechanism
  described beside them is an argument, and a reader who wants it
  settled should vary the separator, the key length and the node name
  length and watch the ratio move.
* And the spread is not the only thing a placement hash has to get
  right. Two nodes computing it differently is the failure the chapter
  leads with, and it needs two builds to demonstrate.

all assertions hold.
```

## How to run it

```sh
python3 ring.py                    # about two seconds
python3 spread.py                  # about ten, the control is slow
```

Both are deterministic: FNV-1a has no seed, the scattered key set is built
from this directory's own hash rather than a random source, and the numbers
above are reproducible exactly.

## What to look for

- **In `ring.py` part 1, the fourth column being zero in every row** - and
  that it is zero for both rings. That is the property the test name asserts,
  and it is indifferent to everything `spread.py` measures.
- **Then part 3's cells, where both numbers are the same number.** The virtue
  and the cost are one count.
- **And part 3's last line.** Eight points of the table, from a finalizer.
- **In `spread.py` part 1, the control row first.** 1.09 and 1.04 are what
  "even" looks like at this sample size; read every other ratio against them,
  not against 1.00.
- **The second row across both key sets**, 2.42 and 1.09. A construction whose
  verdict depends on the application's keys is worse than one that is always
  wrong, because the always-wrong one is caught once.
- **The third row**, which is the arrangement a reader would reach for first.
- **And part 3's two-row table.** Determinism against mixing is the whole
  point: one of them has a test named after it.

## What it cannot show

- **Which construction the product uses.** The chapter names the hash and the
  algorithm, not the arrangement, so these files measure four readings of one
  sentence rather than reporting on the build. If the shipped construction
  includes a finalizer, the fourth row is the measurement of it and the first
  three are the argument for writing that fact down.
- **So the durability numbers are a claim about the choice, not the build.**
  Whichever arrangement ships, the worst single-node loss is one of those two
  numbers, and this book does not say which.
- **Two key sets are not a survey.** Sequential integers and scattered
  hexadecimal are the two shapes a primary key usually has; composite keys,
  timestamps, tenant prefixes and natural keys are measured nowhere in this
  book. Nor is any cluster larger than six nodes - and nothing in the mechanism
  suggests the skew improves with more.
- **The mechanism in `spread.py` part 2 is an argument, not a measurement.**
  The ratios are measured; the explanation of why FNV-1a behaves that way is
  this file's reading, and a reader who wants it settled should vary the
  separator, the key length and the node name length and watch the ratio move.
- **Nothing is timed.** The finalizer costs two multiplies and three shifts per
  score, which is a real cost in a hot path and is not measured here.
- **Nothing here is two builds disagreeing about the hash**, which is the
  failure the chapter leads with. That one needs two versions of the function
  in two processes, and this directory models one version in one.
- **And a key count is not a row count.** What moving a key costs is chapter
  22's backfill; what a wrong plan does when it reads at the wrong node is
  chapter 27; and whether a dead node's keys are recoverable from outside the
  placement rule is a question about the deployment, which the placement rule
  is what decides.

## Source

Rendezvous hashing over the key and the live nodes, the hand-written FNV-1a
with the standard library's instability as the reason for it, the rule that a
hash whose output crosses a process boundary is a wire format, the unit test
whose name is the minimal-movement property, the even spread with no
coordinator, the ring being the live peer set so that a plan may name a node
that no longer owns the slice, and the one-owner-per-key fact with its
hard-coded zero extra copies are all chapter 21's. Chapter 19's hash-based
partition fallback, honest about being stable only within one PostgreSQL major
version, is the sibling the chapter names. The four constructions, the control,
the two key sets, the finalizer, the durability reading of the movement count,
the plan-wrongness numbers and the replacement count are these files' and are
**derived**.
