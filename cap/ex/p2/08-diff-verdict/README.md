# 08-diff-verdict - two files, one verdict, and it has a direction

**Class: Verified** - everything quoted below is an assertion of a check that
runs in sge's CI, with the check named. `unit/`'s three documents are lifted
verbatim from the three consts of `sge/src/dbm_rollout_test.rs`, which runs
under `cargo test`; `roll/`'s files verbatim from `sge/e2e/roll/`, which
**assertion D1** of `sge/e2e/run.sh` rolls and then compares. Both ran in
`e2e` run `46928947673` of 2026-12-02, 51 assertions and none failed. The two
`run.sh` scripts here are the same comparisons from the command line and
**were not run**: the authoring machine has no `sge` binary and no PostgreSQL,
so no output is shown for either.
**Requires:** for the quoted half, nothing - it is read out of sge's test
suite. For `unit/run.sh`: the `sge` binary at **2.6.0 or later** and *nothing
else* - no database, no connection, no config file, because `sge diff` reads
two files and asks no server. For `roll/run.sh`: the same binary and one
ordinary database you may create `public.t` in. No cluster, no container
runtime.

**Chapter:** 2.08, *Dump, compare, reverse engineer*
**Supports:** the section *The sixth subcommand: `sge diff` compares two
files* - what the diff document holds, that the verdict is logged apart from
it, that `Rollout::parse` refuses a file whose verdict does not match its own
lines, and that this compares *files* rather than databases.

## What it shows

`sge diff --diff_before=<file> --diff_after=<file>` and the document it writes,
three times over: a compatible change, an incompatible one, one that changes
nothing.

**The document's keys**, all **shipped**, `sge/src/dbm_rollout.rs`:

| key | what it holds | left out when |
|---|---|---|
| `from`, `to` | the two snapshots' marks | that snapshot has none |
| `compatible` | the verdict, one boolean | never |
| `incompatible` | what is not, a line each, in sge's language | the verdict is true |
| `added` | the columns added to tables **that were there before**, with `default` as the database spells it and `nullable` | nothing was added |
| `patch` | diff-doc-rs's patch of the one before, by name, to the one after | never; empty when they are the same |

and `Rollout::parse` reads such a file back, refusing one whose `compatible`
does not match whether `incompatible` is empty - `SGE-E709`. The verdict goes
to standard error as well, `rollout.compatible` or `rollout.incompatible` with
the lines joined, so a CI reads the document and a person reads the log.

**The rules, as the module's own doc comment states them**, **shipped**:

| compatible | not compatible |
|---|---|
| a schema, table or index added | a schema, table or column dropped - a rename is a drop and an add |
| a column added that is nullable or has a default | a column added NOT NULL without a default |
| a type widened | NOT NULL set |
| NOT NULL dropped | a type changed otherwise |
| a default changed | a primary key changed |
| a foreign key or an index dropped | a foreign key added to a column there before |
| | a unique index added on columns there before, or an index made unique |

A `serial` counts as having a default, because its sequence fills it. And what
a snapshot does not hold is not judged at all: CHECK constraints, functions,
views' queries, triggers, an index's expression and WHERE -
`ex/p2/08-what-a-snapshot-keeps/` is where that list comes from.

**What the tests assert over `unit/`'s three documents.** Eight tests,
`sge/src/dbm_rollout_test.rs`, all **tested**:

| test | what it settles |
|---|---|
| `a_type_widens_or_not` | 34 pairs: `int4` to `int8`, `varchar(20)` to `varchar(80)`, `varchar(20)` to bare `varchar`, `char(3)` to `text`, `numeric(10,2)` to `numeric(12,3)` widen; `numeric(10,2)` to `numeric(11,1)`, `timestamp` to `timestamptz`, `json` to `jsonb` do not |
| `a_snapshot_starts_with_its_mark` | the mark line byte for byte, read only among the comments a file opens with, and a snapshot carrying one still parsing as a schema file |
| `a_compatible_change_and_its_added_columns` | `before` to `compatible` is compatible, `incompatible` is empty, and `added` is exactly `note`, `state` (default `'new'::text`, not nullable), `tag` - a *new table's* columns are not added columns |
| `each_incompatible_change_is_a_line` | nine named lines and a tenth counted, `added` exactly `["kode"]`, and `from` is `None` because that snapshot has no mark |
| `the_same_schema_is_no_change_and_a_unique_index_made_or_moved_is` | the same file twice is empty and compatible; a column listed elsewhere is not a change; an index made unique is refused and made *not* unique is allowed; a unique index widened to a column there before is refused; a foreign key, a NOT NULL and a default dropped are all compatible |
| `the_diff_file_is_written_and_read_back_and_its_patch_makes_the_one_after` | the same file every time; its first five lines; `Rollout::parse` round-tripping it; `SGE-E709` on a verdict that is not its lines'; `SGE-E708` on a list; and the patch applied to the one before giving the one after |
| `not_a_snapshot_is_said` | `SGE-E711` naming which of the two, for three shapes that are not a snapshot, and `SGE-E710` for YAML that does not parse |
| `two_migrations_snapshotted_and_compared` | all of the above against a database of its own: three migrations, the marks, the indexes, one compatible verdict and one not |

