# 29-job-as-a-row - one kill tests all three properties, and every gentler test passes on a design that keeps its locks in memory

**Class: Illustrative** - `job-row.sh` needs a cluster. **It was not run for this
book**, because the authoring machine has no cluster and no container runtime.
Its run instructions are intact. **No output is shown in this directory**, and
the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** `NODES`, `JOB_LIST_SQL` and `JOB_NEW_SQL`. The book describes this
protocol at length across chapters 22 and 29 and **prints no relation, no call
and no column list**, so all three come from outside. `KILL_CMD` gates phase 4 -
**and phase 4 is the directory**; a run without it should be recorded as having
tested the surface and not the design.

**Chapter:** 1.29, *Operating it with SQL, and proving it*
**Supports:** §Jobs are rows, and that is the whole operator protocol - the
status shape, leader-only approval, locks derived from rows, the three
properties, and the installation cost.

## What it tests

### The finding: one experiment tests all three properties

Take the mechanism the chapter states in passing - "locks derived from the active
rows rather than held in memory" - and **kill the leader while a job holds a
lock**, then ask a new leader for a conflicting job:

| the new leader | means |
|---|---|
| **refuses** it | the lock was derived from rows. All three properties hold at once: the row replicated, it survived the restart, and the new leader **read** it rather than being told |
| **accepts** it | the lock was in the old leader's memory and died with it. Two operations now run on one table, and the first one's status row still says running |

*Reasoning, and it is why the directory is built around a kill.* Every gentler
test - insert a job, read it back, watch the status change - **passes on an
implementation that keeps its locks in memory**, because nothing ever takes the
memory away. One kill and one insert make the answer unambiguous.

### The question this directory would most like answered

Phase 4's second half is easier to forget and may matter more: **does the original
job resume, fail, or sit at `running` forever?**

*Reasoning.* A job sitting at `running` with nobody running it is the worst of the
three, because **the lock it derives is still in force** - so the operator has a
table that can never be operated on again, and the lock-derived-from-rows design
is exactly what makes that possible. A design where the lock outlives the worker
needs a way to declare the worker dead, and the book does not say there is one.

### "Visible rather than reported" is a per-node assertion

*Reasoning.* An approval that is announced and one that is readable are
indistinguishable from the requesting session, which sees a status either way. The
difference is whether a node that was **not involved** can read the same row - so
phase 3 enumerates every node and compares the queue's digest, the same per-node
discipline `ex/p1/26-dictionary-down/` needed for its own reason.

### "The row is the record" fails if the row is overwritten

> It is **auditable** without a separate audit mechanism: the row is the record,
> and the history table... is a trigger away.

*Reasoning.* That holds only if the row's **shape** carries the history. A row
moved `requested → approved → running → done` by `UPDATE` ends as a row saying
"done", and who requested it, who approved it and when are gone - unless they are
separate columns, or unless the history trigger exists.

So auditability is not implied by the row's existence. Four things a terminal row
must still carry, and the second is the point:

- who requested it, and when
- **who approved it, and when** - approval is leader-only and the leader may have
  changed since
- what it did: the target, and what actually happened to it
- how it ended: done, failed or cancelled, distinguishably

And the chapter's own argument is that it **can** be auditable - "a trigger away"
- not that it **is**. The script asks which one the cluster in front of it has.

### `flipped` is the status worth noticing

*Reasoning.* The chapter names seven statuses, and `flipped` sits between running
and done because chapter 22's move has a point where **the rule changes and the
data has not finished moving**. A surface with six statuses has collapsed that
distinction - and it is the distinction cancellation depends on, which makes it
phase 6's precondition rather than a detail.

### Phase 6's second assertion is a decoy test

> cancellable up to the **point of no return**

| | required |
|---|---|
| before it | the cancel is accepted **and actually stops it**. `ex/p1/22-cancel-before-flip/`'s finding carries here: **a cancel restores the rule, not the cluster** - rows already moved stay moved |
| after it | the cancel is **refused**, and says so |

