---
published: false
---

# 2.03 Non-versioned schema control - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

## The model, and the two inputs

| Claim | Status |
|---|---|
| The non-versioned path has exactly two inputs: one YAML file saying what must exist, and the live catalog read at the start of the run | **shipped** - `schema_guard/agent.md` §What it is ("declarative and append-only", "each time it produces only what is missing"); the loop's halves in `schema_guard/src/loader.rs` and `src/table.rs` |
| The catalog read is seven stages - columns with their types, defaults and nullability, then primary keys, indexes, foreign keys, triggers, grants and the row-access registry - and none of them is a per-table query | **shipped** - `schema_guard/src/loader.rs`, `load_info_schema` calling `load_info_cc`, `_pk`, `_idx`, `_fk`, `_tg`, `_grant`, `_security` in that order, every query schema-wide |
| The model is declarative and append-only: what the database has and the file does not name is left alone, and no `DROP` is generated for it | **shipped** - `schema_guard/agent.md` §What it is, the first of its two rules. `yt/pillars.md` pillar 20 makes the same claim for the open-source half |
| A declaration adds columns when the table exists, and creates the table with the whole set of columns when it does not | **design** - the author's own closing rule, `cap/p4old/01-parallel-backend-development.md` §Vazhno pomnit!. Design position, not a reading of the code and not a measurement |
| A partial table definition is the normal shape of a declarative file | **shipped** - the same rule, worked in `sge/examples/schemas/`, whose `README.md` says the second file adds a column "without providing full columns list from the previous schema version" |
| After the second target of that example `test_ref_table` carries three columns - `id` and `test` untouched from the first file, `extra` added - while `test_table`, declared again, produces nothing | **tested** - `sge/examples/schemas/test2_result.yaml`, the committed snapshot the directory's own `test.sh` diffs after each target, with `test2_result.sql` from `pg_dump` beside it. Case E1 of `sge/e2e/run.sh` puts every `examples/*/test.sh` past a fresh PostgreSQL 14 and `sge/.github/workflows/e2e.yml` calls it on every push, on every pull request and on a daily cron; `examples/schemas` is one of the sixteen E1 ran in run `46928947673` of 2026-12-02, 51 assertions and none failed |

## What a run can change

| Claim | Status |
|---|---|
| The vocabulary of an apply is a type with eleven fields - `create`, `columns`, `altered`, `indexes`, `grants`, `triggers`, `foreign_keys`, `primary_key`, `owner`, `comment`, `rows` - and there is no twelfth and no field for a drop | **shipped** - `schema_guard/src/changes.rs`, the `Changes` struct in full |
| A table that changes nothing hands back no changes rather than an empty set | **tested** - `schema_guard/tests/plan.rs`, `each_table_comes_with_its_changes`, whose `assert_eq!(seen[2], (Some("public.same".into()), None, 5))` is the claim, against the throwaway cluster `tests/common/mod.rs` builds with `initdb`; in both cells of the CI matrix, which installs PostgreSQL (`.github/workflows/ci.yml`), and in `.github/workflows/e2e.yml`, which installs it too and runs every test with `--features slog,sqlite,mysql`. Where no server binary exists the test says so and passes |
| A whole declaration applied a second time changes nothing at all: `migrate1` returns no tables changed, on PostgreSQL as on SQLite and MySQL | **tested**, and committed - `schema_guard/tests/e2e_evolve.rs`. `postgres_made_changed_in_place_then_nothing_to_do` makes version 1, inserts a row, applies version 2 - a column added, a type widened, an index added - checks the widened type, the added column and index and the kept row, then takes a dry run and applies version 2 again, asserting `migrate1` returns 0 and printing what the dry run would have done if it had anything; it repeats the assertion for an encrypted column. `sqlite_on_a_file_made_changed_in_place_then_nothing_to_do` and `mysql_made_changed_in_place_then_nothing_to_do` are the same life on the other two engines. `.github/workflows/e2e.yml` runs all three with a MySQL 8.4 service. This closes what the chapter printed as an open question until 2026-12-02. The same property is now asserted through the tool's own binaries as well: cases S1 and M1 of `sge/e2e/run.sh` run `sge-sqlite` against a file database and `sge-mysql` against `mysql:8.4`, each twice over one directory, and check that the second run leaves the script's single row as it was and that `--plan` then names no file - six assertions each in run `46928947673` of 2026-12-02. Those two cases are the regression test for another of 2.6.0's three fixes, that a plan after a run names nothing: a plan had read any statement for the history table as the table being missing and listed every file to run again - **shipped**, `sge/release-notes/2.6.0.md` §Fixed, and chapter 16's to tell. Neither case reaches a third apply, and neither asserts anything about the schema half's rollback-when-nothing-changed branch |
| The tool's plan digest is built from those fields and not from the SQL | **shipped** - `sge/src/dbm_digest.rs`: a schema file's step comes from "the changes schema_guard's dry run hands over ... no SQL read back" |
| `migrate1` takes a validated file and a database URL, connects, opens one transaction, applies with default options, commits, and returns the number of tables changed | **shipped** - `schema_guard/agent.md` §API; `schema_guard/README.md` §Merging YAML defined schema and data, where it is one line of code |
| Failfast is the default, so a change the generator refuses returns an error and the single transaction takes everything back | **shipped** - `MigrationOptions` is all `false` by default, `schema_guard/agent.md` §MigrationOptions |
| That path carries no version, no history table and no record | **shipped** - nothing in the crate's API writes one; the history enters with the tool |
| A declaration is text, so two authors each adding a column to one table resolve it as a text merge in the version control they already have | **design** - `cap/p4old/01-parallel-backend-development.md`, with `schema_guard/yaml.md` §Key features ("Aggregate changes from multiple commiters and tolerate to execution order"). The worked comparison is chapter 06's |

