# 27-one-view-change - three lock measurements the chapter's argument rests on and does not print

**Class: Illustrative** - the product feature does not exist; the chapter's
status is "analysis and architecture, **no code**". **But phases 1 to 5 are about
PostgreSQL, not about the product**, and need one stock server and two sessions.
They were still **not run for this book**, because the authoring machine has no
local PostgreSQL, so **no output is shown in this directory**. Reasoning below is
marked as reasoning wherever it is not something the chapter states outright.
**Requires:** phases 1 to 5, one PostgreSQL and `HOST`. Phases 6 and 7 are
criteria for the unbuilt feature. Phase 5 creates an **event trigger** and drops
it; an interrupted run leaves one logging every DDL statement in the database,
and the script says how to remove it.

**Chapter:** 1.27, *Infinite DML: writing rows this node does not hold*
**Supports:** §Why the obvious design waits on itself - the whole section, which
the chapter calls the part worth the chapter; §Staleness, windows, and a drop
that waits, for phase 7.

## What it tests

### Why it measures instead of asserting

The chapter makes three lock claims:

| operation | the chapter says |
|---|---|
| replacing a view | takes an exclusive lock, so a writer holding the view waits on itself |
| joining an inherited child | takes a lock that **does not conflict** with the view's readers or writers |
| attaching a partition | fails for the same reason as the view swap |

*Reasoning.* **PostgreSQL's lock levels for `ALTER TABLE ... INHERIT` and
`ATTACH PARTITION` have changed across releases**, and the chapter names no
version for these claims. Taking them on trust and asserting them would be citing
a version nobody specified. So phases 1 to 3 each hold a writer's lock in one
session, time a second session's DDL attempt, and report what *this* server does -
with `version()` printed, because the answer depends on it.

That is also the more useful artefact. A reader choosing between a view swap,
inheritance and partitions wants the three numbers from their own server, and
**the chapter's argument rests on them and prints none of them.**

### The second claim is the one to check, not the first

*Reasoning.* Phase 1 blocking is unsurprising and is the premise. Phase 2 **not**
blocking is what makes the settled design work, and it is the claim most likely
to be version-dependent. If a child join blocks on a given server, then on that
server the settled design has the same problem as revisions eleven to thirteen,
and "a copy can appear while statements are running on the view" does not hold.
That is a finding about the version rather than about the design - and it is
exactly why the phase measures.

### What makes phase 1 a design problem rather than an inconvenience

> so a writer that waits for the swap it needs **is waiting on itself**.

*Reasoning.* The measurement in phase 1 uses two sessions, because two sessions
are what a shell script can arrange. In the product's case the session that needs
the swap **is** the writer holding the lock, since the copy table it needs is
created in response to its own statement. Two sessions demonstrate the lock
conflict; they cannot demonstrate the self-wait, which is an ordering that cannot
be rearranged rather than a contention that can be scheduled around.

The chapter's transferable form is the general statement of it:

> **a lock you must take to change a shared object is a lock you must not already
> be holding** - and in PostgreSQL a view is a shared object that every writer on
> it holds.

### Phase 4 records itself as untested, and says why

> the writer's own transaction sees the new table at once, because **the planner
> takes the parent's children from the catalog** rather than from the
> transaction's snapshot

*Reasoning.* That is a genuine exception to snapshot isolation and worth knowing
on its own. It also **cannot be tested with separate `psql` invocations**, because
each one is its own transaction - which is worth saying out loud, since it is the
commonest way a snapshot test in a shell script ends up testing nothing and
reporting a pass. The script prints the correct two-session shape and records the
phase as untested rather than running a version that would answer confidently and
wrongly.

### Phase 5 counts the claim an event trigger can count

> The view therefore changes exactly **once in its life**.

*Reasoning.* A lifetime claim cannot be checked by one run of one test, because a
run starts with a fresh view. What can be checked is that the second, third and
fourth copy creations cause **no** view change - and PostgreSQL has the right
tool, an event trigger on `ddl_command_end`.

Two assertions follow:

| | expected |
|---|---|
| `CREATE VIEW` / `ALTER VIEW` on the shadow view | exactly 1, ever |
| `ALTER TABLE ... INHERIT` | once per copy window |

