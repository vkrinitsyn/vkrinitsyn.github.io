# 27-pull-then-update - an API whose return value has three meanings cannot be tested on its return value

**Class: Illustrative** - the feature does not exist. The chapter's status is
"analysis and architecture, **no code**", with four phases planned and their test
criteria written, and this is one of those criteria. **It was not run**, there is
nothing to run it against, and **no output is shown in this directory**.
Reasoning below is marked as reasoning wherever it is not something the chapter
states outright.
**Requires:** the unbuilt feature, plus `NODES`, `TBL`, `VIEW`, `FOREIGN` and
`SHADOW` - the last so the copies' contents can be read, which is the
discriminator the whole directory turns on. `LIMIT` is the cluster's pull limit
and the script will not guess it, for the reason phase 3 gives.

**Chapter:** 1.27, *Infinite DML: writing rows this node does not hold*
**Supports:** §The pattern's "insert for update" - the whole section: the
condition format, the shard-column rule, the no-SQL-text property, the four
decisions, and the upsert that is not one statement; §Staleness, windows, and a
drop that waits, for phase 7.

## What it tests

### The finding, which needs no feature to be true

> The call returns **how many rows it pulled, or how many were already here, or
> zero**.

Three states, one integer:

| return | meaning |
|---|---|
| `n` | pulled `n` just now |
| `n` | `n` were already here and were deliberately not re-pulled |
| `0` | the owner has no such rows |

*Reasoning.* For the application that is fine - it only needs to know whether to
take the update path or the insert path. **For a test it is fatal.** The natural
test is "pull, assert it returned 2, done", and that passes on a build where the
pull is a complete no-op, as long as something else put the rows there.

So every phase pairs the return value with a discriminator the caller does not
normally look at: the number of copy tables, the rows visible through the view,
or a second identical call whose return value is itself the assertion.

A fourth state has no return value at all and must never be read as zero: the
call **refused**. Phase 4 is entirely about one of those.

### Phase 2's three wrong answers are three different defects

Rows already here are not re-pulled, and the chapter's reason is the interesting
part - "because a stale copy is caught at the update rather than at the pull". So
this is not an optimisation; it is a deliberate refusal to re-fetch on the
grounds that the freshness check lives elsewhere. *Reasoning:*

| wrong answer | cost |
|---|---|
| re-pulls them | harmless-looking; it moves the freshness check to the pull, where the chapter says it does not belong. Detectable only at the owner, or by timing |
| returns zero | the application takes the insert path, which fails as a duplicate at the owner. A wrong answer, recoverable |
| returns `n`, copies nothing | the update finds nothing. A wrong answer, **not** recoverable - the application was told it had the row |

### Phase 3's second assertion is the one that matters

> A pull over the cluster's limit **fails whole, inserting nothing** - and the
> reason is the good one: a partial copy would read as the whole set to every
> later call.

*Reasoning.* Assertion 1 is that the call fails. Assertion 2 is that **the copy
contains nothing afterwards**, and therefore that a later, smaller pull for a
subset of the same keys reports those rows as *not* already here.

Assertion 2 is the chapter's reason made testable, and the failure mode is the
one this part of the book keeps returning to: a partial copy does not announce
itself as broken, it announces itself as **success**, on the next call, by saying
"already here" about rows that are half missing. Chapter 25's counted no-op in a
new costume.

### Phase 4: the missing guard's symptom is a correct-looking empty result

> Under repeatable read or serializable the call is **refused inside a
> transaction block**, because the transaction's snapshot is older than the
> copies the server just committed.

*Reasoning, and this is the sharpest of the three findings.* The refusal is a
feature, and its absence is **not an error**:

1. the pull "succeeds" and returns `n`
2. the copies are committed, outside the caller's snapshot
3. the update that follows sees nothing and affects **zero rows**
4. no error is raised anywhere
5. the application concludes the row does not exist

So the test's assertion cannot be "no error occurred". It must be "the call was
refused", or - on a build without the refusal - "the update affected zero rows
while the owner holds the row", which is the symptom the refusal prevents.

