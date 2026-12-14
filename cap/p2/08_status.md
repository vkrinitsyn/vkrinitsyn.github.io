---
published: false
---

# 2.08 Dump, compare, reverse engineer - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Everything this chapter describes is 2.6.0's, and 2.6.0 is published | **external**, and verified against the registry rather than against the repository's own documents: the crate is `schema_guard`, 2.6.0 was published to crates.io at 2026-12-02T16:53:17Z, is not yanked and is the crate's newest version; the commit is `3e24aa9`, tagged `v2.6.0`, on `origin/main`. R3 travels with it, because the release was not one moment: the `Publish sge` workflow run `46928949685` succeeded on its third attempt, whose `build-and-publish` job ran 19:47:39Z to 20:09:06Z, so the crate was up at 16:53 and the Docker image at 20:09, three and a quarter hours later. Why the first two attempts failed is the author's account and is **asserted**, not verified. The version after it, 2.6.1, is documentation - `rollout.md`'s YT Cluster part and a version line, with the command `sge` and the crate `schema_guard` as in 2.6.0 - so **no row in this table moves on 2.6.1**, and any behavioural claim about sge here rests on 2.6.0 |
| One catalog reader behind four outputs: `load_schema_of` calls `load_info_schema` and `load_info_schema_owner`, and the deploy's diff, `plan`, `snapshot` and `sge diff`'s input all come from that model | **shipped** and **tested** - `sge/src/dbm_log.rs`, with live integration tests over each of the four |
| The `snapshot` command surface: `--snapshot_to` as a file or a directory (`D<next>__<database>.yaml`), `--snapshot_version`, `--snapshot_format` = yaml / json / superset | **shipped** and documented - `src/i18n/en_clc.yaml`, `README.md` section Usage, `man/en.h2m` section 11 |
| A top-level `source: postgres.<major>` line read from `server_version_num`, since 2.4.0 | **shipped** and **tested** - `LoadResult::load`; `release-notes/2.4.0.md`, dated 2026-11-19; the `test_scen` fixtures carry the line |
| A YAML snapshot starts with `# sge-mark: {...}`, the last `V` version and the `R` tag from sge's history, in the log database when the run writes there; no history, no mark; a history that cannot be read is logged and the snapshot written anyway; JSON has none | **shipped and tested** - `lib.rs`'s `marked`, `dbm_rollout.rs`'s `Mark`; `a_snapshot_starts_with_its_mark` and the live `two_migrations_snapshotted_and_compared`; committed in `tests/test_scen/case1` and `case2`. End to end as well: assertion D1 of sge's `e2e` workflow takes a snapshot of each step of a three-node roll and asserts the diff file carries the `from:` and `to:` marks those snapshots were given, the roll's own `V2_1__mark.sql` and `V3_1__mark.sql` being the versions a mark can name - run `46928947673` of 2026-12-02, 51 assertions and none failed. Documented in `README.md`'s restriction notice and `release-notes/2.6.0.md`. **Released**: the crate `schema_guard` 2.6.0 was published to crates.io at 2026-12-02T16:53:17Z, not yanked, and is the crate's newest version - an external fact in R2's sense. CORRECTS this row's earlier reading, "not released", which rested on `rollout.md` and `TODO.md` rather than on the registry |
| What a snapshot holds: schema `owner`; table `description` and `owner`; column type, `nullable`, `defaultValue`, `primaryKey`, `foreignKey`, comments | **shipped** and **tested** - `dbm_log.rs`; every committed `test*result*.yaml` and `test_scen` fixture |
| A table's `security` row-access declaration, since 2.5.0 | **shipped** - `release-notes/2.5.0.md`, 2026-11-22 ("a snapshot of a database writes back the declarations it holds"); carried through `PgTable.security` |
| Each column's index, since 2.6.0: one per column, the strictest unique one of the fewest columns first then by name; columns of one name a composite; `unique`, a non-btree `using`, `DESC`, a non-default `nulls`, a non-own `collate` carried | **shipped and tested** - `dbm_log.rs`'s `column_index`; `two_migrations_snapshotted_and_compared` asserts `t_code_ix`, the composite `t_ab_ix` over two columns and the unique `t_email_uq` against a live PostgreSQL, and that test runs in the `e2e` workflow's `cargo test` step as well as under `coverage.yml` - run `46928947673` of 2026-12-02. **Released** with 2.6.0, on crates.io since 2026-12-02T16:53:17Z |
| A primary key's index is not written as an index; it is the column's `primaryKey` | **tested** - the same test asserts the `id` column's index is absent, in those words |
| The README's snapshot restriction notice is wrong on not-null and foreign keys | **derived**, and open: the notice was updated at 2.6 for the indexes and the mark but still reads "but not null and fk constraint", which every relevant committed fixture contradicts. No source reconciles them |
| The catalog read goes past columns: the primary key from `pg_constraint`, indexes from `pg_index`, foreign keys through `information_schema.table_constraints`, triggers from `pg_trigger`, privileges from `information_schema.table_privileges`, the row-access registry - all held in `PgTable` | **shipped** - `schema_guard/src/loader.rs`, a pass per object kind |
| The snapshot writer sets `triggers`, `grant`, the table-level `sql` and `constraint`, and `label_admin` to empty, and leaves a column's `partition_by` and `encrypted` unset | **shipped** - `dbm_log.rs`, in the table and column constructors |
| `relkind IN ('r','v','m','p')`, so a view and a materialised view come back as their columns with the query lost and a partitioned table as a plain table | **shipped** for the join (`loader.rs`); the view's consequence is published in `rollout.md`'s "Not judged" and `release-notes/2.6.0.md`, the partitioned table's is **derived** from the code alone |
| Never read: sequences, functions, `CHECK` constraints, table-level unique constraints, policies as objects, an index's expression and `WHERE`, a second index on a column with a stricter one | **shipped** as an absence, and recorded as one - `rollout.md` section "Not judged", `release-notes/2.6.0.md`, and `sge help snapshot`'s notice that a dump and a hand-written YAML may differ |
| The gap between read and kept - triggers and privileges fetched, held in memory, then written out empty - is in the code and in no document | **derived**. The two halves are each documented; the asymmetry between them is not |
| The comparison form sorts schemas and tables by name, applies a `skip` list, and leaves `source:` empty; `snapshot_text` and `plan_text` are the library entry points | **shipped** and **tested** - `lib.rs`, `dbm_log.rs`'s `load_schema_of`; `a_snapshot_text_compares` builds two databases in different orders on a throwaway PostgreSQL and asserts equal texts, the skipped tables absent, and an unskipped read different. That test runs under `coverage.yml` and in the `e2e` workflow's `cargo test` step both - run `46928947673` of 2026-12-02 |
| A cross-database compare is a library call, not a command | **shipped** as stated: no subcommand reaches `snapshot_text` or `plan_text` |
| The example method: `sge snapshot` diffed against a committed YAML fixture, `pg_dump -s` filtered through a `grep -Ev` and diffed against a committed `.sql` | **shipped**, and **tested** as a method - the `test.sh` of `baseline`, `schemas`, `simple`, `sql-and-yaml` and `versions`, walked by hand by `test-all.sh` and run unattended by assertion E1 of sge's `e2e` workflow against a fresh `postgres:14` container, run `46928947673` of 2026-12-02 |
| Sixteen example directories, all with a `test.sh`; five compare a YAML snapshot across seven fixtures; seven compare a filtered `pg_dump`; seven workflows under `.github/workflows/`, of which `coverage.yml` installs PostgreSQL and runs the whole `cargo test` on every push and pull request, and `e2e.yml` runs that and then the walkthroughs | **derived** from the tree as it stands, every count re-taken from the files 2026-12-02. The seven are `apt` (the publish workflow, named "Publish sge"), `audit`, `coverage`, `e2e`, `sbom`, `scout` and `trivy`. CORRECTS this row's earlier count of six and its claim that none of them runs the walkthroughs. Chapter 17 owns what CI coverage proves |
| The walkthroughs run unattended: `e2e.yml` builds the binaries, then `e2e/run.sh` case E1 runs every `examples/*/test.sh` against a fresh PostgreSQL 14 in a container, on every push, every pull request, `workflow_dispatch` and a daily cron at 07:50 UTC, with the whole run measured for coverage at a gate of 85% of the lines | **tested** - sge's `e2e` workflow, run `46928947673` of 2026-12-02, 51 assertions and none failed, sixteen of them E1: `baseline`, `createdb`, `dryrun`, `env`, `etl`, `logdb`, `s1etl`, `s2etl`, `s3etl`, `schemas`, `simple`, `sp`, `sql-and-yaml`, `tag`, `url`, `versions`. Coverage in that run was 94.30% of lines against the 85% gate. CORRECTS this row's earlier reading, "written and not committed", and with it the chapter's sentence that not one example had run unattended |
| All seven committed example YAML expectations open with the `source:` line, and the four from directories that carry a `V` script open with the mark above it | **tested**, where it was a fact of the tree before: each of the seven is one side of a `diff -B` that E1 runs against a snapshot taken from a fresh database in the same job, so the tree's agreement is now asserted - run `46928947673` of 2026-12-02. Re-read 2026-12-02: `simple/test_result.yaml`, `sql-and-yaml/test_result.yaml` and `versions/test1_result.yaml` and `test2_result.yaml` open with `# sge-mark: {"version":...}` and then `source: postgres.14`; `baseline/test_result.yaml` and `schemas/test1_result.yaml` and `test2_result.yaml` open with `source:` alone, their directories declaring only `S` files and `after.sql`, so there is no `V` version for a mark to name. The comparison is a plain `diff -B` with no filtering, so each has to match byte for byte. That they are the day's expectations is 2.6.0's own repair, listed under its release note's *Fixed* |
| `sge info` prints the version, outcome, tag and author per `--db_target` and `--db_catalog`, as YAML or JSON, and answers from the log connection rather than the target's catalog | **shipped** and **tested** - `lib.rs`'s `load(false, ...)` resolving to `StatementLog::load_formatted`; `man/en.h2m` section 10 |
| `info`'s own help points at an `--info_format` option the tool does not define | **derived** - the key appears in `en_clc.yaml`'s `info` entry and in no `args` entry |
| One log database for every environment, read by a web application that checks the schema version across environments | **design** - the author's position in `cap/p4old/05-microservices-devops-and-monitoring.md`, stated there in one sentence. The ledger mechanism is shipped and is chapter 03's; no such application exists in any repository read |
| `sge` has six commands: `migrate`, `prepare`, `plan`, `snapshot`, `info`, `diff` | **shipped** - `src/main.rs`'s dispatch |
| `sge diff` reads two YAML snapshots and writes `from`, `to`, `compatible`, `incompatible` a line each, `added` with defaults and nullability, and diff-doc-rs's `patch`, logging the verdict | **shipped**, and **tested** in the four places assertion D1 reaches: a narrowed type gives `compatible: false` and the incompatible lines name the narrowed column; a column added nullable gives `compatible: true` and is listed under `added:`; the document carries the `from:` and `to:` marks taken from its two snapshots; and a `--diff_before` with no `--diff_after` is refused. Six assertions in all - sge's `e2e` workflow, run `46928947673` of 2026-12-02. Plus eight unit tests in `dbm_rollout_test.rs`, one of them live, under `lib.rs`'s `diff` and `dbm_rollout.rs`. **Released** with 2.6.0, on crates.io since 2026-12-02T16:53:17Z. In `README.md` section "A migration's diff file (2.6)" and `release-notes/2.6.0.md`; still absent from `man/en.h2m` |
| The rest of the diff's surface: the `patch` such that the snapshot before plus it is the one after, `Rollout::parse` refusing a file whose verdict does not match its own lines, `Rollout::to_yaml`, and `Mark::of` reading a snapshot's mark back out | **shipped** and not tested. D1 asserts four things and no more, and none of them is one of these; the unit tests in `dbm_rollout_test.rs` exercise the module, and no named public check covers the four listed here. The boundary is deliberate: an assertion next to a feature is not an assertion of it |
| `sge::dbm_compare` is the only reference-against-target comparer: `Match`, `TargetSuperset`, `Excluded`, `Mismatch`, on columns and types only, reachable from no subcommand and named in no README | **shipped** as a library module, **tested synthetically** - unit tests over hand-built `PgTable` values, no integration test, no example |
| `data_pairs` passes on only the tables the schema compare let through; `diff_data` ships beside `sge` in the deb and the rpm; each tool's documentation points at the other for the other half | **shipped** - `dbm_compare.rs`, `Cargo.toml`'s deb and rpm asset lists, `diff-data/README.md` |
| Adoption: `prepare` creates the history table, with its `A` script, then `snapshot` writes the shape already there | **shipped** and run by hand - `examples/baseline/test.sh` and its README |
| No stated practice for what to do with a snapshot after taking it | **derived** from an absence: `examples/baseline` shows the mechanics and states no habit, and the article series does not fill it |
| `schema_guard_tokio::mapping` converts a schema between vendors on apply only; `sge` calls none of it, `sge-sqlite` and `sge-mysql` do through `src/xdb.rs` | **shipped** - `schema_guard/yaml.md` (owner's note, 2026-11-19), `sge/src/xdb.rs`'s use of `mapping::{Mapping, Source}`. That `agent.md` still says "nothing in sge calls the mapping yet" is **derived** staleness |
| A full data snapshot by `pg_dump`, "for featuring reverse eng" | **not built** - `sge/TODO.md` lists it as a TODO item |
| `--snapshot_data` takes named tables, optionally with a colon and a view, and writes `D<next>__<schema>_<table>.csv`; a wildcard is not supported and any `*` ends in SGE-E403 | **shipped** - `en_clc.yaml`'s `snapshot_data`, `dbm_etl.rs`'s `find_set` / `find_sets`; `TODO.md` states the SGE-E403 behaviour in those terms |
| Table patterns and value masking, with a masked view as the workaround | **not built** - both are open items in `sge/TODO.md`, which names the workaround |
| Every PostgreSQL type's CSV form and its NULL handling | **tested** - `tests/integration-test6.rs` asserts each column's CSV text against a live server, the escaped literal `NULL` included |
| The round-trip contract: `snapshot` writes the schema and its CSVs as a pair, the schema carrying a relative file name resolved against `--snapshot_to` or `--source_dir` | **asserted** three times - `cap/p4old/07-etl-extract-transform-load.md` sections 1, 2 and 5, `en_clc.yaml`'s `--etl` help, `man/en.h2m` section 12's bare `data_file: D1__customer.csv` |
| The shipped code breaks it: `dump_to` puts the directory into the name and assigns the whole path into `data_file`, the committed fixture records a directory-qualified path where the hand-written input is bare, and the loader prepends its directory again | **derived** from `dbm_etl.rs` and `tests/test_scen/case2/dump.yaml`, and **tested nowhere** end to end: no test or example loads the schema file a `--snapshot_data` run wrote. E1 does not change that, and the reason is worth recording. `examples/etl` is the one directory in the sixteen that takes a `--snapshot_data` snapshot, and it takes it into the default `./`, so the name it records is `./D1__test_schema_test_copy.csv`; its next step loads the rows back through the bare name in the hand-written `S1_0__schema.yaml` beside it, not through the file the dump wrote. So the harmless case is the only one any assertion exercises, which is the shape of the fault rather than a check of it |
| The Superset bundle: Superset's v1 import format, 2.1 and later, one database and a dataset per table from `load_schema`, no extracted data, the URI's password masked, `--superset_uuid` the only route for `superset import-datasources` | **shipped** behind the `superset` feature, which an `sge` built without it refuses - `schema_guard/README.md` section "Apache Superset datasets", `en_clc.yaml`, `lib.rs` |
| An import takes over the dataset Superset holds for that table, a hand-made one too, and with the command line's overwrite deletes its metrics and calculated columns | **external** - stated by `schema_guard/README.md` about Superset's own import behaviour, not measured here |
| The cluster's whole-schema compare was decided as `pg_dump --schema-only` now, a deeper `sge snapshot` later, because the snapshot compare "is where a hand-made change on one node hides" | **shipped** as a decision and documented - `yt-cluster/sge_worker.md` section 12, gap 3 and decided 3, analysis of 2026-11-06 |
| The nightly: a snapshot agreeing across nodes, a table on one node named, a node down answering "no answer"; and in the dump check an index and a redefined function each naming their node, the group diff showing `+CREATE INDEX sw_one_ix`, the nodes equal again once put back | **tested** - `yt-cluster-lite/tests/topology/38_sge_worker.sh`, W19 to W21 and W25a to W25k |
| A snapshot taken by the command line agrees across the nodes of a rolled cluster: two of three nodes' snapshots are md5-identical to the first node's, comment lines dropped first | **tested** - assertion Y2 of sge's `e2e` workflow, run `46928947673` of 2026-12-02, after Y1's three-step roll across `dbinvent/yt:1.21` nodes on 5441, 5442 and 5443. Two boundaries travel with it: the comparison strips comment lines, so the mark is outside what it asserts; and it asserts agreement after a roll that went through, not the finding of a difference, which is still W19 to W21's |
| The "later" has arrived for indexes and not for functions, and nothing re-measures the decision | **derived**: 2.6.0's `column_index` closes the index half of gap 3, the topology suite still runs `pg_dump`, no test asserts an index through the snapshot check, and no source revisits the decision |
| The cluster's whole-schema dump waits at most 10 s for a lock | **shipped** - `sge_worker.md` section 7 states the bound; it is a chosen limit and not a measurement |
| What a snapshot costs: time, output size, lock behaviour on a production catalog | **no source**. Nothing in any repository read measures any of the three, so the chapter gives no advice about running one against a busy primary |
| The compatibility verdict's rules, the trial on a spare follower, the forced all-at-once roll, and the apply that leaves a new column out on a node that has not got it yet | **design**, and the code exists: the behaviour is specified in `sge/rollout.md`'s YT Cluster part, the cluster daemon's code for it is written and builds against the released 2.6.0 (`ytserv/Cargo.toml` line 145 pins `schema_guard` 2.6.0 under the name `sge`), it is in no release of its own, and no public check covers a line of it. `yt-cluster-lite/tests/topology/38b_rollout.sh`, the topology test that would, has not run, so **no run id exists for any of it and none is cited**. The author's decision of 2026-12-02 settles the tag. Handed whole to the two reserved chapters on node and version compatibility |
| This chapter's own instrument read from the cluster's end: a CI's `sge diff` on staging writes the diff file, the roll carries it among its scripts as `rollout-<version>.yaml` - shallowest of that name, and never read as a script because a script's name begins with `S`, `P`, `V` or `R` - the cluster takes its verdict from that file before any node but a trial runs the roll, and because the file names the columns the roll adds, a write that leaves one of those columns alone commits on every node while the roll is open, where the first node to gain a new column used to fail every write naming it | **design**, with the code written and in no release, exactly as the row above; the sentence in both editions says so in its own voice. No run id, because none exists. The other two ways the diff file is found, the trial's own `dbm_rollout::diff`, `min_cluster_size`, the gate's other rules, the NULL-beside-DEFAULT refinement and the eight YT-E195x messages are not claimed here at all: the rollout chapters own them. The 64 MiB limit (YT-E1955) and the unreadable-diff path (YT-E1956) have no named check of any kind and are claimed nowhere |

## Which workflows the rows above mean

Re-read 2026-12-02, after 2.6.0 was released. `sge` carries seven workflows -
`apt` (the publish one, named "Publish sge"), `audit`, `coverage`, `e2e`,
`sbom`, `scout`, `trivy` - and two of them run the code. `coverage.yml`
installs `postgresql` so each integration test can `initdb` a throwaway cluster
of its own, then runs the whole `cargo test` with line coverage on every push
and pull request, with no gate. `e2e.yml` runs on every push except
`dependabot/**`, on every pull request, on `workflow_dispatch` and on a daily
cron at 07:50 UTC, and in one step runs `cargo test --no-fail-fast`, builds the
binaries with `sqlite,mysql`, runs `e2e/run.sh`, and then fails under 85% of
lines; it pulls `dbinvent/yt:1.21`, `postgres:14` and `mysql:8.4`.

So **tested** in a row above means one of two things, and each row says which:
run by `cargo test` under either workflow - `dbm_rollout_test.rs`'s eight
tests, the live `two_migrations_snapshotted_and_compared`, `lib.rs`'s
`a_snapshot_text_compares`, the `test_scen` integration tests - or asserted by
`e2e/run.sh` itself, which is where the walkthroughs and the roll live: E1 for
the sixteen `examples/*/test.sh`, Y1 and Y2 for the three-node roll and the
nodes' snapshots compared, D1 for the four things `sge diff` is asserted on.
The run behind every citation in this file is **`46928947673`** of 2026-12-02,
workflow `e2e`, branch `main`, event `push`, success in 5m50s, log ending
`== e2e: 51 passed, 0 failed`, coverage 94.30% of lines. This replaces the
earlier reading, which had the walkthroughs covered by nothing and `e2e.yml`
itself written and not committed.

`schema_guard`, which supplies `loader.rs` and the catalog passes of this
chapter's first rows, carries two committed workflows: `ci.yml`, whose matrix is
the default feature set and `--features slog`, with a coverage job gated at 71%
of the lines and `postgresql` installed in both matrix cells and in the coverage
job; and `e2e.yml`, which builds with `--features slog,sqlite,mysql`, starts a
MySQL 8.4 service and runs daily as well as on every push, so the SQLite and
MySQL suites that `ci.yml`'s matrix does not reach are reached there.
`tests/e2e_evolve.rs`, with `postgres_made_changed_in_place_then_nothing_to_do`,
is committed (875956e) and runs under both. Nothing in this chapter rested on
either of those being absent, so no row here changed for them.

## Settled since this file last asked

- Whether the sixteen walkthroughs get an unattended run. They have one, and it
  passes: E1 of sge's `e2e` workflow, run `46928947673` of 2026-12-02.
- Whether `ex/p2/08-what-a-snapshot-keeps/` may stay **Verified**. It may, and
  it does. `ex/README.md` defines that class as lifted from a test or example
  directory *that runs in CI*, and `sge/examples/sql-and-yaml/` is one of E1's
  sixteen: its `test.sh` diffs `test_result.sql`'s `CREATE TRIGGER` against a
  `test_result.yaml` with no trigger key, in one run, and that run is the one
  cited above. The class line and the prose under it now name the assertion.
- Whether 2.6.0 publishes. It has: `schema_guard` 2.6.0 on crates.io at
  2026-12-02T16:53:17Z. The chapter no longer says anywhere that it has not.

## Open, and queued for the author

- Whether the rest of `sge diff` is meant to stay unasserted. D1 covers four
  things; the `patch`, `Rollout::parse`'s refusal, `to_yaml` and `Mark::of` are
  shipped and have no named public check, and the chapter says so rather than
  reading the four as six.
- Whether a snapshot's own schema file is ever meant to be migrated from. It is
  the only path the directory-in-`data_file` fault sits on, and the one path
  nothing in CI takes - E1's single `--snapshot_data` run writes into the
  default `./` and loads its rows through a hand-written declaration instead.
- Whether the three-and-a-quarter-hour gap between the crate and the release's
  Docker image needs saying anywhere the book tells a reader to take 2.6.0, and
  whether the cause of the two failed publish attempts may be printed. It is
  the author's account and is carried here as **asserted**.

## Figures

The chapter's five figures are `cap/img/p2-08-read-versus-kept.svg`,
`p2-08-one-index-per-column.svg`, `p2-08-info-against-snapshot.svg`,
`p2-08-verdict-both-ways.svg` and `p2-08-data-file-twice.svg`, one file each,
shared by the two editions with a caption and an alt text per language. What
each rests on is set out in `cap/p2/00_figures.md`, section "## 2.08"; the rows
above are the evidence those entries cite. Two of them draw a thing no document
states: the read-against-kept asymmetry, and the direction the verdict has.
