# 07-clean - match the file, not the intent

**Class: Simulated** - `clean.py` is a self-contained program: no database, no
network, nothing written, no arguments. It was run on the authoring machine and
the output below is its real output. It is a port of a dozen functions and
one match arm read out of the shipped crate, so it is evidence about the shape of
the argument and never about the crate's code: where the two disagree the crate
is right and `clean.py` is to be corrected against it. To make that checkable
rather than asserted, the program ends each part by reproducing the strings two
CI tests assert - `the_databases_columns_shape_the_statements` in
`sge/src/dbm_etl.rs` and `a_data_files_rows_are_counted_by_key` in
`sge/src/dbm_digest.rs`, both run by `cargo test` under
`sge/.github/workflows/coverage.yml` and `e2e.yml`, whose run `46928947673` of
2026-12-02 passed with 51 assertions and none failed - and saying whether each
matched. Fourteen of fourteen matched on the run below. `S1_0__dict.yaml`, the
two CSVs, `extra.sql` and `run.sh` need a PostgreSQL and were **not run**: they
show no output at all.
**Requires:** Python 3 for `clean.py` - nothing else. For `run.sh`, `psql`, the
`sge` binary, a database you may create the schema `dict` in, and the four
connection lines of `sge.cfg`. No cluster, no container runtime.

**Chapter:** 2.07, *Dictionaries and built-in ETL*
**Supports:** the section *`clean` deletes by the keys the file holds, and
nothing else does* - the statement, the two bracketings, the keyless case the
chapter mentions in one clause, and the sentence the whole section is for: a row
an operator added by hand is removed without ceremony.

## What it shows

`--etl=clean` is the one place in this tool where generated SQL deletes a user's
rows, and chapter 05 is the chapter on everything the generator refuses to
destroy. What `clean` destroys is defined by subtraction, and that is the whole
argument: after a file's inserts have run, one statement follows.

```sql
DELETE FROM t WHERE (pk) NOT IN (<every key the file carries>)
```

The key list accumulates row by row as the file is read, so the statement cannot
be written until the file has been read to the end, and what survives is exactly
what the file named. Nothing computes what to remove. `ex/p2/04-clean-load/`
takes the same statement from chapter 2.04's side, where the question is whether
anything generated deletes at all; this directory is about what it means that
the answer is a set difference.

**Four findings sit in the output below, and three of them are about what a
careful operator would get wrong.**

**The hand-added row never appears.** Part 1 is a four-row table and a
three-row file. Row 9 - the one somebody inserted by hand to fix something on a
Friday - is not mentioned in any statement the loader generates. It is outside
the `NOT IN` list, which is the only place it could have been mentioned, and it
goes. For a dictionary that is correct behaviour; for a table a human writes to
it is data loss with a log line. The rule cannot tell the two apart, so the
operator has to.

**A table with no primary key gets the mild rule and a warning.** Part 3 is the
second table of the same YAML file, declared without a key. Two things change
and only one of them is visible. The statement becomes a guarded insert, whose
guard is a comparison on *every* column of the file rather than on a key - so a
row somebody edited no longer matches the file's row, and the insert puts the
file's version back *beside* the edited one rather than over it. And the clean
cannot be built at all, because there is no key list to accumulate, so no
`DELETE` is emitted and `etl.clean_no_pk` is logged instead. The operator asked
for the destructive rule and got the mild one. Worth knowing where that warning
sits: inside the loop over the file's rows, so it is logged once per row and not
once per table (**shipped**, `EtlComposer::deploy`).

