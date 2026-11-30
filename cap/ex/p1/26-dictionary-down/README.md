# 26-dictionary-down - "every member" is two hops, and a sampling test confirms one

**Class: Illustrative** - `dictionary-down.sh` needs three linked clusters. **It
was not run for this book**, because the authoring machine has no cluster and no
container runtime. Its run instructions are intact, so running it is a matter of
having the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** three linked clusters as `ex/p1/26-three-clusters/` establishes
them, plus `TBL` and `CFG_DOWN` - an encoded `CfgTabl` where the upper cluster
originates and both lower clusters hold without originating. Chapter 16 shows
those as base64 protocol buffers and **prints no field layout**. The script exits
if either lower cluster has no leader, because then the feed has nowhere to
terminate and the uniform absence that follows is a different finding.

**Chapter:** 1.26, *Hierarchy: the key to limitless*
**Supports:** §Analytics up, dictionaries down - and nothing fetched sideways -
the dictionaries-down case, *a zone holding a table it may not write*; §Placement
is transitive; connectivity is not, for *downward is leader-terminated*; §What the
last run proves, for *reached every member of both lower clusters* and *every
write a cluster may not make was refused*.

## What it tests

### The first finding is about one word

> a top write reached **every member** of both lower clusters by the
> cross-cluster feed a second later

*Reasoning.* Because downward is leader-terminated, a row reaching a follower
below has crossed **twice**:

| hop | from | to | by |
|---|---|---|---|
| 1 | an upper node | the lower cluster's **leader** | the cross-cluster feed |
| 2 | that leader | the lower cluster's followers | ordinary in-cluster replication |

A test that reads one node per lower cluster confirms hop 1. It will often pick
the leader, because the leader is the node whose address a test already knows -
and then the failure it cannot see is **leader-only arrival**: the feed working
perfectly and the rows stopping at the node that received them.

That failure is this estate's characteristic bug, not a hypothetical. The
chapter's sign-in fault is the same shape: a new leader "signed in through the
upper *leader*, which **admitted it there and nowhere else**". Phase 7 spells out
what a sampling run of this very script would have reported - four passes, on a
build where every follower below holds nothing.

So every phase enumerates every node, and the leaders are marked so a
leader-only pattern is visible at a glance rather than inferable afterwards.

### The second finding: the three changes are not equally safe to lose

The chapter says the lower tiers "receive as an update", and a dictionary is read
constantly and changed occasionally. *Reasoning:*

| change lost | the lower cluster | found by |
|---|---|---|
| insert | has no entry; a lookup misses | whoever looked |
| update | serves the **old value**, with confidence | nothing - the row count is unchanged |
| delete | serves an entry that exists nowhere above | **not a comparison driven from the top** |

The last row is the one worth the phase. A check that walks the authoritative
side's rows and verifies each one below **never visits** a row that is no longer
on the authoritative side. The deleted entry below is invisible to it.

A digest comparison catches it, which is chapter 23's argument for a frame
comparison over a position, restated by a different route. Phase 5's closing
instruction is therefore to establish which kind of check a suite uses before
trusting it on deletes.

Phase 4 makes the matching point at smaller scale: it reads the **value**, not
the count, because the count was 4 before the update and is 4 after it on a node
that missed it.

### The precondition that is easy to skip

"A zone holding a table it may not write" is two facts, and phase 6 reads both on
the same node:

| | | |
|---|---|---|
| holds + refused | correct - the dictionaries-down case | |
| holds + **accepted** | the origin rule is not enforced here | |
| absent + refused | **proves nothing** - there is no table to write to | |
| absent + accepted | the worst - a node that creates its own copy | |

*Reasoning.* This is the same four-state structure as
`ex/p1/25-half-install/`, about a different pair of facts, and it is worth
repeating for the same reason: a one-question check passes wrongly on two of the
four states, and they are the dangerous two.

Phase 6 also re-reads the rejected row across all three clusters afterwards,
because a local write that was accepted *and then travelled* is a second,
separate finding.

## How to run it

```sh
export UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4"
export TBL=dict CFG_DOWN=... PATIENCE=15
./dictionary-down.sh
# then drop the table, clear its config rows, remove any ZZ row phase 6 inserted
```

`PATIENCE` is 15 seconds against the chapter's "a second later" on purpose: an
absence has to be absence, not impatience.

## What to look for

**Leader-only arrival in phases 3, 4 and 5.** The `LEADER` marks are there to
make it a glance rather than a cross-reference.

**Phase 4's value, not its count.** A stale label with the right row count is the
silent failure.

**Phase 5's `DD`.** A stale deleted entry below is the one defect in this
directory that a top-driven comparison cannot find.

**The holding column in phase 6.** A refusal without holding is not evidence.

**Phase 7, read against phases 3 to 6.** It is the only part of the directory
that says what the directory's own method is worth.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot confirm the two hops exist.** That downward is leader-terminated is
read from the chapter, and the enumeration is designed around it. A build where
the feed reaches every member directly would pass every phase here, and the
cross-boundary connection count - `ex/p1/26-three-clusters/` phase 4 - is where
that would show.

**It needs the encoded rule**, and this book prints no field layout for
`CfgTabl`. A wrong `CFG_DOWN` produces a run in which everything passes and
nothing was configured.

**The timings are not measured.** The chapter's "a second later" is a figure from
its own run; this script waits `PATIENCE` and reads. Reproducing the figure means
timing arrival per node, which `ex/p1/26-analytics-up/` does for the upward
direction and this one deliberately does not duplicate.

**It does not test propagation to a node that joins later.** The chapter's run
added copies to every level at runtime, each following in three to four seconds.
A dictionary that reaches every current member is a weaker claim than one that
reaches a member that arrives after the write, and the second is the one an
operator cares about. That needs the growth harness.

**Phase 6 can leave a row behind.** If a lower node accepts the write, the
cleanup is manual, and the script says so rather than attempting a delete that
might itself be refused.

## Source

Chapter 1.26, *Hierarchy: the key to limitless* - §Analytics up, dictionaries
down - and nothing fetched sideways; §Placement is transitive; connectivity is
not; §A dial rule is a claim about another cluster's present, for the sign-in
that was admitted in one place only; §What the last run proves. Chapter 1.20 for
the fields that separate holding from originating. Chapter 1.23 for the frame
comparison that phase 5's stale delete argues for. `ex/p1/26-three-clusters/`
establishes the layout; `ex/p1/26-analytics-up/` is the opposite direction and
the same holding-without-writing distinction inverted;
`ex/p1/25-half-install/` is the four-state structure phase 6 reuses. The evidence
tags for every claim the chapter makes are in `p1/26_status.md`.
