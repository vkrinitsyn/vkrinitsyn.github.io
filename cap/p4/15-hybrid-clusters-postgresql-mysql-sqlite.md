---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "15"
order: 415
title: "Hybrid clusters: PostgreSQL, MySQL, SQLite"
permalink: /cap/4/15-hybrid-clusters-postgresql-mysql-sqlite/
---

# 15. Hybrid clusters: PostgreSQL, MySQL, SQLite

> A YT Cluster can hold rows that live in MySQL, SQLite and Turso as well as
> in PostgreSQL, but not on equal terms: only PostgreSQL is ever a regular
> node, and every other engine joins as a leaf. So the honest form of "one
> topology, several engines" is one topology with several kinds of leaf, and
> this chapter publishes what each boundary between them gives up. It starts
> where the difference really is - who owns the commit - and then takes the
> crossing apart: how rows are taken on each engine, how types and names
> travel, what a table must have, how the schema arrives, why a node serves
> one database, and what one writer, or no single writer, costs on each
> engine. It closes with the MySQL design that is not built, the four
> contracts side by side, and what has been checked. The reader should finish
> able to put a MySQL or SQLite database under a cluster and say, engine by
> engine, what a row written there is worth and what nothing guards.

## The engine boundary is the commit, not the dialect

A dialect is the easy part of a hybrid cluster. Statements can be generated
for another engine, and Part 2 chapter 16 shows a schema crossing three of
them. What cannot be generated is a place in the commit.

On a regular node the `yt_cluster` extension takes part in every
transaction: its transaction callback asks the node's `ytserv` to prepare,
commit or roll back, so the cluster can refuse a commit before PostgreSQL
makes it (Part 1 chapters 11 and 14; chapter 13 lists the four hooks it uses).
On every lite form there is no such callback. The local commit is the
commit, and nothing above takes part in it; rows reach the cluster when the
relay runs (chapter 14). **Shipped** - `yt-core/README.md` section yt-lite,
"Commits"; `pg.rs` header.

That is the line this chapter is drawn along. A PostgreSQL database can sit
on either side of it: under a regular node it is a member, under `yt-lite` it
is a leaf whose commit nobody can refuse. MySQL, SQLite and Turso sit on one
side only. Everything below follows from which side an engine is on, more
than from which engine it is.

## Four forms of one node, one store trait

Chapter 14 listed the four forms. Read from the boundary, they are four
answers to one interface. `yt-core/src/db.rs` defines the store as a trait,
`Db`, of five calls: how many local batches wait, how far the cursor is, what
goes up after a position, a batch applied with its cursor in one
transaction, and the cluster's word that it holds everything through a
position. The link code calls nothing else. **Shipped** - `db.rs`.

| Form | Store behind `Db` | Its database |
|---|---|---|
| `yt-lite` | `pg.rs` | one database of a PostgreSQL instance, through the extension's socket |
| `yt-lite-mysql` | `lite.rs` over `mysql.rs` | the database the MySQL URL names |
| the library, feature `turso` | `lite.rs` over `turso.rs` | the application's Turso database |
| `yt`, the SQLite extension | `lite.rs` over the extension's connection | the SQLite file |
| none | the in-memory store | rows kept in memory |

Three of the forms are one store. `lite.rs` holds the store for the SQLite
dialect, and its `Dialect` enum has two values, `Sqlite` and `Mysql`; a
connection adapter only runs a statement, runs a batch and reads rows, and
says which dialect it speaks. MySQL is therefore not a separate port: it is
the same store with backtick quoting, `JSON_OBJECT` for `json_object`,
`START TRANSACTION` for `BEGIN IMMEDIATE` and `information_schema.COLUMNS` for
`pragma_table_info`. **Shipped** - `lite.rs` `Dialect`, `Conn`, `columns`;
`mysql.rs` header.

The MySQL form is built in the open repository, behind the `mysql` feature,
on `sqlx`, which is pure Rust. It is in no release yet: the `yt-core` crate
published on crates.io, 1.21.0, has no `mysql` feature, and the binaries the
`yt-cluster` deb carries include `yt-lite` and not `yt-lite-mysql`.
**Shipped** in the repository at commit `90679c2`; the release status from
crates.io (read 2026-12-04) and the nightly build log of run
`20261204-175924`. Its link settings are command-line options - `--uuid`,
`--upper`, `--cluster-db`, `--root`, `--key-dir`, `--migrate`, `--sync` -
rather than module L rows, and `--migrate <dir> --once` deploys the schema
and stops. **Shipped** - `main_mysql.rs` header.

