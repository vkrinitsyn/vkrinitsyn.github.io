---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "07"
order: 107
title: "The schema is not a suggestion"
permalink: /cap/1/07-the-schema-is-not-a-suggestion/
---

# 7. The schema is not a suggestion

> A unique index, a foreign key, a check and an exclusion constraint are
> business rules written in a language that executes. Moving them into the
> application does not remove the rule - the business still has it - it removes
> the enforcement and leaves the rule behind, unguarded, in a place where
> nothing can evaluate it at the moment it matters.

## What a constraint is

A constraint is a sentence about the world, written where it can be checked.

*An e-mail address identifies one account.* *A permission belongs to a
membership that exists.* *A quantity is not negative.* *Two bookings of one
room do not overlap.* Each of those is a rule somebody in the business can
state without knowing what a database is, and each has a form the database can
evaluate on every write, forever, without being asked.

That last part is the whole value. The constraint is not a validation; it is a
*property of the data* that the system is unable to violate. A validation is
something a code path performs, and therefore something a different code path
can skip. A constraint is something the storage engine refuses, and there is no
code path around it - not an admin tool, not a migration, not a support
engineer at a `psql` prompt, not next year's second service written by a team
that has not read this one.

The distinction is between a rule that is *checked* and a rule that is *true*.

## The four kinds, and the rule each one is

| Business rule | Constraint | The application version | What the application version misses |
|---|---|---|---|
| one e-mail, one account | `UNIQUE (lower(email))` | `SELECT` for an existing address, then `INSERT` | two requests in the same instant both find nothing and both insert |
| a permission needs a membership | `FOREIGN KEY (membership_id) REFERENCES membership(id)` | check the membership exists before granting | the membership is deleted between the check and the grant |
| a quantity is not negative | `CHECK (qty >= 0)` | validate the input, and validate the decrement | a second decrement, concurrent, each valid alone |
| two bookings do not overlap | `EXCLUDE USING gist (room WITH =, during WITH &&)` | query for overlapping rows, then insert | the overlapping row is inserted by someone else between the query and the insert |
| an invoice number is used once | `UNIQUE (invoice_no)` | a counter in the application, or a UUID | the counter is not transactional, and a UUID is not an invoice number anybody can read aloud |
| exactly one active version | `UNIQUE (fleet_id) WHERE active` | "we always deactivate before activating" | the deactivation and the activation are two statements, and a crash lands between them |

Read the right-hand column as a single sentence and it says the same thing six
times: **the application's version has a window, and the constraint does not.**

The fourth row is worth dwelling on because it is the one people do not know
exists. An exclusion constraint enforces that no two rows satisfy a predicate
*pairwise* - here, same room and overlapping time range. There is no way to
write that check in application code without reading every potentially
conflicting row and preventing anyone else from inserting one while you decide.
Which is to say: there is no way to write it in application code. What you can
write is something that is usually right.

*Example: `ex/p1/07-four-kinds/`.*

## Moving the rule does not remove it

The chapter turns on that asymmetry, and it is why "we moved validation into
the service layer" is never a simplification.

A rule has two parts: the statement, and the guarantee that the statement
holds. Moving enforcement out of the database moves the *guarantee*. The
statement stays exactly where it was - in the business, in the contract, in the
support team's expectations, in the compliance document, in the product
manager's head. Nothing about the business changed. What changed is that the
system is now capable of holding data that violates it.

And the data will. Not because the application code is bad, but because:

- The application is not the only writer. There is a migration, a back-fill, an
  admin screen, a support script, a data-fix someone ran once at 2 a.m., an
  import from the acquired company, and eventually a second service.
- The check and the write are two operations, and two operations have a gap.
- The check reads a state that another transaction is in the middle of
  changing, which is chapter 03's subject from the other side.

So the end state of moving a rule out is not "the rule is enforced elsewhere".
It is "the rule is enforced on the paths somebody remembered, and the data
contains exceptions nobody has counted". The exceptions are discovered later,
by a report that does not balance or a customer who cannot log in, and at that
point the rule has to be re-derived from the data by hand - which is the most
expensive possible moment to learn what the rule was.

## Why the application cannot enforce it, precisely

Three reasons, and they are structural rather than a matter of discipline.

**It does not see every writer.** Enforcement has to sit where every write
passes. In a system of any age that place is the database, and it is the only
such place. An application-layer rule is enforced for traffic through that
application, which is a subset that shrinks over time as the system grows more
entry points.

