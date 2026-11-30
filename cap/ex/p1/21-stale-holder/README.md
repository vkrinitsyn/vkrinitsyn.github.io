# 21-stale-holder - the careful policy is the one left holding a wrong value

**Class: Simulated** - `stale.py` is a self-contained model of the two
non-owner policies through a placement change, with an enumeration over the
order of the two cleanup steps. No cluster, no database, run on the authoring
machine, and the output below is its real output. `move.sh` needs a cluster,
was **not run**, and shows no output.
**Requires:** Python 3 for `stale.py`. `move.sh` needs four or more nodes,
`NODES` and `TBL` in the environment, and two encoded placement rules from the
operator tool - `CFG_BEFORE` and `CFG_AFTER`, naming **different** node sets.
It creates and drops its own table and **deliberately leaves the old holders
holding rows**, because that is the state under study and because this book
names no call that would purge them.

**Chapter:** 1.21, *Sharding, and placement you can plan against*
**Supports:** §What a placed table costs when the shape changes - nothing is
deleted when ownership moves, the stale holders, the automatic detach and the
purge that has to be asked for; and §One shape for several spellings, for the
two policies.

## What it shows

**The policy that refuses rows it does not own is the one left holding a value
that is not true.** A table moves from two nodes to two others, one row,
updated after the move. Reject-the-outsider leaves **two copies that disagree
with the owner**; consume-the-outsider leaves **none**, because it applied the
update like everybody else. That is the wrong way round from the names, and
reject-the-outsider gets nothing for it:

| after the move, before cleanup | reject | consume |
|---|---|---|
| rows still stored | yes | yes |
| updates still sent to it | yes | yes |
| updates applied | no | yes |
| what it holds | **a wrong value** | the right value |
| what it is for now | nothing | a reader |

It did not save the storage - the chapter says nothing is deleted when
ownership moves - and it did not save the traffic, because the updates are
still being sent and dropped on arrival. It paid for both and kept neither.

**The two cleanup steps have an order, and the chapter does not give it.** The
job detaches the stale holders automatically; a purge deletes their rows and
only if an operator asks. Two steps, two orders, two policies - and **one of
the four combinations leaves the rows behind**: purging a consume-the-outsider
node that is still being sent updates it accepts. The purge succeeds and the
rows come back. Detach first is right in all four cases, which makes this the
awkward kind of rule - an operator who learned the safe order on a
reject-the-outsider table learned nothing that protects them on the other
kind.

**And the window has a trap at the end of it rather than inside it.** Between
the move and the automatic detach, a reject-the-outsider holder receives every
update and drops it, so its rows freeze at the move and the only sign is
traffic. A consume-the-outsider holder applies them and is indistinguishable
from an owner - which is the consolation, because nothing is wrong while the
window is open, and the problem, because **nothing marks the moment it
closes.** A consume-the-outsider node that is detached stops being current at
an instant nobody records, and from then on it is in the first policy's
situation with none of the warning signs: no dropped updates, no traffic to
notice, just a copy that was right until it was not.

**Then the question the chapter does not answer and an application notices.**
What does a local read of a stale holder return?

| if a local read | a stale holder | where that lives |
|---|---|---|
| prefers the local copy | answers the old value | unstated |
| goes to the owner | answers the new value | chapter 27 |

Chapter 27 is named in this part as how a node reads and writes rows it does
not hold, which is the second reading. The first is what a reader would expect
of a PostgreSQL table with the rows in it - and a detached stale holder has
exactly that: a local table, rows in it, nothing arriving to correct them.
Neither is claimed here. What the answer decides is whether an un-purged stale
holder is **a storage cost or a correctness one**, which is a large difference
to leave to a chapter five ahead.

**And because a purge has to be asked for by name, count what accumulates
when nobody asks.** Two holders at a time on a four-node cluster: one move
leaves two stale copies, two moves saturate the cluster. On a larger cluster
the ceiling is the cluster itself, so a table re-placed often enough is a
table stored everywhere - which is the shape the chapter describes
consume-the-outsider as having *deliberately*, arrived at by accident, one
move at a time, and under the other policy with the copies wrong instead of
right.

That is the honest reading of "a placement change is not a data migration".
The chapter says it as a virtue and it is one: the system does not pretend to
have moved data it has not moved. The cost of the honesty is that the old copy
becomes the operator's problem, and the only mechanism that solves it has to
be requested.

`move.sh` is the cluster side, and it exists to settle the one thing the
reasoning cannot. It moves the placement and then **reads the row from every
node**, printing the value each one answers with:

- **new holders new value, old holders old value** - a local read is answered
  locally, the old copies are wrong until purged, and the first reading above
  is confirmed.
- **every node the new value** - either the read went to the owner, or the
  policy is consume-the-outsider and the old holders applied the update. Those
  two look identical from outside, and the script says how to separate them:
  isolate one old holder and read from it, because an isolated node cannot be
  answered by the owner.