## Capture is a trigger and an outbox everywhere except PostgreSQL

Chapter 14's capture table holds for all four forms: PostgreSQL captures in
the extension and guards the apply with `yt.node = 'local'`, the
SQLite-dialect forms capture by three triggers into `yt_outbox`. This section
adds what that table leaves out: how each engine's triggers decide what they
see.

On MySQL each trigger is one statement - MySQL's trigger body needs no
`BEGIN ... END` for one - and it ends in `FROM DUAL WHERE @yt_apply IS NULL`.
The node's apply sets `@yt_apply` on its own session before it starts and
clears it on every way out. MySQL's manual states that "user-defined
variables are session specific", so the application's sessions keep writing
captured rows while an apply runs. The same condition has a consequence the
README does not state: a session of the application that sets `@yt_apply`
itself writes nothing to the outbox. **Shipped** - `lite.rs` `setup`,
`apply_batch`; **derived** for the last sentence.

MySQL's triggers see a different set of writes from SQLite's, and its
manual names three that matter here.

- **`REPLACE`.** MySQL documents that a delete trigger activates "through
  `DELETE` and `REPLACE` statements", so a `REPLACE` over a present row goes
  up as a delete and an insert. SQLite's goes up as an insert alone, which
  the cluster refuses on the key (chapter 13).
- **`INSERT ... ON DUPLICATE KEY UPDATE`** fires an insert trigger, or the
  update triggers when the key was there, so it goes up as what it did.
- **Cascades and truncation.** "Cascaded foreign key actions do not activate
  triggers", and `TRUNCATE TABLE` does not either, "because they do not use
  `DELETE`". A row deleted by `ON DELETE CASCADE`, or by a truncation, on a
  MySQL leaf does not reach the outbox.

**Derived** from the capture triggers and MySQL 8.0's `CREATE TRIGGER` page.
No test of the MySQL form exercises any of the three.

## Types cross as PostgreSQL's, declared in the foreign engine's DDL

The rule is one for every form below PostgreSQL: a value goes up with the
PostgreSQL type id of its column, so the cluster binds it as one of its own,
and a value from above that does not read as its column's type refuses the
batch with `YT-E081`. Chapter 13 has the SQLite edges; Part 2 chapter 16
owns the mapping and `yt_columns`. What MySQL adds is a second vocabulary
read by the same function.

`lite.rs` `kind` reads a declared type and returns its kind and type id. It
takes MySQL's own names beside PostgreSQL's: `tinyint(1)` is a boolean, id
16; `tinyint` an `int2`; `mediumint` an `int4`; `datetime` a `timestamp`,
1114; `tinytext`, `mediumtext`, `longtext`, `enum` and `set` are `text`;
the blob words, `varbinary` and `binary` are `bytea`; `year` is an `int2`; an
`unsigned` integer is read as a signed one; a precision inside a name, as in
`timestamp(3) with time zone`, is taken out first. A migrated column's
PostgreSQL type in `yt_columns` wins over all of it. **Shipped** - `kind`,
`columns`; the type table is in the unit test
`mysqls_types_give_the_values_and_type_ids_postgresql_has`, which is in no
run read (below).

Time is where the engines disagree most. MySQL's `datetime` holds no zone,
so a `timestamptz` is a `datetime(6)` in UTC there: a captured value without
an offset goes up with `+00` appended, and a value from above is turned into
UTC with no zone before it is written. `utc_naive` does the arithmetic on the
civil date itself, offsets with minutes and a day boundary included. A
boolean comes down as `0` or `1`. **Shipped** - `up_value`, `down_value`,
`utc_naive`; unit test `a_timestamp_with_a_zone_is_utc_with_none`, in no run
read.

## Below PostgreSQL there are no schemas, so the schema name joins the table name

PostgreSQL names a table in three parts under its database; SQLite has no
schemas, and MySQL calls a database a schema. The lite store answers both
the same way. A cluster table `s.t` is one local table named `s.t` - a single
quoted identifier with a dot in it - and a table of `public` goes by `t`
alone. Back up, a local name with a dot is split at the first dot into schema
and table, and one without is `public`'s. Columns match by name.
**Shipped** - `lite.rs` `local_name`, `cluster_name`; **tested** by
`turso::tests::a_table_of_a_schema_is_named_with_it_here`, `coverage` run
`47476676017`, and end to end by the Turso leaf `T1` in `e2e` run
`47476676050`, whose `s_a.accounts` and `s_a.history` compare row for row
on all three cluster nodes.

