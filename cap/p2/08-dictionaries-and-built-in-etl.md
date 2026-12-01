---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "08"
order: 208
title: "Dictionaries and built-in ETL"
permalink: /cap/2/08-dictionaries-and-built-in-etl/
---

# 08. Dictionaries and built-in ETL

> A dictionary is reference data the application reads and does not write: tax
> bands, country codes, rate cards, the rows a new column's default has to point
> at. This subsystem does not treat them as data to load afterwards. A table
> declaration names a CSV file, and the rows arrive in the same pass, the same
> transaction and the same history as the DDL that created the table. This
> chapter publishes what that buys and what it costs: five rules, the search
> path for the file, the two statements a row can become, the four spellings a
> CSV needs because it cannot tell NULL from the empty string, and the one rule
> that deletes. It also records that the four example directories the part's
> plan names as its source declare a key the shipped parser does not read, and
> that four documented behaviours are contradicted by the code.

## A dictionary is a table whose rows are part of the schema

The declaration is one line beside the column list:

```yaml
- table:
    tableName: test_ref_table
    columns: [ { column: { name: id, type: serial } },
               { column: { name: test, type: varchar(20) } } ]
    data_file: D1__test_ref.csv
```

The consequence is the category claim in the title: the rows are not a load
step that follows the migration, they are part of what the migration deploys.
They are versioned with the file that declares them, they run inside the
deploy's transaction, they are recorded in the same history table as every
script, and a later run skips them by the same checksum logic that skips an
unchanged script. `sge`'s own feature list calls it "simple ETL for extraction
on snapshot and load data on migration", and simple is doing real work in that
sentence: this is **shipped** behaviour, and its shape is a table declaration
rather than a loader.

The three letters split unevenly: extract is a side effect of a schema snapshot,
transform is a view you write yourself, and load is the only one that is a pass
of its own, at the end of each YAML file's migration, governed by `--etl`.

Where the line falls - which reference tables belong in a declaration and which
belong in a versioned script or an external loader - no document in the project
draws. What it does state precisely is what each rule guarantees, what statement
each generates and where each breaks, which is enough to put a table on one side
of that line.

## The field is `data_file`, not `etl: file:`

The shipped parser reads one key. A table's declaration is read from
`input["data_file"]` and nothing else, and the vendored YAML validator refuses a
table key the format definition does not declare, by name, with `SG-E009` -
which a named unit test covers. The format definition does carry an `etl` object
with a `file` string inside it, but as an orphan: no table refers to it, and
`data_file` is the key in the table's own list.

The older spelling survives in three places that matter. All four example
directories the part's plan names as this chapter's main source -
`sge/examples/etl`, `s1etl`, `s2etl` and `s3etl` - declare `etl:` with a `file:`
under it; so does the tool's own help, which describes the load as reading "the
CSV file name set on 'table.etl.file' field in YAML schema file"; so does the
author's ETL article, four times. The live fixtures carry the current key, in
`sge/tests/test_scen/case2/S1_2__schema.yaml` and
`schema_guard/tests/example.yaml`.

So `data_file` is the shipped name and `etl: file:` was the designed one, as was
`--snapshot-data` where the shipped flag is `--snapshot_data`. That `data_file`
is read is **shipped** and **tested**; that the four directories would now be
refused at schema load is **derived**, from reading the parser, the validator
and its test together, and no recorded run settles it. One command would:
`sge/test-all.sh` walks every directory under `examples/` that has a `test.sh`
and runs it. No workflow calls that script - the six in the repository are apt,
audit, coverage, sbom, scout and trivy - so whether the four directories pass
today is unknown.

*Example: `ex/p2/08-data-file-or-etl/`.*

## Five rules, and the list of tables that narrows them

`--etl` takes one of five values and defaults to `apply`.

| rule | what it does |
|---|---|
| `apply` | insert a row the table does not have by its key; leave the rest |
| `force` | insert, or update the row the key already matches |
| `clean` | `force`, then delete every row whose key the file does not carry |
| `ignore` | a missing data file is not a failure; otherwise `apply` |
| `skip` | no load at all |

The value is parsed case-insensitively and an unrecognised one silently becomes
`apply` rather than an error, which is **tested** by name: a typo in a config
file does not stop a migration, it loads with the mildest rule.

`--snapshot_data` narrows the chosen rule. It is primarily the list of tables to
extract on a snapshot, and on a load it doubles as the scope of `force` and
`clean`: the tables it names get the rule, and every other table with a
`data_file` falls back to `apply`. The log says so for each table it declines -
"is not set for table ... so 'apply' is used instead". That list is all that
stands between cleaning one dictionary and cleaning every dictionary in the
file, and it does not work the way the help describes; the concessions settle
that.

