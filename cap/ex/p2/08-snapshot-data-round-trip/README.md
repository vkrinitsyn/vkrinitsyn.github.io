# 08-snapshot-data-round-trip - the directory that is in the path twice

**Class: Simulated** - `paths.py` is a self-contained program, no database, no
sge binary, nothing written, run on the authoring machine, and the output below
is its real output. It is a port of four decisions read out of
`sge/src/dbm_etl.rs`, so it is evidence about the shape of the round trip and
never about the crate's code: where the two disagree the crate is right and
`paths.py` is to be corrected against it. `run.sh`, `src/` and the two config
files need a PostgreSQL and were **not run**: no output is shown for them
anywhere here.
**Requires:** Python 3 for `paths.py` - no arguments, no files touched.
`run.sh` needs the `sge` binary, two databases it may create the schema `app`
in, and the connection lines of `stage1.cfg` and `stage2.cfg`. The bug it walks
into is not 2.6.0's: `dump_to` has put the directory into `data_file` since the
option existed, so any `sge` with `--snapshot_data` will do. No psql, no
cluster, no container runtime.

**Chapter:** 2.08, *Dump, compare, reverse engineer*
**Supports:** the section *A snapshot's data, and the path that breaks its round
trip* - that the relative-path contract is stated three times and the shipped
code does not keep it, and that it is harmless only while the data directory is
the default `./`.

## What it shows

A snapshot with `--snapshot_data` writes a schema file and one CSV per table,
as a pair. The schema file names its CSV in the table's `data_file` key, and the
next migration resolves that name against its own data directory. If the name
is relative, the pair travels. If the name already has a directory in it, the
directory is in the path twice.

**The contract, stated three times, all three the same.** A `data_file` is a
relative name; the loader resolves it against `--snapshot_to`, or against
`--source_dir` when `--snapshot_to` is unset.

| source | status | what it says |
|---|---|---|
| `sge/src/i18n/en_clc.yaml`, `--etl` help | shipped | "Data files specified in YAML 'table.etl.file' field expected to be a relative files names in CSV format. Files will be searched at '--snapshot_to', or at '--source_dir', if '--snapshot_to' is not set." |
| `sge/man/en.h2m` section 12 | shipped | its worked example of the key is a bare `data_file: D1__customer.csv` |
| `cap/p4old/07-etl-extract-transform-load.md` sections 1 and 2 | design | the author's own statement of the pair and the relative name; worked practice, no measurement |

**What the code does instead.** Four lines, in order:

```rust
// Etl::from: the data directory, from --snapshot_to or --source_dir
let dir = if dir.ends_with("/") { dir } else { format!("{}/", dir) };

// Etl::dump_to: the generated name, with that directory in front of it
Ok(format!("{}{}D{}__{}", self.dir, .., .., ftype))

// find_set / find_sets: that whole path assigned into the key
t.data_file = Some(dump_to.clone());

// Etl::deploy_all, the next migration: the directory prepended again
let file = format!("{}{}", self.dir, data_file);
```

All four are **shipped**, `sge/src/dbm_etl.rs`. Nothing in between strips a
directory off, and nothing asserts that `data_file` is relative.

**The committed fixture agrees, and it is the one place the shipped spelling is
written down.** `sge/tests/test_scen/case2/test.result.dump.yaml` carries
`data_file: ./tests/test_scen/case2/D2__test_schema_test_ref_table.csv`, and the
hand-written `S1_2__schema.yaml` beside it carries `data_file: D1__test.csv`.
Both are in the repository, three directories apart, saying opposite things
about the same key. The dumped one is **tested**:
`sge/tests/integration-test4.rs` writes it with
`--snapshot_to=./tests/test_scen/case2/dump.yaml --snapshot_version=2` and
diffs the result against the fixture line by line. Part 2 of the output below
is the model reproducing those two strings from the test's own arguments, which
is the only check available here that the port is right.

**Why nobody has hit it.** `Etl::from`'s fourth branch makes the data directory
`./` when neither `--snapshot_to` nor `--source_dir` is set, and `./` + `./x`
is `./x`. Every spelling that resolves to `./` survives; every spelling that
names a directory breaks. Part 1 is the five pairs.

