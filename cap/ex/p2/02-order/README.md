# 02-order - five types at one version, in the only order that works

**Class: Verified** - the example is `sge/examples/sql-and-yaml/`, a shipped
directory that CI deploys to a fresh PostgreSQL on every push and on a daily
cron (step E1 of `sge/e2e/run.sh`, `sge/.github/workflows/e2e.yml`: sge's
`e2e` workflow, run `46928947673` of 2026-12-02, 51 assertions and none
failed), beside `sge/tests/test_scen/case1` and `case2`, which `cargo test`
runs against a PostgreSQL each test starts for itself
(`sge/.github/workflows/coverage.yml`). Nothing was re-run here and no
transcript of either is shown.
**Requires:** `run.sh` needs a checkout of `sge`; half 1 needs a container
runtime, half 2 needs the PostgreSQL server binaries. `order.sql` needs
`psql` and the database a migration left behind. All **not run** - the
authoring machine has no PostgreSQL and no container runtime.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §Five types, five different promises and §The order is version
by version - that `P`, `S`, `V`, `R`, `D` is a contract rather than a
preference, and the derived claim that `after_each` runs a second time inside
a version where a `P` file ran.

## What it shows

**One shipped directory proves the order by dependency rather than by
assertion.** In `sge/examples/sql-and-yaml/` all four script types sit at
version 1.0, and each one needs what the one before it did:

| file | what it does | what it needs first |
|---|---|---|
| `P1_0__sp.sql` | creates `set_updated_at()` and the `uuid-ossp` extension | nothing |
| `S1_0__schema.yaml` | declares `test_schema.test_table`, with a trigger calling `set_updated_at()` and a column defaulting to `uuid_generate_v4()` | the `P` file |
| `V1_0__table.sql` | adds a column defaulting to `uuid_generate_v4()`, then inserts one row | the table, so the `S` file |
| `R1_0__table.sql` | updates the row with `id = 1` | the row, so the `V` file |
| `after.sql` | prints the table, its contents and the history | all of it, and it is recorded nowhere |

Run them in any other order and something is missing. So a green run of that
directory is the order, and there is nothing left to assert about it - which
is why the example is worth more than a table. All **shipped** and **tested**:
step E1 of run `46928947673` deploys the directory to a fresh PostgreSQL 14 and
diffs the schema it leaves against `test_result.yaml` and `test_result.sql`, on
every push and once a day.

**The test scenarios check the same arrangement rather than merely running
it.** `sge/tests/test_scen/case1` and `case2` carry `P`, `S`, `V`, `R` and an
after script at versions 1.1 and 1.2, with CSV data at 1.2. At 1.2 the `V`
script inserts into `test_schema.test_ref_table`, which that version's own
`S` file declares - so if the schema file ran after the versioned script, the
insert would have nowhere to go. The resulting schema is diffed against
`case2/test.result` and the deployment read-out is asserted with its version,
tag and executor.

**Three of the five types are additions to Flyway's set, and what each adds is
a position in the order.** Flyway has `V` and `R`. This tool keeps both, runs
them after the schema file, and adds `P` before it, `S` as the schema file
itself, and `D` with it. That the order is `P`, `S`, `V`, `R`, then `D` is
**shipped** - the migrate path, and the tool's own one-line statement of it,
`(P)->(S)->(V)->(R)->(after)` in `sge help migrate`. That those three are the
additions is **derived**, by comparing the two sets. Why each was added is
**asserted** by the author.

**`after_each` runs twice in a version that has a `P` file**, which is
**derived** from two call sites and covered by no test. An after script writes
no history row, so the only place it can be seen is the log, and
`after_each.sql` here is a copy that says so each time it runs. Count the
markers: two for a version with a `P` file, one for a version without.

**And a promise the table makes that the code does not keep.** The history
table's own column description lists `A: After-Migrate` as a `source_type`
(`sge/src/hl_table.yaml`), and nothing writes such a row. `order.sql`'s fourth
query is there to return nothing.

## How to run it

```sh
export SGE=/path/to/sge
sh run.sh                           # both halves, in the product's own tree

# or by hand, half at a time:
cd "$SGE" && ./test.sh sql-and-yaml         # the shipped example, in Docker
cd "$SGE" && ./test.sh sql-and-yaml psql    # ...and keep the container up
cd "$SGE" && cargo test --test integration-test --test integration-test1

psql -h localhost -p 5444 -U postgres -f order.sql   # the history, read back
```

