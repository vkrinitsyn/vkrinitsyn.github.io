# 08-same-read-twice - the property belongs to the use

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL and two sessions. No cluster.

**Chapter:** 1.08, *Where eventual consistency stops being fine*
**Supports:** the chapter's §The same read, twice - "the sharpest version of the
rule, because it shows that the property belongs to the use and not to the
query" - and its claim that a stale number on a page "is wrong on a screen for a
moment and costs nothing" while "what has to be right is the confirmation".

## What it shows

**`four-uses.sql`** runs the chapter's table. One query - `SELECT seats_left
FROM event WHERE id = 42` - and four things done with its answer, each labelled
with the trigger it fires and the setting it needs. Uses 1 and 2 are the same
screen. Use 3 is the rewrite. Use 4 takes the denormalised counter away and
shows the invariant becoming trigger two by construction.

**`page-then-book.sql`** + **`sell-out.sql`** then make the chapter's two halves
visible. A `REPEATABLE READ` snapshot stands for an eventual read - it is the
one mechanism PostgreSQL has for holding a view the rest of the world has moved
past. The page renders "12 seats left". The other terminal sells all twelve. The
page still says 12. Then the user clicks *Book*, in a new transaction, and the
handler runs in one of two forms:

| Form | What the handler does | Outcome |
|---|---|---|
| `rewrite` | one data-modifying CTE: the decrement decides, and the booking exists only if it matched | refused. 12 bookings, 0 seats left, correct |
| `carry` | writes `seats_left = 12 - 1`, the number the page showed | **13 bookings for a 12-seat event, and the counter now says 11 left** |

`check.sql` prints the verdict and the arithmetic behind it.

## How to run it

```sh
psql -f setup.sql -f four-uses.sql          # the chapter's table, as SQL

psql -f setup.sql
# terminal 1                                       # terminal 2
psql -v form=rewrite -f page-then-book.sql
   ... waits at its prompt ...                     psql -f sell-out.sql
   ... press enter in terminal 1 ...
psql -f check.sql

psql -f setup.sql                           # and again with form=carry
```

## What to look for

- **The page read and the click are two transactions, and that is the point.**
  Not a flaw in the example - the reason the number can be stale at all. No
  setting makes a number in a browser current.
- **The data-modifying CTE in the `rewrite` form.** `WITH taken AS (UPDATE ...
  RETURNING id) INSERT INTO booking SELECT id FROM taken`. One statement, so the
  decrement *is* the decision and the booking cannot exist without it. Writing it
  as an `UPDATE`, an `if`, and an `INSERT` would be check-then-act again, one
  level up - which is what `../07-the-window/` counts.
- **In the `rewrite` run, `COMMIT` succeeds and nothing is sold.** Those are two
  different questions. The transaction's outcome is not the business outcome, and
  a handler that reports success on `COMMIT` rather than on the row count has
  reintroduced the bug it was written to avoid.
- **The `carry` run produces two faults from one carried value.** A seat sold
  twice, and a counter that now invites eleven more sales. The second is worse:
  the oversell is one customer turned away, and the corrupted counter will
  outlive the incident because nothing in the system knows the number is wrong.
- **Use 4 is the trade the chapter is really describing.** Use 3 is cheap
  *because* one row holds the count and one node holds that row. Normalise it -
  count the bookings instead, which is what a reviewer usually prefers - and the
  invariant must read rows that may live anywhere. The denormalised counter is
  how the near side is bought.

## What it cannot show

- No output is included, because this was not run.
- **A snapshot is not replication.** `REPEATABLE READ` produces a genuinely
  stale read with a cause that has nothing to do with a cluster. It demonstrates
  what a handler must survive; it demonstrates nothing about why the staleness
  exists or how long it lasts. Chapter 15 is the read path, and the measured read
  latencies are chapter 01's.
- It cannot show the far side. Use 4 is *named* as trigger two and then left
  alone, because enforcing it needs more than one node. That is chapter 24.
- The `carry` form here is friendlier than reality: one stale page, one click.
  With many clients the same carried value overwrites the counter repeatedly, and
  `../03-lww-loss/` is where that is counted.

## Source

The four-row table, the three display strings - exact, approximate, and the
marketing nudge - and the sentence about the product's contract with the user are
the chapter's own §The same read, twice. `REPEATABLE READ` snapshot semantics and
data-modifying CTEs are documented PostgreSQL. The event schema and the two
handler forms are written for the book.
