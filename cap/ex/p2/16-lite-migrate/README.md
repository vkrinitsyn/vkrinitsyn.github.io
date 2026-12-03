# 16-lite-migrate - the cluster's schema in an engine the cluster does not run

**Class: Illustrative** - not run for the book, so no output is shown. The
authoring machine has no lite node, no cluster, no MySQL server and no built
`yt-sqlite` extension. Everything described below is an assertion of a named
test or a sentence of a module header, cited in each case, and the two files in
`migrations/` are the schema and the script of one of those tests, lifted
verbatim. The test needs no server, but it compiles only with the `turso`
feature, and the project's coverage run builds the default ones, so it is not
Verified either.
**Requires:** one of four things, depending on which form you want. For
`yt_migrate(dir)`, the `yt-sqlite` extension built with the `lite-migrate`
feature and SQLite 3.34.1 or later, and *nothing else* - no cluster, no link,
no service. For `yt-lite-mysql --migrate ... --once`, that binary and a MySQL
database of its own. For `yt-lite`, a PostgreSQL with the cluster extension
installed, served over its unix socket, and the `migrate` setting in a `--file`
line or a module-L config row - there is no `--migrate` flag on that binary and
no `--once`. For the Turso form, a Rust application. `read.sql` needs only
`sqlite3` and a database a migration has already run on.

**Chapter:** 2.16, *One schema, several engines*
**Supports:** the section *The first consumer is a leaf node with the cluster's
schema in its own engine* - that the mapping is not a portability feature
looking for a use, that each file is recorded by its MD5 so a second run does
nothing and a changed script is refused, and that each column's PostgreSQL type
is kept so a value written locally goes up with the type the cluster has.

## What it shows

A directory of two files, which are the cluster's schemas - which is to say
PostgreSQL's - deployed into a database the cluster does not run, and the four
tables the node then holds.

`migrations/S1__accounts.yaml` declares two tables on purpose. `s_app.accounts`
has a primary key and is set up to sync; `s_app.notes` has none, and is
reported and *not* synced rather than silently half-joining the cluster.
`migrations/V1_1__seed.sql` is a versioned script in the node's own SQL,
because the conversion reaches the YAML schemas of a directory and not the
scripts beside them.

### The four forms of one migration

All **shipped**, `yt-cluster-lite/yt-core/README.md` *Migrate, then sync* and
`yt-sqlite/README.md`:

| form | how the directory is named | needs |
|---|---|---|
| `yt-lite` beside one PostgreSQL | the `migrate` **setting**: a `--file` line or a module-L config row | a PostgreSQL with the extension |
| `yt-lite-mysql` | `--migrate <dir>`, with `--once` for the schema alone | a MySQL database |
| the SQLite extension | `SELECT yt_migrate('./migrations')` | the extension, nothing else |
| inside an application, on Turso | `store.migrate_dir(&store, dir)` | a Rust application |

The third row is the useful one for a reader with nothing: one loadable
extension, one SQL call, no service and no cluster. The first row is the one a
reader will get wrong, because the other three take a flag or an argument and
`yt-lite` takes a setting; its own usage text says so under *Settings*.

**On the PostgreSQL form no mapping runs at all.** The schemas are the
cluster's, the node's database is PostgreSQL, so `for_target`'s vendor
comparison returns the schema untouched, nothing is noted, and `yt_columns` is
not written - the insert is inside `if from.vendor != to.vendor`. **Shipped**,
`yt-cluster-lite/yt-core/src/migrate.rs`. Running form 3 of `run.sh` beside
form 1 is the clearest demonstration in this directory that the conversion is
for the target alone.

### What the node holds afterwards

Four tables, made by `Lite::open` on either dialect. **Shipped**,
`yt-cluster-lite/yt-core/src/lite.rs`, which carries the DDL twice - SQLite's
types and MySQL's:

| table | columns | what it is for |
|---|---|---|
| `yt_migrations` | `name` (key), `checksum` | one row a file, the MD5 as base64, as sge writes it |
| `yt_columns` | `tbl`, `col` (key together), `pg` | the PostgreSQL type each local column had in the cluster's schema |
| `yt_config` | `name`, `module` (key together), `value` | module `A` a synced table, module `L` the settings |
| `yt_outbox` | `id`, `tbl`, `action`, `old`, `new`, `passed_at` | the captured rows waiting to go up |

`read.sql` reads the first three and the capture triggers, in that order. **No
output of it is shown**, and the queries are written so that a reader who runs
them learns the shape without being told a row count first.

### `yt_columns`, which is why the mapping had to exist

This is the part of the chapter that explains the rest of it. A lite node
writes rows into its own engine and sends them up to a cluster whose columns
are PostgreSQL's. If the node sent the type its own engine inferred, an
`integer` key would arrive as a four-byte integer where the cluster has `int8`,
and a `tinyint(1)` would arrive as a small number where the cluster has `bool`.