**`--etl=clean` on its own deletes nothing.** Part 4. Two lines decide whether
the clean branch runs: `deploy_all` asks `Etl::find`, which accepts a bare
`rate_card` as naming `public.rate_card` and logs `etl.rule_set` when it
matches, and `EtlComposer::new` then ANDs that decision with
`etl_cmd.tables.get("schema.table")`, which does not accept a bare name
(**shipped**, `sge/src/dbm_etl.rs`). `deploy` reads `clean = update` from the
second. So with no `--snapshot_data` at all the first says yes - an empty list
means every table - and the second says no, because an empty list holds no
qualified name either. That contradicts the tool's own man page, which has
`--etl` picking the rule "for the tables `--snapshot_data` lists or, without it,
for all of them", and it contradicts the author's article. What is **tested** is
only that the conjunction is required: the CI test passes `do_force_update` true
*and* lists `app.items`, and asserts `ec.update` with the comment "listed and
forced". What follows for a bare name and for no list is **derived** from the
same two lines. `ex/p2/07-five-rules/` has this gate over all thirty cells of
the article's grid; it is repeated here because the operator who most needs to
know it is the one typing `--etl=clean`.

**A dry run shows the statement, and the plan counts it.** Part 5. The clean is
not skipped under `--dry_run`: the statement is built and handed to `execute()`,
which stores the text instead of running it, so the full `NOT IN` list is
readable before anything happens (**shipped**). The plan view counts the delete
as rows where the database answered its question and as one uncounted statement
where it did not - never as a guess. The six cases in Part 5 are the six the CI
test asserts, and the port reproduces all six.

**And one brake that is not the operator's.** A data file whose checksum matches
the one its history row holds is skipped unopened (`etl.unchanged`, **shipped**),
so `--etl=clean` over files that have not changed since the last successful
migration deletes nothing at all. That makes the rule harder to fire by accident
than the chapter says - and it makes this directory easy to run wrongly, which
is why `run.sh` clears the `D` history rows before every migration it expects to
do something.

## `clean.py`, as run