**It has no serialisation point.** To prevent two concurrent decisions from
both succeeding, something must make them take turns. The database has a lock
manager and a constraint evaluated inside the write. Two application processes
have neither, unless they agree to use a third thing to coordinate - and the
third thing they reach for is usually the database, at which point the question
is why the rule was not expressed there to begin with.

**Its check and its act are separated in time.** This is the decisive one, and
it has a name.

*Example: `ex/p1/07-exclusion/`.*

<figure>
<img src="/cap/img/p1-07-every-writer.svg" alt="the entry points to one table - application, migration, admin tool, support script, second service">
<figcaption><b>Figure 1.07.1.</b>
The entry points to one table - application, migration, admin tool, support
script, second service, `psql` - with the enforcement boundary drawn first at
the application and then at the database, so the difference in coverage is a
picture rather than a claim.
</figcaption>
</figure>

## The window, named

The pattern is check-then-act, and the window between the two is where every
duplicate, every oversell and every double booking lives.

```sql
-- what the application does
SELECT id FROM account WHERE lower(email) = lower($1);   -- nothing found
INSERT INTO account (email, ...) VALUES ($1, ...);       -- so, insert
```

Run that twice concurrently and both `SELECT`s find nothing, because neither
`INSERT` has happened yet. Both proceed. Now there are two accounts for one
address, both created by correct code following a correct rule, and no error was
raised anywhere - the application's log will show two successful sign-ups.

The window cannot be closed by making the check faster, or by retrying, or by
checking again after the insert. It can be closed in exactly two ways: by
making the two statements one atomic decision with the rows locked - which is
the database's lock manager, requested explicitly - or by stating the rule as a
constraint, so the second `INSERT` is refused by the storage engine rather than
permitted by a stale read.

The second way is better for a reason that has nothing to do with performance:
it is *declarative*. The rule is in one place, visible in the schema, true for
every writer, and it does not depend on any code path remembering to take a
lock.

*Example: `ex/p1/07-the-window/`.*

<figure>
<img src="/cap/img/p1-07-the-window.svg" alt="two timelines, both reading 'no such address', both inserting">
<figcaption><b>Figure 1.07.2.</b>
Two timelines, both reading "no such address", both inserting, with the window
between check and act shaded and the constraint drawn as a wall that sits
inside the second write rather than before it.
</figcaption>
</figure>

## Evidence: the constraint said no, and the insert committed anyway

Declaring the constraint is necessary and it is not sufficient, because
something still has to make sure the layer above does not overrule it. This is
not a theoretical worry, and the published record of this system contains
exactly that defect.

Jepsen finding 1, severe, from the first session: **a duplicate insert
committed although every party member refused it.** Every node that held the
key said no - the constraint worked, on every copy - and the write was
committed anyway, because the coordinating layer did not treat an `INSERT`
refusal the way it treated an `UPDATE` refusal, and a transaction whose entire
party had refused was not vetoed.

The fix has three parts, and reading them tells you what enforcement in a
cluster actually requires:

- a member holding the key refuses the insert **as a conflict**, with a status
  the coordinator understands rather than a generic failure;
- the leader checks an `INSERT` the way it checks an `UPDATE`, so a refusal
  counts in the decision;
- a party that lost every member is **vetoed**, so unanimous refusal cannot be
  read as an absence of objection.

The lesson for this chapter is sharper than "bugs happen". A constraint is a
rule plus a path by which its refusal reaches the decision. In a single
PostgreSQL instance that path is short and the storage engine owns both ends.
In a cluster, the refusal has to travel, and the thing it travels to has to be
unable to ignore it. Anyone moving a rule into application code is proposing to
build that path themselves - the same path that took an adversarial test suite
to get right here.

<figure>
<img src="/cap/img/p1-07-refusal-path.svg" alt="finding 1 as a sequence">
<figcaption><b>Figure 1.07.3.</b>
Finding 1 as a sequence: every member refuses, and the refusal either reaches
the decision or does not, with the three parts of the fix marked where each
one acts.
</figcaption>
</figure>

## A diverged row is blocked, not guessed

The other half of taking the schema seriously is what happens to a row whose
copies no longer agree, because a constraint cannot be meaningfully enforced on
a value the cluster does not agree about.

The behaviour, from the published record: a row whose copy differs on one node
**takes no later write**. Under the strictest setting every node is a party
member, and the member whose row is not the one the writer read refuses with
`40001` - the transaction rolls back on every node, whichever node it came
from, and each retry meets the same refusal. Other rows carry on writing
normally; the damage is confined to the row. With repair enabled on the table,
a round compares the copies against a strict majority and overwrites the
outlier from a winner, after which the row converges and accepts writes again.
With no majority available it is blocked for good, reported with `55000`.

