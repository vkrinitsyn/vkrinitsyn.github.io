# 07-override - a deliberate, audited override

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `btree_gist` available, and one session. No
cluster.

**Chapter:** 1.07, *The schema is not a suggestion*
**Supports:** the chapter's second honest limit - "A constraint with no
documented override path produces a worse outcome than the rule it enforces:
someone disables it in production and forgets to re-enable it. The answer is a
deliberate, audited override, not a weaker rule."

## What it shows

Three files, in order, because the second corrects a wrong conclusion the first
invites and the third handles the case neither can.

**`swap.sql` - the override that is legitimate.** Alice and Bob were onboarded
with each other's addresses. There is no order in which two `UPDATE`s can swap
them without the table briefly holding two accounts on one address, so both
orders are tried first and both fail with `23505`. Then the same correction
runs inside one transaction with `SET CONSTRAINTS account_one_email DEFERRED`,
an audit row written **first** in the same transaction, and the constraint
re-checked at commit. The end state is legal; only the step between was not.

**`limits.sql` - two things deferral does not do.** It cannot commit an illegal
end state: a deliberate duplicate inserted under deferral sits there happily
until `COMMIT`, which fails with `23505` and takes the whole transaction. And
it is not available on every kind - `CHECK` and `NOT NULL` accept no
`DEFERRABLE` clause at all, so `SET CONSTRAINTS stock_qty_not_negative
DEFERRED` is itself an error.

**`narrow-the-rule.sql` - when the data cannot be made legal.** Two rows share
an address, both carry invoices, neither can be deleted, and
`ALTER TABLE ... ADD CONSTRAINT UNIQUE` is refused because PostgreSQL will not
declare something false. The answer is to state the exception as part of the
rule. The obvious form - a partial unique index `WHERE NOT legacy` - is
declared, is shown refusing a real duplicate, and is then shown **letting a new
account take a legacy address**, because "unique among rows that are not
legacy" is not the business rule. The second form puts every row back inside
the rule: a `dup_seq` column, `UNIQUE (email, dup_seq)`, and a check that only
a flagged legacy row may hold a sequence above zero.

## How to run it

Each file is independent and each expects a fresh `setup.sql`:

```sh
psql -f setup.sql -f swap.sql
psql -f setup.sql -f limits.sql
psql -f setup.sql -f narrow-the-rule.sql
```

`setup.sql` drops and recreates everything it uses. The files that expect errors
turn `ON_ERROR_STOP` off around the statements that must fail, and say which
error each one is.

## What to look for

- **`SET CONSTRAINTS` is scoped to the transaction.** That is the property that
  makes it an override and not a hazard: it cannot be left switched off, because
  there is nothing to switch back. Compare `ALTER TABLE ... DROP CONSTRAINT`,
  which is exactly the thing the chapter warns about.
- **Deferral moves *when*, never *whether*.** `limits.sql` is the whole point of
  this directory. Anyone who reads `swap.sql` alone is one step from believing
  the rule can be bypassed; it cannot, and the failing `COMMIT` is the proof.
- **The audit row is written first, and in the same transaction.** If the
  correction rolls back so does its record, and if the correction commits the
  record cannot fail to. There is no ordering in which the override happens
  unrecorded. The `correction_log` table also enforces the quality of its own
  contents - a reason of at least twenty characters and a ticket matching
  `^[A-Z]+-[0-9]+$` - which is this chapter's argument applied to the audit
  trail.
- **The exemption in form 1 is true and still wrong.** The index was declared
  correctly and enforced exactly what it said. What was wrong was the reading:
  the exception covered *rows* when the rule was about *addresses*. This is the
  one thing in the directory worth remembering, because it is how a narrowed
  rule fails in practice - not by being disabled, but by being narrower than
  anyone noticed.
- **Form 2 leaves nothing outside the rule.** Every row is covered,
  the exception is a recorded fact about the data rather than a hole, the exempt
  set cannot grow because `dup_seq` defaults to zero and anything above zero
  needs the flag, and `recorded_historical_duplicates` is a number someone can
  be asked to reduce. The day it reaches zero the exception drops in one
  statement.
- **`CHECK` has no session-level override and that is the better outcome.** The
  rules with no escape hatch are the cheap ones to re-state correctly, and the
  cost of getting them wrong is a migration with a review rather than a `psql`
  prompt at 2 a.m.

## What it cannot show

- No output is included, because this was not run.
- It says nothing about overriding a rule in a **cluster**, which is the harder
  problem: a deferred constraint is checked at commit, and in a cluster the
  commit is the thing being negotiated. Chapter 24's two-phase commit is where
  that lands, and chapter 16's per-table levels decide whose commit it is.
- The schema tool the chapter describes - declarations in YAML, applied in
  order, each file once, with a plan step and a snapshot - is the mechanism that
  would carry `narrow-the-rule.sql` into production as a reviewed change. This
  example is the SQL it would apply, not the tool.

## Source

`DEFERRABLE INITIALLY IMMEDIATE`, `SET CONSTRAINTS`, the restriction of
deferrability to `UNIQUE`, `PRIMARY KEY`, `FOREIGN KEY` and `EXCLUDE`, partial
unique indexes, and the error codes `23505` and `23514` are documented
PostgreSQL. The chapter's second honest limit is its own. The swap, the audit
table, the two forms of the exemption and the hole between them are written for
the book.
