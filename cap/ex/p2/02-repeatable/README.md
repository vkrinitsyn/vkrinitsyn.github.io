# 02-repeatable - one file, two bodies, one row

**Class: Verified** - the round trip is `sge/examples/sp/`, and the versioned
variant `sge/examples/etl/`: both are shipped directories that CI deploys to a
fresh PostgreSQL on every push and on a daily cron (step E1 of
`sge/e2e/run.sh`, `sge/.github/workflows/e2e.yml`: sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed), each diffing its
result against a golden file it ships with. Nothing was re-run here, so no
transcript is shown. The
`idempotence/` pair beside this README is **not run** and has no golden file:
nothing in the product tree demonstrates an unsafe repeatable, which is the
section's point.
**Requires:** parts 1 and 2 of `run.sh` need a checkout of `sge` and a
container runtime - `sge/test.sh` starts the PostgreSQL itself. Part 3 needs
the `sge` binary, `psql` and a database it may create a schema called
`rr_demo` in; it deploys for real, because there is no way to show a script
running twice under `--dry_run`. `times.sql` and `idempotence/check.sql` need
`psql` and the database a migration left behind. All **not run**.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §Repeatable means "when it changed", and there are two kinds -
the round trip, the one row with `times` climbing, the choice between a
mutable and a versioned repeatable, and the two obligations the tool enforces
neither of. With §Why code lives in the database behind it, for why the type
exists at all.

## What it shows

**The round trip is one directory.** `sge/examples/sp/test.sh` copies
`sp_first.sql` over `R1__sp.sql`, migrates, asks the stored function what it
returns and diffs the answer against `test1_result.txt`; then copies
`sp_second.sql` over the same file, migrates again, and diffs against
`test2_result.txt`. Nothing else changed between the two runs. The file's
bytes did, so the script ran again - which is the entire `R` contract, and the
entire difference between `R` and `V`: the same comparison that refuses a
changed `V` falls through for an `R`.

**One script keeps one row.** The history row is updated in place with `times
= times + 1` rather than appended, so after the two passes there is one `R`
row with `times` at 2 and the second file's checksum in it. `times` is how
many runs that row has had, and `sge/examples/sp/after.sql` reads exactly
those columns back and prints them - the directory's own look at the row,
diffed against nothing, so what the CI run compares is the function's two
answers and not the history behind them. `times.sql` asks it of the `R` rows
alone and asks four more questions beside it.

**And the type exists because of a position about where logic belongs.** A
function is not a row and not a column: it has no catalog shape for a
declaration to be compared against, and it is replaced wholesale rather than
altered. The answer is `CREATE OR REPLACE FUNCTION` applied again whenever the
text changes, which is what `R` is, and `sge/examples/sp/`'s script is written
exactly that way. The three reasons for in-database code - throughput,
continuous consistency, independence from the backend's release cycle - are
**asserted**, the author's. Nothing in this material measures what
in-database code costs or saves.

**Then the choice the type forces, which the order makes mechanically true.**
A versioned `R` runs after its own version's `S` and `V`, so it may use
anything that version introduced. `sge/examples/etl/R1__view_ddl.sql` is the
worked case: a view selecting columns the `S` file at the same version
declares. As an unversioned repeatable it would be `0.0.0`, below every
target, and would run against every database including the ones that have not
reached 1.0 - and break on all of them. A mutable `R`, the kind edited in
place to keep the file count down, has the opposite obligation: stay
compatible with every database it may land on. The author's rule for telling
them apart is one sentence, and it is a rule about when to stop editing: if
the function starts using fields that appear in 1.1, copy the file under a new
name.

**And the obligation nothing enforces.** `idempotence/` is the one part of
this directory with no shipped source behind it, because nothing in the tool
or its examples shows an unsafe repeatable failing. Two tables and two pairs
of bodies, run the same way `sge/examples/sp/test.sh` runs its own:

| file | second pass | what the tool did about it |
|---|---|---|
| `body_unsafe_1.sql`, `body_unsafe_2.sql` | a bare insert on a keyed table: primary key violation, the migration fails | accepted the file, ran it, recorded `ok` false |
| `body_safe_1.sql`, `body_safe_2.sql` | an upsert, and a delete before the insert on the unkeyed table | accepted the file, ran it, recorded `ok` true |

The unsafe pair also inserts into a table with no key at all, and that
statement is the dangerous one: on its own it would succeed and leave two rows
for one event. Here it is rolled back with the failing one, because a `P` and
an `R` always get the single-transaction flag with no opt-out - which is the
only thing standing between an unsafe repeatable and silently wrong data, and
it is not a check on the script.

Both pairs carry version and ticket comments in their bodies, which is the
*other* obligation: the code version in a given database should be readable
back out of it. The shipped example carries the habit as a comment about the
habit. It is a convention and not a rule.

## How to run it

