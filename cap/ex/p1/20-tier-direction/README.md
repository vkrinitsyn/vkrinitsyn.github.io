# 20-tier-direction - a rule that is almost entirely its defaults

**Class: Simulated** - `direction.py` is a self-contained enumeration, no
cluster, no database, run on the authoring machine, and the output below is its
real output. `tiers.sql` needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `direction.py`. `tiers.sql` needs one cluster node
and `psql`; it takes `-v hold=`, `-v noup=` and `-v nodown=` and defaults all
three, so it runs with no variables.

**Chapter:** 1.20, *Zones, tiers and the shape as data*
**Supports:** §"Up" had to be defined before it could be enforced - the
direction, the crossing test, and "a flat cluster can therefore never be
filtered by accident" - and §What the rules are for, whose first shape is
configuration that flows down and does not come back.

## What it shows

The chapter's strongest sentence is also its cheapest to check, so this file
checks it: *a flat cluster can never be filtered by accident.*

**It holds, and the margin is the whole table.** Of 30 ordered node pairs in a
fixture built out of the awkward cases - two nodes sharing a zone, two zones
sharing a tier, a zone with no tier, a node with no zone - **24 answer
`neither`** and only a genuine tier hop answers anything else. On a flat
cluster with the strictest table there is, both booleans set and held
everywhere, the count of filtered pairs is **zero**.

**And it holds because of a default that could plausibly have gone the other
way.** Filter when the answer is unknown, which is the instinct that writes the
safe version, and the same flat cluster filters **12 of 12 pairs** - it
replicates nothing at all, and a deployment that never asked for tiers loses
every copy of the table. Read a missing tier as zero instead, which is what
happens when the field is an integer with a zero default rather than a nullable
one, and the flat cluster is fine while the *mixed* one is not: the untiered
zone becomes the top tier, everything else is below it, and **the one zone
whose operator never configured a tier gets the strongest position in the
hierarchy by omission**. Six pairs change. Two plausible defaults, two
different disasters, which is why "the default is the important part" is the
sentence the chapter spends on this.

**Then the flag that existed before it meant anything.** The chapter says the
two booleans were on the wire long before anything defined which direction was
up. Model that cluster - the field is set, no zone carries a tier - and the
direction rule fires on **0 of 30 pairs**. That is how it survived
unimplemented: nothing broke, because nothing happened. But a flag that does
nothing is not neutral once an operator sets it. They set `no_up` on a table
they needed kept off the top tier, the cluster accepted the field, and the
records climbed anyway - so the system was not failing to enforce a rule, it
was silently declining a promise it had already taken. **The tier number did
not add a feature; it made an existing field honest.**

**And one count came out against the chapter.** §What the rules are for says
marking the catalogues "do not go up" costs nothing because nothing below
writes them, and that *marking the edge's own tables the same way is what
matters*. The first half is right for the reason given. The second half is not,
and the column says why: `eu_events` is held by one zone, every upward pair
points at a zone that does not hold it, so **membership stops all three upward
records and the `no_up` marking stops none**. Marking it is free and also idle.

The direction rule does work on exactly two shapes, and the arithmetic gives a
sharper rule than the chapter states:

| the table is held by | the direction rule is |
|---|---|
| its own zone only | **redundant** - membership already keeps it home |
| every zone | **the only rule** - there is no membership rule to stop anything |
| its own zone *and* above | **the point** - an operator placed it above and wants the copying one-way |

The third row is the chapter's sentence made precise. An edge table marked "do
not go up" matters when the edge table is *also* held above, replicated up so
the top can aggregate it - which is a configuration an operator sets up
deliberately and then wants to be one-way. An edge table held only at the edge
needs no marking at all.

`tiers.sql` is the cluster side and it is two files in one. Sections 1 and 2
**read**: the identity payload unfiltered, then every configuration row grouped
by module, because which module carries the zone rows is not something this book
names and guessing would be worse than printing. Sections 3 and 4 **compute**:
the direction rule and the crossing test written again in SQL, from a
zone-to-tier map transcribed out of section 2 - a second independent reading of
three sentences, checkable against `direction.py` and against what a live
cluster does with a record.

## `direction.py`, as run