## Where the loader looks, and in what order it loads

A `data_file` is a relative name, and what it is relative to is the question a
first load actually fails on. Four branches, in order: `--snapshot_to` when it
names a directory; the directory of the file `--snapshot_to` names, when it
names a file; `--source_dir`, when `--snapshot_to` is unset; and `./` when
neither is set. All four are **shipped** and covered by one named unit test.

The help states two of them: "Files will be searched at '--snapshot_to', or at
'--source_dir', if '--snapshot_to' is not set." The file-versus-directory branch
is documented nowhere, and it is the one that surprises people, because
`--snapshot_to=out/snap.yaml` silently makes `out/` the data directory. The
directory of the YAML file itself is never consulted: move a schema file into
`src/` and leave its CSVs where they were, and the load fails although nothing
in the YAML changed. The author's ETL article sets this out as a matrix of three
layouts against the five rules, and that matrix is **design** intent - nobody
has executed it, and two of its cells are contradicted by the shipped code.

Order follows. A data file may carry a `D<n>__` prefix, and the help is explicit
that the number is an insertion order and "not a deployment target version".
Files sort on three keys in turn: the version parsed from the prefix, then a
weight, then the file name. The weight is the count of the table's columns that
carry a foreign key, and fewer sorts first, so a table that refers to nothing
loads before a table that refers to it. That is the ordering contract,
**shipped** and **tested** by name. Two example directories demonstrate one half
each: `s2etl` gives both files the same `D1__` version and declares a foreign
key, so its expected history shows `D1__test_ref.csv` loading first on weight
alone, while `s3etl` declares the same two tables unrelated and forces the order
with the names instead. The weight is read from the declaration's own columns,
so a foreign key that exists in the database and is absent from the YAML orders
nothing.

*Example: `ex/p2/08-five-rules/`.*

## The statement a row becomes, and the sequence set after it

The CSV must have a header - the help says so, the article twice - and the
reason is structural: the generated column list is built from the header and
from nothing else. Given a header there are two code paths, chosen by whether
any header name is a primary-key column of the table.

With a key in the header, each row becomes an upsert, from the tested statement
text on a two-column key:

```sql
INSERT INTO app.items (id, code, name, note) VALUES (1, 'A', 'O''Brien', '')
  ON CONFLICT (id, code) DO UPDATE SET name='O''Brien', note=''
```

`DO UPDATE SET` is the `force` and `clean` form; `apply` emits `DO NOTHING` and
no assignment list, and the assignments cover the non-key columns of the header
only.

With no key column in the header, each row becomes a guarded insert instead:

```sql
INSERT INTO t (cols) SELECT <values>
  WHERE (SELECT COUNT(*) FROM t WHERE <every column matches>) = 0
```

That is what leaves key generation to PostgreSQL, and it is the point of
`s1etl`, whose CSV has no `id` column although the table declares one as
`serial` and primary key. The guard is a full-row comparison, so "the table does
not have this row" means every column in the file matches, not that a key does.

Then the sequence, after the rows and only if a row loaded. The default of each
key column is read - from the database where it is there, from the declaration
where the column is `serial` - and where that default is a `nextval`, a `setval`
to `coalesce(max(pk), 0)` follows the inserts. All of this is **shipped** and
**tested** by name, statement text included.

The hazard is the column list. Because it comes from the header and nowhere
else, a column that is `NOT NULL` with no default and no header entry is simply
absent from the `INSERT`, and PostgreSQL refuses the statement. The article
states it plainly and the code read agrees; no test covers it, so the claim is
**derived**.

## Four spellings of NULL, and everything else goes in raw

CSV has no way to distinguish a NULL from a zero-length string, and in SQL
`where c is null` and `where c = ''` are different questions with different
answers. The answer here is four spellings, needed only where the ambiguity is
real: a nullable text column.

| in the CSV | in a nullable text column |
|---|---|
| empty field | the empty string |
| `NULL` | SQL NULL |
| `\NULL` | the four-character text `NULL` |
| `\\NULL` | the five-character text `\NULL` |

Outside that case the rules are shorter. In a nullable column that is not text
or char, an empty field is SQL NULL. In a `NOT NULL` text column there is
nothing to escape, so the word `NULL` is stored as literal text. The extract
side is the mirror image, and is **tested** against live PostgreSQL across
eleven column types.

