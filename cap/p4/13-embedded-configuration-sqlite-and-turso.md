---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "13"
order: 413
title: "Embedded configuration: SQLite and Turso"
permalink: /cap/4/13-embedded-configuration-sqlite-and-turso/
---

# 13. Embedded configuration: SQLite and Turso

> A YT node can live inside an application's own database file, with no
> process beside it. Getting there is an engine question before it is a
> replication question: a capture needs per-row images, a commit and a
> rollback to hang them on, and the two SQLite-dialect engines offer very
> different amounts of that. This chapter publishes the engine choice as it
> stands - why the node is a library and not a server, why Turso gets no
> loadable extension and stock SQLite does, why every form captures with
> plain triggers anyway - and then the contract of the embedded node: the
> rows that configure it, the type each value travels as, and the list of
> things it cannot do. The reader should finish able to say which form fits
> an application, what the application must do itself, and what has been
> checked on which engine.

## A node that is a library, not a process

The goal is narrow: a YT node inside the application's own database, with no
side process to install, supervise or upgrade. What exists is a leaf - one
node, with nothing below it - published in the open repository
`yt-cluster-lite` under the MIT license, and it comes in three forms on one
store.

| Form | Where it runs | Store |
|---|---|---|
| `yt-lite` | a service beside one PostgreSQL instance, behind the `yt_cluster` extension's socket | PostgreSQL |
| the library, feature `turso` | inside an application, on its tokio runtime | the application's Turso database |
| `yt`, the SQLite loadable extension | inside any process that loads it into SQLite | the SQLite database file |

The last two share one store, `yt-core/src/lite.rs`: a store over a
connection of the SQLite dialect, where an adapter only runs a statement and
reads rows. The same store, in MySQL's SQL, also backs `yt-lite-mysql`;
chapter 15 takes that form. The first three are **shipped**; `yt-lite-mysql` is
built in the repository and in no release (chapter 15).

The service form is still a process, and it serves PostgreSQL. The two forms
this chapter is about are not processes at all. The Turso form is a Rust
crate that an application links, and the application spawns the node's link
loop on its own runtime. The SQLite form is a shared library, `yt.so`,
`yt.dylib` or `yt.dll`, that the host's SQLite loads with `.load` or
`load_extension`. Neither listens on a port. Without a database the library
keeps its rows in memory.

## Whole ytserv in the database process is not an option

The first question an embedded node raises is why the cluster's own daemon is
not loaded into the application whole. The answer is in how `ytserv` is
built: it owns its process. Its manifest has two binary targets from one
`main.rs` and no library target. Its `main` is a multi-threaded tokio runtime
with ten workers. It installs handlers for `SIGINT`, `SIGTERM` and `SIGHUP`,
calls `process::exit` on its own paths, writes and removes a pid file, and
keeps its state in process-wide statics and process-wide logging. Every one of
those is a decision that belongs to the host when the host is an application.
**Shipped**, as a property of the build.

The project has the opposite pattern too, so the claim is not that embedding
is impossible. `rppd` publishes its crate under the library name `rppde` with
a `lib-embedded` feature, and `ytserv` itself embeds it that way, so the
Python runtime of chapters 02 to 05 lives inside the node's process rather
than beside it. **Shipped**. The question for the edge is therefore not
"embed the server" but "what is the smallest node", and the answer is a store,
a link to the cluster above, and nothing that wants a process of its own.

## The four hooks a capture needs, and Turso's score on them

On PostgreSQL the capture is the `yt_cluster` extension, and Part 1 chapter 11
described it from the cluster's side. Read as requirements, it uses four
things from the engine.

1. **Per-row old and new values.** A row trigger hands the extension the
   tuple before and after, and it builds the row message from them.
2. **A pre-commit point.** A transaction callback runs at `PRE_COMMIT`, where
   the extension can still stop the commit.
3. **A post-commit signal.** The same callback runs at `COMMIT`.
4. **A rollback signal.** It runs at `ABORT`, and a subtransaction callback
   catches a rolled-back savepoint.

