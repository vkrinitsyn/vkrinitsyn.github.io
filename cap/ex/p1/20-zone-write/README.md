# 20-zone-write - two fields, two questions, and the four nodes that never see it

**Class: Simulated** - `routing.py` is a self-contained enumeration, no cluster,
no database, run on the authoring machine, and the output below is its real
output. `zone-write.sh` needs a cluster with two zones, was **not run**, and
shows no output.
**Requires:** Python 3 for `routing.py`. `zone-write.sh` needs four or more
nodes in at least two zones, `pgbench`, `IN_ZONE`, `OUT_ZONE`, `TOP` and
`NODES` in the environment, and three encoded routing rules from the operator
tool in `CFG_ZONED`, `CFG_MIRROR` and `CFG_FLAT`.

**Chapter:** 1.20, *Zones, tiers and the shape as data*
**Supports:** §Three enforcement points, again - "which zones may write is a
different question from which zones hold the rows" - §What the live checks
prove, whose first check is a fan-out count, and §Where the argument fails,
whose last paragraph is about a zone name that matches nothing.

## What it shows

The routing field has four parts. This file is about two of them, and
`ex/p1/20-tier-direction` is about the other two.

**The middle enforcement point earns its place, and the number is 8 of 25.**
Of the zoned (table, node) pairs on a five-table fixture, eight are pairs where
the zone **holds** the table and **may not write** it - and a system with only
the party-scoping rule accepts every one of them. They are not an edge case
either: they are the whole point of two of the five tables. A read-only mirror
is held at the edge so reads are local and written at the top so the edge
cannot change it, which needs the two fields to say different things, and a
catalogue is the same shape with every zone holding it.

**The chapter's first live check is a column.** `eu_events` is held by one
two-node zone, so a write to it touches 2 nodes of 6 and **four never see the
record** - 67% of the cluster doing no work for that write. It is also the only
column here that improves as the cluster grows, because the zone stays at two.

**And the number to read twice is the denominator, not the fan-out.** Two nodes
out of six is not a minority of this table's holders, it is all of them, so a
majority commit on `eu_events` asks for one acknowledgement and gets it. A
reader who expects a two-of-six write to be refused is applying a cluster-wide
majority to a table that was never cluster-wide - which is the mistake
`ex/p1/19-denominator` is about a cluster making in code.

**Then the finding this chapter is a sentence short of.** §Where the argument
fails says a node whose zone label matches no zone it knows about is simply
unzoned, "which is the safe direction and also the silent one". Safe is doing
a lot of work there, and the enumeration splits it in two, because *unzoned* at
the write gate has two readings and the chapter picks neither:

| reading | tables the node may write | what a typo costs |
|---|---|---|
| the zone rule still applies | 1 of 5 | the node cannot write a single zoned table - **loud** |
| the zone rule does not fire | 5 of 5 | the node can write the two it must not - **silent** |

Neither column is safe and they are not the same kind of unsafe. The chapter's
phrase is true of the two **direction** booleans, where an unzoned node has no
direction, nothing fires and no record is withheld. It does not transfer to the
write-origin field, where the absence of a zone is not the absence of a
question. Which of the two the build does is a question for the author, and it
matters: one of them is a correctness hole and the other is an availability
one.

**The third enforcement point refuses nothing here, and that is a finding too.**
The apply - a record arriving at a node outside the routing is dropped rather
than stored and hidden - cannot fire on any of the 30 pairs, because the
fan-out was computed from the same map the receiver holds. For it to have
anything to do, two maps must differ, and this chapter and the last name every
way that happens: a zone that changed in flight, a deleted zone row leaving a
stale entry, a label matching nothing. So the apply is insurance against the
other two files in this chapter rather than a rule with cases of its own -
which is also why the delete gap survived as long as it did. In a cluster where
nothing is deleted, the stale map and the live map are the same map.

`zone-write.sh` is the cluster side, and phase 3 is the reason it exists: it
**asks every node directly** whether it has the row. That is the only way to
count "reaches none of the other four", and a query routed through the cluster
would answer from a holder and tell you nothing. It also carries the check that
matters more than the count - a non-holder answering with a count above zero is
the apply point failing, which is worth stopping for.

