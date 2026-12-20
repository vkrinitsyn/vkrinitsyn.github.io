---
published: false
---

# 4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public (`yt-cluster-lite` at `90679c2`, local HEAD):
`README.md`, `agent.md`, `yt-core/README.md` in full; `yt-sqlite/README.md`
Tables and names, Limits; `yt-core/Cargo.toml` `[features]`, `[[bin]]`,
`turso` pin; `yt-core/src/db.rs`, `mysql.rs`, `main_mysql.rs`,
`mysql_test.rs` in full; `lite.rs` 1-60, 96-240, 286-900; `migrate.rs` 1-80,
140-350; `pg.rs` 1-60 and grep (`ctid`, `one_database`); `service.rs`
90-140 and grep; `lib.rs` (feature gates); `turso.rs` tests at 119-145,
310-340, 471-540; `locales/en.yml` (grep). CI logs (`gh run view -R
DBinvent/yt-cluster-lite --log`): `coverage` `47476676017`, `e2e`
`47476676050`, `sqlite` `47476675969`, all 2026-12-05 on `90679c2`; `mysql`
occurs in none of the three logs. crates.io API (2026-12-04): `yt-core`
max 1.21.0, created 2026-11-14, features `default`, `lite`, `service`,
`tls`, `turso` - no `mysql`. `schema_guard` (public, GitHub):
`agent.md` 1-200. `yt-cluster-lite/tests`: `hier/run_all.sh` (sequence 10 to
80); `nightly/logs/20261204-175924/build.log` and
`20261204-133615/build.log` (grep: deb of 8 binaries, `yt-lite` and no
`yt-lite-mysql`); no lite or mysql test in any of the four nightly runs'
logs (grep). Internal, mechanism only: an internal note,
8, 16; an internal note item 15 and the idea "MySQL under a regular
node". External: MySQL 8.0 Reference Manual pages `create-trigger.html`,
`trigger-syntax.html`, `implicit-commit.html`,
`innodb-auto-increment-handling.html`, `user-variables.html`,
`identifier-length.html`, `replace.html`; SQLite `lang_createtrigger.html`,
`lang_attach.html` (all read 2026-12-04).

## The engine boundary and the forms

| Claim | Status |
|---|---|
| On a regular node the extension's transaction callback asks `ytserv` to prepare, commit or roll back; the cluster can refuse | **shipped** - `ytpgc/src/yt_cluster.c` callbacks (cited in ch. 13); Part 1 ch. 11, 14 |
| On every lite form the local commit is the commit; nothing above takes part | **shipped** - `yt-core/README.md` §yt-lite "Commits"; `pg.rs` header; `lite.rs` header |
| A PostgreSQL database can be a member or a leaf; MySQL, SQLite, Turso only a leaf | **derived** - from the above and `TODO.md` idea (no MySQL member built) |
| `Db` trait of five calls: `waiting`, `cursor`, `collect`, `apply`, `passed` | **shipped** - `yt-core/src/db.rs` |
| Forms and their stores; in-memory store with no database | **shipped** - `yt-core/README.md` head, §The link; `README.md` §Modules |
| `lite.rs` `Dialect` has `Sqlite` and `Mysql`; adapter runs statement, batch, rows, names its dialect | **shipped** - `lite.rs` `Dialect`, `Conn` |
| MySQL differences: backticks, `JSON_OBJECT`, `START TRANSACTION`, `information_schema.COLUMNS` | **shipped** - `lite.rs` `ident`, `setup`, `apply_in`, `columns` |
| MySQL form behind feature `mysql`, on `sqlx` (pure Rust) | **shipped** (repository source) - `yt-core/Cargo.toml` `[features]`; `mysql.rs` header |
| MySQL form in no release: crate 1.21.0 has no `mysql` feature; deb carries `yt-lite`, not `yt-lite-mysql` | **shipped** fact of the release state - crates.io API 2026-12-04; `nightly/logs/20261204-175924/build.log` "deb-sbom: ... 8 binaries" |
| `yt-lite-mysql` options `--uuid`, `--upper`, `--cluster-db`, `--root`, `--key-dir`, `--migrate`, `--sync`; `--once` | **shipped** - `main_mysql.rs` header, `run` |

## Capture

