# 21-one-owner - the same promise in different handwriting

**Class: Simulated** - `levels.py` is a self-contained enumeration over the
commit levels, the cluster sizes and the holder counts, using the level
arithmetic as chapters 16, 19 and 21 state it. No cluster, no database, run on
the authoring machine, and the output below is its real output. `levels.sh`
needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `levels.py`. `levels.sh` needs three or more nodes,
`NODES` and `TBL` in the environment, and one encoded configuration row per
level under test from the operator tool - `CFG_RING`, `CFG_NONE`,
`CFG_NODES0`, `CFG_NODES2`, `CFG_NODES3`, `CFG_HALF`, `CFG_ALL`. Any left
unset is skipped and reported as skipped. It creates and drops its own table
and leaves the configuration rows it wrote.

**Chapter:** 1.21, *Sharding, and placement you can plan against*
**Supports:** §One owner per key, which is the code and not the design - the
commit levels that cannot be honoured, the refusal landing where the
configuration is written, and the zone escape hatch.

## What it shows

**Every level that commits on a one-owner table commits with one copy.** That
is the chapter's own sentence, and it is worth seeing as a column: across the
seven configurations - the five levels, with the written count at four of its
values - the copies column holds no number other than 1. Two are refused where
the configuration is written, two are accepted there and capped at commit, and
three ask for nothing and get it.

**Then the finding: the line between a refusal and a cap is drawn on how the
number was spelled.** Chapter 19 states the principle behind the two
treatments - *refuse the promise the cluster cannot keep, cap the instruction
it can only partly follow* - and on a one-owner table the two groups do not
divide that way at all:

| | written by hand | derived from a set |
|---|---|---|
| levels | `nodes0` … `nodes n` | `half`, `all` |
| can exceed the party | yes | yes, here |
| treatment | cap and warn | refuse |
| the operator learns | in five minutes | immediately |

`all` on a six-node cluster asks five peer acknowledgements of a party of one
and is **refused**. `nodes6` asks five peer acknowledgements of a party of one
and is **accepted**, then capped to zero. They are the same promise in
different handwriting, and only one of them is turned away.

**And the cap is not partial, which is what the principle was about.**
`nodes3` asks for two acknowledgements and receives **none**, and the cluster
calls that capping an instruction it could partly follow. It followed none of
it. Chapter 19's own example of the cost - "an operator who asked for three
copies on a two-node zone has two" - is a cap that kept most of the
instruction. On a one-owner table the same mechanism keeps nothing, and the
sentence that justifies capping rather than refusing stops being true exactly
where the placement rule is strongest.

**A smaller one, from the other side of the same table.** On a ring-placed
table the two cheapest levels do not describe a reachable state. `nodes0`
means *the origin alone*, the origin is almost never the owner - five times in
six on a six-node cluster, which `ex/p1/21-column-owner` counts - so the level
that promises one copy on the writer promises a copy in the one place the row
is not allowed to be. What the cluster does about that belongs to the write
gate, not the level, and whether such a write is refused or routed is the
question that directory states both readings of.

**The escape hatch, priced.** Chapter 21's way out is to let the column name a
zone rather than a node, so the row's holders are every node of that zone.
Over the same six nodes:

| placement | most copies reachable at commit |
|---|---|
| no placement rule | **4** |
| a zone with two nodes | 2 |
| a zone with one node | 1 |
| the ring - one owner | 1 |

Two things fall out of it. A zone with two nodes in it is the only *placed*
shape that can put a second copy inside the commit, and it does so through
`nodes2` - the written count - because `half` and `all` are refused on
anything placed. And a zone with one node in it is the ring with extra steps:
the escape hatch is the zone's population, which the placement rule does not
contain, and chapter 20's minimum-size warning is the only thing watching it.
The table with **no** rule is the most durable shape here, which is chapter
19's finding about plannability arriving again from the durability side.

`levels.sh` is the cluster side, and it exists because three outcomes that are
indistinguishable in a design document are obvious in a terminal:

- **refused when written** - the configuration row will not go in, and the
  level never reaches a commit. The loud outcome.
- **capped at commit** - the row goes in, the write commits, and fewer nodes
  hold the row than were asked for. Two censuses, one at commit and one after
  a settle, and the gap between them is the window the apply fills.
- **waited** - `57014`, because the write is run under `statement_timeout`.
  That is the outcome meaning the cap did not apply, and it is chapter 19's
  own account of what fixing only the visible half of its defect would have
  produced.

It asks **every node directly** whether it holds the row rather than asking
one node what it believes about the others, for the same reason
`ex/p1/20-zone-write` does: the apply point is what is under test.

## `levels.py`, as run