The event trigger is also the only way to count this **without trusting the
implementation to report on itself** - chapter 25's second rule applied to a claim
about the implementation's own restraint. And it is worth keeping as a standing
check in production: a second view replacement is a regression nothing else would
notice.

### Phase 6: a retry loop hides the entire difference

> a writer that needs a new copy **waits on a per-view mutex** while the server
> creates it, instead of bouncing

*Reasoning, and it is the same shape as `ex/p1/27-refusal/`'s finding.* Bouncing
and waiting both end in a successful statement. The difference is one round trip
and one serialization failure, which is precisely what a retry loop exists to
hide - and the chapter's own earlier revisions *required* clients to retry, so a
suite built in that era retries by default and reports a pass on both designs.

So the assertion is not "the statement succeeded":

> run with retries **disabled**, and the statement must still succeed.

The second assertion catches a regression rather than the original defect:
waiting on a mutex costs the creation time **once**, while bouncing costs a round
trip plus the client's backoff and appears as a **latency outlier rather than an
error**. No figure exists to compare against - the chapter says nothing is
measured - but the shape is checkable: one slow statement per copy creation, and
no failures.

### Phase 7's first experiment has a second half a test would skip

The drop has three properties, each a separate assertion. The one worth drawing
out: holding a copy in an open transaction must stop the drop, **and must not
block anything on the parent or the view**. *Reasoning:* the second half is the
assertion. A drop that blocks the view has taken the wrong lock, and it would
only ever show up under concurrency.

The bounded wait is chapter 24's rule in a different place - a mechanism that
waits needs a bound, not a better wait. And the blast-radius check is the only one
of its kind in the directory: "the local objects live in their own schema, **so
the cleanup can never drop anything outside it**" is worth testing with a decoy
table rather than by reading the code.

The steady state is the cheapest standing check in the design: at most two copies
per view, the current one and its predecessor. **Three or more means a drop is
failing silently**, and the count is the only thing that would say so.

## How to run it

```powershell
$env:HOST="localhost"; $env:HOLD="10"; ./view-lock.sh
```

Phases 1 to 5 run on that alone. Phases 6 and 7 need the feature.

## What to look for

**The three-row table from phases 1 to 3**, with the server version. That is the
deliverable.

**Phase 2 not blocking.** If it blocks, the design does not hold on that version.

**Phase 5's `CREATE VIEW` / `ALTER VIEW` count.** One, ever.

**In a real phase 6, success with retries disabled.**

**In a real phase 7, that a held copy does not block the view.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot demonstrate the self-wait**, only the lock conflict that causes it, as
above.

**Phase 4 is untested by design**, for the reason it gives.

**Phases 6 and 7 cannot run.** The mutex, the drop loop and the rebuild path are
all unbuilt, and the chapter says so claim by claim.

**It cannot reproduce the retry storm.** "Writers had to bounce with a
serialization failure every time a copy table was created" is a property of
revisions eleven to thirteen, which do not exist as code either.

**The inheritance measurement is about `ALTER TABLE ... INHERIT`, not about
whatever the feature will actually call.** If the implementation creates the child
with `CREATE TABLE ... INHERITS (...)` instead, the lock behaviour may differ and
phase 2 would have measured the wrong statement.

**Nothing here is a performance measurement.** The chapter is explicit that
nothing in it is measured, including the one-off serialization failure, and phases
1 to 3 time a *block*, not a cost.

## Source

Chapter 1.27, *Infinite DML: writing rows this node does not hold* - §Why the
obvious design waits on itself; §Staleness, windows, and a drop that waits;
§Thirteen revisions of not doing it, for the three designs that failed on a lock;
§Where the argument fails. Chapter 1.24 for the bounded wait phase 7 restates -
`ex/p1/24-stuck-prepared/` is that rule's own directory. Chapter 1.25 for demand
proof, not reports, which is why phase 5 uses an event trigger.
`ex/p1/27-refusal/` is the same "it worked eventually is not the assertion"
finding in a different place. The evidence tags for every claim the chapter makes
are in `p1/27_status.md`.
