# 04-clean-load - one DELETE, and the flag that decides which tables get it

**Class: Verified** - the two facts with numbers in them are asserted by unit
tests that run in the product's CI: `sge/src/dbm_etl.rs`, test
`the_databases_columns_shape_the_statements`, for the key set a clean keeps, and
`sge/src/dbm_digest.rs`, test `a_data_files_rows_are_counted_by_key`, for what a
dry run's plan counts. Both are run by `cargo test` under
`sge/.github/workflows/coverage.yml` and `e2e.yml`. The statement template is
read from `sge/src/dbm_etl.rs` and is **shipped** source, not output. The schema
file, the CSVs and `run.sh` are written for the book and were **not run**: they
show no output.
**Requires:** nothing to read the cited assertions. For `run.sh`, `psql` and the
`sge` binary, a database you may create a schema in, and the four connection
lines of `sge.cfg`. No cluster, no container runtime.

**Chapter:** 2.04, *What the generator will not do*
**Supports:** the section *`--etl=clean` is the one generated statement that
deletes rows* - that the claim about structure has exactly one bound in data,
that the clean branch sits outside all four guards and outside fail-fast, and
that its brakes are the operator's.

## What it shows

The chapter's claim about this path is narrow and it is worth keeping narrow.
Everything else in chapter 2.04 is about structure; this is the one generated
statement that touches rows, and it is one statement:

```
DELETE FROM <table> WHERE (<pk columns>) NOT IN (<the file's keys>)
```

built at `sge/src/dbm_etl.rs` in the clean branch of the loader (**shipped**).
The parentheses are conditional - a composite key gets them, a single-column key
does not - which is why this directory declares one table with a two-column key
and one with a single-column key. Nothing else in either repository generates a
`DELETE` against a user table.

**The key list is the file's rows, and it is asserted.** The CI test builds a
composer over a two-row CSV with the primary key `(id, code)` and asserts

```rust
assert_eq!(keep, "(1, 'A'), (2, 'B')", "the keys a clean keeps");
```

(**tested**, `sge/src/dbm_etl.rs`). That is the whole `NOT IN` list for that
file: the clean does not compute what to delete, it computes what to keep and
deletes the complement. A row the file does not mention is outside the list and
goes, which is the same sentence as the chapter's never-drop rule with the sign
reversed.

**The narrowing is a change in the generated SQL, not a setting.** Without
`--snapshot_data` the rule reaches every table with a data file:
`self.tables.is_empty()` is the test, and an empty list means yes to all. With
it, each table is looked up and the ones not named fall back to apply, with the
two log messages `etl.rule_set` and `etl.rule_not_set` saying which is which
(**shipped**). `run.sh` writes both dry runs to files with `--dry_run_to` and
diffs them, so what a reader sees is one `DELETE` disappearing from the
generated script rather than a claim that it would.

**And a dry run does not skip the clean.** The statement is built and handed to
`execute()`, which under `dry_run` stores the text instead of running it
(**shipped**, `sge/src/dbm_etl.rs`, `StatementLog::dry_store`), so the full
statement with its full key list is readable before anything happens. The plan
view counts it as well: the CI test asserts `(inserts, updates, deletes) =
(2, 3, 4)` for a five-row file against a table whose key answers put four rows
outside the list, and asserts that with no answers from the database the delete
is reported as one uncounted statement rather than as a row count (**tested**,
`sge/src/dbm_digest.rs`).

**A fourth brake, and it is not the operator's.** The chapter lists three: the
flag has to be typed, `--snapshot_data` narrows it, and a dry run prints the
statement first. There is a fourth. sge skips a data file whose checksum matches
the one its history holds - the `etl.unchanged` branch (**shipped**,
`sge/src/dbm_etl.rs`) - so a clean run over files that have not changed since
the last successful migration deletes nothing at all. That makes the clean rule
harder to fire by accident than the chapter says, and it also makes this example
easy to write wrongly: a first run that loads the files records them, and every
run after it on the same files is a no-op. `run.sh` creates the schema with
`--etl=skip` for exactly that reason.