## What validation catches, and what it does not

| Claim | Status |
|---|---|
| Both loaders validate the document against the format's own schema before any statement runs, so a misspelled key is a load error rather than a half-applied database | **shipped** - `schema_guard/agent.md` §API for `load_schema_from_file` and `load_schema_from_src`; `schema_guard/src/schema.yaml` with the vendored `src/yaml_validator` |
| A repeated column name inside one table is a parse error naming the file, the table and the column's position | **shipped** - `schema_guard/src/utils.rs`, `OrderedHashMap::append` refusing a key it already holds; `schema_guard/src/table.rs`, the `table.column` error carrying `index`, `count`, `table` and `in_file` |
| That is the whole of it: two columns of different names and incompatible intent pass, as do a merge that drops one author's line and a merge that keeps the wrong side | **derived** for the three that pass, and nothing asserts the same-name refusal either. The merge that works is **tested**: case E2 of `sge/e2e/run.sh` checks that `docs/S1_0__schema_alise.yaml` and `docs/S1_0__schema_john.yaml` each add one column to `docs/S1_0__schema.yaml`, merges them with `git merge-file` as a three-way merge, finds no conflict, applies the merge and asserts `test_table` comes out as `id,name,tr,code` - four of the 51 assertions of run `46928947673`, 2026-12-02, none failed. It reaches the merge that works and none of the three that pass unremarked |

## The format against the engine

| Claim | Status |
|---|---|
| `data_file` and a table's `transaction` key are parsed by the crate and acted on by the tool | **shipped** - `schema_guard/agent.md` trap 8 for the crate's side; `sge/README.md` §Schema files for the commit after each changed table under `schema_transaction=table`, `retry` or a table's own `transaction: table`, and `sge/src/dbm_etl.rs` for the data load |
| `pg_partman` on a column is parsed, validated and acted on by nothing, while `partition_by` beside it works - one column, one method, `PARTITION BY` in the `CREATE TABLE` | **not built** for `pg_partman` - `schema_guard/agent.md` §YAML in short, "passes validation but nothing acts on it yet"; **shipped** for `partition_by`, same section and §What it generates |
| Schema-level `roles`, `functions`, `views`, `sequences` and `procedures` are parsed, validated and acted on by nothing | **not built** - `schema_guard/src/schema.yaml`, the comment "reserved for future usage - not yet implemented" standing above the five keys; `schema_guard/agent.md` trap 8 |
| A schema-level `owner` is parsed and ignored; the owner comes from `schemaName` | **shipped** - `schema_guard/agent.md` trap 8 (`Schema::new` reads the owner from `schemaName`) |
| Row-access declarations are on no parsed-not-acted-on list: the crate deploys them, and the tool runs the same step itself | **tested** - `schema_guard/agent.md` §What it generates, the `security` (2.5.0) row; `sge/agent.md` §State on 2026-11-23 records `security::link` at parse and `security::deploy_all` after the tables, reviewed 2026-11-22, with the test `a_schema_files_security_is_deployed` against a real server. The subject itself belongs to the security material this part has not placed |