**What CI does not do.** No test in either repository migrates a database from a
snapshot sge wrote. `integration-test4.rs` re-migrates `case2` from its
hand-written `S1_2__schema.yaml`, not from the `dump.yaml` it has just written;
`integration-test6.rs` reads the two CSVs it dumped straight off the disk and
asserts their text, every type and its NULL form, without going near a load.
The schema half of the round trip is covered - `snapshot`'s YAML is diffed
against a committed expectation in five example directories and three
`test_scen` cases - and the data half of it is not covered at all. **Tested**,
by reading what those tests assert.

## `paths.py`, as run

```
==============================================================================
Part 1 - one snapshot, one migration, five ways round
==============================================================================
Each case is `sge snapshot` with the options on the first line, then
`sge migrate` with the options on the second, reading the schema
file the snapshot just wrote. `data_file` is what the snapshot
records; the path it opens is dir + data_file, both sides' own.

  snapshot: (no --snapshot_to)        migrate: (no option)
  snapshot's data dir        ./
  the CSV written            ./D1__app_t.csv
  the schema file written    ./D1__app.yaml
  data_file recorded in it   ./D1__app_t.csv
  the load's data dir        ./
  the path it opens          ././D1__app_t.csv
  the CSV is there           yes
  a bare name would open     ./D1__app_t.csv

  snapshot: --snapshot_to=out/        migrate: --source_dir=out
  snapshot's data dir        out/
  the CSV written            out/D1__app_t.csv
  the schema file written    out/D1__app.yaml
  data_file recorded in it   out/D1__app_t.csv
  the load's data dir        out/
  the path it opens          out/out/D1__app_t.csv
  the CSV is there           NO - SGE-E412
  a bare name would open     out/D1__app_t.csv

  snapshot: --snapshot_to=out/        migrate: --snapshot_to=out/
  snapshot's data dir        out/
  the CSV written            out/D1__app_t.csv
  the schema file written    out/D1__app.yaml
  data_file recorded in it   out/D1__app_t.csv
  the load's data dir        out/
  the path it opens          out/out/D1__app_t.csv
  the CSV is there           NO - SGE-E412
  a bare name would open     out/D1__app_t.csv

  snapshot: --snapshot_to=out/s.yaml  migrate: --snapshot_to=out/s.yaml
  snapshot's data dir        out/
  the CSV written            out/D1__app_t.csv
  the schema file written    out/D1__app.yaml
  data_file recorded in it   out/D1__app_t.csv
  the load's data dir        out/
  the path it opens          out/out/D1__app_t.csv
  the CSV is there           NO - SGE-E412
  a bare name would open     out/D1__app_t.csv

  snapshot: --snapshot_to=./          migrate: (no option)
  snapshot's data dir        ./
  the CSV written            ./D1__app_t.csv
  the schema file written    ./D1__app.yaml
  data_file recorded in it   ./D1__app_t.csv
  the load's data dir        ./
  the path it opens          ././D1__app_t.csv
  the CSV is there           yes
  a bare name would open     ./D1__app_t.csv

------------------------------------------------------------------------------
  1 both at the default                    the round trip holds
  2 a directory, loaded by --source_dir    the round trip breaks
  3 a directory, loaded by --snapshot_to   the round trip breaks
  4 a named file in a directory            the round trip breaks
  5 the default spelled out                the round trip holds

  Only the two cases whose data directory is `./` hold, and they hold
  by accident: `./` + `./D1__app_t.csv` normalises to the same file.
  Name any other directory and the directory is in the path twice.

==============================================================================
Part 2 - the model against a committed expectation
==============================================================================
sge's own integration test 4 takes a snapshot of its case2 database with
--snapshot_to=./tests/test_scen/case2/dump.yaml, --snapshot_data=
test_ref_table,test_table and --snapshot_version=2, and diffs the result
against the committed tests/test_scen/case2/test.result.dump.yaml. That
fixture's data_file lines are the one place in the repository where the
shipped spelling is written down. The model has to reproduce them.

  the data directory         ./tests/test_scen/case2/
  data_file, test_ref_table  ./tests/test_scen/case2/D2__test_schema_test_ref_table.csv
                             as committed
  data_file, test_table      ./tests/test_scen/case2/D2__test_schema_test_table.csv
                             as committed

  the two hand-written inputs beside it, tests/test_scen/case2/
  S1_2__schema.yaml, carry `data_file: D1__test.csv` and
  `data_file: D1__test_ref.csv` - bare names, as the man page's
  example and the --etl help both say they should be.

  model agrees with the fixture: yes

==============================================================================
Part 3 - and what re-reading that fixture would open
==============================================================================
Nothing in CI migrates from a snapshot sge wrote. Test 4 re-migrates
case2 from its hand-written S1_2__schema.yaml, not from dump.yaml. Had it
re-read its own dump as a schema file, with the same --snapshot_to, the
loader would prepend the directory to a path that already has it:

    reads   ./tests/test_scen/case2/D2__test_schema_test_ref_table.csv
    opens   ./tests/test_scen/case2/./tests/test_scen/case2/D2__test_schema_test_ref_table.csv
    exists  no
    reads   ./tests/test_scen/case2/D2__test_schema_test_table.csv
    opens   ./tests/test_scen/case2/./tests/test_scen/case2/D2__test_schema_test_table.csv
    exists  no

Two further things stand between a snapshot and a migration from it, and
neither is this bug:

  - a snapshot written into a directory is named D<n>__<database>.yaml,
    and migrate reads a schema file only if its name starts with S and
    parses as S<version>__<name> (sge/src/dbm_files.rs, load_dir). The
    file has to be renamed before it is a declaration at all.
  - the CSV's own name carries a D<n>__ prefix, which --etl reads as the
    load order rather than as a deployment version.
```

