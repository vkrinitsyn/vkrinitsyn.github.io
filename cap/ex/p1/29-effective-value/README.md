# 29-effective-value - one layer set is nothing to be wrong about

**Class: Illustrative** - `effective.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster and no container
runtime. Its run instructions are intact. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** `NODES`, a harmless `KNOB`, and `EFF_SQL` - the chapter describes
the effective-value call exactly and **names no function**. `DIFF_SQL`, `ALL_SQL`
and one `SET_*` per writable layer determine how much of the directory runs; with
fewer than two writable layers **phase 2 is skipped**, for the reason below.

**Chapter:** 1.29, *Operating it with SQL, and proving it*
**Supports:** §The answer surface, and the three questions it answers well - the
first question and the companion call, and the runtime letters; §Why
configuration is a table, reason six; §One table, a letter per kind of row, for
the per-node values in module C.

## What it tests

### Finding 1: one layer set is nothing to be wrong about

*Reasoning, and it is why the directory exists in this shape.* The obvious test
is: set a value, read it back, check it won. **That test passes on an
implementation whose resolution order is completely reversed**, because with one
layer populated every order gives the same answer. It is not a weak test of the
order; it is not a test of the order at all.

Five sources are named, so the experiment is a **ladder** - all five
distinguishable at once, then the winner removed, five times down to the
compiled-in default:

| state | effective value must be |
|---|---|
| all five set | the session setting |
| session removed | the database override |
| override removed | this node's own row |
| node row removed | the cluster catalogue |
| catalogue removed | the compiled-in default |

Five reads test four orderings, every read is a comparison rather than a lookup,
and **a single step out of place shows up as exactly one wrong read.**

### Two different ladders, and a test that uses one list will misread the other

*Reasoning.* Chapter 16 gives **four** layers for a *table's* settings - the
table's own row, the database's override, the catalogue default, the compiled-in
default. This chapter gives **five** for a *cluster knob*, adding the session
setting. They are different ladders for different kinds of setting;
`ex/p1/29-table-rule/` is the four-layer one.

### Finding 2: the third outcome is the only one that looks right

> and **each layer's value beside it**

*Reasoning.* This is the half that makes the call worth having and the half a
test skips, because the winner is the obvious thing to assert on:

| | |
|---|---|
| every layer shown with its own value | correct, and debuggable |
| only the winner shown | answers "what is it" and not "who set it" - the question the surface exists for |
| every layer shown holding the **winner's** value | technically an answer, useless, **and it passes any assertion written about the winner** |

Phase 3's check is therefore a count of *distinct* values in the output, not a
check of the winner.

### Finding 3: a filtered list's failure mode is omission, and omission is invisible in its own output

> A companion call lists **every setting whose effective value differs from its
> default**, with provenance.

*Reasoning.* A setting that differs and is not listed is invisible, and nothing
in the list says it is short. The only check is to compute the same set
independently - enumerate every setting, read each one's effective value and its
default, and compare - which makes phase 4 a **cross-check of a surface against
itself**, the only kind of check a filtered list admits.

The scale makes it worse: the knobs are "over a hundred names", so a list of
twelve looks plausible whether it is complete or not. Without `ALL_SQL` the
script says the cross-check is impossible rather than reporting a pass.

And the asymmetry matters: the list over-reporting is harmless and worth noting;
the list being **short** is the finding, because every setting missing from it is
a change nobody can see.

### Phase 5: a per-node difference is not a replication failure

> **The same table holds rows that travel and rows that never do.**... A table
> that mixes cluster-wide configuration with node-local state is convenient and
> is also a trap for anyone who assumes that everything in it means the same
> thing everywhere.

*Reasoning.* Module C holds cluster knobs *and* per-node values, so one knob's
effective value can legitimately differ per node. The test is not that the values
agree - it is that **each node's answer names its own source**. Differing values
with source "this node's own row" is correct; differing values all claiming
source "cluster catalogue" is a real finding, because the catalogue is
cluster-wide and its layer cannot legitimately differ between nodes.

### Phase 6's inverse test is the one that catches a cache

> The letters that answer are **never stored** - they are computed per call -
> which is how the surface stays honest about live state.

*Reasoning.* The forward test is to read a runtime answer across a change without
waiting; a stored copy lags and a computed answer cannot. The inverse test is
stronger: **a runtime letter must not appear in the configuration table at all.**
A stored row with a runtime letter is a cached answer that will eventually be
wrong, which is the thing computing-per-call exists to prevent.

The chapter's own list of what the runtime letters carry ends on the sentence
that is this whole chapter's thesis: the leadership move of chapter 18 is "an
operator **command** issued through the same function, not a separate
administrative protocol." The command and the question have the same shape.

## How to run it

```sh
export NODES="host-a host-b host-c" KNOB=sql_timeout_sec
export EFF_SQL="..." DIFF_SQL="..." ALL_SQL="..."
export SET_CAT_SQL="..." SET_NODE_SQL="..." SET_DB_SQL="..." SET_SESSION="..."
./effective.sh
```

**Note the knob's name before starting.** An interrupted run leaves it set at
several layers, which is the exact state this directory exists to make readable.

## What to look for

**In phase 2, which rung fails** - one wrong read localises the fault.

**In phase 3, the number of distinct values**, not the winner.

**In phase 4, settings in the computed set and missing from the list.**

**In phase 5, two nodes both claiming the cluster catalogue with different
values.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It needs the calls supplied from outside.** The chapter describes the
effective-value call and its companion precisely - value, source, every layer -
and names no function for either, so `EFF_SQL`, `DIFF_SQL` and `ALL_SQL` all come
from the operator tool.

**With fewer than two writable layers there is no order to test**, and the script
skips phase 2 rather than running a one-rung ladder.

**"Removing a layer" is ambiguous and the script says so.** It writes an empty
value, and whether that removes the layer or sets it to zero is exactly the
question `ex/p1/29-table-rule/` is about. If a rung does not drop, that may be a
surface that cannot express "unset" rather than a wrong order - which is itself a
finding, about the surface.

**It cannot test the session layer without a session.** Each `psql -c` is its own
session, so phase 2 sets and reads the session value in one invocation; a
multi-statement session test needs a held connection, the same limitation
`ex/p1/27-one-view-change/` phase 4 records.

**Phase 6 is described and not run.** Reading a runtime answer across a change
needs something to change - a leadership move, a reconciliation round - and those
belong to `ex/p1/23-corrupt-and-heal/` and chapter 18's estate.

**It says nothing about the write path's own validation.** Whether a knob rejects
a nonsensical value at the layer it is written to is a separate surface, and
chapter 27's phase 4 is where that pattern - a setting whose prerequisites are
enforced where the truth is visible - is tested.

## Source

Chapter 1.29, *Operating it with SQL, and proving it* - §The answer surface, and
the three questions it answers well; §Why configuration is a table; §One table, a
letter per kind of row. Chapter 1.16, *Consistency as configuration*, for the
stored-versus-effective distinction this surface is the interface to, and for the
four-layer table ladder. Chapter 1.18 for the leadership move issued through the
same function. `ex/p1/29-table-rule/` is the four-layer ladder and the
unset-versus-zero question; `ex/p1/29-written-not-applied/` is the other half of
"present and inert". The evidence tags for every claim the chapter makes are in
`p1/29_status.md`, and this chapter's status table carries a split between built
and planned claim by claim - several configuration decisions in it are "designed
with their tests specified and not all built".
