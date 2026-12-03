# 07-load-end-to-end - two versions, one CSV, five rows

**Class: Verified** - the two CSV blocks below are not written for the book.
They are the fixtures `sge/tests/test_scen/case2/D2__test_schema_test_table.csv`
and `D2__test_schema_test_ref_table.csv`, which `sge/tests/integration-test4.rs`
(test `migration_tests4`) re-snapshots out of a live PostgreSQL and diffs
against on every run, and `cargo test` runs that file in CI under
`sge/.github/workflows/coverage.yml` and `e2e.yml`, whose run `46928947673` of
2026-12-02 passed with 51 assertions and none failed. The schema files, the input
CSVs and the SQL scripts quoted are the repository's own, read as they stand.
`walk.sh` and `history.sql` are written for the book and were **not run**: the
history table they print appears nowhere below.
**Requires:** nothing to read the cited fixtures and assertions. To run the test
itself, the `sge` repository, a Rust toolchain and the PostgreSQL *server*
binaries - each integration test runs `initdb` for a throwaway instance of its
own (`sge/tests/postgres.sh`, `sge/tests/README.md`). For `walk.sh`, `psql`, the
`sge` binary and a database you may create `test_schema` in. No cluster, no
container runtime.

**Chapter:** 2.07, *Dictionaries and built-in ETL*
**Supports:** the section *Two versions and one CSV, end to end* - and, with it,
the two statement paths, the sequence that follows the rows, and the history row
a load is remembered by.

## What it shows

One table, two migrations, three sources of rows, and a snapshot that reads the
result back. It is the only end-to-end evidence in either repository that a
dictionary load works at all, and it covers the `apply` rule only.

**Version 1 is the table and a versioned script.**
`tests/test_scen/case1/S1__schema.yaml` declares `test_schema.test_table` with
`id serial` as primary key and `test varchar(250)`, no data file. Its versioned
script puts three rows in (**shipped**, `case1/V1_1__sample_ddl.sql`):

```sql
insert into test_schema.test_table (test) values (NULL);
insert into test_schema.test_table (test) values ('NULL');
insert into test_schema.test_table (test) values ('third');
```

A SQL NULL, the four-character text `NULL`, and a word. Those three rows exist
before any CSV is read, which is what makes the snapshot at the end a test of
the NULL spellings rather than of the loader alone.

**Version 2 adds a column, a dictionary and a second table.**
`case2/S1_2__schema.yaml` re-declares `test_table` with one column, `tr int`
carrying a foreign key to `test_ref_table`, and adds the line this chapter is
about:

```yaml
          data_file: D1__test.csv
```

and declares `test_ref_table` - `id serial` primary key, `test varchar(20)` -
with `data_file: D1__test_ref.csv`. Both files are version `D1`, so the order
between them is decided by the weight: `test_table`'s declaration has one
foreign-key column and `test_ref_table`'s has none, fewer first, so the
reference table loads first (**shipped** and **tested** by name,
`data_files_load_by_version_then_by_their_foreign_keys` in
`sge/src/dbm_etl.rs`). `ex/p2/07-five-rules/` has the ordering in full.

**The two files take the two statement paths, in one pass.**
`case2/D1__test.csv` is a header and one row:

```
id,test
4,4444
```

`id` is a primary key of `test_table` in the database, so the header has a key
in it and each row becomes an upsert. `case2/D1__test_ref.csv` has no key
column at all:

```
test
111
NULL
'NULL'
4444
```

so each of its rows becomes a guarded insert instead, and PostgreSQL generates
the key. The two statements the composer builds for the first row of each are,
read off `insert_statement_pk` and `insert_statement_nopk` (**derived** - the
templates and the column sets are **shipped**, and this test asserts the rows
that came out, not the text that went in):

```sql
INSERT INTO test_schema.test_table (id, test) VALUES (4, '4444')
  ON CONFLICT (id) DO NOTHING
INSERT INTO test_schema.test_ref_table (test) SELECT '111'
  WHERE (SELECT COUNT(*) FROM test_schema.test_ref_table WHERE test='111') = 0
```

`DO NOTHING` and no assignment list, because the rule is the default `apply`.
Note that `test_table`'s declaration in version 2 names only `tr`: the primary
key `id` and the column `test` come from the database's catalogue, not from the
YAML, which is the point of the CI test named
`the_databases_columns_shape_the_statements`.