**Shipped** - `RegisterXactCallback` and `RegisterSubXactCallback` in
`ytpgc/src/yt_cluster.c`, published in the same repository.

Stock SQLite has a documented answer to each: `sqlite3_preupdate_hook` with
the old and new values, `sqlite3_commit_hook`, whose non-zero return turns the
`COMMIT` into a `ROLLBACK`, `sqlite3_rollback_hook`, and `sqlite3_wal_hook`
after each commit in WAL mode. Turso's compatibility document, at the
`v0.9.0-pre.6` tag, marks `sqlite3_commit_hook`, `sqlite3_rollback_hook`,
`sqlite3_update_hook`, `sqlite3_preupdate_hook` and `sqlite3_wal_hook` each
"No". Turso's score on the grid is zero. What it does have is ordinary
triggers, which it supports, and a change-data-capture feature of its own,
switched per connection by `PRAGMA capture_data_changes_conn`. The node uses
the triggers and not the pragma.

## Why there is no Turso extension

Without hooks, an extension on Turso would have to be fed by triggers: a
trigger on each captured table writing into a virtual table the extension
owns, with the virtual table's own commit and rollback callbacks standing in
for the missing hooks. That shape is **not built**, and Turso itself is the
reason. Its insert translation refuses a write to a virtual table from inside
a trigger. At `v0.9.0-pre.6`, `core/translate/insert.rs` raises
"unsafe use of virtual table" whenever the statement belongs to a trigger and
the target is a virtual table, and the engine's own test file
`testing/system/vtab.test` asserts that message in the case
`trigger-insert-into-writable-vtab`. The same file asserts that a trigger
cannot be created on a virtual table at all.

The loading path is closed too, for a Rust host. Turso's compatibility
document marks SQL `load_extension(X)` as partial - "Only Turso-native
extensions, not SQLite .so/.dll" - and `sqlite3_load_extension` and
`sqlite3_enable_load_extension` as absent. In the published `turso` crate
at the version the node pins, no call enables or loads an extension; a
`set_load_extension_enabled` exists only on the lower-level `turso_core`
connection and the `turso_sdk_kit` wrapper.

So on Turso the node is a library: plain SQL through a connection of its own
to the application's database, network calls on the application's runtime,
nothing to load and no binary interface to match.

## The capture: triggers into an outbox

What every SQLite-dialect form does is plainer than any hook. `setup(table)`
in the library, or `yt_setup(table)` in the extension, puts three triggers on
the table - after insert, after update, after delete - that write the row
into an ordinary table, `yt_outbox`, as JSON with every column named:
`old` for an update or delete, `new` for an insert or update. The outbox row
is written by the same statement's trigger, so it commits or rolls back with
the row itself, savepoints included. **Shipped**.

The rest of the hook grid falls out of that.

- **Commit.** What goes up is read on the node's own connection, which sees
  only committed rows. A transaction that rolled back left no outbox rows.
- **Position.** Each outbox row is one position on the link, in id order, so
  the cluster above acknowledges a prefix of the outbox, and a row it has
  passed is marked with the time. Passed rows are kept a day - a cluster above
  restored from a backup asks for them again - and then deleted.
- **Loop guard.** What comes down is applied in one transaction that starts
  with `BEGIN IMMEDIATE`, the write lock. Before the statements run, the
  apply notes the outbox's highest id; after them, it deletes every outbox
  row above that id, which can only be its own triggers' copies, and then
  writes its cursor and commits. Nothing that came down goes back up, and no
  setting or session flag is involved.
- **Turns.** The link runs once a second: it signs in on every turn while it is
  not admitted and once a minute while it is (chapter 14), takes what came
  down, and sends what goes up.

**Shipped** - `lite.rs` `setup`, `collect`, `apply_in`, `passed`, and
`leaf.rs`. The MySQL form differs in one place: its applies set a session
variable that its triggers read. Chapter 14 owns the capture as a property of
the leaf; this chapter needs only the consequence, that the capture asks
nothing of the engine beyond triggers and one writer at a time.

## The extension is for stock SQLite, not for Turso

