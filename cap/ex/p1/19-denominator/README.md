# 19-denominator - one wrong number, twice, one phase apart

**Class: Simulated** - `party.py` is a self-contained program, no cluster, no
database, run on the authoring machine, and the output below is its real
output. `scope.sql` needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `party.py`. `scope.sql` needs a cluster node and
two arguments, `-v tbl=` and `-v holders=`.

**Chapter:** 1.19, *Virtual dynamic partitioning*
**Supports:** §The denominator is the node set, and getting that wrong broke
every scoped write; §The subtlety at no peers, and why it has a test of its
own; and §The one mode that can outrun its scope.

## What it shows

The chapter describes one defect with two halves and says that fixing the
visible half would have produced "a cluster that built the right party and then
waited forever". That is a claim about two code paths, and two code paths can be
written down and run over every configuration there is.

**The chapter's own case, reproduced to the words.** Ten nodes, a table zoned to
two, level `half`: the shipped version aborts with *asked 5, scope offered 1*;
the party-only fix builds a party of two and then *waits for 5 acks, 1 peer
exists*; one definition in each of two places commits with 2 seated and 1 ack.

**And the count that makes "fixing the visible half" concrete: zero.** Over 264
combinations of cluster size, holder count and commit level, the shipped version
fails 67 and the party-only fix fails **the same 67**. It repairs none of them;
it converts an abort carrying a misleading message into a hang carrying no
message at all.

**Why it shipped, checked rather than asserted.** Every unscoped table works in
all three versions. A table with no zone rule and no shard rule has no scope to
disagree with, so the flat path was unchanged and the test estate was green. The
feature was unusable and nothing else was.

**The two floors, and the one holder count where they must differ.** The chapter
says a unit test's name is the assertion that the slot count and the ack count
diverge only where the node set has no peer. Enumerated: folding them into one
floor hangs the write at **one holder and nowhere else**, for every level that
seats anybody. A defect that appears only on a single-node cluster or a
single-holder table is one a three-node test estate cannot see, which is what
makes that test worth its name.

**The cap, and what capping costs.** Four of the five levels are relative and
cannot exceed their own denominator; `n nodes` is absolute and can. The decision
is to cap and warn rather than refuse, which is the opposite of chapter 16's
guardrail and is right for the opposite reason - refuse the promise the cluster
cannot keep, cap the instruction it can only partly follow. The cost is stated
rather than hidden: an operator who asked for three copies on a two-node zone
has two. The *fraction* went up and the *count* went down, and durability is
counted in copies.

## `party.py`, as run

```

============================================================================
1. the chapter's own case, step by step
============================================================================

  ten nodes, a table routed to a zone holding two of them, level half

  version          outcome  why
  --------------------------------------------------------------
  as shipped       ABORT    asked 5, scope offered 1
  party fixed      HANG     waits for 5 acks, 1 peer exists
  one definition   ok       2 seated, 1 acks

  The first row is the bug report: the arithmetic sized the party
  against ten nodes and asked for five peers, the scope offered one.
  The message the operator saw said the cluster did not have enough
  working nodes, which was false - all ten were up, and the table's
  own configuration had made five impossible.

  The second row is the fix that would have been shipped if the
  visible half had been patched on its own: the party is right and
  the prepare waits forever. Same wrong denominator, one phase later.

============================================================================
2. how much each version breaks
============================================================================

Every combination of cluster size, holder count and commit level.
A scoped table is one where the holders are fewer than the cluster -
which is the only case where the two denominators differ, and the
reason the defect was latent rather than a regression.

  as shipped         67 of 264 fail; of 234 scoped, 67 fail (28.6%)
                       aborts 67, hangs 0
  party fixed        67 of 264 fail; of 234 scoped, 67 fail (28.6%)
                       aborts 0, hangs 67
  one definition      0 of 264 fail; of 234 scoped, 0 fail (0.0%)
                       aborts 0, hangs 0

  And the line that explains why this shipped: every unscoped table
  works in all three versions - checked, true.
  A table with no zone rule and no shard rule has no scope to
  disagree with, so the flat path was unchanged and the test estate
  was green. The feature was unusable and nothing else was.

  Note what the middle row is not. 'party fixed' fails EXACTLY AS
  MANY combinations as 'as shipped' - checked, 67 each - and they are
  the same ones. What it changes is the symptom: an abort with a
  misleading message becomes a hang with no message at all. Which is
  the chapter's point about fixing the visible half, with a count on
  it: zero of the 67 broken configurations are repaired by it.

============================================================================
3. the two floors, and the one place they diverge
============================================================================

The chapter says there is a unit test whose name is the assertion:
that the slot count and the ack count diverge ONLY where the node set
has no peer. That is checkable.

   holders level              slots   acks acks folded outcome
  ----------------------------------------------------------------------
         1 nodes count 0          1      0           1 HANGS
         1 nodes count 3          1      0           1 HANGS
         1 half                   1      0           1 HANGS
         1 all                    1      0           1 HANGS
         2 nodes count 0          1      0           1 ok
         2 nodes count 3          2      1           1 ok
         2 half                   2      1           1 ok
         2 all                    2      1           1 ok
         3 nodes count 0          1      0           1 ok
         3 nodes count 3          3      2           2 ok
         3 half                   2      1           1 ok
         3 all                    3      2           2 ok
         5 nodes count 0          1      0           1 ok
         5 nodes count 3          3      2           2 ok
         5 half                   3      2           2 ok
         5 all                    5      4           4 ok

  holder counts where one floor for both numbers hangs the write:
  [1]

  One value, and it is the sole-holder case. A party slot floors at
  ONE, because a transaction must have somewhere to be; an
  acknowledgement threshold floors at ZERO, because there is nobody
  to acknowledge and waiting for one ack from an empty set is waiting
  forever.

  The `acks folded` column is what consolidating four copies into
  one
  invites: a single floor for both numbers, which hangs every write
  on a sole-holder node and nothing else anywhere. A defect that
  appears only on a single-node cluster or a single-holder table is
  a defect that a three-node test estate cannot see, which is why
  that unit test is worth its name.

============================================================================
4. the one level that can outrun its scope
============================================================================

Four of the five levels are relative - a fraction of the holders, or
all of them - and a fraction cannot exceed its own denominator. One
is absolute: n nodes, counted. So an operator can ask for three nodes
on a table routed to two, and the decision is to CAP AND WARN rather
than refuse.

     asked    holders     seated    shortfall what the operator has
  ----------------------------------------------------------------------
         3          1          1            2 capped, warning filed
         3          2          2            1 capped, warning filed
         3          3          3            - as asked
         3          5          3            - as asked
         3         10          3            - as asked

  The capped rows are the interesting ones, and what makes them
  defensible is that `n nodes` is an INSTRUCTION the cluster can
  partly follow. Compare chapter 16's guardrail from the other side:
  a placed table asking for `half` or `all` is REFUSED where the
  configuration row is written, because those levels promise
  durability across a failure placement cannot survive. Refuse the
  promise it cannot keep; cap the instruction it can only partly
  follow.

  And the cost of capping, stated: the operator asked for three
  copies and has two. The FRACTION went up - two of two holders is
  everything, where three of ten would have been less - and the
  COUNT went down, and durability is counted in copies. A warning in
  a log is the only thing that says so.

============================================================================
5. what this cannot show
============================================================================

* The level arithmetic is this file's reading of chapter 16, not the
  product's code. `half` as a majority of the holders, `all` as every
  holder, `n` as a count including the origin: each is the chapter's
  own definition, and if one of them is wrong here it is wrong in the
  same way for all three versions - which is enough for the
  comparison and not enough to call the absolute numbers right.
* The three versions are reconstructions from a prose description of
  a defect that was found and fixed. They show that code shaped this
  way fails this way; they are not evidence about any build.
* Nothing here is timed. A HANG is a hang in the model, and what a
  real one does - whether it eventually times out, and what the
  caller sees - is not modelled.
* The ABORT message is quoted from the chapter, not reproduced.
* Spares, Down members and the switched-off are left out. Chapter 16
  says `half` counts Down members in the denominator and excludes
  Spares, and chapter 13 has the roster; this file varies only the
  holder count, because that is the variable the defect was about.

all assertions hold.
```

