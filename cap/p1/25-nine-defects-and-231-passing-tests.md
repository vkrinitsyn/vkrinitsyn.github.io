---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "25"
order: 125
title: "Nine defects and 231 passing tests"
permalink: /cap/1/25-nine-defects-and-231-passing-tests/
---

# 25. Nine defects and 231 passing tests

> Nine defects, found by running a six-node cluster. Two hundred and thirty-one
> unit tests, all of which passed throughout, and not one of which found any of
> them. This is not a story about a bad test suite. It is a story about *where*
> the defects of a software-defined topology live - parameter binding, start-up
> ordering, transaction scope and log levels, which is to say the seams between
> components, which is exactly where a test that stubs its dependencies cannot
> look.

## The estate, so the numbers mean something

A six-node laboratory, three zones and two tiers, on PostgreSQL 18, as of
September 2026: **100 live checks** across 11 scenarios, plus a migration suite
run against a live database; **231 unit tests**, 173 in the server and 58 in the
operator tool; and **nine defects**, every one found by running the thing.

Those three numbers belong in one sentence because the comparison is the
chapter's whole argument, and because the ratio is not an accusation. The unit
tests are what make it safe to change a lease, a policy function or a checksum
fold. They are structurally unable to see a rule that holds on one code path and
not another, a parameter whose type the driver infers from a cast, a trigger that
rolls back with the configuration row that was supposed to describe it, or a
result logged below the level production runs at.

## The nine, by what they looked like from outside

Read the middle column first. Every one of these was somebody's morning, and
none of them said what was wrong.

| Defect | Presented as | Root cause | Class |
|---|---|---|---|
| Commit threshold against scope | every scoped write aborts, citing a twenty-digit node requirement | the threshold counted against the cluster while the party was filtered by scope, and an unsigned subtraction went below zero | correctness |
| The repair's key lookup | `0 rounds, 0 rows checked` - which reads as nothing to do | a parameter's type inferred from a cast, so every call failed to serialize | never ran |
| The repair's write | `3 divergent, 0 repaired, 1 blocked` | the same trap one layer down | never ran |
| Reference collapse | ownership flips onto a node holding zero rows | one optional value encoding three distinct facts | data loss |
| The backfill's peer race | the move stalls, with no log line at all | the monitor ticks before the peer list is populated, then returns early and silently | silent |
| The copy fires replication | `copy apply: db error` after exactly one row | the apply's insert re-enters the cluster write path, so the conflict is on the peer | hard stop |
| Registration rollback | `yt_complete: not connected`, naming no table | trigger creation and the configuration write share a transaction, and a refusal on a non-leader rolls back both | half-install |
| Idleness read as lag | 6,613 demotions, every peer marked spare, all writes refused | the absence of recent writes is indistinguishable from falling behind | outage |
| A dead suppression flag | nothing at all - it silently did nothing | a session setting whose dotted name PostgreSQL accepts without anything being defined | decoy |

Six of the nine have already been met in this book: the threshold against scope
is chapter 19's denominator, the two repair defects are chapter 23's, and the
reference collapse, the peer race and the copy firing replication are the three
bugs chapter 22 had to clear before a row could move. The twenty-digit
requirement in the first row is worth one sentence of its own, because it is the
most honest error message in the table: an unsigned count that goes below zero
does not report a negative number, it reports an enormous one, and an enormous
number in an error message is a subtraction that should have been checked.

Two classes in the last column are the ones to steal. **Never ran** is a defect
whose symptom is a zero. **Decoy** is a mechanism that appears to exist, is
switched on in good faith, and does nothing - here, a session variable in a
namespace the database accepts without validating, so every write that relied on
it for suppression was unprotected while the configuration said otherwise.

<figure>
<img src="/cap/img/p1-25-nine-defects.svg" alt="the nine by class, with the chapter that owns each mechanism">
<figcaption><b>Figure 1.25.1.</b>
The nine by class, with the chapter that owns each mechanism.
</figcaption>
</figure>

## The one worth a full page: a control plane stored in the thing it controls

Registering a table for replication does two things: it creates a trigger, which
is local data definition, and it writes a configuration row. Once the
configuration table is **itself** registered - the normal end state - that second
write *is* a cluster write, and on a node that is not the leader it is refused.

The refusal aborts the statement, and the rollback takes the trigger creation
with it. The node ends up with **neither**, while the leader's copy of the
configuration says the table is registered. Every later write on that node fails
with a message that names neither the table nor the reason. And which nodes were
affected depended on **which node won the last election**.

Measured on a fresh six-node cluster, the bootstrap registration of the
configuration table itself succeeded on five nodes and failed on one - leaving
that one as the only node *without* a configuration trigger, and therefore the
only node on which the *next* registration could succeed. One node in six could
originate a write. The other five were silently inert.

The fix suppresses the trigger for the configuration write and puts that write in
its own subtransaction, so it can never roll back the data definition. It also
makes registration purely node-local, and that is the correct semantics rather
than a convenient shortcut: creating a trigger is local data definition and never
replicates, so letting only the configuration row travel produced the worst of
both worlds - peers holding a configuration row for a table with no trigger,
half-registered and silently so.