## Declared on create, never revisited

| Claim | Status |
|---|---|
| A changed `defaultValue` on an existing column produces nothing; defaults are set only at column creation | **shipped** - `schema_guard/agent.md` §What it generates, the row "`defaultValue` changed on an existing column -> nothing" |
| `nullable: false` on a nullable column produces nothing; `NOT NULL` is never added to an existing column | **shipped** - the same table, and trap 2: a column first deployed nullable stays nullable |
| A column `description` reaches the database only at table creation, while the table comment is written whenever the table changed | **shipped** - `schema_guard/agent.md` trap 4 |
| A changed `sql` suffix changes nothing; it is used only when its object is created | **shipped** - `schema_guard/agent.md` trap 10 |
| A composite primary key is expressed only in `CREATE TABLE`, and `sql` or `constraint` on an existing column produces no `ALTER TABLE`, foreign keys excepted | **shipped** - `schema_guard/agent.md` §What it generates; `sge/README.md` §Schema/Table deploy by definition restriction notice states both |

## A schema file is code

| Claim | Status |
|---|---|
| Column, trigger and grant names pass through a function that truncates rather than escapes, cutting the name at the first space, dot, semicolon, newline or tab | **shipped** - `schema_guard/src/utils.rs`, `safe_sql_name` |
| `type`, `defaultValue`, `sql`, `constraint` and `proc` go into the generated statement verbatim | **shipped** - `schema_guard/agent.md` trap 9, whose own conclusion is the section's: review a schema file like code, and never build one from user input |
| Every SQL field passes one filter that drops whatever follows the first `--` outside a quoted text | **shipped** - `schema_guard/agent.md` trap 1 (`utils::as_esc`), with the 2.3.1 exceptions for quoted text and for a `description` |
| A `data` row's values are written as literals with their quotes doubled, and a value that reads as SQL is a value and not a statement | **tested** - `schema_guard/tests/data_rows.rs`, `a_value_with_a_quote_is_inserted_as_written`, against the throwaway cluster; the asserted rows include `O'Brien` and `x'); drop table people; --` |

## The version, in the tool

| Claim | Status |
|---|---|
| The version orders a schema file against the `P`, `V` and `R` files of the same directory in one namespace, and is compared against `--target`, which drops every file above it | **shipped** - `sge/src/dbm_files.rs`, `FileFilter::parse_type` and the directory load; the ordering by type code is the author's own table in `cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Poryadok vypolneniya |
| An empty version part parses as `0.0.0` | **tested** - `sge/src/dbm_files.rs`, `flyway_file_names_parse` asserts `semver_parse("")` directly and through `R__view.sql` |
| No example or test in either repository ships a version-less `S` file, and the library path has no file name at all | **derived** - the absence across `sge/examples/`, `sge/src`'s own tests, `sge/docs/` and `sge/e2e/`, whose own committed schema files are `roll/{S1,S2,S3}__t.yaml` and `xdb/S1__a.yaml`, each with a version part; the library's entry points take a path or a string, never a versioned name |
| Two schema files whose versions parse equal are one key in the loader's map, so the second read replaces the first | **derived** - `sge/src/dbm_files.rs`, the `schemas` map and its `insert`. No test covers two `S` files at one version |

## The two halves of the tool

