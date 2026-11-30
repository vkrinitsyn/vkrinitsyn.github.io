# 25-log-on-change - two assertions in tension, and each one alone endorses a broken build

**Class: Illustrative** - `log-on-change.sh` needs a cluster. **It was not run
for this book**, because the authoring machine has no cluster and no container
runtime. Its run instructions are intact, so running it is a matter of having
the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** two or more nodes; `NODES`, `TBL`, `LOG_CMD` and `MOVE_SQL` in the
environment. `LOG_CMD` is not optional - every assertion here is a count over
the log, and the script exits if it returns nothing rather than counting zero
lines and passing. `MOVE_SQL` is needed because the book describes moves at
length and **prints no signature for the call that starts one**. `LEVEL_CMD`
gates phase 3, which is the phase that reproduces the defect directly. Phase 5
waits three minutes by default and **holds a prepared transaction** the whole
time.

**Chapter:** 1.25, *Nine defects, 231 passing tests, and what that ratio means*
**Supports:** §Observability as a fix, not a nicety - the whole section: the
three results below the production level, the stuck move with a hundred lines
and no word about the blockage, and the rule about logging on change; §Three
rules this left behind - *log at the level you actually run at*; §What the live
estate actually proves, for the open item.

## What it tests

### The finding is the structure, not any number it prints

The rule has two halves:

> a once-per-operation result that a human or a test needs to read must be
> logged at the level the system actually runs at, and state transitions should
> log **on change** - so a long healthy operation stays quiet while a stuck one
> says what it is waiting for, once.

*Reasoning, and it is why phases 4 and 5 cannot be separated.* Those halves pull
against each other, and each one tested alone is satisfied by a build that is
plainly wrong:

| assertion, alone | satisfied by | which is |
|---|---|---|
| quiet when healthy | logging nothing, ever | **the defect, scoring a perfect pass** |
| loud when stuck | logging every tick | the hundred lines the chapter complains of |
| **both, same build** | logging on change | the requirement |

So phase 4 asks for silence, phase 5 asks for speech, and only a build that logs
on change can give both. A suite containing either phase without the other
rewards a build it should fail. That is this directory's result, and it is
structural rather than measured - which is just as well, because the numbers
depend on somebody's lab.

### The diff method, which does not require knowing what the result says

Phases 2 and 3 run the identical move at the production level and one level
down, capture a log window around each, and diff them with timestamps stripped.

*Reasoning.* The attraction is that it needs no guess about wording.
**Whatever appears only at the debug level is, by definition, invisible in
production** - so if a once-per-operation result is in the diff, the chapter's
defect is present, whatever that line happens to say. A grep for an expected
phrase would miss a renamed message and pass.

It is also the reusable part. The chapter names three results that were below
the level; the diff runs against any subsystem without being told anything about
it.

### Why phase 4 counts lines per row and not lines

Phase 2 moves 2,000 rows and phase 4 moves 20,000. *Reasoning:* logging on
change means the count tracks **transitions**, so ten times the work should
produce roughly the same number of lines. A count that scaled with the rows is
per-tick logging, and that is the shape of the chapter's complaint - "a
configuration row, a hundred lines of activity, and **not one word about the
blockage**". The problem there was never the volume; it was a hundred lines of
the wrong thing.

### Phase 5's three questions, in order

| | what a failure means |
|---|---|
| is the blockage named at all? | the chapter's defect verbatim |
| is it said **once**? | satisfies the first question, breaks the rule, and makes the log unreadable exactly when someone needs to read it |
| is anything *else* repeating? | the noise the blockage line has to be found in |

The three-minute wait is the chapter's own duration. *Reasoning:* a shorter wait
cannot distinguish "says nothing" from "has not got there yet", and the
distinction is the entire assertion.

The wedge is chapter 24's mechanism used as a tool - a prepared transaction
holding a row the backfill must copy. It is reversible by name, which is why it
was chosen over stopping a node.

### The open item, which is the best argument in the section

> a move that once refused to flip, survived a three-minute wait, and has not
> recurred across repeated runs since. The instrumentation added afterwards
> means a recurrence will name its own cause, which is the useful state for
> something that happens rarely and cannot be summoned on demand.

*Reasoning.* This is observability doing something a fix could not. The defect
is still in there, unfound, and it has been made **cheap**: an intermittent
failure that explains itself on recurrence costs one incident, and one that does
not costs a diagnostic cycle every time it appears.

It is also the honest reason this directory tests the logging rather than the
move. A script cannot summon a defect that appears once in many runs; it can
check that the system would be able to say what happened.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=movedemo STUCK=180
export LOG_CMD="docker logs --tail 2000 %s"
export MOVE_SQL="..."           # starts a move of %s
export LEVEL_CMD="..."          # optional, gates phase 3
./log-on-change.sh
# then drop the table, clear its config rows, check no move is outstanding
```

Phase 0 exits if `LOG_CMD` returns nothing. *Reasoning:* a run with no log would
report zero lines everywhere, and every assertion about silence would pass -
which is the purest counted no-op this tree could contain.

## What to look for

**Phase 3's diff.** Any once-per-operation result in it is the defect.

**Phase 4's lines per 1000 rows against phase 2's.** Roughly equal is the pass;
proportional to the rows is per-tick logging.

**Phase 5's repeat counts.** One blockage line is the pass. A hundred is a
different failure of the same rule.

**Phase 4 and phase 5 together.** Separately they are both satisfiable by a
build that should fail.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot recognise a result line.** The script counts, diffs and groups; it
does not know which line is the backfill's result or the comparison's verdict.
Every phase ends by asking a human to read the window. Automating that means
agreeing on log wording, which is a product decision this book does not record.

**It covers one of the three places.** The chapter names the backfill's result,
the comparison's verdict and the refusal to start a move. Phase 6 is a checklist
rather than a run, and a complete directory would repeat phases 2 and 3 for
each.

**It does not reproduce the stuck move's cause.** Phase 5 wedges a move with a
lock, which is not the backfill's peer race - "the monitor ticks before the peer
list is populated, then returns early and silently". Forcing that race needs a
node brought up mid-move, and the resulting log window would be the interesting
one, because the chapter's class for it is **silent**.

**The open item cannot be reproduced at all**, by this or anything else. That is
its defining property.

**Log capture is lossy in ways that look like findings.** A rotated log, a
`--tail` that is too short, or a node whose clock differs from the one running
the script can all empty a window. The script strips timestamps before diffing
and prints the raw line counts so a suspiciously small window is visible, but a
window that is small for an infrastructural reason reads exactly like a
subsystem that said nothing.

## Source

Chapter 1.25, *Nine defects, 231 passing tests, and what that ratio means* -
§Observability as a fix, not a nicety; §Three rules this left behind, the third;
§What the live estate actually proves, for the open item; §The nine, by what
they looked like from outside, for the backfill's peer race and the **silent**
class. Chapter 1.22, *Changing the shape under load*, for the backfill and the
move this drives. Chapter 1.23 for the comparison whose verdict was one of the
three - `ex/p1/23-corrupt-and-heal/` asserts on a counter rather than a verdict
for this exact reason. `ex/p1/24-stuck-prepared/` is the mechanism phase 5 uses
as a tool. `ex/p1/25-counted-no-op/` is why phase 0 exits instead of counting
zero. The evidence tags for every claim the chapter makes are in
`p1/25_status.md`.