The sentence the project left behind is the one to keep: **a cluster that cannot
elect a leader must still be installable.** Chapter 20 recorded that the zone and
shard configuration modules are not leader-restricted; this is the other side of
that coin, and the reason the asymmetry is deliberate rather than an oversight.

*Example: `ex/p1/25-half-install/`.*

<figure>
<img src="/cap/img/p1-25-registration-deadlock.svg" alt="trigger creation and the configuration write in one transaction, the refusal, and what each node is left holding">
<figcaption><b>Figure 1.25.2.</b>
Trigger creation and the configuration write in one transaction, the refusal,
and what each node is left holding.
</figcaption>
</figure>

## Four defects in the harness built to find defects

The harness had the same disease as the system: **a signal that was absent,
mis-scoped, or actively lying.** Each of these cost a full diagnostic cycle.

**A digest comparison of two empty tables passes.** The checksum of nothing
equals the checksum of nothing, so the migration test printed that both sides
agreed exactly - for an entire day, while both held zero rows. That is not a weak
assertion. It is an assertion that *could not fail*. Every digest comparison now
refuses to run below a required row count.

**A killed run poisons the next one through a prepared transaction.** Clearing
the cluster's own write-ahead state is not a full reset: a cluster write that
dies between prepare and commit leaves a prepared transaction behind, those
survive a database restart *by design*, and they hold their table locks
indefinitely. The next run's opening drop blocks, and the run produces no output
whatsoever - which reads as a slow cluster rather than a wedged one. Chapter 24's
family of defects, met again in the one place nobody thinks to look for it.

**Restarting a container does not pick up a rebuilt image.** Several rounds of
"the fix didn't work" were the old binary. It was settled by searching the
deployed executable for a string from the change and finding none. That check is
one command, and it belongs in the loop rather than in the postmortem.

**A strict shell and a non-matching search in a command substitution.** The
script dies mid-run with no summary line, so a test that *found nothing* looks
identical to a test that *never finished*. Harmless inside an argument list,
fatal in a substitution - and it is how the migration test lost its final two
checks on the very run that first went green.

*Example: `ex/p1/25-counted-no-op/`.*

## Two traps where a true failure named a false cause

**Seed with single-row transactions.** A multi-row transaction replicates
intermittently in this estate, and the seed is *setup*, never the thing under
test - so a flaky seed produces a failure in whatever the test actually measures.

**Never verify a seed on one node and assert on another.** The alert check
verified eleven rows on one node, then asserted against a different one holding
none, and reported an expected value against an empty result - which reads as
"the out-of-band update failed" when the truth was "the seed never arrived".

The pattern held to the end. In the final round, two failures were *correct about
the cluster and imprecise about what they measured*: one raced a flip that
legitimately lands seventy seconds after the data, and the other counted every
unresolved alert on a shared sink, so an incidental health warning was reported
as a defect in the reconciliation alert - which is chapter 23's shared-sink limit
showing up as a test result. The product behaved correctly in both.

The figure the project records, and the reason this section exists: **roughly
half the failures in the whole effort were assertions, not defects.**

*Example: `ex/p1/25-unsigned-underflow/`.*

## The two questions

Both are worth more than any coverage figure.

**Before trusting a passing test: what would it take for this to fail?** If the
answer is "nothing, given the current data", it is not a test. It is a counted
no-op - and a counted no-op is more dangerous than no test at all, because it is
counted.

**Before trusting a failing test: is it measuring the thing it names?** Half the
time here, it was not.

## Observability as a fix, not a nicety

Three times the correct response to a defect was not to change the logic but to
make the system able to say what it was doing. The backfill's result, the
comparison's verdict and the refusal to start a requested move were all logged
*below* the level production nodes run at. A move stuck for three minutes
produced a configuration row, a hundred lines of activity, and **not one word
about the blockage**.

The general form, which is a rule rather than an anecdote: a once-per-operation
result that a human or a test needs to read must be logged at the level the system
actually runs at, and state transitions should log **on change** - so a long
healthy operation stays quiet while a stuck one says what it is waiting for,
once.

*Example: `ex/p1/25-log-on-change/`.*

## What the live estate actually proves

Eleven scenarios, a hundred checks, each one named by what it proves rather than
by what it exercises:

| Scenario | What it proves | Checks |
|---|---|---|
| setup | registration succeeds on every node, leader or not | 14 |
| flat | an unrouted table still replicates to all six - the regression gate | 6 |
| zones | a minority-zone write is accepted, lands in the zone, reaches nobody else | 7 |
| tiers | the no-up rule keeps a lower-tier table out of the top tier | 6 |
| sharding | each row lands only in its owner's zone | 18 |
| write origin | a zone may hold a table and still be refused as a write origin | 5 |
| reshape | a table moves zones losing no row and duplicating none, with the bulk copy moving the pre-existing rows | 9 |
| reconciliation | an out-of-band corruption is detected and repaired from the majority | 6 |
| alerting | an unrepairable split vote is blocked and filed as critical | 13 |
| quiescent healing | a table nobody writes to still heals, on the age trigger alone | 4 |
| partitions | partition predicates, executed, tile the table exactly once | 12 |
| migration | schema migration end to end against live PostgreSQL 18, with the primary key surviving an incremental migration | live |

