# 07-five-rules - five rules, one list of tables, four places to look

**Class: Simulated** - `rules.py` is a self-contained program, no database, no
files touched, run on the authoring machine, and the output below is its real
output. It is a port of four functions read out of `sge/src/dbm_etl.rs`, so it
is evidence about the shape of the article's decision table and never about the
crate's code: where the two disagree the crate is right and `rules.py` is to be
corrected against it. `S1_0__dict.yaml`, the two CSVs and `run.sh` need a
PostgreSQL and were **not run**: they show no output at all.
**Requires:** Python 3 for `rules.py` - nothing else, no arguments. `run.sh`
needs `psql`, the `sge` binary, a database it may create the schema `dict` in,
and the four connection lines of `sge.cfg`. No cluster, no container runtime:
the cluster's own worker document mentions ETL, CSV and dictionaries nowhere,
so this directory is single-node throughout.

**Chapter:** 2.07, *Dictionaries and built-in ETL*
**Supports:** the sections *Five rules, and the list of tables that narrows
them* and *Where the loader looks, and in what order it loads* - and it
contradicts, in one place, what both the chapter and the author's article say
about what narrows what.

## What it shows

Five rules times two invocations times three directory layouts is thirty cells,
and the author's ETL article prints them as three tables of intent
(`cap/p4old/07-etl-extract-transform-load.md` section 5, **design**: nobody has
executed it). `rules.py` ports the decision out of the shipped loader and runs
all thirty, so each cell reads as what the code decides rather than as what was
meant.

**Fourteen of the thirty differ, on four mechanisms.** Three of the four are
findings about the product, and one is the article disagreeing with itself.

**The gate, and it is the serious one: `clean` and `force` need the
schema-qualified name.** Two lines decide the rule, not one. `deploy_all` asks
`Etl::find`, which accepts a bare `table_a` as naming `public.table_a`, and
logs `etl.rule_set` when it matches. `EtlComposer::new` then ANDs that decision
with `etl_cmd.tables.get("schema.table")`, which does **not** accept a bare
name:

```rust
update: do_force_update && etl_cmd.tables.get(&table).is_some(),
```

(**shipped**, `sge/src/dbm_etl.rs`). `update` is what `deploy()` reads for the
clean branch and what `insert_statement_pk` reads for `DO UPDATE SET`, so when
the two disagree the log says the rule is set and the generated SQL is an
`apply`. The CI test holds both conditions at once - it passes `true` for
`do_force_update` *and* lists `app.items` - and asserts `ec.update` with the
comment "listed and forced" (**tested**,
`the_databases_columns_shape_the_statements`). That the conjunction is required
is therefore tested; what follows for a bare name, and for no list at all, is
**derived** from the same two lines:

- `--snapshot_data=dict.table_a`: the rule applies.
- `--snapshot_data=table_a`: the log says `etl.rule_set`, the statement is an
  apply.
- no `--snapshot_data` at all: `deploy_all` sets `update` to `true` because the
  list is empty and an empty list means every table - and the composer then
  declines it, because an empty list holds no qualified name either. **On its
  own, `--etl=clean` emits no `DELETE` and `--etl=force` emits no
  `DO UPDATE SET`.**

That last line contradicts the chapter, which has the empty list meaning yes to
all, and the article, whose first column gives both tables the rule. It is six
of the fourteen cells. Part 2 of the output is those three spellings side by
side, and the dry run at the end of `run.sh` is how to check it against a real
database: count the `DELETE`s in `--dry_run_to`'s file, do not read the log.

**`skip` reads its list the other way round, and the help says so.** For
`clean` and `force`, `--snapshot_data` is the set of tables that *get* the
rule. For `skip` it is the set that *does not load*, and every other table with
a data file is applied:

```rust
EtlRule::Skip => {
    if self.tables.is_empty() { /* skipped_all, return */ }
    else if self.find(&ys.schema_name, yt) { /* skip_file, continue */ }
    false
}
```