A loadable extension does exist, for the engine that can load one. It is
`yt`, its entry point `sqlite3_yt_init`, and it registers seven functions on
the connection that loads it.

| Function | What it does |
|---|---|
| `yt_setup(table)` | the three capture triggers and the table's A row, both ways |
| `yt_sync(table [, value])` | the A row alone: the table's rows only come down |
| `yt_unsync(table)` | the A row and the triggers removed |
| `yt_link()`, `yt_link(upper, upper_root)` | links the file to the cluster above; returns the node's CA fingerprint |
| `yt_unlink()` | stops the link once its turn ends, waiting up to a second |
| `yt_migrate(dir)` | deploys a directory of sge's files, then sets up each table with a key |
| `yt_info()` | where the link is, as JSON |

It is installed with `sqlpkg install github.com/DBinvent/yt-cluster-lite`,
from the repository's `sqlpkg.json`, or from a release asset for one of five
platforms: Linux on x64 and arm64, macOS on x64 and arm64, Windows on x64.
It needs SQLite 3.34.1 or later built thread-safe, which is SQLite's default,
and on Linux glibc 2.28 or later; the Linux build runs in a `manylinux_2_28`
container. OpenSSL is built into the extension, because a library loaded into
an arbitrary host cannot count on the host's. Its `rusqlite` is held at
`~0.40`: the extension's README states that this line's bindings take a host
SQLite from 3.34.1 on, while 0.41 and later want 3.45.3. **Shipped**.

The link runs on a thread of its own with a connection of its own to the
file - one link per file in each process - and it keeps running after the
connection that started it closes, until `yt_unlink()` or the process ends.
After a restart the application calls `yt_link()` again, and the settings in
the file are used as they are. **Shipped**.

The extension is the same store as the Turso form, so it captures with the
same triggers. It does not use the hooks stock SQLite offers, and it does not
read `PRAGMA compile_options` at load: nothing in it needs a hook, so nothing
in it depends on how the host's SQLite was compiled beyond the version floor.
**Derived** from the extension's source.

## The engine table, need by need

The choice of host, read need by need. The stock-SQLite column is SQLite's
documented API; the Turso column is Turso's compatibility document and source
at the pinned version.

| Need | Stock SQLite | Turso | What the node uses |
|---|---|---|---|
| per-row old and new values | `sqlite3_preupdate_hook`, or triggers | triggers only | triggers |
| pre-commit veto | `sqlite3_commit_hook` | none | none needed: the outbox row commits with the row |
| after commit | `sqlite3_wal_hook` in WAL mode | none | its own connection reads committed rows |
| rollback | `sqlite3_rollback_hook` | none | none needed: the outbox row rolls back with the row |
| a change set with conflict handling | the session extension's changesets | none | none: the cluster above applies, the node applies |
| a binary that loads into many versions | loadable extension, `sqlite3_api_routines` | Turso-native extensions only | the `yt` extension on SQLite; a library on Turso |

Two operational catches sit under the stock-SQLite column, both from SQLite's
own documentation. The preupdate interfaces exist only when SQLite is
compiled with `SQLITE_ENABLE_PREUPDATE_HOOK`, and the session extension
additionally needs `SQLITE_ENABLE_SESSION`; a host built without them has
neither. And each hook has one slot per connection: "each call to
sqlite3_preupdate_hook() overrides the previous setting", and the commit hook
is overridden the same way, so an extension that took those slots would take
them from the application. A capture on hooks and changesets is **not
built**. What is built uses neither, and so neither catch applies to it.

The table explains why the extension targets stock SQLite and why its capture
is the same as Turso's: stock SQLite can load a binary and Turso cannot, and
triggers work on both.

## What is not a host, and the rule the list obeys

The rule is short: a host must be SQLite-compatible, so that the store's SQL
and file runs unchanged, and it must give the capture a path - triggers at
the least. Everything else follows from those two conditions.

- An embedded store that does not speak SQL has neither the store's
  statements nor a trigger path, and is not a host.
- An embedded PostgreSQL that starts a server process breaks the condition the
  whole effort exists for, that there is no side process.
