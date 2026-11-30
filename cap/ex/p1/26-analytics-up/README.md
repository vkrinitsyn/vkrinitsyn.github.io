# 26-analytics-up - a read that succeeds slowly is the failure, and a row count cannot see it

**Class: Illustrative** - `analytics-up.sh` needs three linked clusters. **It was
not run for this book**, because the authoring machine has no cluster and no
container runtime. Its run instructions are intact, so running it is a matter of
having the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** three linked clusters as `ex/p1/26-three-clusters/` establishes
them - `UPPER`, `EAST`, `WEST` - plus `TBL` and `CFG_UP`, an encoded `CfgTabl`
for the analytics-up case. Chapter 16 shows those as base64 protocol buffers and
**prints no field layout**, so it comes from the operator tool. `PATIENCE` must
exceed the upper end of phase 4's measured range, or phase 5's absence is
impatience.

**Chapter:** 1.26, *Hierarchy: the key to limitless*
**Supports:** §Analytics up, dictionaries down - and nothing fetched sideways -
the analytics-up case and *not propagated means not readable*; §What the last run
proves, for the nought-to-five-second range and *never reached west*.

## What it tests

### Three assertions, and only the third tests the design

| | assertion | passes for free when |
|---|---|---|
| 1 | the rows arrive above | the build has no boundaries at all |
| 2 | the rows never reach west | west is simply down |
| 3 | **a read on west does not fetch them** | - |

*Reasoning.* The first two are what a reader expects a boundary test to be, and
both are satisfiable without the design being present. The third is where the
chapter's argument lives:

> **not propagated means not readable.** A node in a zone the table does not
> reach never receives the rows, and nothing forwards a read to where they live.
> Query forwarding and a read-through cache were both considered and **rejected**.
> That refusal is what makes a boundary cheap - a boundary that can be crossed on
> demand by any reader is not a boundary, it is a latency surprise.

### The finding: the signature of the failure is time, not rows

*Reasoning, and it is why every read in the script is timed.* A forwarded read
**succeeds**. The reader gets usable rows; it just took a round trip. So:

| west's read | means |
|---|---|
| fast and empty | the boundary holds, nothing was fetched |
| slow and empty | something tried - worth investigating even on a pass |
| **slow and non-empty** | the boundary is crossed on demand - the latency surprise, rejected by name |

A row-count assertion cannot separate these. It passes on the first two and
flags the third as *propagation*, which is the wrong diagnosis: the rows are not
there, they were fetched. And because the reader is served correctly, **nothing
in the system will ever report this.** It is the same class as
`ex/p1/26-three-clusters/`'s sideways connections - a design violation that costs
money and breaks nothing.

Phase 6 also prints the honest caveat: a local empty count and a local populated
count are both sub-millisecond, so if west's timings are indistinguishable from
upper's, the method has no resolution and the phase settles nothing. Only a round
trip shows up.

### Reachability comes first, and the script exits on it

Phase 1 proves every node answers before phase 5 reads an absence. *Reasoning:*
"never reached west" is the strongest claim in the directory and the cheapest to
get for the wrong reason. A dead west node reports zero rows and reads
identically to a boundary working perfectly. This is this part's recurring trap
with the nodes swapped - chapter 25's **never verify a seed on one node and
assert on another**.

### A range is measured because a range was claimed

> an east write reached the upper cluster **within nought to five seconds** and
> never reached west

Phase 4 writes `SAMPLES` separate rows and times each to arrival on every upper
node. *Reasoning:* one sample would produce a number the chapter did not claim,
and an average would hide the only interesting observation - a sample outside the
range. The instruction in the output is to report the range, not the mean.

It is worth noting the asymmetry the chapter records: downward was "a second
later", upward "nought to five seconds". This directory measures the slow
direction.

### Phase 7 is the control that separates rule from habit

The table is configured writable from below, so a write from above must be
refused. *Reasoning:* without that check, phases 3 to 5 are consistent with rows
simply tending to flow upward in this build. The refusal is what shows a rule is
being applied.

And the reading instruction matters: the chapter's measurement is that "every
write a cluster may not make was refused" in all three clusters. A refusal on two
upper nodes and an acceptance on a third is chapter 25's leak-point rule and
**worse than a uniform failure**, because it is intermittent by node.

## How to run it

```sh
export UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4"
export TBL=analytics CFG_UP=... SAMPLES=10 PATIENCE=30
./analytics-up.sh
# then drop the table and clear its config row in all three clusters
```

Run `ex/p1/26-three-clusters/` first. Every assertion here depends on the layout
being what it says it is.

## What to look for

**Phase 6's timings before phase 5's counts.** The count is the weak assertion.

**The range in phase 4, not its average.**

**`reachable=1` beside every zero in phase 5.** A zero without it is not a
result.

**Any rows on west at all.** The strongest negative finding available here: a
sideways crossing no rule named, and one that fails silently - unlike the
chapter's third fault, where a routed party taking in upper nodes failed loudly.

**Any acceptance in phase 7, including a partial one.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Phase 6 may have no resolution.** Sub-millisecond local reads cannot be
separated by `date +%s%N` around a `psql` invocation, whose own start-up
dominates. A serious version measures inside one session with `\timing` or
`EXPLAIN ANALYZE`; this script's version will detect a cross-cluster round trip
and nothing finer, which is enough for the three-way table above and not enough
for anything else.

**It cannot distinguish "forwarding was never built" from "forwarding exists and
is switched off".** Both produce fast and empty. The chapter says both mechanisms
were considered and rejected, which is a design fact no run can confirm.

**It needs the encoded rule**, and this book prints no field layout for
`CfgTabl`. `CFG_UP` comes from the operator tool, and a wrong encoding produces a
run where everything passes and nothing was configured.

**It does not test propagation to new members.** The chapter's run turned the east
cluster over entirely - three copies added and all four originals retired under
load - and a table that reaches every *current* member is a weaker claim than one
that reaches every member *through a turnover*. That needs the growth harness.

**The configuration row's own travel is out of scope** and is deliberately
reported without being asserted on. The configuration table is the unrouted table
in this layout, which makes where its rows appear a fact about
`ex/p1/26-members-not-peers/`.

## Source

Chapter 1.26, *Hierarchy: the key to limitless* - §Analytics up, dictionaries
down - and nothing fetched sideways; §What the last run proves. Chapter 1.20,
*Zones, tiers, and the shape as data*, for the fields that distinguish holding a
table from being allowed to originate writes to it. Chapter 1.16 for the encoded
configuration row. `ex/p1/26-three-clusters/` establishes the layout this
assumes; `ex/p1/26-dictionary-down/` is the same holding-without-writing
distinction with the tiers swapped; `ex/p1/26-members-not-peers/` is where the
configuration table's own propagation belongs. The evidence tags for every claim
the chapter makes are in `p1/26_status.md`.
