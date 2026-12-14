# 01-classification - five classes on one schema

**Class: Illustrative** - not run for the book, so no output is shown. The
schema is written for the book; the rows it ends in are the shape the product
really takes.
**Requires:** any PostgreSQL for `schema.sql`; a cluster, and the operator tool
to produce the four encoded rule values, for `classify.sql`.

**Chapter:** 1.01, *The theorem and the trap*
**Supports:** that one resolution inherited by four hundred tables is the trap,
and that the way out is a decision per table, written down as a row.

## What it shows

A small schema - fifteen tables, the kind any business has - with every table
assigned one of the chapter's five classes by asking the two questions the class
table asks: **what can this table not tolerate**, and **what will it trade**.

The assignment is the work. The output is small: five distinct rules for fifteen
tables, and the `insert` statements that record them. Most tables want the
cheapest rule. The expensive one is bought for three tables, by name.

| Class | Tables here | Cannot tolerate | Trades |
|---|---|---|---|
| Ledger | `account`, `posting`, `order_state` | a lost or invisible committed write | latency, and availability under a partition |
| Session | `cart`, `cart_item`, `session_token`, `feature_flag` | a refused write | staleness of seconds |
| Catalogue | `product`, `price`, `tax_rate`, `country` | a stale read at checkout | write latency - written rarely |
| Telemetry | `event`, `audit` | back-pressure onto the application | ordering, exactness, and occasionally a row |
| Residency-scoped | `patient`, `patient_note` | a copy outside its jurisdiction | throughput, and cross-region read latency |

## How to read it

`schema.sql` is the schema, with each table's class in a comment above it and
the one sentence that decided it. `classify.sql` turns that judgement into the
configuration rows, and prints the effective rule for every table afterwards so
that the decision can be audited rather than remembered.

Two things in `classify.sql` are worth copying even if the schema is not:

- The encoded rule values are **passed in**, produced by the operator tool. A
  rule written by hand is accepted and then behaves as something else.
- The last statement reads every table's effective rule back with its source per
  field, so a table that got its timeout from a cluster default rather than from
  its own row says so. Chapter 29 is about that surface; chapter 16 is about why
  a stored value and an effective value are different things.

## What to look for

- **Eleven of the fifteen tables take the cheapest rule.** That is claim 2 on one
  schema: the expensive letter binds a minority.
- **The residency class is not a consistency decision at all.** It is a placement
  decision, and chapter 20 enforces it - the rule that a zoned table cannot ask
  for a majority is why those two tables are configured in a different order from
  the rest.
- **`audit` is telemetry, not a ledger.** It is the row most often misfiled,
  because it sounds important. Nothing decides on it, so it does not need
  agreement - chapter 08's test, applied.

## Source

The five classes and their two questions are chapter 01's table. The schema is
invented for the book and is not any customer's. The configuration mechanics -
module `A`, one row per table, an encoded value, the per-table information call -
are the product's; `yt-cluster-lite/tests/it_init.sql` shows the same row shape in the
repository's own initialisation.