| Claim | Status |
|---|---|
| The script half consults the history: a `P`, `V` or `R` file whose recorded checksum matches the file on disk is not run again | **shipped** - `sge/src/dbm_log.rs`, `StatementLog::deploy` returning early on an equal checksum |
| The schema half consults nothing: it picks the file by version alone and never reads the history | **shipped** - `sge/src/lib.rs`, `deploy_all_schemas`, `files.schemas.get(ver)` with no reference to `logs` |
| It steps through the file's schemas, the row-access declarations, the foreign keys and the data load, then rolls the transaction back when nothing changed and commits when something did | **shipped** - the same function, the `do_persist` branch |
| A committed run writes one history row, upserted so a later run increments a `times` counter rather than adding a second | **shipped** - `sge/src/dbm_log.rs`, `persist_into`: `times = times+1` on the update path, an insert otherwise |
| The row carries a checksum of the file, and for a schema file that checksum is never read back | **derived** - the `S` path calls `instance('S', ..).persist(..)` in `sge/src/lib.rs`, bypassing the `deploy` that is the only reader of a recorded checksum |
| The author's second article classes `S` as a changeable type that runs if it has not run or if its file changed; the code applies a schema file on every pass whatever the history holds | **design**, corrected against the code - `cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Poryadok vypolneniya for the table, `sge/src/lib.rs` for the mechanism the chapter prints instead |

## Nothing to go back to

| Claim | Status |
|---|---|
| A schema changed without a new number cannot be rolled back | **asserted** - the author's closing margin note in `cap/p4old/03-developing-and-deploying-code-in-the-database.md` |
| A schema file edited in place leaves no earlier declaration anywhere: the row keeps a path, a version, a digest and an outcome, and not the YAML | **derived** - `sge/src/hl_table.yaml`'s columns read with the unread checksum above |
| A repeatable script has a rollback-like move - make the recorded checksum differ and the body deploys again - and a schema file has none | **shipped** for the lever - `sge/src/dbm_log.rs`, the branch where a file that is neither `V` nor `P` and whose checksum differs falls through and runs. The article describes it as practice |
| The convention that answers a renumbered schema: bump the version and ship either the whole declaration again or only the delta | **asserted** - the same margin note, and no repository source states it |
| Bumping the number keeps the earlier declaration addressable as a file and reverses nothing, because the generator emits no `DROP` | **derived** - the append-only rule applied to the renumbered file. What re-applying that earlier version with `--target` does is documented nowhere |
| Schema rollback is dangerous and unnecessary; the real answer is backup, deploy and restore, with a regular pushback of production schema and data into test and development, cleansed and obfuscated | **asserted** - `cap/p4old/03-developing-and-deploying-code-in-the-database.md` §§Paru slov o Rollback, two reasons on each side, with no incident, procedure or measurement behind any of them |
| The tool has no backup or restore command, and the obfuscation step has no procedure in the product | **derived** - the subcommand list in `sge/README.md` §Usage, and the absence of the step anywhere in `sge` or `yt-cluster` |

## The history table, declared in this format