The ninth, in `sge/src/main.rs`: `diff_compares_two_snapshot_files` - **no
server asked**, `SGE-E714` without `--diff_after`, `SGE-E715` for a file that
is not there. That is why `unit/run.sh` needs no database.

**The nine lines, as `each_incompatible_change_is_a_line` asserts them**, which
is the clearest statement of the verdict's language there is:

```
schema old dropped
app.k: table dropped
app.t: column code dropped (a rename is a drop and an add)
app.t: column name from varchar(50) to varchar(20), not a widening
app.t: column name made NOT NULL
app.t: column must added NOT NULL without a default
app.t: the primary key changed at column num
app.t: column ref given a foreign key
app.t: unique index t_name_uq on columns there before
```

Ten in all - `num` was made NOT NULL as well as made a key, and the test
asserts the count rather than that line. **Tested.** The strings themselves
are `sge/locales/rollout.yml`, in six languages.

**The first five lines of the diff file**, asserted byte for byte for exactly
the two documents `unit/` holds:

```yaml
from:
  version: "1.1"
to:
  version: "1.2"
compatible: true
added:
```

**Tested**, `the_diff_file_is_written_and_read_back_and_its_patch_makes_the_one
_after`. That is a prediction a reader can check in one command, which is the
most useful thing in this directory.

**And the verdict has a direction.** The same two files read the other way
round are the opposite answer: `varchar(20)` to `varchar(10)` is refused and
`varchar(10)` to `varchar(20)` is allowed; an index made unique is refused and
made not unique is allowed; a foreign key added is refused and dropped is
allowed. `roll/run.sh`'s fourth comparison is that pair on the same two files.
**Tested**, by the two `assert!(... .compatible, "made not unique")` lines of
`the_same_schema_is_no_change_and_a_unique_index_made_or_moved_is`.

**What `roll/` adds: a migration between the two snapshots.** `unit/` compares
two documents and never touches a database, which is the honest shape of `sge
diff` and also its limitation as evidence: nothing says those two documents
are snapshots of anything. `roll/`'s files are the ones a CI rolls - three
schema files and, beside S2 and S3, a one-statement `V` script each, which is
where the marks in the diff file come from - and what step D1 of
`sge/e2e/run.sh` asserts about their snapshots is **tested**, run
`46928947673` of 2026-12-02:

| D1 check | on |
|---|---|
| `compatible: false` | snapshot 1 to snapshot 2 - `varchar(20)` narrowed to `varchar(10)` |
| the incompatible lines name the column | the same |
| `compatible: true` | snapshot 2 to snapshot 3 - `note text` added |
| `note` is under `added:` | the same |
| the diff file carries `from:` and `to:` | the same |
| a diff without `--diff_after` is refused | - |

on a three-node YT Cluster of the published `dbinvent/yt` image and a
standalone PostgreSQL beside it, on every push, every pull request and daily
(`sge/.github/workflows/e2e.yml`).

## How to run it

The quoted half needs only sge's test suite:

```sh
cd sge && cargo test dbm_rollout                      # the eight
cd sge && cargo test diff_compares_two_snapshot_files # no server asked
cd sge && cargo test two_migrations_snapshotted       # the live one, needs initdb
```

The live one skips itself with a message when no PostgreSQL server binaries
are installed, so a pass on a machine without them is not evidence.

The command-line half, neither part of which was run for the book:

```sh
cd unit && sh run.sh          # three verdicts, NO DATABASE
rm -rf unit/out
```

