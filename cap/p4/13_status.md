---
published: false
---

# 4.13 Embedded configuration: SQLite and Turso - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public (`yt-cluster-lite` at `90679c2`, 2026-12-05 04:04 UTC):
`README.md`, `sqlpkg.json`, `VERSION`, `yt-core/README.md` and
`yt-sqlite/README.md` in full, `yt-core/Cargo.toml`, `yt-sqlite/Cargo.toml`,
`yt-turso-load/Cargo.toml`, root `Cargo.toml`, `yt-sqlite/src/lib.rs`,
`link.rs`, `conn.rs` in full, `yt-core/src/lite.rs` 1-125, 137-206, 286-485,
540-660, 800-890, `yt-core/src/turso.rs` 1-200, `yt-core/src/leaf.rs` header
and 78-100, `yt-core/locales/en.yml` 103-112, `yt-core/tests/sqlite_ext.rs` in
full, `yt-turso-load/src/main.rs` header, `ytpgc/src/yt_cluster.c` (grep
`XactCallback`, `XACT_EVENT_`), `.github/workflows/sqlite.yml`,
`coverage.yml`, `e2e.yml`, `suites.yml` head, `release-notes/1.21.7.md`,
`1.21.8.md`. CI logs (`gh run view --log`): `sqlite` run `47476675969`,
`coverage` run `47476676017`, `e2e` run `47476676050`, all on `90679c2`,
all `success`. `yt-cluster-lite/tests`: `hier/run_all.sh`, headers of
`85_lite.sh`, `86_mixed.sh`, `87_load.sh`, `88_converge.sh`,
`yt-sqlite-load`; `nightly/logs/{20261204-175924,20261204-133615,
20261204-080407,20261204-050027}/suites.tsv`;
`nightly/logs/20261204-133615/hier.log` (grep); `release-notes/1.21.8.md`.
`rppd/rppd/Cargo.toml` (grep `rppde`, `lib-embedded`). Internal, mechanism
only: `yt-cluster/ytserv/Cargo.toml` 1-30, `ytserv/src/main.rs` (grep),
`yt-cluster/yt-lite.md` §§8, 15, `yt-cluster/sqlite.md` §9.
External: Turso `COMPAT.md`, `README.md`, `core/translate/insert.rs` and
`bindings/rust/src/*` at tag `v0.9.0-pre.6` (`gh api`, 2026-12-04); the local
Turso clone at `0.9.0-pre.5` for `testing/system/vtab.test` 60-85 and
`core/connection.rs:3064`, `sdk-kit/src/rsapi.rs:1331`; crates.io API for
`turso` (2026-12-04); sqlite.org pages `c3ref/preupdate_blobwrite.html`,
`c3ref/commit_hook.html`, `c3ref/wal_hook.html`, `sessionintro.html`,
`lang_conflict.html`,
`wal.html`, `c3ref/c_deterministic.html`.

Run provenance: the three CI runs are the latest on `90679c2`, the local
HEAD. `sqlite_ext.rs` skips without `YT_SQLITE_EXT`: it set in the `sqlite`
workflow only (2 tests, 4.06 s); in `coverage` and `e2e` it reports 2 passed
in 0.00 s, which are skips and are not counted. The `turso` feature is not a
`yt-core` default, but `cargo test --workspace` builds `yt-turso-load`
(`features = ["turso"]`), so feature unification runs `turso::tests` and
`tests/turso.rs` in `coverage` and `e2e` - both logs list them. The nightly's
`hier` suite (run `20261204-133615`, carried by `20261204-175924`) runs
`10_up` to `80_skv_link_tls` only; 85-88 are not in `run_all.sh`.