## `routing.py`, as run

```

============================================================================
1. the fixture, and the map every node builds from the same rows
============================================================================

  node   zone   tier   note
  --------------------------------------------------------------
  n1     eu     1      edge
  n2     eu     1      edge
  n3     us     1      edge
  n4     us     1      edge
  n5     hub    0      top tier
  n6     -      -      unzoned - the chapter says this collapses to flat

  Six nodes, three zones, one tier boundary - the shape chapter 20's
  live checks run on. The zone and tier come from configuration rows,
  so this table is not deployment, it is a SELECT.

============================================================================
2. every origin against every table
============================================================================

  eu_events - an edge table whose point is that it stays where it is made
      hold: eu             write: eu          no_up=yes
      n1   accepted  zone eu may originate
      n2   accepted  zone eu may originate
      n3   refused   zone us: neither holds nor writes
      n4   refused   zone us: neither holds nor writes
      n5   refused   zone hub: neither holds nor writes
      n6   refused   unzoned, table names its writers
      fan-out: 2 of 6 - n1,n2

  us_events - the same, in the other edge zone
      hold: us             write: us          no_up=yes
      n1   refused   zone eu: neither holds nor writes
      n2   refused   zone eu: neither holds nor writes
      n3   accepted  zone us may originate
      n4   accepted  zone us may originate
      n5   refused   zone hub: neither holds nor writes
      n6   refused   unzoned, table names its writers
      fan-out: 2 of 6 - n3,n4

  rate_card - a catalogue: written once at the top, read everywhere below
      hold: every zone     write: hub         no_up=yes
      n1   refused   zone eu holds it, cannot write
      n2   refused   zone eu holds it, cannot write
      n3   refused   zone us holds it, cannot write
      n4   refused   zone us holds it, cannot write
      n5   accepted  zone hub may originate
      n6   refused   unzoned, table names its writers
      fan-out: 6 of 6 - n1,n2,n3,n4,n5,n6

  eu_mirror - a read-only mirror - held at the edge, written at the top
      hold: eu,us          write: hub         no_up=no
      n1   refused   zone eu holds it, cannot write
      n2   refused   zone eu holds it, cannot write
      n3   refused   zone us holds it, cannot write
      n4   refused   zone us holds it, cannot write
      n5   accepted  zone hub may originate
      n6   refused   unzoned, table names its writers
      fan-out: 4 of 6 - n1,n2,n3,n4

  scratch - unconfigured, so flat - the case that must keep working
      hold: every zone     write: any zone    no_up=no
      n1   accepted  zone eu may originate
      n2   accepted  zone eu may originate
      n3   accepted  zone us may originate
      n4   accepted  zone us may originate
      n5   accepted  zone hub may originate
      n6   accepted  no writer list - any origin
      fan-out: 6 of 6 - n1,n2,n3,n4,n5,n6

  30 pairs: 12 accepted, 18 refused at the write gate.

============================================================================
3. the two questions are not one question - counted
============================================================================

The chapter says a system with only the holding rule would let any
holder originate a change. Here is how many writes that is on this
fixture: the pairs where the zone HOLDS the table and may NOT write
it.

  table       node  zone   holds?   may write?
  --------------------------------------------------
  rate_card   n1    eu     yes      NO
  rate_card   n2    eu     yes      NO
  rate_card   n3    us     yes      NO
  rate_card   n4    us     yes      NO
  eu_mirror   n1    eu     yes      NO
  eu_mirror   n2    eu     yes      NO
  eu_mirror   n3    us     yes      NO
  eu_mirror   n4    us     yes      NO

  8 of 25 zoned pairs. A system with only the party-scoping rule
  would accept every one of them, and each one is a write the
  deployment exists to prevent.

  They are not an edge case either - they are the whole point of two
  of the five tables. `eu_mirror` is held at the edge so reads are
  local and written at the top so the edge cannot change it, which is
  a read-only downstream mirror, and it needs the two fields to say
  different things. `rate_card` is the same shape with every zone
  holding it.

============================================================================
4. the four nodes that never see it
============================================================================

The chapter's first live check: a write originating in a minority zone
is accepted, lands on both nodes of that zone, and reaches none of the
other four.

  table         fan quiet   share   never see it
  --------------------------------------------------------------
  eu_events       2     4     67%   n3,n4,n5,n6
  us_events       2     4     67%   n1,n2,n5,n6
  rate_card       6     0      0%   none
  eu_mirror       4     2     33%   n5,n6
  scratch         6     0      0%   none

  `eu_events` touches 2 nodes of 6, so 4 never see the record and 67%
  of the cluster does no work for that write. That is the scaling
  claim of chapters 19 and 20 in one column, and it is the only
  column here that improves as the cluster grows: the zone stays at
  two.

  And the number to read twice is the DENOMINATOR, not the fan-out.
  Two nodes out of six is not a minority of this table's holders - it
  is all of them, so a majority commit on `eu_events` asks for one
  acknowledgement and gets it. A reader who expects a two-of-six
  write to be refused is applying a cluster-wide majority to a table
  that was never cluster-wide; ex/p1/19-denominator is the file about
  a cluster that made exactly that mistake in code.

============================================================================
5. the typo, and the sentence that covers neither outcome
============================================================================

Where the argument fails: nothing checks that the zone a node names
in its own configuration is a zone the cluster knows about, so a node
whose label matches nothing is simply unzoned - which the chapter
calls the safe direction and also the silent one.

Safe is doing a lot of work in that sentence, and the enumeration
splits it. `n6` is that node. Two readings of what unzoned means at
the write gate:

  reading                  accepted  refused   what a typo costs
  ----------------------------------------------------------------------
  the rule still applies          1        4   cannot write a zoned table
  the rule does not fire          5        0   can write what it must not

  Neither column is safe, and they are not the same kind of unsafe.
  Under the first reading a mistyped zone takes a node out of service
  for every table that names its writers - which is loud, and
  recoverable by fixing the string. Under the second it hands that
  node write access to tables the deployment exists to keep it away
  from - which is silent, and recoverable only by noticing.

  The chapter's phrase is true of the two DIRECTION booleans, where
  an unzoned node has no direction, nothing fires, and no record is
  withheld. It does not transfer to the write-origin field, where the
  absence of a zone is not the absence of a question. That is one
  sentence this chapter is missing, and ex/p1/20-tier-direction is
  where the half the sentence is right about is checked.

============================================================================
6. the third point refuses nothing here, and that is a finding too
============================================================================

Of the three enforcement points this file exercises two. The apply - a
record arriving at a node outside the routing is dropped rather than
stored and hidden - cannot fire on any of the 30 pairs above, because
the fan-out was computed from the same map the receiver holds.

For the apply point to have anything to do, two maps must differ, and
this chapter and the last name every way that happens:

  the zone changed while the statement was in flight  (chapter 19)
  a deleted zone row left a stale entry in the map    (this chapter)
  a node's own zone label matches no zone that exists (part 5)

  So the third point is insurance against the other two files in this
  chapter rather than a rule with cases of its own - which is also
  why the delete gap survived so long: in a cluster where nothing is
  deleted, the stale map and the live map are the same map.

============================================================================
7. what this cannot show
============================================================================

* The fixture is chapter 20's shape, not its fixture. Six nodes, one
  zone pair and one tier boundary is what the live checks run on; the
  zone names, the table names and the five routing rules here are
  this file's, chosen to make the two-field distinction visible.
* The write gate's SQL state is not claimed. The chapter says a write
  originating in a zone that may not write the table is refused and
  does not say with what, so `zone-write.sh` prints what comes back
  rather than asserting a code.
* Part 5 is two readings of one sentence, not a measurement of the
  code. Which one the build does is a question for the author, and it
  matters: one of the two is a correctness hole and the other is an
  availability one.
* `no_up` and `no_down` are carried here and never used. The
  direction rules need a tier comparison between two nodes, which is
  ex/p1/20-tier-direction - this file is about the other two parts of
  the same field.
* Nothing is timed. The 67% is a count of nodes that do no work, not
  a measured saving: what a quiet node costs is a round trip it does
  not make, 1.46 ms by chapter 01's decomposition, but how many hops
  a write makes to a non-holder is not published.
* The map is assumed identical on every node, which is this chapter's
  central claim. ex/p1/20-map-from-rows is where it is tested against
  the alternative the design abandoned.

all assertions hold.
```

