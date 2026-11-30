# 20-map-from-rows - the ordering was the thing, and one fact still has two sources

**Class: Simulated** - `gossip.py` is a self-contained model of two
propagation mechanisms and an enumeration over their disagreements, no
cluster, no database, run on the authoring machine, and the output below is its
real output. `map.sql` needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `gossip.py`. `map.sql` needs one cluster node and
`psql` and takes no variables, but it is only useful run on **every** node and
compared.

**Chapter:** 1.20, *Zones, tiers and the shape as data*
**Supports:** §The shape is rows, not deployment - the design that was taken
first and abandoned, the three unwired fields, and the claim that every node
builds the same map from the same rows.

## What it shows

**The abandoned design is not more wrong about anything, and that is the
finding.** One node changes zone, five observers each last heard at a different
point, and the belief columns under rows and under gossip are **identical** -
both mechanisms leave an observer holding whatever it last learned. What
differs is whether the observer can tell: **5 of 5 can detect staleness under
rows, 0 of 5 under gossip**, because only one of the two attaches a version to
the value. And a reconciliation story is exactly the code you have to write
when two values cannot be ordered. So the configuration table did not merely
save a wire field and a gossip path - **it brought an ordering with it, and the
ordering is the part that would have been expensive to add.** The chapter's
argument is right and its best reason is the one it does not give.

**Then a fact the chapter states twice without connecting the two statements.**
A node knows its own zone from its own instance configuration. There is also
one configuration row per node saying which zone that node is in. Two sources
for one fact, no stated precedence - and the chapter's own §Where the argument
fails names the thing that makes them independent: zone rows are not
leader-restricted, so a row naming a node's zone can be written by anyone who
can write a row, including on a node that is not that node. Of the four
reachable states, **three are disagreements**, and none of them needs anybody
to make a mistake twice.

**And the consequence is larger than the gap sounds, because the three
enforcement points do not read the same source.** Party scoping and the write
gate run on the leader, against the map. The apply runs on the receiver, which
knows its *own* identity and zone. In the agreeing state that is one source. In
the disagreeing state:

| site | reads | verdict |
|---|---|---|
| party scoping | the map: `eu` holds it | a candidate |
| the write gate | the map: `eu` may write | accepted |
| the apply | the node: I am in `us` | **dropped** |

The party counted it, the gate let it through, and the record was dropped - the
apply doing exactly what it is for. So the acknowledgement is the question, and
it has two answers with very different costs. **If the node acknowledges and
then drops, a commit at any level counting that node has one copy fewer than it
was promised and nothing anywhere says so. If it drops without acknowledging,
the commit waits for a peer that has decided not to answer** - which is a hang,
and chapter 19's own asymmetry says the hang is the better of the two. Which
one happens is not published, and it is the single most useful thing the author
could add to this chapter.

**The three dead fields fail in the worst way available: they accept the
value.** Of three paths an operator might take to set a node's zone, two are
live and one is read by nothing. A field that rejected a write would be a
documented absence; a field that takes the value and does nothing with it is
indistinguishable from one that works, until a record goes somewhere it should
not. Which is the argument for deleting rather than wiring them - wiring them
would make a third source for a fact that already has one too many.

`map.sql` is the cluster side, and it is built around one distinction that
matters more than anything else it prints. It emits **two digests, one over the
inputs and one over the outputs**, and the pair separates two things that look
identical from a single node:

- **different rows, different map** - replication is behind. Ordinary,
  bounded, clears by itself.
- **the same rows, a different map** - the rebuild differs. That is a defect,
  and chapter 20 already records one of its shapes.

Run it on every node, compare the pairs. And run it twice on one node a minute
apart first: if the map digest moves while nothing is being configured, the map
is being rebuilt from something other than those rows and every reading is
void.

## `gossip.py`, as run