```

============================================================================
1. the five levels on a table with one owner
============================================================================

Six nodes, a ring-placed table, the row's one owner originating its
own write - the lucky case, and part 3 is the other one. Seven rows
for five levels: the written count is shown at four of its values.

  level       asks   gets  copies verdict                who is told
  --------------------------------------------------------------------------
  none           0      0       1 honoured               nobody
  nodes0         0      0       1 honoured               nobody
  nodes1         0      0       1 honoured               nobody
  nodes2         1      0       1 capped and warned      a periodic warning
  nodes3         2      0       1 capped and warned      a periodic warning
  half           3      -       - REFUSED at configure   the operator, now
  all            5      -       - REFUSED at configure   the operator, now

  Every level that commits, commits with ONE copy. That is the
  chapter's sentence and it is worth seeing as a column: the copies
  column has no number in it other than 1, whatever was configured.

  Of the 7 configurations above, 2 are refused where the
  configuration is written and 2 are accepted there and capped at
  commit. The other 3 ask for nothing and get it.

============================================================================
2. the line is drawn on how the number was spelled
============================================================================

Chapter 19 states the principle behind the two treatments: refuse the
promise the cluster cannot keep, cap the instruction it can only
partly follow. On a one-owner table, hold that sentence against what
each level actually gets:

  level    count is      asks   gets is that partly following?
  ------------------------------------------------------------------------
  nodes0   written          0      0 nothing was asked for
  nodes1   written          0      0 nothing was asked for
  nodes2   written          1      0 NO - it got none of it
  nodes3   written          2      0 NO - it got none of it
  half     derived          3      0 refused - never asked
  all      derived          5      0 refused - never asked

  So the cap is total wherever it applies. `nodes3` asks for two
  acknowledgements and receives zero, and the cluster calls that
  capping an instruction it could partly follow. It followed none of
  it.

  And the two treatments do not divide along that line at all. They
  divide on where the number came from:

                               written by hand derived from a set
  ----------------------------------------------------------------------
  levels                       nodes0..nodes n half, all
  can exceed the party         yes            yes, here
  treatment                    cap and warn   refuse
  the operator learns          in five minutes immediately

  `all` on a six-node cluster asks five peers of a party of one and is
  refused. `nodes6` asks five peers of a party of one and is accepted.
  The two configurations are the same promise in different handwriting,
  and only one of them is turned away.

============================================================================
3. the unlucky origin, and the only level that notices
============================================================================

The ring's owner is a function of the key and the live set, and no
node can pre-check its own write - this chapter's missing fourth
point. So the ordinary case is a write that originates somewhere
other than the owner. Same table, origin not a holder:

  level       asks   gets    copies verdict
  --------------------------------------------------------------
  none           0      0         0 honoured
  nodes0         0      0         0 honoured
  nodes1         0      0         0 honoured
  nodes2         1      1         1 honoured
  nodes3         2      1         1 capped and warned
  half           3      -         - REFUSED at configure
  all            5      -         - REFUSED at configure

  `nodes0` is the row that matters. It means the origin alone, and on
  this table the origin does not hold the row - so the level that
  promises one copy on the writer promises a copy in the one place
  the row is not allowed to be. What the cluster does about that is
  not the level's business: it is the write gate's, and whether the
  write is refused or routed is the question ex/p1/21-column-owner
  part 4 states both readings of.

  Which is worth naming plainly. On a ring-placed table, `nodes0` and
  `nodes1` - the two cheapest levels, the ones an operator picks for a
  table that does not need agreement - do not describe a reachable
  state. The origin is almost never the owner.

============================================================================
4. the escape hatch is the only thing that changes the number
============================================================================

Chapter 21's own way out: let the column name a ZONE rather than a
node, and the row's holders are every node of that zone. Six nodes,
the same levels, four placements:

  placement                  none nodes0 nodes2 nodes3   half    all
  ----------------------------------------------------------------------
  no placement rule             1      1      2      3      4      6
  a zone with two nodes         1      1      2      2    ref    ref
  a zone with one node          1      1      1      1    ref    ref
  the ring - one owner          1      1      1      1    ref    ref

  most copies reachable    
  no placement rule        6 at commit
  a zone with two nodes    2 at commit
  a zone with one node     1 at commit
  the ring - one owner     1 at commit

  Two things fall out of that table. A zone with two nodes in it is
  the ONLY placed shape that can put a second copy inside the commit,
  and it does so through `nodes2` - the written count - because `half`
  and `all` are refused on anything placed. And a zone with one node
  in it is the ring with extra steps: the escape hatch is the zone's
  population, which the placement rule does not contain and chapter
  20's minimum-size warning is the only thing watching.

  An unplaced table reaches 6 copies and is the most durable shape
  here, which is chapter 19's finding about plannability arriving
  again from the durability side: the table with no rule is the one
  the cluster can make the strongest promises about.

============================================================================
5. what this cannot show
============================================================================

* The level arithmetic is this file's reading of chapters 16, 19 and
  21, not the product's code: `half` as a majority with the origin
  among them, `all` as every node online, `n` as a count including
  the origin, the cap applied to the written counts and the refusal
  to the derived ones. If one of those is wrong here it is wrong the
  same way in every row, which is enough for the comparison and not
  enough to call an absolute number right.
* Whether the guardrail refuses `half` and `all` for a ring-placed
  table as well as a zone-placed one is stated for zones in chapter
  20 and implied for the ring in chapter 21. Both are treated the
  same way here, and the chapters do not say it in one sentence.
* Nothing is timed. The second copy of a one-owner row arrives by the
  asynchronous apply, and how long that takes is measured nowhere in
  this book - the only measured number nearby is chapter 18's hop
  transport at 1.46 ms, which is one hop and not an apply.
* The warning is not read here either. Chapter 19 says the cap warns
  and chapter 20 files its minimum-size warning every five minutes;
  what a capped commit's warning says, and whether it names the
  table, is not published.
* Part 3 stops where the write gate starts. Whether a write
  originating off the owner is refused or routed decides what
  `nodes0` does on a ring table, and that is chapter 27's subject.
* No row is written anywhere. levels.sh in this directory is the
  cluster-side version, and it is the one that could tell a refusal
  from a cap from a hang by their error codes.

all assertions hold.
```