## How to run it

```sh
python3 routing.py                 # no arguments, no dependencies

export IN_ZONE=host-a OUT_ZONE=host-b TOP=host-c
export NODES="host-a host-b host-c host-d"
export PGDATABASE=... PGUSER=...
export CFG_ZONED=... CFG_MIRROR=... CFG_FLAT=...
./zone-write.sh
```

## What to look for

- **Part 3's eight rows.** Each is a write that a system with one field would
  accept. `rate_card` and `eu_mirror` between them are four nodes each, and
  both tables exist for the distinction.
- **Part 4's `quiet` column.** 4 of 6 on an edge table, 0 of 6 on a catalogue.
  The same field produces both, which is the point of putting the shape in
  rows.
- **Part 5's two rows, read as a pair.** `1 accepted / 4 refused` against
  `5 accepted / 0 refused`, from one sentence of the chapter. The file asserts
  the two readings disagree, so it fails if the fixture stops testing it.
- **That `scratch` is accepted from all six nodes**, the unzoned one included.
  A table with no zone rule has to keep working through the same code, and the
  file asserts it.
- **In `zone-write.sh`, phase 2 cell 4.** The in-zone node writing
  `mirror_rows`: it holds the rows, it serves reads from them, and it may not
  change them. If that cell succeeds, this cluster does not have the
  distinction.
