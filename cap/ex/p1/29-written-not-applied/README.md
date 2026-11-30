# 29-written-not-applied - the fourth arrival of one problem, and the first where the fix is a list of what was ignored

**Class: Illustrative** - `inert.sh` needs a cluster. **It was not run for this
book**, because the authoring machine has no cluster and no container runtime.
Its run instructions are intact. **No output is shown in this directory**, and
the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** `NODES` and `INERT_SQL` - the cluster's own list of rows that are
misplaced or will never be loaded. The chapter names that surface and **prints no
call for it**; without it phases 1 and 3 cannot run and phase 2's planting is just
litter. `LINT_CMD`, `DBS_SQL` and `OTHER_DB` each unlock one more check.

**Chapter:** 1.29, *Operating it with SQL, and proving it*
**Supports:** §The tool is a client of the same surfaces - the lint pass and the
inert-row sentence; §One table, a letter per kind of row, for the letters and for
the two that are not leader-restricted; §What gates a release, for the policy
phase 6 pairs this with.

## What it tests

### The finding: one problem, four chapters, four places the fix can live

| | the silent nothing | the fix | where it lives |
|---|---|---|---|
| ch 23 | a comparison that said "no divergence" without looking | **a third verdict** | inside the mechanism |
| ch 25 | a digest comparison of two empty tables | **a row-count floor** that refuses to run | inside the check |
| ch 28 | a planner scanning a node without the table | **an authoritative flag** | published; the caller may ignore it |
| **ch 29** | a configuration row present and inert | **a list of what was ignored** | the system enumerates its own unread input |

*Reasoning.* Read as a progression, **the fourth form is the one most systems
could adopt tomorrow.** It needs no change to the mechanism, no new verdict, no
cooperation from a caller, and no knowledge of what the input was meant to do. It
needs only that the reader keep what it skipped:

> **enumerate what you ignored.**

And it is strictly more informative than the other three. A verdict or a flag says
*this answer is unsure*; a list says **these specific things had no effect**,
which is actionable without further diagnosis.

### Finding 2: a filtered list can only be tested by planting

*Reasoning.* The list exists to catch rows **nobody knew** were inert. A row that
is inert and missing from the list is exactly the defect the list was built to
prevent, and nothing in its output says it is short - the same structure as
`ex/p1/29-effective-value/` phase 4's companion call. There is no way to audit one
from its own output.

So phase 2 plants four kinds, ordered by how much knowledge detecting them needs -
and the ordering is itself the finding:

| | the inert row | detecting it needs |
|---|---|---|
| (a) | an unknown module letter | nothing - a lexical check |
| (b) | a known letter, wrong kind of row for it | each module's schema |
| (c) | **a name no module member has** | the name list - "over a hundred names" |
| (d) | a row in a database nobody loads from | module `U`, joined against the row's database |

**(c) is the one an operator will actually produce**, routinely, because there are
over a hundred names and they are typed. *Reasoning:* a list that catches (a) and
not (c) catches the kind of mistake nobody makes and misses the kind everybody
makes.

And if all four *are* listed, the planting was worth it for a second reason: it
establishes that the list can be trusted when it is **empty**, which is the state
it will be in on a healthy cluster and the state in which it is indistinguishable
from a list that does not work.

### Why (d) is a different kind of mistake

*Reasoning.* (a), (b) and (c) are wrong about the row. (d) is wrong about the
**place**, and detecting it means joining two facts from different modules. It is
also the one most likely to happen for a good reason - an operator connects to the
database they were already in - and chapter 16 explains why being in the right
database is a real recurring requirement: a table's configuration "lives in the
table's own database" because "a PostgreSQL function cannot write across
databases."

### Finding 3: not every surprising row is an inert one

> **Z and G are not leader-restricted.**... It remains an asymmetry an operator
> should know about rather than discover.

*Reasoning, and it is why phase 5 exists.* A zone-map row written on a follower is
**applied and travels**. It is not inert; it is the opposite. **A lint that listed
it would be wrong**, and a lint that stays silent is right and still leaves the
operator surprised.

