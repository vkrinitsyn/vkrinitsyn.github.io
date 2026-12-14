---
published: false
---

# 4.13 Embedded configuration: SQLite and Turso - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **A node that is a library, not a process**
   Settles the goal the rest of the chapter is judged against: a YT node
   inside the application's own database with no side process, and the three
   forms that were actually built on one store - yt-lite beside one PostgreSQL
   instance, the library inside an application on Turso, and the SQLite
   loadable extension - all on `yt-core/src/lite.rs`. Backed by
   `yt-cluster-lite/yt-core/README.md` head and §§Limits,
   `yt-cluster-lite/README.md` §Modules, and `yt-cluster/sqlite.md` §Goal and
   §Short answer.

2. **Whole ytserv in the database process was never on the table**
   Settles why the question was never "embed the server" but "what is the
   smallest node": ytserv owns its process - a 10-worker tokio main,
   SIGINT/SIGTERM/SIGHUP handlers, `process::exit` and a re-exec after a
   split, a pid file, `prctl`, about 190 global statics, process-wide logging
   and working-directory-relative paths - and it has no library target, only
   `[[bin]]`; rppd's `rppde` with `lib-embedded` is the project's own
   precedent for the opposite. From `yt-cluster/sqlite.md` §7.

3. **The four hooks a capture needs, and Turso's score on them**
   Settles the grid every candidate engine is judged on - per-row old and new
   values, a pre-commit veto, a post-commit signal, a rollback signal - taken
   from what `ytpgc` already uses on PostgreSQL, and then Turso's score: none.
   `yt-cluster/sqlite.md` §4 (the ytpgc row triggers, `DbInputEntity`,
   PRE_COMMIT/COMMIT/ABORT callbacks), §5 (the mapping table) and §3 (the
   capability table); confirmed first-hand in the clone `turso/COMPAT.md`,
   where `sqlite3_commit_hook`, `rollback_hook`, `update_hook`,
   `preupdate_hook` and `wal_hook` are each marked absent, and CDC can only
   target an ordinary table.

4. **The extension design the engine's own test file refused**
   Settles that the closed-`cdylib` design is **Not built**, and why:
   `sqlite.md` §§6, 8.1, 8.4, 8.5 built everything on a trigger writing into
   the extension's writable virtual table plus a `commit()` veto and a marker
   row, and Turso refuses exactly that - `program.trigger.is_some() &&
   table.virtual_table().is_some()` raises "unsafe use of virtual table"
   (verified at `turso/core/translate/insert.rs:304`, with the engine's own
   test `turso/testing/system/vtab.test` asserting the message) - while the
   high-level `turso` crate has no `set_load_extension_enabled` at all, that
   call existing only on `turso_core::Connection` (`core/connection.rs:3064`)
   and `turso_sdk_kit` (`sdk-kit/src/rsapi.rs:1331`). `yt-lite.md` §15 lists
   `sqlite.md` §§3, 5, 6 and 8.4 as wrong and not yet corrected there.

5. **The plainer shape that replaced it: triggers into an outbox**
   Settles the built capture path: three triggers per table writing the row as
   JSON into an ordinary `yt_outbox` table, committing and rolling back with
   the row itself, savepoints included; `sync` running outside the
   application's open transaction so a batch always holds whole local
   transactions; and the loop guard done by outbox id rather than by a
   setting. From `yt-lite.md` §§8.2, 8.3, 8.4 and
   `yt-cluster-lite/yt-core/README.md` §Inside an application (Turso),
   §Capture - nothing to load, no ABI to match, no second runtime.

