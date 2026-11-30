# 05-crossing-statements - which statements cross the boundary

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `pg_stat_statements` loaded for the statement
half; the catalogue half needs nothing. No cluster.

**Chapter:** 1.05, *Partition the boundary the business already drew*
**Supports:** step 4 of the procedure - "for each written table, ask whether a
single statement can touch rows belonging to two different instances of the
candidate" - which the chapter calls the step that produces the answer the
configuration needs.

## What it shows

Step 4, from two directions, because neither is sufficient alone.

**From the schema.** For every written table, whether its predicate *can* be
unconstrained in the boundary column: a table whose only unique key includes the
boundary column is hard to cross by accident; a table keyed by a surrogate id
alone can be crossed by any statement that filters on that id. This is a
statement about what is *possible*.

**From the workload.** The write statements actually recorded, with the ones
whose text does not mention the boundary column flagged. A statement that
updates by surrogate id with no boundary predicate is the crossing candidate.
This is a statement about what *happens*.

The two disagree in both directions, and the disagreement is the useful part. A
table that can be crossed but never is costs nothing to configure cheaply today
and will surprise someone later. A table that is crossed by one nightly
statement is a different decision from one crossed on every request.

## How to run it

```sh
psql -v entity_col=tenant_id -f crossing.sql
```

`entity_col` is the column that carries the boundary instance - the foreign key
to whatever `05-find-boundary` nominated, by its name as the child tables spell
it. If different tables spell it differently, run it once per spelling; the file
prints which tables have the column at all, so a wrong name is obvious
immediately.

## What to look for

- **The flagged statements.** Each one is a question for whoever wrote it: does
  this statement ever touch two instances, or does the application always supply
  a single one? The query cannot answer that, and says so.
- **Tables with the column and no index on it.** A boundary column that is not
  indexed is a hint that nothing has ever filtered on it, which usually means the
  application crosses the boundary routinely.
- **`DELETE` with no boundary predicate.** The most expensive thing on the list,
  because a cross-boundary delete is the one shape that cannot be made
  boundary-local after the fact.

## What this example cannot do

Match statement text to intent. It reads `pg_stat_statements` as text and looks
for a column name; a statement that supplies the boundary through a join, a
view, or row-level security will be flagged wrongly, and one that crosses the
boundary through a function will not be flagged at all. The chapter's step 4 is a
question to ask a person, and this file's job is to produce the shortlist of
people to ask.

## Source

Step 4 is the chapter's. The two-directions approach, the flagging heuristic and
its stated limits are written for the book over `pg_stat_statements`,
`pg_constraint` and `pg_index`.
