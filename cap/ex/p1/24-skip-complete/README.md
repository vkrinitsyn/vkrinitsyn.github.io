# 24-skip-complete - the optimisation's three failure modes, two of which a one-table test cannot see

**Class: Illustrative** - `skip.sh` needs a cluster. **It was not run for this
book**, because the authoring machine has no cluster, no container runtime and
no local PostgreSQL. Its run instructions are intact, so running it is a
matter of having the lab rather than of writing anything new. **No output is
shown in this directory**, and the reasoning below is marked as reasoning
wherever it is not something the chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and two
encoded rules - `CFG_COMPLETE` for a level where a write registers and the two
phases happen, `CFG_SKIP` for one where it registers nothing. `TRACE_SQL` and
`RESET_SQL` are optional and are the difference between evidence and timings.

**Chapter:** 1.24, *Two-phase commit, and when it earns its price*
**Supports:** §The cheapest two-phase commit is the one that never runs - the
whole section: the measured speedup, the three properties of how the flag is
built, and the warning about the summed affected-row count.

## What it tests

### The speedup is the least interesting thing here

The chapter measures it: "282 to 358 transactions per second at one client
(+27%), 803 to 1078 at eight (+34%), with 500 transactions producing 1000
modify calls and **zero** completion calls". Phase 1 reproduces the shape of
that and will not reproduce the figures, because a shell loop calling `psql`
per insert measures process start-up. What phase 1 is actually for is the
**completion count in the trace** - `N` for the completing level, zero for the
skipping one - and the prepared-transaction count afterwards, which must be
zero on every node.

*Reasoning, and it sets up the rest of the directory.* A faster run with a
correct result is pleasant. A faster run that dropped a completion is a data
loss wearing an optimisation's clothes. So the three phases that follow are
the three shapes that failure takes - and the chapter says as much, calling
the flag's construction "worth more than the speedup".

### The phase that matters: a transaction touching two tables

> The client **ORs it in and never clears it**: a transaction can touch
> several tables, and one statement that needs no completion must not cancel
> an earlier one that does.

*Reasoning.* That is a correctness rule, and the way to get it wrong is to
*set* the flag from the last statement instead of accumulating it. Phase 3
builds exactly that case - one transaction, one table at the skip level and
one needing completion - and runs it in **both orders**:

| | first statement | second statement | must complete |
|---|---|---|---|
| order A | needs completion | needs none | yes |
| order B | needs none | needs completion | yes |

An ordering-dependent result is the most serious thing this directory could
find, and it is a lost commit rather than a slow one. Note what makes it worth
a phase of its own: **it is invisible to any test that uses one table per
transaction** - and the obvious test, phase 1, uses one table per transaction.

### The dangerous zero, which the chapter recorded as a warning

> the peers' summed affected-row count **must not** be used to decide this,
> because a legitimate zero-row apply is indistinguishable from nothing having
> happened.

*Reasoning.* That warning is testable. Phase 4 issues `update … set n = n` on
a table that needs completion: a write that registers, changes no data, and
whose effect on the peers is zero rows. The completion call must be
**present**. Zero completions there means the decision is being made from an
affected-row count somewhere, and the chapter's warning has been
re-introduced. It is chapter 23's healthy-looking zero in a third costume.

### The early returns

> It is **stamped once** in a wrapper around the save, from the transaction
> map, rather than at each of the five early returns inside - so a return
> added later cannot forget it.

Phase 2 exercises three paths that return early for different reasons - a
conflicting insert that does nothing, an update matching no row, a delete
matching no row. *Reasoning:* a path that returns without the flag stamped
would show up as a completion call for a write that registered nothing, which
is the trace's zero failing to be zero. This phase is weaker than 3 and 4,
because the design the chapter describes makes the defect structurally
impossible rather than merely absent - there is no per-return code to forget.
It is here because "structurally impossible" is a claim about code this
directory cannot read.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=skipped N=500
export CFG_COMPLETE=... CFG_SKIP=...
export TRACE_SQL="select modify_calls, completion_calls, prepares, commits
                    from <the call counter surface>"
export RESET_SQL="..."         # zero those counters
./skip.sh
# then drop both tables and remove their yt_config rows
```

`TRACE_SQL` is opaque because the chapter quotes "1000 modify calls and zero
completion calls", so those counters exist somewhere, but **no surface for
them is printed in this book.**

## What to look for

**Phase 3, both orders completing**, and the second table agreeing on every
node in both. This before anything else.

**Phase 4's completion call present.**

**The completion count in phase 1**: `N` then zero.

**Prepared transactions zero on every node**, at the start and at every point
after. A leak would mean the skip skipped a commit rather than a protocol.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Without `TRACE_SQL` this directory settles nothing.** Every phase but the
first depends on counting completion calls. A run without the trace has
timings and prepared-transaction counts, and the three failure modes it was
written to catch are all invisible. This is the most trace-dependent example
in the chapter.

**It cannot reproduce the measured speedup**, for the reason given above. The
chapter's figures were measured back to back with a real client at one and
eight concurrent clients; `pgbench` with a custom script is the vehicle PLAN.md
names for that, and it is not this.

**The version skew is not tested and must not be reported as passing.** The
flag's negative sense is what makes it safe across a mixed cluster, and
checking it needs two builds in one cluster with one of them predating the
flag. That is a release-engineering exercise. Phase 5 explains the property
and runs nothing.

**The `half` case is not covered.** The chapter's result includes "at `half`
the flag correctly staying off, all three nodes converging", and this script
only exercises a completing level and a skipping one. A third rule for `half`
would be a fourth configuration and a longer run; it is a real gap and an easy
one to close on a lab that has the rules to hand.

**Phase 2 cannot see what it is really about.** Whether the flag is stamped in
one wrapper or at five returns is a fact about source code. The phase can only
observe that the three early-return paths behave, which is consistent with
either implementation.

## Source

Chapter 1.24, *Two-phase commit, and when it earns its price* - §The cheapest
two-phase commit is the one that never runs; §The family of defects: the
record and the database disagreed, for why a leaked prepared transaction is
severe. Chapter 1.23, *Divergence, and how a copy is repaired*, for the
healthy-looking zero that phase 4 is a third instance of. Chapters 1.21 and
1.23 for the same default-to-the-old-behaviour argument about hashes and
checksums. `ex/p1/24-stuck-prepared/` is what a leaked prepared transaction
costs, if phase 1 ever finds one. The evidence tags for every claim the chapter
makes are in `p1/24_status.md`.