```

============================================================================
1. the direction from every node to every other
============================================================================

  node   zone   tier    note
  --------------------------------------------------
  n1     eu     1       edge
  n2     eu     1       edge
  n3     us     1       edge
  n4     hub    0       top
  n5     lab    -       zone carries no tier
  n6     -      -       no zone

     to:  n1      n2      n3      n4      n5      n6     
  n1     -       neither neither up      neither neither
  n2     neither -       neither up      neither neither
  n3     neither neither -       up      neither neither
  n4     down    down    down    -       neither neither
  n5     neither neither neither neither -       neither
  n6     neither neither neither neither neither -      

  30 ordered pairs: down 3, neither 24, up 3

  Most of the matrix is `neither`, and that is the design rather than
  a thin fixture: two nodes in one zone, a node with no zone, a zone
  with no tier and two zones on the same tier all answer `neither`,
  and only a genuine tier hop answers anything else.

============================================================================
2. the crossing test: membership and the hop together
============================================================================

A direction rule can only withhold a record from a node that would
otherwise have received it. So the two halves give different answers
and the test reports which one spoke.

  rate_card - a catalogue: written at the top, read below, must not climb back
      hold: every zone   no_up=yes  no_down=no
      of 30 pairs: 27 delivered, 0 stopped by membership, 3 by direction

  eu_events - an edge table - the one marking that matters, says the chapter
      hold: eu           no_up=yes  no_down=no
      of 30 pairs: 10 delivered, 20 stopped by membership, 0 by direction

  eu_rollup - an edge table replicated up to aggregate - what part 5 needs
      hold: eu,hub       no_up=yes  no_down=no
      of 30 pairs: 12 delivered, 15 stopped by membership, 3 by direction

  audit - must not go down: held at the top, never pushed to the edge
      hold: every zone   no_up=no   no_down=yes
      of 30 pairs: 27 delivered, 0 stopped by membership, 3 by direction

  scratch - no direction rule - the case a flat cluster is
      hold: every zone   no_up=no   no_down=no
      of 30 pairs: 30 delivered, 0 stopped by membership, 0 by direction

  `rate_card` is the chapter's first shape - configuration flows down
  and does not come back. `audit` is the mirror image. `eu_events` is
  stopped mostly by membership, because an edge table is held by one
  zone and the direction rule has little left to do - which is part 5.

============================================================================
3. the default, and two ways to get it wrong
============================================================================

The claim: a flat cluster can never be filtered by accident. Here is a
flat cluster - four nodes, no zones, no tiers - and the strictest
table there is, held everywhere with both booleans set.

  default                            filtered       of
  ------------------------------------------------------
  as shipped: unknown is neither            0       12
  unknown is up (filter to be safe)        12       12
  a missing tier reads as zero              0       12

  The first row is the claim and it holds: zero. The second is a
  cluster that replicates NOTHING - every pair reads as a tier hop
  upward, both booleans are set, and a flat deployment that never
  asked for tiers loses every copy of the table. The third is
  harmless here, because when every tier is missing they are all
  equal, so the hop is `neither` either way.

  The third default does its damage on a MIXED cluster, which is why
  the fixture has a zone with no tier:

  default                            filtered       of  changed
  --------------------------------------------------------------
  as shipped: unknown is neither            6       30        0
  unknown is up (filter to be safe)        24       30       18
  a missing tier reads as zero             12       30        6

  unknown is up (filter to be safe):
      n1->n5 n1->n6 n2->n5 n2->n6 n3->n5 n3->n6 n4->n5
      n4->n6 n5->n1 n5->n2 n5->n3 n5->n4 n5->n6 n6->n1
      n6->n2 n6->n3 n6->n4 n6->n5
  a missing tier reads as zero:
      n1->n5 n2->n5 n3->n5 n5->n1 n5->n2 n5->n3

  Reading a missing tier as zero makes the untiered zone look like the
  TOP tier. Everything else is then below it, so a record going into
  `lab` is going up and a `no_up` table never reaches it, while a
  record leaving `lab` is going down. A zone whose operator never set
  a tier gets the strongest possible position in the hierarchy, by
  omission.

  Which is the argument for the shipped default stated as a cost: the
  cluster could have made the unknown case strict, and strict is
  wrong in both directions - it either withholds everything or
  promotes the one zone nobody configured.

============================================================================
4. the booleans before the tier, and what a flag with no meaning does
============================================================================

The chapter: the two booleans existed on the wire long before they
meant anything, for a simple reason - nothing in the system defined
which direction was up. A zone was a label, and labels have no order.

So model that cluster: the field is set, and no direction can be
computed for any pair.

                                 filtered       of
  --------------------------------------------------
  tiers defined                         6       30
  no tier on any zone                   0       30

  Zero. For as long as no zone carried a tier, the flag was a no-op on
  every pair in the cluster - which is how it survived on the wire
  unimplemented: nothing broke, because nothing happened.

  And that is the part worth saying out loud. A flag that does nothing
  is not neutral when an operator sets it: they set `no_up` on a table
  they needed kept off the top tier, the cluster accepted the field,
  and the records climbed anyway. The system was not failing to
  enforce a rule - it was silently declining a promise it had already
  taken. The tier number did not add a feature; it made an existing
  field honest.

============================================================================
5. which marking actually matters
============================================================================

The chapter, about configuration flowing down: marking the catalogues
`do not go up` costs nothing because nothing below writes them, and
marking the edge's own tables the same way is what matters.

The first half is right for the reason given. The second half is where
the count disagrees with the sentence, so here is the count: for each
table, how many upward records does the DIRECTION rule stop that
MEMBERSHIP would not have stopped anyway?

  upward pairs in this fixture: 3 - n1->n4, n2->n4, n3->n4

  table       held by          upward membership direction
  ------------------------------------------------------------
  rate_card   every zone            3         0         3
  eu_events   eu                    3         3         0
  eu_rollup   eu,hub                3         0         3
  audit       every zone            3         0         0
  scratch     every zone            3         0         0

  `eu_events` is held by one zone, and every upward pair in this
  fixture points at a zone that does not hold it - so MEMBERSHIP stops
  all three and the `no_up` marking stops nothing. Marking it is not
  what matters; it is free and it is also idle.

  The marking does work on exactly two shapes. A table held by EVERY
  zone - the catalogue, the audit log - where there is no membership
  rule to stop anything, which is where all of part 2's direction
  refusals came from. And `eu_rollup`: an edge table that is ALSO held
  above, replicated up so the top can aggregate it. That one is the
  chapter's sentence made precise, because it is the only shape where
  an operator has deliberately placed an edge table above and then
  wants the copying to go one way.

  Which is a sharper rule than the chapter states, and it comes out of
  the arithmetic rather than from anywhere else:

    held by its own zone only   the direction rule is redundant
    held by every zone          the direction rule is the only rule
    held by its zone and above  the direction rule is the point

  And one caveat under all three. This counts pairs, not traffic: it
  assumes a record could travel on any upward pair, which is a
  property of the deployment rather than of the rules. With the
  write-origin field set, ex/p1/20-zone-write's other half, the
  catalogue's upward records are zero for a second and independent
  reason - nothing below is allowed to originate one.

============================================================================
6. what this cannot show
============================================================================

* The direction function is this file's reading of three sentences.
  The chapter says zero is the top, that the direction is neither for
  a same-zone peer, an unzoned node and an untiered zone, and that the
  crossing test combines membership with the hop. Everything else -
  that equal tiers in different zones are `neither`, that the test is
  consulted per peer rather than per record - is inferred.
* The two wrong defaults are not defects anybody reported. They are
  the two mistakes the sentence 'the default is the important part' is
  warning about, written down so the warning has a number.
* Nothing here is the product's code, and the one structural claim
  this file cannot test is the one about drift: that the scope
  computation calls one test per peer, so membership and direction
  cannot diverge. That is a property of having one function, which an
  enumeration over a model of that function cannot check -
  ex/p1/19-denominator is what it looks like when two places disagree.
* Part 4 models a cluster with the flag and no tiers. Whether the
  shipped code of that period computed `neither` or refused to
  evaluate the field at all is not recorded; both give zero filtered
  records, which is why the question did not arise.
* No deployment is deeper than two tiers anywhere in this book. The
  design's thousand nodes on two tiers and ten thousand on three are
  its own estimates, the live checks run on one tier boundary and six
  nodes, and nothing here changes that.
* Nothing is timed. A withheld record is a copy not made, and what a
  copy costs is chapter 01's hop at 1.46 ms, but how many records
  cross a tier boundary in a real deployment is not published.

all assertions hold.
```

