# 09-duplicate-account - the merge nobody wants to write

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL and one session. `find-them.sql` is read-only and
can be pointed at a real schema. No cluster.

**Chapter:** 1.09, *The bill for avoiding it*
**Supports:** §The second account on one address, and the chapter's framing that
this is the chapter about the bill - "the exceptions are discovered later... and
at that point the rule has to be re-derived from the data by hand, which is the
most expensive possible moment to learn what the rule was" (chapter 07).

## What it shows

**`setup.sql`** builds the state a support engineer is actually handed. Not two
rows: two rows with six months of history, split between them because both
halves stayed reachable - one by the sign-up link, one by the password reset.
Five child tables, three invoices on one half and two on the other, two active
subscriptions, two permission sets that differ, two preference rows that
disagree.

Nothing is broken. Every row is valid and every foreign key holds. That is the
problem.

**`merge.sql`** itemises the bill as **seven decisions**, three of which the
data cannot answer:

| # | Decision | Answerable from the data? |
|---|---|---|
| 1 | which id survives | arbitrary - and whichever loses, an external system holds the dead one |
| 2 | which name is right | **no** - only the customer knows |
| 3 | two active subscriptions | **no** - cancelling either is a refund decision; keeping both is double billing |
| 4 | which permissions survive | **no** - union grants admin nobody chose; intersection removes access in use |
| 5 | which preferences survive | arbitrary, except marketing consent, where only the restrictive value is defensible |
| 6 | do the invoices merge | yes, and that is the trap |
| 7 | the unique index you are about to add | yes - and it cannot be added until this is resolved |

Then it runs the part people think the merge *is*: four `UPDATE`s, two of which
turn out to need a decision rather than a repoint, and a `DELETE`. It ends by
printing the surviving account - one record, two active subscriptions, five
invoices across two plans, a guessed name - and then declaring the unique index
that would have cost one line six months earlier.

**`find-them.sql`** is the question that comes before all of it: how many are
there already. It reports the count, the distribution, the merge-queue size,
and - the useful part - a breakdown by *how far apart the duplicates were
created*, which says what to fix.

## How to run it

```sh
psql -f setup.sql -f merge.sql
psql -v tbl=account -v col=email -f find-them.sql     # against a real schema
```

## What to look for

- **Decision 6 is the trap.** Repointing the invoices is trivial, and the result
  is one account with five invoices totalling 40,500 cents across two plans,
  which no billing report will reconcile against either. The unpaid one is now
  owed by an account that was never billed it. The easy step is the one that
  creates the mess.
- **Decision 4 has no safe answer.** Union hands the customer `admin`. The
  example takes the no-privilege-gain option explicitly, in SQL, with a comment
  naming the decision - because a merge script that quietly unions permissions is
  a privilege escalation with a ticket number on it.
- **Decision 5 is a legal question wearing a data question's clothes.** `en-GB`
  versus `en-US` is a coin flip. Marketing consent is not, and the restrictive
  value is the only defensible one. That is a rule somebody has to already know;
  the data does not contain it.
- **Decision 7 is the one that compounds.** The rule cannot be declared while a
  violation exists, so every minute the merge is deferred is a minute a third
  duplicate can arrive. The exception blocks the fix for the exception.
- **The verdict line.** After the merge the foreign keys are all valid, the
  database is consistent, and the customer record is wrong. That is the
  distinction the chapter is about - and a constraint would have made this
  impossible, while nothing can make it *undone*.
- **In `find-them.sql`, the `how` breakdown is what tells you what to build.**
  Duplicates seconds apart are the check-then-act race of `../07-the-window/` and
  need the constraint. Duplicates months apart need the constraint *and* a
  sign-up flow that looks first - two different pieces of work, and the counts
  say which is yours.

## What it cannot show

- No output is included, because this was not run.
- The merge here is clean, in one transaction, on one machine, with six tables
  it knows about. A real one has tables nobody remembered, rows in a data
  warehouse that will not be repointed, and an id that has been given to a
  payment provider. The chapter's point does not need those to land; they only
  make the bill larger.
- It prices the bill in decisions, not in money. What a decision costs is the
  chapter's §The bill always arrives.
- Nothing here is about a cluster. A duplicate created on two nodes at once is
  the same bill arriving by a different route, and chapter 07's Jepsen finding 1 -
  every party member refused the insert and it committed anyway - is how that
  route was closed.

## Source

§The second account on one address is the chapter's own. The seven decisions,
the six-month history, the permission and consent resolutions, and the
created-apart breakdown are written for the book. The rule that a unique
constraint cannot be added to a table that violates it is documented PostgreSQL,
and `../07-override/` is where that property is examined on its own.
