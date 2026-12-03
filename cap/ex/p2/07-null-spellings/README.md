# 07-null-spellings - four spellings, eleven types, and where the ladder ends

**Class: Verified** - the two CSV blocks below are the exact text
`sge/tests/integration-test6.rs` asserts a snapshot writes, in the test
`database_types_yt_queue_and_new_roles`, section `snapshot_types`: it creates
two tables covering eleven PostgreSQL types, nullable and not, inserts a row of
values and a row of nulls, runs a real snapshot against a live PostgreSQL and
compares the generated CSV with those strings. `cargo test` runs that file in
CI under `sge/.github/workflows/coverage.yml` and `e2e.yml`, each integration
test on a throwaway PostgreSQL it starts itself; sge's `e2e` run `46928947673`
of 2026-12-02 passed, 51 assertions and none failed. The load side is read off
`sge/src/dbm_etl.rs` and is **shipped** source, not output. The two schema
files, the two CSVs, `extra.sql` and `run.sh` are written for the book and were
**not run**: they show no output, and the claims they would settle are marked
**derived** where they appear.
**Requires:** nothing to read the cited assertions. To run the test, the `sge`
repository, a Rust toolchain and the PostgreSQL *server* binaries. For
`run.sh`, `psql`, the `sge` binary, a database you may create the schema `nul`
in, and the four connection lines of `sge.cfg`. No cluster, no container
runtime.

**Chapter:** 2.07, *Dictionaries and built-in ETL*
**Supports:** the section *Four spellings of NULL, and everything else goes in
raw* - the four spellings on a nullable text column, the two shorter rules
outside that case, and the round trip that stops working on a `date` and a
`timestamptz`. It adds one finding the chapter does not carry: the escape ladder
has three rungs and no top, so a value that is already an escape of an escape
loses a backslash on every round trip.

## What it shows

Why four spellings exist at all is one sentence: CSV has no way to tell a SQL
NULL from a zero-length string, and `where c is null` and `where c = ''` are
different questions. The ambiguity is real only in one place - a nullable text
column - and that is the only place the spellings apply.

**The extract side, asserted against a live database.** The test's first table
is eleven nullable columns, `i2 i4 i8 f4 f8 b d t ts tz s`; the second is ten
`NOT NULL` ones. The snapshot writes:

```
i2,i4,i8,f4,f8,b,d,t,ts,tz,s
2,4,8,1.5,2.25,true,2026-10-20,12:30:05,2026-10-20 12:30:05,2026-10-20 12:30:05 UTC,\NULL
,,,,,,,,,,NULL
```

and, for the `NOT NULL` table:

```
i2,i8,f4,f8,b,d,t,ts,tz,s
2,8,1.5,2.25,false,2026-10-20,12:30:05,2026-10-20 12:30:05,2026-10-20 12:30:05 UTC,y
```

Read the last column of the first file twice. The row of values holds the
four-character *text* `NULL`, and it comes out as `\NULL`. The row of nulls
holds a SQL NULL, and it comes out as `NULL`. Ten commas and nothing between
them is how the same SQL NULL is written in the ten columns that are not text:
there is no ambiguity to resolve there, so there is no spelling.

**The four spellings, and the two shorter rules.** `unesc_null` is four lines
and decides the whole table (**shipped**, `sge/src/dbm_etl.rs`):

```rust
match input.as_str() {
    NULL => None,                        // "NULL"
    NULL1 => Some(NULL.to_string()),     // "\NULL"  -> the text NULL
    NULL2 => Some(NULL1.to_string()),    // "\\NULL" -> the text \NULL
    _ => Some(input)
}
```

| in the CSV | in a nullable text column | in any other nullable column | in a `NOT NULL` text column |
|---|---|---|---|
| empty field | the empty string | SQL NULL | the empty string |
| `NULL` | SQL NULL | `NULL` appended bare | the text `NULL` |
| `\NULL` | the text `NULL` | `\NULL` appended bare | the text `\NULL` |
| `\\NULL` | the text `\NULL` | `\\NULL` appended bare | the text `\\NULL` |

