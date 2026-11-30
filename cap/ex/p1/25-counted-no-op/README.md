# 25-counted-no-op - an assertion that cannot fail is indistinguishable from a broken one

**Class: Illustrative** - `no-op.sh` needs a cluster. **It was not run for this
book**, because the authoring machine has no cluster and no container runtime.
Its run instructions are intact, so running it is a matter of having the lab
rather than of writing anything new. **No output is shown in this directory**,
and the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and
`DIGEST_SQL` - SQL that produces a digest for the table on whichever node it is
run against. The book describes a frame comparison and names "the diff helpers"
but **prints no signature for either**, so the digest is supplied from outside.
A plain `md5(string_agg(...))` makes the script run; it also weakens phase 3,
and the script says so.

**Chapter:** 1.25, *Nine defects, 231 passing tests, and what that ratio means*
**Supports:** §Four defects in the harness built to find defects - the first,
the digest comparison of two empty tables; §The two questions - the first one;
and §Demand proof, not reports from §Three rules this left behind.

## What it tests

### The defect, which is one sentence long and cost a day

> A digest comparison of two empty tables passes. The checksum of nothing equals
> the checksum of nothing, so the migration test printed that both sides agreed
> exactly - **for an entire day**, while both held zero rows.

Phase 2 is that, reproduced. There is nothing clever in it: create the table,
compare, watch it pass. The point is what the pass is worth.

The chapter's own gloss is the sharpest statement of it: "That is not a weak
assertion. It is an assertion that *could not fail*." A weak assertion catches
some defects. This one catches none, for any build, forever.

### Why the directory has a phase 3 at all

*Reasoning.* A reader can be told that an always-passing check is worthless and
will nod. What makes it land is that **the always-passing check and a broken
check produce the same output**, so the green tick in phase 2 cannot be read as
evidence of anything - not even that the comparison code works.

Phase 3 therefore runs the identical comparison against a difference that is
known to exist, and the two outcomes are both informative:

| phase 3 | what phase 2's pass turned out to mean |
|---|---|
| fails | the comparison works; phase 2 still told us nothing |
| passes | the comparison is broken; phase 2 told us nothing about that either |

That is the whole argument in a table. A test whose pass is identical in a
healthy system and a broken one is not reporting on the system.

### The fix is a refusal, not a better comparison

> Every digest comparison now **refuses to run** below a required row count.

Phase 4 puts the floor in front of the same comparison and runs it on the same
empty tables. Nothing about the comparison changed; what changed is what gets
recorded:

| on empty tables | recorded as | true? |
|---|---|---|
| pass | evidence | no |
| skip | a gap | yes |

*Reasoning.* The generalisable form is worth separating from digests entirely,
because it applies to any check with a data precondition: **a check whose input
cannot produce a failure should skip, not pass.** The chapter's first question -
"what would it take for this to fail?" - is how you find them; the floor is how
you stop one from being counted once you have.

And the counting is the damage. The chapter's title holds 231 passing tests
beside nine defects, and a pass that could not fail is in that 231. It does not
merely fail to help; it inflates the number that gets quoted as assurance.

### The question, turned on the script

*Reasoning, and the reason phase 5 exists.* A directory about counted no-ops
that contained one would be self-refuting, so phase 5 asks the chapter's
question about this script. Three honest answers, all of which are ways the run
could show nothing while appearing to work:

1. **A local `md5` is not the product's comparison.** Phase 3's fail would prove
   that `md5` detects a changed row - true, uninteresting, and not a fact about
   the thing the 231 tests were counting.
2. **An unreplicated seed makes phase 3 fail for the wrong reason.** This is the
   chapter's other trap - "never verify a seed on one node and assert on
   another" - so every comparison prints both row counts.
3. **An out-of-band update that replicates leaves no difference to find**, and
   that reads exactly like a broken comparison.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=digest_demo FLOOR=1
export DIGEST_SQL="select md5(string_agg(t::text, ',' order by t::text)) from %s t"
./no-op.sh
# then drop the table
```

## What to look for

**Phase 2 passing.** It will. That is the defect.

**Phase 3's verdict, and the row counts beside it.** A fail with matching row
counts is the good outcome. A fail with *differing* row counts is trap 2, not a
result.

**Phase 4's skip.** The line that distinguishes a gap from a pass.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It does not test the product's comparison unless `DIGEST_SQL` points at it.**
With the fallback it tests `md5`. The book names no callable surface for the
frame comparison, so this cannot be closed from the text.

**It does not reproduce the day.** The cost of this defect was that it passed
unnoticed across a whole day of migration runs, and the thing that made that
possible - nobody looking closely at a green tick - is not reproducible in a
script. Phase 2 reproduces the mechanism in seconds.

**It says nothing about the other three harness defects.** The poisoned prepared
transaction is `ex/p1/24-stuck-prepared/`; the stale container image and the
strict-shell substitution are build and script defects with no lab shape at all,
and the chapter's remedy for the first - search the deployed executable for a
string from the change - is one command that belongs in a build loop rather than
in this tree.

**It cannot find the counted no-ops in an existing suite.** That is the real
work the chapter's first question is for, and it is a reading exercise over
somebody's test code, not a run.

## Source

Chapter 1.25, *Nine defects, 231 passing tests, and what that ratio means* -
§Four defects in the harness built to find defects; §The two questions; §Three
rules this left behind. Chapter 1.23, *Divergence, and how a copy is repaired*,
for the frame comparison this would ideally call and for `0 repaired` as the
other shape of a zero that reads as health -
`ex/p1/23-corrupt-and-heal/` makes the same argument about an assertion that
must be positive. `ex/p1/24-skip-complete/` phase 4 is the third instance, a
legitimate zero-row apply. The evidence tags for every claim the chapter makes
are in `p1/25_status.md`.
