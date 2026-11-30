# 24-transfer - the same cluster, one configuration row apart, faster and wrong

**Class: Illustrative** - `transfer.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and two
encoded rules from the operator tool - `CFG_SPLIT`, placing the two accounts
in **different** boundaries at a level that defends a cross-boundary
constraint, and `CFG_EVENTUAL`, the same table at the eventual level. Phase 4
**deliberately runs a workload expected to break the invariant**, on this
script's own table.

**Chapter:** 1.24, *Two-phase commit, and when it earns its price*
**Supports:** §When it earns its price - the table's first and last rows, and
the sentence that the price is a property of the table rather than of the
cluster; §The rule, costed; §It is PostgreSQL's own two-phase commit; §Six
round trips, and why PostgreSQL's replication needs one.

## What it tests

### The shape, not the subject

A transfer is the stock illustration and chapter 06 is at pains to say that
transactions are **not about money**. What matters is the shape: two rows in
two boundaries, and an invariant that is a statement about both of them at
once. This script uses balances because that makes the invariant checkable in
a single query - `sum` constant and `min` not negative - not because the
mechanism is financial.

Those two conditions are exactly what a cluster without a two-phase commit
cannot hold across a boundary, and the chapter's argument is that they are
business rules rather than database preferences.

### Why the serial transfer is in phase 1 and proves nothing

*Reasoning.* A cluster with no coordination whatsoever gets a single serial
transfer right. Phase 1 exists so that a failure there stops the run before
the interesting part - it is a smoke test, not evidence. The experiment is
phase 3: concurrent writers, transfers in **both** directions, originating on
two different nodes.

### The comparison that is the whole directory

The chapter's costing table ends with a row that reframes everything above it:
at the eventual level the entire two-phase apparatus costs 0.14 ms "because
they do not happen", and therefore —

> The price of this chapter's mechanism is not a property of the cluster; it
> is a property of the table you turned it on for.

*Reasoning.* That sentence is testable as two numbers on one cluster. Phases 3
and 4 run the identical workload against the identical table, one
configuration row apart:

| | level | expected |
|---|---|---|
| phase 3 | defends the cross-boundary constraint | slower, invariant holds |
| phase 4 | eventual | **faster, and wrong** |

The eventual run is expected to be faster *and* to break the invariant. That
is the demonstration, and it is why `CFG_EVENTUAL` must point at this
script's own table and nothing else.

Note what the local `CHECK (balance >= 0)` cannot do here, which is the
chapter's point in miniature: it is enforced on each node separately, so it
catches a negative balance but cannot see a *total* that is only wrong when
the two copies are read together. A constraint that spans machines is not a
constraint a single machine can hold.

### The asymmetry in how to read phase 4

*Reasoning, and it matters for honesty.* A corrupted invariant in phase 4 is
definite evidence. An intact one is not a refutation - the window is narrow,
and a fast lab or a small workload may simply not hit it. The script says to
raise `WRITERS` and `N` before concluding the level makes no difference. One
direction of this experiment is conclusive and the other is not, and a run
that reports "eventual was fine" has most likely not run hard enough.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=accounts N=200 WRITERS=4
export CFG_SPLIT=...        # accounts 1 and 2 in different boundaries
export CFG_EVENTUAL=...     # the same table, eventual
./transfer.sh
# then drop the table and remove its yt_config row - it does not clean up
```

## What to look for

**`sum=2000` after phase 3**, with `min >= 0`. A sum that moved means a
decision landed in one boundary and not the other, which is the failure the
chapter exists to prevent.

**Phase 4 faster than phase 3, and its invariant broken.** Both halves.

**Phase 2's elapsed number only as a loose upper bound.** It includes a `psql`
start-up per statement, so it is far above the chapter's ~8 ms origin wait and
is in the script for the phase-3-against-phase-4 comparison rather than as a
measurement of the protocol.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot measure the protocol.** Six round trips, the ~8 ms origin wait and
the 0.14 ms eventual cost are the chapter's measurements under its own stated
conditions. A shell loop calling `psql` per transaction measures process
start-up more than it measures the commit path. Reproducing those numbers
needs a client that holds a connection and a trace, which is `pgbench` with a
custom script and a server-side trace - named in PLAN.md §5 as part 1's
vehicle, and not this directory.

**It does not show the round trips at all.** Whether a transfer did two phases
or none is inferred here from timing and from the configuration, not observed.
`ex/p1/24-skip-complete/` is the directory that looks at the trace.

**A single boundary pair.** Two accounts, two boundaries. The chapter's table
also covers a dictionary every node reads - the same mechanism, monthly, where
"the price does not matter" - and that case is not exercised.

**And the one-phase knob is untouched.** The chapter says a cluster-level knob
for the single-participant case "exists, it is off, and nothing is published
about it". Nothing here turns it on, and nothing should until something is
published about it.

## Source

Chapter 1.24, *Two-phase commit, and when it earns its price* - §When it earns
its price; §The rule, costed; §It is PostgreSQL's own two-phase commit; §Six
round trips, and why PostgreSQL's replication needs one. Chapter 1.06,
*Transactions are not about money*, for why the shape rather than the subject
is what generalises. Chapter 1.03 for the rule this chapter costs, and chapter
1.16 for the per-table level the two phases follow from.
`ex/p1/24-different-entities/` is the same workload reshaped so the two phases
never happen, and `ex/p1/24-skip-complete/` is where the round trips are
counted. The evidence tags for every claim the chapter makes are in
`p1/24_status.md`.
