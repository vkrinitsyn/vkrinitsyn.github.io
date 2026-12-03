# 07-data-file-or-etl - one key, two spellings, and which one is read

**Class: Verified** - the claims this directory rests on are read off files in
the two repositories and asserted by named tests that run in the products' own
CI. Two of them are `schema_guard`'s: `a_file_with_an_unknown_field_is_refused`
in `schema_guard/src/lib.rs` for the validator's refusal of an undeclared table
key, and `test_schema` in the same file for `data_file` parsed off the library's
own live fixture. They run by `cargo test` in both matrix cells of
`schema_guard/.github/workflows/ci.yml`, whose run `46926610278` of 2026-12-02
passed. That is the citation because sge's workflows do not run a dependency's
unit tests. The four worked ETL directories quoted below are read as they stand
in the repository, and `e2e/run.sh` step E1 puts every one of them against a
fresh PostgreSQL 14 in Docker: sge's `e2e` workflow, run `46928947673` of
2026-12-02, 51 assertions and none failed. The two YAML files and `run.sh` here
were written for the book and were **not run**: they show no output at all, and
the one claim they would settle is marked **derived** where it appears.
**Requires:** nothing to read the cited files and assertions. For `run.sh`,
`psql` and the `sge` binary, a database you may create the schema `ref` in, and
the four connection lines of `sge.cfg`. No cluster, no container runtime.

**Chapter:** 2.07, *Dictionaries and built-in ETL*
**Supports:** the section *The field is `data_file`, not `etl: file:`* - the key
the parser reads, the orphan definition beside it, the refusal of a key the
format does not declare, and the places the older spelling still holds.

## What it shows

Two directories with the same two tables in them, differing in one key, and the
list of places each spelling still appears.

**`data_file` is the key, and it is one line of the parser.** A table's
declaration is read from `input["data_file"]` and from nowhere else:

```rust
let etl = &input["data_file"];
...
data_file: if etl.is_null() { None } else { etl.as_str().map(|s| s.to_string()) },
```

(**shipped**, `schema_guard/src/table.rs`). The local variable is still called
`etl`, which is the whole history of this question in one identifier.

**The format definition declares `data_file`, and defines `etl` as an orphan.**
`schema_guard/src/schema.yaml` lists the table's items - `tableName`,
`description`, `constraint`, `sql`, `transaction`, `columns`, `triggers`,
`data_file`, `data`, `owner`, `grant`, `labelAdmin`, `security` - with
`data_file` carrying the comment "etl to and from the file specified". The same
file also defines, forty lines earlier:

```yaml
uri: etl
schema:
  type: object
  items:
    file:
      type: string
```

and nothing in the file holds a `$ref: etl` (**shipped**). A definition no
table refers to is not a key a table may carry.

**A table key the definition does not declare is refused, by name.** The
vendored validator still guards the file format, and the CI test says so in
four lines:

```rust
let file = |extra: &str| format!("database:\n  - schemaName: s\n ... {}", extra);
assert!(load_schema_from_src(file("")).is_ok());
let e = load_schema_from_src(file("          colour: red\n")).unwrap_err();
assert!(e.starts_with("SG-E009 ") && e.contains("colour"), "{}", e);
```

(**tested**, `schema_guard/src/lib.rs`,
`a_file_with_an_unknown_field_is_refused`; `SG-E009` is
`"SG-E009 Schema validation error: %{err}"`, `schema_guard/locales/lib.yml`).
The test uses `colour`, not `etl`. **That `etl:` under a table would be refused
the same way is therefore derived** - from the parser, the definition and this
test read together - and no recorded run settles it. `designed/` is the file
that would; `run.sh` is how.

**The current key is in the live fixtures and in the man page.** Three places
carry it and all three are exercised:

| where | how it is exercised | status |
|---|---|---|
| `schema_guard/tests/example.yaml` | `test_schema` asserts `t.data_file == Some("data.cvs")` | tested |
| `sge/tests/test_scen/case2/S1_2__schema.yaml` | walked against a live PostgreSQL by `integration-test4.rs` | tested |
| `sge/man/en.h2m` section 12 | documents it: "A table in an S file can name a CSV file, with a header row, to load into it: `data_file: D1__customer.csv`" | shipped |