Everything else is appended to the statement as it stands. Whether a value is
quoted is decided by a substring test on the column's declared type for `text`
or `char`, and by nothing else. So an integer goes in bare, which is correct,
and a `date`, `time`, `timestamp`, `uuid` or `jsonb` value goes in bare as well,
which is not. The same extract test records what a snapshot writes for those
columns: `2026-10-20` for a date, `2026-10-20 12:30:05 UTC` for a `timestamptz`.
Fed back through the load path those are appended unquoted, where the first is
an arithmetic expression and the second a syntax error. A function that would
have decided quoting from the PostgreSQL type sits in the same file, tested, and
nothing calls it. This is **derived**, a read of the load path against a tested
extract rather than a run of the round trip, and the standing `# todo add
extended CSV format` is the project's own marker on the spot.

*Example: `ex/p2/08-null-spellings/`.*

## Two versions and one CSV, end to end

One worked case in the repository has a dictionary load, a versioned script and
a snapshot all touching one table, and it is the only end-to-end evidence here.

Version 1.1 creates `test_schema.test_table` from a YAML declaration, and its
versioned script inserts three rows: a SQL NULL, the text `'NULL'`, and
`'third'`. Version 1.2 adds `data_file: D1__test.csv` to the same declaration,
where that CSV is one row with an explicit key - `id,test` then `4,4444` - and
its own versioned script inserts a fifth row, `'extra'`. The second table in
that file is declared with a CSV whose header is `test` alone, no key column, so
one run exercises both statement paths. Re-snapshotting afterwards produces the
fixture the test compares against:

```
id,test,tr
1,NULL,
2,\NULL,
3,third,
4,4444,
5,extra,
```

Every line of that is the previous two sections at work. Row 1 went in as a SQL
NULL and comes back as `NULL`; row 2 went in as the text `NULL` and comes back
escaped as `\NULL`; row 4 came from the CSV, row 5 from the versioned script
after it; and the trailing comma is the nullable `int` column `tr`, empty rather
than spelled.

This is **tested** rather than illustrated: one integration test walks the three
case directories in order against a live PostgreSQL, snapshots the result, diffs
both generated CSVs against their expected files, then re-migrates the last case
to exercise the unchanged-checksum path. It exercises `apply` only: neither
`force` nor `clean` has an end-to-end test against a database anywhere.

*Example: `ex/p2/08-load-end-to-end/`.*

## `clean` deletes by the keys the file holds, and nothing else does

Chapter 05 is the chapter on what the generator refuses to do, and its headline
is that it does not emit `DROP`. `--etl=clean` is the exception on the data
side, and the author's article opens that section with the warning. After the
inserts for a file have run, and only if the rule is `clean` and the table is in
scope, one statement follows:

```sql
DELETE FROM t WHERE (pk) NOT IN (<every key the file carries>)
```

A single-column key is written bare, a composite key bracketed on both sides.
The key list accumulates row by row as the file is read, so what survives is
exactly what the file named; the tested assertion on a two-column key is the
pair list `(1, 'A'), (2, 'B')`. If the header carries no key column there is
nothing to build the list from, so the delete is not emitted and a warning is
logged instead: `--etl=clean is not allowed for table X: it has no primary key`.
The statement text is **tested**; what is not tested is the statement running
against a database.

So `clean` means match the file, not match the intent: a row an operator added
by hand with a key the file does not list is removed without ceremony, which is
right for a dictionary and wrong for anything a human writes to. Its scope also
does not work as documented - the first concession below.

*Example: `ex/p2/08-clean/`.*

## Extract is a SELECT; the transform is a view

The extract side is one statement per table. `--snapshot_data=schema.table` runs
`select * from schema.table`; append a colon and a view name and it runs
`select * from <view>` instead. The result's own column names become the CSV
header, and the file is written under the table's name as
`D<n>__<schema>_<table>.csv`. Chapter 09 owns snapshots and their numbering.

That is the entire transform surface: whatever SQL you are willing to put in a
view, and a hand-written view is accordingly the only masking this subsystem
has. The contract on it is stated in the article - its field names must match
the table's, and it may not carry a field the table lacks - and the code
enforces exactly that half, ending the extract with `SGE-E401`. The other
direction is not enforced: a view narrower than the table extracts cleanly and
writes a CSV whose header is missing columns, which is the `NOT NULL` hazard
above waiting for the next load. That asymmetry is **derived**, neither
documented nor tested.

## A load is remembered by its file name

A successful load writes one history row per data file: `source_type` of `D`,
the file name as `source`, its checksum, and a `times` counter that increments
on each later run. On the next migration the checksum is compared first and an
unchanged file is skipped before it is opened. That is the economy the script
types get, and it has a cost the author states in his own words and the code
confirms: an unchanged file is never read, so the loader never compares the file
to the table. A row somebody edited in the database by hand stays edited, and
nothing notices, until the file changes.