## How to run it

```sh
python3 direction.py               # no arguments, no dependencies

psql -X -h <node> -f tiers.sql     # defaults for all three variables
psql -X -h <node> -v hold=eu,hub -v noup=yes -v nodown=no -f tiers.sql
```

## What to look for

- **Part 1's matrix, and how much of it is `neither`.** 24 of 30. Every
  default the chapter names is a cell in there, and the file asserts each one
  individually, so it fails if any of them stops being `neither`.
- **Part 3's first row against its second.** `0 of 12` against `12 of 12`,
  from one choice about what an unknown answer means.
- **And part 3's second table, which is where the third default bites.** The
  flat cluster is indifferent to it; the mixed one loses six pairs. A default
  that is harmless in the simple case and wrong in the mixed one is the kind
  that ships.
- **Part 4's zero.** Then read the paragraph under it, because the zero is the
  benign-looking half and the paragraph is the cost.
- **Part 5's `membership` and `direction` columns side by side.** `eu_events`
  reads `3` and `0`. That is the count the chapter's sentence does not expect,
  and the file asserts it along with the two shapes where the marking does
  work.
- **In `tiers.sql`, the module summary in section 2.** A module you did not
  expect carrying zone or shard rows is the leader-restriction gap from the
  chapter's §Where the argument fails, visible as a row count.