```
==============================================================================
Part 1 - a dictionary with a key, cleaned
==============================================================================
dict.rate_card: id serial primary key, band varchar(20), rate int, note text.
D1__rate_card.csv carries three rows and the table also holds a fourth, with
id = 9, that an operator added by hand. The rule is clean and the table is
named by its schema-qualified name in --snapshot_data.

The DELETE does not compute what to delete; it computes what to keep, row by
row as the file is read, and deletes the complement. Row 9 is not in the file,
so it is not in the list, so it goes - without appearing anywhere in the SQL.

  INSERT INTO dict.rate_card (id, band, rate, note) VALUES (1, 'low', 5, '') ON CONFLICT (id) DO UPDATE SET band='low', rate=5, note='';
  INSERT INTO dict.rate_card (id, band, rate, note) VALUES (2, 'mid', 12, NULL) ON CONFLICT (id) DO UPDATE SET band='mid', rate=12, note = NULL;
  INSERT INTO dict.rate_card (id, band, rate, note) VALUES (3, 'high', 20, 'the top band') ON CONFLICT (id) DO UPDATE SET band='high', rate=20, note='the top band';
  DELETE FROM dict.rate_card WHERE  id  NOT IN (1, 2, 3);
  SELECT setval('dict.rate_card_id_seq', coalesce(max(id), 0)) + 1 FROM dict.rate_card;

  Three things in that output are the chapter's claims:

  - note is a nullable text column, so the three spellings in the file mean
    three things: an empty field is the empty string, the word NULL is a SQL
    NULL, and anything else is itself. In the UPDATE SET list a SQL NULL is
    written note = NULL and a value note='...', which is the same branch
    reached twice with with_field set.
  - rate is an int, so its value is appended bare. So is id. The quoting test
    is a substring match for text or char on the declared type.
  - the single-column key is written bare in the NOT IN; a composite key is
    bracketed on both sides. Part 2 is the composite form.

==============================================================================
Part 2 - the composite key, against what CI asserts
==============================================================================
The product's own unit test builds a composer over app.items with the primary
key (id, code) and a two-row CSV, and asserts the statement text and the key
list. Reproducing both here is how this file is checked: if either line below
says DIFFERS, the port is wrong and nothing else in this directory should be
read until it is fixed.

  INSERT INTO app.items (id, code, name, note) VALUES (1, 'A', 'O''Brien', '') ON CONFLICT (id, code) DO UPDATE SET name='O''Brien', note='';
  INSERT INTO app.items (id, code, name, note) VALUES (2, 'B', 'x', NULL) ON CONFLICT (id, code) DO UPDATE SET name='x', note = NULL;
  DELETE FROM app.items WHERE (id, code) NOT IN ((1, 'A'), (2, 'B'));
  SELECT setval('app.items_id_seq', coalesce(max(id), 0)) + 1 FROM app.items;

    the upsert for row 1: as the test asserts
    the keys a clean keeps: as the test asserts
    the primary key column list: as the test asserts
    the sequence set after the rows: as the test asserts

==============================================================================
Part 3 - the same file's table with no key
==============================================================================
dict.note has no primary key, and its CSV header therefore carries none. Two
things change, and only one of them is logged.

With no key column in the header each row becomes a guarded insert instead of
an upsert, and the guard is a full-row comparison: "the table does not have this
row" means every column in the file matches, not that a key does. So a row an
operator edited is no longer the file's row, and the insert puts the file's
version back beside it.

And the clean cannot be built at all - there is no key list to accumulate - so
no DELETE is emitted and a warning is logged instead. Note where the warning
sits: inside the loop over the file's rows, so it is logged once per row rather
than once per table.

  WARN  ETL: --etl=clean is not allowed for table dict.note: it has no primary key
  WARN  ETL: --etl=clean is not allowed for table dict.note: it has no primary key
  INSERT INTO dict.note (tag, body) SELECT 'a', 'first' WHERE (SELECT COUNT(*) FROM dict.note WHERE tag='a' AND body='first') = 0;
  INSERT INTO dict.note (tag, body) SELECT 'b', '' WHERE (SELECT COUNT(*) FROM dict.note WHERE tag='b' AND body='') = 0;
  (no DELETE generated)

  So on this table --etl=clean deletes nothing and inserts what is missing,
  which is the apply rule with a warning. The operator asked for the
  destructive rule and got the mild one, and the only sign of it is a log line.

==============================================================================
Part 4 - the gate: --etl=clean on its own deletes nothing
==============================================================================
Two lines decide whether the clean branch runs. deploy_all asks Etl::find,
which accepts a bare table name as naming public.<table> and logs etl.rule_set
when it matches. EtlComposer::new then ANDs that with a lookup by
"schema.table", which does not accept a bare name:

    update: do_force_update && etl_cmd.tables.get(&table).is_some(),

and deploy reads `clean = update`. So the log line and the generated SQL can
disagree. The three spellings, with do_force_update true in all three:

  --snapshot_data=(not set)        DO NOTHING     no DELETE
  --snapshot_data=rate_card        DO NOTHING     no DELETE
  --snapshot_data=dict.rate_card   DO UPDATE SET  one DELETE

  The first row is the one worth reading twice. With no --snapshot_data at all,
  deploy_all sets the rule for every table with a data file, because an empty
  list means all of them - and the composer then declines it, because an empty
  list holds no qualified name either. On its own, --etl=clean emits no DELETE.

  That contradicts the tool's own man page, which says --etl picks the rule
  "for the tables --snapshot_data lists or, without it, for all of them", and
  it contradicts the author's article, whose first column gives both tables the
  clean rule. What is tested is only that the conjunction is required: the CI
  test passes do_force_update true AND lists app.items, and asserts update with
  the comment "listed and forced". ex/p2/07-five-rules/ has the same gate over
  all thirty cells of the article's grid.

==============================================================================
Part 5 - what a dry run's plan counts, against what CI asserts
==============================================================================
A dry run does not skip the clean: the statement is built and handed to
execute(), which stores the text instead of running it. The plan view counts it
too, from the database's answers to its own questions - and where the database
did not answer, it reports the statements as uncounted rather than guessing a
row count. The six cases below are the six the CI test asserts.

  a table the database has not yet
    inserts 5  updates 0  deletes 0  uncounted -  ddl ['sequence setval']
    counts: as the test asserts
    ddl: as the test asserts

  the table there, every question answered
    inserts 2  updates 3  deletes 4  uncounted -  ddl ['sequence setval']
    counts: as the test asserts
    uncounted: as the test asserts

  the same, with a rule that does not update
    inserts 2  updates 0  deletes 0  uncounted -  ddl ['sequence setval']
    counts: as the test asserts

  every key already there: nothing loads
    inserts 0  updates 0  deletes 0  uncounted -  ddl -
    counts: as the test asserts
    uncounted: as the test asserts
    ddl: as the test asserts

  no answers at all
    inserts 0  updates 0  deletes 0  uncounted [('insert', 5), ('update', 5), ('delete', 1)]  ddl ['sequence setval']
    uncounted: as the test asserts

  the table there, the delete's own question not asked
    inserts 0  updates 0  deletes 0  uncounted [('insert', 5), ('update', 5), ('delete', 1)]  ddl ['sequence setval']
    uncounted: as the test asserts

------------------------------------------------------------------------------
14 of 14 cross-checks against the CI assertions matched.
------------------------------------------------------------------------------
```

