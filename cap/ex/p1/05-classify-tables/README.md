# 05-classify-tables - three groups, as a query result

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with foreign keys declared. No cluster.

**Chapter:** 1.05, *Partition the boundary the business already drew*
**Supports:** the classification in §What sits inside the boundary, and what
sits beside it - that every table is entity-local, reference or cross-boundary,
and that the three need different agreement widths.

## What it shows

Every table in the schema sorted into the chapter's three groups by a mechanical
test, given the boundary noun as a parameter:

- **Entity-local** - every row belongs to exactly one instance of the boundary.
  It reaches the boundary table by a single transitive path. These are the
  majority, and they take the cheap settings.
- **Reference** - no path to the boundary at all. Read by everything, written
  rarely: dictionaries, rates, country codes. Expensive to write and almost never
  written, which is why the expensive setting is affordable here.
- **Cross-boundary** - two or more distinct paths to the boundary, so one row can
  relate two instances of it. This is the minority that pays, and naming it is
  the whole point.

The query reports the count and the share of each group, then lists the
cross-boundary tables by name, because that list is the one a reader takes into
a configuration decision.

## How to run it

```sh
psql -v entity=tenant -f classify.sql
psql -v entity=account -v schema=public -f classify.sql
```

`entity` is the boundary table's name - whatever `05-find-boundary` nominated.
Run it once per candidate if the schema has two.

## What to look for

- **The share that is entity-local.** The chapter's claim is that it is most of
  the schema. A result where it is not is a schema the argument applies to
  weakly, and chapter 02's six failure shapes are where to look next.
- **The cross-boundary list's length.** Few enough to fit on one page is the
  chapter's expectation. If it is not, the boundary may be the wrong size - the
  third failure case in §Where the claim fails.
- **A table that reaches the boundary by two paths but always with the same
  value.** The query cannot see that; it counts paths, not values. Such a table
  is entity-local in practice, and the README of `05-crossing-statements` is
  where that question gets answered properly - by asking what a single statement
  can touch.

## Source

The three groups and their differing agreement widths are the chapter's
classification; the widths themselves are chapter 16's per-table fields. The
query is written for the book over `pg_constraint` and `pg_class`.