| Claim | Status |
|---|---|
| MySQL trigger: one statement, `FROM DUAL WHERE @yt_apply IS NULL` | **shipped** - `lite.rs` `setup` |
| A one-statement MySQL trigger body needs no `BEGIN ... END` | **asserted** (MySQL's docs) - "Trigger Syntax and Examples" |
| Apply sets `@yt_apply`, clears it on every way out (after a `ROLLBACK` first) | **shipped** - `lite.rs` `apply_batch` |
| "User-defined variables are session specific" | **asserted** (MySQL's docs) - "User-Defined Variables" |
| An application session that sets `@yt_apply` writes nothing to the outbox | **derived** - trigger condition |
| `REPLACE` fires delete triggers on MySQL: goes up as delete + insert | **derived** - MySQL manual `CREATE TRIGGER` (INSERT and DELETE event bullets) + triggers |
| `INSERT ... ON DUPLICATE KEY UPDATE` fires insert or update triggers | **derived** - MySQL manual `CREATE TRIGGER` |
| Cascaded FK actions and `TRUNCATE TABLE` fire no triggers: not captured on MySQL | **derived** - MySQL manual `CREATE TRIGGER` notes |
| No MySQL test exercises these three | **derived** - `mysql_test.rs` read in full |

## Types

| Claim | Status |
|---|---|
| Value goes up with its column's PostgreSQL type id; non-reading value refuses batch `YT-E081` | **shipped** - `yt-core/README.md` Turso "Types", "Down"; `lite.rs` `entity`, `value`; **tested** (Turso) - `values_and_tables_postgresql_takes_are_taken_here`, `coverage` `47476676017` |
| `kind` takes MySQL names: `tinyint(1)` 16, `tinyint` 21, `mediumint` 23, `datetime` 1114, text words 25, blob words/`varbinary`/`binary` 17, `year` 21, unsigned as signed, inner precision removed | **shipped** - `lite.rs` `kind`; unit test `mysqls_types_give_the_values_and_type_ids_postgresql_has` exists, in no run read (feature `mysql` not built in CI) |
| `yt_columns` type wins over the declaration | **shipped** - `lite.rs` `columns` (`pg` field) |
| `timestamptz` = `datetime(6)` in UTC; up gets `+00`; down converted to UTC with no zone | **shipped** - `yt-core/README.md` §Beside MySQL "Types"; `lite.rs` `up_value`, `down_value`, `utc_naive`; unit test `a_timestamp_with_a_zone_is_utc_with_none`, in no run read |
| Boolean comes down as 0 or 1 | **shipped** - `lite.rs` `value` (`V::Bool` to integer) |

## Names

| Claim | Status |
|---|---|
| `s.t` is one quoted local table `s.t`; `public` by `t`; split at first dot back up; columns by name | **shipped** - `lite.rs` `local_name`, `cluster_name`; README Turso "Names", Beside MySQL "Names"; **tested** - `a_table_of_a_schema_is_named_with_it_here`, `coverage` `47476676017` |
| Turso leaf `T1`: `s_a.accounts`, `s_a.history` row for row on three nodes | **tested** - `e2e` `47476676050`, T1 lines |
| MySQL reads columns `WHERE TABLE_SCHEMA = DATABASE()` | **shipped** - `lite.rs` `columns` |
| sge's MySQL deploy makes a schema a MySQL database | **shipped** - `schema_guard` `agent.md` §MySQL |
| Lite migration rewrites schemas into `public` with dotted names | **shipped** - `migrate.rs` `local_names` |
| `s1.t` and `s2.t` stay distinct below | **derived** - `local_name` |
| MySQL table name limit 64 characters, dot included | **derived** - MySQL manual "Identifier Length Limits" (Table 64) + `local_name` |

## Keys

| Claim | Status |
|---|---|
| `setup` refuses a keyless table `YT-E080`; migration says it, does not sync it | **shipped** - `lite.rs` `setup`; `locales/en.yml`; `migrate.rs`; **tested** - `turso::tests::a_migration_deploys_the_clusters_schema_and_syncs_its_tables` asserts "no primary key" note, `coverage` `47476676017` |
| Keyless down: by every column of old row; PostgreSQL `ctid`, SQLite/Turso `rowid`, MySQL `<=>` + `LIMIT 1` | **shipped** - `pg.rs` (ctid, line ~613), `lite.rs` `statement_in` |
| PostgreSQL keyless apply | **tested** - `pg::tests::a_row_of_a_keyless_table_is_found_by_its_whole_old_image_one_row_of_the_equal_ones`, `coverage` `47476676017` |
| Turso keyless apply (one of two equal rows deleted) | **tested** - `turso::tests::values_and_tables_postgresql_takes_are_taken_here`, `coverage` `47476676017` |
| MySQL keyless statement | **shipped** - `mysql_test.rs` `a_row_comes_down_in_mysqls_sql`, in no run read |
| Insert down: SQLite `ON CONFLICT (key) DO NOTHING`; MySQL `INSERT ... SELECT ... WHERE NOT EXISTS`, not `ON DUPLICATE KEY` | **shipped** - `lite.rs` `Dialect::upsert`, `statement_in` comment |

## Schema

| Claim | Status |
|---|---|
| `migrate_dir` reads `source`, `Mapping::builtin`, calls `apply`; notes for each drop; refusal lists all; same vendor deployed as is | **shipped** - `migrate.rs` `migrate_dir`; `schema_guard` `agent.md` §Source and mapping |
| Node's vendor read from the server, `SELECT VERSION()` on MySQL | **shipped** - `mysql.rs` `Target::source` |
| PostgreSQL service refuses a schema whose source is not PostgreSQL | **shipped** - `migrate.rs` `migrate_pg` |
| PostgreSQL service: file + `yt_migrations` row in one transaction | **shipped** - `migrate_pg` |
| MySQL deploy statement by statement; DDL implicitly ends the transaction | **shipped** - `schema_guard` `agent.md` §MySQL; MySQL manual "Statements That Cause an Implicit Commit" |

## One database

| Claim | Status |
|---|---|
| Embedded: one file; MySQL: URL's database; PostgreSQL service: one of several | **shipped** - `yt-core/README.md` §yt-lite, §Beside MySQL; `mysql.rs` header |
| Write from another database refused at `modify`, `0A000: YT-E056 ...` | **shipped** - `service.rs` `modify`; `pg.rs` `one_database`; `locales/en.yml` line 72; **tested** - `pg::tests::a_row_that_does_not_fit_here_is_refused`, `coverage` `47476676017` |
| Full-version features (document merged by path, `yt_merge`, `yt_llm_query`) refused `YT-E057` | **shipped** - `pg.rs` `full_version`; `service.rs`; `lite.rs` `value`; `locales/en.yml` line 73 |
| Cluster keys table config by database, schema, table; lite sends one `cluster_db` | **shipped** (internal mechanism) - an internal note 16.3; `lite.rs` `entity`, `service.rs` `modify` |
| Socket `.s.YT.<port>`; pid file keeps a second node off | **shipped** - `yt-core/README.md` §yt-lite |
| SQLite non-TEMP trigger reaches its own database only | **asserted** (SQLite's docs) - "CREATE TRIGGER" §2.1 |
| Multi-database transactions atomic only when journal_mode is not WAL | **asserted** (SQLite's docs) - "ATTACH DATABASE" |
| The limit is a stub; registry and combined config not public | **shipped** (internal mechanism) - an internal note 16.6 |
| Rows for another cluster database skipped, counted `rows_not_held_here` | **shipped** - `pg.rs` header; `lite.rs` `apply_batch` |

## Writers

| Claim | Status |
|---|---|
| SQLite/Turso: WAL, `BEGIN IMMEDIATE`, app `busy_timeout` | **shipped** - `yt-sqlite/README.md` §Tables and names; `lite.rs` header (ch. 13) |
| One writer: outbox ids commit in the order taken; loop guard relies on it | **shipped** - `lite.rs` header ("no other writer's rows are in that range") |
| PostgreSQL: position at prepare under row lock, commit order; `pg_xact_status` | **shipped** - `pg.rs` header (ch. 14) |
| MySQL apply takes no lock; app writes go on; loop guard is the session variable | **shipped** - `lite.rs` `apply_batch`, `apply_in`; README §Beside MySQL |
| InnoDB assigns AUTO_INCREMENT per row as processed; 8.0 default mode interleaves | **asserted** (MySQL's docs) - "AUTO_INCREMENT Handling in InnoDB" |
| MySQL form can mark a late-committing smaller id passed without sending it | **derived** - `lite.rs` `collect` (`WHERE id > ?` in id order), `passed` (`id <= upto`), no wait on open ids; untested |
| MySQL `setup`: `DROP TRIGGER` and `CREATE TRIGGER` separate, each committing; a write between is not captured | **derived** - `lite.rs` `setup`; MySQL manual implicit-commit list |

## Absences

| Claim | Status |
|---|---|
| One writing az per table; no conflict handling across a link | **design** - an internal note 6.1 (internal); ch. 14 |
| One hop; cluster sends every routed table of the az in every database, no source filter | **shipped** - `yt-core/README.md` §Limits; `pg.rs` header; `TODO.md` item 15 (internal) |
| No read-only guard on down-tables | **not built** - `yt-core/README.md` §Limits; `yt-sqlite/README.md` §Limits |
| Document merged path by path refused on a leaf `YT-E057` | **shipped** - `lite.rs` `value`; `pg.rs` line 545 |
| A refused batch is refused whole, cursor stays; so the down feed stands at it | **shipped** (`lite.rs` header "refused whole, and tried again") / **derived** (standing at that batch) |

## MySQL under a regular node

| Claim | Status |
|---|---|
| `ytmyc` plugin beside `ytpgc`, transaction observer `before_commit`, binlog cache at `binlog_format=ROW`; trigger UDF sees no commit | **design** - `TODO.md` idea "MySQL under a regular node" (internal) |
| C++ against MySQL's plugin API; MariaDB separate | **design** - same |
| Binary GPL-2.0, nothing else changes license | **design** - same |
| Shared C split out of `ytpgc` | **design** - same |
| Cluster apply writes PostgreSQL SQL; needs MySQL dialect and driver | **design** - same (internal mechanism) |
| None of it built | **not built** - no `ytmyc` in `yt-cluster-lite` tree |

## Contracts table and status

| Claim | Status |
|---|---|
| The four contracts table | **derived** - sections above, ch. 13, 14 |
| Service, Turso, SQLite tests green on `90679c2` | **tested** - `coverage` `47476676017`, `sqlite` `47476675969`, `e2e` `47476676050` (54 passed, 0 failed; `S1`, `T1`) |
| MySQL tests compiled only with `mysql`; CI never enables it; `mysql` absent from all three logs | **shipped** (tests exist, in no run) - `lib.rs` gate; workflows `coverage.yml`, `e2e.yml` (`cargo test --workspace`); logs grep |
| Live MySQL test `#[ignore]`d without `YT_MYSQL_URL`; no recorded run found | **shipped** - `mysql_test.rs` |
| No MySQL leaf in `e2e/run.sh` or `yt-cluster-lite/tests` | **derived** - logs and grep |
| `85_lite.sh` L1-L9, `87_load.sh` pg/Turso/SQLite leaves, six dumps; not in `run_all.sh`; in none of the four nightly runs | **shipped** - script headers; `hier/run_all.sh`; nightly logs grep |
| 98 checks per leaf kind | **asserted** - `yt-cluster-lite/tests/release-notes/1.21.8.md` |
| No measurement for any non-PostgreSQL form | **derived** - no source found |

## Outline points changed or dropped

- §4: "replaced the four-type subset an internal note proposed" dropped (history).
- §5: "two tables of the same name in different schemas cannot both come
  down" (an internal note 16.4) contradicted by `local_name`: `s1.t`, `s2.t` are
  distinct. Stated as derived the other way.
- §8: design's "rows for another database name refused on the link" -
  shipped code skips and counts them. Followed the source.
- §9 / §14: new - MySQL id-order vs commit-order window, MySQL trigger
  re-creation window; MySQL cascade/truncate/REPLACE from MySQL docs.
- §10: TODO "item 16" is item 15 in the current `TODO.md`.
- §11: owner dates dropped (R4).
- §13: "one live run by hand against a throwaway MySQL 8.0" - no record
  found in `yt-cluster-lite`; MySQL form stated as untested.
- §14: mapping discrepancy resolved by source - `yt-core` `migrate.rs`
  calls `Mapping::apply`; `schema_guard` `agent.md`'s "Nothing calls
  `apply` on a deploy yet" is stale against it. CA-rotation hold-back
  dropped (security-adjacent, not a boundary property).