**Then the versioned script of version 2, and the sequence is why it works.**
`case2/V1_2__sample_ddl.sql` inserts one more row into each table without an
`id`. The data load runs at the end of the schema deploy for a version, before
that version's versioned scripts (**shipped**, `sge/src/lib.rs`: the ETL
`deploy_all` is the last step of `deploy_all_schemas`, and `deploy_all_files`
follows it). So by the time the script runs, `test_table` holds a row with
`id = 4` that the sequence never issued. The loader has set the sequence from
`coalesce(max(pk), 0)` after the rows (**shipped**, `build_sequence`), so the
script's insert gets 5. Had it not, the insert would have asked for 4 and the
migration would have died on the primary key.

**And the snapshot reads it all back.** The test re-runs `sge` in snapshot mode
with `--snapshot_data=test_ref_table,test_table --snapshot_version=2` and diffs
the two generated CSVs against these fixtures.

## The fixtures the test diffs against

`tests/test_scen/case2/D2__test_schema_test_table.csv`:

```
id,test,tr
1,NULL,
2,\NULL,
3,third,
4,4444,
5,extra,
```

`tests/test_scen/case2/D2__test_schema_test_ref_table.csv`:

```
id,test
1,111
2,NULL
3,'NULL'
4,4444
5,extra
```

Ten rows, and every line is one of the chapter's claims:

- `1,NULL` - a SQL NULL in a nullable text column extracts as the word `NULL`.
- `2,\NULL` - the text `NULL` extracts escaped, so the two are distinguishable.
- `3,third` - everything else extracts as it stands.
- `4,4444` in the first file - the CSV row, its explicit key honoured.
- `5,extra` in both - the versioned script, after the load, on a sequence the
  loader had just set.
- the trailing comma on every row of the first file - `tr` is a nullable `int`,
  and an empty field is how a SQL NULL in a non-text column is written. Not
  `NULL`: the spelling is only for text.
- `2,NULL` and `3,'NULL'` in the second file - a second, independent round trip
  of the same mechanism, this time from the input CSV rather than from a script.
  Its row `NULL` loaded as a SQL NULL and came back as `NULL`; its row `'NULL'`,
  single quotes included, loaded as the six-character text `'NULL'` - the
  loader doubles the quotes - and came back unchanged.

`ex/p2/07-null-spellings/` is the spellings on their own, with the eleven
column types a second CI test covers.

## How to run it

The test, from the `sge` repository root:

```sh
cargo test --test integration-test4
```

It starts its own PostgreSQL, walks `tests/test_scen/case0`, `case1` and
`case2` in order, compares a schema dump against each case's `test.result`,
snapshots, diffs the two CSVs above, and then re-migrates `case2` to exercise
the unchanged-checksum path. `SGE_IT=ignore cargo test` skips it.

The same three cases by hand, with the history table after each step:

```sh
export SGE_SRC=/path/to/sge           # the repository, for its test_scen cases
$EDITOR sge.cfg                       # the four connection lines
sh walk.sh
psql -c 'drop schema test_schema cascade'
```

`walk.sh` copies each case directory to `work/` before migrating it, so the
repository's fixtures are never written to - the test itself regenerates
`D2__*.csv` and `dump.yaml` in place, which is why those files and their
`.dump` goldens both exist. After each step it runs `history.sql`, which is
three selects: the `D` rows of `sge_history`, the rows of both tables, and
`last_value` of both sequences. It starts at `case1`, where the test starts at
`case0`: `case0` holds no schema file and no script, so migrating it creates the
database and the history table and nothing else, which `--createdb=yes` on the
first step does here instead.

## What to look for

In the fixtures above, which are CI's output:

- **Row 5 in both files.** It is the versioned script's row and it is the
  sequence's receipt. If a change to the loader stopped setting the sequence,
  this is the line that would turn into a duplicate-key failure rather than
  into a wrong number.
- **`1,NULL` against `2,\NULL`.** One backslash is the whole difference between
  a missing value and a value that spells one.
- **The trailing commas.** Two spellings for the same SQL NULL, decided by the
  column's type.

When `walk.sh` is run, which has no output here:

- **The `D` rows after case 2: two of them, `source` holding the bare file
  name.** `D1__test.csv` and `D1__test_ref.csv`, `source_type` of `D`,
  `version` of `1`, `times` at 1. A `D` row is matched on `source` alone, where
  every other source type is matched on target, type and version together
  (**shipped**, `sge/src/dbm_log.rs`), so the file name is the row's whole
  identity.
- **`times` at 2 and the two files unread, after the re-migration.** The second
  run compares the checksum first and logs `etl.unchanged`, so the file is never
  opened. That is the economy, and the cost is in the next item.
- **A row edited by hand, then a re-migration: still edited.** Change `third`
  to something else in the database and migrate `case2` again. Nothing notices,
  because nothing reads the file. The loader compares the file to the table only
  when the file has changed.
- **`sge_history` as case 2's own `A` script prints it.** `case2/after.sql` is
  `select * from sge_history;`, so a CI run does print the history - it is in
  the job's log and in no fixture, which is why `walk.sh` exists.
