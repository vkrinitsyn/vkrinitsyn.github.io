---
published: false
---

# 2.02 Versioned, immutable, repeatable - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources are short-named below. `dbm_files.rs`, `dbm_log.rs`, `lib.rs`,
`dbm_etl.rs`, `dbm_cfg.rs`, `hl_table.yaml` and `i18n/en_clc.yaml` are under
`sge/src/`; `en.h2m` is `sge/man/en.h2m`; `README.md` and `version.md` are
`sge/`'s, and `version.md` line 1 opens at 2.6.0, which the tag `v2.6.0`
released on 2026-12-02 - the day the crate `schema_guard` 2.6.0 went to
crates.io, where it is the newest version. That last fact is **external** and
not the repository's own. The rollout documentation that follows 2.6.0 adds no
code to sge, so no row here moves on its account. Example directories are
`sge/examples/<name>/` and the integration tests `sge/tests/`. **In CI** means
run by `cargo test` under `sge/.github/workflows/coverage.yml` and again under
`e2e.yml`, on every push and pull request - the unit tests and the integration
tests, each of the latter starting a PostgreSQL of its own.
**In CI, end to end** means an example directory's own `test.sh`, deployed to a
fresh PostgreSQL 14 by `sge/e2e/run.sh` under `sge/.github/workflows/e2e.yml`,
on every push and on a daily cron: sge's `e2e` workflow, run `46928947673` of
2026-12-02, 51 assertions and none failed. **By hand** means the same `test.sh`
against a container on a developer's own machine, which is how a directory is
run outside CI. `article 02`, `03`, `05`, `06` are `cap/p4old/0N-*.md`; under
R2 they support **asserted** and **design** only, never a measurement.

Material the chapter hands forward rather than carrying: the declarative half
of an `S` file to 2.03 and the generator's refusals, the "final mix" among
them, to 2.04; hybrid-directory practice to 2.05; templates and custom SQL to
2.06; `D` files and the ETL rules to 2.07; script provenance and `script_tag`
to 2.09; the dry run to 2.10; the undo argument of articles 03 and 06 to 2.01;
the SQLite and MySQL contract over the same table to 2.16; and what a roll
drives through its `yt:` rows to 2.13 and 2.14. Those claims have no rows here
because the chapter does not make them - the one exception is the force row,
which the chapter names and which has a row of its own below.