(**shipped**). The tool's own help is right about this - "Do not use CSV for
table_a. Apply table_b.etl.file from ./sql/ directory" (**shipped**,
`sge/src/i18n/en_clc.yaml`) - and the article's grid, which prints "No any data
load" across the whole `skip` row, is not. Three cells. In two of them the
unlisted table's file is not where the loader is looking, so the migration
fails on a table the operator had just asked to skip past.

**Every file is collected before any file is loaded.** `deploy_all` is two
loops. The first walks the declarations, resolves each path, opens it - `File::
open(&file).map_err(...)?`, which is `SGE-E412` and the end of the migration -
and inserts it into a `BTreeMap`. Only then does the second loop load them, in
the map's order (**shipped**). So a file that cannot be read does not fail
*after* its predecessors have loaded; it fails before any of them has, and the
whole pass's worth of collected files is dropped. Four cells, all in the layout
where one CSV has moved: the article gives `table_a` its rule and `table_b` a
failure, and what happens is that neither loads.

The same shape with no error attached is `ignore`'s missing file. That branch
warns `etl.ignore_missing` and returns `Ok(false)` from the whole function -
not `continue` - so one absent file means nothing loads anywhere, and the
migration goes on and reports success (**shipped**). The article's bolded cell,
`table_a` **applied** while `table_b` is ignored, is the one it gets wrong
hardest: `table_a`'s file is there and is read and is then dropped.

**And one cell is the article against itself.** With `--snapshot_to=.` and the
files found, its `ignore` row says both tables are ignored, where its own Case 1
row says - correctly - that `ignore` with the file present is `apply`.

**Two things the grid gets right that are worth keeping.** The directory
resolution is four branches in order and the article's columns exercise three
of them: `--snapshot_to` when it names a directory, the *directory of the file*
`--snapshot_to` names when it does not, `--source_dir` when `--snapshot_to` is
unset, and `./` when neither is (**shipped** and **tested**,
`the_tables_and_where_their_data_goes_read_from_the_configuration`, which
asserts `out/` for `--snapshot_to=out/snap.yaml` and `./` for
`--snapshot_to=snap.yaml`). And the directory of the YAML file is never one of
them, which is why the second layout - the schema file moved into `src/`, the
CSVs left behind - fails with nothing in the YAML changed.

The fourth branch has a corner the article walks into without noticing.
`--snapshot_to=data` where `data` is not a directory is not an error and does
not create one: `Path::new("data").is_dir()` is false, there is no `/` in the
name to take a parent from, so the data directory is `./` and the word `data`
is dropped (**shipped**). The cells still come out as the article says, for a
different reason than it gives.

**Part 3 is the load order, and it has real tests behind it.** Files sort on
three keys in turn - the version parsed from a `D<n>__` prefix, then a weight,
then the base name - and the weight is the count of the declaration's own
foreign-key columns, fewer first (**shipped** and **tested**,
`data_files_load_by_version_then_by_their_foreign_keys`, whose own four-file
list Part 3 reproduces). Two shipped example directories demonstrate one half
each, and both are run in CI, so their expected history is **tested** rather
than quoted from a source read:

```
examples/s2etl/log_result.txt      one version, the foreign key decides
 1       | D1__test_ref.csv |     1
 1       | D1__test.csv     |     1

examples/s3etl/log_result.txt      no foreign key, the version decides
 1       | D1__test_ref.csv |     1
 2       | D2__test.csv     |     1
```

Those two files are diffed against the live history table by each directory's
`test.sh`, and `e2e/run.sh` step E1 runs every `examples/*/test.sh` against a
fresh PostgreSQL 14 on every push, every pull request and daily
(`.github/workflows/e2e.yml`); sge's `e2e` run `46928947673` of 2026-12-02
passed, 51 assertions and none failed. The columns are `version`, `source`,
`times`.