| Claim | Status |
|---|---|
| `sge_history` is a YAML table definition compiled into the binary - seventeen columns, among them `times`, `checksum`, `target` and `script_tag` - declared exactly as a user table is | **shipped** - `sge/src/hl_table.yaml`, seventeen `column` entries; `STATEMENT_LOG_TBL` in `sge/src/lib.rs` parses it at startup |
| At startup the tool clones that definition, renames it to whatever the configuration says, and deploys it through the same per-table code path any declared table takes | **shipped** - `sge/src/lib.rs`, `baseline_deploy`: the clone, `cfg.history_table_name()`, then `Table::deploy_plan_pg` |
| The deploy is recorded as an `S` row whose version is the word `baseline` and whose checksum is empty | **shipped** - `baseline_deploy` calling `instance('S', BASELINE, "", &BASELINE.into())`, with `dbm_log.rs` leaving the checksum empty for that file name |
| `prepare` creates the history table and nothing else | **shipped** - `sge/README.md` §Usage: "create the history table only" |
| From 2.6.0 a YAML snapshot opens with its mark - a comment, `# sge-mark: {"version":"1.4","tag":"v1.4"}`, the last `V` version applied and the tag its `R` scripts last ran with, read out of sge's history; no history, no mark | **shipped** - `sge/rollout.md` §Built in sge (2.6.0, 2026-12-01, published 2026-12-02) and `sge/release-notes/2.6.0.md` §Changed. 2.6.0 is released, so this is behaviour and not a plan: the crate `schema_guard` 2.6.0 has been on crates.io since 2026-12-02T16:53:17Z and is the newest version there - **external**. Nothing here rests on 2.6.1, which is documentation and adds no code |
| The two example directories this chapter quotes apply no `V` script and neither of their golden snapshots carries a mark, while `simple`, `sql-and-yaml` and `versions` carry one | **tested** - `examples/baseline/test_result.yaml` and `examples/schemas/test1_result.yaml` and `test2_result.yaml` begin at `source: postgres.14`, while `examples/simple/test_result.yaml` begins `# sge-mark: {"version":"1.1"}` and `examples/versions/test1_result.yaml` `{"version":"1.0"}`. Each directory's `test.sh` asserts its golden with `diff -B`, which ignores blank lines and nothing else, under `set -Eeu`, so a mark emitted where the golden has none would fail the case; all five directories are among the sixteen E1 ran in run `46928947673` of 2026-12-02 |
| A database the library path alone has touched has nothing for a mark to be read from | **derived** - the crate writes no history row at all (the row in "What a run can change" above) and the mark is read out of sge's history. No test covers a snapshot of such a database, and no source states what `snapshot` does where the history table is absent rather than empty |
| The baseline example's committed snapshot is that renamed table with its seventeen columns, in a schema of its own | **tested** - `sge/examples/baseline/test.cfg` sets `table=sql_history` and `schema=sge`; `test_result.yaml` holds `sge.sql_history` with seventeen columns. The same example also checks the version and runs an `A` script. As with the two-file case above, the job that diffs it is case E1 of `sge/e2e/run.sh` under `sge/.github/workflows/e2e.yml`, and `examples/baseline` is one of the sixteen it ran in run `46928947673` of 2026-12-02, so the snapshot is compared by a job and not by hand |

## Inside the product