- **new holders the new value, old holders no row** - the rows were deleted
  when ownership moved, which contradicts the chapter and is worth reporting.

## `stale.py`, as run

```

============================================================================
1. one move, two policies, and what each node is left holding
============================================================================

A placed table moves from n1 and n2 to n3 and n4. One row, value 7 at
the moment of the move, updated to 8 afterwards. What each node holds
once the write has been applied, before any cleanup:

  node   after the move  reject the outsider  consume the outsider
  ----------------------------------------------------------------------
  n1     a stale holder  7 - STALE, kept      8 - kept, current
  n2     a stale holder  7 - STALE, kept      8 - kept, current
  n3     an owner        8 - current          8 - current
  n4     an owner        8 - current          8 - current

  copies that disagree with the owner:  reject 2, consume 0

  Which is the wrong way round from the names. The policy that
  REFUSES rows it does not own is the one left holding a value that
  is not true any more; the policy that takes everything is left
  holding a copy that still agrees with the owner.

  And reject-the-outsider gets nothing for it. It did not save the
  storage - the rows are still there, the chapter says nothing is
  deleted when ownership moves - and it did not save the traffic
  either, because the updates are still being sent to it and dropped
  on arrival. It paid for both and kept neither.

  after the move, before cleanup   reject          consume
  ------------------------------------------------------------------
  rows still stored                yes             yes
  updates still sent to it         yes             yes
  updates applied                  no              yes
  what it holds                    a wrong value   the right value
  what it is for now               nothing         a reader

============================================================================
2. the two cleanup steps, and whether they have an order
============================================================================

The job records the stale holders and detaches them; a purge deletes
the rows and happens only if an operator asks. Two steps, so two
orders, and the chapter gives neither:

  policy    order                left behind  why
  ------------------------------------------------------------------------
  reject    detach, then purge   nothing      nothing arrives after it
  reject    purge, then detach   nothing      arrivals are dropped anyway
  consume   detach, then purge   nothing      nothing arrives after it
  consume   purge, then detach   ROWS AGAIN   it consumed what arrived

  1 of the 4 combinations leaves rows behind, and it is the one
  where an operator purged a node that was still being sent updates
  it accepts. The purge succeeded; the rows came back.

  So the order matters for one policy and not for the other, which is
  the awkward kind of rule: an operator who learned the safe order on
  a reject-the-outsider table learned nothing that protects them on a
  consume-the-outsider one. Detach first is right in all four cases
  and the chapter does not say it.

============================================================================
3. the window, and which policy makes it visible
============================================================================

Between the move and the detach the stale holders are still receiving
the table's updates. The job detaches them automatically, so the
window is however long that takes - which is not published anywhere.
What happens inside it is policy-shaped:

  reject the outsider    receives every update and drops it.
                         Visible only as traffic, and the rows
                         it holds freeze at the move.
  consume the outsider   receives every update and applies it.
                         Indistinguishable from an owner, which
                         is the problem and the consolation.

  The consolation is that nothing is wrong while the window is open.
  The problem is that nothing marks the moment it closes: a
  consume-the-outsider node that is detached stops being current at
  an instant nobody records, and from then on it is the first
  policy's situation with none of the warning signs - no dropped
  updates, no traffic to notice, just a copy that was right until it
  was not.

============================================================================
4. what a reader gets from a stale holder
============================================================================

This is the question the chapter does not answer and the one an
application notices. Two readings, and the difference is the whole
value of the row:

  if a local read                a stale holder   where that lives
  ----------------------------------------------------------------------
  prefers the local copy         answers 7        unstated
  goes to the owner              answers 8        chapter 27

  Chapter 27 is named in this part as how a node reads and writes
  rows it does not hold, which is the second reading. The first is
  what a reader would expect of a PostgreSQL table that has the rows
  in it - and a detached stale holder has exactly that: a local table
  with rows in it and nothing arriving to correct them.

  Neither is claimed here. What is worth claiming is that the answer
  decides whether an un-purged stale holder is a storage cost or a
  correctness one, and that is a large difference to leave to a
  chapter five ahead.

============================================================================
5. nobody runs a purge, so count what accumulates
============================================================================

A purge deletes nothing unless an operator explicitly asks, and the
detach is automatic. So the default history of a table that has been
re-placed a few times is this, on a four-node cluster with two
holders at a time:

  moves    owners     stale (reject) stale (consume) copies
  ------------------------------------------------------------------
  0        2          0              0              2
  1        2          2              2              4
  2        2          2              2              4
  3        2          2              2              4

  The two stale columns are the same count and not the same thing.
  Under reject-the-outsider those are copies that disagree with the
  owner, one per move, kept until somebody asks for a purge. Under
  consume-the-outsider they are copies that agreed with the owner
  until the moment each was detached.

  On a four-node cluster the count saturates, because there is
  nowhere left to be stale. On a larger one it does not: the ceiling
  is the cluster, and a table re-placed often enough is a table
  stored everywhere - which is the shape the chapter describes
  consume-the-outsider as having DELIBERATELY, arrived at by
  accident, one move at a time, with the copies wrong instead of
  right.

  And this is the honest reading of "a placement change is not a data
  migration". The chapter says it as a virtue, and it is one - the
  system does not pretend to move data it has not moved. The cost of
  that honesty is that the old copy is now the operator's problem,
  and the only mechanism that solves it has to be asked for by name.

============================================================================
6. what this cannot show
============================================================================

* Nothing here is the product's code. The two policies, the retention
  after a move, the automatic detach, the manual purge and the
  sentence that the updates are still sent are the chapter's; the
  inversion in part 1, the order enumeration in part 2, the window in
  part 3 and the accumulation in part 5 are this file's.
* The detach has no duration here, because it has none in the book.
  Part 3's window is a shape, not a measurement.
* What a local read of a stale holder returns is not stated anywhere
  in this part. Part 4 gives both readings and claims neither, and it
  is the single most useful thing the author could add.
* Whether the purge is per table, per node or per rule is not
  published either, so part 5 counts copies rather than purge
  operations.
* No row is written anywhere, and nothing is timed. move.sh in this
  directory is the cluster-side version: it can see the stale copies
  and the frozen values, and it cannot reach the detach or the purge,
  because this book names no call for either.

all assertions hold.
```