## How to run it

```sh
python3 levels.py                  # no arguments, no dependencies

export NODES="host-a host-b host-c" TBL=placed_probe
export PGDATABASE=... PGUSER=...
export CFG_RING=... CFG_NODES2=... CFG_HALF=...   # from the operator tool
./levels.sh                        # the rest are skipped and say so
```

Run it with `CFG_RING` unset once, too. That is the control: the same levels
on an unplaced table, which is the first row of part 4's table.

## What to look for

- **Part 1's copies column.** Seven rows, one value.
- **Then `half` against `nodes6` in part 2.** Same asks, same party,
  different verdict. The file asserts that pair disagrees, so it fails if the
  arithmetic stops testing it.
- **Part 2's last table, read as a diagnosis** rather than a description: the
  rows that matter are the last two, because they say what an operator finds
  out and when.
- **Part 3's `nodes0` row.** One copy promised, in the place the row may not
  be.
- **Part 4's first row being the largest number.** The unplaced table.
- **In `levels.sh`, which levels print REFUSED WHEN WRITTEN.** `levels.py`
  predicts `half` and `all`, and predicts `nodes3` is accepted instead. If a
  run refuses `nodes3` too, this part of the chapter is wrong and that is how
  you would know.
- **The two census lines per level.** Equal means nothing arrived afterwards;
  `1` then `6` means the level bought nothing and the apply did all of it.
- **And any `57014` at all.**

## What it cannot show

- **The level arithmetic is this file's reading of three chapters**, not the
  product's code: `half` as a majority with the origin among them, `all` as
  every node online, `n` as a count including the origin, the cap applied to
  the written counts and the refusal to the derived ones. If one of those is
  wrong here it is wrong the same way in every row - enough for the
  comparison, not enough to call an absolute number right.
- **Whether the guardrail refuses `half` and `all` for a ring-placed table as
  well as a zone-placed one.** Chapter 20 states it for zones and chapter 21
  implies it for the ring. Both are treated alike here, and no sentence in
  this book covers both.
- **Nothing is timed.** The second copy of a one-owner row arrives by the
  asynchronous apply, and how long that takes is measured nowhere in this
  book: the nearest measured number is chapter 18's hop transport at 1.46 ms,
  which is one hop and not an apply.
- **The warning is not read.** Chapter 19 says the cap warns; what a capped
  commit's warning says, and whether it names the table, is not published, and
  `levels.sh` can only tell you to look in the server log.
- **Part 3 stops where the write gate starts**, and `ex/p1/21-column-owner`
  part 4 is where both readings of that live.
- **`levels.sh` cannot see the ring.** No call named in this book returns
  which node owns a key, so the census counts answers rather than checking
  them against the owner - and a node that is down answers `x`, which is not
  the same as a node without the row.

## Source

One owner per key as the code against a design that wanted a primary plus
*R−1* replicas, the party for a row of such a table being its one owner, the
`half` or `all` configuration committing on one node with the rest arriving by
the asynchronous apply, the refusal landing where the configuration is written
rather than at commit time, and the zone escape hatch with redundancy
expressed as the zone's population are all chapter 21's. The five levels and
the count including the origin are chapter 16's; the relative-against-absolute
distinction, the decision to cap and warn rather than refuse, and the sentence
that justifies it are chapter 19's; the minimum-size warning is chapter 20's.
The seven-configuration table, the written-against-derived diagnosis, the
observation that the cap is total here, the unreachable `nodes0`, and the
four-placement comparison are this file's and are **derived**.