That is the schema being treated as something other than a suggestion under
precisely the conditions where a suggestion would be convenient. The system's
options were: pick a value and carry on, or refuse. It refuses, names the row,
and tells an operator - which is claim 12's shape applied to a repair path, and
chapter 23's subject in full.

One finding in the published record is about this behaviour not being good
enough on its own. Finding 29, a warning: with repair turned off, a node
outside the party took every later write of a row it held differently, each a
miss, and nothing stopped or repaired it - so the difference grew. The fix made
divergence put the row under the recovery path **regardless of the table's
repair setting**: the leader blocks it cluster-wide, it is re-checked every
minute, repaired from a majority, and released once the copies agree. Blocking
is now a property of divergence rather than an opt-in.

<figure>
<img src="/cap/img/p1-07-diverged-row.svg" alt="one row, copies disagreeing, the row blocked while its neighbours write on, then the repair round and the release">
<figcaption><b>Figure 1.07.4.</b>
One row, copies disagreeing, the row blocked while its neighbours write on,
then the repair round and the release.
</figcaption>
</figure>

## The isolation level, stated honestly

A chapter arguing that the schema is enforced owes the reader the limit of that
enforcement, and the project states it plainly in its own test record: **a
serializable read over the whole cluster is not the goal.** Reads are
eventually consistent, and write skew between nodes arising from a stale read -
G2-item, in the standard anomaly vocabulary - is what the targeted isolation
level, cursor stability, allows. It is recorded as *by design, not a finding*.

What that means for this chapter, said carefully:

| | Enforced | Not enforced by the isolation level alone |
|---|---|---|
| a constraint on the row being written - unique, check, not-null, exclusion within its scope | yes, by the storage engine on every copy that holds the row, and a refusal that the coordinator cannot ignore | - |
| a foreign key whose parent is on the same node | yes | - |
| an invariant that requires reading *other* rows to validate, where those rows live elsewhere | - | this is the cross-boundary minority of chapter 05, and it is what the per-table consistency fields and chapter 24's two-phase commit are *for* |

So the honest claim is not "every invariant is free". It is: invariants on a row
are enforced by the schema and cost nothing extra; invariants across rows on one
node are enforced by the schema and cost nothing extra; invariants across nodes
are enforced by a setting you choose per table, and chapter 01's headline table
is the price list. Claim 19 is the decision rule, and the reason this chapter can
be confident about the first two rows is the reason chapter 24 has to be careful
about the third.

## The schema as a reviewed artifact

There is a second, quieter argument for keeping rules in the schema, and it is
about people rather than correctness.

A constraint in a schema is a line in a file. If the schema is declared as data
and deployed by a tool, that line has a version, an author, a diff, a review,
and a plan phase that says what applying it would do before it does it. This
project's own schema tool does exactly that: schemas declared as YAML, applied
in order, each file once, recorded in a history table, with a plan step in the
Terraform sense and a snapshot that writes the live database's schema back out
as YAML so the declaration can be compared with reality.

Set that against a rule living in application code. Where is it? In a validator,
and probably also in a form, and in a serializer, and in a background job that
was written later, and in the admin tool, and in a stored procedure somebody
added. There is no single diff that changes the rule, no review that sees all of
it, and no way to ask the running system what the rule currently is. The
business rule has become an emergent property of six files.

The reviewability is why claim 4 is stated as strongly as it is. The schema is
not merely a *better* place to put a rule; it is the only place where the rule
is a single, inspectable, versioned fact.

*Example: `ex/p1/07-what-the-rule-is/`.*

## Where the argument fails

Three honest limits.

**Rules that are not expressible as constraints.** "A refund over a threshold
needs a manager's approval." "A user may not book more than three rooms in a
rolling week." "An order cannot ship before its payment clears, unless the
customer is on net-30 terms." These are workflow and policy rules, often
temporal, often needing data the database does not hold. Some can be expressed
with a trigger and a supporting table; some genuinely belong in a service. The
test is whether the rule is a statement about what the data *is*, or a statement
about what a process *does*. The first is a constraint. The second is not, and
forcing it into one produces a schema nobody can change.

**Rules that must be overridable.** A support engineer legitimately needs to
correct a record that the constraint would refuse - a duplicate created before
the rule existed, a booking that overlaps because a room was split in two. A
constraint with no documented override path produces a worse outcome than the
rule it enforces: someone disables it in production and forgets to re-enable it.
The answer is a deliberate, audited override, not a weaker rule.