```

============================================================================
1. two designs for one fact, and what each one needs
============================================================================

                           peer field a configuration row
  ----------------------------------------------------------------------
  a new wire field         yes        no - rows already replicate
  a gossip path            yes        no - the same path as a row
  a reconciliation story   yes        no - rows have a commit order
  a recovery story         yes        no - chapter 13 has one
  read-time resolution     to write   already there, chapter 16
  a version on the value   no         yes, free - the row has one

  Four new mechanisms against none. That is the chapter's argument and
  it does not need a simulation; what needs one is the fourth row,
  because `a reconciliation story` sounds like work avoided and is
  actually a property acquired.

============================================================================
2. what gossip cannot do, which is not what it gets wrong
============================================================================

One node changes zone. Five observers each last heard about it at a
different point. The timeline is the same for both mechanisms, so the
question is not who is right - it is who can tell.

  n5 zone over five versions: v1=eu, v2=eu, v3=us, v4=us, v5=us

  observer  heard    believes   under rows     under gossip
  ------------------------------------------------------------------
  n1        v1       eu         version v1     a bare value
  n2        v2       eu         version v2     a bare value
  n3        v3       us         version v3     a bare value
  n4        v4       us         version v4     a bare value
  n5        v5       us         version v5     a bare value

  The two belief columns are IDENTICAL, and that is the finding. The
  abandoned design is not more wrong about anything: both mechanisms
  leave an observer holding whatever it last learned.

                                             rows     gossip
  ------------------------------------------------------------
  distinct beliefs held at once                 2          2
  observers that can detect this                5          0
  a pair can order its two values             yes         no
  recovery is a known mechanism               yes   to write

  Both mechanisms divide the cluster the same way. Only one of them
  lets a node ask whether it is behind, because only one attaches a
  version to the value - and a reconciliation story is exactly the
  code you have to write when two values cannot be ordered.

  Which is why the row is cheaper than it looks. The configuration
  table did not merely save a wire field and a gossip path; it brought
  an ordering with it, and the ordering is the part that would have
  been expensive to add.

============================================================================
3. one fact, two sources, no stated precedence
============================================================================

The chapter, in consecutive sentences: a node knows one thing about
itself from its own instance configuration, the name of the zone it is
in - and there is one configuration row per node saying which zone
that node is in.

Those are two places the same fact lives. If the node writes its own
row from its own instance configuration, the row is a replication
channel and they cannot disagree for long. If they are independent,
they can - and the chapter names the thing that makes them
independent, two pages later:

  Zone and placement rows are not leader-restricted. The design own
  comment says the zone and shard modules should be - write by top
  only - and they are not in that list.

So a row naming a node zone can be written by anyone who can write a
row, including on a node that is not that node. Four reachable states:

  its config its row    agree?   what the cluster does
  --------------------------------------------------------------------
  eu         eu         yes      the only state the chapter describes
  eu         us         NO       see part 4 - the points disagree
  eu         (none)     n/a      unzoned in the map, zoned to itself
  (none)     eu         n/a      zoned in the map, flat to itself

  Three of the four are reachable without anybody making a mistake
  twice. The third is a node that joined before its row was written;
  the fourth is a node whose own configuration lost the setting while
  its row kept it, which is a rebuild from a template away.

============================================================================
4. and the three points may not read the same source
============================================================================

The chapter says what each site knows:

  party scoping   runs on the leader, against the placement map
  the write gate  runs on the leader, against the map
  the apply       runs on the receiver, which knows its OWN identity
                  and zone

The first two read the map. The third reads the node. In the agreeing
state that is one source; in the disagreeing state it is two, and the
outcomes are not symmetrical.

  a table routed to: the map says this node is in it, the node
  disagrees

  site             reads                  verdict
  --------------------------------------------------------------
  party scoping    the map: eu holds it   a candidate
  the write gate   the map: eu may write  accepted
  the apply        the node: I am in us   DROPPED

  The party counted it. The gate let it through. The record arrived
  and was dropped - not stored and hidden, which is the apply doing
  exactly what it is for.

  So the acknowledgement is the question. If the node acknowledges and
  then drops, a commit at any level counting that node has one copy
  fewer than it was promised, and nothing anywhere says so. If it
  drops and does not acknowledge, the commit waits for a peer that has
  decided not to answer - which is a hang, and chapter 19 part 3 is
  why a hang is the better of the two.

  Which of the two happens is not published. This book describes the
  apply as dropping a record and does not say whether the drop is
  reported to the prepare, and that is the single most useful thing
  the author could add to this chapter.

  And the reachability is not hypothetical. It needs one row written
  by one process that was not supposed to be able to write it, which
  is the gap the chapter already records - so this is not a new
  defect, it is a consequence of a known one, and the consequence is
  larger than the gap sounds.

============================================================================
5. three dead fields, and why that is worse than none
============================================================================

The chapter: three per-node fields from the original design are still
in the tree, unwired, and the decision recorded about them is to
delete them - a dead field beside a live map is the confusing
half-state, not a fallback.

Counted as paths an operator might take to set a node zone:

  path                             state   what it affects
  ------------------------------------------------------------------------
  its own instance configuration   LIVE    its own identity, nothing else
  a configuration row for it       LIVE    the map every node reads
  the per-node field on the peer   dead    accepted, stored, read by nothing

  2 of 3 paths are live, and the dead one fails in the worst way
  available: it accepts the value. A field that rejected a write would
  be a documented absence; a field that takes the value and does
  nothing with it is indistinguishable from a field that works, until
  a record goes somewhere it should not.

  Which is the argument for deleting rather than wiring them. Wiring
  them makes a third source for the fact part 3 already shows has two
  too many.

============================================================================
6. what this cannot show
============================================================================

* Part 1 is the chapter's own argument tabulated, not a measurement.
  What a wire field, a gossip path and a reconciliation story would
  have cost in code is not published and could not be measured from
  outside anyway.
* Part 2's timeline is a model with one changing value and five
  observers. It makes a structural point - a version can be ordered
  and a bare value cannot - and the numbers in it are illustration.
* Part 3 is a reading of two sentences that the chapter does not
  connect, plus a gap it records separately. Whether a node writes its
  own zone row, and what happens if its own configuration and its row
  disagree, is not stated anywhere in this book.
* Part 4's consequence depends on one unpublished fact: whether a
  dropped record is reported to the prepare. Both branches are stated
  and neither is claimed.
* The three dead fields are named in the chapter as three. Which three
  and what they were for is not reproduced here, because the decision
  recorded about them is to delete them and their names would be the
  only thing a reader could do nothing with.
* Nothing here is the product's code, and nothing is timed. map.sql is
  the read that would show whether the maps agree on a live cluster,
  and it cannot read a map either - only what each node resolves from
  one.

all assertions hold.
```

