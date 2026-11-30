# 09-double-booking - a year without the constraint, costed

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `btree_gist` available, and one session. No
cluster.

**Chapter:** 1.09, *The bill for avoiding it*
**Supports:** §The double booking, and the chapter's claim that "the bill always
arrives" - the question being when, and to whom.

## What it shows

`../07-exclusion/` races two sessions and shows the constraint refusing. This is
the other end of the same story: a booking table that has been running
**without** the constraint for a year, and the question of what is owed.

`setup.sql` lays down a year of ordinary bookings across three rooms - one per
room per working day - and then gives every seventieth booking an overlapping
twin, shifted an hour later. Each twin is a race that nothing refused: same
room, overlapping time, both confirmed, both paid. The summary at the end shows
revenue up, the room count right, and no error ever raised.

`bill.sql` then asks five questions:

1. **The rule, as a report.** A self-join on `&&` - every pair that overlaps.
   On a table with the constraint this query *cannot* return a row; that is what
   the constraint means. Here it is a damage report, with the intersection of the
   two ranges printed as `both_promised`.
2. **The bill.** Clashing pairs, rooms affected, the refund floor (the cheaper
   of each pair), the revenue at risk (both, if everyone asks), and the total
   time sold twice.
3. **Who was first.** `confirmed_at` differs, so there *is* an order - and it
   settles nothing.
4. **The rule still cannot be declared.** `ALTER TABLE ... ADD CONSTRAINT
   EXCLUDE` is refused with `23P01`, because PostgreSQL will not declare
   something false.
5. **The comparison.** One line of DDL either way. The difference is when it
   was written.

## How to run it

```sh
psql -f setup.sql -f bill.sql
```

`setup.sql` drops and recreates both tables.

## What to look for

- **`both_promised` is the customer-visible damage.** Not "two rows exist": a
  named interval during which two paying parties were each told the room was
  theirs. That interval is what somebody has to stand in a doorway and explain.
- **`refund_floor_cents` and `revenue_at_risk_cents` are both real numbers, and
  which one you pay is not your decision.** The floor assumes nobody escalates.
  The risk figure is what is owed when two parties arrive at one door, which is
  the event that produces escalation.
- **Section 3 is the part that surprises people.** There is a confirmation
  order, and it is useless. The later booking is as paid as the earlier one and
  its holder has a confirmation e-mail. "First confirmed wins" is a policy
  somebody has to decide and then defend to the customer who lost - not a fact
  the data hands you. The constraint would have made the second one a refusal at
  the moment it was requested, when it cost nothing and nobody had been promised
  anything.
- **Section 4 is the compounding.** Every clash has to be resolved before the
  rule can be turned on, and until it is on, more clashes arrive. The exception
  blocks the fix for the exception - the same trap as decision 7 in
  `../09-duplicate-account/merge.sql`, and `../07-override/` has the two honest
  ways out.
- **The self-join in section 1 is worth keeping.** On any table that *should*
  have an exclusion constraint and does not, it turns "we think the application
  prevents this" into a number, and the number is the one to take to whoever
  decides what gets built.

## What it cannot show

- No output is included, because this was not run. The clash count is a
  consequence of the seeding rule - every seventieth booking - and is reported by
  `setup.sql` rather than claimed here.
- `setup.sql` prints `clashes_seeded` because this is a constructed example. On a
  real table nothing tells you that number, which is the chapter's §Who tells
  you, and `bill.sql` is how it gets found.
- It does not show the race that produced each clash; that is
  `../07-exclusion/`. Here each twin is simply inserted, because a year later
  the mechanism is not recoverable from the data - another part of the bill.
- Exclusion constraints are per-node. Two bookings written on two nodes are the
  cross-boundary case of chapter 05 and the far side of chapter 08's line, priced
  in chapter 24.

## Source

§The double booking and §The bill always arrives are the chapter's own.
`EXCLUDE USING gist`, `tstzrange`, the `&&` and `*` range operators, `btree_gist`
and `23P01` are documented PostgreSQL. The year of bookings, the seeding rule and
the five questions are written for the book.