On MySQL the dotted table lives inside the URL's database: the store reads
columns where `TABLE_SCHEMA = DATABASE()`. That is a different answer from
sge's own MySQL deploy, where a schema becomes a MySQL database. The lite
node's migration rewrites each schema of a file into `public` with dotted
table names before it deploys, so a leaf's tables stay in its one database.
**Shipped** - `columns`; `migrate.rs` `local_names`; `schema_guard`
`agent.md` section MySQL.

Two consequences follow, both **derived**. Distinct schemas above stay
distinct below: `s1.t` and `s2.t` are two local tables. And on MySQL the
joined name must fit the manual's limit of 64 characters for a table name,
dot included, which is shorter than PostgreSQL allows a schema and a table
together.

## A table with no primary key does not cross

A key is the one schema requirement every form holds absolutely in the up
direction. `setup` refuses a table without one with `YT-E080`, "a table whose
rows cross the link needs one", and a migration says such a table and does
not sync it. **Shipped** - `lite.rs` `setup`; `migrate.rs`; **tested**: the
Turso migration test asserts the note "no primary key", `coverage` run
`47476676017`.

Down, a keyless table is accepted and applied by every column of the old
row, one of the equal rows changed. Each engine finds that one row its own
way: PostgreSQL by `ctid`, SQLite and Turso by `rowid`, MySQL - which has
neither - by `<=>` on every column and `LIMIT 1`. **Shipped** - `pg.rs`,
`lite.rs` `statement_in`; **tested** for PostgreSQL and for Turso by a unit
test of each store that deletes one of two equal rows, both in `coverage`
run `47476676017`; the MySQL statement is asserted by
`a_row_comes_down_in_mysqls_sql`, in no run read.

An insert from above uses the key too. On SQLite it is
`ON CONFLICT (key) DO NOTHING`, so a batch sent twice inserts nothing. On
MySQL it is `INSERT ... SELECT ... WHERE NOT EXISTS` on the key, because
`ON DUPLICATE KEY` would take a conflict on any unique key for the key's and
drop the row unsaid. **Shipped** - `statement_in`.

## One schema, mapped at apply, with the custom SQL dropped

How the schema crosses is Part 2 chapter 16's subject and chapter 14 gave
the lite node's use of it: a `migrate` directory of sge's files, applied in
sge's order, recorded in `yt_migrations`, each table with a key set up. Two
things belong to the boundary.

First, the mapping runs on the lite node itself. `migrate_dir` reads each
YAML schema's `source`, takes `Mapping::builtin` from that vendor to the
node's own, which it reads from the server - `SELECT VERSION()` on MySQL -
and calls the mapping's `apply`, which either returns the schema for the
target with a note for each thing dropped, custom SQL included, or refuses
with every reason at once. A schema of the node's own vendor is deployed as
it is. The PostgreSQL service form refuses a schema whose `source` is not
PostgreSQL's. **Shipped** - `migrate.rs` `migrate_dir`, `migrate_pg`;
`mysql.rs` `Target`.

Second, the transaction around a file differs by engine. On the PostgreSQL
service each file and its `yt_migrations` row commit in one transaction. On
MySQL the MySQL deploy runs statement by statement, and MySQL's manual says
DDL statements "implicitly end any transaction active in the current
session", so a file that fails part way leaves the statements before it in
place. **Shipped** - `migrate_pg`; `schema_guard` `agent.md` section MySQL;
Part 2 chapter 16 owns the consequence.

## One database per node, and why that limit is the line to the full version

Every form serves one database, and the boundary takes a different shape on
each engine. An embedded form has one file by construction. The MySQL form
has the URL's database. The PostgreSQL service is the only one where the
limit is real, because an instance holds several databases and one `yt-lite`
serves one of them.

There the limit is a refusal, not a filter. A row the extension sends from
another database is refused at `modify`, the statement fails, and the client
reads `0A000: YT-E056 YT lite serves one database (appdb); several databases
per instance need the full version`. A feature of the full version - a
document merged path by path, `yt_merge`, `yt_llm_query` - is refused the
same way with `YT-E057`. **Shipped** - `service.rs` `modify`; `pg.rs`
`one_database`, `full_version`; `locales/en.yml`; **tested** by
`pg::tests::a_row_that_does_not_fit_here_is_refused`, `coverage` run
`47476676017`.

