# 02-checksum - the decision table, made executable

**Class: Verified** - four cells of the table are asserted in CI. Three are
`a_changed_version_script_is_refused_only_with_checksum_on` in
`sge/src/dbm_log.rs`, whose digest is pinned to four fixed values by
`a_script_checksum_is_the_base64_md5_of_its_bytes` in the same file; `cargo
test` runs both on every push (`sge/.github/workflows/coverage.yml`). The
fourth is a changed `R` taking effect, from `sge/examples/sp/` in step E1 of
`sge/e2e/run.sh` (`sge/.github/workflows/e2e.yml`: sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed).
`checksum_cases.rs` is a verbatim copy of the two unit tests, and says which
cells they reach. The remaining cells need a database: `decision.sh` is
written to walk all of them, was **not run**, and shows no output anywhere in
this directory.
**Requires:** `cargo test --lib dbm_log` in a checkout of `sge` re-runs the
two assertions and needs no database. `decision.sh` needs the `sge` binary,
`psql` and a database it may create a schema called `cs_demo` in. It deploys
for real: a dry run does apply the comparison, so it would show the refusal,
but it writes no history row, so the table cannot be walked with dry runs and
nothing would record what was recorded. `clear.sql` and `state.sql` need
`psql`.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §Immutable means the checksum is checked - the five-row table,
the asymmetry of the one lever an operator has, and the claim that the check
is an identity check and not a tamper seal. With §A schema file is not gated
by its checksum, for the row the table does not have.

## What it shows

Everything the word immutable means here is one comparison, between the value
recorded in `sge_history.checksum` and the file on disk now. Five outcomes,
and they are not the same five for every type:

| the file against its recorded row | `P` and `V` | `R` | covered by |
|---|---|---|---|
| no row | runs | runs | `decision.sh` row 1 - **not run**, no test |
| checksum equal | skipped | skipped | **tested**, "unchanged: not run" |
| checksum differs, `--checksum` on | the migration fails | runs | **tested** for `P`/`V`, `SGE-E305`; and for `R` end to end, by `sge/examples/sp/` in run `46928947673` |
| checksum differs, `--checksum=no` | skipped | runs | **tested** for `P`/`V`; the `R` cell has no test |
| recorded checksum cleared | fails, or skipped with `--checksum=no` | runs | no test anywhere |

**The last row is the same comparison as the third.** An empty recorded value
differs from any computed one, so there is no special case in the code for it
- which is worth knowing before trusting it, because it means the lever is
not a feature with its own behaviour, it is the general branch reached by
emptying a column.

**And it is the only lever there is.** `clear.sql` is the author's own
rollback-like move: to put a function back to an earlier version, put the
earlier text in the file, clear the recorded checksum for its row, and deploy
again. The table is the whole of the lever's asymmetry. On an `R` it re-runs
the script, which is what the move is for. On a `P` or a `V` it fails the
migration. And with the check turned off it skips rather than re-runs, which
is the trap: `--checksum=no` does not mean apply my changed script, it means
do not look.

**The marker table is how to tell what actually ran.** Each script body
leaves a trace - a `V` body inserts a row into `cs_demo.marker`, an `R` body
puts its name in a view's `body` column, a `P` body returns its name from a
function - so `state.sql` after each step answers the question the log cannot:
a run that reported success has not necessarily applied anything. Across the
whole of `decision.sh`, `marker` gains exactly one row.

**The digest is pinned, and that is the argument.** The check compares
`base64(md5(bytes))`, and four fixed digests are asserted against four fixed
inputs - the empty file, ten bytes, exactly two read buffers, and two and a
part. Pinning them means the MD5 crate can be swapped without every applied
script in every database suddenly reading as modified. An identity check that
is not stable across its own implementation is not an identity check. Which
is also the limit: MD5 answers whether these are the same bytes, which is the
question being asked, and says nothing about whether somebody arranged for
them to be.

**And one row the table does not have.** The `S` path does not consult the
checksum at all: every run parses the YAML, loads the information schema,
compares them and applies the difference, then writes its row directly. The
value is still computed and still stored, and nothing reads it back. So the
lever does not exist for a schema file - a declaration edited without a new
version number cannot be put back by clearing a recorded value, because no
recorded value was ever consulted. `scripts/S1_0__schema.yaml` is in the
directory as the subject of the other three scripts and is not a row of the
table.

## How to run it

```sh
export SGE=/path/to/sge
cd "$SGE" && cargo test --lib dbm_log      # the two assertions, no database

export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...   # sge reads these
export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD" \n       PGDATABASE="$DB_NAME"                                # psql reads these
sh decision.sh                             # all five rows, deployed for real

# and the lever on its own:
psql -v type=R -v version=1.0 -f clear.sql
psql -f state.sql
```

