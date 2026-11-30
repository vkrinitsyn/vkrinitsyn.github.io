# 08-per-table - the three groups, configured

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a running cluster node. `yt_config` and `yt_info` are the
cluster's, so there is nothing useful here on a plain PostgreSQL. The encoded
setting values are passed in from the operator tool, not written by hand.

**Chapter:** 1.08, *Where eventual consistency stops being fine*
**Supports:** the chapter's §Where the tables sit - chapter 05's three groups
mapped onto the rule - and its §The fields, and what each one answers.

## What it shows

Six tables, two per group, each given the setting its group calls for, and then
every one of them read back as the cluster resolves it with the **source of each
field** shown beside its value:

| Group | Tables | Trigger | Setting |
|---|---|---|---|
| entity-local | `order_line`, `session_state` | neither, once reads are moved inside writes | `nodes = 0` |
| reference | `price_list`, `tax_rate` | two, every time - everyone reads it, so everyone must agree | `half` |
| cross-boundary | `ledger_entry`, `account_balance` | two by construction, often one as well | `half`, `at_least 2`, `sc` |

The second query states, per table, which trigger fires and why - so the
configuration and the reasoning for it sit in one output rather than in a
comment somebody deletes.

## How to run it

```sh
psql -v cheap="$CFG_CHEAP" -v wide="$CFG_WIDE" -v strict="$CFG_STRICT" \
     -f configure.sql
```

It refuses to run without those variables rather than inventing an encoding.

## What to look for

- **The entity-local rows are written anyway.** They set the cheap value
  explicitly even though resolution would reach it from a default. An explicit
  cheap setting is a decision; an absent row is an assumption. The difference is
  invisible in behaviour and decisive in a review.
- **The `source` column is the reason to read the configuration back.** A field
  that came from a fallback rather than from the row just written is a field
  nobody chose. Measuring, or reasoning, against an assumed configuration is how
  a matrix becomes fiction, and the resolved read is the only defence.
- **The reference group is what makes the per-table approach pay.** It needs the
  widest agreement in the cluster and asks for it a handful of times a day, so
  the chapter's 16.134 ms write and its flat concurrency curve are charged
  against almost no traffic. A cluster with one setting must either weaken the
  price list or price every order line at the price list's cost.
- **`sc` appears only in the third group.** It is the read side of the chapter's
  line, and the three groups differ on the read side exactly where they differ on
  the write side - which is the claim that the rule is one line and not two.

## What it cannot show

- No output is included, because this was not run: the authoring machine has no
  cluster.
- **The combined configuration surface is a design document, not shipped
  behaviour.** The chapter says so in its own honesty note: per-table resolution
  against a sparse store is design; what is shipped and measured is the per-table
  consistency fields themselves. This file writes the fields and reads them back,
  which is the shipped part; the layering it relies on for the entity-local rows
  is the designed part.
- **`wal` is not set here, because in the measured session `wal=half` was
  recorded as not wired** - the internal write-ahead-log send fired zero times in
  every configuration. Setting a field that is connected to nothing would make
  this example claim something the test record does not support.
- It configures and reads back. It does not measure. The figures are chapter
  01's and chapter 08's, from the three-node rig, and `../08-concurrency-curve/`
  is the sweep that produced the curve.

## Source

The three groups are chapter 05's and the mapping is chapter 08's §Where the
tables sit. The five fields - `nodes`, `half`, `at_least`, `sc`, `wal` - and
what each one answers are the chapter's own table, as are both honesty notes.
The `yt_config` and `yt_info` conventions follow
`../03-dictionary/configure.sql`: module `A`, a fully qualified table name, and
encoded values from the operator tool. The six tables are written for the book.
