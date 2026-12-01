---
published: false
---

# 2.04 Non-versioned schema control - status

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
| After the second target of that example `test_ref_table` carries three columns - `id` and `test` untouched from the first file, `extra` added - while `test_table`, declared again, produces nothing | **tested** - `sge/examples/schemas/test2_result.yaml`, the committed snapshot the harness compares after each target, with `test2_result.sql` from `pg_dump` beside it |

## What a run can change

| Claim | Status |
|---|---|
| The vocabulary of an apply is a type with eleven fields - `create`, `columns`, `altered`, `indexes`, `grants`, `triggers`, `foreign_keys`, `primary_key`, `owner`, `comment`, `rows` - and there is no twelfth and no field for a drop | **shipped** - `schema_guard/src/changes.rs`, the `Changes` struct in full |
| A table that changes nothing hands back no changes rather than an empty set | **tested** - `schema_guard/tests/plan.rs`, `each_table_comes_with_its_changes`, against the throwaway cluster `tests/common/mod.rs` builds with `initdb`; in the CI matrix, which installs PostgreSQL (`.github/workflows/ci.yml`). Where no server binary exists the test says so and passes |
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
| That is the whole of it: two columns of different names and incompatible intent pass, as do a merge that drops one author's line and a merge that keeps the wrong side | **derived** - nothing else in either repository reads a merged file, and no test in either exercises one |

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
| No example or test in either repository ships a version-less `S` file, and the library path has no file name at all | **derived** - the absence across `sge/examples/`, `sge/src`'s own tests and `sge/docs/`; the library's entry points take a path or a string, never a versioned name |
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
| The baseline example's committed snapshot is that renamed table with its seventeen columns, in a schema of its own | **tested** - `sge/examples/baseline/test.cfg` sets `table=sql_history` and `schema=sge`; `test_result.yaml` holds `sge.sql_history` with seventeen columns. The same example also checks the version and runs an `A` script |

## Inside the product

| Claim | Status |
|---|---|
| The crate is a linked dependency of the cluster daemon, which is why the node schema gate can read a node's columns and primary key at all | **shipped** - `ytserv/Cargo.toml` depends on `schema_guard_tokio` and on `schema_guard` as a library. The gate itself is chapter 14's |
| The cluster's migration options are a configuration row the tool reads with its cluster flag on | **shipped** - `sge/README.md` §YT Cluster: `yt_cluster = true` reads the `C sg_migration` row of the config table |
| The server-function subsystem declares its own tables in a YAML file compiled into its binary and applies them in process, with triggers excluded and failfast off, so a destructive difference is skipped rather than fatal and a missing column leaves its feature off instead of failing a startup | **shipped** - `rppd/rppd/src/schema.rs`: `migrate` with `exclude_triggers: true, without_failfast: true`, and `upgrade` logging a failure rather than failing the startup |
| The reason recorded for choosing this over hand-written DDL is the append-only rule itself | **shipped** - `yt-cluster/resilience.md` §Configuration (D4): "a database that predates the columns gets them and nothing is dropped" |
| Built 2026-10-13, in that subsystem's 0.2.14 | **shipped** - `yt-cluster/resilience.md` §Phases, item 1: "Built 2026-10-13 (rppd 0.2.14)". The D4 decision text beside it still reads that the call "exists today and nothing calls", which the code has overtaken |
| The nightly asserts on every node that the five tables exist and that a column only the YAML declares is present | **tested** - `yt-cluster-tests/topology/92_rppd.sh`, check R0: five table names in `information_schema.tables`, and the column `secret_names` on `rppd_function` |
| Re-applying one declaration on every node of a multi-writer cluster is not claimed to land the same schema on each; the tool connects to no peer | **shipped** for the no-peer half - `sge/README.md` §YT Cluster, which also records node-by-node rolling as planned in the cluster rather than in the tool. The convergence question is unanswered in every source read and belongs to chapter 12 |

## Where the argument fails

