# 02-target - a target filters the scan, not the run

**Class: Verified** - the example is `sge/examples/versions/`, a shipped
directory whose own `test.sh` deploys it at `--target=1` and then at
`--target=2` and diffs both schemas against golden files; CI deploys it to a
fresh PostgreSQL on every push and on a daily cron (step E1 of
`sge/e2e/run.sh`, `sge/.github/workflows/e2e.yml`: sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed).
`sge/tests/integration-test1.rs` does the
same thing with five types at 1.1 and 1.2, and
`a_target_and_no_recursion_narrow_what_is_loaded` in `sge/src/dbm_files.rs`
asserts the filter with no database at all. `target_cases.rs` is a verbatim
copy of the two unit tests. Nothing was re-run here and no transcript is
shown.
**Requires:** `run.sh` needs a checkout of `sge`; half 1 a container runtime,
half 2 the PostgreSQL server binaries, half 3 cargo alone. `phases.sh` needs
the `sge` binary and a database - the scan happens after the connection is
made, so even `--dry_run` connects. All **not run**.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §The order is version by version, and `--target` cuts the scan -
that a file past the target is absent rather than skipped, that an
unversioned repeatable is below every target, and that a schema taken to 2.0
with versioned scripts held at 1.4 is one command.

## What it shows

**The same directory, deployed twice, with two different schemas as the
answer.** `sge/examples/versions/` holds `V1_0__table.sql`, which creates
`test_schema.test_table`, and `V2_0__table.sql`, which adds
`test_schema.test_ref_table`, a column and a foreign key. Its `test.sh`
migrates to `--target=1`, dumps the schema in YAML and in SQL, diffs both
against `test1_result.yaml` and `test1_result.sql`, then migrates to
`--target=2` and diffs against the second pair. The first pair is the whole
claim: after `--target=1` there is no `test_ref_table`, no `tr` column and no
foreign key, although all three were sitting in the directory the whole time.

**And the same again with five types.** `sge/tests/integration-test1.rs` runs
`sge/tests/test_scen` twice over - once at `target=1.1`, once at `target=1.2`
- comparing the resulting schema against `case1/test.result` and
`case2/test.result`, and then asserting the deployment read-out's version,
`script_tag` and `executed_by` for each. Same directory, two targets, two
expected results, on every push.

**The filter is applied while the directory is read.** That is the part worth
a unit test rather than a database, and it has one:
`a_target_and_no_recursion_narrow_what_is_loaded` asserts that with
`target=1.1` the map of versioned scripts holds `nested/V1__n.sql` and
`V1_1__init.sql` and *not* `V2__more.sql`. The file past the target is not in
the collection the run walks. "Skipped" would be a different implementation
and a different failure mode.

**A repeatable with no version in its name is below every target.**
`flyway_file_names_parse` asserts it directly: under a filter of 1.0.0,
`V1_2__init.sql` is `None` and `R__view.sql` is still `0.0.0`. So a target
that holds the schema at 1.1 does not hold the mutable repeatables back, and
there is no setting involved - it falls out of the version grammar.

**Each phase has its own filter, which defaults to `--target`.**
`--pre_deploy`, `--schema_deploy`, `--version_deploy` and `--rr_deploy` are
four `FileFilter`s built from four settings, each defaulting to `--target`,
itself `*`. So a schema taken to 2.0 with versioned scripts held at 1.4 is one
command, not a sequence of two runs. `phases.sh` is those commands, under
`--dry_run` throughout.

## How to run it

```sh
export SGE=/path/to/sge
sh run.sh                                 # all three halves, in the sge tree

# or by hand:
cd "$SGE" && ./test.sh versions           # --target=1, then --target=2
cd "$SGE" && ./test.sh versions psql      # ...and keep the container up
cd "$SGE" && cargo test --test integration-test1
cd "$SGE" && cargo test --lib dbm_files   # the filter, with no database

export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...   # sge reads these
export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD" \n       PGDATABASE="$DB_NAME"                                # psql reads these
export SRC="$SGE/tests/test_scen"
sh phases.sh                              # the four phase filters
```

## What to look for

- **In `test1_result.sql`, what is not there.** No `test_ref_table`, no `tr`
  column, no `fk_test_schema_test_table_test_ref_table`. The file that adds
  all three is in the directory and was never read.
- **In `test1_result.yaml`, `sge_history` is there and `test_ref_table` is
  not.** The history table is deployed by the same declarative mechanism it
  records, so it appears in the snapshot of any database the tool has
  prepared. That is chapter 02's baseline, not this example's target.
- **In `target_cases.rs`, the assertion is about a map and not about a run.**
  `fm.versions.values()` is the set of files the scan loaded. Reading it as a
  list of what will execute is the point: the two are the same thing.
- **In `phases.sh` runs 4 and 5, read which files each run loaded**, not what
  it would have executed. Under `--dry_run` the plan is the scan's output, and
  a file past its phase filter does not appear in it at all.
- **`--target=0.1` in run 3 still loads the unversioned repeatable.** If it
  did not, a mutable `R` could never be deployed to a database being held at
  an older schema, which is the arrangement the type exists for.

## What it cannot show

- **Nothing was run here.** Halves 1 and 2 of `run.sh` need databases this
  machine cannot start; half 3 needs a Rust toolchain and re-runs what CI
  already runs; `phases.sh` needs a database. No output appears in this
  directory.
- **`phases.sh` has no golden file.** Nothing in the shipped tree deploys one
  phase to one version and another phase to another, so the fourth and fifth
  commands there are the mechanism exercised and not a result checked against
  anything. The mechanism is four settings with one default; the usefulness
  of the combination is the author's claim.
- **A duplicate version is not covered.** No source states a policy on two
  files at one version for one type, and the map they are inserted into would
  keep one of them. This directory does not demonstrate it, because what the
  product intends is unknown - the chapter lists it as something to verify
  before publication.
- **No timings.** How much a target saves, how long either half takes - not
  measured anywhere, and not invented here.

## Source

The per-phase filters are `sge/src/dbm_files.rs`: `FileFilters::new` builds
four `FileFilter`s from `pre_deploy`, `schema_deploy`, `version_deploy` and
`rr_deploy`, each via `cfg.get_def(field, cfg.get_def("target", "*"))`, and
`FileFilter::parse_type` returns `None` for a version above the filter, so the
file is never inserted. `semver_parse("")` is `0.0.0`. All **shipped**. The
four defaults, and `--target`'s own `*`, are `sge/src/i18n/en_clc.yaml`:
**shipped**.

`sge/examples/versions/` with its `test.sh` and its two pairs of golden files
is the worked directory, run in CI as step E1 of `sge/e2e/run.sh`
(`sge/.github/workflows/e2e.yml`), on every push and on a daily cron - run
`46928947673` of 2026-12-02, 51 assertions and none failed: **tested**.
`sge/tests/integration-test1.rs` over `sge/tests/test_scen`, at `target=1.1`
and `target=1.2`, is run by `cargo test` on every push
(`sge/.github/workflows/coverage.yml`): **tested**. The two unit tests
`target_cases.rs` copies are in the same CI run: **tested**.

That a schema at 2.0 with versioned scripts at 1.4 is one command is
**derived** from the four independent filters - no test covers the
combination, and no shipped example uses it. That it is a useful thing to be
able to do is **asserted**, the author's.
