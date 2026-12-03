# 08-snapshot-and-mark - the first line of a snapshot, five times over

**Class: Verified** - the source files under `step1/`, `step2/` and `step3/`
are lifted verbatim from `sge/src/dbm_rollout_test.rs`,
`two_migrations_snapshotted_and_compared`, which runs in sge's CI on a
throwaway PostgreSQL it starts itself; the marks and indexes quoted below are
that test's own assertions, with the names of the tests that make them.
`run.sh` adds the two command-line cases the test has no way to make - a
snapshot into a directory, and `--snapshot_version` - and **was not run here**,
so nothing is shown under it; the authoring machine has no PostgreSQL and no
`sge` binary. The committed expectations quoted below are diffed against a
fresh snapshot by **assertion E1** of sge's `e2e` workflow, and the mark a roll
leaves on a snapshot by **assertion D1** of the same run: `46928947673` of
2026-12-02, 51 assertions and none failed.
**Requires:** for the quoted half, nothing - it is read out of sge's test
suite. For `run.sh`: the `sge` binary at **2.6.0 or later**, since the mark is
2.6.0's - and 2.6.0 is on crates.io as `schema_guard` 2.6.0, published
2026-12-02 at 16:53:17Z, so that is a version you can install; a database you
may create a schema called `app` in; and the four connection lines of
`sge.cfg`. No psql, no cluster, no container runtime.

**Chapter:** 2.08, *Dump, compare, reverse engineer*
**Supports:** the section *What `sge snapshot` writes, and the mark it starts
with* - the file-naming rules, the `source:` line, and the mark: what it
carries, where it may be, that no history means no mark, and that a snapshot
carrying one is a schema file still.

## What it shows

Five snapshots of one database and the first line of each. Every rule below
is transcribed from a source, with its status.

| rule | status | where |
|---|---|---|
| `--snapshot_to` takes a file, or a directory, where the name becomes `D<next>__<database>.yaml` | shipped | `sge/src/i18n/en_clc.yaml`, `snapshot_to`; `dump_to` in `sge/src/dbm_etl.rs` |
| `<next>` is one above the highest `D` file in that directory **ending in the same suffix**; a `D` whose number does not parse is passed over | tested | `a_snapshot_file_is_numbered_after_the_last`: an empty directory gives `D1__t.csv`; with `D7__t.csv`, `Dx__t.csv` and `D9__other.csv` there it gives `D8__t.csv` |
| `--snapshot_version` replaces the number, each `.` becoming `_` | tested | the same test: `1.2` gives `D1_2__t.csv` |
| A snapshot carries `source: postgres.<major>`, read from `server_version_num` | shipped | `LoadResult::load` in `sge/src/dbm_log.rs`; since 2.4.0, 2026-11-19 |
| A YAML snapshot starts with `# sge-mark: {"version":...,"tag":...}` | tested | `a_snapshot_starts_with_its_mark` asserts the line, byte for byte |
| The mark is read only among the comments the file opens with | tested | the same test: a mark written after `database:` is not found |
| No history, no mark - and an empty mark writes no line at all | tested | the same test, `Mark::default().line()` is the empty string |
| A snapshot with a mark parses as a schema file | tested | the same test loads it as YAML and finds `database:`; the live test re-parses a real one with `parse_yaml_schema` |
| `version` is the **highest** successful `V` version for the run's target, by semver - not the last one applied | derived | `mark()` in `sge/src/dbm_rollout.rs` keeps the maximum, while the doc comment and the chapter both say "last" |
| `tag` comes from `R` rows only: the tag the R scripts last ran with | shipped | the same function, and its doc comment |
| A history that cannot be read is logged and the snapshot written anyway | shipped | `marked` in `sge/src/lib.rs` |
| A JSON snapshot has no mark | shipped | `marked` returns the text unchanged when the format is not YAML |

**The three marks, as the live test asserts them.** `step1/`, then `step2/`,
then `step3/`, with the run tags `v1`, `v2`, `v3`:

| after | version | tag | why |
|---|---|---|---|
| nothing | - | - | the test asserts the snapshot does **not** start with the mark |
| step 1 | `1.1` | `v1` | `V1_1` is the only V; `R1_1` ran under `v1` |
| step 2 | `1.2` | `v2` | `V1_2` is higher; the R file changed, so it ran again, under `v2` |
| step 3 | `1.3` | `v2` | `V1_3` is higher - and the tag **stays at `v2`**, because the R file did not change and so did not run under `v3` |

All four rows are **tested**: `two_migrations_snapshotted_and_compared`
asserts each `Mark` value. The last row is the one worth stopping on. A mark
is not a record of the run that took the snapshot; it is a record of the last
run that applied something. Read as "the state this file was taken at", it is
right. Read as "the release this file belongs to", it is wrong whenever the R
scripts did not change.

