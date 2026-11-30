# 24-stuck-prepared - the severe case reproduces on one stock PostgreSQL, in four statements

**Class: Illustrative** - `stuck.sh` needs PostgreSQL. **It was not run for
this book**, because the authoring machine has no local PostgreSQL. Its run
instructions are intact, so running it is a matter of having a server rather
than of writing anything new. **No output is shown in this directory**, and
the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** one PostgreSQL with `max_prepared_transactions` above zero. No
cluster, no extension, no second node - which is the point. `CEILING_CMD` is
optional and phase 5 is skipped without it, because the setting needs a
restart. It **creates a prepared transaction and holds it** through phases 2
to 5; phase 6 finishes it.

**Chapter:** 1.24, *Two-phase commit, and when it earns its price*
**Supports:** §A lock with nobody holding it - the whole section: the
self-deadlocking catch-up, the bounded wait, the party session that yields,
the watchdog that does not answer, and `max_prepared_transactions` as a
ceiling rather than a tuning knob; §It is PostgreSQL's own two-phase commit;
§The family of defects: the record and the database disagreed.

## What it tests

### The cheapest example in the chapter, and that is the finding

*Reasoning.* Everything in phases 1 to 4 is plain PostgreSQL - `PREPARE
TRANSACTION`, `pg_prepared_xacts`, `COMMIT PREPARED` - because the chapter is
explicit that there is nothing proprietary underneath: "It is PostgreSQL's own
two-phase commit." So the state the chapter calls **severe** is reachable in
four statements on a stock server with no cluster involved.

That is worth stating as a result rather than as a convenience. Five of the
suite's twenty-four severe findings are this one shape, and the shape is not a
distributed-systems exotic - it is a documented PostgreSQL feature behaving as
documented. What the cluster adds is not the hazard but the *frequency*: every
cross-boundary write creates one of these on purpose, briefly.

### Rows locked by a transaction no session owns

> every one of its failures ends with **rows locked by a transaction no
> session owns**, and the damage spreads outward from there.

Phase 1 makes that literal, and phase 1's output is the directory's centre:
there is no pid to kill, no session to cancel, and `pg_terminate_backend` has
nothing to aim at. The only handle is the gid.

### Why it hides, which the chapter does not spell out

*Reasoning.* Phase 2 is here because the symptom is unusually narrow:

| | with a prepared transaction holding row 1 |
|---|---|
| reading any row | **normal** - MVCC serves the pre-update version |
| writing other rows | **normal** |
| writing row 1 | blocks forever |

So a node in this state passes a health check, serves reads, and accepts
almost every write. On a cluster it is one row on one node. That narrowness is
what lets the chapter's first failure happen at all - a catch-up blocked on a
lock whose release depended on that same catch-up continuing, "a deadlock
between a mechanism and itself", with nothing in the surface saying why,
because a wait is not an error.

### The bounded wait, and the generalisable part

The fix is not to avoid the lock - it cannot be - but to bound the wait: twice
the statement timeout, then fail, roll back, and leave a gap the next catch-up
closes.

*Reasoning.* The distinction is worth drawing out because failing on purpose
looks like giving up from inside the code:

| | unbounded | bounded |
|---|---|---|
| the catch-up | waits for a decision it was itself carrying | fails and rolls back |
| the node | stays behind forever | makes progress on everything else |
| the surface says | nothing - it is a wait, not an error | a failure, with a gap recorded |

The chapter notes this is the same shape as chapter 22's refusal to wait
forever for a settled state, and that pairing is the transferable rule: **a
mechanism that waits on its own output needs a bound, not a better wait.**
Phase 4 therefore runs nothing and says so - observing the real bound needs a
cluster, a catch-up in flight, and a prepared transaction whose decision that
catch-up carries.

### The setting that stops being tuning

> On a node where that ceiling is too low, the failure is not slowness; it is
> a refused prepare in the middle of a commit.

*Reasoning.* That is a category change an operator would not expect.
`max_prepared_transactions` reads like capacity tuning; here it is a
correctness boundary, and because the apply pool is sized from it the two
cannot be tuned apart. Phase 5 would show the refusal arriving on a write that
had already been accepted and had already worked - which is the worst moment
to receive it.

## How to run it

```sh
export HOST=localhost TBL=cap_stuck TIMEOUT=5000
./stuck.sh
# CEILING_CMD="..." also runs phase 5 (needs a restart)
# then drop the table
```

## What to look for

**Phase 1's lock listing with no owning session.** Everything else follows
from it.

**Phase 2 being boring.** Reads normal, other writes normal. The narrowness is
the hazard.

**Phase 3 failing on the timeout** rather than returning.

**Phase 6's write succeeding immediately** once the transaction is finished by
name - the lock was never contended, only orphaned.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It does not reproduce any of the five defects.** It reproduces the *state*
they all end in. Each defect is a different route to it - a member stopped
right after its prepare with its record not yet moved, a rollback that was
only recorded, a status call that never answered - and each needs a kill at a
particular instant inside the protocol. Those are the Jepsen suite's, and the
chapter cites it rather than this directory.

**The self-deadlocking catch-up is described and not run.** It is the most
interesting failure in the section and the furthest out of reach here: it
needs the cluster's catch-up to be the thing blocked, on a decision that same
catch-up carries. Phase 3 stands in for it with a `statement_timeout`, which
demonstrates the lock and not the deadlock.

**The watchdog is not exercised at all.** "A watchdog that does not answer is
worse than no watchdog, because the system waits for it" is the section's
sharpest line and needs a status call that hangs, which means breaking it on
purpose in a build.

**Phase 5 needs a restart and is skipped by default.** A setting that requires
restarting someone's database is not something a script should do because it
was run.

**And the party session behaviours are untested**: that a party session
blocking a local writer yields, and that one whose origin has already decided
is ended. Both need a real party, so both need a cluster.

## Source

Chapter 1.24, *Two-phase commit, and when it earns its price* - §A lock with
nobody holding it; §The family of defects: the record and the database
disagreed; §It is PostgreSQL's own two-phase commit. Chapter 1.22 for the
refusal to wait forever for a settled state, which is the same bound in a
different place. Chapter 1.11 for `max_prepared_transactions` and what a node
needs set before it can join. `ex/p1/24-skip-complete/` checks for leaked
prepared transactions as part of its result, and this directory is what one
costs. The evidence tags for every claim the chapter makes are in
`p1/24_status.md`.