```sh
cd roll && $EDITOR sge.cfg    # the connection lines
sh run.sh                     # S1, S2 with V2_1, S3 with V3_1
psql -c 'drop table public.t'
rm -rf roll/src roll/out
```

## What to look for when it is run

In `unit/`, where there is no database to blame anything on:

- **The compatible document's first five lines, exactly as quoted above.** If
  they differ, either the mark changed shape or the key order did, and in
  either case a CI reading this file by `grep '^compatible:'` has been broken.
- **`added:` holds `note`, `state`, `tag` and not `z`.** `app.nn` is a table
  added, and a new table's columns are not columns added to a table that was
  there before - the distinction the whole key exists for, because a node not
  yet migrated has to keep writing to the old tables.
- **`state` carries its default and `nullable: false`.** That is the one row
  in `added` that would otherwise look like a refusal.
- **The incompatible document has no `from:` and no `to:`.**
  `incompatible.yaml` carries no mark, on purpose, and the keys are left out
  rather than written empty.
- **Ten lines under `incompatible:`, not nine.** The ninth and tenth are both
  about `num`.
- **`before.yaml` against itself: `compatible: true`, an empty patch, no
  `added:`.** Run it twice and compare the two documents - the hunks are
  sorted by their path's parent and then by name so that the same two
  snapshots give the same file every time, which is what makes a CI able to
  diff diff files.
- **The patch's first hunk is `app` / `tables` / `t`.** `p:` is the path as a
  list of `{n: name}` steps and `v:` is what is done there.
- **The three refusals, by code.** `SGE-E714` for no `--diff_after`,
  `SGE-E715` naming a file that is not there, `SGE-E711` saying *which* of the
  two is not a snapshot. A code that changes is a CI's parser breaking.

In `roll/`, where there is:

- **Snapshot 1 to 2 is refused and 2 to 1 is allowed.** Same two files. If
  both are allowed, `widens` has been changed; if both are refused, read
  `parse_type` - a length set where there was none is a narrowing.
- **`note` under `added:` with `nullable: true` and no `default`.** The column
  a cluster's half-migrated node can keep writing around.
- **`from:` and `to:` on the snap2-to-snap3 document, and on no other.** A
  mark is read from successful `V` and `R` rows alone, so the snapshots before
  S1 and after it carry none; `V2_1__mark.sql` and `V3_1__mark.sql` sit beside
  S2 and S3 for exactly this reason, and give those two snapshots a version of
  2.1 and 3.1 to be marked with. The snap2-to-snap3 diff is therefore the one
  with both keys, which is the document step D1 asserts them on.

## What it cannot show

- **Nothing in this directory was run here.** Every figure, string and line
  above is an assertion of a named test. No transcript of `sge diff` appears
  anywhere.
- **Why the mark is in `roll/` at all** - settled, and worth keeping because
  the reasoning is the mark's whole rule. An `S` file records a history row of
  `source_type = 'S'` (**shipped**, `sge/src/lib.rs` line 812,
  `instance('S', ...)`), `mark()` reads `source_type in ('V', 'R')` with the
  cluster's own `yt:` rows excluded (**shipped**,
  `sge/src/dbm_rollout.rs`), and the only rows ytserv writes are `'Y'` with a
  `yt:` message (**shipped**,
  `yt-cluster/ytserv/src/state/sge_worker.rs`), which that filter drops. So a
  roll of `S` files alone would leave every snapshot unmarked and D1's
  `from:`/`to:` line could not hold. It holds because `sge/e2e/roll/` carries
  `V2_1__mark.sql` and `V3_1__mark.sql` beside S2 and S3 - two statements of
  `select 1;` whose only job is to be a version a mark can name - and run
  `46928947673` passed that assertion. Both files are lifted here beside the
  three schema files.
- **What D1 does not reach.** Four things are asserted and no more: the
  narrowed type with its named column, the nullable add under `added:`, the
  `from:` and `to:` marks, and the refusal of a `--diff_before` with no
  `--diff_after`. The `patch`, `Rollout::parse`'s refusal of a mismatched
  file, `to_yaml` and `Mark::of` are **shipped** and covered by unit tests
  only; the rest of the verdict's rules are **shipped** too. An assertion
  beside a feature is not an assertion of it.