- A fork of SQLite qualifies on the rule and is then a question of upkeep.
  Turso's own README says of its C fork, libSQL, that the Rust rewrite
  "replaces libSQL as our intended direction", while both run in production.
- An encrypted build of SQLite qualifies on the rule. Encryption at rest is a
  separate question, and no source here takes a position on it.

**Derived**: the rule is the store's two dependencies stated as conditions.
No other engine was built or run here, so the list makes no claim about any
product's behaviour beyond the two quoted lines.

## Turso's maturity is part of the choice

Taking Turso means taking a pre-1.0 engine, and its own documentation says so
plainly. Its README at `v0.9.0-pre.6` states that it runs in production at
several organisations and, in the same answer, that "we have not yet reached
1.0", with some features explicitly marked experimental and independent
backups recommended until 1.0. The experimental list names encryption at rest,
full-text search and multi-process WAL coordination. Its compatibility
document adds a guarantee that bounds deployment: "We don't support mixed
SQLite and Turso in multi-process scenarios."

The node pins the engine exactly. `yt-core` and `yt-turso-load` both depend
on `turso = "=0.9.0-pre.6"`, a pre-release. On crates.io, on 2026-12-04, the
newest published version is `0.9.0-pre.8` and the newest stable one is
`0.8.4`, so the pin is neither the newest pre-release nor a stable release.
**Shipped**, as the manifest. An exact pin is the honest setting for a
pre-release dependency, and it is also an obligation: each move of the pin is
a change the application inherits.

## Configuration is rows in the file, as it is rows in the cluster

The title of the chapter is literal in one sense. An embedded node is
configured the way a cluster node is: by rows in a `yt_config` table inside
the database it serves - here, the application's own file. The store creates
`yt_config` with the cluster's key, `(module, name)`, beside `yt_outbox`,
`yt_position` and `yt_columns`. **Shipped**.

Module L holds the node's settings.

| Name | What it is |
|---|---|
| `upper` | the nodes of the cluster above, `http://host:port`, comma separated, tried in turn |
| `upper_root` | the cluster's root CA, `SHA256:` and 43 characters, as `ytctl --skv-status` prints it; another form is refused (`YT-E086`) |
| `cluster_db` | this database's name in the cluster above; default, the file's name without its extension |
| `key_dir` | where the node keeps its CA; default `~/.yt-lite/<uuid>` |
| `uuid` | the node's id, made at the first link and kept here |
| `lang` | the language of its messages: `en`, `ru`, `fr`, `de`, `zh` or `ja` |

`yt_link(upper, upper_root)` writes the two settings it is given and then
links; `yt_link()` links from the rows as they stand, and refuses with
`YT-E083` when `upper` is empty. **Shipped**, and the refusals are
**tested** (below).

Module A says which tables sync, one row per table, named as the cluster
names it, `schema.table`. Its value is the cluster's own per-table encoding,
the one `ytctl --encode-table-cfg` prints, where `no_up` keeps a table's
writes local and `no_down` keeps what comes down off it; empty means both
ways. A value the node cannot read is refused with `YT-E085` rather than
silently read as both ways. A table with no A row syncs in neither direction:
what comes down for it is not applied and its captured rows are not sent, and
both are counted. The SQLite-dialect store reads the A rows again on every
turn of the link, once a second; the service form reads a change within two
seconds. **Shipped**.

The cluster side of the same decision is Part 1 chapter 20's: a table reaches
a leaf only when it has an az rule, and the leaf is sent what the az of the
node it signed in through holds. Chapter 14 takes that rule.

Status is a query. `yt_info()` returns JSON: whether the file is `linked`,
`granted` and on `tls`, whether it is `caught_up`, how many outbox rows are
`waiting` for the cluster, the last `problem`, the counters `missed`,
`not_held`, `not_sent` and `not_synced`, the last failed batch from above as
`apply_error`, and the link's last 50 messages as `said`. An unlinked file
answers `"linked": false`. **Shipped**.

## Types: the column's own PostgreSQL type, not a fixed subset

