---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "06"
order: 106
title: "Transactions are not about money"
permalink: /cap/1/06-transactions-are-not-about-money/
---

# 6. Transactions are not about money

> "We are not a bank" is the sentence that ends an argument about transactions,
> and it is a category error. A transaction buys three things - one atomic
> decision across several rows, isolation from a concurrent writer, and a
> durable point of no return - and none of the three has a currency in it. The
> bank is not the demanding case. The bank is the case everyone understands.

## The sentence that ends the conversation

It arrives at a predictable point. Someone has asked why a write path needs a
transaction, or why two tables are being updated inside one, or why the
consistency setting on a table is not the cheapest available. The answer comes
back: *we are not a bank.*

The sentence works because it sounds like a statement about requirements and is
actually a statement about permission. It says: the thing you are worried about
belongs to a regulated industry, we are not in that industry, therefore the
worry does not apply to us. Nobody has to say what would go wrong instead,
because the frame has already moved the burden - the person asking for the
transaction is now the one who has to justify an expense, rather than the
person removing it being the one who has to justify a risk.

What makes it a category error is the implied claim that *money* is the thing
transactions protect. It is not. Money is one invariant among many, and it is
the one with the best support staff. A bank has reconciliation, a ledger whose
whole purpose is to be auditable, a department whose job is finding the
discrepancy, a regulator insisting the department exists, and - crucially - a
well-understood repair: a reversing entry. A product that oversells a seat, or
grants a permission that should not exist, or sends the same notification four
times, has none of that. It has an inbox.

So the sentence is true and useless. You are not a bank. That is why your
invariants are *less* protected than a bank's, not more.

## What a transaction actually buys

Three things, and it is worth separating them because systems routinely need
one and are given none:

**One atomic decision across several rows.** Either every row moves or none
does. Not "both writes are attempted"; not "the second write is retried by a
worker". The decision is a single event from the point of view of everyone
else, and there is no instant at which an observer can see half of it.

**Isolation from a concurrent writer.** While the decision is being made,
another decision touching the same rows either waits or is refused. Without
this, two correct-looking decisions can each read a state, each decide
correctly against what they read, and together produce a state neither of them
would have permitted.

**A durable point of no return.** There is an instant before which the decision
can be abandoned and after which it cannot, that instant is recorded somewhere
that survives the machine losing power, and everyone who needs to know agrees
where it fell.

Now the same three without any money:

| | Atomicity | Isolation | Point of no return |
|---|---|---|---|
| **A user signs up** | the account row, the profile, the default settings, the audit entry and the welcome job are one decision or none | two sign-ups racing on the same e-mail address must not both succeed | the account exists, or it does not; "half signed up" is a support ticket with no owner |
| **A permission is granted** | the grant, the membership it depends on, and the audit trail | a concurrent revoke must not interleave with the grant | after this instant, the user can see the data; the instant has to be a fact, not an estimate |
| **An order advances** | the state change, the inventory decrement, the outbound event | two warehouse workers must not both pick the last unit | once the customer is told it shipped, it shipped |
| **A device fleet is reconfigured** | the new config version and the rollout record | an operator's edit must not interleave with a rollback | the device either runs version 8 or it does not |
| **A document is published** | the version row, the index entry, the slug reservation | two editors publishing at once must not both own the slug | published is visible to the world, and unpublishing is a different event, not an undo |

Not one of those is a bank, and not one of them is improved by being told it is
not a bank. Each has an invariant that is either enforced at the moment of the
write or discovered later by a human.

*Example: `ex/p1/06-signup/`.*

<figure>
<img src="/cap/img/p1-06-three-purchases.svg" alt="atomicity, isolation and the point of no return as three separable guarantees">
<figcaption><b>Figure 1.06.1.</b>
Atomicity, isolation and the point of no return as three separable guarantees,
with the non-money example that needs each one.
</figcaption>
</figure>

## The bank is the easy case

Stated plainly, because the inversion is the point of the chapter.

A transfer between two accounts is the canonical transaction example for a
reason: it is the *simplest possible* instance of the pattern. Two rows. One
invariant, and an invariant expressible in arithmetic: the sum does not change.
Both rows inside the same boundary in most designs, or at worst two boundaries
with a well-known protocol between them. A known, bounded amount. An
industry-standard repair in the reversing entry. A body of law describing who
pays when it goes wrong.