| Claim | Status |
|---|---|
| The crate is a linked dependency of the cluster daemon, which is why the node schema gate can read a node's columns and primary key at all | **shipped** - `ytserv/Cargo.toml` depends on `schema_guard_tokio` and on `schema_guard` as a library. The gate itself is chapter 14's |
| The cluster's migration options are a configuration row the tool reads with its cluster flag on | **tested** - `sge/README.md` §YT Cluster has it as `yt_cluster = true` reading the `C sg_migration` row of the config table, and case Y1 of `sge/e2e/run.sh` exercises it: a three-node YT Cluster from the published `dbinvent/yt:1.21`, each node's row set to `with_size_cut`, sge run against each node's own database a node at a time, all three narrowing the column; a standalone PostgreSQL with no such row refuses the same narrowing with `SG-E044`. Run `46928947673` of 2026-12-02, eight Y1 assertions among the 51, none failed. Y1 is also the regression test for one of 2.6.0's three fixes: `yt_cluster` and `yt_config_table` were ignored as unknown before it, so the cluster's `sg_migration` row went unread and a narrowing under `with_size_cut` was refused - **shipped**, `sge/release-notes/2.6.0.md` §Fixed, and the cost of it is chapters 12 and 13's to tell |
| The server-function subsystem declares its own tables in a YAML file compiled into its binary and applies them in process, with triggers excluded and failfast off, so a destructive difference is skipped rather than fatal and a missing column leaves its feature off instead of failing a startup | **shipped** - `rppd/rppd/src/schema.rs`: `migrate` with `exclude_triggers: true, without_failfast: true`, and `upgrade` logging a failure rather than failing the startup |
| The reason recorded for choosing this over hand-written DDL is the append-only rule itself | **shipped** - `yt-cluster/resilience.md` §Configuration (D4): "a database that predates the columns gets them and nothing is dropped" |
| Built 2026-10-13, in that subsystem's 0.2.14 | **shipped** - `yt-cluster/resilience.md` §Phases, item 1: "Built 2026-10-13 (rppd 0.2.14)". The D4 decision text beside it still reads that the call "exists today and nothing calls", which the code has overtaken |
| The nightly asserts on every node that the five tables exist and that a column only the YAML declares is present | **tested** - `yt-cluster-lite/tests/topology/92_rppd.sh`, check R0: five table names in `information_schema.tables`, and the column `secret_names` on `rppd_function` |
| Re-applying one declaration on every node of a multi-writer cluster lands the same schema on each, for one narrowing across three nodes; the tool connects to no peer | **shipped** for the no-peer half - `sge/README.md` §YT Cluster, which also records node-by-node rolling as planned in the cluster rather than in the tool. The convergence half is **tested** as far as case Y2 of `sge/e2e/run.sh` goes and no further: on the three nodes of that run each node's `sge_history` holds S1, S2 and S3, and the snapshots of the nodes on 5442 and 5443 are md5-identical, comments stripped, to the snapshot of the node on 5441 - five Y2 assertions of run `46928947673`, 2026-12-02. One column narrowed under `with_size_cut`, a node at a time, three nodes: no other node count, no two rolls at once, no ordering across groups, and the wider argument is still chapter 12's |
| While a roll is open, a row that leaves the roll's new column at its constant default is applied on a node that has not got the column yet, so a write on a migrated node that touches none of it commits on every node - where before, the first node to gain a new column failed every write naming it until the roll was done | **design**, and the code exists: the behaviour is specified in `sge/rollout.md`, which is documentation and changes nothing the `sge` command does; the cluster daemon's code for it is written, and written against the released 2.6.0 library - `ytserv/Cargo.toml` line 145 pins `schema_guard` 2.6.0 under the name `sge`; it is in no release; and no public check covers any of it. `yt-cluster-lite/tests/topology/38b_rollout.sh`, the topology test that would cover it, has not run, so **no run id exists for it and none is cited**. The author's decision of 2026-12-02 settles the tag. The gate's other rules, the verdict, the trial node, `min_cluster_size`, the forced roll and the eight YT-E195x messages are not this chapter's: they belong to chapters 12, 13, 14 and 17 |

## Where the argument fails