A node in SQLite has to send values the cluster binds as PostgreSQL's own,
and SQLite's storage classes are only five: null, integer, real, text and
blob. The node does not reduce the cluster's types to those. Each column is
declared with its PostgreSQL type name - `int`, `bigint`, `text`,
`timestamptz` - which SQLite keeps as written, and the node reads the
declaration to decide both how a value travels and which PostgreSQL type id
goes with it, as the PostgreSQL extension sends it: an integer type as an
integer, a float as a float, a boolean as a boolean, anything else as text.
An unknown declaration travels as text with no type id. When `yt_migrate` or
`migrate_dir` has deployed the cluster's schema, each column's PostgreSQL type
is also recorded in `yt_columns`, and that record wins over the local
declaration. **Shipped**; the mapping and `yt_columns` are Part 2 chapter
16's subject.

The edges are where the two engines disagree, and each is handled as a rule.

- **Time.** A `timestamptz` is text, written as PostgreSQL writes it,
  `2026-11-13 18:00:00+00`.
- **Floats.** The capture writes a real in 17 significant digits, so a value
  goes up whole; a value that is not finite comes down as PostgreSQL's word
  for it, `NaN` or `Infinity`, because SQLite would store a NaN as null.
- **Bytes.** A `bytea` is a BLOB locally and `\x` hex text on the wire.
- **Refusal.** A value from above that does not read as its column's type -
  text where the column is an integer, bad hex for a `bytea` - refuses the
  whole batch with `YT-E081`, as PostgreSQL would refuse it, and the batch is
  tried again.
- **MySQL's form.** A `timestamptz` is `datetime(6)` in UTC there, going up
  with `+00`, and a boolean is `tinyint(1)`; chapter 15 carries it.

**Shipped** - `lite.rs` `kind`, `setup`, `value`; the type table and the
value conversions are **tested** by the unit tests named below.

## What a library-embedded node cannot do

The limits, as limits. Each one is a property of the built forms.

- **No schema change is followed.** SQLite has no DDL hook. After a schema
  change, `yt_setup` or `yt_migrate` runs again, or the triggers capture the
  old column list.
- **`INSERT OR REPLACE` goes up as an insert.** SQLite's documentation states
  that when `REPLACE` deletes a row to satisfy a constraint, "delete triggers
  fire if and only if recursive triggers are enabled", and Turso's
  compatibility document marks `PRAGMA recursive_triggers` unsupported. So the
  capture sees an insert of a key the cluster already holds, and the cluster
  refuses it on the key. The application writes an upsert, `ON CONFLICT DO
  UPDATE`.
- **No read-only guard.** A table that only comes down can still be written
  locally; nothing refuses the write.
- **A table needs a primary key** to be set up (`YT-E080`); a table that does
  not exist is refused with `YT-E079`.
- **A database in memory, or a temporary one, cannot link** (`YT-E082`): the
  link opens its own connection to the file, and there is no file.
- **`yt_link` is refused inside a transaction** (`YT-E084`): a rollback would
  take the settings and the node's uuid while the link runs.
- **The functions run only from SQL the operator writes.** The extension
  registers them with `SQLITE_DIRECTONLY`, which SQLite documents as
  "may only be invoked from top-level SQL, and cannot be used in VIEWs or
  TRIGGERs", so a schema cannot call `yt_setup` behind the application's back.
- **One writer.** WAL lets readers and the writer proceed together, but
  SQLite's documentation is explicit that "there can only be one writer at a
  time". `yt_link` switches the file to `journal_mode=WAL` when it can - a
  file whose connection is in a transaction keeps its mode - and the link's
  applies take the write lock with `BEGIN IMMEDIATE`. The node's own
  connection waits up to ten seconds for the lock; the application's
  connection needs a `busy_timeout` of its own, or its writes fail while an
  apply runs.
- **One database, one hop, nothing below.** A node serves one database; it is
  a leaf, and rows the cluster itself received over a link are not passed on
  to it. Chapter 15 owns the one-database limit and chapter 14 the leaf.