Compare it with the sign-up in the table above. Five rows in four tables, one of
which is a queue. An invariant that is not arithmetic but structural - *an
account has exactly one profile* - and therefore not checkable by summing
anything. A side effect that leaves the database entirely, in the welcome
e-mail, and cannot be rolled back once sent. No reversing entry, because
"un-sending" is not a thing. No reconciliation department. No regulator. The
discrepancy is found when the user writes in to say they cannot log in, which
is weeks of a support engineer's time and one churned customer per occurrence.

The bank's transaction is better understood, better tooled, better funded and
better repaired than yours. That is the whole content of "we are not a bank":
you have fewer defences, not fewer invariants.

<figure>
<img src="/cap/img/p1-06-bank-is-easy.svg" alt="the transfer against the sign-up">
<figcaption><b>Figure 1.06.2.</b>
The transfer against the sign-up: rows touched, invariants, side effects
outside the database, and the available repair, drawn as four opposed bars.
</figcaption>
</figure>

## The invariant has no currency

A useful exercise, and one worth doing against a real schema: list the
invariants the business actually depends on, and notice how few involve an
amount.

| Invariant | What breaks when it fails | Who notices |
|---|---|---|
| one e-mail address, one account | two accounts, divergent state, a password reset that reaches the wrong one | the user, eventually, badly |
| a booking does not overlap another for the same resource | two people in one room, one meeting displaced | both of them, at the same moment |
| a permission requires a membership | access to data the organisation believes is private | nobody, until an audit or a breach |
| exactly one active version of a config | half a fleet on each version, an incident with no clear cause | whoever is on call |
| a slug belongs to one document | a URL that resolves to the wrong thing, and an index entry nobody can repair | a reader, or a search engine |
| stock does not go negative | an order confirmed that cannot be fulfilled | the customer, after paying |
| an invoice number is used once | two invoices with the same number, an accounting problem that *is* money, arriving through a column that is not | the finance team, at close |

The last row is the quiet one. Most of the non-money invariants, left
unenforced, eventually produce a money problem anyway - through refunds,
compensation, support cost, churn, or a regulatory finding. Claim 5 is exactly
this: solve the business's nature, or it comes back as a business problem. The
difference is that when it comes back it arrives as an unbudgeted cost in
another team's quarter, which is precisely why it is so easy to remove the
transaction in this one.

*Example: `ex/p1/06-invariants/`.*

## The point of no return is a mechanism, not an assumption

This is where the chapter can stop arguing and point at evidence, and the
evidence is the best kind: public, in a system whose authors published it, and
about a workload with no money in it.

