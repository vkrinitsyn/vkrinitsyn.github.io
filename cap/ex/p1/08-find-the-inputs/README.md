# 08-find-the-inputs - narrowing the reading, not replacing it

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** PostgreSQL 13 or later with `pg_stat_statements` in
`shared_preload_libraries` (a restart) and `CREATE EXTENSION
pg_stat_statements`. The column is `total_exec_time`, which is PostgreSQL 13 and
later. No cluster.

**Chapter:** 1.08, *Where eventual consistency stops being fine*
**Supports:** the chapter's claim that trigger one "can be applied by reading
code rather than by estimating risk" - and the practical question that follows
on a system with more code than anyone will read.

## What it shows

`seed.sql` runs eight writes of known class, then `find.sql` classifies every
`UPDATE` the database has seen.

The classifier's rule: an `UPDATE` is **near side** when every column it sets is
set from an expression over the row's own columns - `balance = balance - 30`, a
`CASE`, `now()`, `DEFAULT` - and a **SUSPECT** when any assignment sets a column
to a parameter or a literal, because that value was computed somewhere else, and
somewhere else is where a read may have been.

Each assignment is judged on its own and the worst one wins. Judging the whole
`SET` clause at once lets a single `version = version + 1` clear a statement
that also writes a parameter into a balance - which is both the shape of
optimistic locking and the shape of the dangerous form.

The seeded workload includes two deliberate errors:

| Seeded form | Classifier says | Truth |
|---|---|---|
| `balance = balance * 0 + 970` | near side | **an input** - the 970 came from a read. A false negative. |
| `balance = $3, version = version + 1 WHERE version = $2` | SUSPECT | **safe** - optimistic locking. A false positive. |

Both are kept, because a filter honest about its false positives and false
negatives is worth more than one that claims to be a verdict.

The file also sketches the second, sharper query, which needs the statement log
rather than a catalogue: a self-join of logged statements on session id, finding
a `SELECT` and an `UPDATE` on the same table, in the same session, seconds
apart. That is the list a reviewer should read first - a hundred entries instead
of a codebase.

## How to run it

```sh
psql -f seed.sql -f find.sql
psql -f find.sql            # or against a real workload, with nothing seeded
psql -c 'drop schema seeded cascade'    # seed.sql leaves its tables behind
```

`seed.sql` calls `pg_stat_statements_reset()`, which discards the statistics for
the whole database - fine on a scratch database, not something to run on a
production one you are measuring.

## What to look for

- **The number at the bottom is the deliverable.** Not the list: the count of
  suspect statements and the calls behind them. That is the number that says
  whether trigger one is a morning's reading or a quarter's work, and it is the
  honest way to size the question before answering it.
- **`calls` matters more than the statement.** A suspect executed eleven times
  since the last reset is a form someone should look at. A suspect executed four
  million times is where the chapter's 16 ms write would land if the answer came
  back wrong, and it should be read first.
- **The two deliberate errors are the lesson.** A tool can find the *shape* of a
  read-as-input write. It cannot find the *fact*, because the fact is about what
  the application did between two statements, and the database never saw that.
- **`unclassified` is a useful verdict.** It means the `SET` clause did not match
  any pattern, usually a function call with a comma in it. Those rows need a
  human and the query says so rather than guessing.

## What it cannot show

Four blind spots, and the first is the one that matters:

- **Form 7 is invisible.** A read, then an `if` that decides whether to write at
  all. The read value appears in no statement, so no query over statements will
  ever see it. This is the form the chapter's test catches and a tool cannot,
  and it is the reason the chapter asks for reading rather than tooling.
- **Form 5 is invisible.** A balance read from one table and written into
  another's note. The session-log join matches on table name and finds nothing.
- **Form 3 is indistinguishable from the dangerous form.** Optimistic locking
  reads a version and writes `WHERE version = <it>`. A reader sees the
  difference in two seconds; a regular expression cannot.
- **`INSERT`s are excluded.** Almost every `INSERT` assigns parameters, so
  including them would mark the whole workload a suspect and the filter would
  stop filtering. An `INSERT` carrying a read value is real and this query does
  not look for it.

The comma split in the `SET` clause is also wrong inside a function call -
`SET a = greatest(x, 1), b = $1` splits into three pieces. The effect is extra
`unclassified` rows and never a missed suspect, which is the direction a filter
should fail in.

## Source

`pg_stat_statements`, its `total_exec_time` column, `pg_stat_statements_reset`,
`log_statement`, `log_line_prefix`, `regexp_split_to_table` and PostgreSQL's
restriction of embedded regex options such as `(?i)` to the start of a pattern
are documented PostgreSQL. The mechanical test and its four forms are the
chapter's own. The classifier, the seeded workload and both deliberate errors
are written for the book.
