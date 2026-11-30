# 21-column-owner - one strategy, and a copy count nobody declared

**Class: Simulated** - `owner.py` is a self-contained model of declarative
placement over a six-node fixture, no cluster, no database, run on the
authoring machine, and the output below is its real output. `column.sql` needs
a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `owner.py`. `column.sql` needs one cluster node,
`psql`, `-v tbl=` and `-v col=` for the table and its owner column, and - for
its fourth section only - `-v zone=` read off its own first section.

**Chapter:** 1.21, *Sharding, and placement you can plan against*
**Supports:** §Two strategies - the declarative half; §One shape for several
spellings; §The same three points, and no check at the origin.

## What it shows

**The strategy does not determine how many copies of a row exist, and it reads
as if it does.** The chapter lists what the column may name in one sentence - a
zone name, a full node identifier, or a short identifier prefix - and that list
is a range from **0 copies to 6** on a six-node cluster. A node identifier
gives exactly one. A prefix gives however many identifiers begin that way,
which for a one-character prefix is every node. A zone name gives the zone's
*population*: two for a two-node zone, and **one for a zone that has one node
in it**. So the chapter's escape hatch - name a zone rather than a node and
redundancy comes back - is right, and the thing it depends on is a number the
placement rule does not contain. Chapter 20's minimum-size warning is the only
thing that notices when a named zone shrinks to one node, and a warning is not
a refusal.

**"The second narrows nothing" is worth a number, because it is a large one.**
Eleven rows, six nodes: reject-the-outsider stores **15** row copies across the
cluster and consume-the-outsider stores **66**. Reject narrows storage by 77%;
consume narrows it by nothing at all. What consume keeps is the other half -
the write gate still refuses a write from a node that does not own the row - so
a consume-the-outsider table is placed for **who may decide a row** and not for
where the bytes are. That matters downstream: chapter 23's repair has to visit
every node rather than the owners.

**And one flag that was taken away properly, which chapter 20 is the
counter-example to.** The short form carries the non-owner policy as flags; one
of them, a signature-ignoring flag, has been **refused when written** since
October 2026 rather than being quietly honoured. Put that beside chapter 20's
three per-node fields, which are in the tree, do nothing, and accept whatever
is written to them:

| | chapter 20 | chapter 21 |
|---|---|---|
| the field | three per-node fields | the signature flag |
| what it does | nothing | nothing |
| what a write of it does | is accepted | is **refused** |
| what an operator learns | nothing | immediately |

Same situation, opposite answers. A field that takes a value and does nothing
with it is indistinguishable from one that works; refusing the write is what
removing a flag looks like from outside. **This chapter's handling is the one to
copy**, and chapter 20's recorded decision to delete rather than wire is the
same conclusion reached a slower way.

**The missing fourth point, counted rather than conceded.** There is no
pre-check at the origin, because a node knows its own identity and not the live
ring, and the chapter concedes a round trip for a misrouted write. Over the
rows of a one-owner table with every node as the origin, **15 of 18
origin-and-row pairs are not the owner: 83%**. That is not an exception, it is
the arithmetic - one owner out of six nodes means five origins out of six are
somewhere else. What it costs is the part the chapter leaves open, and the two
readings are far apart:

| if a misrouted write is | the cost | where that lives |
|---|---|---|
| refused at the leader's gate | a round trip and an error | this chapter's own words |
| routed to the owner | a hop | chapter 27 |

Both may be true of different call paths, and neither is claimed here. The
denominator is claimed: whichever it is, it is what happens to five writes in
six.

**Then a case the chapter does not cover at all: a column value that names
nothing.** One per spelling in the fixture - a zone `apac` that does not exist,
a node `n9`, a prefix `n7` that matches nothing. Chapter 20 has the same hole
for a node's own zone label and answers it: an unmatched label is simply
unzoned, which collapses to flat. Carried over to a placement column, that
answer is not obviously the safe one, and the two readings are the two ends of
part 1's range - **0 copies, nowhere, or 6 copies, everywhere**. A row with no
holders is a row the cluster has nowhere to put, which is either a refusal
nobody documented or a row kept by whoever happened to write it. And the
exposure is larger than chapter 20's, for a reason that is only arithmetic: a
zone label is one value per node, and a placement column is **one value per
data row**.