So the migration keeps the PostgreSQL type of every column, per local table and
column, and the node binds a value with the cluster's type id rather than the
local one. `a_migration_deploys_the_clusters_schema_and_syncs_its_tables`
asserts it on the row it writes after the migration, by type id. **Tested**,
behind the `turso` feature:

| the column | declared | the type id asserted | PostgreSQL's type of that id |
|---|---|---|---|
| `id` | `bigserial` | 20 | `int8` |
| `name` | `varchar(80)` | 1043 | `varchar` |
| `at` | `timestamptz` | 1184 | `timestamptz` |

with the test's own comment on the assertion: *the cluster's types, not
SQLite's*. In the local database all three are something else - `integer`,
`text` and `text` after the `postgres-sqlite` mapping - and `ex/p2/16-types/`
has those cells.

**Derived**, and worth saying plainly: `yt_columns` holds the type's *name* as
the schema declared it, a text column, and the id is resolved when a captured
row is collected. So the three numbers above are the assertion's, not the
table's contents, and `read.sql` query 2 shows the names.

### What else the same test settles

All **tested**, same test, same feature:

- **The file order is sge's.** `S1__accounts.yaml` then `V1_1__seed.sql`,
  asserted as a list of the names that ran.
- **The keyless table is named in the report.** A note containing `s_app.notes:
  no primary key`, and `synced` holding `s_app.accounts` alone.
- **The seed's row is not captured.** `V1_1__seed.sql` runs before the capture
  triggers are made, so after it and one ordinary insert the outbox holds
  **one** item, not two. That ordering is the one detail in this directory
  worth knowing before writing a seed of your own, and it is asserted rather
  than described.
- **A second run does nothing.** Both `ran` and `synced` come back empty.
- **A versioned script changed after it ran is refused.** The seed is rewritten
  and the next run fails with a message containing `changed after it ran`, as
  sge refuses it.

And beside it, `a_files_md5_is_sges` checks the checksum function against RFC
1321's own three examples, so the history's keys are MD5 and interoperable
rather than something of this project's own. **Tested** - and behind the same
feature, because the whole `turso` module is (`yt-core/src/lib.rs`), so even
the arithmetic is outside the unattended run.

### The names, which are not a detail

A table of schema `s` is the local table named `s.t`, quoted, because SQLite
has no schemas and MySQL's databases are not PostgreSQL's schemas; a table of
`public` is named by its table alone. **Shipped**, `yt-core/src/lite.rs` and
the README's *Names* for both forms. That is why `V1_1__seed.sql` writes to
`"s_app.accounts"` with the quotes, and why a script ported from the cluster's
own SQL will not run here unchanged even when its dialect would.

### The MySQL twin, and what it adds

`on_mysql_a_migration_syncs_up_and_down` in `yt-core/src/mysql_test.rs` is the
same subject on a MySQL store and adds a round trip down again: a row written
on the node goes up, and what comes down is applied there. It needs a server
and is ignored unless `YT_MYSQL_URL` is given. **Tested**, with both caveats.
Three of its siblings in that file need no server and run with the `mysql`
feature: that MySQL's types give the values and type ids PostgreSQL has, that a
`timestamp` with a zone is UTC with none, and that a row comes down in MySQL's
own SQL.

## How to run it

The smallest form, which needs no cluster and no service:

```sh
cd yt-cluster-lite/yt-sqlite && cargo build --release --features lite-migrate
YT_EXT=../yt-cluster-lite/target/release/yt sh run.sh
sqlite3 app.db ".read read.sql"
```

The other three, each gated on its own variable, and the assertions:

```sh
YT_MYSQL_URL=mysql://user:pw@host:3306/app sh run.sh
YT_PG_URL=postgresql://postgres@localhost/appdb?host=/var/run/postgresql sh run.sh
cd yt-cluster-lite && cargo test --features turso \
    a_migration_deploys_the_clusters_schema_and_syncs_its_tables
cd yt-cluster-lite && cargo test --features turso a_files_md5_is_sges
cd yt-cluster-lite && YT_MYSQL_URL=mysql://user:pw@host/db cargo test --features mysql \
    --lib on_mysql_a_migration_syncs_up_and_down -- --ignored
rm -f app.db lite.cfg
```

`run.sh` prints each command before running it and its exit code after, and
skips each form with a message when its variable is unset. Form 3 starts a
service rather than returning, because `yt-lite` has no `--once`.

## What to look for when it is run

- **Two lines from the first `yt_migrate`, and nothing from the second.** One a
  file, in sge's order. An empty answer is how the call says nothing changed.
- **A note naming `s_app.notes` and no primary key.** The keyless table is the
  one a reader is likeliest to add by accident, and the report is the only
  place it is mentioned.
- **`yt_config` module `A` holds one row, for `s_app.accounts`.** Not two.
- **Three capture triggers on `s_app.accounts`, and none on `s_app.notes`.**
  Query 4 of `read.sql`.
- **`yt_outbox` empty before the insert of query 6 and holding one row after
  it.** If it holds a row before, the seed was captured and the ordering above
  has changed.