The last two rows of Part 3 are the edge the ordering contract does not cover.
A foreign key that exists in the database and is absent from the declaration
weighs nothing, so the child sorts first on its name and the insert fails on
the constraint - **derived**, from `pseudo_weight` reading `yself.columns`
alone. And `examples/s1etl`'s `test.csv` has no `__` in it at all: the version
parse fails, `DataFileVersion::new` prints the error and carries on with
version 0, and the history row's `version` column is written empty - which is
exactly what that directory's own CI-diffed fixture holds (**tested**,
`examples/s1etl/log_result.txt`).

## `rules.py`, as run

```
==============================================================================
Part 1 - three layouts, five rules, two invocations each
==============================================================================
The grid is the article's, cap/p4old/07-etl-extract-transform-load.md section 5.
`said` is its cell, transcribed into three words: the file loaded
under that rule, the file not loaded, or the migration failed.
`shipped` is the ported decision for the same invocation, in the
same three words, with the finer outcome in brackets. table_a is
declared before table_b, because deploy_all reads the list in
the order the YAML file declares.

Case 1 - the YAML and both CSVs in one directory
  the files that exist: table_a.csv  table_b.csv

  --snapshot_data not set
  the data directory the four branches give: ./
  --etl    said                      shipped
  clean    clean / clean             apply / apply            <- differs
  force    force / force             apply / apply            <- differs
  apply    apply / apply             apply / apply
  ignore   apply / apply             apply / apply
  skip     not loaded / not loaded   not loaded / not loaded [skipped/not reached]
           the pass: skipped at table_a, and every other file with it

  --snapshot_data=table_a
  the data directory the four branches give: ./
  --etl    said                      shipped
  clean    clean / apply             apply / apply            <- differs
  force    force / apply             apply / apply            <- differs
  apply    apply / apply             apply / apply
  ignore   apply / apply             apply / apply
  skip     not loaded / not loaded   not loaded / apply [skipped/apply] <- differs
           the pass: ok

Case 2 - the YAML moved to src/, the CSVs left where they were
  the files that exist: table_a.csv  table_b.csv

  --source_dir=src --snapshot_data=table_a
  the data directory the four branches give: src/
  --etl    said                      shipped
  clean    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  force    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  apply    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  ignore   not loaded / not loaded   not loaded / not loaded [ignored/not reached]
  skip     not loaded / not loaded   not loaded / FAIL [skipped/FAIL] <- differs
           the pass: SGE-E412 cannot read the file src/table_b.csv

  --source_dir=src --snapshot_to=.
  the data directory the four branches give: ./
  --etl    said                      shipped
  clean    clean / clean             apply / apply            <- differs
  force    force / force             apply / apply            <- differs
  apply    apply / apply             apply / apply
  ignore   not loaded / not loaded   apply / apply            <- differs
  skip     not loaded / not loaded   not loaded / not loaded [skipped/not reached]
           the pass: skipped at table_a, and every other file with it

Case 3 - table_a.csv moved to csv/, table_b.csv left where it was
  the files that exist: csv/table_a.csv  table_b.csv

  --snapshot_to=data
  the data directory the four branches give: ./
  --etl    said                      shipped
  clean    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  force    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  apply    FAIL / not loaded         FAIL / not loaded [FAIL/not reached]
  ignore   not loaded / not loaded   not loaded / not loaded [ignored/not reached]
  skip     not loaded / not loaded   not loaded / not loaded [skipped/not reached]
           the pass: skipped at table_a, and every other file with it

  --snapshot_to=csv --snapshot_data=table_a
  the data directory the four branches give: csv/
  --etl    said                      shipped
  clean    clean / FAIL              not loaded / FAIL [dropped/FAIL] <- differs
  force    force / FAIL              not loaded / FAIL [dropped/FAIL] <- differs
  apply    apply / FAIL              not loaded / FAIL [dropped/FAIL] <- differs
  ignore   apply / not loaded        not loaded / not loaded [dropped/ignored] <- differs
  skip     not loaded / not loaded   not loaded / FAIL [skipped/FAIL] <- differs
           the pass: SGE-E412 cannot read the file csv/table_b.csv

------------------------------------------------------------------------------
14 of the 30 cells differ, on four mechanisms:

  the gate of Part 2 - 6 cells
  clean and force need the schema-qualified name in --snapshot_data
    Case 1, --snapshot_data not set, --etl=clean
      said:    clean / clean
      shipped: apply / apply   (ok)
    Case 1, --snapshot_data not set, --etl=force
      said:    force / force
      shipped: apply / apply   (ok)
    Case 1, --snapshot_data=table_a, --etl=clean
      said:    clean / apply
      shipped: apply / apply   (ok)
    Case 1, --snapshot_data=table_a, --etl=force
      said:    force / apply
      shipped: apply / apply   (ok)
    Case 2, --source_dir=src --snapshot_to=., --etl=clean
      said:    clean / clean
      shipped: apply / apply   (ok)
    Case 2, --source_dir=src --snapshot_to=., --etl=force
      said:    force / force
      shipped: apply / apply   (ok)

  skip reads its list the other way round - 3 cells
  --etl=skip --snapshot_data=t skips t and APPLIES everything else
    Case 1, --snapshot_data=table_a, --etl=skip
      said:    not loaded / not loaded
      shipped: not loaded / apply   (ok)
    Case 2, --source_dir=src --snapshot_data=table_a, --etl=skip
      said:    not loaded / not loaded
      shipped: not loaded / FAIL   (SGE-E412 cannot read the file src/table_b.csv)
    Case 3, --snapshot_to=csv --snapshot_data=table_a, --etl=skip
      said:    not loaded / not loaded
      shipped: not loaded / FAIL   (SGE-E412 cannot read the file csv/table_b.csv)

  collected, then dropped - 4 cells
  a file that cannot be read fails the pass before anything is loaded
    Case 3, --snapshot_to=csv --snapshot_data=table_a, --etl=clean
      said:    clean / FAIL
      shipped: not loaded / FAIL   (SGE-E412 cannot read the file csv/table_b.csv)
    Case 3, --snapshot_to=csv --snapshot_data=table_a, --etl=force
      said:    force / FAIL
      shipped: not loaded / FAIL   (SGE-E412 cannot read the file csv/table_b.csv)
    Case 3, --snapshot_to=csv --snapshot_data=table_a, --etl=apply
      said:    apply / FAIL
      shipped: not loaded / FAIL   (SGE-E412 cannot read the file csv/table_b.csv)
    Case 3, --snapshot_to=csv --snapshot_data=table_a, --etl=ignore
      said:    apply / not loaded
      shipped: not loaded / not loaded   (no file csv/table_b.csv: the pass ends at table_b)

  the article against itself - 1 cell
  with the file found, ignore is apply - as the article's own Case 1 says
    Case 2, --source_dir=src --snapshot_to=., --etl=ignore
      said:    not loaded / not loaded
      shipped: apply / apply   (ok)

==============================================================================
Part 2 - a schema-qualified name, or no rule at all
==============================================================================
deploy_all decides whether a table is in --snapshot_data with
Etl::find, which accepts a bare name, and logs etl.rule_set when
it does. EtlComposer::new then ANDs that decision with
tables.get("schema.table"), which does not accept a bare name.
So the log line and the generated statement can disagree.

  --snapshot_data        find()       qualified?  composer    the statement
  (not set)              empty: all   no          no update   ON CONFLICT DO NOTHING
  table_a                yes          no          no update   ON CONFLICT DO NOTHING
  public.table_a         yes          yes         update      upsert, then DELETE
  other.table_a          no           no          no update   ON CONFLICT DO NOTHING

  Read the first row twice. With no --snapshot_data at all,
  deploy_all says the rule reaches every table with a data file -
  and the composer then declines it, because an empty list holds
  no qualified name either. On its own, --etl=clean emits no
  DELETE and --etl=force emits no UPDATE.

==============================================================================
Part 3 - version, then weight, then name
==============================================================================

  the unit test's own list, data_files_load_by_version_then_by_their_foreign_keys
    D2__a.csv            version 2        weight 0
    D1__b.csv            version 1        weight 1
    D1__c.csv            version 1        weight 0
    D1__a.csv            version 1        weight 0
    loads: D1__a.csv then D1__c.csv then D1__b.csv then D2__a.csv
    as expected

  examples/s2etl - one version, so the foreign key decides
    D1__test.csv         version 1        weight 1
    D1__test_ref.csv     version 1        weight 0
    loads: D1__test_ref.csv then D1__test.csv
    as expected

  examples/s3etl - no foreign key, so the version decides
    D2__test.csv         version 2        weight 0
    D1__test_ref.csv     version 1        weight 0
    loads: D1__test_ref.csv then D2__test.csv
    as expected

  the same two files with the foreign key left out of the YAML
    D1__test.csv         version 1        weight 0
    D1__test_ref.csv     version 1        weight 0
    loads: D1__test.csv then D1__test_ref.csv
    as expected
    the child first, and the insert fails on the constraint: the
    weight is counted on the declaration's own columns, so a foreign
    key that is only in the database orders nothing

  examples/s1etl - a name with no version prefix
    test.csv             version (none)   weight 0   <- no __ in the name
    loads: test.csv
    version 0, and the history row's version column is written empty

```