| Claim | Status |
|---|---|
| A non-versioned apply leaves no proof of what ran: the checksum is unread, and the row is written only when something changed, so its absence is no evidence either way | **derived** - from the two rows on the schema half above |
| Idempotence is asserted in the crate's guide and tested on all three engines, and the two engine sample suites are reached by a workflow | **tested** - `schema_guard/tests/e2e_evolve.rs` on PostgreSQL, SQLite and MySQL (the row above). The sample suites either side of it, `tests/sqlite_samples.rs` with `every_sample_is_deployed_to_sqlite_read_back_and_applied_again_with_nothing_to_do` and `tests/mysql_samples.rs`, which needs `SG_MYSQL_URL` and `--ignored`, are reached by `.github/workflows/e2e.yml`: it builds with `--features slog,sqlite,mysql`, starts a MySQL 8.4 service, sets `SG_MYSQL_URL` from it and runs `mysql_samples` a second time with `--ignored`. `ci.yml`'s matrix still carries neither feature, so `e2e.yml` is where they run. The guide's own claim, `schema_guard/agent.md` §What it is, is no longer the only support for PostgreSQL |
| A reviewed file can be a true statement of intent and a false statement of the database at once | **derived** - every row of the declared-on-create table above, with no run reporting the discrepancy |
| One file is a practice, not a property: the tool reads a whole directory of schema files and the crate's single-file checks on row-access paths are disabled for it | **shipped** - `sge/agent.md` §State on 2026-11-23: "sge reads several schema files, so a `security` path may leave the file and its lsr is `Lsr(false)`, without sg's one-file checks". Two of the sixteen example directories, `schemas` and `sql-and-yaml`, hold two schema files each |
| At most one schema file per version is read, so a directory with two at one version silently loses one, as `sge/docs`'s three files at version 1.0 would | **derived** - the map insert above, applied to the three `S1_0__*.yaml` files in `sge/docs/` |
| `concurrently: true` is legal input, passes validation and fails at the server, because a concurrent index build cannot run inside a transaction block and every entry point opens one | **shipped** - `schema_guard/agent.md` trap 5 |
| The repository's paired merge files have been repaired: each adds one column to the base declaration, which is what the note beside them says | **shipped** observation, re-read 2026-12-02 - `sge/docs/S1_0__schema_alise.yaml` adds `name varchar(60)` and `S1_0__schema_john.yaml` adds `code varchar(3)`, md5 `e0f724159289aea6e5f5ca5ae716fac2` and `317935d6ecd749b16e602287dbdc6759`, against `S1_0__schema.yaml`, md5 `8b94c0dfe6824dba562488b6229220d4`, which has neither; the two `V1_0__*` scripts add one each, and `sge/docs/README.md`'s "a column each" is now accurate. They were byte-identical when this chapter was drafted, at md5 `9d40acb637efb7bc1af6411603fd783b`. The repair is committed in `3e24aa9` and case E2 of `sge/e2e/run.sh` asserts the one-column difference on each of the two, so the observation is now **tested** as well as read: run `46928947673` of 2026-12-02 |
| Two of this chapter's six examples rest on the product's end-to-end job rather than on a test of the library | **tested** - `ex/p2/03-absence/` and `ex/p2/03-history-table/` both cite case E1 of `sge/e2e/run.sh` under `sge/.github/workflows/e2e.yml`, which ran `examples/schemas` and `examples/baseline` among the sixteen in run `46928947673` of 2026-12-02, so both satisfy `ex/README.md`'s definition of **Verified** - running in CI - by its letter and not only by its spirit. `ex/p2/03-twice/` stands on `schema_guard/tests/e2e_evolve.rs` and `tests/plan.rs`, which `cargo test` runs under both of that repository's workflows |
| There is no measurement of any kind behind this chapter | the **measured** tier is empty. Nothing in any source times a catalog read, a no-change pass or a declarative apply, and the articles cannot fill it: their images are editor screenshots, not benchmark output |

## Version caveats these rows rest on

`schema_guard/agent.md` says in its own header that it was checked against the
source for version 2.4.0, while `schema_guard/Cargo.toml` reads 2.6.1 - 2.6.1
being the version pushed as `c1dfb2e` on 2026-12-02, green in both of that
repository's workflows. Every trap cited above was re-read against `src/`
rather than taken from the guide.

Two crates share these numbers, and the chapter now keeps them apart. That
repository builds `schema_guard_tokio`, whose `release-notes/2.6.0.md` opens
"Not published yet" and says nothing about what sge shipped. The library every
claim in this chapter rests on is `schema_guard`, published from `sge`:
**external**, on crates.io at 2.6.0 since 2026-12-02T16:53:17Z, not yanked, and
the newest version of that crate. The chapter no longer prints the tokio note as
a statement about what is released. The sge version behind every behavioural row
here is 2.6.0, the released one; 2.6.1 carries `rollout.md` and a version line
and adds no code, so it moves no row above and no claim about what `sge` does.

`sge/agent.md` carries the same header figure with a later state section dated
2026-11-23. `ytserv/Cargo.toml` pins `schema_guard_tokio` at `^2` and, at line
145, the library `schema_guard` at 2.6.0 under the name `sge`, so the daemon is
built against the released library; the `^1.10` figure in `yt-cluster/rdbm.md` -
itself labelled analysis and dated 2026-09-19 - is stale, and no version is
printed from it.

## Which workflows the rows above mean