- **`yt_columns` naming PostgreSQL's types, not the local engine's.**
  `bigserial` or `int8` against `id`, not `integer`. This is the row that makes
  the cluster's binding right.
- **`sqlite_schema` naming the tables with their schema in front.**
  `s_app.accounts`, quoted, not `accounts`.
- **On the PostgreSQL form, `yt_columns` empty and no note at all.** Same
  directory, same node software, and the mapping did not run because it had
  nothing to do.
- **A second `yt_migrate` after editing `V1_1__seed.sql`: refused.** With
  `changed after it ran`. Editing `S1__accounts.yaml` instead is *not* refused
  - a schema is applied again when it changed, which is the asymmetry chapter
  03 owns.

## What it cannot show

- **No cluster, so nothing actually goes up.** Every form above stops at the
  node's own database. The outbox holds the row; whether the cluster above
  accepts it, binds it with the id from `yt_columns` and passes it is the link,
  and the link needs a cluster, a CA approved on its leader and a term. Part 4
  chapter 14 is that node.
- **Nothing about a schema change arriving from the cluster, because it does
  not.** An earlier analysis of SQLite as a host for a cluster node proposed
  that schema changes would come down through the pull the way rows do. That
  document is **design**, dated 2026-11-12 and headed as analysis with no code
  written, and what was built does the opposite: the application owns its
  schema and runs the migration again, or `yt_setup` again, after a change.
  SQLite has no DDL hook and no `TRUNCATE`, two of the places the PostgreSQL
  extension takes its notifications from, so nothing can notice for it.
- **No cluster-level sge.** A lite node has none; there is no roll, no request
  row, no leader last. Chapters 13 and 14 own that, and none of it travels with
  the mapping.
- **No measurement.** Nothing here times the migration or the capture, and
  nothing published does.
- **The MySQL form's own conversions are only half here.** A `timestamptz` is a
  `datetime(6)` in UTC on that node and goes up with `+00`; a boolean is a
  `tinyint(1)`. Those are asserted by tests that need the `mysql` feature, and
  the round trip needs a server.
- **Not Verified, and the reason is specific.** The test behind most of this
  needs no server - it runs on an in-memory Turso database - but it compiles
  only with the `turso` feature, and `yt-core`'s default feature is `service`,
  which the coverage run builds. So the strongest evidence in this directory is
  a test that a reader can run in seconds and that no unattended run executes.
  The chapter says the same thing about the whole of its end-to-end evidence.

## Source

`yt-cluster-lite/yt-core/src/migrate.rs`, module header dated 2026-11-19 and
read entire: the file kinds and their order, `yt_migrations` with its MD5 and
what a changed file does, the cross-database paragraph with `yt_columns` and
the custom SQL left out, the naming rule, the sync of each table with a primary
key and the note for one without, and scripts running in the database's own
SQL. Its `migrate_dir` loop for the mapping being skipped when the vendors
match, for `yt_columns` being written only when they differ, for the `refused
for <target>:` wrapper with the file name first, and for `migrate_pg`, the
PostgreSQL form. `checksum` for the MD5 as base64.

`yt-cluster-lite/yt-core/src/turso.rs` for
`a_migration_deploys_the_clusters_schema_and_syncs_its_tables` - the schema and
the script `migrations/` lifts, the file order, the keyless table's note, the
uncaptured seed, the three type ids with the test's own comment, the second run
and the refused script - and for `a_files_md5_is_sges` with RFC 1321's
examples. `yt-cluster-lite/yt-core/src/lite.rs` for the DDL of the four tables
in both dialects, for the naming rule, and for the type looked up from
`yt_columns` when a row is collected.
`yt-cluster-lite/yt-core/src/mysql_test.rs` for the MySQL twin and its three
server-free siblings.

`yt-cluster-lite/yt-core/Cargo.toml`'s `[features]` - `default = ["service"]`,
`turso`, `lite-migrate`, `mysql` - and `.github/workflows/coverage.yml` for
which of them the unattended run builds. `yt-cluster-lite/yt-core/README.md`,
*Migrate, then sync*, with *Beside MySQL* and *Inside an application: Turso*
for the three forms and their types and names; `yt-core/locales/en.yml`,
`lite-usage-settings`, for `migrate` being a setting rather than a flag.
`yt-cluster-lite/yt-sqlite/README.md` for `yt_migrate(dir)` in the function
table, for the load line and for the version of SQLite it needs.

`yt-cluster/yt-lite.md`, a plan of 2026-11-12 with an applied section of
2026-11-13, for the leaf with one writing az per table, no cluster-level sge,
no DDL hook and no `TRUNCATE`. `yt-cluster/sqlite.md`, headed *Analysis only,
2026-11-12. No code written*, for the proposal that schema changes would reach
a lite node through the pull.

Chapter 2.16 for the argument and Part 4 chapter 14 for the node.
`ex/p2/16-types/` for the cells behind the local types,
`ex/p2/16-source-field/` for the field that makes this a cross-vendor apply,
and `ex/p2/16-refusals/` for what the custom SQL left out looks like when it is
a refusal instead of a note.