- **Phase 3's shape, not its numbers.** Two nodes with a count on `zone_rows`
  and the rest without; every node with a count on `flat_rows`.
- **And the settle wait beside it.** A zero can mean "not a holder" or "has not
  arrived yet", and only one of those is interesting. Raise `SETTLE` rather
  than trust a shape that looks wrong.

## What it cannot show

- **The fixture is chapter 20's shape, not its fixture.** Six nodes, one zone
  pair and one tier boundary is what the live checks run on; the zone names,
  the table names and the five routing rules are this file's, chosen to make
  the two-field distinction visible. No deployment anywhere was measured.
- **Part 5 is two readings of one sentence, not a measurement of the code.**
  The file says which consequence follows from each and does not claim to know
  which one ships.
- **No SQL state is claimed for either refusal.** The chapter says a write
  originating in a zone that may not write the table is refused and does not
  say with what, so the script prints what comes back.
- **`no_up` and `no_down` are carried and never used.** The direction rules
  need a tier comparison between two nodes; `ex/p1/20-tier-direction` is that
  half of the same field.
- **Nothing is timed in the simulation.** The 67% is a count of nodes that do
  no work, not a measured saving: what a quiet node costs is a round trip it
  does not make, 1.46 ms by chapter 01's decomposition, but how many hops a
  write makes to a non-holder is not published.
- **The map is assumed identical on every node**, which is this chapter's
  central claim. `ex/p1/20-map-from-rows` tests it against the alternative the
  design abandoned - and it matters here, because phase 3 reads every node and
  a disagreement in the map would show up as a fan-out that looks wrong rather
  than as an error.
- **The apply point cannot be provoked.** Phase 3's warning about a non-holder
  answering with a count is a check against it, not a test of it.

## Source

The four-part routing field, the three enforcement points with their zone
meanings, the read-only-mirror justification for the write-origin field, the
six-node live checks and their three assertions, the minority-zone reading of
the first check, and the paragraph about a zone name that matches nothing are
chapter 20's. The denominator rule the fan-out is read against is chapter 19's,
as is the union-versus-intersection distinction behind `fan_out`. The
read-time sparse-plus-default resolution the routing field is read through is
chapter 16's, as is the refusal of `half` and `all` on a placed table. The hop
at 1.46 ms is chapter 01's. The five-table fixture, the 8-of-25 count, the
quiet-node share and the two readings in part 5 are this file's and are
**derived**.