## How to run it

```sh
python3 stale.py                   # no arguments, no dependencies

export NODES="host-a host-b host-c host-d" TBL=moved_probe
export PGDATABASE=... PGUSER=...
export CFG_BEFORE=... CFG_AFTER=...    # two different node sets
./move.sh
# then drop the table and remove its yt_config row - it does not clean up,
# deliberately
```

## What to look for

- **Part 1's two counts**, 2 against 0, and then the five-row table under
  them. The last row is the one that stays with you: a stale
  reject-the-outsider holder is for nothing, and a stale
  consume-the-outsider holder is still for a reader.
- **Part 2's one bad row.** The file asserts which one it is, so it fails if
  the model stops reproducing it.
- **Part 3's second paragraph**, which is about the end of the window rather
  than the window.
- **Part 4's two rows being an unanswered question**, and that the answer
  changes what kind of cost this whole directory is about.
- **Part 5's saturation**, and the sentence about what the ceiling is on a
  larger cluster.
- **In `move.sh`, phase 1's line against phase 2's.** They should be
  identical, and that identity is the chapter's claim that nothing is deleted
  when ownership moves.
- **Then phase 3's line, which is the finding.** Three shapes, three
  meanings, and phase 4 reads them out.
- **And phase 5**, for the case where phase 3 is ambiguous. It is the one
  experiment in this directory that needs a node stopped, which is why it is
  described and not scripted.

## What it cannot show

- **Nothing here is the product's code.** The two policies, the retention
  after a move, the automatic detach, the manual purge and the sentence that
  the updates are still being sent are the chapter's; the inversion, the order
  enumeration, the window's closing edge and the accumulation count are this
  file's and are **derived**.
- **The detach.** This book names no call that performs or reports it, so
  neither file can tell a holder that is still being sent updates from one
  that has been detached - and that difference is what part 3 is about.
- **The purge**, for the same reason, which is why `move.sh` leaves the rows.
- **What a local read of a stale holder returns.** Part 4 gives both readings
  and claims neither, and it is the single most useful thing the author could
  add to this section.
- **Whether the purge is per table, per node or per rule** is not published,
  so part 5 counts copies rather than purge operations.
- **Nothing is timed**, and `SETTLE` in `move.sh` is a wait chosen by hand.
  The interval between a move and the automatic detach is not published
  anywhere.
- **And `move.sh` moves one row.** On a ring-placed table a move sends
  different keys to different nodes, so one row is evidence about one key -
  `ex/p1/21-ring-move` counts how many keys a move touches, and it is more
  than the test name suggests.

## Source

The two non-owner policies and the sentence that the second narrows nothing,
nothing being deleted when ownership moves, the reject-the-outsider holder
keeping a stale copy and dropping new writes while still being sent them, the
consume-the-outsider holder going on taking every update forever, the move's
job recording the stale holders and detaching them automatically, the purge
that happens only if an operator asks, and "a placement change is not a data
migration" are all chapter 21's. Chapter 22 owns the ordering rules for the
move itself and chapter 23 the repair; chapter 27 is named by this chapter as
how a node reads and writes rows it does not hold. The inversion in part 1,
the four-combination order table, the closing edge of the window in part 3,
the two readings in part 4 and the accumulation in part 5 are this file's and
are **derived**.