## How to run it

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema app cascade'
```

To see the cited assertions instead, from the sge repository root:

```sh
cargo test the_databases_columns_shape_the_statements
cargo test a_data_files_rows_are_counted_by_key
```

Neither needs a database: both are unit tests over a CSV in `./target` and a
hand-built catalogue.

## What to look for

- **The `DELETE` in `clean-both.out.sql`, with its whole key list.** Two rows
  here, so the list is short. On a real file it is one `NOT IN` list per table
  with a row per line of the file, which is what the statement costs and what a
  reader should price before turning the flag on.
- **`(id, code)` parenthesised and `id` not.** Both forms in one run, from the
  same code path.
- **The one line `diff` removes.** That is the narrowing. If both files hold two
  `DELETE`s, `--snapshot_data` did not reach the run - check its spelling
  against the schema-qualified name, which is how `Etl::from` splits it
  (**tested**, `sge/src/dbm_etl.rs`,
  `the_tables_and_where_their_data_goes_read_from_the_configuration`).
- **The counts unmoved after each dry run.** A dry run that deleted something
  would be the finding, not a script failure.
- **`other` at three rows after run 4, not one.** Its own file holds one row and
  the rule for it is apply, so its row is inserted and its two extra rows stay.
  A reader who expected the clean to be global sees the difference here rather
  than in a flag's documentation.
- **`sge_history`'s `D` rows at the end.** Only the file that was actually loaded
  is recorded, which is the fourth brake becoming visible.

## What it cannot show

- **The no-key case is not exercised.** With no primary key the clean warns
  (`etl.clean_no_pk`) and the comparison is on every column of the row rather
  than on a key - a different statement, built from `conditions_all` rather than
  `values_inpk` (**shipped**). Both tables here have a key.
- **It is not run, so the statement's exact text is not shown.** The template is
  quoted from the source above; a format string is not a transcript, and the
  interpolated table name, the key column list and the row values are what a run
  would add.
- **The claim that this is the ONLY deleting statement is a search, not a
  proof.** It rests on reading every `DELETE` in both repositories and finding
  the others to be test fixtures or strings the SQL analyser is asked to parse
  (**derived**). A new path could be added without anything here noticing.
- **The unit test asserts the key set, not the `DELETE`.** That is the chapter's
  own gap and it is still open: no test in either repository asserts the
  generated statement, so what is **tested** is the list and what is **shipped**
  is the template that wraps it.
- **`--etl` is in the command-line help and not in the README.** The chapter says
  the README documents no `--etl` option, which holds for `sge/README.md`;
  `sge help migrate` and `src/i18n/en_clc.yaml` document the flag and all five
  rules, and that help text still names the YAML field as `table.etl.file` where
  the parser reads `data_file` (**shipped**). The files here use `data_file`.
- **Nothing here is about what a roll carries.** A clean load on a cluster is the
  reserved rollout material's question; chapter 08 has the ETL rules, conventions
  and path resolution in full.

## Source

`sge/src/dbm_etl.rs` - the clean branch's `DELETE FROM ... WHERE ... NOT IN`, the
`(lb, rb)` pair for a composite key, `self.tables.is_empty()` and the
`etl.rule_set` / `etl.rule_not_set` messages for the narrowing, the
`etl.unchanged` checksum skip, the dry run's `dry_store`, `etl.clean_no_pk` for
the keyless case, and the tests
`the_databases_columns_shape_the_statements`,
`a_rule_reads_and_prints_as_written` and
`the_tables_and_where_their_data_goes_read_from_the_configuration`.
`sge/src/dbm_digest.rs` for the plan's `Step::Keyed` and
`a_data_files_rows_are_counted_by_key`. `sge/src/dbm_log.rs` for
`StatementLog::dry_store` and where `--dry_run_to` sends the text.
`sge/.github/workflows/coverage.yml` and `e2e.yml` for the `cargo test` runs that
make those two **tested**. `sge/src/i18n/en_clc.yaml` for `--etl`, its five rules
and `--dry_run_to`; `sge/README.md` for the absence of `--etl` there. The
author's ETL article, `cap/p4old/07-etl-extract-transform-load.md` §3, for the
warning that clean load is the only command in the tool generating SQL able to
delete data, and for `--snapshot_data` as the way to narrow it - the author's
position, undated and carrying no measurement. Chapter 2.04 for the argument,
chapter 08 for the ETL rules behind it, and `sge/examples/s2etl/` for the
product's own worked data load, which uses the default rule and deletes nothing.