And the scope, stated by the project itself rather than extracted from it:
**every scenario is a happy path.** No node killed mid-write, no partition, no
leader loss under load, all writes serial. Hardening against that class is a
separate programme - it is the Jepsen estate chapters 23 and 24 draw on - and the
two sets of numbers come from different machines, different workloads and
different years. They may be read side by side. They may not be added.

One item stays open: a move that once refused to flip, survived a three-minute
wait, and has not recurred across repeated runs since. The instrumentation added
afterwards means a recurrence will name its own cause, which is the useful state
for something that happens rarely and cannot be summoned on demand.

<figure>
<img src="/cap/img/p1-25-estates.svg" alt="the live estate beside the fault estate, with what each proves and the line that must not be crossed">
<figcaption><b>Figure 1.25.3.</b>
The live estate beside the fault estate, with what each proves and the line
that must not be crossed.
</figcaption>
</figure>

## Three rules this left behind

Every one of the nine was a failure to observe one of these, and none of them is
specific to this codebase.

**Enforce at every leak point, not at the entry point.** Four of the nine were a
rule that held on one path and not another. A scoped system has more paths than
an unscoped one, and they do not announce themselves - which is why chapters 19,
20 and 21 all have a section called *three enforcement points* rather than one.

**Demand proof, not reports.** "Replication succeeded" is a hypothesis about two
byte sequences. The frame comparison of chapter 23 exists because the migration
gate needed something stronger than a position - and the same machinery turned
out to be what a query planner wanted from the partition surface. Verification
paid for itself twice.

**Log at the level you actually run at.** A subsystem that cannot explain why it
is waiting will eventually wait forever in production, and you will hear about it
from a customer rather than from a dashboard.

## Where the argument fails

**This is an argument about seams, not against unit tests.** Nothing here
measures what the 231 tests *prevented*, which is unmeasurable and real. The
honest claim is narrow: the nine defects of a mutable topology lived where a
stubbed dependency cannot reach, and a suite of that shape will keep not finding
them however large it grows.

**The attribution is a judgement.** "None of the nine was found by a unit test"
is a statement about how each defect was actually discovered, made after each one
was understood. It is not the output of a tool.

**The counts are a snapshot and not a coverage measure.** 173 plus 58 as recorded
on one day in September 2026; a test count says nothing about what the tests
assert, which is the entire point of the two questions above.

**One machine, one lab.** Six containers on one host, one PostgreSQL major
version, serial writes. The defects it found were real; the absence of others is
not evidence.

**The estates do not combine.** The hundred checks here are happy-path; the
fault-injection findings elsewhere in this part come from a different estate.
Any sentence that adds the two totals is wrong, including one written in good
faith by a later reader of this book.

**One stall is unexplained.** It has not recurred, which is not the same as being
fixed, and this book carries it as open rather than closed.

## What follows

Chapter 26 turns to the claim this part has been circling since chapter 15: that
growth beyond one cluster's ceiling is hierarchical rather than flat -
subclusters, nesting, cross-cluster links, and the sense in which *limitless* is
a claim that can be argued rather than a slogan.

## Examples

- `ex/p1/25-counted-no-op/` - a digest comparison of two empty tables, before
  and after the row-count floor.
- `ex/p1/25-half-install/` - the registration rollback reproduced, with the
  resulting message that names nothing, and the node-local fix.
- `ex/p1/25-unsigned-underflow/` - the twenty-digit requirement, from the
  subtraction that produced it.
- `ex/p1/25-log-on-change/` - a stuck operation that says what it waits for,
  beside the same operation logging below the running level.

## Sources

- *Where Rows Live*, Part 06 - the nine defects as a table of presentation, root
  cause and class, and the registration deadlock expanded with its measured
  bootstrap and its fix.
- *Where Rows Live*, Part 10 - the four harness defects, the two seeding traps,
  the two final imprecise failures, the two questions, observability as a
  first-class fix, and the three rules.
- *Where Rows Live*, Part 11 and the published header - the estate, the scenario
  table with its per-scenario check counts, the unit-test split, and the scope
  statement that every scenario is a happy path.
- *Where Rows Live*, Part 05 - the verification machinery whose two defects are
  two of the nine, carried in full by chapter 23.

<!-- nav -->
*[&larr; 1.24 Two-phase commit, and when it earns its price](24-two-phase-commit-and-when-it-earns-its-price.md) &middot; [up: Part 1](00-part.md) &middot; [1.26 Hierarchy: the key to limitless &rarr;](26-hierarchy-the-key-to-limitless.md)*
<!-- /nav -->
