# 23-corrupt-and-heal - the assertion has to be positive, and the obvious one is not

**Class: Illustrative** - `heal.sh` needs a cluster. **It was not run for this
book**, because the authoring machine has no cluster, no container runtime and
no local PostgreSQL. Its run instructions are intact, so running it is a
matter of having the lab rather than of writing anything new. **No output is
shown in this directory**, and the reasoning below is marked as reasoning
wherever it is not something the chapter states outright.
**Requires:** two or more nodes with the extension installed and the service
running, `NODES` and `TBL` in the environment, and - because this book names
no counter surface - `STATS_SQL` from the operator. `ALERT_SQL` is optional.
It **corrupts a row on purpose** and relies on the cluster to repair it.

**Chapter:** 1.23, *Divergence, and how a copy is repaired*
**Supports:** §The repair had never once run, for the healthy-looking zero and
what it concealed; §The vote, the repair, and the row that is blocked, for the
majority rewrite; §Detection is the apply, not a scanner, and §The descent:
bounds, frames, rows, for what the sweep is doing while this script waits.

## What it tests

### The obvious check would have passed for the product's whole life

The chapter's centrepiece is that two parameter-binding defects meant "the
repair half of self-healing **had never run, once, in the product's life**",
and that it was invisible because the surface read *zero rounds, zero rows
checked* - "indistinguishable from *nothing needed repair*".

*Reasoning, and it is the only reason this directory exists.* Write the test
the obvious way - corrupt a row, wait, confirm every copy agrees - and it
passes throughout that entire period. Not because the repair worked, but
because a sweep that never ran never reported a difference, and a row nobody
looked at is a row nobody says is wrong. The negative assertion "no
divergence remains" is satisfied by a cluster that is not looking.

So the assertion has to be positive, and `heal.sh` phase 4 prints the four
counters a pass actually requires:

| counter | what a pass needs | what the zero concealed |
|---|---|---|
| `rounds` | **up** | nothing looked |
| `checked` | **up** | nothing looked at this table |
| `divergent` | **up by ≥ 1** | the sweep ran and missed it |
| `repaired` | **up by ≥ 1** | the repair was never reached |

And the row's own value is listed last on purpose: it is the check that
passes when nothing happened at all.

### The counter that should stay still

*Reasoning.* One node against the rest is a minority, so this row is
repairable and `blocked` should **not** move. If it does, the repair was
attempted three times and refused to take, and the chapter is explicit about
what that looks like: "blocked because the repair failed" and "blocked
because the cluster cannot agree" are identical in the surface, so "a cluster
whose repair is entirely broken therefore presents as a cluster doing its
job."

That is why this directory has a sibling. `23-split-vote-blocked` produces a
blocked row whose cause is *known* to be disagreement. The two runs together
are what let an operator tell the two causes apart; neither alone can.

### Why the corruption has to be out of band

A write through the cluster would be replicated and agreed, which is the
opposite of the subject. Writing directly on one node is the only way to
manufacture a divergence on purpose, and it is what the chapter's own live
checks do. Phase 2 verifies the corruption stayed local and stops if it
spread - a `-1` that reached the other nodes means no divergence was created
and everything after it would be measuring nothing.

### What the script deliberately does not do

It never pokes the sweep. The chapter's whole subject is self-healing, and a
repair that happens only when asked is not that - so phase 3 waits on the
cluster's own schedule and `WAIT` is the one number that may need raising on
a slow lab.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=healed
export STATS_SQL="select rounds, checked, divergent, repaired, blocked
                    from <the repair counter surface>"
export ALERT_SQL="..."            # optional, to confirm an alert was filed
./heal.sh
# then drop the table afterwards - it does not clean up
```

`STATS_SQL` is opaque for the usual reason: chapter 23 describes the counters
and chapter 29 is the operator's surface, but **no relation or function for
them is printed in this book.**

## What to look for

**`repaired`, against its baseline from phase 1.** Everything else is
context. A run that ends with the copies agreeing and `repaired` unchanged is
the failure this directory exists to catch, and it reads as success on any
check written the obvious way.

**`blocked` staying put.** If it moved, read `23-split-vote-blocked` next and
compare the two surfaces.

**Whether phase 2's `-1` stayed on one node.** If it spread, stop.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.** That the obvious assertion would have passed during the broken
period follows from the chapter's own account of the zero; it is not
something this script has demonstrated.

**It cannot reproduce the defect it is designed to catch.** The two
parameter-binding faults are fixed. Running this on a current build should
show the counters moving, which confirms the repair works *now* and says
nothing about whether the check would have caught it then. The value here is
the shape of the assertion, not a reproduction.

**It says nothing about the unit tests.** The chapter notes the repair's unit
tests "all passed, and always had - none of them can bind a parameter against
a real PostgreSQL, so the entire defect class is invisible to them". That is
chapter 25's thesis and `ex/p1/25-*`'s subject, and no shell script against a
live cluster speaks to it.

**One node, one row, one corruption.** The chapter's recovery shapes include
rows a node lacks, a newest row above its own maximum, a row only it has, and
an ignored column kept as it was. None of those are exercised here. This is
the simplest case, chosen because it is the one where the assertion question
is clearest.

## Source

Chapter 1.23, *Divergence, and how a copy is repaired* - §The repair had
never once run; §The vote, the repair, and the row that is blocked;
§Detection is the apply, not a scanner; §The descent: bounds, frames, rows.
Chapter 1.16 for the dedicated SQL state a blocked row's writes are refused
with. Chapter 1.25, *Nine defects and 231 passing tests*, for why the
repair's unit tests could not have caught this.
`ex/p1/23-split-vote-blocked/` is the control for the `blocked` counter, and
`ex/p1/23-quiescent/` is the same repair reached by the age path instead of
the row path. The evidence tags for every claim the chapter makes are in
`p1/23_status.md`.