`column.sql` is the cluster side, and its useful property is that the chapter's
claim has two halves that are not equally visible from one node:

- **present and not mine** - a node sees this by itself. Every row it holds is
  in front of it and the owner column says whose it is.
- **mine and missing** - a node cannot see this at all. A row it never received
  is indistinguishable from a row that was never written.

So one node answers half the question and the other half needs every node, or
the write side. The file also refuses to guess which identity field carries the
zone: it takes the zone back as a variable, the way
`ex/p1/20-zone-delete-refused` takes the row it is about to delete, because a
file that guesses a field name is a file that reports the wrong thing
confidently.

## `owner.py`, as run

```

============================================================================
1. one strategy, three spellings, and a copy count nobody declared
============================================================================

The strategy is "the column names the owner". The chapter lists three
things the column may name, in one sentence, as if the choice were
about convenience. It decides how many copies of the row exist.

  table     row  spelling    value   holders                copies
  ------------------------------------------------------------------------
  tenants   t1   zone name   eu      n1,n2                  2
  tenants   t2   zone name   us      n3,n4                  2
  tenants   t3   zone name   hub     n5                     1
  tenants   t4   zone name   apac    (none)                 0
  devices   d1   node id     n1      n1                     1
  devices   d2   node id     n3      n3                     1
  devices   d3   node id     n6      n6                     1
  devices   d4   node id     n9      (none)                 0
  sessions  s1   id prefix   n       n1,n2,n3,n4,n5,n6      6
  sessions  s2   id prefix   n1      n1                     1
  sessions  s3   id prefix   n7      (none)                 0

  Copies range from 0 to 6, and the range is not in the strategy -
  it is in what the operator happened to put in the column. A zone
  name gives the zone's population, which is two for `eu` and ONE for
  `hub`, so "name a zone to get redundancy" is only true of a zone
  that has more than one node in it. A node identifier gives exactly
  one. A prefix gives however many identifiers start that way, which
  for a one-character prefix is the whole cluster.

  The chapter's escape hatch - name a zone rather than a node and
  redundancy comes back - is right, and it is worth saying out loud
  that the thing it depends on is a number the placement rule does not
  contain. Chapter 20's minimum-size warning is the only thing that
  notices when a named zone shrinks to one node, and a warning is not
  a refusal.

============================================================================
2. "the second narrows nothing", as a number
============================================================================

The non-owner policy says what a node does with a row it does not own.

  reject the outsider    it refuses rows it does not own, and rows
                         that arrive anyway are dropped
  consume the outsider   it keeps a copy of every row, owned or not,
                         and keeps taking updates

Eleven rows, six nodes. Rows resident on each node under each policy:

  node               reject            consume
  --------------------------------------------
  n1                4 of 11           11 of 11
  n2                2 of 11           11 of 11
  n3                3 of 11           11 of 11
  n4                2 of 11           11 of 11
  n5                2 of 11           11 of 11
  n6                2 of 11           11 of 11

  total                  15                 66

  Reject stores 15 row copies across the cluster; consume stores 66.
  Reject narrows storage by 77%. Consume narrows it by 0%, which is
  what the chapter means, and the number is worth having because the
  word "placed" in a schema review does not distinguish the two.

  What consume does keep is the ownership half: the write gate still
  refuses a write from a node that does not own the row, so a
  consume-the-outsider table is placed for WHO DECIDES and not for
  where the bytes are. Chapter 19's write gate is the half that
  survives, and chapter 23's repair is what has to visit every node
  rather than the owners.

============================================================================
3. three flags, and the one that was taken away properly
============================================================================

The short form carries the non-owner policy as flags. The chapter names
three and says what became of the third.

  flag                   state     what it does now
  ----------------------------------------------------------------------
  reject the outsider    LIVE      refuses rows it does not own
  consume the outsider   LIVE      keeps and updates every row
  ignore the signature   refused   refused WHEN WRITTEN, since 2026-10

  2 of 3 are live, and the third is the interesting one, because
  chapter 20 has the same situation and the opposite answer.

                               chapter 20             chapter 21
  ------------------------------------------------------------------------
  the field                    three per-node fields  the signature flag
  what it does                 nothing                nothing
  what a write of it does      is accepted            is REFUSED
  what an operator learns      nothing                immediately

  A flag that cannot be made safe is better removed than left as a
  trap, and refusing the write is what removing it looks like from
  outside. The three unwired fields of chapter 20 accept the value and
  do nothing with it, which is the same decision taken the other way.
  This chapter's handling is the one to copy.

============================================================================
4. the missing fourth point, counted
============================================================================

No pre-check at the origin, because a node knows its own identity and
not the live ring. The chapter concedes a round trip. Over the rows
of `devices` whose column names a node that exists - `d4` names one
that does not, and is part 5's subject - every node as the origin:

  origin  d1    d2    d3
  ----------------------------------------
  n1      own   far   far
  n2      far   far   far
  n3      far   own   far
  n4      far   far   far
  n5      far   far   far
  n6      far   far   own

  15 of 18 origin-and-row pairs are not the owner: 83%.

  Which is the normal case and not an exception, and it is the normal
  case by arithmetic: one owner out of six nodes means five origins
  out of six are somewhere else. What that costs depends on something
  this chapter does not settle, and the two readings are far apart.

  if a misrouted write is            the cost           where
  ------------------------------------------------------------------------
  refused at the leader's gate       a round trip and   this chapter
                                     an error           
  routed to the owner                a hop              chapter 27

  The chapter's own words are "a round trip to learn that a write was
  misrouted", which is the first. Chapter 27 is named as how a node
  reads and writes rows it does not hold, which is the second. Both
  may be true of different builds or different call paths, and neither
  is claimed here. What is claimed is the denominator: whichever it
  is, it is what happens to five writes in six.

============================================================================
5. the case the chapter does not cover: a value that names nothing
============================================================================

Three of the eleven rows above name something the cluster does not
have: a zone `apac`, a node `n9`, a prefix `n7` that matches nothing.
One per spelling, which is the point - none of the three is checked.
Chapter 20 has the same hole for a node's own zone label and answers
it: an unmatched label is simply unzoned, which collapses to flat.
Carried over to a placement column, that answer is not obviously the
safe one, so both readings:

  row    value     no holders               collapses to flat
  ----------------------------------------------------------------------
  t4     apac      0 copies - nowhere       6 copies - everywhere
  d4     n9        0 copies - nowhere       6 copies - everywhere
  s3     n7        0 copies - nowhere       6 copies - everywhere

  3 of 11 rows, and the two readings are the extremes of the range in
  part 1: nowhere, or everywhere. For chapter 20's zone label the
  collapse is to "unrestricted", which is safe and silent. Here the
  collapse is to "unplaced", and a row with no holders is a row the
  cluster has nowhere to put - which is either a refusal nobody
  documented or a row that is kept by whoever happened to write it.

  Nothing validates the column's value. That is the same sentence
  chapter 20 writes about zone labels, and the consequence is larger
  here, because a zone label is one row per node and a placement
  column is one value per data row: there are as many chances to
  misspell it as there are rows.

============================================================================
6. what this cannot show
============================================================================

* Nothing here is the product's code. The three spellings, the two
  policies, the withdrawn flag and the three enforcement points are
  the chapter's; the copy counts, the storage comparison, the
  origin-and-row count and part 5's two readings are this file's.
* Whether a misrouted write is refused or routed is not settled here
  and decides part 4's cost. Both readings are stated and neither is
  claimed.
* What an unmatched column value does is not stated anywhere in this
  book. Part 5 is two readings of a silence.
* The fold of the short form and the longhand into one internal shape
  is checkable only from inside: both spellings reaching the same
  decisions is the claim, and this file models one shape rather than
  two spellings of it, so it cannot test the fold. column.sql reads
  the resolved rule back from a node, which is the nearest thing.
* Nothing is timed, and no row is ever written. A copy count is not a
  durability measurement: chapter 23 is what happens when one of the
  copies is wrong.

all assertions hold.
```