`sge/test.sh` starts a PostgreSQL in Docker itself, builds the binary if it is
not already there, and tears the container down after; with `psql` as a second
argument it leaves it up, which is when `order.sql` is worth running.

## What to look for

- **In `order.sql` query 1, the `id` column is the order.** Rows are inserted
  as the scripts run, so within one version the ids climb `P`, `S`, `V`, `R`.
  `executed_on` is a timestamp and may be equal across a whole version; it is
  not the thing to sort by.
- **Query 3 reads each row against its own version's schema file** and labels
  it correct or `OUT OF ORDER`. Every row of a healthy history should be
  labelled correct, including a `P` row whose id is *below* the schema file's.
- **Query 4 returns nothing, and should.** No after script has a row. The
  `A: After-Migrate` in the column description is a promise the code does not
  keep.
- **In the shipped example, version 2.0 changes the schema file and nothing
  else** - `S2_0__schema.yaml`'s own comment says there are no schema changes
  from 1.0 - so its `S` row, if it is written at all, records that the file
  changed the database and not that the file was read.
  `V2_0__table.sql` inserts a second row. Two versions, and only one of them
  needed a `P` file.
- **The after script's output is in the log and not in the table.** If a
  migration looks like it skipped `after.sql`, read the log: a failure there
  does not fail the migration and does not leave a row behind either.

## What it cannot show

- **Nothing was run here.** Both halves of `run.sh` run inside the `sge` tree,
  against databases this machine cannot start, and `order.sql` needs a
  database that a migration has already touched. No output appears in this
  directory.
- **The order is proved negatively.** A green run of
  `sge/examples/sql-and-yaml/` shows that `P`, `S`, `V`, `R` works; it does
  not run the other orders and watch them fail. Nothing in the tree does.
- **`D` has no part in this example.** `sge/examples/sql-and-yaml/` carries no
  CSV; the `D` slot is exercised by `sge/tests/test_scen/case2` and by
  `sge/examples/etl/`, and the ETL rules over those files are chapter 08's.
- **`after_each` running twice is derived and unmeasured.** The marker count
  in `after_each.sql` is the procedure for seeing it, and no count from it is
  quoted here. No test covers it, and the help does not mention it.
- **No timing of any of this.** How long a version takes, how long `psql`
  takes, what a migration costs - no source measures any of it, and this
  directory does not either.

## Source

The order is `sge/src/lib.rs`: `migrate_all_versions` walks the sorted set of
versions and calls `deploy_pre_files`, then `deploy_all_schemas`, then
`deploy_all_files` - which does `V` and then `R` - and then `after_each`;
`deploy_pre_files` calls `after_each` itself after a `P` file, which is the
second call site. `after.sql` runs after the history transaction has
committed. All **shipped**.

The one-line statement of the order and one line per type are
`sge/src/i18n/en_clc.yaml`, the `migrate` help: "The execution order is:
(P)->(S)->(V)->(R)->(after)", with the same contract in `sge/man/en.h2m`.
**Shipped.**

`sge/examples/sql-and-yaml/` is the worked directory, and its own README
points at the vendor's article on script versions and types - which is outside
this repository and is the thing the chapter wants verified before
publication. CI runs the directory as step E1 of `sge/e2e/run.sh`
(`sge/.github/workflows/e2e.yml`), on every push and on a daily cron - run
`46928947673` of 2026-12-02, 51 assertions and none failed: **tested**.
`sge/tests/test_scen/case1` and `case2`, driven by
`sge/tests/integration-test.rs` and `integration-test1.rs` and compared
against `test.result` and `test.result.yaml`, are run by `cargo test` on every
push (`sge/.github/workflows/coverage.yml`): **tested**.

That `P`, `S` and `D` are the additions to Flyway's set is **derived** by
comparing the two sets, Flyway's being `sge/README.md`'s claim about Flyway
and nothing more: **external**. Why each type exists, and the order as a
numbered design stated before the code, are the author's article,
`cap/p4old/02`: **asserted**, a design position with a mutability column of
its own.

The `A: After-Migrate` row the column description promises is
`sge/src/hl_table.yaml`; that nothing writes one is **derived** - `after()` in
`sge/src/dbm_log.rs` calls `deploy` with `persist` false.
