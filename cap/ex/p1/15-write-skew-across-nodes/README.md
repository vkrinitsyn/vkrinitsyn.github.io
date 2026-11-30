# 15-write-skew-across-nodes - G2-item, and the two cures

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `cure.sql` runs on **any PostgreSQL** with no concurrency and no
cluster. `skew.sh` rounds 1 and 2 need one PostgreSQL; rounds 3 and 4 need a
cluster of two or more nodes and the encoded consistency level from the
operator tool in `CFG_TWO`. Hosts come from `NODES` in the environment.

**Chapter:** 1.15, *The read path, and what "eventual on read" costs*
**Supports:** §What a reader may conclude, and what it may not - the published
Jepsen result that the histories hold snapshot isolation but are **not
serializable**, with cross-node write skew (Elle's **G2-item**) as the standing
anomaly; the one-sentence rule a reader is meant to carry; and the practical
rule that follows it.

## What it shows

The invariant is the oldest one in the isolation literature - *at least one
doctor on call for the night shift* - because the chapter's practical rule is
about exactly its shape: a decision that depends on a row this transaction did
not write.

`skew.sh` runs the same pair of transactions four times, and the **order of
the rounds is the argument**:

| Round | Where | Level | Expected |
|---|---|---|---|
| 1 | one node | `REPEATABLE READ` | both commit, 0 on call - **the anomaly** |
| 2 | one node | `SERIALIZABLE` | one refused with `40001` - SSI closes it |
| 3 | two nodes | `SERIALIZABLE` | both commit, 0 on call - **the finding** |
| 4 | two nodes | the cure | one refused - the constraint decides |

Round 2 is in there deliberately. Without it a reader could leave with the
impression that the cluster is worse than PostgreSQL at something PostgreSQL
also gets wrong by default, and that is not what the finding says. Round 1 is
plain PostgreSQL at the isolation level most applications actually run.
Rounds 1 and 3 produce the **same broken state by different routes**, and the
difference between them is not behaviour - it is that one has a local fix
available and the other does not.

Why the local fix does not reach: PostgreSQL's `SERIALIZABLE` tracks what a
transaction read as `SIREAD` predicate locks **in that backend's lock table**,
and compares them at commit against what has committed since. Those locks
exist on one node. Neither node has any record of what a transaction on the
other one read, so nothing on either node can see the dangerous structure that
spans them. The chapter says shipping read sets is not the goal and is not
planned; the cost is the honest reason, since the read set of one reporting
query can exceed the write set of everything else in the system.

`cure.sql` is the other half, and it needs **no concurrency at all** - which is
itself the point. The rule is not about concurrency; it is about where the
decision is held. A value a transaction read is a fact about the past on one
machine too. Concurrency is only what makes that matter.

- **§0** - the predicate shape has nothing to refuse. Two legal statements,
  no error, 0 on call. The schema was never asked, because nothing asked it.
- **§1** - the first cure: the invariant gathered onto one row, where a
  `CHECK` can see it. The second decrement is refused with `23514`, by the
  database, with no second session anywhere in sight.
- **§2** - the second cure: both rows in one transaction, where the check at
  the end sees that transaction's own writes. Plus the limit that makes it a
  cure only in that shape: put the same check at the end of *two* transactions
  and it passes in both, every time.
- **§3** - the question a reader asks next, answered rather than demonstrated:
  a constraint trigger counting the predicate cures or diverges depending on
  whether it is evaluated **before the origin commits**. That is a property of
  the configured consistency level, not of the trigger.

## How to run it

```sh
# the half that needs nothing
psql -f setup.sql          # no -v two: tables only, not replicated
psql -f cure.sql

# the four rounds
export NODES="host-a host-b"
export PGDATABASE=... PGUSER=...
export CFG_TWO=...         # from the operator tool, never hand-written
./skew.sh                  # GAP=4 ./skew.sh if the rounds do not overlap
```

## What to look for

- **Round 1 and round 3 side by side.** Same final state, 0 on call, by two
  different routes. If a reader takes one thing from this directory, it is
  that pair.
- **The error code in round 2, and its absence in round 3.** `40001` in round
  2 is SSI doing its job. Nothing in round 3 raises anything, and the silence
  is the result.
- **Round 4's error code, whichever of the three it is.** `40409` means the
  conflict was caught as a sequential-consistency conflict on the shared row;
  `23514` means both decrements were applied in order and the `CHECK` refused
  the second; `40001` means local SSI got there first. All three are the cure
  working, which is why the script names three instead of predicting one - the
  mechanism that catches it is less interesting than the fact that something
  does, and that it is not a value either transaction read.
- **In `cure.sql` §2, that the `commit` is never reached.** The `DO` block
  raises, the transaction aborts, and cover is back at 2. The comment says so,
  but seeing `ROLLBACK` where a `COMMIT` was sent is worth one look.
- **`cure.sql` §0 produces no error of any kind.** That is the most
  underwhelming output in this chapter's examples and it is the premise of
  everything else: nothing was violated, because nothing was declared.

## What it cannot show

- **No output is included.** The authoring machine has no cluster, no
  PostgreSQL and no container runtime, so nothing here was run for the book -
  including `cure.sql`, which needs only a PostgreSQL.
- **It is not a Jepsen run.** Round 3 reproduces the *shape* of a published
  Elle finding by hand, on two sessions, once. Elle finds G2-item by checking a
  generated history for cycles across thousands of transactions, which is a
  different instrument and a much stronger one. What this directory adds is
  not evidence - the evidence is published - but the ability to see the
  anomaly happen in two terminals.
- **A clean round 1 means the run proved nothing**, not that the anomaly is
  absent: the two transactions failed to overlap. Raise `GAP`.
- **Round 3 refusing would be a stronger result than the project publishes**,
  and the script says what to do about it: keep both sessions' full output,
  note the code, and suspect the script before suspecting the report - most
  likely the pair overlapped on one row somewhere it did not intend.
- **It cannot show the cure's second form properly.** "Both rows in one
  transaction at a level that makes both their nodes parties to it" has a
  cross-node half that `cure.sql` §2 does not reach; what it shows is the
  single-machine half, that a transaction cannot break the invariant without
  its own last statement seeing that it did.
- **§3 is an enumeration, not an experiment.** Whether an apply-side
  constraint refuses before the origin commits or diverges after it is settled
  by the configured level, and this directory does not settle it. Chapter 09's
  examples are where apply-side refusals are argued and chapter 16 is where
  the levels are.
- It says nothing about *frequency*. How often G2-item bites a real
  application depends on how often two nodes decide the same predicate at
  once, which is an application fact and not a cluster one.

## Source

§What a reader may conclude, and what it may not is the chapter's own,
including the Elle anomaly list, snapshot isolation holding, the histories not
being serializable, G2-item as the standing anomaly, `SIREAD` named as what
would be needed, the statement that it is not planned, the one-sentence rule
and the practical rule that follows. The published Jepsen report is the
project's own and is the evidence; this directory is **derived** from it and
adds none. The doctors-on-call invariant is the standard write-skew example
from the isolation literature. `SIREAD` predicate locks living in the local
lock table, `23514` check violation, `40001` serialization failure, `COMMIT`
in an aborted transaction becoming a rollback, and `pg_trigger.tgconstraint`
are documented PostgreSQL. `40409` as the sequential-consistency conflict is
the cluster's, from chapter 09.