| Claim | Status |
|---|---|
| A non-versioned apply leaves no proof of what ran: the checksum is unread, and the row is written only when something changed, so its absence is no evidence either way | **derived** - from the two rows on the schema half above |
| Idempotence on PostgreSQL is asserted and unproven, while the apply-again-expect-nothing assertion exists on two other engines and sits outside the CI matrix | **tested** on SQLite and MySQL - `schema_guard/tests/sqlite_samples.rs`, `every_sample_is_deployed_to_sqlite_read_back_and_applied_again_with_nothing_to_do`, and `tests/mysql_samples.rs`, which needs `SG_MYSQL_URL` and `--ignored`; neither feature appears in `.github/workflows/ci.yml`'s matrix. **asserted** on PostgreSQL - `schema_guard/agent.md` §What it is, with no test and no example asserting an empty second run |
| A reviewed file can be a true statement of intent and a false statement of the database at once | **derived** - every row of the declared-on-create table above, with no run reporting the discrepancy |
| One file is a practice, not a property: the tool reads a whole directory of schema files and the crate's single-file checks on row-access paths are disabled for it | **shipped** - `sge/agent.md` §State on 2026-11-23: "sge reads several schema files, so a `security` path may leave the file and its lsr is `Lsr(false)`, without sg's one-file checks". Two of the sixteen example directories, `schemas` and `sql-and-yaml`, hold two schema files each |
| At most one schema file per version is read, so a directory with two at one version silently loses one, as `sge/docs`'s three files at version 1.0 would | **derived** - the map insert above, applied to the three `S1_0__*.yaml` files in `sge/docs/` |
| `concurrently: true` is legal input, passes validation and fails at the server, because a concurrent index build cannot run inside a transaction block and every entry point opens one | **shipped** - `schema_guard/agent.md` trap 5 |
| The repository's paired merge files are byte-identical and both already carry both columns, while the note beside them describes a column each | **shipped** observation - `sge/docs/S1_0__schema_alise.yaml` and `S1_0__schema_john.yaml`, md5 `9d40acb637efb7bc1af6411603fd783b` each, both holding `name` and `code`, against `sge/docs/README.md`'s "a column each". `S1_0__schema.yaml` beside them has neither column, and the two `V1_0__*` scripts add one each |
| There is no measurement of any kind behind this chapter | the **measured** tier is empty. Nothing in any source times a catalog read, a no-change pass or a declarative apply, and the articles cannot fill it: their images are editor screenshots, not benchmark output |

## Version caveats these rows rest on

`schema_guard/agent.md` says in its own header that it was checked against the
source for version 2.4.0, while `schema_guard/Cargo.toml` reads 2.6.0 and
`schema_guard/release-notes/2.6.0.md` opens with "Not published yet". Every trap
cited above was re-read against `src/` rather than taken from the guide.
`sge/agent.md` carries the same header figure with a later state section dated
2026-11-23, and `sge/version.md` line 1 and `sge/Cargo.toml` both read 2.6.0.
`ytserv/Cargo.toml` pins `schema_guard_tokio` at `^2` and `schema_guard` at
2.5.1, so the `^1.10` figure in `yt-cluster/rdbm.md` - itself labelled analysis
and dated 2026-09-19 - is stale, and no version is printed from it.

## Open, and queued for the author

- Whether a second apply of a schema file to PostgreSQL emits nothing. Asserted
  in the crate's guide and checked only on SQLite and MySQL, both outside the
  matrix.
- What re-applying an earlier schema version with `--target` does once a later
  one has been applied, and whether the derived limit in the prose - that it
  reverses nothing - is right.
- Whether the author stands by the rollback position, and whether
  backup-deploy-restore is practice or a command the tool should grow.
- Whether `sge/docs`'s paired merge files are to be repaired to the pre-merge
  state the articles' figures show, or their README corrected. Chapter 06 has no
  artefact for its merge section until one of the two happens.
- Whether the D4 decision text in `yt-cluster/resilience.md` should be corrected
  to match its own phase note and the shipped `rppd/rppd/src/schema.rs`.