The third case is the one a test forgets: repeatable read **on its own** must
still work, and the next transaction must see the rows.

### Phase 5's forgotten assertion is that the retry's pull returns non-zero

> an insert that loses a race fails as a duplicate from the owner, with the
> retry taking the update path.

The retry loop is part of the specification rather than a client's defensive
habit. *Reasoning:* a test will check that one session wins and the other gets a
duplicate, and stop there - but **if the loser's retry pulls and gets zero, the
loop spins forever**, insert-failing and pull-finding-nothing. A single pass
shows a duplicate error and looks correct.

The error must also come *from the owner* rather than from a local constraint,
and the two are distinguishable: locally there is no row, so no unique index on a
copy would be violated by inserting a key that is not there.

### Phase 6's date-style experiment is clean and its failure never errors

> the values bound as parameters and cast **at the owner** in its own session - so
> an ISO date reads the same under any date style.

*Reasoning.* Set `DateStyle` to a day-first style at the caller, pull with a date
that is ambiguous under it - the fifth of March against the third of May - and
compare against the same pull under ISO. Identical is the pass. **Different is a
defect that never raises an error**: it silently pulls the wrong day's rows, and
the update that follows modifies them.

The phase also covers the catalogue check, a value containing SQL text - where
the assertion is that it *matches nothing*, not that it errors - and the two
shard-column rules: a pull with no shard column must be refused, and so must one
that uses a range operator on it rather than equality or membership.

### Phase 7 has no assertion that a copy is current, on purpose

> this node is not an owner and receives no later changes of these rows, so a
> copy can be stale for reads while it lives. Writes are always checked at the
> owner.

What is testable is the refresh: after the owner's compare-and-set refuses a
stale write, **an immediate retry must succeed without a second pull**.
*Reasoning:* a test that stops at the refusal cannot distinguish this design from
one that simply fails - which would leave the client retrying forever against the
same stale copy.

## How to run it

```sh
export NODES="host-a host-b host-c" TBL=orders FOREIGN=7
export VIEW=... SHADOW=... LIMIT=1000
./pull.sh
```

Phase 0 reports the feature's absence, which is the expected outcome today.

## What to look for

**The copy-table count beside every return value.** The integer alone is
ambiguous by specification.

**After phase 3's failure, whether a smaller pull says "already here".** That is
the assertion, not the failure.

**In phase 4, an update that affects zero rows with no error.** The missing guard.

**In phase 5, the loser's retry pull returning non-zero.**

**In phase 6, identical row sets under two date styles.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot run at all.** The feature does not exist, and the chapter says so
claim by claim.

**The condition format in the script is a guess.** The chapter describes the
specification - a column, an operator, values and their type - and says the format
belongs to the server rather than the extension so it can gain operators without
a new extension version. **No schema is printed.** Every call in this script must
be rewritten against the real format before any result means anything.

**It cannot see whether the pull reached the owner.** Phase 2's "re-pulls them"
failure is detectable only at the owner or by timing, and the chapter names no
surface for either.

**Nothing is measured, and nothing here measures.** The chapter is explicit: not
the forwarded write, not the pull, not the drop, not the one-off serialization
failure. Every phase is a correctness criterion.

**The share lock is not tested.** "The copies are held for the caller's
transaction with a share lock, so nothing can drop them while it runs" needs a
drop racing a transaction, which is `ex/p1/27-one-view-change/`'s territory.

**A shard-key move is out of scope by design** - "refused outright in the first
version" - so no phase attempts one.

## Source

Chapter 1.27, *Infinite DML: writing rows this node does not hold* - §The
pattern's "insert for update"; §Staleness, windows, and a drop that waits;
§Where the argument fails. Chapter 1.16 for the compare-and-set refusal code
phase 7 depends on. Chapter 1.25 for the counted no-op that phase 3's partial
copy would become. `ex/p1/27-refusal/` is the first phase's criteria;
`ex/p1/27-one-name/` is the view's; `ex/p1/27-one-view-change/` is the
concurrency design and the drop. The evidence tags for every claim the chapter
makes are in `p1/27_status.md`.