## How to run it

```sh
python3 owner.py                   # no arguments, no dependencies

# one node, twice: the first run prints the identity, the second classifies
psql -X -v tbl=tenants -v col=zone -f column.sql
psql -X -v tbl=tenants -v col=zone -v zone=eu -f column.sql

# the chapter's own check needs every node
for h in host-a host-b host-c; do
  echo "== $h"
  psql -X -h "$h" -v tbl=tenants -v col=zone -f column.sql
done
```

## What to look for

- **Part 1's copies column, read top to bottom.** 2, 2, 1, 0, 1, 1, 1, 6, 1,
  0. One strategy, one sentence in the chapter, and the whole range.
- **`t3` in particular.** A zone name, and one copy, because `hub` has one node
  in it. The escape hatch is only an escape hatch for a zone with a population.
- **Part 2's two totals**, 15 against 66, and then the 77% against 0%.
- **Part 3's four-row table.** The rows are the same until the third one.
- **Part 4's `far` count before its two readings.** The count holds under
  either reading; only the price changes.
- **Part 5's two columns being part 1's two extremes.** That is the finding -
  the unhandled case does not fail somewhere in the middle.
- **In `column.sql`, section 4's `not_mine` against section 3's policy.** The
  number means nothing until you know which policy the table has, which is why
  the file prints the resolved payload first and says so.