The keying is not what the other source types use. Every other type is matched
on target, source type and version together; a `D` row is matched on `source`
alone, so the file's name is its whole identity. Inside one database with its
history beside it that is invisible, but with a shared log database or an
explicit target, two databases loading a file of the same name meet on one row.
What that means while a cluster's nodes are mixed is addressed by no source: it
belongs to chapter 13 and to the reserved compatibility chapter. Worth noting
alongside: the `source_type` column's own description, carried into every
database, lists `P`, `S`, `V`, `R` and `A` and never mentions `D`.

A load is also subject to the same dry run as a script, counted by key and
reported as uncounted rather than guessed where the database did not answer.
**Shipped** and **tested**; chapter 11 is the plan in full.

## What the loader will not do

Five items, each from the project's own gap lists rather than from inspection.

| absent | the project's own record of it |
|---|---|
| masking on extract | an open entry: a rules file mapping `schema.table.column` to a rule, applied as rows leave the database. **Not built** |
| transform on load | a `# todo` line beside `--etl`: an obfuscation rules file, or a script to call. **Not built** |
| table patterns for `--snapshot_data` | the help says a wildcard "is not supported yet"; today any `*` ends in `SGE-E403`. **Not built** |
| an extended CSV format | the `# todo` line beside the one above, and the NULL section is where it would land. **Not built** |
| NULL conversion when a column changes nullability | the article's two cases: the text `NULL` into a column that has just become nullable arrives as SQL NULL, and into one that has just become `NOT NULL` as literal text. Nothing converts and nothing warns |

The second row is worth one sentence more, because the reason it is on the list
is not masking for its own sake. The author's position on schema rollback is
that a rollback script on production is not worth testing properly and a
backup-deploy-restore drill is worth more; off production, the standing
substitute is a regular pushback of schema and data from production into test
and development, cleaned and obfuscated. Obfuscation on load is the missing half
of that drill - a **design** position, not a feature.

## Where the argument fails

Four places, and all four are reads of the shipped source rather than runs, so
each is a claim about what the code says and not about what a cluster did.

**`clean` and `force` without `--snapshot_data` degrade to `apply`.** The
collection pass does set the force flag for every table when the list is empty,
which is what the help and the article both describe. The statement composer
then computes its own update flag as "forced *and* the table is in the list",
and an empty list contains nothing, so the flag comes out false, `ON CONFLICT`
emits `DO NOTHING`, and because the delete is gated on the same flag the clean
does not run either. The article's first matrix states the opposite outcome for
every table, which makes this a **design** position contradicted by shipped code
rather than an undocumented corner.

**A table listed without its schema loses its rule.** The two sides of the
decision disagree about the name. The collection pass matches a bare table name
against any schema on purpose, and a tested assertion covers it; the composer
looks the table up as `schema.table`. So a table written as `items` rather than
`app.items` passes the first check, fails the second and loads with `apply`, and
the composer's own unit test uses the qualified form.

**`ignore` on a missing file abandons the whole pass.** The rule is documented
per table - the log message is "table X: no file Y, ignored", singular - and the
collection loop returns from the entire ETL pass at the first missing file
instead, so nothing loads, including the tables whose files were present. The
article's third case asserts the per-table outcome, and `examples/etl` requires
it: that directory's first step runs `--etl=ignore` with one of three declared
CSVs absent, and its expected result needs the other two to have loaded. Two
witnesses to one intended behaviour, and the shipped arm does not produce it.
For every other rule a missing file is a hard error raised in the same loop
before any statement runs, so one absent file means nothing loads rather than a
partial load: the better failure, documented nowhere.

**The load runs inside the deploy's transaction, and no source states a size at
which that is wrong.** The ETL pass sits inside the schema deploy's transaction
unless `schema_transaction=table` or a retry run breaks it per table, which is
right for a dictionary of a few hundred rows and an open question for one of a
few million. The project publishes no rows-per-second, no file-size ceiling and
no transaction-size guidance, so there is no figure to put on it.

## What follows

Chapter 09 takes the extract path from here and makes it its subject: YAML
snapshots, cross-environment comparison, the generated file numbering, and the
catalog limits that bound all of it. One loose end goes with it. A snapshot
writes `data_file` with the directory included, as the dump fixtures show, while
the load path prepends its configured directory to whatever the declaration
holds, so re-migrating a schema a snapshot produced is a path joined twice.
Readable in the source, asserted by no test, documented nowhere.