## How to run it

The model, which is what the output above is:

```sh
python3 paths.py
```

No database, no arguments, nothing written. It prints the five pairs, then the
check against the committed fixture, then the path that fixture would open.

The same five pairs against two real databases:

```sh
$EDITOR stage1.cfg stage2.cfg      # two different databases
sh run.sh
rm -rf out
```

`run.sh` builds the first database from `src/`, snapshots it with its data into
`out/`, renames the snapshot to an `S` name so that `migrate` will read it at
all, and then migrates the second database from that pair twice - once as it
came out, once with the directory stripped off the two `data_file` keys. The
first is expected to fail and the second to succeed.

## What to look for when `run.sh` is run

- **The `data_file` lines after the snapshot.** `out/D1__app_customer.csv`, not
  `D1__app_customer.csv`. If they are bare, the shipped code has been corrected
  since this was written, which is the single most valuable thing anybody could
  find in this directory - the whole section it supports would need rewriting.
- **The error at stage 4: `SGE-E412 cannot read the file out/out/D1__...`.**
  The directory twice. Not "no such table", not a parse error - a path.
- **Stage 4 fails the same way with `--snapshot_to` as with `--source_dir`.**
  Both set the same `dir`, so which option named the directory makes no
  difference. A reader's first guess is that one of the two is the wrong
  option; it is not.
- **Nothing was loaded and nothing was half-loaded.** The failure is
  `File::open` in the collecting loop, before any CSV is read, so the second
  database has the tables and no rows, and the history holds no `D` row
  (**shipped**, `Etl::deploy_all` is two loops; `ex/p2/07-five-rules/` is where
  that order is argued).
- **Stage 5 loads both files.** `app.customer` before `app.order_line`,
  because a load sorts by the count of a declaration's own foreign-key columns
  and the parent has none.
- **The CSV text itself.** `app.order_line`'s middle row has a NULL `qty`.
  Every type's CSV form and its NULL spelling are asserted in
  `sge/tests/integration-test6.rs` - a NULL text is `\NULL` and the literal
  string `NULL` is `NULL` - so a surprise in the values belongs there rather
  than here.

## What it cannot show

- **`paths.py` is a port, not the product.** Four Rust expressions rewritten in
  Python. Its only check is Part 2, where it has to reproduce two strings a CI
  diff holds; everything else it prints is a prediction, and `run.sh` is how to
  settle it.
- **Nothing here was run against a database.** No row count, no CSV text, no
  error transcript and no timing appears in this directory.
- **And no public check takes this path either**, which is why the class is
  Simulated rather than Verified. sge's walkthroughs do now run unattended -
  assertion E1 of the `e2e` workflow, run `46928947673` of 2026-12-02 - and
  one of the sixteen, `examples/etl`, does take a `--snapshot_data` snapshot.
  It takes it into the default `./`, so the name it records is
  `./D1__test_schema_test_copy.csv`, and the step that loads the rows back
  reads the bare name in the hand-written `S1_0__schema.yaml` beside it rather
  than the schema file the dump wrote. So the one case the five pairs call
  harmless is the only case any assertion exercises, and the four that break
  are exercised by nothing.
