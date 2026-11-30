# 27-refusal - when the defect and the fix both produce a failed statement, "it must fail" is not an assertion

**Class: Illustrative** - and **for a different reason from every other
directory in this tree**. The others were not run because the authoring machine
has no cluster. This one **cannot be run by anybody yet**, because the feature it
tests does not exist:

> analysis and architecture, **no code**. Four implementation phases are planned
> with their test criteria written... Nothing is measured. Not the forwarded
> write, not the pull, not the drop, not the one-off serialization failure. The
> phases name their test criteria; no numbers exist.

So `refusal.sh` is one of those test criteria, written out, for the chapter's
**first** implementation phase. **No output is shown in this directory**, and the
reasoning below is marked as reasoning wherever it is not something the chapter
states outright.
**Requires:** a cluster with a table sharded by a disjoint rule, and `FOREIGN` -
a key this node does not own - stated rather than guessed. Phases 1 to 4 need the
unbuilt feature and `CFG_OFF`, `CFG_ON` and `VIEW`. **Phase 5 runs today**, and
is the one assertion here worth making today.

**Chapter:** 1.27, *Infinite DML: writing rows this node does not hold*
**Supports:** §First, a refusal that names the next action - the whole section
and its four-row table; §Where the argument fails, for the no-code status.

## What it tests

### The finding, which does not depend on the feature at all

The defect being fixed is that the refusal **has no SQL state of its own, so the
client sees a lost connection**. A lost connection makes the insert fail. So:

> an assertion of the form "inserting a foreign row must fail" **passes on the
> defect**, completely and silently.

*Reasoning.* Every build in existence fails this insert. What is being changed is
not *whether* the statement fails but *how*, which means every assertion in this
directory is on the SQLSTATE and a run that captures only success-or-failure
settles nothing:

| what the client gets | verdict |
|---|---|
| no SQLSTATE, connection gone | the defect, verbatim |
| a PostgreSQL SQLSTATE | wrong - it collides with the database's own meanings, so a driver mis-routes it |
| a vendor-class SQLSTATE | the fix |

The chapter puts it in this part's own vocabulary: "a refusal that arrives as a
transport error is chapter 25's lying signal in its purest form."

### Phase 2 exists because the wrong instruction is worse than none

The two messages differ by one word of substance - with the feature **off** the
error names the setting to turn on; with it **on** it names the view to write
through. *Reasoning:* telling an application to switch on a setting that is
already on sends the reader to verify something correct while the actual next
action goes unsaid. **A test that checks only "the owner is named" passes with
the wrong instruction in the message.**

The script also flags a genuine open choice rather than inventing an answer: the
chapter does not say whether one SQLSTATE covers both cases or two. One code with
two messages is easier for a driver; two codes are easier for a test. Either is
defensible and the choice should be deliberate.

### Phase 4 is the one zero in this book that is correct

> updating or deleting a foreign row - **matches nothing**: the row is not here,
> so no trigger fires... The design records it as "won't work anyway, by design"
> rather than inventing a partial behaviour.

*Reasoning, and it is the sharpest thing in the directory after the SQLSTATE
point.* This part of the book has spent three chapters on zeros that meant a
mechanism never ran - chapter 23's `0 rounds, 0 rows checked`, chapter 25's
**never ran** class, chapter 24's legitimate zero-row apply. Here `UPDATE 0` is
the specification.

Which means **the test for the correct zero is indistinguishable from the test
for a broken trigger** unless the row's existence elsewhere is established:

| | |
|---|---|
| 0 locally + present at the owner | correct, and the design's intent |
| 0 locally + absent everywhere | the row does not exist; the zero is about nothing |

Without `OWNER_SQL` the zeros are uninterpretable, and the script says so instead
of reading them as a pass.

### Phase 5 runs today, and admits why it is weaker than it looks

> the fix is a code in a vendor class that cannot collide with the database's own.

That is a property of the *choice*, not of the implementation, so it is checkable
now. The script prints PostgreSQL's own SQLSTATE classes and notes that `P0`
(PL/pgSQL) and `XX` (internal error) are both tempting and both taken.

*Reasoning, and the caveat is the honest part:* the class list is **typed into
the script from the documentation**, because PostgreSQL exposes no catalogue of
its own SQLSTATE classes. The check is therefore only as current as the file, and
a newer PostgreSQL defining a new class would introduce a collision that passes.
The stronger version pins the chosen code and greps every SQLSTATE the whole
suite emits, which is a harness-level check.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=orders FOREIGN=7
export OWNER_SQL="..."         # needed for phase 4 to mean anything
# when the feature lands:
export CFG_OFF=... CFG_ON=... VIEW=...
./refusal.sh
```

Phase 0 detects the feature's absence and says so. **A run that stops there has
not failed** - it has recorded the state of the world, and phase 5 runs anyway.

## What to look for

**The SQLSTATE in phases 1 and 2, before anything about the message.**

**That phases 1 and 2 produce *different* messages.**

**Phase 3 accepting.** A refusal there means the chosen `shard_id` is not owned
locally either, and phases 1 and 2 were measuring a table nobody can write.

**Phase 4's zeros read beside the per-node counts.** A zero with the row present
elsewhere is the design; a zero with the row nowhere is noise.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot test the feature, because the feature does not exist.** This is the
chapter's own position about itself, stated claim by claim in its status table.
Phases 1 to 4 are criteria awaiting a build.

**It cannot verify the message content automatically.** Whether a message "names
the row's owner" needs either a known owner to grep for or a human reading it.
The script prints the message and asks.

**The vendor-class check is as current as this file**, for the reason phase 5
gives.

**It does not cover the three other phases of the feature.** The view, the pull
and the concurrency design are `ex/p1/27-one-name/`,
`ex/p1/27-pull-then-update/` and `ex/p1/27-one-view-change/`, and all four are in
the same unbuilt state.

**`FOREIGN` is stated, not discovered.** The script refuses to guess which key is
foreign, because a guess that lands on an owned key makes phase 1 insert
successfully and report a pass for the control's reason. Discovering it needs the
shard map, and chapter 21 describes the ring without printing a surface for it.

## Source

Chapter 1.27, *Infinite DML: writing rows this node does not hold* - §First, a
refusal that names the next action; §Where the argument fails. Chapter 1.03 for
the rule that a refusal with a message is a correct outcome. Chapter 1.25 for the
lying signal this is an instance of, and for the **never ran** class that makes
phase 4's correct zero worth a phase. Chapter 1.23 and chapter 1.24 for the other
two zeros in the comparison. Chapter 1.21 for the ring that decides which key is
foreign. The evidence tags for every claim the chapter makes are in
`p1/27_status.md`, and for this chapter they are unusually important: the chapter
is intent throughout.
