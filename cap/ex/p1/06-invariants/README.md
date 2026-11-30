# 06-invariants - seven invariants, as executable rules

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `btree_gist` available for the exclusion
constraint. No cluster.

**Chapter:** 1.06, *Transactions are not about money*
**Supports:** the invariant table in §What a transaction actually buys - that
most invariants a business depends on contain no amount, and that each of them
has an exact executable form.

## What it shows

The chapter's seven invariants, each written as the constraint that enforces it,
and each followed by the statement that **tries to break it** so the refusal is
visible rather than asserted:

| Invariant | The rule that enforces it |
|---|---|
| one e-mail address, one account | `unique` on a normalised column |
| a booking does not overlap another for the same resource | `exclude using gist` over a range |
| a permission requires a membership | a composite foreign key, so the membership cannot be dropped underneath |
| exactly one active version of a config | a partial unique index on `where active` |
| a slug belongs to one document | `unique`, and the reservation taken in the same transaction |
| stock does not go negative | a `check`, plus the predicated update of chapter 03 |
| an invoice number is used once | `unique`, and a sequence that is not the authority |

Six of the seven contain no amount at all, which is the chapter's claim. The one
that does - stock - is not about money either; it is about a promise to a
customer.

## How to run it

```sh
psql -f invariants.sql          # the rules, then seven refusals
```

Every section prints the attempt and the error code it produced. Nothing is
wrapped in a transaction that hides the failure: each violation is a real error
from the engine, and the file is written so that seeing them all is the normal
output rather than a crash.

## What to look for

- **The error codes.** `23505` for a unique violation, `23P01` for an exclusion
  violation, `23503` for a foreign key, `23514` for a check. These are the
  engine's own, documented, and the same codes an application has to route on -
  which is chapter 03's argument about telling the loser.
- **The partial unique index.** "Exactly one active version" cannot be expressed
  as a plain unique constraint, and the partial index is the form that works.
  It is the invariant most often left to the application.
- **The composite foreign key.** A permission that references a membership by
  `(org, user)` cannot survive the membership's deletion. A permission that
  references it by surrogate id usually can, which is how the third row of the
  chapter's table becomes "nobody notices, until an audit".
- **What the constraint does not do.** It refuses; it does not explain. The
  message a user should see is the application's, built from the code - and
  chapter 09 is where that becomes a business argument rather than a style
  preference.

## Source

The invariant table and its "who notices" column are the chapter's. Every
constraint form here is standard PostgreSQL, as its documentation describes.
What the cluster adds - that a refusal must arrive even when the deciding node is
not the only one holding the row - is chapter 07's and chapter 09's, with Jepsen
finding 1 as the case where it did not.