The reasons the limit holds are engine facts more than policy.

- **One name.** The cluster keys a table's configuration by database,
  schema and table, and a lite node sends every row under one database name,
  `cluster_db`.
- **One service per instance.** The extension finds its node at the socket
  `.s.YT.<port>`, named after the instance's port, and a pid file keeps a
  second node off it, so a second database cannot have a `yt-lite` of its
  own.
- **One database per trigger.** SQLite's manual: "the table to be modified
  or queried must exist in the same database as the table or view to which
  the trigger is attached", for any trigger not `TEMP`. An attached
  database would need an outbox and cursor of its own.
- **One atomic commit.** The outbox, the cursor and the rows must commit
  together, and SQLite's manual makes transactions across attached databases
  atomic only when "the journal_mode is not WAL". `yt_link` puts the file in
  WAL.

**Shipped** for the first two (`yt-core/README.md` section yt-lite); the
SQLite two are quoted from SQLite's pages, and the cluster's key is from the
project's design of the lite node, read for mechanism.

What holds the line is a stub, not a lock. The lite node's version of the
replaceable store admits one database; the cluster's version is the
database registry, which is not in the public tree. Anyone with the open
code can patch the stub, and what keeps the line is that the registry and
the combined configuration stay in the full version. Rows that come down for
another database of the cluster are not refused on a leaf: they are skipped
and counted in `rows_not_held_here`. **Shipped** - `pg.rs` and `lite.rs`
headers; the stub's place from the same design, read for mechanism.

## What the single writer costs, engine by engine

SQLite and Turso have one writer, PostgreSQL and MySQL have many, and the
lite store leans on the difference in a place no README names.

**SQLite and Turso.** `yt_link` switches the file to WAL so the application
reads while the link writes; the apply takes the write lock with
`BEGIN IMMEDIATE`, and the application needs its own `busy_timeout` or its
writes fail while an apply runs (chapter 13). The price buys order: with one
writer, an outbox row's id is taken inside the only open write transaction,
so ids commit in the order they were taken, and the loop guard can delete
"every outbox row above the id it noted" knowing they are its own.
**Shipped** - `lite.rs` header, `apply_in`; `yt-sqlite/README.md` section
Tables and names.

**PostgreSQL.** The service takes a transaction's position at its prepare,
under a row lock, so two transactions on one row go up in the order the
database committed them, and an end that never came is settled by
`pg_xact_status` (chapter 14). **Shipped** - `pg.rs` header.

**MySQL.** There is no single writer and no lock taken by the apply: it
opens with `START TRANSACTION`, the application's sessions go on writing,
and the loop guard is the session variable rather than a deleted id range.
The outbox's position is still its id, and what goes up is read as
`WHERE id > ?` in id order. InnoDB assigns an `AUTO_INCREMENT` value "one at
a time as each row is processed", and MySQL 8.0's default lock mode
interleaves allocation across concurrent statements, so an id is taken at
insert and not at commit. Nothing in the store waits for a smaller id whose
transaction is still open. If one session takes id 10, another takes id 11
and commits first, and the relay reads and the cluster passes 11, then row
10 commits below the passed position and is marked passed without being
sent. **Derived** from `lite.rs` `collect` and `passed` and from MySQL 8.0's
"AUTO_INCREMENT Handling in InnoDB"; no test exercises concurrent writers
on the MySQL form, so the window is stated, not measured.

DDL adds a smaller window of the same kind. `setup` on MySQL drops and
creates each trigger as separate statements, and each one commits by
itself, so a write to the table between a `DROP TRIGGER` and its
`CREATE TRIGGER` is not captured. **Derived** from `setup` and the manual's
implicit-commit list, which names both statements.

## What no engine boundary carries: conflicts, a second hop, a read-only guard

Three absences hold on every form, and chapters 13 and 14 state each one;
here they are as properties of the boundary.

- **No conflict handling.** The design is one writing az per table, with
  what a leaf receives read-only. Nothing compares two leaves' rows for one
  table, on one engine or across two. Chapter 14 has the case.
- **One hop.** Rows a cluster itself took over a link are not in the log
  its leaves are fed from, so a MySQL leaf and a SQLite leaf of one cluster
  never see each other's rows, and the cluster sends each leaf every routed
  table of its az, in every database, with nothing filtering at the source.
  **Shipped** - `yt-core/README.md` section Limits; `pg.rs` header.
