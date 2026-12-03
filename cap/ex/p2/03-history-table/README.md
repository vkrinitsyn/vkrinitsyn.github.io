# 03-history-table - the bookkeeping of the versioned half, declared this way

**Class: Verified** - `hl_table.yaml` here is a byte copy of
`sge/src/hl_table.yaml`, the declaration compiled into the binary, and the
snapshot quoted below is `sge/examples/baseline/test_result.yaml`, a golden
file that example's own `test.sh` diffs against a live `snapshot` after
`prepare`; CI runs it on a fresh PostgreSQL 14 on every push and once a day, as
case E1 of `sge/e2e/run.sh` under `sge/.github/workflows/e2e.yml` -
`examples/baseline` is one of the sixteen E1 ran in run `46928947673` of
2026-12-02, 51 assertions and none failed. Nothing was re-run here, so no
transcript is shown, and `run.sh` and `read_back.sql` were **not run**.
**Requires:** nothing to read the declaration and the snapshot beside it. To
run `run.sh`: the `sge` binary, `psql` and an empty PostgreSQL database - the
authoring machine has none of the three. Nothing cluster-specific, and no
container runtime. To re-run the product's own example: a checkout of `sge`,
Docker and the PostgreSQL client binaries, through `examples/test.sh baseline`.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §sge's own history table is declared in this format - the
seventeen columns, the clone renamed at startup and deployed through the same
per-table code path any declared table takes, the baseline row with `baseline`
for a version and an empty checksum, and `prepare` as the one subcommand that
creates the table and nothing else.

## What it shows

The repository's neatest demonstration of its own model, and it is a
demonstration rather than an argument: the table that records every versioned
migration is itself non-versioned.

`hl_table.yaml` is seventeen columns of ordinary declaration - `tableName`, a
table `description`, and a `columns` list with `type`, `defaultValue`,
`constraint` and `description` keys, exactly as a user's table is written.
Nothing in it is special. At startup the tool clones that parsed table, renames
it to whatever `--table` says, and deploys it with `Table::deploy_plan_pg` -
the same function every declared table goes through, with the same options and
the same dry-run callback. **Shipped**, `baseline_deploy` in `sge/src/lib.rs`.

Three consequences follow, and all three are visible in one run:

- **`prepare` creates the history table and nothing else.** It reads no
  `source_dir`; `sge.cfg` here does not even set one.
- **Its name is configuration, not a constant.** `sge.cfg` puts it in a schema
  called `sge` under the name `sql_history`, which is the baseline example's own
  pair of lines, so that the rename is visible rather than assumed.
- **The deploy of the history table is recorded in the history table.** One row:
  source type `S`, version the word `baseline`, source `baseline`, and an empty
  checksum, because there is no file to digest. `StatementLog::instance` is
  explicit about it - the checksum is `""` when the source is `baseline`.

## The declaration, and the same table read back

`sge/src/hl_table.yaml`, the first four columns of seventeen, as the binary
carries it:

```yaml
tableName: sge_history
description: The schema deployment log
columns:
    - column:
        name: id
        type: serial
        constraint:
            primaryKey: true
            nullable: false
    - column:
        name: source
        type: varchar(250)
        constraint:
            nullable: false
    - column:
        name: target
        type: varchar(250)
    - column:
        name: source_type
        type: char
        description: "P: Pre-Deploy, S: Schema, V: Version, R: Re-Runnable, A: After-Migrate"
        constraint:
            nullable: false
```

The whole file is beside this README. And the same four columns as
`sge/examples/baseline/test_result.yaml` has them - the golden snapshot of the
database `prepare` left, which that example's `diff` asserts:

```yaml
source: postgres.14
database:
- schemaName: sge
  owner: postgres
  tables:
  - table:
      tableName: sql_history
      description: The schema deployment log
      columns:
      - column:
          name: id
          type: serial
          constraint:
            primaryKey: true
            nullable: false
      - column:
          name: source
          type: varchar(250)
          constraint:
            nullable: false
      - column:
          name: target
          type: varchar(250)
      - column:
          name: source_type
          type: bpchar(1)
          constraint:
            nullable: false
          description: "P: Pre-Deploy, S: Schema, V: Version, R: Re-Runnable, A: After-Migrate"
```

Out and back. The declaration went in as `char` and comes back as `bpchar(1)`,
because what comes back is the catalog's name for the type rather than the
word the author wrote; `timestamp WITH TIME ZONE` returns as `timestamptz` and
`current_timestamp` as `CURRENT_TIMESTAMP` for the same reason. The table name
is the configured one. Everything else - the seventeen columns, their order,
their nullability, the table's description and the column descriptions - is
what the file said.

## How to run it