**What the mark's line looks like.** `Mark::line` is asserted byte for byte -
`# sge-mark: {"version":"1.4.0","tag":"v1.4 it's"}` and a newline - and an
empty field is left out of the JSON. Putting that format together with the
table above gives, for step 1, `# sge-mark: {"version":"1.1","tag":"v1"}`.
That composition is **derived**: the two halves are each asserted, and no test
asserts the composed line for this particular run.

**Two committed snapshots, with and without a mark.** Both are expectations
that CI diffs a real snapshot against - `e2e/run.sh` E1 runs every example on
a fresh PostgreSQL, and `tests/integration-test.rs` migrates each `test_scen`
case and compares its snapshot line by line. **Tested**, run `46928947673` of
2026-12-02:

- `sge/tests/test_scen/case1/test.result.yaml` opens
  `# sge-mark: {"version":"1.1"}` and then `source: postgres.$VERSION`. No
  `tag` key: that case sets no `script_tag`, and an empty field is not
  written.
- `sge/examples/baseline/test_result.yaml` opens `source: postgres.14` and has
  **no mark**. That example runs `prepare` only, so the history table exists
  and holds no successful `V` or `R` row - exactly the "no history, no mark"
  case, from the direction nobody plans for: a history table that is there and
  empty of the two kinds the mark reads.

That pair is also the chapter's one correction, and the correction has a
second half worth more than the first. Ten committed YAML expectations are
diffed against a real snapshot in CI - seven in `sge/examples/`, three in
`sge/tests/test_scen/`. Eight of the ten open with `source:`, and five of those
eight carry the mark above it. 2.6.0's release note records the regeneration
under *Fixed*. So the chapter's "not one committed YAML expectation carries the
`source:` line or the mark" is the wrong way round: most of them do, and the
first line of a snapshot is covered by the example suite rather than only by
unit tests. **Tested**.

Which three of the eight have no mark is the rule rather than an omission.
`examples/baseline/test_result.yaml` runs `prepare` only;
`examples/schemas/test1_result.yaml` runs `S` files only; and
`tests/test_scen/case0/test.result.yaml`'s case holds only an `after.sql`,
which is recorded in no history row at all. The mark reads successful `V` and
`R` rows alone, so a database migrated purely declaratively has a full history
and no mark (**tested**, by those three fixtures against `mark()`'s
`source_type in ('V', 'R')`).

The remaining two are stale and their comparisons cannot pass.
`examples/schemas/test2_result.yaml` and `examples/versions/test2_result.yaml`
both open with `database:` - no mark, no `source:` - while `sge snapshot`
writes `source:` unconditionally, from `LoadResult::load` (**shipped**,
`sge/src/dbm_log.rs`; "postgres" with no version when the setting cannot be
read, never nothing). Each is the *second* comparison of a two-step example
whose first comparison was regenerated: `test1_result.out.yaml` is committed
beside it and matches its expectation, and no `test2_result.out.yaml` is
committed at all, which is what a run that stopped at the second `diff` leaves
behind. **Derived**, from the fixtures and from the line that writes `source:`;
running `examples/schemas/test.sh` is how to settle it, and this directory's
`run.sh` is not that run.

**The indexes in the same snapshot**, since this is the run that produces
them and `ex/p2/08-what-a-snapshot-keeps/` is where the rule is argued. The
live test asserts, on the snapshot re-parsed as a schema file: column `a` and
column `b` both carry `t_ab_ix`, which is how a composite index is written;
`email` carries `unique: true`; and `id` carries **no** index at all, because
a primary key's index is the column's `primaryKey`. **Tested**.

## How to run it

The quoted half needs only sge's own test suite:

```sh
cd sge && cargo test dbm_rollout                  # the seven unit tests
cd sge && cargo test two_migrations_snapshotted   # the live one, needs initdb
```

The live test skips itself with a message when no PostgreSQL server binaries
are installed (`PG_BIN`, or `/usr/lib/postgresql`), so a pass on a machine
without them is not evidence. CI installs them.

The command-line half, which was not run for the book:

```sh
$EDITOR sge.cfg                 # the four connection lines
sh run.sh                       # three migrations, five snapshots
psql -c 'drop schema app cascade'
```

`run.sh` copies `step1/`, `step2/` and `step3/` into `./src` in turn, because
the second step *changes* `R1_1__v.sql` and the third leaves it alone, which
is the whole mechanism behind the tag. It prints the first line of each
snapshot it writes and nothing else about it.

## What to look for when it is run

