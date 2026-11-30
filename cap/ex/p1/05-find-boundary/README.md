# 05-find-boundary - the boundary, from the catalogue

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with foreign keys declared, and
`pg_stat_user_tables` for the "written in production" half. No cluster.

**Chapter:** 1.05, *Partition the boundary the business already drew*
**Supports:** the four-step procedure in §Finding it in a schema you did not
design - and the two cautions attached to it.

## What it shows

The procedure, as one file:

1. **The tables that are written** - not the tables that exist. A schema of four
   hundred tables usually writes to a few dozen, and only those matter.
2. **Each one's foreign keys followed upward** until the references stop, with a
   recursive walk that reports the hop count.
3. **The arrivals counted.** The candidate boundary is the parentless table that
   the largest share of written tables transitively reference.
4. **The attribution filter**, which is the part that keeps the answer honest: a
   reference used for attribution is not a reference that describes ownership, so
   a column is only counted when it participates in its own table's primary key
   or a unique constraint. Without that filter a dozen `created_by` columns
   nominate `users` and the method yields nonsense.

The output is a ranked list of candidate boundaries with their arrival counts,
then the same list with attribution references stripped out, so the two can be
compared. A marketplace schema splitting between `customer` and `order` is a
real finding, not a failure - the chapter says so, and a split result should be
read that way rather than forced.

## How to run it

```sh
psql -f find-boundary.sql
psql -v min_writes=1000 -f find-boundary.sql       # raise the "written" bar
```

## What to look for

- **The gap between the top candidate and the second.** A clear winner is a
  schema with one boundary. A near-tie is a schema with two, and chapter 19's
  runtime-derived sets are what that schema needs.
- **How much the attribution filter moves the ranking.** If `users` leads before
  the filter and vanishes after it, the filter just saved a redesign.
- **A result of nothing.** A schema with no foreign keys yields no answer here at
  all, and the chapter is explicit that the boundary then has to be recovered
  from the application's access patterns. This file prints that verdict rather
  than an empty table.

## Source

The procedure and both cautions are the chapter's own. The queries are written
for the book over standard catalogue views - `pg_constraint`, `pg_index`,
`pg_stat_user_tables` - with nothing from the extension.