- **No read-only guard.** A local write to a table that only comes down is
  accepted on every form. The guard trigger is **not built**.

One absence is new at the engine boundary. A row whose value is a document
merged path by path - Part 4 chapter 17's commuting patch - cannot be
applied below the full version: both stores refuse it with `YT-E057`, and a
refused batch is refused whole and comes again, with the cursor where it
was. **Shipped** - `lite.rs` `value`, `pg.rs`; **derived** for the cursor
standing at that batch.

## MySQL under a regular node is a different design, and it is not built

`yt-lite-mysql` puts MySQL under a leaf. MySQL as a regular node's own
database - a member whose commit the cluster can refuse - is a separate
design, and nothing of it is built.

The design follows from section one. A trigger with a user-defined function
sees rows but no commit, so it could not hold MySQL's commit for the
cluster's answer. The design's capture is a MySQL server plugin, `ytmyc`,
beside `ytpgc`: a transaction observer whose `before_commit` reads the
transaction's rows from its binlog cache, with `binlog_format=ROW`, and asks
the node's `ytserv` as the PostgreSQL extension does. It would be C++,
against MySQL's plugin API, with MariaDB a separate matter; its binary would
carry MySQL's GPL-2.0 because a server plugin is a derivative of the server,
and nothing else in the packages would change license. The C both
extensions need - the protobuf-c protos and the unix-socket transport -
would move out of `ytpgc` into one shared directory. And the cluster's apply
path writes PostgreSQL's SQL today, so a member on MySQL would need a MySQL
dialect and driver there too. **Design**, from the project's list of ideas;
no plugin, no shared C directory and no MySQL apply path exist.

## The four contracts, side by side

**Derived** from the sections above and chapters 13 and 14.

| | full node, PostgreSQL | `yt-lite`, PostgreSQL | `yt-lite-mysql` | SQLite, Turso |
|---|---|---|---|---|
| what captures a row | the extension | the extension, over the socket | three triggers into `yt_outbox` | three triggers into `yt_outbox` |
| what the local commit means | nothing until the cluster agrees | final | final | final |
| can the cluster refuse it | yes | no | no | no |
| loop guard on apply | `yt.node = 'local'` | `yt.node = 'local'` | `@yt_apply` on the session | outbox rows above a noted id deleted |
| order of what goes up | the cluster's positions | commit order, positions taken at prepare | outbox id order, not commit order | outbox id order, one writer |
| how types travel | PostgreSQL's own | the extension's up; cast to the local column down | PostgreSQL ids; `datetime(6)` in UTC | PostgreSQL ids from the declaration |
| how names travel | as they are | as they are | `s.t` inside the URL's database | `s.t` as one quoted name |
| a keyless table down | the cluster's apply | by `ctid` | `<=>` and `LIMIT 1` | by `rowid` |
| down-tables guarded | n/a | no | no | no |
| schema arrives by | the cluster's sge | `migrate`, as written | `--migrate`, mapped | `migrate_dir`, `yt_migrate`, mapped |
| conflict across a link | n/a | none | none | none |
| status | tested (Part 1) | tested | shipped, in no release, untested | tested |

## Status: tested, run by hand, and not covered

**Tested**, in the open repository's CI on commit `90679c2`, all green on
2026-12-05: the PostgreSQL service by `pg_live.rs`, `pg_service.rs`,
`yt_lite_bin.rs` and the unit tests above, `coverage` run `47476676017`;
Turso by 13 unit tests and `tests/turso.rs` in the same run; SQLite by
`tests/sqlite_ext.rs`, `sqlite` run `47476675969`; and all three as leaves of
a three-node cluster of the published `dbinvent/yt:1.21` image, `e2e` run
`47476676050`, 54 passed, 0 failed, the SQLite file as `S1` and the Turso
application as `T1`. Chapter 13 has the run table.

**Not covered: the MySQL form.** Its tests are compiled only with the
`mysql` feature, and the CI's `cargo test --workspace` never turns it on:
the word `mysql` appears in none of the three run logs. Its three unit
tests - the type table, the UTC conversion, the SQL of a row coming down -
need no server and ran in no log read. Its live test,
`on_mysql_a_migration_syncs_up_and_down`, is `#[ignore]`d unless
`YT_MYSQL_URL` names a server; no recorded run of it was found. No
end-to-end leaf on MySQL exists in the repository's `e2e/run.sh` or in
`yt-cluster-lite/tests`. **Shipped**, every one of them, and no more.