**All four of the product's worked ETL example directories declare the shipped
key, and all four run.** That is the half of this question a reader is most
likely to meet, because those four directories are what the part's plan names
as chapter 2.07's source.

All four declare `data_file:` (**shipped**, read in the repository):

```
sge/examples/etl/S1_0__schema.yaml       data_file: D1__test.csv
                                         data_file: D1__test_ref.csv
                                         data_file: D1__test_schema_test_copy.csv
sge/examples/s1etl/S1_0__schema.yaml     data_file: test.csv
sge/examples/s2etl/S1_0__schema.yaml     data_file: D1__test.csv
                                         data_file: D1__test_ref.csv
sge/examples/s3etl/S1_0__schema.yaml     data_file: D2__test.csv
                                         data_file: D1__test_ref.csv
```

And CI runs them. There are seven workflows - `apt`, `audit`, `coverage`,
**`e2e`**, `sbom`, `scout` and `trivy` - and `e2e` is the one that reaches the
examples: it builds the binaries and calls `e2e/run.sh`, whose first step is

```sh
for t in "$ROOT"/examples/*/test.sh; do
	ex="$(basename "$(dirname "$t")")"
	if ! pg_up sge-e2e-pg "$PGP"; then bad "E1 $ex: PostgreSQL $PG_VERSION did not start"; continue; fi
	if PGPASSWORD=pwd "$t" "$PGP" >"$WORK/example-$ex.log" 2>&1; then ok "E1 examples/$ex"
```

(**shipped**, `sge/e2e/run.sh`) - every example's own `test.sh` against a fresh
PostgreSQL 14 in Docker, on every push, on every pull request and on a daily
schedule. Each of the four ETL directories ends its `test.sh` by diffing its
rows and its history against expected files beside it, so those files are
**tested** and not merely present: sge's `e2e` workflow, run `46928947673` of
2026-12-02, completed success in 5m50s, and its log ends
`== e2e: 51 passed, 0 failed` with the sixteen E1 directories among them.
`sge/test-all.sh` - the script the chapter names - runs the same set by hand
against a local PostgreSQL; it is a second way in, not the only one.

**What the old spelling still holds.** Four places, and the first is the one
users meet:

| where | what it says | status |
|---|---|---|
| `sge/src/i18n/en_clc.yaml` | `table.etl.file`, four times: in `migrate`'s long help, in its worked two-table example, and twice under `--etl` | shipped |
| `sge/examples/s2etl/README.md`, `s3etl/README.md` | "then proceeds to the files from the `etl:` section" - prose beside a YAML file that no longer has one | shipped |
| `cap/p4old/07-etl-extract-transform-load.md` | three times: a snapshot's output, the worked 1.2 schema, and the clean-load section's phrase for "tables with etl.file" | design |
| the same article | `--snapshot-data`, hyphenated, where the shipped flag is `--snapshot_data` | design |

So the state of the question is this. `data_file` is the shipped name and
`etl: file:` was the designed one; the four worked directories carry the shipped
name and are run in CI; and what is left stale is the command-line help, two
example READMEs' prose, and the article.