The second column is `unesc_null`; the third and fourth are the two branches
that never reach it. Which column of the table a given CSV field lands in is
decided by `is_str_escapable`, which is a substring test on the column's
declared type for `text` or `char`, and by the column's nullability
(**shipped**, `EtlComposer::new` builds `hidx_null_str`, `hidx_null_clmn` and
`hidx_str_clmn` from the database's catalogue and from the declaration).

A `NOT NULL` text column is in `hidx_str_clmn` and not in `hidx_null_str`, so
its value is quoted and never unescaped: the word `NULL` goes in as literal
text, which is right, because the column cannot hold anything else. The extract
side matches it - `as_string`'s non-nullable branch returns the string as it
stands - so `NULL` in a `NOT NULL` text column round-trips through the bare
word.

**Where it stops working, and it is two types wide.** Whether a value is quoted
is decided by the same substring test and by nothing else, so a `date`, `time`,
`timestamp`, `timestamptz`, `uuid` or `jsonb` value is appended to the statement
bare. Feed the asserted row above back through the load path and the two
columns the extract wrote most carefully are the two that break:

```sql
-- d is a date, tz a timestamptz; neither type's name contains text or char
INSERT INTO nul.stamps (d, tz) VALUES (2026-10-20, 2026-10-20 12:30:05 UTC)
```

`2026-10-20` is not a date literal there, it is subtraction: it evaluates to
the integer 1996, which a `date` column will not take. `2026-10-20 12:30:05 UTC`
does not parse at all. Both ends of the statement are wrong and neither is wrong
quietly - the migration stops - but the file that produced them is a file the
product itself wrote, and nothing between the two passes says so. This is
**derived**: a read of the load path against a tested extract, not a run of the
round trip. `run.sh` is the run that would settle it, and `S1_0__stamps.yaml`
with `D1__stamps.csv` - whose single row is the tested extract's own four
timestamp fields, copied out of the assertion above - is what it would settle it
with.

The project has the function that would decide this correctly. `is_quoted`
takes a PostgreSQL type and answers for everything except the five numeric
ones; it carries `#[allow(dead_code)]`, it is covered by a named unit test -
`numbers_are_written_bare_and_the_rest_quoted` (**tested**) - and nothing in the
crate calls it. Beside it in the same file stands the project's own marker,
`# todo add extended CSV format` in `sge/src/i18n/en_clc.yaml`.

**And the ladder has no top.** Three rungs go up and three come down, and for
everything a CSV can express they match exactly: load a file and snapshot it
back and all four spellings return as themselves. One value is outside that,
and only a SQL script can put it there. `as_string` maps the text `NULL` to
`\NULL` and the text `\NULL` to `\\NULL`, and anything else - the six-character
text `\\NULL` included - through unchanged; `unesc_null` maps a CSV `\\NULL`
down to the five-character `\NULL`. So a row whose text is the six characters
`\\NULL` extracts as `\\NULL` and loads back as `\NULL`: one backslash gone,
silently, with no error and nothing in the log. After that it is stable, so this
is a single quiet loss on the first snapshot-and-reload rather than a
degradation that repeats. **Derived**, from the two functions read against each
other; no test covers that value in either direction, and the chapter's table
stops at the rung below it. `extra.sql` is the insert that creates it, because
no CSV field can.

**One thing that is not a spelling problem but arrives with one.** The author's
article names two cases a nullability change creates, and nothing in the code
converts or warns (**design**,
`cap/p4old/07-etl-extract-transform-load.md` section 1.1): a CSV holding the
word `NULL` loaded into a column that has just become nullable arrives as a SQL
NULL, and into one that has just become `NOT NULL` arrives as the literal text.
The same file, the same word, two meanings decided by a column constraint that
changed in the same migration.

## How to run it

The assertions, from the `sge` repository root:

```sh
cargo test --test integration-test6
cargo test numbers_are_written_bare_and_the_rest_quoted
```

The first starts its own PostgreSQL and asserts the two CSV blocks above among
other things; `SGE_IT=ignore cargo test` skips it. The second is a unit test and
needs nothing.

The round trip, which is what is not run:

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema nul cascade'
rm -rf out
```

`run.sh` is five steps.

1. Migrate `S1_0__spellings.yaml` with `D1__spellings.csv`: the four spellings
   against one nullable text column, one `NOT NULL` text column and one
   nullable `int`.
2. Read the table with `is null` beside the value, so the SQL NULL and the text
   that spells one are told apart in the output rather than in the reader's
   head.
3. Snapshot the table back out and diff the result against the input file. The
   four spellings are expected to survive; the `int` column's is not.
4. `psql -f extra.sql`, which inserts the one value no CSV field can express,
   then snapshot again and diff the two snapshots.
5. Migrate `S1_0__stamps.yaml`, whose data file is the four timestamp fields
   exactly as the tested extract writes them: first as a dry run writing the
   generated statement to a file, then for real. The second half is the step
   expected to fail.

## What to look for when `run.sh` is run

- **The diff after step 3, on the nullable text column: no lines at all.** All
  four spellings load and extract back as themselves. That is the subsystem
  working, and it is the only column in the table where the question arises.
- **The `int` column in the same diff: one line.** Row 2's field is the word
  `NULL`, which goes in as the bare null literal and comes back as an empty
  field, exactly like row 1's empty field did. Two CSV spellings, one result,
  and nothing afterwards can tell which was written.
- **The `NOT NULL` text column: no lines either, and its row 2 reads `NULL`.**
  The bare word is the literal text there, going both ways, because the column
  cannot hold anything else.
- **Step 4's two lengths, from the same six characters.** `extra.sql` writes
  `\\NULL` into both text columns. After the snapshot and the reload, the
  nullable one is five characters and the `NOT NULL` one is still six: the first
  went through `unesc_null` and the second never does. One value, one file, two
  outcomes decided by a constraint. That is the ladder's missing rung, and it is
  the one thing here that needs a hand-written insert to reach.
- **`stamps.out.sql` from step 5's dry run, before the error.** Read the
  `VALUES` list: four fields the extract wrote with care, appended with no
  quotes at all. That file is the finding; the failure after it is only its
  consequence.
- **Step 5's error, and which statement it names.** The expectation is
  PostgreSQL's own message, forwarded with its SQLSTATE: a syntax error on the
  `timestamptz` field, or a type error on the `date` one, whichever the server
  reaches first. If step 5 succeeds, the quoting decision has been changed since
  this was written and the chapter's whole account of it needs rewriting rather
  than correcting, which would be the most valuable thing anybody could find in
  this directory.
- **The `D` rows between steps.** `run.sh` deletes them before each migration,
  because a data file whose checksum matches the one the history holds is
  skipped unopened (`etl.unchanged`). Without that reset, steps 4 and 5 would be
  no-ops and the whole directory would read as a bug in the spellings.

## What it cannot show

- **The load side is not run anywhere.** What is **tested** here is the extract
  side, across eleven types, nullable and not. Every claim about what a CSV
  field becomes is a read of `unesc_null`, `is_str_escapable` and `build`, and
  the only end-to-end load evidence in either repository is the one worked case
  `ex/p2/07-load-end-to-end/` walks - which happens to exercise two of these
  spellings and none of the types that break.
- **No `uuid` and no `jsonb`.** The chapter names six types whose values go in
  bare and the tested extract covers four of them. That `uuid` and `jsonb`
  behave the same way follows from the same substring test (**derived**) and
  nothing here exercises it.
- **Nothing here is about size.** The spellings cost a lookup per field. No
  figure for a large file appears in this directory, and the project publishes
  none.
- **The nullability-conversion cases are the article's, not a run.** They are
  **design** and are quoted as such; neither repository has a test that changes
  a column's nullability and loads a `NULL` through it.
- **No masking.** Transform on extract is an open entry in `sge/TODO.md` and
  transform on load is a `# todo` line beside `--etl`. A hand-written view is
  the whole transform surface, and chapter 09 owns the extract side.
- **No cluster.** Nothing about the spellings changes with a cluster, and no
  source says otherwise, which is itself only a reading.

## Source

`sge/tests/integration-test6.rs`, `snapshot_types` - the two tables, the eleven
types, the two inserts, the real snapshot and the two `assert_eq!` strings
quoted above verbatim; `sge/tests/postgres.sh` and `sge/tests/README.md` for the
throwaway PostgreSQL it runs on; `sge/.github/workflows/coverage.yml` and
`e2e.yml` for the `cargo test` that runs it in CI, with sge's `e2e` run
`46928947673` of 2026-12-02 as the run it passed in. Nothing in E1 round-trips
a spelling through load as well as extract, so the load direction stays a
source read and the class rests on the extract side.

`sge/src/dbm_etl.rs` - the three constants `NULL`, `NULL1`, `NULL2`;
`unesc_null` for the load direction and `as_string` for the extract direction,
including its nullable and non-nullable branches and the empty string it writes
for a null in each non-text type; `is_str_escapable` for the substring test on
`text` and `char`; `is_quoted` with its `#[allow(dead_code)]` and its named test
`numbers_are_written_bare_and_the_rest_quoted`; `EtlComposer::new` for
`hidx_null_str`, `hidx_null_clmn` and `hidx_str_clmn` built from the database's
catalogue and the declaration's columns; `build`, `escp_append`, `IS_NULL` and
`SETE_NULL` for the four branches a field takes on its way into a statement;
the `etl.unchanged` checksum skip. `sge/src/i18n/en_clc.yaml` for
`# todo add extended CSV format`, and `sge/TODO.md` for the open masking entry.

`cap/p4old/07-etl-extract-transform-load.md` section 1.1 - the author's reason
for the spellings, the three escape levels in his own words, and the two
nullability-conversion cases. **Design** position and worked practice, undated,
carrying no measurement, and naming the tool by its former name.

Chapter 2.07 for the argument; `ex/p2/07-load-end-to-end/` for two of these
spellings surviving a real two-version migration;
`ex/p2/08-snapshot-data-round-trip/` for the extract side as chapter 2.08 uses
it; `ex/p2/07-five-rules/` for which rule reads the file at all.