**The cost on a hot path.** A unique index is a write amplification and a lock;
an exclusion constraint needs a GiST index and is more expensive again; a
foreign key adds a lookup per write and a lock on the parent. On the overwhelming
majority of tables this is irrelevant - chapter 02's measurements say the write
path is where the bill is, and these costs are small beside a round trip. On the
hottest table in a system it can matter, and the answer is to measure it against
the round-trip model from chapter 01 rather than to remove the rule on
suspicion.

*Example: `ex/p1/07-override/`.*

## What follows

Chapter 08 states the rule this chapter has been circling: eventual consistency
is correct until a read becomes an input to a write, or a constraint has to hold
across more than one machine. Both sides of that line, and which tables sit on
each. Chapter 09 prices the other side - what the business actually sees when
the invariant is not enforced anywhere.

On the mechanism side: chapter 16 turns the three classes above into
configuration, chapter 17 is choosing a level per table, chapter 23 is the
repair path that blocks the row it cannot vouch for, and chapter 24 is the price
of the third row of the isolation table.

## Examples

One is **simulated** - a program with no database in it, run, with its real
output in the directory. The other four are **illustrative**. `ex/README.md`
defines the classes.

- `ex/p1/07-four-kinds/` - the six rules of the table above, written twice:
  as the constraints that enforce them, each under the sentence it encodes, and
  then as the six functions somebody writes instead. Every window in the second
  file is marked in the source, and the file ends by counting them. Two of the
  six rules turn out to be unique *indexes* rather than constraints, which is
  the first hint of what the last example is about.
- `ex/p1/07-the-window/` - **simulated.** Two threads race one sign-up a
  thousand times per cell, at three gaps, under six strategies. Check-then-act
  duplicates in 92 to 100% of rounds - including with no gap at all, because
  the window is not a delay. Rechecking after the insert is the same defect one
  level down and trades the duplicate for **no account at all** in 96% of
  rounds. Retrying reaches the right count using three attempts for every two
  rounds, until one racer in ten dies between its insert and its clean-up, and
  then about one round in a hundred keeps a permanent duplicate. The guarded
  column has nothing to tune.
- `ex/p1/07-exclusion/` - two bookings that overlap each other, raced with
  the interleaving forced, against two tables identical but for the exclusion
  constraint. The second session waits - an exclusion constraint takes a lock -
  and then refuses with `23P01`, not `23505`. A self-join then counts
  overlapping pairs on both tables, and prints the slice of time two guests
  were both promised the room.
- `ex/p1/07-override/` - three files, because the second corrects a wrong
  conclusion the first invites. A swap of two addresses that no ordering of two
  statements can perform, done inside one transaction with the constraint
  deferred and the audit row written first; then the demonstration that
  deferral moves *when* the rule is checked and never *whether*, failing at
  `COMMIT`; then the case where the data cannot be made legal at all, where the
  obvious exemption is shown letting a new account take a legacy address, and
  the form that closes it leaves no row outside the rule.
- `ex/p1/07-what-the-rule-is/` - the question, asked of a database, in one
  result set: every rule in a schema, from the six places a rule can live, with
  its definition and whether it can be overridden. Then the same inventory as a
  function, snapshotted and diffed across a change, so a dropped constraint is
  a row labelled `REMOVED` rather than something discovered by a report that
  does not balance.

## Sources

- PostgreSQL documentation, *Constraints*, *Index Uniqueness Checks* and
  *Concurrency Control* - for what each constraint guarantees and for the
  check-then-act window.
- `yt-cluster-lite/tests/jepsen/findings.md` - finding 1 and its three-part fix;
  finding 29 and the change that made blocking a property of divergence; the
  blocking, repair and reporting behaviour for a row whose copies differ,
  including the SQLSTATEs a caller sees. Also the project's own statement that
  cluster-wide serializable reads are not the goal, recorded there as by design.
- `sge/README.md` - the schema tool: YAML schema declarations applied in order
  and recorded in a history table, the plan phase, and the snapshot that writes
  a live schema back out for comparison. Public: crates.io, GitHub and a
  container image.
- `combined-config.md` - the per-table configuration that the third row of the
  isolation table is settled by.

<!-- nav -->
*[&larr; 1.06 Transactions are not about money](06-transactions-are-not-about-money.md) &middot; [up: Part 1](00-part.md) &middot; [1.08 Where eventual consistency stops being fine &rarr;](08-where-eventual-consistency-stops-being-fine.md)*
<!-- /nav -->