This cluster is tested with [Jepsen](https://jepsen.io), which exists to break
consistency on purpose - synthetic partitions, process kills, process pauses,
packet faults - and to check the resulting history against a formal model. The
published record is **51 findings, every one fixed and retested, none
critical**: 24 severe, 21 warnings, 6 low. The severe class is defined by
damage to one row or one node - copies of a row that differ, a committed write
lost or invisible, a row left locked.

Four of those severe findings are the same story told four ways, and the story
is the point of no return coming apart:

| # | What happened | Consequence |
|---|---|---|
| 20 | a member stopped right after its PREPARE, with the transaction prepared and the record of its fate not yet moved; the rollback that arrived later was recorded but not applied | the prepared transaction held its rows indefinitely |
| 22 | a member stopped repeatedly just after PREPARE returned, leaving the transaction prepared with no record of its subterm; the decided write was applied over the prepared one's locks | the later write waited on those locks indefinitely |
| 25 | the decision reached a member whose process no longer listed the transaction as prepared, so the rollback was remembered rather than performed | the prepared transaction kept its row locked |
| 26 | the origin was killed between sending PREPARE and sending COMMIT; on restart, the step that closes a subterm marked a member's record committed while the transaction itself was never committed | the write was invisible on that member, its rows locked, and every later decision passed it by as already settled |

Read the fixes and they are all the same correction: **the decision must be
reconciled with the transaction's actual state, by name, against the database -
not with a process's memory of it, and not with a record that was written
separately.** Transactions prepared when the daemon starts are now looked up
once and finished by the decision; a decision finishes a prepared transaction
by its name whenever the database is holding it, listed in the process or not;
the step that closes a subterm now leaves a prepared record to its outcome
rather than deciding it.

Two things follow, and they are why this section is in this chapter rather than
in chapter 24.

First, **a durable point of no return is a thing that has to be built, and it
is hard to build.** Four severe findings in one mechanism, in a system
deliberately attacked, is not an indictment - it is a measurement of how much
machinery stands behind a word that application code uses casually. Anyone
proposing to move that decision into application logic is proposing to rebuild
this, with less testing.

Second, **not one of those findings involved money.** The Jepsen workloads here
are `append`, a list append, and `rw`, a read-write register - the most
abstract data in computing. The invariants that broke were "this row has one
value" and "this write either happened or did not". Every one of those
failures would have hit a sign-up, a permission grant or a config rollout
exactly as hard as a transfer, and the sign-up would have had no
reconciliation process to find it.

*Example: `ex/p1/06-prepared/`.*

<figure>
<img src="/cap/img/p1-06-prepared-drift.svg" alt="the point of no return coming apart">
<figcaption><b>Figure 1.06.3.</b>
The point of no return coming apart: the transaction's own prepared state on
one axis, the record of its fate on the other, and the four quadrants the
findings landed in.
</figcaption>
</figure>

## Isolation is the part people think they can skip

Of the three purchases, isolation is the one most often given away without
noticing, because its absence does not look like an error. It looks like a
correct result that is wrong.

The shape is read-modify-write. Read a value, decide something against what you
read, write the consequence. Two of those running at once produce the lost
update: each read the same state, each decided correctly against it, and the
second write erased the first one's decision without anything failing anywhere.
No exception, no log line, no alert - because from each transaction's own
perspective nothing went wrong.

This is the same mechanism chapter 03 treats from the observer's side, with
Alice, Bob and one counter, and it is worth being precise about what fixes it.
Not a timestamp: chapter 03 spends a section on why clocks are the wrong
arbiter. Not a retry: a retry of a decision made against stale state makes the
same wrong decision again. What fixes it is that the second writer's premise is
*checked at the moment of the write* - a constraint it violates, a row it has
to wait for, or a version it has to match - and is refused if the premise no
longer holds. That is a database mechanism, and it is the one thing an
application-side implementation cannot fake, because the application cannot
make two of its own processes take turns without a shared arbiter.

*Example: `ex/p1/06-lost-update/`.*

<figure>
<img src="/cap/img/p1-06-lost-update.svg" alt="two timelines reading the same value and writing against it">
<figcaption><b>Figure 1.06.4.</b>
Two timelines reading the same value and writing against it, with the moment
the first decision is erased marked and no error anywhere on either line.
</figcaption>
</figure>

## What the application cannot replace

Suppose the transaction is removed and the work is done in application code
instead. The list of what then has to be built is not short, and it is the same
list every time:

- A **record of intent** written before the first side effect, so a crash is
  recoverable - which is a write-ahead log.
- A **recovery process** that finds intents without outcomes and resolves them
  - which is a transaction manager.
- **Idempotency keys** on every step, so recovery can re-run safely - which is
  a weaker form of the point of no return, located in the caller.
- A **reconciler** that compares the parts and repairs drift - which is the
  thing a bank calls reconciliation, now staffed by nobody.
- An **alerting path** for drift the reconciler cannot resolve - which is a
  human in a loop that used to be a constraint.

That is five mechanisms to replace one keyword, each of them now specific to
this product, maintained by a team whose job is something else, and tested
nowhere near as adversarially as the mechanism it replaced. This is claims 7
and 8 in a single example: do not hardcode the algorithm into the application,
and do not compromise the database to avoid doing so. The alternative to a
transaction is not "no transaction" - it is a worse transaction manager with a
smaller test suite.

## Three things that are genuinely not transactions

An honest chapter has to say where the argument does not reach, because the
over-general version of it is how systems end up paying for guarantees nothing
needs.

**Aggregation for analytics.** A daily roll-up read by a dashboard has no
cross-row invariant and no decision to make atomic. It can be recomputed, it
has no point of no return, and it is explicitly the case chapter 04 routes
away from the user-facing path. Running it in a transaction buys nothing and
holds a boundary open for an hour.

**Best-effort ingest.** Telemetry where losing a reading is acceptable by
design, and where the consumer is a statistical aggregate rather than a
decision. If no single row is an input to a write, the three purchases above
are not needed.

**An idempotent cache fill.** Computing a value and storing it, where
recomputing yields the same answer and a duplicate write is harmless. The
invariant is maintained by the function, not by the database.

The test that separates these from everything else is the one chapter 08 states
as a rule: a transaction is needed exactly when a read becomes an input to a
write, or when a constraint has to hold across more than one row. All three
cases above fail that test, which is why they are genuinely cheap - and it is
the same test, applied honestly, that shows a sign-up is not.

*Example: `ex/p1/06-no-reversing-entry/`.*

## Where the argument fails

Two places, stated so that a reader can check whether they are in one.

**A single-row write with no cross-row invariant.** Updating one row's column,
where nothing else has to be true at the same instant, needs atomicity only at
the row level - and that is a property of the storage engine, not a transaction
anyone has to reason about. A great many writes are this, and chapter 02's
measurements say so: the bulk of a normal workload is cheap for exactly this
reason. The argument in this chapter is about the minority that is not, and
inflating it to cover everything is how the expensive settings end up on every
table.

**An append-only log with no reader that decides.** Events written, never
updated, consumed by something that tolerates duplicates and gaps. There is no
decision and no premise to invalidate. This is the one case where "we are not a
bank" is approximately a correct argument, and it is worth noticing how narrow
it is: it requires that nothing downstream turns the log into a decision, which
in practice stops being true the first time someone builds a feature on it.

## What follows

Chapter 07 takes the next step: having established what a transaction buys,
it argues that the schema's constraints - uniqueness, foreign keys, checks,
exclusion - are the business rules themselves in executable form, and that
moving them into the application removes the enforcement while keeping the
rule. Chapter 08 states the rule for where eventual consistency stops being
fine, which is the test referenced above. Chapter 09 prices the failures: what
the business actually sees when the invariant leaves the database.

On the mechanism side, chapter 16 is where the three purchases become
configuration fields, chapter 24 is where two-phase commit earns or fails to
earn its price, and chapter 25 is the chapter about those 51 findings and the
231 unit tests that had caught none of them.

## Examples

All five are **illustrative** and all five run on a plain PostgreSQL - the
last one needs `max_prepared_transactions` raised, which is zero by default.
`ex/README.md` defines the classes.

- `ex/p1/06-signup/` - the five-row sign-up as one transaction and as five
  statements, with the same failure injected between the third and the fourth.
  The atomic run leaves nothing; the piecewise run leaves three rows, an account
  whose e-mail is now taken and no welcome job to make it usable. A last query
  asks which of the two states an application can recover from without a human.
- `ex/p1/06-lost-update/` - the same read-modify-write schedule at four
  settings: `READ COMMITTED` loses an update with no error, `REPEATABLE READ`
  and `SERIALIZABLE` refuse with `40001`, and an explicit row lock makes the
  second session wait - and then still needs its own check, because the lock
  fixes the lost update and not the broken invariant.
- `ex/p1/06-invariants/` - the seven invariants above as the constraints that
  enforce them, each followed by the statement that tries to break it, so the
  refusal and its error code are the output: `23505`, `23P01`, `23503`, `23514`.
  Six of the seven contain no amount at all.
- `ex/p1/06-no-reversing-entry/` - one order and three ways of telling the
  world, with one rollback applied to all three: a transactional notification
  that goes with it, an outbox row that goes with it, and a mail already sent -
  modelled by a second session, because what makes it external is precisely that
  our transaction cannot roll it back.
- `ex/p1/06-prepared/` - a transaction prepared, its session disconnected, then
  inspected from elsewhere: the record in `pg_prepared_xacts`, a lock whose
  `pid` is null, a writer blocked by nothing it can name, and the resolution by
  name. The shape the four Jepsen findings all turn on, with no network
  involved.

## Sources

- `yt-cluster-lite/tests/jepsen/findings.md` and `findings.html` - the published
  record: 51 findings by severity, each in its session, with the fix named.
  Findings 20, 22, 25 and 26 are this chapter's evidence. Jepsen material is
  cited here deliberately: it is public, the defects are fixed, and the project
  published them itself.
- `yt-cluster-lite/tests/jepsen/README.md` - the harness: workloads `append` and
  `rw`, the fault schedules, and the checker's isolation verdict.
- Jepsen, *jepsen.io* - the tool and its method.
- PostgreSQL documentation, *Transaction Isolation* and *Explicit Locking* -
  for the three purchases as the standard account states them, and for the
  lost-update shape.
- `cap.md` §3 - the project's own summary of per-table synchronisation rules.
  Cited for the framing only: its illustrative SQL is not the shipped
  configuration surface, which is `yt_config` and the fields chapter 16 and
  chapter 17 use.

<!-- nav -->
*[&larr; 1.05 Partition: the boundary the business already drew](05-partition-the-boundary-the-business-already-drew.md) &middot; [up: Part 1](00-part.md) &middot; [1.07 The schema is not a suggestion &rarr;](07-the-schema-is-not-a-suggestion.md)*
<!-- /nav -->