## How to run it

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema ref cascade'
```

`run.sh` migrates `shipped/` and then `designed/` against the same database,
dropping the schema and the `D` history rows in between, and prints what each
run did. A refusal on the second is the result, not a script failure, so it
does not stop there.

The parts that need no database, from the `schema_guard` repository root - the
repository whose CI runs them:

```sh
cargo test a_file_with_an_unknown_field_is_refused
cargo test test_schema
```

And the four directories, from the `sge` repository root - the first against a
local PostgreSQL, the second in Docker as CI runs it:

```sh
./test-all.sh
e2e/run.sh
```

## What to look for when `run.sh` is run

- **Run 1: `ref.tax_band` at two rows and `ref.holiday` at two rows.** Both
  files were named with `data_file:` and both were read. `holiday`'s CSV header
  is `name` alone, with no `id`, so the two tables also exercise the two
  statement paths in one pass - chapter 2.07's section on what a row becomes.
- **Run 1's `D` rows: two of them, `source` holding the file name.** The file
  name is a `D` row's whole identity; `ex/p2/07-load-end-to-end/` is where that
  matters.
- **Run 2: `SG-E009`, and the key name in the message.** That is the claim this
  directory marks derived. If instead the migration succeeds, then `etl:` is
  accepted somewhere the parser read does not show, and the chapter's whole
  section needs rewriting rather than correcting.
- **Run 2 after the refusal: no tables in `ref`.** The validator runs before
  any statement, so a refused file leaves nothing behind. If `ref.tax_band`
  exists with no rows, the refusal came later than the schema deploy and the
  order in chapter 2.03 is what to read next.
- **Neither run needs `--etl`.** The default rule is apply. Nothing here is
  about which rule; `ex/p2/07-five-rules/` is.

## What it cannot show

- **It is not run, so the refusal is expected rather than recorded.** No
  `SG-E009` text, no banner, no row count appears in this directory.
- **That the four directories declare `data_file:` is a reading; that they pass
  is a run.** The declarations are read off the four files. The passing is
  `e2e.yml`'s, asserted on every push and recorded in run `46928947673`, which
  is a named public check and not an inference from the workflow's text.
- **When the four directories changed spelling is not recorded here.** This
  tree reads files, not history.
- **The help text is stale and nothing here fixes it.** A reader who runs
  `sge help migrate` is still told `table.etl.file`. That is the practical cost
  of the divergence and it is a documentation defect, not a behaviour.
- **The orphan `etl` definition's purpose is unknown.** Whether it is a
  leftover or a reservation is not stated anywhere, and chapter 2.07 leaves it
  open rather than guessing.

## Source

`schema_guard/src/table.rs` for `let etl = &input["data_file"]` and the field it
fills; `schema_guard/src/schema.yaml` for the table's declared items, for
`data_file` among them with its comment, and for `uri: etl` with no `$ref` to
it anywhere in the file; `schema_guard/src/lib.rs` for the two named tests,
`a_file_with_an_unknown_field_is_refused` and `test_schema`;
`schema_guard/locales/lib.yml` and `locales/validation.yml` for `SG-E009` and
for the validator's own per-line messages; `schema_guard/tests/example.yaml` for
the fixture the second test reads.

`sge/examples/etl`, `s1etl`, `s2etl` and `s3etl` - their `S1_0__schema.yaml`
files for the key each declares today, their `test.sh` files for the diffs
against `test_result.txt`, `log_result.txt` and `test_copy_result.txt`, and
`s2etl/README.md` and `s3etl/README.md` for the prose that still says `etl:`.
`sge/test-all.sh` for the by-hand run of all of them. `sge/e2e/run.sh` step E1
and `sge/.github/workflows/e2e.yml` for the CI run, its PostgreSQL 14 in
Docker, and its schedule; sge's `e2e` workflow, run `46928947673` of
2026-12-02, for the run they passed in; the seven files in
`sge/.github/workflows/` for the list.

`sge/src/i18n/en_clc.yaml` for the four `table.etl.file` mentions and for
`--etl`'s own help. `sge/man/en.h2m` section 12 for the man page's `data_file:
D1__customer.csv` and its worked `--etl=clean --snapshot_data=shop.customer`
invocation - the only document in either repository that spells both the key
and the scope the way the code reads them. `sge/README.md` line 84 for the
feature list's "simple ETL for extraction on snapshot and load data on
migration". The release this was read at is 2.6.0, tagged `v2.6.0` and on
crates.io as `schema_guard` 2.6.0 since 2026-12-02T16:53:17Z, the crate's
newest version; 2.6.1 is `rollout.md` and a version line and changes no code,
so nothing here turns on it.

`sge/tests/test_scen/case2/S1_2__schema.yaml` with
`sge/tests/integration-test4.rs` for the live fixture that carries the current
key;
`ex/p2/07-load-end-to-end/` walks that case by hand.

`cap/p4old/07-etl-extract-transform-load.md` for the author's three `etl:`
mentions and for `--snapshot-data`. **Design** position, undated, naming the
tool by its former name.

Chapter 2.07 for the argument, `ex/p2/07-five-rules/` for what `--etl` and
`--snapshot_data` then do with the file this key names, and `ex/p2/02-names/`
for the file-name grammar the `D1__` prefix belongs to.