- **The man page.** `sge diff` is 2.6.0's, which is published - `schema_guard`
  2.6.0 on crates.io at 2026-12-02T16:53:17Z, the crate's newest version, an
  **external** fact - so `unit/run.sh` has a release to run on. `man/en.h2m`
  still has no `diff` section, though the README and the release note describe
  it.
- **What a cluster does with the answer.** A compatible verdict is what lets a
  roll go node by node; the trial on a paused follower, the diff file carried
  among the roll's own scripts, the forced all-at-once roll with writes paused,
  and the apply that leaves a new column out on a node that has not got it yet
  are all **design** - the code for them is written and builds against the
  released 2.6.0, it is in no release of its own, and no public check covers a
  line of it, so no run is cited for any of it - and they belong to the two
  reserved chapters on node and version compatibility. `roll/`'s five files
  are the CI's, run here on one database, because the verdict itself needs no
  cluster.
- **The patch applied.** `the_diff_file_is_written_and_read_back_and_its_patch
  _makes_the_one_after` deserialises the patch, applies it to the snapshot
  before and asserts the result equals the one after. Doing that from a shell
  needs diff-doc-rs rather than `sge`, so `unit/run.sh` prints the key and
  says what it is for.
- **A verdict on what the snapshot does not hold.** A CHECK constraint
  tightened, a function redefined, a view's query changed, a trigger added:
  each is invisible to both snapshots, so `compatible: true` means compatible
  *as far as the file goes*. The 2.6.0 release note publishes that list under
  *Not judged by `diff`*, and this is the one limit of the instrument that the
  documentation states plainly.

## Source

`sge/src/dbm_rollout.rs`, read entire: the module doc comment for the rules in
the author's words; `MARK` and `Mark` (`line`, `of`); `Rollout` with `to_yaml`,
`parse` and its `SGE-E709`; `diff` for the two marks, the sorted patch and the
verdict; `by_path` for the hunk order that makes the file the same every time;
`keyed` for a snapshot read as one document by name, with a number as its
text; `judge`, `judge_table`, `Col::of` and `has_default` for the per-column
rules; `indexes` for a table's indexes read back out of its columns, with `+`
or an empty name meaning an index of its own; `widens` and `parse_type` for
the type rules; `mark()` for the history query behind `from` and `to`.
`sge/src/dbm_rollout_test.rs` for the eight tests and for the three consts
`unit/` lifts. `sge/src/lib.rs` `diff` for the document on standard output and
the verdict on standard error, and line 812 for an `S` file's history row.
`sge/src/main.rs` for `diff` among the six subcommands, for the standard
output it is allowed, and for `diff_compares_two_snapshot_files` - no server
asked, `SGE-E714`, `SGE-E715`. `sge/locales/rollout.yml` for the nine
incompatible lines, `rollout.compatible` and `rollout.incompatible`, and the
codes `SGE-E707` to `SGE-E715`. `sge/src/i18n/en_clc.yaml` for the `diff`
subcommand's help and for `--diff_before` and `--diff_after`.

`sge/e2e/roll/S1__t.yaml`, `S2__t.yaml`, `S3__t.yaml`, `V2_1__mark.sql` and
`V3_1__mark.sql` for the five files `roll/` lifts, with `sge/e2e/run.sh` steps
Y1, Y2 and D1 for what is asserted about their snapshots and their diffs,
`sge/.github/workflows/e2e.yml` for when that runs, and run `46928947673` of
2026-12-02 - 51 assertions and none failed - for the run it is quoted from.
`sge/.github/workflows/coverage.yml` for the whole `cargo test` with the
PostgreSQL server binaries installed, on every push and pull request.

`sge/README.md` for the 2.6 diff file, `sge/release-notes/2.6.0.md` for `sge
diff`, its rule list and the *Not judged by `diff`* list, and `sge/rollout.md`
with its section on what 2.6.0 built. crates.io for the release itself:
`schema_guard` 2.6.0, published 2026-12-02T16:53:17Z, the crate's newest
version, with the release's Docker image three and a quarter hours behind it.
`sge/man/en.h2m` for the absence of a `diff` section.
`yt-cluster/ytserv/src/state/sge_worker.rs` for the `'Y'` rows the cluster
writes and for its own use of `snapshot_text`. Chapter 2.08 for the argument;
`ex/p2/08-snapshot-and-mark/` for the mark the `from` and `to` keys carry, and
`ex/p2/08-what-a-snapshot-keeps/` for the list the verdict cannot judge.