**Shipped**, each, from the two READMEs' limits and the store's source; the
refusal codes are **tested**.

## What is tested, and on which engine

The public checks run in `yt-cluster-lite`'s own CI. Three runs of commit
`90679c2`, all green, on 2026-12-05 (UTC), carry the evidence.

| Check | Engine | Run | Result |
|---|---|---|---|
| `tests/sqlite_ext.rs`, the extension loaded into a SQLite of the test's own, on a file, linked to a node above served in the same process: a row up, a row down and not back up, `yt_info`, a relink, `yt_unlink`; and every refusal by its code, including a call from a trigger | stock SQLite | `sqlite` workflow, run `47476675969` | 2 passed, 0 failed |
| `turso::tests`, 13 unit tests: capture, apply, rollback of a failed batch, types, non-finite floats, a dropped table, A rows, migration | Turso | `coverage` workflow, run `47476676017` | all passed |
| `tests/turso.rs`, an application on Turso linked to a node above in the same process | Turso | same run | 1 passed |
| `tests/link.rs`, `pg_live.rs`, `pg_service.rs`, `yt_lite_bin.rs` | PostgreSQL service | same run | 4, 1, 2 and 3 passed |
| `e2e/run.sh`, against three YT Cluster nodes from the published `dbinvent/yt:1.21` image: SQLite (`S1`) approved, on TLS, a row each way; Turso (`T1`) approved, on TLS, a load run and its two tables compared row for row on all three nodes | both, and the service | `e2e` workflow, run `47476676050` | 54 passed, 0 failed |

**Tested**, each, in the run named. Two details matter for reading the
table. The `turso` feature is not a default feature of `yt-core`, but the
workspace's `cargo test --workspace` builds `yt-turso-load`, which turns it
on, so the Turso tests run in the coverage and end-to-end workflows. And
`sqlite_ext.rs` skips itself without the built extension's path, which only
the `sqlite` workflow sets, so its pass counts there and nowhere else. The
end-to-end run also reports line coverage of the unit and end-to-end tests
together, 84.26%, against the workflow's gate of 80%.

The larger rig is in the nightly's public repository, `yt-cluster-lite/tests`.
`hier/85_lite.sh` puts a service-form node on a cluster and walks it through
approval, TLS, rows both ways, a restart and the A rows; `86_mixed.sh` runs it
beside a cluster mid-upgrade; `87_load.sh` joins three leaves, one by one, to
a three-node cluster under `pgbench` load, with `YX_LOAD_LEAF` set to `pg`,
`turso` or `sqlite`, then dumps and compares every table; `88_converge.sh`
runs `diff_data` across the cluster nodes afterwards. These scripts are
**shipped** and in no nightly log read for this chapter: the `hier` suite's
`run_all.sh` stops at `80_skv_link_tls.sh`, and the hier log of run
`20261204-133615` ends with "111 passed, 0 failed" over those scripts alone.
The release note of `yt-cluster-lite/tests` 1.21.8 records the SQLite leaf at "98
checks, as the pg and Turso leaves" - **asserted**, with no log behind it
here.

## Where the argument fails

**The capture is only as complete as the triggers.** A write that does not
fire them is not captured: a change made by a tool that drops or bypasses the
triggers, a column added and the table not set up again, and `INSERT OR
REPLACE` over an existing key. None of these is refused; each is not sent.

**A local write to a table that comes down goes nowhere.** There is no guard,
so the application can update a row it only receives. A table synced with
`yt_sync` has no capture triggers, so the write stays local until the next row
from above for that key overwrites it; a table whose A row says `no_up` keeps
the captured row and counts it. Nothing stops the write.

**One node is not a cluster.** A row the device commits exists only on the
device until the link relays it. There is no second copy at the edge and no
failover for it; what the cluster gives the row begins when it arrives.

**The outbox has no bound.** No cap exists in the store: rows wait in
`yt_outbox` until the cluster passes them, however long the device is
offline. Only passed rows are deleted, a day later. No source states what a
week offline does to the file.

**Turso is a pre-release, pinned.** The Turso form inherits every change of
the pin, and Turso's own experimental list includes the encryption at rest an
on-device store would want.