## How to run it

The model, which is what the output above is:

```sh
python3 rules.py
```

No database, no arguments, nothing written. It prints the thirty cells, then
the gate, then the load order.

The same thirty cells against a real database:

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema dict cascade'
rm -rf work
```

`run.sh` builds the three layouts under `work/` from the three files in this
directory, so the YAML is byte-identical in all three and only the paths move.
It drops and recreates the schema before every cell, and deletes the `D` rows
from the history as it goes, because a data file whose checksum matches the one
the history holds is skipped unopened (`etl.unchanged`): without the reset,
cells 2 to 30 would be no-ops and the grid would read as a bug in the rules.

## What to look for when `run.sh` is run

- **The `DELETE` count from the three dry runs at the end, not the log line.**
  Zero, zero, one. If the first two are not zero, the gate has been changed
  since this was written and the chapter's account of `--snapshot_data` is the
  right one after all - which would be the single most valuable thing anybody
  could find in this directory.
- **`etl.rule_set` in the log of the middle one.** The log line and the
  generated SQL disagreeing is the finding, so both have to be read.
- **Layout two, first column, every rule but `ignore`: `SGE-E412` naming
  `src/table_a.csv`.** Nothing in the YAML changed. The schema file moved and
  the loader followed it.
- **Layout three, `--snapshot_to=data`: the error names `./table_a.csv`.** Not
  `data/table_a.csv`. A `--snapshot_to` that is not a directory and has no
  slash in it resolves to `./`, silently.
- **Layout three, second column, `--etl=apply`: `table_a` at zero rows.** Its
  file was there, was readable and was collected. `table_b`'s was not, and the
  pass ended before the loading loop began.
- **Layout two, first column, `--etl=skip`: a failed migration.** The table
  named in `--snapshot_data` was skipped; the one not named was applied, and
  its file was in the other directory.
- **The `D` rows after each cell.** A file that was collected and dropped
  records nothing, which is the difference between "it did not load" and "it
  loaded and was then rolled back".

## What it cannot show

- **`rules.py` is a port, not the product.** It is a few hundred lines of
  Python standing in for four Rust functions, and every claim it supports is
  stated above with the source line it was read from. If `run.sh` and
  `rules.py` ever disagree, `rules.py` is wrong.
- **Nothing here was run against a database.** The thirty cells as the output
  prints them are decisions, not row counts. No `INSERT`, no `DELETE`, no
  statement text and no timing appears anywhere in this directory.
- **The two-table grid is the article's, so it is two tables in one schema.**
  Whether `--snapshot_data` behaves the same way across two schemas with
  same-named tables is `Etl::find`'s second branch and
  `ex/p2/07-clean/` touches it; nothing here exercises it.
- **The checksum skip is worked around rather than examined.** That a data file
  whose checksum matches is never opened, so a row edited by hand in the
  database stays edited, is chapter 2.07's own point and
  `ex/p2/07-load-end-to-end/` is where the history is read after each step.
- **`force` is never seen doing anything.** Six of the fourteen divergent cells
  are the gate, which means the article's whole first column of `force`
  behaviour has no run behind it anywhere: no test in either repository
  exercises `force` or `clean` end to end against a database. Chapter 2.07 says
  so, and this directory does not change it.
- **No cluster.** A dictionary load on a cluster's nodes is addressed by no
  source; the chapter sends it to chapter 13.

## Source

`sge/src/dbm_etl.rs`, read entire: `EtlRule::from` for the five values parsed
case-insensitively with anything unrecognised becoming `apply`; `Etl::from` for
the four directory branches and for `--snapshot_data`'s parse, a colon-separated
view and a dotted schema; `Etl::find` for the bare-name match;
`Etl::deploy_all` for the per-table decision, the `Ignore` and `Skip` early
returns, the `File::open` that fails the pass, and the collect-then-load order;
`EtlComposer::new` for `update: do_force_update && etl_cmd.tables.get(&table)
.is_some()`; `EtlComposer::deploy` for `clean = update`;
`EtlComposer::insert_statement_pk` for `DO UPDATE SET` against `DO NOTHING`;
`DataFileVersion::order` and `pseudo_weight` for version, weight, name. The
named tests in the same file: `a_rule_reads_and_prints_as_written`,
`the_tables_and_where_their_data_goes_read_from_the_configuration`,
`data_files_load_by_version_then_by_their_foreign_keys` and
`the_databases_columns_shape_the_statements`. `sge/src/dbm_files.rs`,
`parse_type` and `semver_parse`, for the version in a `D<n>__` prefix and for a
name with no `__` at all.

`sge/src/i18n/en_clc.yaml` for `--etl`'s help text, its five rules, its
`possible_values` list and its worked `--snapshot_data` examples - including the
`skip` one, which is right - and for `--snapshot_data`'s own help, the
generated file name and the wildcard that "is not supported yet".
`sge/locales/etl.yml` for the messages quoted by name: `etl.rule_set`,
`etl.rule_not_set`, `etl.skipped_all`, `etl.skip_file`, `etl.ignore_missing`,
`etl.unchanged` and `SGE-E412` `etl.cannot_read`.

`sge/examples/s1etl`, `s2etl` and `s3etl` for the three load orders and their
`log_result.txt` fixtures, and `sge/e2e/run.sh` step E1 with
`sge/.github/workflows/e2e.yml` for the runs that make those fixtures
**tested**: every `examples/*/test.sh` against a fresh PostgreSQL 14, on push,
on pull request and on a daily schedule, in run `46928947673` of 2026-12-02.
`sge/test-all.sh` runs the same set by hand. The class here stays
**Simulated** regardless: E1 passes one `--etl` value, `ignore`, and never the
thirty cells of three layouts against five rules this directory executes.

`cap/p4old/07-etl-extract-transform-load.md` section 5 for the three-layout,
five-rule grid this directory executes, sections 2 and 3 for the rules in the
author's words and for the warning on clean load. **Design** intent and worked
practice, undated, carrying no measurement, and naming the tool by its former
name. Its section 5 also disagrees with itself about the third layout: the
prose says `table_b.csv` moved to a `data` directory while the file list under
it shows `table_a.csv` under `csv/`. The file list is what `rules.py` and
`run.sh` build, because it is the one the column headings match.

Chapter 2.07 for the argument. `ex/p2/07-clean/` for the one statement that
deletes and for the keyless case this directory's two tables do not reach;
`ex/p2/04-clean-load/` for the clean rule as chapter 2.04 uses it;
`ex/p2/07-load-end-to-end/` for the history after each step.