| Claim | Status |
|---|---|
| Three forms of one leaf node: `yt-lite` beside PostgreSQL, the library with feature `turso`, the `yt` SQLite extension | **shipped** - `yt-core/README.md` head; `yt-core/Cargo.toml` `[features]` |
| Turso form and extension share one store, `yt-core/src/lite.rs`; adapters only run statements and read rows | **shipped** - `yt-sqlite/README.md` head; `lite.rs` 1-36, `trait Conn` 78-89 |
| The same store in MySQL's SQL backs `yt-lite-mysql` | **shipped** - `lite.rs` `Dialect`; `yt-core/Cargo.toml` feature `mysql`, `[[bin]] yt-lite-mysql` |
| Without a database the library keeps rows in memory | **shipped** - `yt-core/README.md` head (README statement; not traced in code) |
| Turso form: the application spawns the link on its own runtime; neither embedded form listens on a port | **shipped** - `yt-core/README.md` §Inside an application (`tokio::spawn(leaf::run(...))`); `leaf.rs` header |
| `ytserv` has two `[[bin]]` targets, no `[lib]`; tokio main with 10 workers; SIGINT/SIGTERM/SIGHUP handlers; `process::exit`; pid file; statics and process-wide logging | **shipped** (internal, mechanism) - `ytserv/Cargo.toml` 15-26; `ytserv/src/main.rs` 170, 196, 291-330, 383-385, `static` grep |
| `rppd` publishes `rppde` with `lib-embedded`; ytserv embeds it that way | **shipped** - `rppd/rppd/Cargo.toml` 11, 84-85, 108 |
| ytpgc uses row triggers plus PRE_COMMIT/COMMIT/ABORT transaction callbacks and a subtransaction callback | **shipped** - `ytpgc/src/yt_cluster.c` 321, 325, 493, 547, 610, 647, 1135 |
| SQLite: `preupdate_hook` gives old/new; non-zero `commit_hook` turns COMMIT into ROLLBACK; `rollback_hook`; `wal_hook` after commit in WAL | **asserted** (SQLite's docs) - `c3ref/preupdate_blobwrite.html`, `c3ref/commit_hook.html`, `c3ref/wal_hook.html` ("invoked ... after the commit has taken place") |
| Turso COMPAT marks commit, rollback, update, preupdate and wal hooks "No" | **shipped** (Turso's doc) - `COMPAT.md` @`v0.9.0-pre.6` lines 705-710 |
| Turso supports CREATE TRIGGER; has per-connection CDC via `PRAGMA capture_data_changes_conn`; the node does not use it | **shipped** - `COMPAT.md` 117, 301; **derived** non-use - no `capture_data_changes` in `lite.rs`/`turso.rs` |
| A trigger-fed virtual-table extension on Turso is not built | **not built** - reason: Turso refuses the shape (next row); `yt-lite.md` §8.2 for mechanism |
| Turso refuses a trigger's write to a virtual table, "unsafe use of virtual table" | **shipped** (Turso) - `core/translate/insert.rs` @`v0.9.0-pre.6` 306-307 (`program.trigger.is_some() && table.virtual_table().is_some()`) |
| Turso's own test asserts it (`trigger-insert-into-writable-vtab`) and that triggers on virtual tables cannot be created | **shipped** (Turso test, not run here) - clone `testing/system/vtab.test` 60-78 |
| `load_extension(X)` partial "Only Turso-native extensions, not SQLite .so/.dll"; `sqlite3_load_extension`, `sqlite3_enable_load_extension` absent | **shipped** (Turso's doc) - `COMPAT.md` @pre.6 364, 837-838 |
| The published `turso` crate has no call to enable/load an extension; `set_load_extension_enabled` only on `turso_core` and `turso_sdk_kit` | **derived** - `bindings/rust/src/*` @pre.6: 0 hits for `load_extension`; clone `core/connection.rs:3064`, `sdk-kit/src/rsapi.rs:1331` (pre.5 clone) |
| `setup`/`yt_setup` puts three AFTER triggers writing JSON of every column into `yt_outbox` (`old`/`new`) | **shipped** - `lite.rs` `setup` 424-478 |
| Outbox row commits/rolls back with the row, savepoints included | **shipped** - `lite.rs` 7-9; savepoints **derived** (same statement's trigger) |
| What goes up is read on the node's own connection: committed only | **shipped** - `lite.rs` 8-9; `yt-sqlite/src/link.rs` header |
| Each outbox row is one position, in id order | **shipped** - `lite.rs` `collect` 826-865, `pos_of`; **tested** - `turso::tests::a_position_is_an_outbox_row_and_back`, coverage run `47476676017` |
| Passed rows marked with time, deleted a day later; restored cluster asks again | **shipped** - `lite.rs` `passed` 876-887 |
| Apply: `BEGIN IMMEDIATE`, note max outbox id, delete rows above it, cursor, commit | **shipped** - `lite.rs` `apply_in` 564-598; **tested** - `turso::tests::rows_go_up_as_the_extension_sends_them_and_come_down_once` (coverage run `47476676017`); `sqlite_ext.rs` "did not go back up" (sqlite run `47476675969`) |
| Link turn once a second; sign-in every minute after refusal | **shipped** - `leaf.rs` header, 92, 97 |
| MySQL form's applies set a session variable the triggers read | **shipped** - `lite.rs` 91-94, 466-467, 540-549 |
| Extension `yt`, entry `sqlite3_yt_init`, seven functions | **shipped** - `yt-sqlite/src/lib.rs` 40-98 (`yt_setup`, `yt_sync` x2 arities, `yt_unsync`, `yt_migrate`, `yt_link` x2, `yt_unlink`, `yt_info`) |
| `yt_unlink` waits up to a second | **shipped** - `yt-sqlite/README.md` table; `link.rs` `stop` |
| Install via sqlpkg or five platform assets | **shipped** - `yt-sqlite/README.md` §Install; `sqlpkg.json`; `sqlite.yml` `release` matrix (run on a tag; no tag run read) |
| Needs SQLite >= 3.34.1 thread-safe; glibc >= 2.28; manylinux_2_28 container | **shipped** - `yt-sqlite/README.md` §Install; `sqlite.yml` header and matrix |
| OpenSSL built in | **shipped** - `yt-sqlite/Cargo.toml` (`openssl` `vendored`) |
| rusqlite held at `~0.40`; 0.41+ want 3.45.3 | **shipped** - `yt-sqlite/Cargo.toml` comment; `yt-sqlite/README.md` §Building (the version floor is the README's statement) |
| Link on its own thread and connection, one per file per process; outlives the starting connection; relink after restart | **shipped** - `link.rs` header, `start` 86-113; `yt-sqlite/README.md` §Linking |
| Relink with given settings keeps CA, key_dir, uuid | **tested** - `sqlite_ext.rs` `a_sqlite_database_links_and_its_table_syncs_both_ways`, sqlite run `47476675969` |
| Extension captures with the same triggers, uses no hooks, does not read `PRAGMA compile_options` | **derived** - `yt-sqlite/src/*` grep `compile_options` = 0; `lib.rs` uses `Lite::setup` |
| Preupdate interfaces need `SQLITE_ENABLE_PREUPDATE_HOOK`; session needs also `SQLITE_ENABLE_SESSION` | **asserted** (SQLite's docs) - `preupdate_blobwrite.html`, `sessionintro.html` |
| One hook slot per connection: "each call ... overrides the previous setting"; commit hook likewise | **asserted** (SQLite's docs) - `preupdate_blobwrite.html`, `commit_hook.html` |
| A capture on hooks and changesets is not built | **not built** - no hook calls in `yt-sqlite/src/*` or `lite.rs`; reason in prose: triggers work on both engines |
| Host rule: SQLite-compatible plus a capture path | **derived** - from `lite.rs` dependencies (SQL + triggers) |
| Turso README: Rust rewrite "replaces libSQL as our intended direction", both in production | **shipped** (Turso's doc) - `README.md` @pre.6 FAQ "How is Turso Database different from Turso's libSQL?" |
| No source takes a position on encryption at rest | **derived** - absent from both READMEs |
| Turso: production at several organisations; "we have not yet reached 1.0"; experimental features; backups recommended | **shipped** (Turso's doc) - `README.md` @pre.6 FAQ "Is Turso Database ready for production use?" |
| Experimental: encryption at rest, full-text search, multi-process WAL coordination | **shipped** (Turso's doc) - `README.md` @pre.6 §Features and Roadmap |
| "We don't support mixed SQLite and Turso in multi-process scenarios" | **shipped** (Turso's doc) - `COMPAT.md` @pre.6 §Guarantees 4 |
| Node pins `turso = "=0.9.0-pre.6"` in yt-core and yt-turso-load | **shipped** - `yt-core/Cargo.toml`, `yt-turso-load/Cargo.toml` |
| crates.io newest `0.9.0-pre.8` (2026-12-02), newest stable `0.8.4` | **shipped** (registry) - crates.io API, read 2026-12-04 |
| `yt_config` keyed `(module, name)`, created beside `yt_outbox`, `yt_position`, `yt_columns` | **shipped** - `lite.rs` `new` 293-342 |
| Module L settings `upper`, `upper_root`, `cluster_db`, `key_dir`, `uuid`, `lang`, defaults | **shipped** - `yt-sqlite/README.md` §Settings; `lib.rs` `link` 168-223 |
| `upper_root` other form refused `YT-E086`; empty upper `YT-E083` | **tested** - `sqlite_ext.rs` `its_mistakes_are_refused_with_their_codes`, sqlite run `47476675969` |
| A row value: cluster's encoding (`ytctl --encode-table-cfg`), `no_up`/`no_down`, empty both | **shipped** - `yt-core/README.md` §Tables; `lite.rs` `sync` |
| Unreadable A value refused `YT-E085` | **tested** - `sqlite_ext.rs` (sqlite run `47476675969`); `turso::tests::an_a_row_value_it_cannot_read_is_refused` (coverage run `47476676017`) |
| No A row: not applied, not sent, both counted | **shipped** - `lite.rs` 27-31, `collect` 840-848; **tested** - `turso::tests::a_table_syncs_the_ways_its_a_row_says` (coverage run); e2e `L7` (service form, run `47476676050`) |
| SQLite-dialect store reads A rows every turn; service form within two seconds | **derived** - `lite.rs` `syncs()` called in `apply_batch` 517 and `collect` 833; service form **shipped** - `yt-core/README.md` §Tables |
| Leaf receives a table only with an az rule; what its node's az holds | **shipped** - `yt-core/README.md` §Tables; **tested** - `core::route::tests::a_lite_node_takes_what_the_az_of_its_node_holds`, coverage run; e2e `L3` |
| `yt_info()` JSON fields, last 50 messages, unlinked answers `linked:false` | **shipped** - `lib.rs` `info` 226-259; `link.rs` `SAID = 50` |
| Columns declared with PostgreSQL type; travels as int/float/bool/text with type id; unknown -> text, id 0 | **shipped** - `lite.rs` `kind` 143-200, `var`; **tested** - `turso::tests::a_declared_type_gives_the_value_and_the_type_id_postgresql_has` (coverage run) |
| `yt_columns` record wins over declaration after migration | **shipped** - `lite.rs` 137-141, 360-366 |
| timestamptz as PostgreSQL text | **shipped** - `yt-core/README.md` §Inside an application, Types |
| Real captured in 17 digits; non-finite comes down as `NaN`/`Infinity` | **shipped** - `lite.rs` 432-441, 627-630; **tested** - `turso::tests::a_real_goes_up_whole_...`, `what_json_cannot_hold_is_captured_...` (coverage run) |
| bytea BLOB locally, `\x` hex on the wire | **shipped** - `lite.rs` `Kind::Bytes`, 438, 642-646 |
| Value not of column's type refuses batch `YT-E081`, retried | **shipped** - `lite.rs` 633-646, 25-26; **tested** - `turso::tests::a_batch_that_fails_is_applied_not_at_all` (coverage run) |
| MySQL: timestamptz `datetime(6)` UTC with `+00`, boolean `tinyint(1)` | **shipped** - `yt-core/README.md` §Beside MySQL; `lite.rs` `kind` 160-161, 176 |
| No DDL hook: rerun `yt_setup`/`yt_migrate` after a schema change | **shipped** - `yt-sqlite/README.md` §Limits; `lite.rs` 32 |
| REPLACE fires delete triggers only with recursive triggers (SQLite doc) | **asserted** (SQLite's doc) - `lang_conflict.html` |
| Turso marks `PRAGMA recursive_triggers` unsupported | **shipped** (Turso's doc) - `COMPAT.md` @pre.6 270 |
| `INSERT OR REPLACE` goes up as insert; cluster refuses on key; write an upsert | **shipped** - `yt-sqlite/README.md` §Limits; `lite.rs` 32-34 |
| No read-only guard on tables that come down | **shipped** (absence) - `yt-sqlite/README.md` §Limits; `yt-core/README.md` §Limits |
| Primary key required `YT-E080`; missing table `YT-E079` | **tested** - `sqlite_ext.rs` (sqlite run `47476675969`); `turso::tests::rows_go_up_...` (coverage run) |
| In-memory/temporary cannot link `YT-E082` | **tested** - `sqlite_ext.rs`, sqlite run `47476675969` |
| `yt_link` inside a transaction `YT-E084` | **tested** - `sqlite_ext.rs`, sqlite run `47476675969` |
| Functions registered `SQLITE_DIRECTONLY`; SQLite doc meaning | **shipped** - `lib.rs` 57-58; doc **asserted** - `c_deterministic.html`; call from trigger refused **tested** - `sqlite_ext.rs` (sqlite run) |
| WAL: one writer at a time (SQLite doc) | **asserted** (SQLite's doc) - `wal.html` §2.2 |
| `yt_link` sets WAL when it can; applies `BEGIN IMMEDIATE`; node connection `busy_timeout` 10 s; app needs its own | **shipped** - `link.rs` 94-98; `turso.rs` 82; `lite.rs` 565; `yt-sqlite/README.md` §Tables and names |
| One database, a leaf, one hop | **shipped** - `yt-core/README.md` §Limits |
| `sqlite_ext.rs` 2 passed (link both ways, relink, unlink; refusals) | **tested** - `sqlite` run `47476675969` (2026-12-05 UTC), "test result: ok. 2 passed" in 4.06 s |
| `turso::tests` 13 unit tests passed | **tested** - `coverage` run `47476676017`, the 13 `turso::tests::*` lines `ok` (also in `e2e` run `47476676050`) |
| `tests/turso.rs` 1 passed | **tested** - `coverage` run `47476676017` (`an_application_on_turso_is_a_leaf_of_the_cluster`) |
| `link.rs` 4, `pg_live.rs` 1, `pg_service.rs` 2, `yt_lite_bin.rs` 3 passed | **tested** - `coverage` run `47476676017` |
| e2e 54 passed, 0 failed; S1 (4 checks) and T1 (9 checks) | **tested** - `e2e` run `47476676050`, `e2e/run.sh` output "== e2e: 54 passed, 0 failed" |
| Line coverage 84.26%, gate 80% | **tested** - `e2e` run `47476676050`, `cargo llvm-cov report` TOTAL line; gate in `e2e.yml` |
| `turso` feature reached by workspace feature unification | **derived** - root `Cargo.toml` members; `yt-turso-load/Cargo.toml`; confirmed by `turso::tests` in the coverage log |
| `sqlite_ext.rs` skips without `YT_SQLITE_EXT`, set only in `sqlite` workflow | **shipped** - `sqlite_ext.rs` 61-64, 150-153; `sqlite.yml` |
| `hier/85_lite.sh`, `86_mixed.sh`, `87_load.sh` (`YX_LOAD_LEAF` pg/turso/sqlite), `88_converge.sh` exist with the stated scope | **shipped** - script headers; in no run read |
| hier `run_all.sh` stops at `80_skv_link_tls.sh`; hier log ends "111 passed, 0 failed" | **tested** (as a fact about the run) - `hier/run_all.sh`; `nightly/logs/20261204-133615/hier.log` 540 |
| SQLite leaf "98 checks, as the pg and Turso leaves" | **asserted** - `yt-cluster-lite/tests/release-notes/1.21.8.md` 11-13; no log read |
| Outbox has no cap; only passed rows deleted | **derived** - `lite.rs` (no size check; `passed` 876-887) |
| No measured numbers for any embedded form | **derived** - no recorded run of `87_load.sh` in `yt-cluster-lite/tests` |
| No conflict queue, no compare-and-set, no rejected-rows table at the edge; nothing above takes part in the leaf's commit | **not built** - absent from `lite.rs`; `yt-core/README.md` §Limits; (design reasoning: `yt-lite.md` §15, internal) |
| Guard trigger for down-only tables; outbox bound; hook-based capture | **not built** - absent from source; guard listed in `yt-lite.md` §8.3 (internal) and not in code |

## Where the source disagrees with the outline

- `yt-core/README.md` says Turso "is taken at `0.9.0-pre.5`, ... the newest
  published"; the manifests pin `=0.9.0-pre.6`, and crates.io's newest is
  `0.9.0-pre.8`. The chapter follows the manifest and the registry.
- Outline §9 "beta and pre-1.0": Turso's README at pre.6 says production at
  several organisations and pre-1.0. Followed the README. `buffer_pool.rs`
  `unsafe`, mimalloc and `ExtensionApi` version claims dropped (third-party
  internals, not in Turso's docs read).
- Outline §5 "a batch always holds whole local transactions" (from
  `yt-lite.md` §8.3): the code makes each outbox row its own position and
  batches by row count (`collect`, `LIMIT`). Not claimed.
- Outline §10 "a change read within two seconds": true for the service form;
  the SQLite-dialect store reads A rows each one-second turn.
- `yt-lite.md` §8.3/8.4 (guard trigger, `yt_node` table) disagree with the
  code (no guard, `yt_config`). Followed the code.
- `sqlpkg.json` `symbols` lists six functions and omits `yt_migrate`, which
  `lib.rs` registers.
- Outline §8's named product list (cr-sqlite, PowerSync, ElectricSQL,
  redb/fjall/sled/LMDB/RocksDB/GlueSQL, DuckDB, `postgresql_embedded`,
  `pg-embed`, PGlite, SQLCipher) comes from an internal analysis, not from
  those products' docs (R5); reduced to the rule and categories.