```sh
export SGE=/path/to/sge
export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...   # sge reads these
export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD" \n       PGDATABASE="$DB_NAME"                                # psql reads these
sh run.sh                                   # all three parts, skipping what it cannot do

# or by hand:
cd "$SGE" && ./test.sh sp                   # the round trip, in Docker
cd "$SGE" && ./test.sh sp psql              # ...and keep the container up
cd "$SGE" && ./test.sh etl                  # the versioned repeatable
psql -h localhost -p 5444 -U postgres -f times.sql

cd idempotence                              # the obligation, deployed for real
cp body_unsafe_1.sql R1__rr.sql && sge --source_dir=. migrate
cp body_unsafe_2.sql R1__rr.sql && sge --source_dir=. migrate   # expected to fail
psql -f check.sql
```

Part 3 of `run.sh` deploys for real and leaves a schema called `rr_demo`
behind; it removes the `R1__rr.sql` it copies, and nothing else.

## What to look for

- **In `times.sql` query 1, one row and `times` at 2.** Two deployments of
  two different bodies, one row. A history that appended would be a journal of
  the function's versions; this one is a statement of which version is in
  there now, and `times` is the only trace of the earlier one.
- **In query 1, the `checksum` is the second body's.** The first body's digest
  is gone - overwritten by the update. Nothing in the table records what the
  function used to be, which is why the comment habit in the body matters at
  all.
- **In query 2, a `V` row at `times > 1` means something different.** A
  repeatable at `times` 2 ran twice on purpose; a versioned script at `times`
  2 failed once and was retried. Same column, two readings, and the
  `source_type` is what tells them apart.
- **In query 5, read the function body for its version.** If the code version
  cannot be read out of the body, the database cannot say which version of the
  code it has: the history says which checksum, and a checksum is not a
  version.
- **In `idempotence/check.sql` after the unsafe pair: the setting is still
  `3`.** The second pass rolled back. The history row says `times` 2 and `ok`
  false with psql's own words in `msg`, so the attempt is recorded and the
  change is not - which is the honest outcome and not a comfortable one.
- **In `check.sql` after the safe pair: one audit row, not two.** Run the safe
  pair ten times and it is still one. That is the obligation met, by the
  script and by nobody else.

## What it cannot show

- **Nothing was run here.** Parts 1 and 2 of `run.sh` run inside the `sge`
  tree against a container this machine cannot start; part 3 needs a
  PostgreSQL. `times.sql` and `check.sql` need a database a migration has
  already touched. No output appears in this directory.
- **`idempotence/` has no golden file and no test.** It is a procedure, not a
  result: nothing in the product tree demonstrates an unsafe repeatable, so
  there is nothing to diff against. The expected outcomes are written into
  `check.sql`'s header as expectations and are not quoted anywhere as
  observations.
- **That nothing checks idempotence is an absence, and an absence is a weak
  thing to show.** The chapter's claim is that there is no mention of
  idempotence anywhere in the tool's source, README, man page or
  documentation - no lint, no check, no example of an unsafe repeatable
  failing. A search is the only evidence for a negative, and this directory
  does not quote one as though it were a program's output.
- **No measurement of in-database code.** Whether a trigger or a stored
  procedure moves less data, enforces consistency more cheaply, or releases
  independently of the backend - all three are the author's position, stated
  in an article whose own illustrations are diagrams. Nothing here measures
  any of it, and no figure for it appears in the chapter.
- **The two kinds of repeatable are not demonstrated side by side against one
  database at two versions.** `sge/examples/etl/` shows the versioned kind
  working; nothing shows a mutable `R` meeting a database that has not reached
  the version its columns need. The author's rule - copy the file under a new
  name - is **asserted**.

## Source

The `R` comparison is `StatementLog::deploy` in `sge/src/dbm_log.rs`: an equal
checksum returns early for every type, and only `'V'` and `'P'` take the
branch that fails or passes over, so an `R` falls through and runs. The update
with `times = times + 1` is `persist_into` in the same file, and that a `P`
and an `R` always get the single-transaction flag is the same function's
`single_transaction`, which consults a setting for `'V'` alone. All
**shipped**, and the checksum branch is **tested** by
`a_changed_version_script_is_refused_only_with_checksum_on` in that file's
`mod tests`, which `cargo test` runs on every push
(`sge/.github/workflows/coverage.yml`). The order that puts a versioned `R`
after its version's `S` and `V` is `deploy_all_files` in `sge/src/lib.rs`:
**shipped**, and the help states it in one line,
`sge/src/i18n/en_clc.yaml`.

`sge/examples/sp/` is the round trip, with `sp_first.sql`, `sp_second.sql`,
`test1_result.txt`, `test2_result.txt` and an `after.sql` that reads the one
history row back. `sge/examples/etl/` is the versioned variant, with
`R1__view_ddl.sql` over `S1_0__schema.yaml` at the same version. Both are run
in CI as step E1 of `sge/e2e/run.sh` (`sge/.github/workflows/e2e.yml`), on
every push and on a daily cron - run `46928947673` of 2026-12-02, 51
assertions and none failed: **tested**. What each run diffs is that
directory's own golden file - the function's two answers for `sp/`, the loaded
rows for `etl/` - and not the history row either of them wrote.

Why code lives in the database, the two kinds of repeatable, the rule for
telling them apart, and the two obligations on the author are the author's
articles, `cap/p4old/03` and `cap/p4old/02`: **asserted**, a design position
and worked practice, with no measurement in any of them. That the tool
enforces neither obligation is **derived** - an absence in the source, the
README, the man page and the documentation.