## How to run it

```sh
python3 party.py                   # no arguments, no dependencies

psql -f scope.sql -v tbl=mytable -v holders=2     # the zone count
psql -f scope.sql -v tbl=mytable -v holders=10    # the roster count
```

Running `scope.sql` twice, with the two numbers, is the whole demonstration on
a live cluster: the second run is the defect, in arithmetic, against real
configuration.

## What to look for

- **Part 1's three rows are a bug report, a near miss and a fix**, in that
  order. The near miss is the one worth reading twice.
- **Part 2's 67 and 67.** Two versions, the same failures. A fix that changes
  the symptom and not the outcome is the thing this part is built to show.
- **That the flat case is checked, not assumed.** `checked, true` in part 2 is a
  computed line; if it ever printed `NOT TRUE` the model would be wrong about
  the premise the chapter rests on.
- **Part 3's `acks folded` column**, which is a defect introduced by the cure:
  consolidating four copies of an arithmetic into one invites one floor for both
  numbers, and that hangs a sole-holder node.
- **In `scope.sql`, that section 2 prints the payload unfiltered.** This file
  does not know which field carries the zone rule or the shard rule - those are
  chapters 20 and 21 - and printing everything is both the honest option and
  the useful one.
- **Section 3's verdict column should read `ok` on every row.** A row saying
  `IMPOSSIBLE` means the holder count passed in and the arithmetic disagree,
  which is this directory in miniature.

## What it cannot show

- **The party itself is not observable.** It is computed per statement on the
  leader and this book documents no way to read one back, so `scope.sql`
  section 3 is the rules' answer and not the cluster's. The missing surface
  would be one function returning the last party a statement drew; publishing
  what the arithmetic returned is a different change from making it correct,
  and only the second one has been made.
- **The level arithmetic is this file's reading of chapter 16**, not the
  product's code. If one of the five definitions is wrong here it is wrong the
  same way in all three versions, which is enough for the comparison and not
  enough to call the absolute numbers right.
- **The three versions are reconstructions** from a prose description of a
  defect that was found and fixed. They show that code shaped this way fails
  this way; they are not evidence about any build.
- **Nothing is timed, and a HANG is a hang in the model.** Whether a real one
  times out, and what the caller sees, is not modelled.
- **Spares, Down members and the switched-off are left out.** Chapter 16 says
  `half` counts Down members in the denominator and excludes Spares; this file
  varies only the holder count, because that is the variable the defect was
  about.

## Source

The defect, its second half at the prepare and the commit, the ten-node
two-node-zone case, the consolidation into one scope function and one
`party_size_for`, the two floors with their unit test, and the cap-and-warn
decision for an absolute count are chapter 19's, from the project's own design
and test documents as that chapter cites them. The five commit levels are
chapter 16's. The roster is chapter 13's. The refusal of `half` and `all` on a
placed table is chapter 16's guardrail. The three reconstructed versions, the
enumeration, the 67-and-67 count and the folded-floor column are this file's
and are **derived**.