- **And any node naming a zone with no tier row of its own.** That node is
  untiered, and part 3's third default is what the two wrong readings would do
  with it.

## What it cannot show

- **The direction function is this file's reading of three sentences.** The
  chapter says zero is the top, that the direction is `neither` for a same-zone
  peer, an unzoned node and an untiered zone, and that the crossing test
  combines membership with the hop. That equal tiers in different zones are
  `neither`, and that the test is consulted per peer rather than per record, is
  inferred.
- **The two wrong defaults are not defects anybody reported.** They are the two
  mistakes the chapter's warning is about, written down so the warning has a
  number.
- **The one structural claim here cannot be tested by an enumeration.** That
  the scope computation calls one test per peer, so membership and direction
  cannot drift apart, is a property of having one function - and a model of
  that function cannot check it. `ex/p1/19-denominator` is what it looks like
  when two places disagree.
- **Part 4 models a cluster with the flag and no tiers.** Whether the shipped
  code of that period computed `neither` or declined to evaluate the field is
  not recorded; both give zero filtered records, which is why the question did
  not arise.
- **Part 5 counts pairs, not traffic.** It assumes a record could travel on any
  upward pair, which is a property of the deployment rather than of the rules.
  With the write-origin field set - `ex/p1/20-zone-write`'s other half - the
  catalogue's upward records are zero for a second, independent reason.
- **`tiers.sql` cannot read the map.** Section 2 prints the rows and section 3
  asks you to transcribe them, because this book names no call returning the
  placement map a node built. That is the gap, not an oversight: one call per
  node returning zone, tier and the direction to every peer would make this
  chapter's central claim checkable in one query.
- **Nor whether the other nodes agree.** A map read on one node is one reading;
  `ex/p1/20-map-from-rows` is the comparison, and it is the claim that matters,
  because every rule here is computed from the map and two nodes with different
  maps enforce different rules.
- **No deployment deeper than two tiers exists anywhere in this book.** The
  design's thousand nodes on two tiers and ten thousand on three are its own
  estimates; the live checks run on one tier boundary and six nodes.
- **Nothing is timed.** A withheld record is a copy not made, and a copy costs
  chapter 01's hop at 1.46 ms, but how many records cross a tier boundary in a
  real deployment is not published.

## Source

The tier number with zero as the top, the three things that follow from it, the
three `neither` defaults, "a flat cluster can therefore never be filtered by
accident", the booleans that existed on the wire before anything defined up,
and the three deployment shapes the rules are for are chapter 20's. The
membership half of the crossing test and the per-peer scope computation are the
same chapter's, read against chapter 19's party scoping. The read-time
sparse-plus-default resolution the routing field arrives through is chapter
16's. The hop at 1.46 ms is chapter 01's. The six-node fixture with an untiered
zone and an unzoned node, the two wrong defaults and their counts, the zero in
part 4 with the argument about a declined promise, and part 5's three-shape rule
are this file's and are **derived**.