- **Snapshot 0 has no mark line.** `source:` is the first line. If a mark
  appears here, this database has an `sge_history` with a successful `V` or
  `R` row for this target already, and the rest of the run will read oddly.
- **Snapshot 2's mark says `1.2` and `v2`.** Both moved.
- **Snapshot 3's mark says `1.3` and `v2`.** The version moved and the tag did
  not. This is the finding, and it is the one line of `run.sh` worth keeping.
- **The two files in `out/` after 3a and 3b.** One named by sge -
  `D<next>__<database>.yaml`, numbered past the `D` files already there - and
  one named `D9_1__<database>.yaml`. If the second is `D9.1__...`, the dot was
  not replaced and the shipped rule has changed.
- **`sge info` beside the snapshots.** It prints the version from the history
  and reads nothing from the catalog. Change a column by hand, run both again,
  and only the snapshot moves - which is the disagreement the chapter calls
  the finding.

## What it cannot show

- **Nothing in this directory was run here.** The marks and indexes above are
  sge's test suite's assertions, quoted with the test names. This directory is
  the shortest path to re-running them plus the two command-line cases the
  test cannot express.
- **The mark end to end on the command line.** The mark, the indexes and
  `sge diff` are 2.6.0's, which is published - `schema_guard` 2.6.0 on
  crates.io at 2026-12-02T16:53:17Z, the crate's newest version, an
  **external** fact. What a named check covers is the mark written by the
  library and the mark a diff file carries (D1); the two cases `run.sh` adds -
  a snapshot into a directory, and `--snapshot_version` - are asserted by
  `a_snapshot_file_is_numbered_after_the_last` over file names and by no run
  against a server. The release's Docker image is three and a quarter hours
  behind the crate, so take the crate if the two could differ for you.
- **A log database.** `marked` reads the mark on the log connection when the
  run has a primary log database and on the target otherwise (**shipped**,
  `sge/src/lib.rs`), so a snapshot of a database whose history lives elsewhere
  is marked from elsewhere. `sge.cfg` here sets no log database on purpose;
  `ex/p2/01-logdb/` is the other arrangement.
- **What a snapshot costs.** No timing, no output size and no lock profile for
  `sge snapshot` against a catalog of a stated size appears in any source read
  for the chapter, and nothing here measures one. The snapshot reads inside a
  transaction (**shipped**, `snapshot_text` opens one); how long that
  transaction is held on a large catalog is unmeasured.
- **The `source:` line's own mapping.** It names the vendor and version a
  schema was taken from, and what reads it is `schema_guard_tokio::mapping` on
  apply. Chapter 16 owns that; nothing here converts anything.

## Source

`sge/src/dbm_rollout.rs` for `MARK`, `Mark::line`, `Mark::of` and the
`mark()` query - the history table tested for with `to_regclass`, the rows
filtered to successful `V` and `R` for the run's target with the cluster's own
`yt:` rows excluded, the version kept as the semver maximum and the tag taken
from the last `R` row. `sge/src/dbm_rollout_test.rs` for the assertions:
`a_snapshot_starts_with_its_mark` (the line byte for byte, the mark among
leading comments only, the empty mark writing nothing, the snapshot still
parsing as a schema file) and `two_migrations_snapshotted_and_compared` (the
source files this directory lifts, the three marks, the four index
assertions). `sge/src/lib.rs` for `marked` - the log connection when the run
is a primary one, the warning when the history cannot be read, no mark on a
JSON snapshot - and for `Pg::start`, which is why the live test skips itself
without PostgreSQL. `sge/src/dbm_log.rs` for `LoadResult::load` reading
`server_version_num` into `source`. `sge/src/dbm_etl.rs` for `dump_to` and
`Etl::from`, with `a_snapshot_file_is_numbered_after_the_last` for the
numbering and `--snapshot_version`. `sge/src/i18n/en_clc.yaml` for the
`snapshot_to`, `snapshot_version` and `snapshot` help. `sge/README.md`'s
*Schema snapshot restriction notice* for the mark's one documented line, and
`sge/release-notes/2.6.0.md` for the mark, the indexes and the regenerated
expectations. `sge/rollout.md` and its section on what 2.6.0 built, with
crates.io for the release itself: `schema_guard` 2.6.0, 2026-12-02T16:53:17Z,
the crate's newest version. `sge/.github/workflows/` `coverage.yml` and
`e2e.yml` with `sge/e2e/run.sh` E1 and D1 for what CI runs - run
`46928947673` of 2026-12-02 - which is what makes the quoted answers quotable.
`sge/tests/integration-test.rs` and the committed `test_scen` expectations,
`sge/examples/baseline/` and its `test_result.yaml`, for the two first lines
compared above.
