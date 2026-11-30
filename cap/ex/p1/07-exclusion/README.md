# 07-exclusion - two overlapping bookings, raced

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `btree_gist` available, and two sessions. No
cluster.

**Chapter:** 1.07, *The schema is not a suggestion*
**Supports:** the fourth row of the chapter's table - the one it says to dwell
on, "because it is the one people do not know exists" - and the claim that
there is no way to write a pairwise check in application code.

## What it shows

Two tables with the same columns. One carries
`EXCLUDE USING gist (room WITH =, during WITH &&)`; the other carries nothing
and leaves the rule to the application.

Two sessions then attempt bookings that **overlap each other** - 11:00-12:00 and
11:30-12:30 on the same room - with the interleaving forced by a `\prompt`
between the check and the act. Both sessions run the best check an application
can run: the overlap operator `&&`, not a pair of comparisons, so it is right
about the boundaries.

| Table | Session 1 | Session 2 | Result |
|---|---|---|---|
| `booking_app` | finds nothing, inserts, commits | finds nothing, inserts, commits | two bookings, one room, overlapping |
| `booking_db` | finds nothing, inserts, commits | finds nothing, **waits**, then `23P01` | one booking, and an error the caller must handle |

`check.sql` then runs the same self-join on both tables and counts overlapping
pairs. On `booking_db` that count cannot be anything but zero.

## How to run it

Two terminals against the same database:

```sh
psql -f setup.sql

# terminal 1                                    # terminal 2
psql -v table=booking_app -v guest=alice \      psql -v table=booking_app -v guest=bob \
     -v slot='[2026-12-01 11:00+00,2026-12-01 12:00+00)' \
     -f book.sql                                     -v slot='[2026-12-01 11:30+00,2026-12-01 12:30+00)' \
                                                     -f book.sql
psql -f check.sql

psql -f setup.sql          # and the same again with table=booking_db
```

The file's header gives the order to release the two prompts. `setup.sql` drops
and recreates both tables, so each round starts clean.

## What to look for

- **Session 2 on `booking_db` waits.** The refusal is not instant. An exclusion
  constraint takes a lock, so the second insert blocks until the first
  transaction resolves and only then raises `23P01`
  (`exclusion_violation`). That wait is the serialisation point the chapter says
  two application processes do not have - and if session 1 had rolled back
  instead, session 2 would have succeeded, which is exactly right.
- **`23P01`, not `23505`.** A unique violation would be a different rule. These
  two rows share no value at all; what they share is an *interval*, and the
  error code says so. An application catching only `23505` will not handle it.
- **The check in `book.sql` is not bad code.** It is the correct query, written
  by someone who knows about range overlap. It still does not work, and the
  chapter's point is that no better version of it exists - closing its window
  would need every potentially conflicting row read *and* nobody else allowed to
  insert one while the decision is made.
- **`check.sql`'s self-join is the rule stated as a query.** It is worth keeping
  as a monitoring query on any table that *should* have the constraint and does
  not: it turns "we think the application prevents this" into a number.
- **The intersection column.** `a.during * b.during` prints the slice of time
  two guests were both promised the room. On a booking system that is the
  customer-visible damage, and chapter 09 is the chapter that prices it.

## What it cannot show

- No output is included, because this was not run.
- A single round proves nothing by itself: `booking_app` can get lucky if the
  two sessions do not actually overlap in time. The `\prompt` is there to remove
  the luck, and the self-join count is there so the result is a number rather
  than an impression.
- Exclusion constraints are per-node. Two bookings written on two different
  nodes of a cluster are the cross-boundary case of chapter 05, and the third
  row of this chapter's isolation table - not something this example reaches.
  That is what the per-table consistency level is for, and chapter 24 is the
  price.

## Source

`EXCLUDE USING gist`, `btree_gist`, `tstzrange`, the `&&` operator and the
`23P01` error code are documented PostgreSQL. The fourth row of the chapter's
table and the sentence about pairwise predicates are the chapter's own. The
booking schema is written for the book.