6. **The extension came back - for stock SQLite, not for Turso**
   Settles that the loadable extension exists after all, on the engine that
   has hooks: `yt`, with `yt_setup`, `yt_sync`, `yt_unsync`, `yt_link`,
   `yt_unlink`, `yt_info` and `yt_migrate`, installed through sqlpkg or a
   per-platform release asset, needing SQLite 3.34.1 or later built
   thread-safe, glibc 2.28 or later, OpenSSL built in, and rusqlite held at
   0.40 because 0.41 raises the host floor to 3.45.3. From
   `yt-cluster-lite/yt-sqlite/README.md` and `yt-cluster-lite/sqlpkg.json`;
   `sqlite.md` §§9.3 and 9.4 predicted the shape and the channel, and were
   wrong only in the count - one extension file, not two.

7. **The engine table, need by need**
   Settles the engine choice itself, the one part of `sqlite.md` that
   `yt-lite.md` §15 calls still valid: stock SQLite against Turso need by need
   - `preupdate_hook` against triggers only, `commit_hook` against a virtual
   table's `commit()`, `wal_hook` against nothing, the session extension's
   changesets against code written here, a stable `sqlite3_api_routines` ABI
   against no ABI check at all - plus the two operational catches, that
   `preupdate_hook` and the session extension need
   `SQLITE_ENABLE_PREUPDATE_HOOK` and `SQLITE_ENABLE_SESSION` in the host's
   build (checked at load through `PRAGMA compile_options`) and that each hook
   has one slot per connection. `sqlite.md` §§9.1, 9.2.

8. **What was ruled out, and the rule the list obeys**
   Settles the boundary of the search: libSQL good but its maintenance to be
   checked, SQLCipher only if encryption at rest is wanted, cr-sqlite relevant
   to offline writes but slowing, PowerSync and ElectricSQL competitors rather
   than hosts, redb/fjall/sled/LMDB/RocksDB/GlueSQL out because they are not
   SQL and have no trigger path, DuckDB out as an analytics engine with no
   commit hooks, `postgresql_embedded` and `pg-embed` out because they run a
   server process, PGlite out as WASM inside JavaScript. The rule: SQLite
   compatibility plus a capture path, or it is not a host. `sqlite.md` §9.1.

9. **Turso's maturity is part of the choice**
   Settles what taking Turso costs, in its own words: beta and pre-1.0, one
   process per database file with multi-process access experimental,
   encryption at rest and full-text search experimental, no
   `#![forbid(unsafe_code)]` in `turso_core` and 25 uses in
   `core/storage/buffer_pool.rs` carrying the authors' own comment that the
   arena buffer is unsound across threads, mimalloc as the default allocator
   the extension would have to match, and no version field on `ExtensionApi`.
   The node is pinned at `0.9.0-pre.5`, the newest published. `sqlite.md` §§1,
   2, 8.7 and `yt-core/README.md` §Inside an application.

10. **Configuration is rows in the file, as it was rows in the cluster**
    Settles the title: the embedded node is configured the way Part 1 ch. 29
    configures a cluster node, by rows in a config table inside the database
    it serves - module L settings `upper`, `upper_root`, `cluster_db`,
    `key_dir`, `uuid`, `lang`, and one A row per table carrying the cluster's
    own encoding from `ytctl --encode-table-cfg` with `no_up` and `no_down`, a
    change read within two seconds - and its status is a query, `yt_info()`,
    returning where the link is, what waits in the outbox, and what was
    skipped. From `yt-cluster-lite/yt-sqlite/README.md` §Settings and §Tables
    and names, `yt-core/README.md` §§Settings, Tables, yt_info().

11. **The type question: a fixed subset, then the column's own PostgreSQL
    type**
    Settles a correction the reader needs: `sqlite.md` §8.6 proposed a
    four-type subset (`INTEGER`/`REAL`/`TEXT`/`BLOB` to
    `int8`/`float8`/`text`/`bytea`) with anything else refused at trigger
    generation, and what was built keeps each column's PostgreSQL type instead
    - declared on the column, recorded in `yt_columns` by `yt_migrate`, the
    value sent with that type id so the cluster binds it as its own;
    `timestamptz` travelling as text in PostgreSQL's form, non-finite floats
    as `NaN` and `Infinity`, `bytea` as a BLOB, and a value that does not read
    as its column's type refusing the whole batch with YT-E081. MySQL's
    variant: `datetime(6)` in UTC, boolean as `tinyint(1)`. From
    `yt-core/README.md` §§Inside an application (Types, Down), Beside MySQL,
    Migrate then sync, and `yt-sqlite/README.md` §Tables and names.