```sh
# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

Six steps, each printed before it runs: the version, `prepare`,
`read_back.sql`, `snapshot`, the declaration against the snapshot, and a
`\dt *.*` to show what `prepare` did not create. `run.sh` writes one file
beside itself, `snapshot.out.yaml`, and nothing else outside the database.

The product's own version, with the golden comparison, runs from a checkout of
`sge`:

```sh
cd examples && ./test.sh baseline       # Docker, psql and pg_dump
```

`ex/p2/01-second-folder/` cites the same example for a different half of it -
what `prepare` creates, as SQL - and prints the SQL golden rather than this
YAML one.

## What to look for

- **Count the columns in `read_back.sql`'s second query.** Seventeen. Then
  count them in `hl_table.yaml`. The point is not the number; it is that
  counting the same thing twice, in two formats, is all the verification this
  table gets or needs.
- **`times`, `checksum`, `target` and `script_tag` among the seventeen.** The
  columns the versioned half's whole bookkeeping rests on are declared the way
  a user declares a column, with a `defaultValue` and a `nullable`.
- **The one row, and the two empty fields in it.** Version `baseline`, checksum
  empty. A row about a deploy that had no file.
- **`prepare` with no `source_dir` at all.** Step 6's `\dt` is the check: the
  history table and its sequence, and nothing else. What the baseline row means
  beyond that - adoption, and the lock - is elsewhere in the book.
- **The golden's first line is `source:`, and nothing stands above it.** From
  sge 2.6.0 a YAML snapshot opens with its mark - a comment,
  `# sge-mark: {"version":"1.4","tag":"v1.4"}`, carrying the last `V` version
  applied and the tag its `R` scripts last ran with, read out of sge's history;
  no history, no mark. `prepare` applies no `V` script, so this golden has no
  mark to carry and begins at `source:`, while
  `sge/examples/simple/test_result.yaml` begins
  `# sge-mark: {"version":"1.1"}`. The same `diff` asserts the absence here
  that asserts the presence there.
- **The three type names that came back different.** `char` to `bpchar(1)`,
  `timestamp WITH TIME ZONE` to `timestamptz`, `current_timestamp` to
  `CURRENT_TIMESTAMP`. A snapshot is the catalog's answer, not a copy of the
  file, which is chapter 09's subject and worth noticing here first.

## What it cannot show

- **Nothing here was run.** The snapshot above is the product's committed
  golden file, asserted by its own `diff` in CI. No output of `run.sh` or
  `read_back.sql` is shown, because the authoring machine has no PostgreSQL.
- **The declaration and the snapshot are not expected to match.** `run.sh`
  diffs them to show how far apart two descriptions of one table can be while
  both being right; the diff is not a test and the script does not treat its
  exit status as one.
- **`sge/examples/schemas/`'s golden snapshot renders the same table
  differently** - `public.sge_history`, with no table description and no column
  descriptions, `bpchar` without its length - although both goldens are
  asserted by CI. Nothing in either example explains the difference, so
  nothing is claimed about it here; the quoted snapshot is baseline's, which is
  the one `prepare` produces and the one this example is about.
- **The clone is cited, not demonstrated.** That the renamed table goes through
  `Table::deploy_plan_pg` rather than through hand-written DDL is read from
  `baseline_deploy`. Nothing in the output of a run distinguishes a table
  created by that path from one created by a `CREATE TABLE` somebody typed.
- **No timing, and no size.** `took_sec` and `size` are among the seventeen
  columns; nothing in any source states what either is measured over, so
  neither is interpreted here.

## Source

The seventeen columns are `sge/src/hl_table.yaml`, read into
`STATEMENT_LOG_TBL` by `Table::new` at startup - the same parser any schema
file goes through - in `sge/src/lib.rs`: **shipped**. That the deploy clones
that table, renames it with `cfg.history_table_name()` and calls
`Table::deploy_plan_pg` is `baseline_deploy` in the same file: **shipped**.
That the row it writes is `S`, version `baseline`, source `baseline`, with an
empty checksum, is the `instance('S', BASELINE, "", &BASELINE.into())` call
there and the `file.as_str() == BASELINE` branch of `StatementLog::instance` in
`sge/src/dbm_log.rs`: **shipped**.

That `prepare` creates the history table and nothing else is `sge/README.md`
§Usage, one line of the command table: **shipped**. That the table's name and
schema are `--table` and `--schema` is the same section, with
`sge/examples/baseline/test.cfg` as the worked instance.

The golden snapshot, and the `diff` that asserts it, are
`sge/examples/baseline/test_result.yaml` and `test.sh`; CI runs every example's
`test.sh` on a fresh PostgreSQL as case E1 of `sge/e2e/run.sh`
(`sge/.github/workflows/e2e.yml`, on every push, on every pull request and on a
daily cron) - **tested**, run `46928947673` of 2026-12-02. The same seventeen
columns are read back out of a live database by the test scenarios' golden
files, `sge/tests/test_scen/case1/test.result` and
`case2/test.result`, compared by `sge/tests/integration-test.rs` - also
**tested**, and `ex/p2/02-history/` cites those.

That the snapshot returns the catalog's type names rather than the declared
ones is **derived** from the two files quoted above, read against each other.

That a YAML snapshot opens with its mark from 2.6.0, and that there is none
where the history has no `V` version to report, is `sge/rollout.md` §Built in
sge (2.6.0, 2026-12-01, published 2026-12-02) with
`sge/release-notes/2.6.0.md` §Changed - **shipped**, in a released version: the
crate `schema_guard` 2.6.0 has been on crates.io since 2026-12-02. The absence
of the mark from this golden is asserted by the same `diff` and the same E1 case
as the rest of it - **tested**, run `46928947673` of 2026-12-02.