## How to run it

```sh
python3 gossip.py                  # no arguments, no dependencies

for h in host-a host-b host-c; do
  echo "== $h"; psql -X -h "$h" -f map.sql
done

# or just the two digests, side by side
for h in host-a host-b host-c; do
  printf '%-20s ' "$h"
  psql -X -h "$h" -At -f map.sql | grep -E 'digest'
done
```

## What to look for

- **Part 2's two belief columns being the same.** That is the whole setup for
  the row under them, and the file asserts they are identical - so it fails if
  the model stops making the honest comparison.
- **Then `5` against `0` in the summary.** Detectability, not correctness.
- **Part 1's fourth row read in that light.** "A reconciliation story: yes /
  no" looks like saved work and is an acquired property.
- **Part 3's `agree?` column.** One `yes`, one `NO`, two `n/a`. The two `n/a`
  rows are the ones reachable without anybody being careless - a node that
  joined before its row was written, and a node rebuilt from a template that
  lost the setting.
- **Part 4's three-row table, in order.** The verdicts are `a candidate`,
  `accepted`, `dropped`, and the order is the protocol order.
- **And the paragraph after it, which is two branches and no answer.** Neither
  is claimed, because the fact that decides between them is not published.
- **Part 5's `dead` row and its third column.** `accepted, stored, read by
  nothing`.
- **In `map.sql`, the pair of digests rather than either one.** Section 4 is
  the reading, and `input same, map DIFFERENT` is the only combination that is
  a defect.

## What it cannot show

- **Part 1 is the chapter's own argument tabulated, not a measurement.** What a
  wire field, a gossip path and a reconciliation story would have cost in code
  is not published and could not be measured from outside.
- **Part 2's timeline is a model** with one changing value and five observers.
  It makes a structural point - a version can be ordered and a bare value
  cannot - and the numbers in it are illustration.
- **Part 3 is a reading of two sentences the chapter does not connect**, plus a
  gap it records separately. Whether a node writes its own zone row, and what
  happens when its own configuration and its row disagree, is not stated
  anywhere in this book.
- **Part 4's consequence rests on one unpublished fact** - whether a dropped
  record is reported to the prepare. Both branches are stated and neither is
  claimed.
- **The three dead fields are named in the chapter as three.** Which three and
  what they were for is not reproduced, because the recorded decision is to
  delete them and their names would be the only thing a reader could do nothing
  with.
- **`map.sql` cannot read a map either.** It reads what a node *resolves*,
  which is downstream: two nodes could resolve the same value from different
  maps, and a node could hold a zone in its map that no table rule names, so
  nothing there would show it. One call returning the placement map a node
  built is the read surface this chapter is missing, and
  `ex/p1/20-zone-delete-refused` and `ex/p1/19-denominator` name the same
  absence about their own subjects.
- **Nor can it ask another node what that node believes its own zone to be.**
  Which is exactly the pair part 3 is about.
- **Nothing is timed**, and a digest is a reading at a moment: a cluster that
  is quiet while you take it is not evidence about a cluster under
  configuration changes.

## Source

The abandoned peer-record design with its wire field, gossip path and
reconciliation story, the configuration table that already replicates and
already resolves at read time, the three unwired per-node fields with the
recorded decision to delete them, the sentence that a node knows its own zone
from its instance configuration, the row per node and row per zone, the three
enforcement points with what each site knows, and the note that zone and
placement rows are not leader-restricted are all chapter 20's. The read-time
sparse-plus-default resolution is chapter 16's; the roster's recovery story is
chapter 13's; the asymmetry that makes a hang the better failure is chapter
19's. The detectability comparison in part 2, the four-state table in part 3,
the gate-against-apply consequence in part 4 and the three-path count in part 5
are this file's and are **derived**.
