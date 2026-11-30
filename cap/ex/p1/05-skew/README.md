# 05-skew - the boundary instance that is too big

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL. It is a counting query, and the heavy variant is
guarded behind a flag because it scans. No cluster.

**Chapter:** 1.05, *Partition the boundary the business already drew*
**Supports:** the third failure case in §Where the claim fails - a boundary of
the wrong size - and the chapter's position that it should be visible before it
is expensive.

## What it shows

Rows and bytes per instance of the boundary, ordered, with the distribution
summarised: the largest instance, the median, the ratio between them, and what
share of all rows the top ten instances hold.

That ratio is the number to watch. A boundary whose largest instance holds a
thousand times the median is a boundary that will not place evenly on any number
of nodes, and no amount of configuration fixes it - the fix is to split that
instance, or to choose a different noun. Chapter 21's placement can describe the
imbalance; it cannot remove it.

It also prints the instances that are *empty* or nearly so, because a long tail
of tiny tenants is the opposite failure and is cheap to miss: a thousand
instances holding ten rows each cost more in metadata and placement bookkeeping
than they do in data.

## How to run it

```sh
psql -v tbl=invoice -v entity_col=tenant_id -f skew.sql
psql -v tbl=invoice -v entity_col=tenant_id -v heavy=1 -f skew.sql
```

The default run uses the planner's statistics - `pg_stats` most-common-value
frequencies - which is fast and approximate. `heavy=1` does the real
`GROUP BY`, which is exact and scans the table; the file says which one produced
the numbers, in the output, so an approximate result is never mistaken for an
exact one.

## What to look for

- **The max-to-median ratio.** Single digits is an even boundary. Three or more
  orders of magnitude is the third failure case, and the chapter's advice is to
  know it now.
- **The top ten's share.** If ten instances out of ten thousand hold most of the
  rows, the schema has two populations and probably wants two configurations -
  chapter 21 can place them separately.
- **The empty tail.** Instances with no rows are free to hold and not free to
  track. They are also a sign that the boundary noun is finer than the business
  actually uses.

## Source

The failure case is the chapter's. The approximate method is the planner's own
statistics as PostgreSQL documents them; the exact method is a `GROUP BY`. The
split and merge thresholds the cluster itself uses for shard groups - two square
roots up and half a square root down - are chapter 26's, and the chapter records
that the project calls them guesses.