## How to run it

The model, which is what the output above is:

```sh
python3 clean.py
```

No database, no arguments, nothing written.

The two CI tests it checks itself against, from the `sge` repository root -
neither needs a database:

```sh
cargo test the_databases_columns_shape_the_statements
cargo test a_data_files_rows_are_counted_by_key
```

The same thing against a real database:

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema dict cascade'
```

`run.sh` is seven steps: load both dictionaries by the default rule, run
`extra.sql` for what an operator did on a Friday, then three dry runs of
`--etl=clean` - with the schema-qualified name, with no table list at all, and
with both tables - then the last of those for real, then the counts and the
history rows. It deletes the `D` history rows before each migration, because an
unchanged file is skipped unopened; without that reset every step after the
first is a no-op and the whole directory reads as a bug in the rule.

## What to look for when `run.sh` is run

- **The `DELETE` count across the three dry-run files: one, zero, one.** With
  `--snapshot_data=dict.rate_card` there is one; with the flag left off there is
  none; with both tables named there is still one, because the second table has
  no key. Count them in the files, not in the log: `etl.rule_set` and the
  generated statement are exactly what can disagree here, and `clean-none.out`
  has no `DO UPDATE SET` in it either.
- **`rate_card` at three rows afterwards, not four.** Row 9 is gone and nothing
  named it. That is the chapter's sentence with a row count under it.
- **Row 2's `rate` back at 12, not 999.** `extra.sql` edits a row whose key the
  file *does* carry, and the upsert's `DO UPDATE SET` writes the file's value
  over it. One run, two hand edits, two different fates: the row outside the
  file deleted, the row inside it overwritten.
- **`note` at three rows afterwards, not two.** Its table has no key, so the
  clean was declined and the rule became apply. Its edited row survived *and*
  the file's version was inserted beside it, because the guard on a keyless
  insert compares every column rather than a key. A keyless dictionary
  accumulates instead of converging.
- **`etl.clean_no_pk` in the log of steps 5 and 6, once per row of
  `D2__note.csv`.** Two rows, two identical warnings; on a file of ten thousand
  rows, ten thousand. And it appears only when the table is named: a keyless
  table under a bare `--etl=clean` logs nothing at all, because the warning sits
  behind the same gate as the delete.
- **The counts unmoved after the three dry runs.** A dry run that deleted
  something would be the finding, not a script failure.
- **The `D` rows at the end.** Only a file that actually loaded or deleted
  something is recorded: `deploy` returns whether `cleaned + cnt > 0` and the
  history row is written only then (**shipped**). So a pass that changed nothing
  leaves no row, and the next run reads that file again.

## What it cannot show

- **`clean.py` is a port, not the product.** It is a few hundred lines of Python
  standing in for a dozen Rust functions and one match arm, and every claim it
  supports is stated above with the source it was read from. Its fourteen
  cross-checks against the two CI tests are what makes it worth reading at all;
  if `run.sh` and `clean.py` ever disagree, `clean.py` is wrong.
- **No row was ever deleted.** The output above is statement text and plan
  arithmetic. No `DELETE` in this directory has met a database, and none has in
  either repository: no test anywhere runs `clean` or `force` end to end, which
  is chapter 2.07's own statement and this directory does not change it.
- **The statement text is not what the CI test asserts.** The test asserts the
  key list - `"(1, 'A'), (2, 'B')"`, with the comment "the keys a clean keeps" -
  and the upsert, not the `DELETE` that wraps the list. The `DELETE` template is
  **shipped** source, and a format string is not a transcript.
- **The warning's text is quoted, not observed.** `etl.clean_no_pk`'s English
  message is read from `sge/locales/etl.yml`; the log lines in Part 3 are
  `clean.py` printing that string, not a log.
- **Two tables in one schema.** Whether `Etl::find`'s bare-name branch behaves
  the same way across two schemas holding same-named tables is its second
  branch, and nothing here exercises it.
- **Nothing about size.** A `NOT IN` list with one entry per row of the file is
  what a clean costs, and the project publishes no figure for a large one.
- **No cluster.** What a clean load means while a cluster's nodes are on two
  schema versions is addressed by no source; the chapter sends it to chapter 13.

## Source

`sge/src/dbm_etl.rs`, read entire. For the statement: the clean branch of
`EtlComposer::deploy`, its `DELETE FROM {} WHERE {}{}{} NOT IN ({})`, the
`(lb, rb)` pair that brackets a composite key and spaces a single one, and
`values_inpk` accumulating the key list row by row. For the gate:
`Etl::deploy_all`'s `Clean | Force` arm with `self.tables.is_empty()`,
`Etl::find`'s bare-name match, `EtlComposer::new`'s
`update: do_force_update && etl_cmd.tables.get(&table).is_some()`, and
`clean = update` in `deploy`. For the keyless case: `hidx_pks_clmn.is_empty()`,
`etl.clean_no_pk` inside the row loop, `insert_statement_nopk` and
`conditions_all`. For the rest: `build`, `escp_append`, `unesc_null`,
`is_str_escapable`, `values_all`, `values_nopk`, `insert_statement_pk`,
`add_sequence`, `build_sequence`, the `etl.unchanged` checksum skip, `execute`
with its `dry_run` branch, and `plan`. The named tests
`the_databases_columns_shape_the_statements` and
`a_rule_reads_and_prints_as_written`.

`sge/src/dbm_digest.rs` - `dbm_digest::data`, `Step::Keyed` and the
`Step::Keyed` arm of `take_steps` that Part 5 ports, with its named test
`a_data_files_rows_are_counted_by_key`. `sge/src/dbm_log.rs` for
`StatementLog::dry_store`, where `--dry_run_to` sends the text, and for the `D`
history row written only when something loaded.
`sge/.github/workflows/coverage.yml` and `e2e.yml` for the `cargo test` that
makes the two cross-checked tests **tested**, with sge's `e2e` run
`46928947673` of 2026-12-02 as the run they passed in. The class stays
**Simulated** all the same: E1 runs the sixteen example directories and the
only `--etl` any of them passes is `ignore`, `e2e/` declares no `data_file` at
all, so nothing public has ever put `clean` or `force` against a database and
no row count appears here.

`sge/locales/etl.yml` for `etl.clean_no_pk`, `etl.cleaned`, `etl.rule_set`,
`etl.rule_not_set` and `etl.unchanged` in English. `sge/src/i18n/en_clc.yaml`
for `--etl`'s five rules and `--dry_run_to`; `sge/man/en.h2m` section 12 for the
man page's account of what `--snapshot_data` narrows and its worked
`--etl=clean --snapshot_data=shop.customer` invocation - the sentence Part 4
contradicts.

`cap/p4old/07-etl-extract-transform-load.md` section 3 - the author's own
warning that clean load is the only command in the tool generating SQL that can
delete data, his two cases by whether a primary key is present, and his first
column giving both tables the rule with no `--snapshot_data`. **Design**
position and worked practice, undated, carrying no measurement, and naming the
tool by its former name.

Chapter 2.07 for the argument; chapter 05 for what the generator otherwise
refuses to destroy; `ex/p2/04-clean-load/` for the same statement from chapter
2.04's side, where the narrowing is described as the chapter and the man page
have it; `ex/p2/07-five-rules/` for the gate across the whole grid and for the
load order; `ex/p2/07-load-end-to-end/` for the only rule any test runs against
a database.