Chapter 05 is what the generator refuses to do, where `clean` belongs in the
larger argument about generated SQL that destroys, and chapter 11 is the dry run
that consumes the plan a load contributes to. The question this chapter leaves
open - what a dictionary load means while a cluster's nodes are on two schema
versions, given that a data file's history row is keyed by its name alone - goes
to chapter 13 and to the reserved compatibility chapter. The cluster
integration's own documentation mentions ETL, CSV and dictionaries nowhere, so
an answer written here would be an invention.

## Examples

Five directories, none written yet, and `ex/README.md` defines the classes they
will declare. Four can be **Verified** from the repository's own fixtures.

- `ex/p2/08-data-file-or-etl/` - the key-name question settled by running it:
  `sge/test-all.sh` over the four named example directories as they ship, then
  over a copy with `etl: {file: ...}` rewritten to `data_file:`.
- `ex/p2/08-five-rules/` - the article's directory matrix executed: two tables
  with CSVs, three layouts of YAML against data, five values of `--etl`, with
  and without `--snapshot_data`, each cell recorded as what happened rather than
  what was intended.
- `ex/p2/08-null-spellings/` - the four spellings round-tripped through extract
  and load on a nullable text column, and the same round trip on a `date` and a
  `timestamptz` column, which is where it stops working.
- `ex/p2/08-load-end-to-end/` - the two-version worked case from
  `tests/test_scen/case1` and `case2`, walked by hand with the history table
  after each step, so the checksum skip on a second run is visible.
- `ex/p2/08-clean/` - the destructive rule: a dictionary with a row added by
  hand, `--etl=clean` with the table named and then without it, the dry run's
  generated SQL beside what the row count did.

## Sources

Project material:

- `sge/src/dbm_etl.rs`, 1,491 lines read entire - the five rules, the directory
  resolution, the file ordering and its weight, the two insert statements, the
  sequence, the four NULL spellings and the quoting test, the clean delete, the
  extract loop, and the unit tests named through this chapter.
  `sge/src/dbm_digest.rs` for the data-file step of a plan and its named test.
- `sge/version.md` line 1, release 2.6.0 of 2026-12-01, and `sge/README.md` -
  the feature list's description of the ETL and both restriction notices.
- `sge/src/i18n/en_clc.yaml` - the `--etl` and `--snapshot_data` help text, the
  three-table worked example, the "not supported yet" on wildcards and the two
  `# todo` lines. `sge/locales/etl.yml` for the messages quoted, `sge/TODO.md`
  for the open entries on table patterns and on masking.
- `sge/src/dbm_log.rs` and `sge/src/hl_table.yaml` - the history row for a data
  file, the match on `source` alone for a `D` row, and the `source_type`
  description that lists P, S, V, R and A without D.
- `sge/tests/integration-test4.rs` with `sge/tests/test_scen/case1` and `case2`
  - the only end-to-end run. `sge/tests/integration-test6.rs` for the per-type
  extract assertions on eleven PostgreSQL types, nullable and not.
  `sge/examples/etl`, `s1etl`, `s2etl`, `s3etl` and `sge/test-all.sh` for the
  four worked directories, their expected files, and the script that would run
  them; all four declare `etl: file:`.
- `schema_guard/src/table.rs`, `src/schema.yaml`, `src/yaml_validator/utils.rs`
  and the named test in `src/lib.rs` - the `data_file` key, the orphan `etl`
  definition, and the refusal of an undeclared table key.
- `cap/p4old/07-etl-extract-transform-load.md`, 9.9 K, the author's ETL article
  - the E/T/L split, the reason for the four NULL spellings, the two
  nullability-conversion cases, the warning on `clean`, the view's field-name
  contract, the cost of the checksum skip, the worked two-version case and the
  three-layout directory matrix. Design position and worked practice, not
  measurement, and it names the tool by its former name. Article 03's closing
  section for the position on schema rollback behind the obfuscate-on-load
  entry.
- `yt-cluster/sge_worker.md` - read for this chapter and carrying nothing: no
  mention of ETL, CSV or dictionaries anywhere in the file.

To verify before publication: whether the four example directories pass as they
ship, which one run of `sge/test-all.sh` settles along with whether `etl: file:`
is accepted anywhere; whether the three-layout, five-rule matrix behaves as the
article states; whether the three source-read concessions are defects to fix or
decisions to document; and whether a `D` entry belongs in the history table's
`source_type` description, which today documents five of the six types the tool
writes.

<!-- nav -->
*[&larr; 2.07 Table templates and custom SQL in a schema](07-table-templates-and-custom-sql-in-a-schema.md) &middot; [up: Part 2](00-part.md) &middot; [2.09 Dump, compare, reverse engineer &rarr;](09-dump-compare-reverse-engineer.md)*
<!-- /nav -->
