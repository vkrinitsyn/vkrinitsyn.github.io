# 25-unsigned-underflow - two defects in one message, and fixing the loud one looks like a fix

**Class: Illustrative** - `underflow.sh` needs a cluster with zones. **It was
not run for this book**, because the authoring machine has no cluster and no
container runtime. Its run instructions are intact, so running it is a matter of
having the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** a cluster whose zones are uneven enough that one zone cannot
satisfy a cluster majority; `NODES`, `TBL`, `ZONE` and `CFG_SCOPED` in the
environment, plus `PARTY` or `ZONE_SQL` so the denominator is *stated* rather
than guessed. `CFG_SWEEP` gates phase 6, which is the only phase that reports
which denominator is in use instead of inferring it.

**Chapter:** 1.25, *Nine defects, 231 passing tests, and what that ratio means*
**Supports:** §The nine, by what they looked like from outside - the first row
and the paragraph the chapter gives it; §The two questions - the second one;
§Three rules this left behind - *enforce at every leak point, not at the entry
point*.

## What it tests

### Two defects, one message, and they fail separately

> the threshold counted against the cluster while the party was filtered by
> scope, **and** an unsigned subtraction went below zero

*Reasoning, and it is why this directory has two assertions instead of one.*
That "and" joins two independent defects with two independent fixes and two
independent symptoms:

| | fix it and you get | the write then |
|---|---|---|
| the unfloored subtraction | a sane message: "needs 4, has 2" | **still aborts** |
| chapter 19's denominator | the threshold counted against the scope | **succeeds** |

Phase 4 asserts the message is sane. Phase 5 asserts the write is accepted.
**A run that passes 4 and fails 5 is the trap**: the loud half is fixed, every
scoped write is still refused, and a test that greps for a big number now
reports green.

The chapter's second question is "before trusting a *failing* test, is it
measuring the thing it names?" This is that question pointed the other way, at a
pass - and the pair of them is why the two phases could not be merged.

### The most honest error message of the nine

> an unsigned count that goes below zero does not report a negative number, it
> reports an enormous one, and an enormous number in an error message is a
> subtraction that should have been checked.

Phase 1 derives the digit strings locally - `2^64` minus one, two, three, four -
so the twenty-digit signature phase 4 greps for is computed rather than
hard-coded. *Reasoning:* that matters a little for correctness and a lot for
reuse, because the rule in phase 7 is only worth having if a reader can see
where the number comes from.

And the chapter's framing is worth keeping: of the nine defects, this is the one
that *named its own cause*. Compare the middle column of the chapter's table -
`0 rounds, 0 rows checked`, "the move stalls, with no log line at all", "nothing
at all - it silently did nothing". A number that could not possibly be a node
count is a gift.

### The denominator has to be stated, not guessed

Phase 2 exits if neither `ZONE_SQL` nor `PARTY` is available. *Reasoning:* a
threshold is meaningless without the denominator it counts against, and **the
denominator being the wrong one is the defect**, so a script that inferred it
would be choosing the answer. Having stated it, the phase prints both
candidates:

| counted against | majority of |
|---|---|
| the cluster | all six |
| the scope | the two in the zone |

The gap between those two is the bug, and the arithmetic failure is downstream
of it.

Phase 2 also warns when the chosen zone is large enough to satisfy a cluster
majority on its own, because then the defect's precondition is absent and the
run passes for an unrelated reason - a counted no-op, which is
`ex/p1/25-counted-no-op/`'s whole subject.

### A sweep reports; two writes infer

Phase 6 walks the threshold from 1 to the cluster size and records where
acceptance stops. *Reasoning:* phases 4 and 5 settle whether *one* threshold
works; the boundary says *which denominator is in use*, which is the fact the
defect is about:

| acceptance stops after | the denominator is |
|---|---|
| the party size | the scope - correct |
| the cluster majority | the cluster - chapter 19's bug, still there |
| the cluster size | the whole cluster |
| never | the threshold is not enforced at all - a worse finding |

The chapter's first left-behind rule is why a single threshold is not enough:
"enforce at every leak point, not at the entry point... four of the nine were a
rule that held on one path and not another". A rule can hold at one of chapter
19's three enforcement points and not another, and one threshold may cross only
one of them.

### The rule that outlives the defect

*Reasoning.* The specific bug will not return in this subsystem; the class will,
elsewhere. So phase 7 proposes a check that needs no knowledge of any subsystem:

```sh
grep -nE '[0-9]{18,20}' run.log
```

with three caveats it states rather than hides - identifiers, nanosecond
timestamps and hashes are long digit runs too. And one that is more interesting
than the check: **underflows of narrower unsigned types are not greppable at
all.** `4294967295` and `65535` read like plausible numbers. The u64 case is the
only one kind enough to be obvious, which is exactly why this was the defect
that named itself and the others in the chapter's table did not.

## How to run it

```sh
export NODES="host-a host-b host-c host-d host-e host-f"
export TBL=scoped ZONE=z1 PARTY=2
export CFG_SCOPED=...          # scoped to z1, threshold the scope cannot meet
export ZONE_SQL="..."          # optional: node and zone, as the cluster sees it
./underflow.sh
# CFG_SWEEP="..." also runs phase 6
# then drop the table; the script removes its own configuration row
```

## What to look for

**Phase 5 before phase 4.** Acceptance is the requirement; the message is
cosmetics on a working system and a distraction on a broken one.

**A sane message with a refused write.** The trap, and the single most useful
outcome this directory can produce.

**Where phase 6's acceptance stops**, read against the table above.

**In phase 5, where the row landed** - inside the zone and nowhere else. An
accepted write that replicated everywhere says the scope is not applied, and
then the acceptance says nothing about the threshold.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot see the subtraction.** Whether the count is floored, saturating, or
signed is a fact about source code. The script sees the message, and a build
that catches the underflow and prints "needs many" would read as fixed.

**It needs the encoded rules, and this book prints no field layout.**
`CFG_SCOPED` and `CFG_SWEEP` both come from the operator tool. Chapter 16 shows
configuration as base64 protocol buffers - `CggSAhACGgIQAQ==` - and says what
the fields *mean* without printing where they are.

**Phase 6 without `CFG_SWEEP` settles nothing**, and it is the phase that
reports rather than infers. A run without it has two data points and a
hypothesis.

**It does not cover chapter 19's three enforcement points.** A sweep at one
origin node finds the denominator *that origin* uses. The chapter's first rule
says four of nine defects were a rule holding on one path and not another, so
the honest version of phase 6 runs from several origins, with and without
routing, and that is a harness rather than a shell script.

**It says nothing about the other eight defects.** Six of the nine appear
elsewhere in this part - the two repair defects in chapter 23, the reference
collapse, the peer race and the copy firing replication in chapter 22 - and
their directories are listed below.

## Source

Chapter 1.25, *Nine defects, 231 passing tests, and what that ratio means* -
§The nine, by what they looked like from outside, first row; §The two questions;
§Three rules this left behind. Chapter 1.19, *Virtual dynamic partitioning*, for
the denominator and its three enforcement points - the defect is that chapter's
and this directory only tests its surface. Chapter 1.20 for the zone rule phase
5 checks the landing against. Chapter 1.16 for the encoded configuration row.
`ex/p1/25-counted-no-op/` is the counted no-op that phase 2's warning is about;
`ex/p1/22-disjoint-move/` and `ex/p1/23-corrupt-and-heal/` are four more of the
nine. The evidence tags for every claim the chapter makes are in
`p1/25_status.md`.