So the list cannot be the only thing an operator reads, and phase 5 is the one
check in the directory with no list behind it: write module `C` and module `Z` on
the same non-leader, and watch one be refused and the other replicate.

### The pairing the chapter draws for itself

> **a test of a known gap fails until the gap is fixed**, so it blocks the release
> too. Set that beside chapter 25's finding - that a test which cannot fail is
> more dangerous than no test - and you have the pair that makes an estate
> trustworthy: a passing suite must be able to fail, and **a known defect must be
> expressed as a failure rather than as a note.**

*Reasoning.* That is this directory's move applied to a test estate instead of a
configuration table: do not leave the known gap as prose - **make the system say
it.** Phase 6 quotes it because the two halves are the same idea at two scales,
and because this tree is full of notes that would be better as failures.

### Phase 1's comparison is a test of a claim about the tool

> The command-line tool is **not a second control plane**... it writes the same
> rows; it reads the same answers.

*Reasoning.* Running the cluster's list and the tool's lint and comparing is worth
more than either. A row one reports and the other does not is a finding **about
that claim**, not about the row.

## How to run it

```sh
export NODES="host-a host-b host-c"
export INERT_SQL="..." LINT_CMD="..." DBS_SQL="..." OTHER_DB=otherdb
./inert.sh
```

Phase 2 writes four deliberately wrong rows and the script removes them. An
interrupted run leaves rows that are, by construction, inert - harmless, and
exactly the state the list exists to report, so the list should find them.

## What to look for

**Every `NOT LISTED` in phase 3.** Each one is the defect the list exists to
prevent.

**Whether (c) - the typo - is caught.** It is the realistic one.

**In phase 5, the `Z` row present on every node.** Documented, correct, and
nothing will mention it.

**Any disagreement between the cluster's list and the tool's lint.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**The chapter names the surface and prints no call.** `INERT_SQL` comes from
outside, and a wrong one makes every `NOT LISTED` meaningless.

**The four kinds in phase 2 are this directory's taxonomy, not the chapter's.**
The chapter names two - "a row in the wrong module, or in a database nobody loads
configuration from" - and (b) and (c) are inferences about what "wrong module"
covers. A build that lists only the chapter's two is behaving as documented.

**It cannot tell a short list from a correct one on a healthy cluster**, which is
the whole reason for planting, and the planting only covers kinds somebody thought
of.

**Phase 5 needs a non-leader and says so.** If every node accepts a module `C`
write, module `C` is not leader-restricted on that build - a larger finding than
the phase's own, and the script flags it rather than carrying on.

**It does not test the lint's other half.** "A lint pass reports rows that are
**misplaced** or will never be loaded" - misplaced may cover more than the four
kinds here, and the console interface that "asks which scope a cluster knob
belongs to" is the mechanism that prevents them at the point of writing, which is
a by-hand suite by the chapter's own account.

**Several of this chapter's configuration decisions are planned, not built**,
including per-database overrides and discovery modes - so (d) may be testing a
surface that does not yet exist. The status table carries the split claim by
claim.

## Source

Chapter 1.29, *Operating it with SQL, and proving it* - §The tool is a client of
the same surfaces; §One table, a letter per kind of row; §What gates a release,
and one policy worth copying; §Where the argument fails. Chapter 1.16 for
configuration living in the table's own database. Chapters 1.20 and 1.21 for the
`Z` and `G` rules. Chapter 1.25 for the silent-nothing lesson this is the
counterpart of, and for the test-that-cannot-fail half of phase 6's pairing. The
three earlier arrivals are `ex/p1/23-corrupt-and-heal/`,
`ex/p1/25-counted-no-op/` and `ex/p1/28-plan-against-it/`;
`ex/p1/29-effective-value/` phase 4 is the same untestable-filtered-list
structure. The evidence tags for every claim the chapter makes are in
`p1/29_status.md`.
