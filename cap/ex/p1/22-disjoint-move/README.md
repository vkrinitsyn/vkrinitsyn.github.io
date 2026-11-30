# 22-disjoint-move - the reference set, the reason it recorded, and which of the two defects a suite can find

**Class: Illustrative** - `disjoint.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** four or more nodes with the extension installed and the service
running, `NODES` and `TBL` in the environment, and two encoded placement
rules from the operator tool - `CFG_BEFORE` and `CFG_AFTER`, naming
**disjoint** node sets. The job-row phases additionally need `JOB_SQL`,
because this book names no job relation. It creates and drops its own tables
and **deliberately leaves the old holders holding every row**, because that
is what a move does.

**Chapter:** 1.22, *Changing the shape under load*
**Supports:** §The move - keep the old rule until the new side has the rows,
for the reference set and the two orders; §Three bugs between a backfill
existing and a row moving, for the reference collapse; §The flip signal is
content, not position, for the three candidate signals and the one chosen;
§What the fault suite proves, for what a fixture of forty rows can establish.

## What it tests

### The reference set, and why a widening move could never have found the defect

*Reasoning, from the chapter's own definitions.* The reference set is the
holders a target is compared against: whatever the rule **in force** places
the table on, less the targets. Write that out for both orders and the
asymmetry is arithmetic rather than luck:

| move | reference set, rule last | reference set, rule first |
|---|---|---|
| widening - `n1,n2` → `n1,n2,n3` | `n1,n2` | `n1,n2` - **identical** |
| disjoint - `n1,n2` → `n3,n4` | `n1,n2` | **empty** |

The chapter says writing the new rule up front worked on a widening move *by
luck*. If the derivation above is right it is narrower than luck: on a
widening move the two orders compute the same set, so they are not two code
paths that happen to agree - they are one path. No widening fixture, however
thorough, could have distinguished them, and adding more would not have
helped. The first disjoint move ever attempted was also the first test of the
ordering.

### The reason, which is the part the lab settles

With the new rule already in force there is no holder outside the target set,
so the job records that nothing outside the targets held the table. *That
sentence is true about what the job saw and false about the world* - and it
is true **because** the rule had already changed. An observation that sound,
attached to an inference that wrong, is the one log line that would not read
as a bug the morning after, which is why the chapter's account of the early
runs looking fine is more than bad luck.

Chapter 25 records the cause as one optional value encoding **three** facts -
this node holds it, every holder answered and holds nothing, nobody could be
reached - and the fix as telling the last two apart. **Phase 3 prints the
real reason text.** A disjoint move that completes on this build while still
recording anything about emptiness has the fix missing or the message stale,
and those want different responses.

### The flip signal, and the asymmetry worth carrying out of the chapter

*Reasoning.* The chapter rejects a position-based flip because "a position
proves that a node processed a sequence, and content proves that the rows
exist". Follow that one step further. A target is in the fan-out from the
start of the move, and chapter 19's dropped-record path has a non-holder
record a subterm as committed **without rows** - so a target's position
advances whether or not it holds anything. A position check is therefore
satisfied as soon as the fan-out has put the target level, which can be
before the fill has copied a single range.

Which makes the two defects unequal in a way the chapter does not draw out:

| | how it fails | what finds it |
|---|---|---|
| rule written first | identically, on **every** disjoint move | one disjoint fixture, forever |
| flip on position | only while the fill is behind the look | load, size, or a slow link |

A position-based flip returns the *right* answer whenever the leader happens
to look after the fill has finished anyway. It would pass a suite that moves
forty rows and fail in production. The chapter's admission that nothing in
its estate moves a large table is the same observation from the other side,
and it is why the signal deserved the design argument it got rather than a
test. **Phase 2 is the instrument for that gap**: set `ROWS` high enough and
the fill becomes visible as something that takes time.

### The fixture that cannot show any of it

*Reasoning.* A disjoint move of an **empty** table is correct under both
orders - the broken one concludes the table is empty and is right, the fixed
one compares two empty sets and agrees. So a test asserting "the move
completed and the new owners hold every row" passes under the defect. The
chapter's record that three of its nine placement assertions exist to tell a
real comparison from the empty-table shortcut is that lesson already paid
for. Phase 4 runs the empty move anyway, as a control: if phase 3 worked and
phase 4 does not, the problem is not the one this directory is about.

## How to run it

```sh
export NODES="host-a host-b host-c host-d"
export TBL=moved CFG_BEFORE=... CFG_AFTER=...   # DISJOINT sets
export ROWS=200000                              # small ROWS shows nothing
export JOB_SQL="select state, reason from <the job table>
                 where target = 'public.moved'
                 order by requested_at desc limit 5"
./disjoint.sh
# then drop the two tables and remove their yt_config rows - it does not
# clean up, deliberately
```

`CFG_BEFORE` and `CFG_AFTER` are opaque here on purpose: the rule encoding
belongs to the operator tool and not to this book, exactly as in
`ex/p1/21-stale-holder/move.sh`.

## What to look for

**The shape of phase 2.** Old holders flat at `ROWS` throughout, targets
climbing from nothing, the stored total rising and never dipping. A frame
where the old holders drop *before* the targets are complete is the dual
write failing, and it is the only frame in the run worth stopping for.

**The reason text in phase 3**, against the three facts chapter 25 says were
once conflated.

**Whether phase 2 showed anything at all.** If the targets jump from empty to
complete in a single frame, `ROWS` is too low and the run has said nothing
about the fill. That is not a flaw in the script - it is the chapter's own
gap reproduced, and the thing to change is the size of the fixture.

## What it cannot settle

**Everything above marked *Reasoning* stays an inference until somebody runs
this.** The reference-set table, the widening-move identity and the timing
asymmetry are derivations from the chapter's definitions, not observations.
They are the reason to run the script, not a report of having run it.

**The flip signal cannot be tested on a shipped build at all.** Content is
what shipped; position was rejected at design time. Nothing here can exercise
the rejected branch, so the asymmetry argument is permanently an argument.
What the lab *can* do is establish the premise it rests on - that a fill
takes long enough to be raced - which is what `ROWS` is for.

**Nothing here touches the gap the chapter records as known and open**: a
write arriving in the last moment before the flip, carried back a version by
a fill that raced it. Settling that needs a writer running against the table
throughout the move and a check afterwards that every acknowledged write
survived, which is a harness rather than a shell script. `disjoint.sh` keeps
the table quiet on purpose, so a clean run is not evidence either way.

**A refusal is not covered.** The script reports a refused placement write
and stops. Which placement rules a build refuses, and why, is chapter 21's
subject and `21-one-owner`'s.

## Source

Chapter 1.22, *Changing the shape under load* - §The move: keep the old rule
until the new side has the rows; §Three bugs between a backfill existing and
a row moving; §The flip signal is content, not position; §The gap that is
known and open; §What the fault suite proves. Chapter 1.25, *Nine defects and
231 passing tests*, for the reference collapse as one value encoding three
facts. Chapter 1.19 for the dropped-record path that lets a position advance
without rows, and for the fan-out-without-denominator asymmetry. The evidence
tags for every claim the chapter makes are in `p1/22_status.md`.