To start over: `psql -c 'drop schema if exists cs_demo cascade'` and `psql -c
"delete from public.sge_history where version = '1.0'"`. `decision.sh` puts
`scripts/` back the way it ships when it finishes, and `bodies/` is never
written to.

## What to look for

- **After row 2, every `times` is still 1 and no marker row was added.** An
  equal checksum is not a cheap re-run, it is no run.
- **Row 3's two halves in one place.** The `R` file changed and ran; then the
  `V` file changed and the migration failed with `SGE-E305`. The two cannot be
  shown in one migration, because a refused `V` aborts the version before the
  `R` is reached - which is itself worth seeing.
- **`SGE-E305` names the file and the version**, not just the mismatch:
  "version %{version} script %{file} changed after it was deployed: checksum
  mismatch" (`sge/locales/log.yml`).
- **The `P` refusal stops the run earlier than the `V` refusal.** A `P` runs
  before the schema file, so nothing of that version is applied at all. Same
  error, different amount of work abandoned.
- **After row 4, read the marker table, not the exit code.** The migration
  succeeded and the changed `V` was never applied. That is the one cell of
  this table an operator is most likely to be wrong about.
- **In `clear.sql`'s "after" block, `times` is unchanged.** Clearing a
  checksum is not a run. The next deploy takes it to `times + 1`, not `times +
  2`.
- **After row 5's last step, the cleared `V` row is still cleared.** With
  `--checksum=no` the script was passed over, so nothing wrote a checksum
  back: the row stays empty until a run actually applies that script, which
  with the check off will never happen.

## What it cannot show

- **`decision.sh` was not run.** No transcript, no error text and no row
  count from it appears anywhere in this directory. What ran is the pair of
  unit tests in the product tree, in its CI, and `checksum_cases.rs` is a copy
  of them for reading.
- **Two of the five rows, and three cells of the `R` column, have no test
  anywhere** - not in `sge/src/`, not in `sge/tests/`, not in
  `sge/examples/`. The table above says which. The one `R` cell that is
  covered comes from `sge/examples/sp/`, which is `ex/p2/02-repeatable`'s, and
  it arrives as a round trip rather than as a decision: the run shows a
  changed `R` taking effect, not an `R` being chosen over a refusal.
- **This is not a tamper test.** Nothing here attempts to produce two files
  with one digest, and the chapter does not claim the check resists it. MD5 is
  being asked whether these are the same bytes, and that is all it is being
  asked.
- **No timing, and no size but the one the test pins.** `took_sec` and `size`
  are recorded by the tool and are documented by their column names and
  nothing else; `sl.size == 9` in the test is the length of `select 1;` and
  not a measurement of anything.
- **A failed row's retry is only visible in passing.** A script that failed is
  absent from the already-deployed set and is retried with its row updated in
  place; `ex/p2/02-history` is where that is shown, because it is a property
  of the key rather than of the comparison.

## Source

The comparison is `StatementLog::deploy` in `sge/src/dbm_log.rs`: the key is
`source_type || version`, an equal checksum returns early for every type, and
only `'V'` and `'P'` reach the branch that either fails with `SGE-E305` or
returns silently according to `cfg.get_bool("checksum", false)`. The digest is
`hash_md5` in the same file - `base64::STANDARD.encode` of `Md5`, read
`BUFFER_SIZE` bytes at a time. All **shipped**. `--checksum`'s default of
`true` and its own description of itself are `sge/src/i18n/en_clc.yaml`:
**shipped**. `SGE-E305`'s wording is `sge/locales/log.yml`: **shipped**.

The two test functions `checksum_cases.rs` copies are in that file's `mod
tests` and are run by `cargo test` on every push
(`sge/.github/workflows/coverage.yml`, and again inside
`sge/.github/workflows/e2e.yml`, whose run `46928947673` of 2026-12-02 passed
51 assertions with none failed): **tested**. One more cell comes from that
same run end to end: step E1 deploys `sge/examples/sp/`, whose `R` file's bytes
change between two migrations with `--checksum` left at its default, and the
second body takes effect - the changed-`R` cell, **tested**. Nothing in the 51
clears a recorded checksum or passes an `R` under `--checksum=no`, so the rest
of the column and the cleared row stay as the table above marks them.

That the `S` path never consults the checksum, and writes its row directly
when something changed or the deploy failed, is `deploy_all_schemas` in
`sge/src/lib.rs`: **shipped**. That this leaves a schema file with no lever is
the author's own drawing of the consequence, `cap/p4old/02`: **asserted**.

Clearing a recorded checksum as the one move resembling a rollback is the
author's, from the same article series: **asserted**, a worked practice. That
the cleared row takes the same branch as a changed file is **derived** from
the comparison above - no source states it and no test covers it.