- **Whether the fix is the writer or the reader.** Stripping the directory in
  `dump_to` and stripping it in `deploy_all` both make the five pairs hold, and
  they are not the same change for a hand-written `data_file` that names a
  subdirectory of its own - `sub/rows.csv`, which the contract permits and
  which only the reader's fix keeps working. No source read for the chapter
  says which was meant. **Asserted** here as an open question, and the chapter
  lists it.
- **A wildcard, and masking.** `--snapshot_data` takes names only: any `*` ends
  in `SGE-E403` (**shipped**, `Etl::find_set`'s `etl.no_schema_table`, and the
  option's own help says "a wildcard (*) is not supported yet"). Table patterns
  and value masking are open items in `sge/TODO.md`, with a masked view after a
  colon as today's workaround, and nothing here exercises one.
- **The `etl:` key.** The author's article shows a result whose key is `etl:`
  rather than `data_file:`, and 2.6.0's release note records the examples being
  corrected from `etl: file:` to `data_file:` because schema validation refuses
  the old spelling (SG-E009). Chapter 2.07 owns the load rules and that
  divergence; this directory writes `data_file` only.
- **The full data snapshot.** `sge/TODO.md` asks for a `pg_dump`-based data
  snapshot "for featuring reverse eng". It is **not built**, and this directory
  is about the CSV pair that exists.

## Source

`sge/src/dbm_etl.rs`, read entire for the four decisions `paths.py` ports:
`Etl::from`, the four directory branches and the trailing slash;
`Etl::dump_to`, the highest `D<n>` ending in the same suffix plus one, the
`--snapshot_version` override with each `.` an `_`, and the directory in the
returned name; `Etl::find_set` and `find_sets`, which assign that whole path
into `t.data_file` and raise `SGE-E403` for a name no schema has;
`Etl::extract`, which writes the CSV with its header; `Etl::dump_loaded`, which
names the schema file `D<n>__<database>.yaml` when `--snapshot_to` is a
directory; and `Etl::deploy_all`, `let file = format!("{}{}", self.dir,
data_file)`, with the `File::open` that fails the whole pass.
`sge/src/dbm_files.rs`, `load_dir` and `parse_type`, for the rule that only a
name starting with `S` and parsing as `S<version>__<name>` is read as a schema
file, and for the `D<n>__` prefix read as a load order.

`sge/src/i18n/en_clc.yaml` for the relative-path rule in `--etl`'s help, for
`--snapshot_data`'s generated name and its unsupported wildcard, and for
`--snapshot_to`'s directory rule. `sge/locales/etl.yml` for `SGE-E403`
`etl.no_schema_table` and `SGE-E412` `etl.cannot_read`, quoted by code rather
than by text. `sge/man/en.h2m` section 12 for the bare `data_file:
D1__customer.csv`.

`sge/tests/integration-test4.rs` and the committed
`sge/tests/test_scen/case2/test.result.dump.yaml`,
`test.result.dump.yaml.out` and `dump.yaml` for the directory-qualified key,
with `S1_2__schema.yaml` beside them for the bare one;
`sge/tests/integration-test6.rs` for the two dumped CSVs read straight off the
disk, every type and its NULL form, and for `--snapshot_to` a directory naming
`D1__public_types.csv` and `D1__<database>.yaml`.
`sge/.github/workflows/coverage.yml`, the whole `cargo test` with the server
binaries installed on every push and pull request, for what makes those
fixtures **tested**; `sge/.github/workflows/e2e.yml` with `sge/e2e/run.sh`
step E1 and `sge/examples/etl/test.sh` for the one `--snapshot_data` run any
assertion makes, in run `46928947673` of 2026-12-02. `sge/TODO.md` for the
wildcard, the masking and the unbuilt data snapshot.
`sge/release-notes/2.6.0.md`, *Fixed*, for `data_file` replacing `etl: file:`
in the examples.

`cap/p4old/07-etl-extract-transform-load.md` sections 1, 2 and 5 for the
author's statement of the pair and the relative name, and for the `etl:` key
its result shows. **Design** and worked practice, undated, carrying no
measurement. Chapter 2.08 for the argument, chapter 2.07 for the load rules,
and `ex/p2/07-five-rules/` for the collect-then-load order this directory's
stage 4 ends in.
