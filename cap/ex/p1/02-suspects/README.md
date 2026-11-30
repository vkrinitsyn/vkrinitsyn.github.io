# 02-suspects - the tables that will not partition

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL. `pg_stat_user_tables` and the catalogue are
enough; one section reads `pg_stat_statements` if it is loaded, and says so if it
is not.

**Chapter:** 1.02, *The workload is already partitioned*
**Supports:** §Where the claim fails - the six shapes that do not pre-partition,
and the reader's right to find out whether their schema is mostly made of them.

## What it shows

The chapter's churn-per-row query, extended into a search for each of the six
shapes that break claim 2. For every shape the query reports the candidates it
can see, and where a shape **cannot** be found from statistics it says that
instead of guessing.

| Shape | How this example looks for it | Confidence |
|---|---|---|
| Shared counter | very few live rows, many updates | high - the signature is unmistakable |
| Queue table | high churn per row with deletes keeping pace | high |
| Global uniqueness | unique indexes that do not begin with the entity column | medium - needs the entity column named |
| Cross-entity reporting | materialised views, and tables maintained by trigger | medium - it sees the mechanism, not the intent |
| Ingestion | insert-dominated tables with volume | high |
| Writes sideways | **not detectable here** | none - it needs the transactions read |

The last row is the honest one. Whether one transaction updates rows belonging
to several entities cannot be seen in table statistics; it is a property of the
application's transactions, not of the tables. The example prints the one query
that gets closest - statements touching several tables, if
`pg_stat_statements` is available - and then says plainly that the answer is a
code-reading exercise. Chapter 19 is where that shape stops being an
optimisation problem and becomes the only correct description of the schema.

## How to run it

```sh
psql -v entity=customer_id -f suspects.sql
```

`entity` names the column the business partitions by, as chapter 05 defines it -
`customer_id`, `account_id`, `patient_id`. The uniqueness section needs it; the
rest ignore it. Run it once per candidate boundary if there is more than one
plausible noun.

## What to look for

- **How much of the schema is on these lists?** A handful of tables is normal and
  is what per-table configuration is for. A schema where most tables appear is a
  schema the argument of Part 1 applies to weakly, which the chapter says in as
  many words.
- **Shared counters are not a defect.** The business really does have one licence
  seat count. The point is that it can be configured strongly without the other
  four hundred tables paying for it.
- **A unique index that does not start with the entity column** is the most
  common reason a schema that looks perfectly partitioned still needs one
  cluster-wide guarantee. Chapter 07 is largely about that index.

## Source

The churn query is the chapter's own, in §*Measure it on your own system*. The
six shapes are the chapter's §Where the claim fails, in its order. The extensions
- the per-shape searches and the admission that one shape cannot be found this
way - are written for the book.