**The stock-SQLite column is documentation, not a run.** The hooks, the
session extension and their compile options are quoted from SQLite's pages.
Nothing here was built on them, so the table's left column says what SQLite
offers, not what was measured.

**There are no numbers.** `87_load.sh` is built to compare the three forms
under the same load, and no recorded run of it was read. No latency, no
throughput, no outbox growth figure exists for any embedded form.

## What follows

Chapter 14 takes the lite node's place in the topology: a leaf with no az of
its own, how it signs in and is approved, the proto split, and the capture as
a leaf property. Chapter 15 takes one topology across PostgreSQL, MySQL and
SQLite - the store of this chapter seen from the cluster's side - with the
one-database limit and the type mapping across each boundary. The sge files
`yt_migrate` deploys belong to Part 2, chapter 16 in particular.

What this chapter does not claim is as much a part of it. There is no queue
of conflicting writes at the edge, no compare-and-set against the cluster, no
table of rejected rows: a leaf writes only what the cluster lets its az
write, and nothing above takes part in its commit. A hook-based capture on
stock SQLite, a guard trigger for tables that only come down, and a bound on
the outbox are **not built**.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (`yt-cluster-lite`, MIT, at commit
`90679c2`):

- `yt-core/README.md` - the three forms, settings, Tables, `yt_info()`,
  Limits, Migrate then sync, Beside MySQL, Inside an application: Turso,
  Tests.
- `yt-sqlite/README.md` - Install, Use, Settings, Linking, Tables and names,
  Limits, Building, Tests; `sqlpkg.json`.
- `yt-core/src/lite.rs`, `turso.rs`, `leaf.rs`; `yt-sqlite/src/lib.rs`,
  `link.rs`; `yt-core/Cargo.toml`, `yt-sqlite/Cargo.toml`,
  `yt-turso-load/Cargo.toml`; `yt-core/locales/en.yml` for the codes.
- `ytpgc/src/yt_cluster.c` - the transaction and subtransaction callbacks.
- `.github/workflows/sqlite.yml`, `coverage.yml`, `e2e.yml`, and their runs
  `47476675969`, `47476676017` and `47476676050`; `yt-core/tests/sqlite_ext.rs`.

Public (`yt-cluster-lite/tests`, PolyForm Noncommercial): `hier/85_lite.sh`,
`86_mixed.sh`, `87_load.sh`, `88_converge.sh` headers, `hier/run_all.sh`,
`hier/yt-sqlite-load` header; `nightly/logs/20261204-133615/hier.log`;
`release-notes/1.21.8.md`.

Public (`rppd`): `rppd/Cargo.toml`, the `rppde` library name and the
`lib-embedded` feature.

Internal, read for mechanism and not reproduced: the `ytserv` manifest and
`main.rs`; the project's analysis of SQLite and Turso as a host for a node,
and its design of the open lite node.

External: Turso, `README.md` and `COMPAT.md` at tag `v0.9.0-pre.6`,
`core/translate/insert.rs` at the same tag, `testing/system/vtab.test`, and
the Rust binding's sources at that tag; crates.io, the `turso` crate's
versions (read 2026-12-04). SQLite documentation: "The pre-update hook",
"Commit and rollback notification callbacks", "Write-ahead log commit hook",
"The Session Extension", "The
ON CONFLICT Clause", "Write-Ahead Logging", and the function flags page for
`SQLITE_DIRECTONLY`.

Earlier chapters this one refers to: Part 1 chapters 11 (the capture on
PostgreSQL) and 20 (az rules); Part 2 chapter 16 (the mapping and
`yt_columns`); chapters 02 to 05 of this part (`rppd` in the node's process).

<!-- nav -->
*[&larr; 4.12 MPP: DataFusion against a declared topology](12-mpp-datafusion-against-a-declared-topology.md) &middot; [up: Part 4](00-part.md) &middot; [4.14 The lite node as a leaf AZ &rarr;](14-the-lite-node-as-a-leaf-az.md)*
<!-- /nav -->