Re-read 2026-12-02, after 2.6.0 shipped. `schema_guard` carries two: `ci.yml`,
whose matrix is the default feature set and `--features slog`, with a coverage
job gated at 71% of the lines, every job installing `postgresql` so the
throwaway clusters can start; and `e2e.yml`, which builds with
`--features slog,sqlite,mysql`, starts a MySQL 8.4 service, sets `SG_MYSQL_URL`
and runs daily as well as on every push and pull request. Both are committed, so
**tested** in a row above means run by one of them unless the row says
otherwise. `sge` carries two as well. `coverage.yml` runs `cargo test` - the
unit and integration tests, each starting a PostgreSQL of its own - and nothing
else. `e2e.yml`, committed with `e2e/run.sh` in `3e24aa9` and tagged `v2.6.0`,
triggers on every push except `dependabot/**`, on every pull request, on
`workflow_dispatch` and on a daily cron at 07:50 UTC; in one step it runs
`cargo test --no-fail-fast`, builds the binaries with `--features
sqlite,mysql`, runs `e2e/run.sh` and reports line coverage, with a second step
failing under 85%. Its run `46928947673` of 2026-12-02 completed success in
5m50s, its log ending `== e2e: 51 passed, 0 failed`, with line coverage in that
run at 94.30% - 8502 lines, 485 missed - against the gate of 85%. The
seven cases are E1 the sixteen example directories, E2 the documented merge, Y1
and Y2 the three-node roll, D1 `sge diff`, and S1 and M1 the SQLite and MySQL
binaries; every row above that cites one cites that run.

The release itself, kept here so that no row above is read as carrying it. The
push that tagged `v2.6.0` ran six workflows and all six succeeded: `Publish sge`
`46928949685`, `e2e` `46928947673`, `audit&geiger` `46928947615`, `trivy`
`46928947405`, `coverage` `46928947331` and `sbom` `46928947307`. The publish
succeeded on its third attempt: the crate reached crates.io at
2026-12-02T16:53:17Z and the `dbinvent/sge` image at 20:09:06Z, about three and
a quarter hours later, so the release is two events and not one. The three
attempts and the final success are verified; the cause given for the two
failures - an expired Docker Hub login on the build host - is the author's word
in `cap/sge261.md` and is **asserted**. No row in this chapter leans on the
release being atomic, and the account of it belongs to chapter 17.

## Open, and queued for the author

- What re-applying an earlier schema version with `--target` does once a later
  one has been applied, and whether the derived limit in the prose - that it
  reverses nothing - is right.
- Whether the author stands by the rollback position, and whether
  backup-deploy-restore is practice or a command the tool should grow.
- Whether the D4 decision text in `yt-cluster/resilience.md` should be corrected
  to match its own phase note and the shipped `rppd/rppd/src/schema.rs`.
- Whether the three collisions that pass unremarked, and the same-name refusal
  itself, are worth a case each in `sge/e2e/run.sh` beside E2. That is the one
  move that would take `ex/p2/03-merge-clash/` from Simulated to Verified.
- Whether the one line of the rollout part this chapter now carries - a write
  that leaves a new column alone committing on every node - should stay here or
  be left wholly to chapters 12 and 13. It is here because it is this chapter's
  own absence-means-unchanged rule said of a row rather than of a file, and it
  is tagged **design** with the code's existence in the sentence, per the
  author's decision of 2026-12-02.
- Whether a snapshot taken where the history table is absent rather than empty
  is worth a case in `sge/e2e/run.sh`. One directory would turn the derived
  no-mark step above into an assertion.

Answered since these rows were written, 2026-12-02. First, whether a second
apply of a schema file to PostgreSQL emits nothing. It does, and
`schema_guard/tests/e2e_evolve.rs` asserts it under both of that repository's
workflows. The rows in "What a run can change" and "Where the argument fails"
carry the evidence, and the prose in both editions no longer prints it as a gap.
Second, whether `sge`'s `e2e/run.sh` and `.github/workflows/e2e.yml` are to be
committed. They are: `3e24aa9` of 2026-12-02 on `origin/main`, tagged `v2.6.0`,
and run `46928947673` of that day passed all 51 assertions. Case E1 therefore
carries the class of two of this chapter's examples in CI, and case E2 is the
one run of a merged file anywhere. Third, whether the repair of `sge/docs`'s
paired merge files is committed. It is, in the same commit, and E2 asserts the
one-column difference on each, so chapter 06's merge section has an artefact
that a job reads.