- **The `data_file` line in the snapshot.** `case2/test.result.dump.yaml`, the
  golden the test compares the snapshot against, holds
  `data_file: ./tests/test_scen/case2/D2__test_schema_test_table.csv` - the
  directory included (**tested**). The load path prepends its own configured
  directory to whatever the declaration holds, so re-migrating a schema a
  snapshot produced joins the path twice. Chapter 09 carries this on.

## What it cannot show

- **`apply` only.** This is the whole end-to-end evidence and it exercises the
  mildest rule. Neither `force` nor `clean` is run against a database by any
  test in either repository; `ex/p2/07-clean/` is where that gap is set out.
- **The history rows are not a fixture.** The test compares a schema dump and
  the two CSVs. Nothing asserts `times`, the checksum, or the `D` row's
  `source`, so the bullets above about the history are **shipped** reads of
  `dbm_log.rs` with a way to see them, not assertions.
- **The statement text is not asserted here.** What this test asserts is the
  rows that resulted. The two statements quoted above are the templates filled
  in by hand; the asserted statement text lives in the unit tests, and
  `ex/p2/07-clean/` reproduces those.
- **One CSV row.** `D1__test.csv` is a single row with an explicit key, so
  nothing here says anything about a file of a few hundred thousand rows inside
  the deploy's transaction. The project publishes no figure for that and the
  chapter says so.
- **No `NOT NULL` hazard.** Every column the two headers leave out is nullable
  or has a default, so the case never meets the column list's one sharp edge: a
  `NOT NULL` column with no default and no header entry is simply absent from
  the `INSERT`, and PostgreSQL refuses it. `ex/p2/04-not-null/` is that one.
- **No cluster.** A dictionary load while a cluster's nodes hold two schema
  versions is addressed by no source; the chapter sends it to chapter 13.

## Source

`sge/tests/integration-test4.rs` - the walk over `test_scen/case0`, `case1`,
`case2`, the `snapshot_data` and `snapshot_version` options it adds for the
third case, and the two `init::diff` calls on the CSVs.
`sge/tests/init/mod.rs` for `dump_db`, `compare_with` and `diff`, and
`sge/tests/postgres.sh` with `sge/tests/README.md` for the throwaway PostgreSQL
each integration test starts.
`sge/.github/workflows/coverage.yml` and `e2e.yml` for the `cargo test` that
runs it in CI, on every push and every pull request, and daily for the second;
sge's `e2e` run `46928947673` of 2026-12-02 for the run it passed in. The walk
below is of `apply` only: `examples/etl`'s `ignore` is the one other rule any
public check puts against a database, and `force` and `clean` have none.

`sge/tests/test_scen/case1/S1__schema.yaml` and `V1_1__sample_ddl.sql`;
`case2/S1_2__schema.yaml`, `D1__test.csv`, `D1__test_ref.csv`,
`V1_2__sample_ddl.sql` and `after.sql`; the fixtures
`case2/D2__test_schema_test_table.csv`,
`case2/D2__test_schema_test_ref_table.csv` and their `.dump` goldens, and
`case2/test.result.dump.yaml` for the snapshot's own `data_file` lines.

`sge/src/dbm_etl.rs` - `EtlComposer::new` for the column sets taken from the
database's catalogue and from the declaration, `insert_statement_pk` and
`insert_statement_nopk` for the two paths, `build_sequence` for the `setval`,
`as_string` and `unesc_null` for the two directions of the NULL spellings, the
`etl.unchanged` checksum skip, and the named tests
`data_files_load_by_version_then_by_their_foreign_keys` and
`the_databases_columns_shape_the_statements`. `sge/src/lib.rs` for the ETL pass
as the last step of a version's schema deploy, before that version's scripts.
`sge/src/dbm_log.rs` for the `D` history row, its match on `source` alone and
`times = times+1`; `sge/src/hl_table.yaml` for the `source_type` description,
which lists P, S, V, R and A and never mentions D. `sge/locales/etl.yml` for
`etl.unchanged`, `etl.loaded` and `etl.nothing_loaded`.

`cap/p4old/07-etl-extract-transform-load.md` section 4 for the author's own
walk through this same two-version case, with the same five rows - **design**
and worked practice, undated, carrying no measurement, and naming the tool by
its former name and the key as `etl: file:`. Chapter 2.07 for the argument,
`ex/p2/07-null-spellings/` for the spellings, `ex/p2/07-five-rules/` for the
rule and the load order, `ex/p2/07-clean/` for the one statement that deletes,
and `ex/p2/02-checksum/` for the checksum skip as chapter 2.02 uses it.
