# 28-plan-against-it - the third arrival of the same empty result, and the first one the fix cannot live inside

**Class: Illustrative** - `plan.sh` needs a cluster, and the engine that would
consume these surfaces is **not in the distribution**: "the surfaces are built,
the engine integration is analysis", and "the client is not yet in the
distribution, so the binding stays inert until an engine is stood up beside it."
So the script reads the surfaces as a planner would and asserts on what they
*say*; it cannot run a distributed query. **It was not run for this book**,
because the authoring machine has no cluster. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** `NODES`, `PLACEMENT_SQL`, and `TBL` pointing at a table that is
**not on every node** - the script **exits** if every node holds it, for the
reason phase 0 gives. `LAYOUT_SQL` gates phase 4. Both surfaces are described in
prose and **neither is printed** anywhere in this book.

**Chapter:** 1.28, *Data flow: sources and destinations*
**Supports:** §The handoff to a query engine - both surfaces, the authoritative
flag, the refusal to execute, and the stability window; §Where the argument
fails, for the engine's absence and the window being advisory.

## What it tests

### The finding: where the fix can live depends on who owns the execution

The chapter says this is the third arrival of one problem:

> a planner that scans a node not holding the table reads the empty result as *no
> matching rows* rather than *not here*, and under-reports **without a single
> error**. A catalogue that cannot say "I am not sure" is worse than no catalogue
> - and it is the same principle as chapter 23's third verdict and chapter 25's
> dangerous zero, arriving for the third time in this part from a different
> direction.

*Reasoning, and it is the directory's point.* The first two were fixed **inside
the thing that was lying**:

| | the fix | where it lived |
|---|---|---|
| chapter 23's empty verdict | a **third verdict**, so the comparison could say "not sure" | inside the comparison |
| chapter 25's dangerous zero | a **row-count floor**, so the check refused to run | inside the check |
| **here** | **publish a flag and hope** | nowhere the cluster controls |

Because the cluster refuses to execute - "never forwards data for someone else's
query... and never becomes a query router" - **it cannot notice the mistake the
flag exists to prevent.** The chapter says the same of the window: "The cluster
can say when a cut is safe; it cannot stop a caller from ignoring that."

So this is the one instance of the three where the correct design leaves the
failure **fully available**, and that is not a contradiction - it is what a
boundary costs. The alternative is the router the chapter refuses to become, which
would move the under-reporting inside the cluster rather than solve it.

What a reader should take from the three together: an empty result is ambiguous in
every system that has one; the fix is always to make the ambiguity *sayable*; and
**where the fix can live depends entirely on who owns the execution.** When you do
not own it, publishing the distinction is the most that can be done - and it is
still worth doing, because a caller who wants to be correct now can be.

### Phase 0 refuses the obvious table

*Reasoning.* The natural table to test with is one that works everywhere, and on
such a table there is **no node for which the flag should be false** - so phases 1
to 3 pass on a build with no flag at all. The script exits and says so. That is
`ex/p1/25-counted-no-op/`'s subject applied to a whole directory, and it is the
easy mistake here.

### Phase 2's failures, ranked by how badly they mislead

| | |
|---|---|
| the flag is **missing** | a planner cannot ask. The pre-fix state |
| the flag is **always true** | **worse than missing**, because a planner that checks it is reassured. A catalogue saying "I am sure" when it is not is the only thing worse than one that cannot say "I am not sure" |
| true on one node that holds nothing | under-reports by that node's share - **slightly wrong every time**, which is harder to notice than badly wrong once |

*Reasoning.* The harmless direction - false on a node that *does* hold the table -
is still worth reporting: it costs work on every query and nobody will complain.

### Phase 3 separates the two empty cases, and only one needs the flag

*Reasoning, and it decides how much the flag is carrying:*

| | the scan | a planner |
|---|---|---|
| the table does not exist here | **errors** | notices. The flag is a convenience |
| the table exists and is **empty** here, because this node is outside its placement | **succeeds, no rows** | cannot tell this from a genuinely empty range. **The flag is the only difference there is** |

The second is what the chapter's sentence is about, and it is what a *zoned* table
produces - because the configuration row travels where the rows do not, which
`ex/p1/26-analytics-up/` notes at its own phase 2. The table is present,
registered, readable and empty on a node that is not supposed to answer for it.