- **And section 4 skipping itself** when `zone=` is unset, rather than guessing
  the field.

## What it cannot show

- **Nothing here is the product's code.** The three spellings, the two
  policies, the withdrawn flag and the three enforcement points are the
  chapter's; the copy counts, the storage comparison, the origin-and-row count
  and part 5's two readings are this file's and are **derived**.
- **Whether a misrouted write is refused or routed** is not settled in this
  book for Part 1, and it decides part 4's cost. Both readings are stated and
  neither is claimed.
- **What an unmatched column value does is not stated anywhere.** Part 5 is two
  readings of a silence, not a report of behaviour.
- **The fold of the two spellings cannot be tested from outside.** Both
  spellings reaching the same decisions is the claim; this file models one
  shape rather than two spellings of it, and `column.sql` reads the folded
  shape back, which is as close as a reader gets.
- **No row is ever written, and nothing is timed.** A copy count is not a
  durability measurement - chapter 23 is what happens when one of the copies is
  wrong, and `ex/p1/21-one-owner` is what the copy count does to a commit
  level.
- **`column.sql` cannot see a row that should be here and is not**, which is
  the half of the chapter's claim that needs the whole cluster.
- **Nor can either file say anything about the ring.** The owner there is a
  function of the live peer set, this book names no call that returns it, and
  `ex/p1/21-ring-move` is the ring with no cluster at all.

## Source

The two strategies and the sentence listing what the column may name, the
declarative half being plannable, the two non-owner policies with "the second
narrows nothing", the short form and the longhand folded by one function, the
signature-ignoring flag refused when written since October 2026, the three
enforcement points, the deliberate absence of a fourth at the origin with a
round trip as its cost, and the zone-as-redundancy escape hatch are all chapter
21's. The minimum-size warning is chapter 20's, as are the three unwired
per-node fields and the unmatched-label collapse. The write gate is chapter
19's. Chapter 27 is named by this chapter as how a node reads and writes rows
it does not hold. The copy range, the storage comparison, the two-chapter flag
table, the origin-and-row count and part 5 are this file's and are **derived**.