12. **What a library-embedded node cannot do**
    Settles the limits as limits: no DDL hook, so `yt_setup` or `yt_migrate`
    runs again after every schema change; `INSERT OR REPLACE` seen by SQLite's
    triggers as an insert only, so it goes up as one and the cluster refuses
    it on the key - write an upsert; no read-only guard on the tables that
    come down in the Turso and SQLite forms; one hop and nothing below it; one
    database per instance; an in-memory or temporary database cannot link
    (YT-E082); a table needs a primary key (YT-E080); the functions callable
    only from SQL the operator runs, not from a trigger or a view; `yt_link`
    refused inside a transaction (YT-E084); and the single writer, which is
    why `yt_link` sets `journal_mode=WAL`, the link's applies take `BEGIN
    IMMEDIATE`, and the application's connection needs a `busy_timeout`. From
    `yt-sqlite/README.md` §§Use, Limits, Tables and names, `yt-core/README.md`
    §§Limits, Inside an application, and `sqlite.md` §8.7.

13. **What is tested, and on which engine**
    Settles the status tag per form with a named public check:
    `yt-core/tests/link.rs`, `turso.rs` and `sqlite_ext.rs` run the link
    against a cluster node served in the same process, `pg_live.rs`,
    `pg_service.rs` and `yt_lite_bin.rs` against a throwaway PostgreSQL, and
    `.github/workflows/sqlite.yml` runs the extension test on every push and
    builds five platforms on a tag, against a coverage target of 80%. End to
    end, `yt-cluster-lite/tests/hier/85_lite.sh`, `86_mixed.sh`, `87_load.sh` with
    `YX_LOAD_LEAF` set to `pg`, `turso` or `sqlite` - three leaves joining a
    three-node cluster under pgbench load, then every table dumped and
    compared - and `88_converge.sh` running `diff_data` over the result. From
    `yt-core/README.md` §Tests, `yt-sqlite/README.md` §Tests,
    `yt-cluster-lite/tests/hier/87_load.sh` header, and `yt-cluster/ytlt.md` for
    the phases those tests implement.

14. **Where the argument fails**
    Concedes the real things: the capture is triggers, so any write that
    bypasses them - a connection without the extension, a direct edit of the
    file, `INSERT OR REPLACE` - is simply not captured; with no read-only
    guard the application can write a table it only receives and that write
    goes nowhere and is counted, not refused; a lite node is one node, so a
    row exists only on the device until it is relayed up and there is no HA
    for it; Turso is a pre-release and the node is pinned to it; `sqlite.md`
    is still wrong in print on §§3, 5, 6 and 8.4, so a reader who finds that
    file must read `yt-lite.md` §15 before believing it; and the stock-SQLite
    side of the engine comparison was read from SQLite's documented API rather
    than checked on this machine, which `sqlite.md` §9 says itself - the
    session-extension verdict in particular rests on documentation, since
    nothing here was built on it.

15. **What follows**
    Settles the hand-off and keeps this chapter out of the next two: ch. 14
    takes the lite node's place in the topology - the leaf with no az, the
    proto split, the public repository and what sign-in and approval cost -
    from `yt-lite.md` and `yt-cluster-lite/**`; ch. 15 takes one topology
    across PostgreSQL, MySQL and SQLite, which is this chapter's single store
    seen from the cluster's side; and the sge files `yt_migrate` deploys are
    Part 2's subject. Also states what this chapter deliberately does not
    claim: the offline queue, `yt_rejected` and the compare-and-set conflict
    rules of `sqlite.md` §8.0 are replaced, not deferred (`yt-lite.md` §15).

## What no source provides

- No measured numbers exist for any embedded form. `hier/87_load.sh` runs
  three leaves under pgbench load but no recorded run sits in
  `yt-cluster-lite/tests` - there is no `lite-test*.md` counterpart to
  `cluster-test3.md` - so R3 cannot be satisfied and the chapter must stay
  entirely qualitative. A reader choosing an engine wants exactly the number
  nobody recorded.
- No measured comparison between the three forms (PostgreSQL service, Turso
  library, SQLite extension) on the same load, although `87_load.sh` is built
  to produce one: the sources describe the rig, not a result.
- Nothing on the size or bound of `yt_outbox`. `sqlite.md` §8.0 had a queue
  cap in bytes and transactions with a clear refusal when full, and §8.0 is
  replaced; no source states a cap, a growth figure, or what a week offline
  does to an on-device file.
- Nothing on encryption at rest for the embedded file - the first question an
  on-device store raises. SQLCipher appears in one line of `sqlite.md` §9.1
  and Turso's own encryption is listed as experimental; no source states a
  position.
- Stock SQLite's hook and session-extension behaviour was never exercised
  here. `sqlite.md` §9 says its SQLite API details come from SQLite's
  documentation and were not checked on this machine, so the "Best" verdict in
  §9.1 has no run behind it.
- No stated support position on Turso: no pinned-version policy beyond "the
  newest published", no named customer, and `sqlite.md` §9.2's recommendation
  to keep the Turso glue "only for customers who run Turso" names none.
- No worked `yt_migrate` output and no example of a PostgreSQL
  `S<version>__name.yaml` schema mapped for SQLite, which the reader meets in
  this chapter even though the mapping belongs to Part 2.
- Which SQLite builds and versions `yt-sqlite` is actually tested against,
  beyond the five release platforms and the 3.34.1 floor - the `PRAGMA
  compile_options` fallback of `sqlite.md` §9.2 is described for a design that
  was superseded, and no source says whether the built extension checks it.

## In the contract, in no source read

- The plan's named source cannot carry the plan's thesis. `sqlite.md` is the
  only source the row names, and `yt-lite.md` §15 declares its §§8.1, 8.4, 8.5
  and 9.3 replaced and its §§3, 5, 6 and 8.4 wrong - only §§9.1 and 9.2 still
  valid. The contracted chapter ("the engine choice, and what a
  library-embedded node can and cannot do") is writable only with `yt-lite.md`
  §§8.2 and 15 and `yt-cluster-lite/yt-core/README.md` plus
  `yt-sqlite/README.md` added to the row. The plan row needs correcting rather
  than widening quietly.
- "Embedded configuration" as a framing is not in any source. The material is
  an engine choice and a capability boundary; configuration-as-rows in the
  embedded file (module L settings, per-table A rows) is real and is one
  section, but no source presents the subject as being about configuration.
  Either the title is read as the plan's thesis reads it - the configuration
  of an embedded node - or the title is wrong.
- Turso as a supported product. No source states a support commitment, a
  release cadence the node tracks, or who is expected to run the Turso form;
  `yt-turso-load` is described as an example and a test leaf, not as a
  deployment.
- The embedded node as a general offline-first store. `sqlite.md` §8.0's queue
  - owned tables, the size cap, presumed commit, party compare-and-set, 40001
  and 55409 refusals, `yt_rejected`, dependent transactions failing by
  themselves, cluster-wins overwrite, the per-table offline DELETE setting -
  is explicitly replaced (`yt-lite.md` §15: "a lite az writes only its own
  tables", "nothing above takes part in the lite node's commit"), so none of
  it may appear here as a feature.
- The 2PC, savepoint and `TRUNCATE` discussion of `sqlite.md` §8.4 describes
  limits of the replaced virtual-table design. Only the single-writer
  consequence carries into the built forms; `BEGIN CONCURRENT` is named there
  as experimental and unneeded and supports no claim about what was built.
- No source supports any claim that the cluster enforces placement on what a
  lite node writes beyond the az rule - `yt-lite.md` §6.3 states the opposite,
  that nothing checks on arrival that a row belongs to the az that sent it,
  and that is ch. 14's concession to make, not this chapter's.

## On the sources

Read in full: `yt-cluster/sqlite.md` (44,749 bytes, the plan's named source,
dated 2026-11-12, \"Analysis only, no code written\");
`cap/p4/01-the-glue-moved-into-the-database.md` (the one written Part 4
chapter) and `cap/PLAN.md` §§2, 3 (Where the source material is), 4 Part 1 and
Part 4; `cap/p4/00-part.md`, the ch. 13 stub and `13_status.md`;
`yt-cluster-lite/README.md`, `agent.md`, `sqlpkg.json`, `yt-sqlite/README.md`
(7,243 bytes), `yt-core/README.md` (16,343 bytes), `yt-core/Cargo.toml`
features, `yt-core/src/` listing, `yt-turso-load/src/main.rs` header. Read in
part: `yt-cluster/yt-lite.md` §§6, 8, 15, 16, Applied (2026-11-13) - decisive,
because §15 is the only place that says which of `sqlite.md` is replaced and
which is wrong; `yt-cluster/ytlt.md` (778 bytes, the test phases);
`yt-cluster-lite/tests/hier/85_lite.sh`, `87_load.sh`, `88_converge.sh` headers;
`cap/p1/16-consistency-as-configuration.md` and `cap/ru/p1/{11,16}` section
titles for house style and Russian register. Verified first-hand in the Turso
clone at `turso`, rather than taken from `sqlite.md`: the
trigger-to-virtual-table refusal (`core/translate/insert.rs:304`, the guard
`program.trigger.is_some() && table.virtual_table().is_some()` raising
\"unsafe use of virtual table\", asserted by the engine's own
`testing/system/vtab.test`); the five absent hooks in `COMPAT.md`;
`load_extension` marked partial, Turso-native only; and
`set_load_extension_enabled` present on `core/connection.rs:3064` and
`sdk-kit/src/rsapi.rs:1331` but not on the published `turso` crate's
`Connection`, which is what closes the extension path for a Rust host.
Boundary with ch. 14: the plan gives `yt-cluster-lite/**` to ch. 14, but
`yt-sqlite/README.md` and `yt-core/README.md` are the only record of what a
library-embedded node can and cannot do, so ch. 13 must cite them; ch. 14
keeps the topology role, the no-az decision, sign-in and CA approval, the
proto split and the public repository. R4: `yt-cluster/sqlite.md` and
`yt-lite.md` are internal, so the chapter describes behaviour and cites the
public repositories (`yt-cluster-lite`, MIT; `yt-cluster-lite/tests`, PolyForm
Noncommercial) for anything quoted; `sqlite.md` §4's rough percentage split of
ytserv's line count is used only as an argument about coupling, not reproduced
as a decision log. Turso's maturity statements come from Turso's own public
documentation and its own in-code comment, which R5 permits. No source in the
plan's table was missing.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Узел - это библиотека, а не процесс
2. Целиком ytserv внутри процесса базы: вариант, которого не было
3. Четыре хука, нужных захвату, и счёт Turso по ним
4. Проект расширения, который отверг собственный тест движка
5. Форма, пришедшая на замену: триггеры в outbox
6. Расширение вернулось - к обычному SQLite, а не к Turso
7. Таблица движков: по требованию, а не по впечатлению
8. Что отклонили, и правило, которому подчиняется список
9. Зрелость самого Turso - часть выбора
10. Конфигурация - строки в файле, как в кластере - строки в таблице
11. Вопрос типов: фиксированное подмножество, потом тип столбца
12. Чего встроенный узел сделать не может
13. Что проверено и на каком движке
14. Где довод не работает
15. Что дальше