### Phase 4's two checks, neither implied by the other

Chapter 19's own live scenario is "partition predicates, **executed**, tile the
table exactly once", and *reasoning* says the pair matters:

- the counts must **sum** to the table's total - nothing missed
- every pair must intersect in **zero** rows - nothing twice

A layout can cover everything and overlap, or be disjoint and leave a gap. And an
overlapping layout **double-counts**, which is the opposite error from phase 2's
and, unlike it, produces a number that is too *big* - so it is the one somebody
eventually notices.

The equal-row claim is reported rather than asserted: "equal-row ranges" against
live data is approximate by nature, and a strict assertion on it fails for reasons
that are nobody's defect.

### Phase 5: three of six header fields fail silently when ignored, not one

*Reasoning.* The chapter names the placement flag as "the field a planner must
actually check". Two more behave the same way:

| field | ignored by a planner |
|---|---|
| **ignored columns** | plans against columns the cluster does not consider part of the table |
| **the table's own filter** | **over**-reports |
| plannable = false | takes a layout the cluster declined to vouch for |

All three produce a wrong answer with no error, which is the same failure shape as
the flag's. And `plannable` is a refusal wearing a field name: the assertion is
that an unplannable table **says so** rather than returning a layout that happens
to be wrong - though the test needs a table the cluster cannot plan, and the
chapter does not say what makes one unplannable.

### Phase 6 demonstrates the hazard rather than asserting against it

Four reads of one count during a write, four different answers, none of them an
error. *Reasoning:* that is what "advisory" means in practice, and it is the honest
limit of the whole handoff - the surface is correct, the window is published, and a
caller who does not read it gets numbers that look exactly like the right ones.

**The assertion a suite can actually make** is that the window is present and
non-zero. Whether a caller honours it is not a property of this cluster.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=scoped                 # must NOT be on every node
export PLACEMENT_SQL="..." LAYOUT_SQL="..."
./plan.sh
```

## What to look for

**Phase 2's flag against the ground-truth column.** False exactly where the node
holds nothing.

**Phase 3's silent empty case.** The loud one needs no flag.

**Phase 4's sum and its pairwise overlaps.** Both, not either.

**Phase 6's four different counts.** Nothing errs, and that is the result.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot run a distributed query**, because the engine is not in the
distribution and the binding is inert. Every claim about parallel analytics
against this cluster is a claim about a published surface.

**It needs both surfaces supplied from outside.** The chapter describes the
placement surface's columns in prose and names no relation or function; chapter 19
describes the layout at length and prints no signature. A wrong `PLACEMENT_SQL`
produces a run where the flag appears absent and the directory reports its worst
finding for the wrong reason.

**It cannot test `plannable = false`** without knowing what makes a dimension
unplannable, which the chapter does not say.

**It cannot test whether a caller honours anything.** Three fields fail silently
when ignored and this is a property of callers, not of the cluster - which is
exactly the finding, so it is a limit the directory is about rather than one it
apologises for.

**Phase 4's equal-row check is reported, not asserted**, for the reason above.

**It says nothing about the refusal to forward.** "Never forwards data for someone
else's query" is chapter 26's rule, and `ex/p1/26-analytics-up/` phase 6 is where
a forwarded read would show up - as a read that succeeds slowly.

**The chapter's own status is uncomfortable and should be quoted in any run
report**: the engine integration is "analysis that has already been partly
superseded by the topology that got built underneath it."

## Source

Chapter 1.28, *Data flow: sources and destinations* - §The handoff to a query
engine; §Where the argument fails. Chapter 1.19, *Virtual dynamic partitioning*,
for the layout, the executable predicates and the live "partitions" scenario
phase 4 restates. Chapter 1.23 for the third verdict and chapter 1.25 for the
dangerous zero - the two earlier arrivals of this problem, in
`ex/p1/23-corrupt-and-heal/` and `ex/p1/25-counted-no-op/`. Chapter 1.26 for the
refusal to forward, tested in `ex/p1/26-analytics-up/`. The evidence tags for
every claim the chapter makes are in `p1/28_status.md`.