**Run on demand.** `yt-cluster-lite/tests` holds `hier/85_lite.sh`, which
asserts L1 to L9 for a PostgreSQL leaf, and `hier/87_load.sh`, which joins
pg, Turso or SQLite leaves to a cluster under `pgbench` and compares six
dumps. Neither is in `hier/run_all.sh`, whose sequence ends at
`80_skv_link_tls.sh`, so none of the nightly runs read for this chapter -
`20261204-175924`, `20261204-133615`, `20261204-080407`, `20261204-050027` -
runs them. The release note of `yt-cluster-lite/tests` 1.21.8 records 98 checks
per leaf kind - **asserted**, with no log behind it here.

**Not covered anywhere:** two leaves on different engines writing one
table; concurrent writers on a MySQL leaf; a cascade or truncation on one.

## Where the argument fails

**The topology is one engine with several kinds of leaf.** Only PostgreSQL
can be a regular node. A MySQL, SQLite or Turso database never takes part in
a commit level, a quorum, an election or a party, so Part 1's guarantees
reach those rows only after they arrive.

**The MySQL form can lose a row under concurrent writers.** Its position is
an id taken at insert, read and passed in id order, and nothing waits for an
open transaction holding a smaller id. A cascade or a truncation on MySQL is
not captured at all. Neither is refused; each is not sent.

**The MySQL form is the least checked.** It is in no release, its tests run
in no CI, and its one live test has no recorded run.

**The one-database line is a stub.** It is held by what the public tree
does not contain, not by anything that stops a patch.

**There are no numbers.** No source measures latency, throughput or
catch-up for any form below PostgreSQL, and the rig built to compare them,
`87_load.sh`, has no run read here.

## What follows

Chapter 16 is the theory a boundary with two writers would need and does
not have: patches that commute when they are disjoint and are refused when
they are not. Chapter 17 builds documents on it, and this chapter has shown
where such a document stops - at the leaf, with `YT-E057`. Part 2 chapter 16
keeps the mapping matrix this chapter only used, and Part 1's commit levels
stay where they were: on the tables of a full node, never on a leaf.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (`yt-cluster-lite`, MIT, at commit
`90679c2`):

- `yt-core/README.md` - yt-lite, Limits, Migrate then sync, Beside MySQL,
  Inside an application: Turso, Tests; `yt-sqlite/README.md` - Tables and
  names, Limits; `README.md` - Modules; `agent.md`.
- `yt-core/src/db.rs`, `lite.rs`, `mysql.rs`, `main_mysql.rs`,
  `mysql_test.rs`, `migrate.rs`, `pg.rs`, `service.rs`, `turso.rs` (tests);
  `yt-core/Cargo.toml`; `yt-core/locales/en.yml`.
- CI runs `coverage` `47476676017`, `e2e` `47476676050` and `sqlite`
  `47476675969`, 2026-12-05; `.github/workflows/`.
- crates.io, `yt-core` versions and features (read 2026-12-04).

Public (`schema_guard_tokio`): `agent.md` - Features, MySQL, Source and
mapping.

Public (`yt-cluster-lite/tests`, PolyForm Noncommercial): `hier/85_lite.sh`,
`87_load.sh` headers, `hier/run_all.sh`; nightly runs `20261204-175924`,
`20261204-133615`, `20261204-080407`, `20261204-050027`, with the build log
of the first; `release-notes/1.21.8.md`.

Internal, read for mechanism and not reproduced: the project's design of the
open lite node (its one-database limit and the reasons for it) and its list
of ideas (MySQL under a regular node).

External: MySQL 8.0 Reference Manual - "CREATE TRIGGER Statement", "Trigger
Syntax and Examples", "Statements That Cause an Implicit Commit",
"AUTO_INCREMENT Handling in InnoDB", "User-Defined Variables", "Identifier
Length Limits", "REPLACE Statement". SQLite documentation - "CREATE
TRIGGER", "ATTACH DATABASE".

Earlier chapters this one refers to: Part 1 chapters 11 and 14; Part 2
chapter 16; chapters 13, 14, 16 and 17 of this part.

<!-- nav -->
*[&larr; 4.14 The lite node as a leaf AZ](14-the-lite-node-as-a-leaf-az.md) &middot; [up: Part 4](00-part.md) &middot; [4.16 Commuting patches: the row change that blocks nobody &rarr;](16-commuting-patches-the-row-change-that-blocks-nobody.md)*
<!-- /nav -->
