# 01-logdb - the history in a database of its own, and the target column

**Class: Verified** for the copy half - `sge/examples/logdb/` is one of the
sixteen directories case E1 of `sge/e2e/run.sh` starts on a fresh
`postgres:14`, and what E1 asserts there is that the external copy of the
history and the local one are identical: sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed. That example writes
both dumps while it runs and keeps no expected file, so none is shown here:
what is verified is the assertion, not a transcript. The primary mode and the
second target are **Illustrative** - `logdb.sh` was **not run** and shows no
output at all.
**Requires:** the `sge` binary, `psql` and a PostgreSQL to connect to, with the
privilege to create a database - the authoring machine has none of these.
Nothing cluster-specific, and no container runtime.

**Chapter:** 2.01, *The industry standard, and what is kept*
**Supports:** §The migrator is a separate binary, and one tool for many
databases - `logdb` being `primary` or `copy` with `copy` the default,
`db_target` defaulting to the target's host and database name as soon as a log
database is named, and that default being how the history row's `target` column
can say which database each row is about. Also the comparison table's row
"copy of the history journal".

## What it shows

The history is normally a table in the database it describes. This example moves
it, two different distances, and the second distance is the one with a warning
attached.

**`logdb=copy`, the default.** The local history table still exists; the log
database holds a mirror of it. The product's own example is exactly this, and
what it asserts is strong and narrow: dump both tables, diff them, and the only
permitted difference is the connection line `psql` prints. One history, two
places, no divergence. **Tested**, in run `46928947673`.

**`logdb=primary`.** The history table is not created on the target at all. That
is the narrower case the article describes - the target must not be touched, and
the files are YAML schemas and repeatable scripts - and the article's own note is
against the feature: it is more reliable to keep the history beside the schema.
The mode is **shipped** (`is_primary()` is `logdb == "primary"`), and no example
in the repository demonstrates it, which is why nothing here claims to have run
it.

**The `target` column is what makes either mode mean anything.** Naming a log
database is itself the switch - `is_logdb()` is "`logdb_name` is set" - and it
also gives `db_target` a default of `{db_host}/{db_name}`. Every history row
carries that string, and a run reads only the rows naming its own target. So one
log database can hold the history of many service databases without them running
into each other, and that is the mechanism under the chapter's adoption model:
one out-of-band tool against many service databases, because separating the
database work into one tool is easier than loading every microservice with
deploy settings and algorithms. The column and its default are **shipped**; that
the model is better than an embedded migrator is **asserted** by the author,
with the two models nowhere compared.

`export.sql` is the product example's own export query with `target` moved to
the front, plus a count per target - the one view in which a shared log database
looks different from a dedicated one.

## How to run it

```sh
# fill in copy.cfg and primary.cfg - both name a log database called sge and
# neither names a host - and export PGHOST, PGUSER, PGPASSWORD for the psql
# calls
./logdb.sh                          # steps 1 to 4: the copy, and the diff
SECOND_DB=other ./logdb.sh          # adds step 5: two targets, one history
PRIMARY_DB=fresh ./logdb.sh         # adds step 6: no history table on target
```

Steps 5 and 6 need databases this example will not invent, so they are skipped
unless named. Step 6 wants a target whose `sge` schema does not already exist,
or the thing it is showing - that no history table is created there - is not
what is on screen.

To run the product's own version instead, from a clone of `sge` with Docker
available: `e2e/run.sh`, whose case E1 runs `examples/logdb/test.sh` on a fresh
PostgreSQL 14.

## What to look for

- **Step 4's comparison.** The two dumps must differ only in the line `psql`
  prints about what it connected to. The product's example prints its own word
  for that outcome, and a difference anywhere else is the finding.
- **The `target` value, spelled out.** `{db_host}/{db_name}` - a host and a
  database name, not an environment label. Two databases on one host differ;
  the same database reached by two host names does not look like one target.
  `db_target` is there to be set by hand when that matters.
- **The count per target in step 5.** Two targets, one history table, and the
  rows of each run readable on their own. This is the view the article's
  proposed web application would have been built on - reading schema versions
  across environments - which is **design** and **not built**.
- **In step 6, the target's schema list.** No `sge` schema. In copy mode the
  same command shows one.
- **The local table is not optional in copy mode.** The copy is a copy; the
  chapter's framing of it as a mirror, not a move, is the accurate one.

## What it cannot show

- **`logdb.sh` was not run.** No output, no row counts, no `psql` banner: the
  authoring machine has no PostgreSQL. The copy mode is verified by the
  product's end-to-end job, in the run cited above, rather than by anything
  done here.
- **The product's example keeps no expected output file**, so there is no file
  to quote the way `ex/p2/01-second-folder/` quotes the baseline dump. Its
  assertion is a `diff` between two dumps the run itself takes, which is why
  this README states the assertion and shows no rows.
- **The primary mode is demonstrated by no example anywhere**, in this
  repository or here. Its configuration is one line and its effect is stated in
  the code; step 6 here is written and was not run.
- **Nothing here compares the two adoption models.** One out-of-band tool
  against many service databases is the author's position. There is no
  measurement, no incident and no restart timing behind it, and no account of a
  team that moved.
- **The row-level detail of the history is not this example's.** What each
  column means, and what the separate history database does to the row, are
  chapter 03's and chapter 10's.

## Source

`sge/examples/logdb/` - its `README.md`, `test.cfg`, `test.sh`, `export.sql` and
`S1_2__schema.yaml` - for the copy mode, the configuration shape and the
export query; its `diff -I connected test_db.out test_logdb.out` is the
assertion, and that example runs in `sge/e2e/run.sh` case E1, which
`.github/workflows/e2e.yml` runs on every push, on every pull request and on a
daily cron - **tested**, in run `46928947673` of 2026-12-02.
`logdb` being `primary` or `copy`, the default being `copy`, naming a log
database being the switch, and `db_target` defaulting to `{db_host}/{db_name}`
are `ConfigMap::is_primary`, `is_logdb` and `target` in `sge/src/dbm_cfg.rs` -
**shipped**. A run reading only the rows of its own target is
`StatementLog::load_all` in `sge/src/dbm_log.rs`, `where target = $1 and ok` -
**shipped**. The feature line "support separate db connection for history table
as a remote copy or primary one" and the ability to create the target database
are `sge/README.md` - **shipped**. The narrower case for a dedicated database,
the note against the feature, the adoption model and the proposed web
application are the author's articles *Microservices, DevOps and monitoring* and
*Migrating from Flyway and Liquibase* - **asserted**, and the web application
**design** and **not built**. The comparison table's "copy of the history
journal" row is the product page, `dbinvent/scripts/content/sge.mjs` -
**asserted**.