*Reasoning.* An accepted cancel that does nothing is chapter 25's **decoy** class
verbatim: a mechanism that appears to exist, is used in good faith, and does
nothing. So the phase's instruction is to read the status *before* cancelling, not
after - because the status at that moment is the only thing that says which
assertion applies.

### Phase 7: the cost is stated, and jobs inherit it exactly

> a control plane stored in the thing it controls has a chicken-and-egg problem at
> installation time... **a cluster that cannot elect a leader must still be
> installable.**

*Reasoning.* Approval is leader-only, so with no leader there is no way to approve
a job - **including, presumably, a job that would fix whatever is stopping the
election.** The chapter does not say whether any operation is exempt, and that is
the one thing an operator would want to know on the day.

The relationship between directories is the same on both sides:
`ex/p1/25-half-install/` phase 6 is the only phase there that tests the design
rather than the bug, and phase 4 is this one's.

## How to run it

```sh
export NODES="host-a host-b host-c" TARGET=jobdemo
export JOB_LIST_SQL="..." JOB_NEW_SQL="..." JOB_CANCEL_SQL="..."
export KILL_CMD="..." START_CMD="..." HIST_SQL="..."
./job-row.sh
```

**Phase 2 starts a real operation and phase 4 kills the leader while it runs.**
Expect to finish or cancel a job by hand, and do not point this at a cluster
anybody needs.

## What to look for

**Phase 4's refusal.** Everything else in the directory is the surface.

**Phase 4's original job, thirty seconds later.** Stuck at `running` is the
finding.

**Phase 3's digests, identical across nodes.**

**Whether the surface has seven statuses or six.**

**In phase 5, whether the approver is still named on a terminal row.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**The book names no job relation, no call and no columns.** Chapter 22 describes
the lifecycle and chapter 29 generalises it; neither prints a surface. Every
phase here depends on `JOB_LIST_SQL` and `JOB_NEW_SQL` being right, and a wrong
`JOB_LIST_SQL` makes phase 3's digest comparison compare nothing.

**Without `KILL_CMD` the directory tests the surface and not the design**, in
those words.

**A hard kill and a graceful stop are different experiments**, and the script says
so: a graceful stop may hand the lock over, which is worth testing separately and
is not what phase 4 asks.

**It cannot tell the point of no return from outside.** Phase 6 cancels and reads,
and whether the result was the before case or the after case is inferred from the
status at the time - which the script can print but cannot guarantee it caught.

**It does not test the operations themselves.** Zone creation, a move, a split, a
combine, a reconciliation round and a schema migration are each a row and each has
its own correctness; chapter 22's directories - `ex/p1/22-cancel-before-flip/`,
`ex/p1/22-split-and-combine/`, `ex/p1/22-purge-keeps-last-copy/` - are where those
live. This one tests the protocol they share.

**It cannot test the installation case at all.** Phase 7 is prose, and the
testable half is `ex/p1/25-half-install/` phase 6.

**Approval being leader-only is checked by behaviour, not by reading a role.** The
probe writes module `C`, which is leader-only; it must not use `Z` or `G`, which
chapter 29 records as **not** leader-restricted.

## Source

Chapter 1.29, *Operating it with SQL, and proving it* - §Jobs are rows, and that
is the whole operator protocol; §One table, a letter per kind of row, for the
leader-only modules the probe depends on; §Why configuration is a table, reason 3,
for the history table. Chapter 1.22, *Changing the shape under load*, for the
lifecycle, the approval rule and the locks - and for `flipped`. Chapter 1.25 for
the registration deadlock phase 7 is about and for the **decoy** class phase 6
guards against. `ex/p1/22-cancel-before-flip/` is phase 6's own directory;
`ex/p1/25-half-install/` is phase 7's. The evidence tags for every claim the
chapter makes are in `p1/29_status.md`.