| Claim | Status |
|---|---|
| The grammar `<type><version>__<name>.<ext>`: first byte picks the type, the extension confirms it, `__` ends the version, `_` inside it is a dot, and the version is filled out to a semver | **tested** - `dbm_files.rs` `parse_type` and `semver_parse`, by `flyway_file_names_parse` and `a_directory_is_read_by_each_scripts_letter`, in CI; stated in `en.h2m` section 1 |
| Flyway's names are read as Flyway writes them, its unversioned `R__name.sql` at version `0.0.0` | **tested** - `flyway_file_names_parse`; claimed in `README.md` key features |
| The extension is matched case-insensitively, so `V1__orders.SQL` is read as a versioned script at 1 | **derived** - `FileFilter::parse_type` lower-cases the whole name before testing the suffix; no test feeds the scan an uppercase extension, and the after scripts' own `.sql` guard in `load_dir` is not lower-cased at all |
| Nothing inside a file decides its type, version or place in the order | **derived** - `load_dir` reads names only; no source states it as a property |
| The scan is recursive by default; `--source_recur=no` stops at the top level | **tested** - `a_target_and_no_recursion_narrow_what_is_loaded`; `en_clc.yaml` default `true` |
| An `S` file must end in exactly `.yaml`, so one written `.yml` or `.sql` is passed over in silence | **derived** - `FileFilters::new` gives the schema phase `.yaml` and `parse_type` returns `None` otherwise; no test covers `.yml` |
| A name with a type letter and the matching extension but no `__` aborts the run, `SGE-E203`, before any statement | **tested** - `a_script_without_a_version_fails_the_load` |
| A file whose first byte is not a type letter is passed over without a word | **tested** - the same test, with `about.txt` and `README.md` |
| The after scripts are found by a lower-cased key and then checked against a case-sensitive suffix, so `After_Each.SQL` is passed over and `After_Each.sql` is loaded and never run | **derived** - `load_dir`'s `ends_with(".sql")` guard and `after()`'s `ends_with(cfg.get(key))`. The map entry is asserted by `a_directory_is_read_by_each_scripts_letter`; that it then does not run is not |
| An existing tree whose files begin `P`, `V` or `R`, or `S` with `.yaml`, is claimed whole on the first run, so new work goes in a second folder | **asserted** - article 06, the author's adoption advice; the mechanism under it is **tested** as above |
| The author's four-file set is the only worked example of a patch-level version anywhere | **asserted** - article 02. The absence is **derived**: no directory under `sge/examples/` and no scenario under `sge/tests/` uses a three-part version |
| The four-file set's bodies are not printed because its index statement is incomplete SQL | **derived** - article 02 prints `CREATE INDEX iemails ON emails;` with no column list |
| The per-type contract: `P` once before the schema file of its version, `S` every run with the catalog compared and the difference applied, `V` once, `R` again whenever its bytes change, `D` with the `S` file of its version, after every run and unable to fail the migration | **shipped** - `en_clc.yaml`'s migrate help, one line per type; `en.h2m` section 1 |
| An `S` row is written only when something changed, or when the deploy failed | **shipped** - `lib.rs` `deploy_all_schemas`, the `do_persist` condition |
| The five-type contract, with `P` and `V` as the not-mutable kind and `S`, `R` and after as the mutable kind, predates this implementation | **design** - article 02's own table with its mutability column, stated before the code the chapter reads |
| The code writes six type codes; `D` gets a row of its own and is loaded inside the `S` step | **shipped** - `dbm_etl.rs` `instance('D', ..)`, called from `etl.deploy_all` inside `deploy_all_schemas`; `en_clc.yaml` says data is deployed there |
| The `source_type` column's description advertises an `A: After-Migrate` row that nothing writes | **derived** - `hl_table.yaml` against every `instance()` call site; `baseline/README.md` repeats the `A` naming |
| The outer loop is the sorted union of every version found, in semver order and not directory order | **shipped** - `all_versions()` returns a `BTreeSet`; `lib.rs` `migrate_all_versions` |
| Within a version: `P`, `S`, `V`, `R`, `after_each`; `after.sql` last of all, after the history transaction committed | **shipped** - `lib.rs`, with the `after` call placed after `t.commit()`; `en_clc.yaml` prints `(P)->(S)->(V)->(R)->(after)` |
| That order is intended rather than merely observed | **design** - article 02 states it as a numbered design, in a table, before the code |
| `sge/examples/sql-and-yaml/` proves the order by dependency: the `P` file's function and extension, the `S` file's table, the `V` file's alter using both, the `R` file's update of a row the `V` file inserted | **tested** - the directory's four files at version 1.0, deployed in CI end to end by E1 of run `46928947673` and the schema they leave diffed against `test_result.yaml` and `test_result.sql`. What that run compares is the schema, not the history |
| `S` before `V` inside one version is checked against a live PostgreSQL | **tested** - `tests/integration-test1.rs` over `tests/test_scen`, where `case2`'s `V1_2__sample_ddl.sql` inserts into a table `S1_2__schema.yaml` declares; in CI |
| `--target` is applied while the directory is read, per phase, with `--pre_deploy`, `--schema_deploy`, `--version_deploy` and `--rr_deploy` each defaulting to `--target`, itself `*` | **tested** - `a_target_and_no_recursion_narrow_what_is_loaded`; `FileFilter::new`, and only command-line or config values reach the map (`main.rs` `given`, `dbm_cfg.rs` `get_def`); `en.h2m` section 4. Also end to end: `examples/versions/` is deployed at `--target=1` and then at `--target=2` with both schemas diffed, E1 of run `46928947673` |
| A repeatable with no version is `0.0.0` and so below every target | **tested** - `flyway_file_names_parse` |
| `after_each` runs at the end of every version, and a second time inside a version where a `P` file ran | **derived** - the two call sites in `lib.rs` (`migrate_all_versions` and `deploy_pre_files`); covered by no test |
| A script's identity is the base64 encoding of its MD5 digest, in `sge_history.checksum` | **tested** - `a_script_checksum_is_the_base64_md5_of_its_bytes`, pinned to Python's `hashlib` so the hashing crate can change |
| The decision table's `P` and `V` column: unchanged is skipped, changed fails with the check on and is skipped with it off | **tested** - `a_changed_version_script_is_refused_only_with_checksum_on` |
| The decision table's `R` column, and the cleared-checksum row for every type | The changed-file cell of the `R` column is **tested** - `examples/sp/` changes an `R` file's bytes between two migrations with `--checksum` at its default and the second body takes effect, E1 of run `46928947673`. The rest of the column, and the cleared-checksum row for every type, stay **derived** - the branch in `dbm_log.rs` `deploy`, where only `V` and `P` reach the refusal and an empty recorded value differs from any computed one. No test clears a checksum, and nothing deploys an `R` under `--checksum=no` |
| `--checksum` defaults to on | **shipped** - `en_clc.yaml` `default_value: "true"` |
| Clearing the recorded checksum is the only lever an operator has, and it is the author's own rollback-like move | **asserted** - article 03 |
| A failed row is not in the already-deployed set, so a failed script is retried and a successful one is not | **shipped** - `dbm_log.rs` `load_all`, which selects on `ok` |
| MD5 here is an identity check and not a tamper seal | **derived** - a property of the construction, stated by no source |
| In-database code gives greater throughput, continuously enforced consistency, and independence from the backend's release cycle | **asserted** - article 03. No source in this material measures any of the three; the article's illustrations are diagrams, so R3 forbids a figure |
| Procedure code has to be versioned against each particular database, which is what the `R` type is for | **asserted** - article 03 |
| `CREATE OR REPLACE FUNCTION`, applied again when the text changes, is the answer | **shipped** - `examples/sp/sp_first.sql` and `sp_second.sql` are written that way; article 03 states it as the rule |
| An `R` runs when the history holds no successful row for its type and version, or when that row's checksum differs | **shipped** - `dbm_log.rs` `deploy`; `en_clc.yaml`'s `R` line |
| Its row is updated in place with `times = times + 1` rather than appended | **shipped** - `dbm_log.rs` `persist_into`; `times` defaults to 1 in `hl_table.yaml` |
| The repeatable round trip: a file written, migrated, overwritten, migrated again, and the function's answer diffed per pass | **tested** - `examples/sp/`, deployed in CI end to end by E1 of run `46928947673`, each pass diffed against its own golden file. The one history row behind the two passes is printed by the directory's after script and diffed against nothing |
| Only the after scripts run every time, unconditionally, and they are recorded nowhere | **shipped** - `after()` calls `deploy` with `persist` false, so `persist_into` is never reached; `en_clc.yaml` and `en.h2m` section 1 say so in words |
| There are two kinds of `R`, versioned and mutable, and they are different contracts | **asserted** - article 03 |
| A versioned `R` runs after its own version's `S` and `V`, so it may use what that version introduced | **tested** - `examples/etl/R1__view_ddl.sql` selects columns `S1_0__schema.yaml` declares at the same version, so the directory's deploy fails unless the order holds; E1 of run `46928947673` deploys it |
| The rule for choosing: if the function starts using fields that appear in 1.1, copy the file under a new name | **asserted** - article 03 |
| The author's two obligations - SQL safe to run again, and version and ticket comments in the body | **asserted** - article 03; the comment habit appears in `examples/sp/sp_first.sql` as a convention |
| Nothing enforces either: no mention of idempotence in the source, README, man page or docs, no lint, no check, no example of an unsafe repeatable failing | **derived** - a grep over `sge/src`, `sge/README.md`, `sge/man` and `sge/docs` returns nothing |
| The `S` path never consults the checksum: it parses, compares, applies and then persists its row directly | **shipped** - `lib.rs` `deploy_all_schemas`, whose `instance('S', ..).persist(..)` bypasses `deploy`'s gate; `README.md` section *Schema files*; `en.h2m` section 13 |
| So an `S` row records the last time the file changed the database, not the last time it was read | **derived** - the consequence of `do_persist` |
| With no checksum gate on `S`, a declaration edited without a new version number cannot be put back by clearing a recorded value | **asserted** - article 03's marginal note; consistent with the code above |
| The history table's seventeen columns, as the chapter lists them | **shipped** - `hl_table.yaml`. **tested** read back out of a live database - `tests/test_scen/case*/test.result.yaml` in CI, and `examples/versions/test1_result.yaml` and `examples/baseline/test_result.yaml` in CI end to end, E1 of run `46928947673` |
| The key is `target`, `source_type`, `version` - by `source` for `D` rows - updated in place if found and inserted if not | **shipped** - `dbm_log.rs` `persist_into` |
| The already-deployed set is keyed `source_type || version`, from the rows where `target` matches, `ok` is true, and `msg` does not begin `yt:` | **shipped** - `dbm_log.rs` `load_all` |
| An operator's row reading `yt:roll force` is how a roll refused as backward-incompatible is driven on anyway | **design** - the schema rollout's YT Cluster part. The code for it is written against sge 2.6.0 and is not in a release; no public check covers it, and there is no run id to cite. What a forced roll then does to the nodes is 2.13's and 2.14's |
| `--db_target` is a database name, or empty, or environment plus host plus database for orchestration; `--db_catalog` names a set of schemas, a module or a microservice | **shipped** - `en_clc.yaml` help and `dbm_log.rs`'s own field comment, quoted as the project words it |
| Unset, `target` is empty, or the connected `host/db_name` when an external log database is in use | **shipped** - `dbm_cfg.rs` `target()` |
| Nothing verifies either label against the database connected to | **derived** - no check exists in any path that reads or writes them |
| `examples/tag/` is the one worked instance of both labels, with the deployment read-out diffed against a golden file | **tested** - `tag/test.cfg` and `tag/test_result.txt`, the `info` read-out diffed in CI end to end by E1 of run `46928947673` |
| The lookup holds no version watermark, so a script inserted into the middle of an already-deployed list is found absent and runs | **derived** from `persist_into` and `load_all`; the user-facing promise is **asserted** - article 06 |
| The article's framing of that as a default that is on names no setting the tool has: the behaviour is unconditional | **derived** - no such option in `en_clc.yaml`, the man page or the source |
| `scheduled_on` is declared and written by nothing | **derived** - a grep finds it in `hl_table.yaml` and in table snapshots only |
| `--schema` and `--table` move the history inside the database; `--logdb_name` moves it out, as a copy by default or as the only copy with `--logdb=primary`, which creates no log table in the target | **shipped** - `en_clc.yaml`, `en.h2m` section 9, `lib.rs` `migrate_db` |
| Any `--logdb_*` left unset inherits its `--db_*` value | **shipped** - `en_clc.yaml` and `en.h2m` section 9 |
| The copy's transaction commits only if the main one did | **shipped** - `lib.rs` `migrate_db`, which commits or rolls back the copy on the main result |
| The history belongs beside the schema, with an external store justified by a one-tool estate or a read-only reporting copy, and sound only where the scripts are declarative YAML plus repeatable SQL | **asserted** - article 05. The condition is the author's; nothing in the code enforces it |
| The `rdbm` to `sge` rename changed the default history table name, so an old database looks unmigrated until `--table=rdbm_history` | **shipped** - `README.md` section *Upgrading from rdbm* |
| `examples/logdb/` exports the two histories row by row - type, version, source, `ok`, checksum, `times` - for a reader to compare | **shipped** - `logdb/test.sh` and `export.sql`, which print both and compare neither. E1 of run `46928947673` deploys the directory, so the migration and both exports are **tested** and their agreement is not. The copy case itself is **tested** - `tests/integration-test3.rs`, in CI |
| The history table is deployed by the same declarative mechanism it records, and `prepare` deploys it alone | **shipped** - `lib.rs` `baseline_deploy` over `STATEMENT_LOG_TBL`, parsed from `hl_table.yaml`; `en_clc.yaml`'s `prepare`; `en.h2m` section 3. **tested** - `examples/baseline/` runs `prepare` and nothing else, and its golden snapshot and `pg_dump` hold the history table alone; E1 of run `46928947673` |
| The baseline row: `source_type` `S`, `source` and `version` both `baseline`, no checksum | **shipped** - `instance('S', BASELINE, ..)`, whose checksum is empty for that file name |
| Every run selects that row `for update` before reading the history, so two migrations against one target serialise on it | **shipped** - `dbm_log.rs` `load_all`; `examples/baseline/` is the worked `prepare` |
| A dry run skips the lock and tolerates the row's absence | **shipped** - `load_all`'s dry-run branch, and `is_dry_run`'s own comment |
| The lock is taken per `target`, so two runs under different labels against one table do not serialise | **derived** - the lock statement's `target = $1` |
| A select matching no row takes no lock while still succeeding, so the serialisation rests on the baseline row being present | **derived** - `load_all` treats any successful query as the lock taken |
| A `P` or `V` runs in a separate `psql` process and its own transaction, while the history rows commit in one transaction at the end of the run | **shipped** - `dbm_log.rs` `deploy`'s `Command::new("psql")` and `lib.rs` `migrate_db`'s single `t.commit()` |
| So a crash between the two leaves a change applied and unrecorded | **derived** - no source states the window; the two transactions are what imply it |
| `psql` in single-transaction mode makes each file all or nothing, and a failed script re-runs from the top and may stop earlier than last time, which is the reason for `IF NOT EXISTS` | **asserted** - article 02 |
| Only a `V` consults a setting - `--version_transaction`, documented as `single` or `statement`, or the file's own first `--single-transaction=` comment line read down to the first line of SQL - while `P` and `R` always get the flag | **tested** - `v_test` and `the_single_transaction_comment_is_read_from_the_head_of_a_script`, in CI; `en_clc.yaml` documents the two values. Article 02's `--version_transaction=no` is stale and is not printed |
| Under a cluster each history row commits as it is written and the lock is retaken | **shipped** - `persist_into`'s `commit_each`, behind `dbm_yt::enabled` |
| Two files of one type at one version collide: the second read replaces the first, and directory order decides which | **derived** - `BTreeMap::insert` in `load_dir` replaces the value and keeps the first key. No source states a policy |
| A version compares by its number however it is written, and is stored as it was written | **tested** - `a_version_compares_by_its_number` in `dbm_files.rs`, which asserts the equality, the ordering and that serialising a `FileVersion` gives back its own spelling; in CI |
| The version recorded is the first spelling of that semver the scan met, taking schema files before the rest, so a rename changes a history key and the script runs again | **derived** - `all_versions()`'s `BTreeSet` keeps the first equal element, and `instance()` records `ver.s`. `examples/etl/` is laid out that way. Which spelling the set keeps, and what a rename then does to the key, is stated by no source, covered by no test and printed by no example |
| Every example directory is deployed to a fresh PostgreSQL 14 on every push and on a daily cron | **tested** - `e2e.yml` calls `e2e/run.sh`, whose step E1 runs each `examples/*/test.sh` against a container of its own; sge's `e2e` workflow, run `46928947673` of 2026-12-02, 51 assertions and none failed. `coverage.yml` runs `cargo test` and nothing else, and `e2e.yml` runs it too |
| Nothing refuses a version added below one already applied, and nothing compares version numbers across environments | **derived** - the absence of any watermark in `load_all` and `persist_into` |

## What is not settled evidence

Of the 80 rows above, 28 are **shipped** and 22 **tested**; 35 carry a tag that
`cap/VERIFY.md` collects - 3 **design**, 12 **asserted**, 22 **derived**, a few
rows carrying two. No row is **not built**: nothing in this chapter's subject is
recorded anywhere as considered and deferred, and an absence of a check is not
the same tag as an absence of a feature.

The twelve positions are the author's, all four articles together, and they
divide into two kinds. Eight are statements of intent that the code then
implements - the five-type contract, the execution order, the two kinds of
repeatable script, the external log database and its condition - and settling
those means confirming the intent was stated correctly, not asking whether the
code exists. Four are obligations placed on a script's author with no mechanism
behind them: idempotence, the version-and-ticket comment, backward
compatibility in a mutable repeatable, and the adoption rule about a second
folder.

The twenty-two inferences are the ones to read hardest, because three of them
describe behaviour no source mentions in any form: which spelling the sorted set
keeps and what a rename then does to a history key; the lock that is not taken
when the baseline row is absent; and the after script that is loaded by a
lower-cased key and then not run by a case-sensitive one. One more is a
statement about the repository rather than about the tool - the uppercase
extension nothing tests - and it is settled by looking, not by asking the
author.
