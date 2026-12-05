---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "16"
order: 216
title: "One schema, several engines"
permalink: /cap/2/16-one-schema-several-engines/
---

# 16. One schema, several engines

> One YAML schema reaches PostgreSQL, MySQL and SQLite, and the portability is
> not in the file: it is a conversion performed on apply, for the target alone,
> out of six data files that refuse whatever they cannot name. This chapter
> settles what a reader writes - one `source` field - and what then happens to a
> type, a default, an index, a trigger and a row of dictionary data at the
> boundary. It refuses three readings of the same sentence: that a migration
> directory is portable, when the `.sql` scripts in it are each database's own;
> that one declaration buys one set of guarantees, when MySQL commits every DDL
> statement by itself; and that any of this is measured. No published document
> gives a timing or a size, so this chapter measures nothing.

## The claim, and what would falsify it

Chapter 04 settles the declarative schema: one YAML file, no changeset chain, no
version required. The file is vendor-neutral in shape - `database:`, `tables:`,
a column's `name`, `type`, `defaultValue`, `constraint`, `index` - and every
schema written by hand in this system is PostgreSQL's. It says so by omission: a
schema with no `source` field is taken as PostgreSQL's, because every schema
written before the field existed was.

So portability is not a property of the format but work done at apply time, and
the contract a reader writes is one field beside `database:` - `source:
postgres.16`, `mysql.8.0`, `sqlite`, the vendor's own version, a major or more
parts. A snapshot writes it, so a schema read back out of a database carries the
vendor that wrote it. Applied to another vendor's database the schema goes
through a mapping first; applied to its own it is applied as it is. Of a side's
version cases the newest at or below the server's version applies: `mysql.8`
covers 8.4 and 9.1, `mysql.5` covers 5.7, `mysql.4` takes none. A newer server
takes what an older one takes - backward compatibility inside a vendor's major
line is the one assumption a reader accepts on trust, and it is why six files
with a few version cases stand in for every pair of every version. **Shipped**,
`schema_guard_tokio` 2.4.0, 2026-11-19.

What would falsify the claim: a type written as the target's when the target
cannot hold what it held, with nothing said; or a conversion a reader cannot
predict from a file they can read. Neither happens, and the middle of this
chapter is why. What does hold against the sentence rather than the mechanism is
that the scripts beside the schema need a hand port, taken up with the two
binaries below.

*Example: `ex/p2/16-source-field/`.*

## The conversion runs for the target, and never for a schema's own vendor

A PostgreSQL dump applied to PostgreSQL is applied as it is: nothing mapped. The
same vendor maps nothing, stated that way in the tool's own description of the
feature, so a PostgreSQL deploy never enters the mapping at all - which is what
keeps this from being a translation layer standing in front of everybody's
schema work.

What the conversion rewrites is the schema in memory on its way to the deploy,
not the file on disk; the mapped schema's own `source` is set to the target, so
the schema MySQL is handed says `mysql.8.0`.

<figure>
<img src="/cap/img/p2-16-apply-time-fork.svg" alt="one YAML file on disk and three apply paths, only two of which enter the mapping">
<figcaption><b>Figure 2.16.1.</b>
Portability is not in the file: one schema on disk, applied three ways. The
PostgreSQL path never enters the mapping and nothing is noted; the other two
pass through one data file each, come out with `source` set to the target, and
carry a note for every loss. The file on disk is unchanged by all three.
</figcaption>
</figure>

A test over the crate's own sample schemas asserts all three halves of the rule:
each sample is PostgreSQL's by omission, each is unchanged when the target is
PostgreSQL, and no note is produced. It needs the SQLite feature to compile, and
the two cells of the `ci.yml` matrix do not enable it; a second workflow,
`e2e.yml`, builds `--features slog,sqlite,mysql` on every push and nightly, so
it is reached unattended after all.

## A mapping is six data files, and what they do not name is refused

A mapping is a data file, one for each ordered pair of vendors, six built in:
`postgres-mysql`, `postgres-sqlite`, `sqlite-postgres`, `sqlite-mysql`,
`mysql-postgres`, `mysql-sqlite`. Each names its `from` and its `to`, a
`default` block that holds for every version of both, and `versions` cases
consulted first when the target's version is set. Each block holds three kinds
of rule, and each rule does one of four things:

| rule kind | matched on | what it may do |
|---|---|---|
| `types` | a column's type, as a regex, whole and case-insensitive | `to:` (with `$1`... of the match), `keep`, `refuse` |
| `defaults` | a column's `defaultValue` the same way, optionally for one source type only | `to:`, `keep`, `refuse` |
| `features` | a named place in the schema - `column.index.using`, `column.partition_by`, `table.triggers`, `table.grant`, `schema.owner`, `table.data` and five more - optionally of one value | `keep`, `drop`, `refuse` |

The first rule that matches decides, so order inside a block is part of the
rule: `varchar(80)` is matched above a bare `varchar`, and the bare one refuses.
What no rule matches is refused too. The one exception is a literal default - a
number, a quoted string, `true`, `false`, `null` - which needs no rule and stays
as written; anything else in a `defaultValue` is an expression, and an
expression with no rule does not cross.

<figure>
<img src="/cap/img/p2-16-four-actions.svg" alt="three rule kinds against four actions, with the fail-closed default marked">
<figcaption><b>Figure 2.16.2.</b>
What a mapping file can say, and what it does. Three rule kinds, four actions,
and two asymmetries that are the whole design: a type or a default is never
dropped, a feature is never rewritten - and what no rule matches is refused for
a type or a default and kept for a feature.
</figcaption>
</figure>

Refusals arrive together: every one collected, each naming its place
(`app.orders.tags: type ...`), the list handed back before a single statement
runs. A guess is found by the application weeks later; a refusal is found by the
person holding the schema.

*Example: `ex/p2/16-refusals/`.*

## Three kinds of type: carried, narrowed, refused

Read down the PostgreSQL column, which is the direction every shipped consumer
uses.

| PostgreSQL | MySQL 8.0 | SQLite 3 | what the target loses |
|---|---|---|---|
| `int8`, `bigserial` | `bigint`, `bigint auto_increment` | `integer` | nothing |
| `bool` | `tinyint(1)` | `integer` | nothing a value notices |
| `numeric(12,2)` | `decimal(12,2)` | `numeric(12,2)` | SQLite keeps the value, not the precision and scale |
| `varchar(80)` | `varchar(80)` | `text` | SQLite holds no length: a longer value is kept |
| `text` | `longtext` | `text` | nothing |
| `text`, indexed | `varchar(255)` | `text` | MySQL indexes no `longtext`: a longer value fails |
| `timestamptz` | `datetime(6)` | `text` | the time zone; SQLite takes ISO-8601 text |
| `uuid`, `inet` | `char(36)`, `varchar(43)` | `text` | the type's own checking |
| `jsonb` | `json` | `text` | refused on MySQL before 5.7.8 |
| `numeric` or `varchar` with no size | refused | `numeric`, `text` | |
| `interval`, `timetz` | refused | `text` | SQLite holds the text and does no arithmetic on it |
| `int4[]`, `tsvector` | refused | refused | |
| `nextval(...)` as a default | refused | refused | |

Carried is the dull majority, where the conversion's job is the target's
spelling. Narrowed is where the engineering is: the target holds the value but
not everything the type promised, and the rule carries a note saying what went.
Two are worth more than their line. An indexed `text` becomes `varchar(255)`
rather than `longtext`, because MySQL will not index a `longtext` at all, so a
schema that would have failed on the index succeeds instead with a length limit
the reader can see; an indexed `bytea` is treated the same way. And a
`timestamptz` becomes `datetime(6)`: the microseconds survive, the zone does
not, and the value is the one that was stored.

Refused is the fail-closed half, and two of its entries are about how the schema
was *written* rather than about the engines. A `numeric` with no precision is
refused for MySQL because MySQL's own answer would be `decimal(10,0)` - an
integer where the author meant a number. A `bpchar` with no length is refused
because that is what a snapshot writes for `char(n)` when it dropped the length,
and `char(1)` is the plausible wrong answer.

The version cases are specific. On MySQL 5 `jsonb` is refused with the advice to
map it by hand, and an expression as a default is refused because MySQL took
those at 8.0.13 - `CURRENT_DATE`, `gen_random_uuid()`, and a date column
defaulting to the current date, which reads like a constant and is not one.

<figure>
<img src="/cap/img/p2-16-version-ladder.svg" alt="a version ladder showing which case applies at five target versions">
<figcaption><b>Figure 2.16.3.</b>
Why six files cover every pair of every version. Of a side's cases the newest
at or below the server's version applies, so a newer server takes what an older
one takes; a version below every case gets the vendor-wide rules, and a bare
vendor name opts out of cases altogether.
</figcaption>
</figure>

*Example: `ex/p2/16-types/`.*

## Indexes, triggers, grants and owners are kept, dropped or refused

The non-type half of a schema divides by one question: can the target reach the
same end by other means, or can it not do the thing at all.

A `btree` index is kept everywhere. `USING HASH` is dropped for MySQL, because
InnoDB builds a b-tree for it anyway, and refused for SQLite, whose indexes are
b-trees only and have no method to name. `gin`, `gist`, `brin` and `spgist` are
refused on both targets, as is any index method the file does not name.
`concurrently`, `nulls` and `collate` are dropped: they say how PostgreSQL
builds and orders an index. A declared partition is refused on both.

Triggers, grants and owners are dropped, each one said. A trigger in this schema
language names a PostgreSQL function and the function is not in the schema; a
grant names a PostgreSQL role, and MySQL's grants belong to its accounts; SQLite
has no users at all. The alternative would be a tool that invents a MySQL
trigger body, which is not a conversion.

The difference between **drop** and **refuse** is the design in two words. A
drop is reported and the deploy goes on. A refusal stops everything, because
carrying on would mean deciding something the file's author did not say.

## What does not cross: custom SQL, and rows as written

Chapter 07 owns the escape hatch - the `sql` field that keeps `psql` features
reachable from a declarative schema. Here is its price: on a cross-vendor apply
the `sql` of a table, a column, an index or a foreign key, and a table's
`constraint`, are left out, each one reported. They are one vendor's own text.

One exception exists because of the snapshot. A column's `sql` made entirely of
keywords every vendor reads alike is converted into the schema's own fields
instead: `UNIQUE` becomes the column's index with `unique: true`, named
`<table>_<column>_key` when the column has no index of its own; `NOT NULL` and
`NULL` become `nullable`; `PRIMARY KEY` becomes `primaryKey`. A snapshot writes
`sql: UNIQUE` for a unique column, so without this a round trip through a
snapshot would lose a uniqueness constraint at the first crossing. The limit is
strict: the whole `sql` has to be those keywords. `UNIQUE DEFERRABLE` is one
vendor's SQL and is left out entire - the deferrability and the uniqueness both,
index and all - so a constraint that must survive a boundary is declared in the
schema's own fields and not in `sql`.

Dictionary rows are the other thing that does not cross, and chapter 08 owns
them. `table.data` and `table.data_file` are kept, with the note that
PostgreSQL's literals are not converted: a boolean column's *default* of `0`
goes through the default rules and reaches PostgreSQL as `false`, while a boolean
*value* of `t` in a data row, or an array written `'{1,2}'`, arrives at MySQL as
it was written for PostgreSQL, and the CSV named by `data_file` is not read at
all. One declaration deploys three engines; one set of dictionary rows does not.

## The matrix is the test, and a rule no row reaches fails the build

A table of type conversions in a book is worth as much as the care of whoever
typed it. The table above is a reading of a file that two tests check on every
run.

`matrix.yaml` holds a section per source vendor, a row per type, default and
feature, and a column per target version: PostgreSQL to `mysql.8.0`,
`mysql.5.7` and `sqlite.3`; SQLite to `postgres.16`, `mysql.8.0` and
`mysql.5.7`; MySQL to `postgres.16` and `sqlite.3`. A cell holds the written
value, the word `refused`, or - for a feature - `keep`, `drop` or `refused`.

The first test builds a one-column schema for every row, maps it to each target
of that row and compares the result with the cell. The second runs the other
way: for every rule in every mapping file it checks that some row reaches that
rule *first*, so a rule added without a matrix row fails the tests rather than
shipping unexercised, and so does a rule that a rule above it already shadows.
Both are **tested** in the strong sense this book uses - the mapping module is
not behind a database feature, so both run under each entry of the project's CI
matrix, unattended, on every push - and both are narrow: a cell says what the
target's schema would say, not that a server took it.

## One declaration is not one set of guarantees

The same declaration on three engines does not buy the same behaviour, and the
two targets differ from PostgreSQL in opposite directions.

**SQLite rebuilds the table.** Its `ALTER TABLE` adds a column and little more.
A column's type, nullability, default or key changed, or a column added that is
a key, is unique, or is `NOT NULL` with no default, is done by SQLite's own
documented table rebuild: the table made again under a new name with the columns
it should have, the rows copied, the old one dropped, the new one renamed, its
indexes and triggers made again - in one transaction, foreign keys checked
before the commit, nothing dropped. The expensive operation is atomic, and
honest about being expensive.

**MySQL cannot roll a migration back.** Its `ALTER TABLE` works in place, which
is cheaper, and its DDL is not transactional: each statement commits by itself.
That is designed around rather than hidden - everything is planned and every
refusal found before the first statement runs, and a statement that then fails
stops the run and reports how many ran before it. A live test asserts both ends:
a column added, a type widened, a `NOT NULL` and a changed default go in as one
statement, and a narrowing is refused with nothing run at all.

On both, a narrower or incompatible type needs `with_size_cut`, as on
PostgreSQL, so the dangerous change is opt-in on every engine. The gap is what
comes next: a failed MySQL run leaves part of the change in place and a count of
what ran, and nothing published compares the three outcomes or tells an operator
what to do about that one. The declaration is portable; the recovery procedure
is not.

<figure>
<img src="/cap/img/p2-16-rebuild-vs-halt.svg" alt="the same four edits as a rebuild in one transaction on SQLite and one in-place statement on MySQL">
<figcaption><b>Figure 2.16.4.</b>
One declaration, two sets of guarantees. The same four edits reach SQLite as a
documented table rebuild inside one transaction and MySQL as a single in-place
statement that cannot be rolled back - and the engine that lost more of the
declaration is the one that does more work with it.
</figcaption>
</figure>

*Example: `ex/p2/16-rebuild-and-halt/`.*

## One binary an engine, one history table, the same file order

The operator surface is two more binaries. `sge-sqlite` and `sge-mysql`, since
2.4.0, apply a directory in sge's order, each file once, recorded in the same
`sge_history` table chapter 03 describes: `S<version>__name.yaml` schemas
through the driver - another vendor's mapped for the target first - and
`V<version>__name.sql` once with `R__name.sql` again when changed, both run by
the database's own client, `sqlite3` or `mysql`, as sge runs `psql`. A versioned
script changed after it ran is refused. `--plan` says what would run, and
`--snapshot FILE` writes the schema back as YAML with its `source`.

The two script kinds are where the portability stops. `V<version>__name.sql`
and `R__name.sql` run in each database's own dialect, by that database's own
client, and nothing maps them: the conversion reaches the YAML schemas in a
directory and not the scripts beside them. One declaration is true of the
schema, and a migration directory that contains scripts is ported by hand.

The snapshot is narrower than the mapping. `--snapshot FILE` writes each table's
columns in order with their types, defaults, nullability, a foreign key's
reference and each column's single-column index, and nothing else: no triggers,
grants, owners, check constraints, table-level custom SQL or multi-column index.
A test asserts that such a snapshot deploys back with nothing to do, which holds
for schemas of that shape, and a round trip through it still loses more than any
boundary crossing does. Its index half arrived in sge 2.6.0, published
2026-12-02.

One detail matters more than the rest: sge's own history table is declared as a
YAML schema and mapped to the target like any other, so the tool reaches a new
engine by the mechanism it offers its users rather than by a second hand-written
path, and a unit test checks the MySQL form of it. The published image carries
both binaries and neither client, whose Alpine packages carry unfixed
high-severity advisories, so a `.sql` script there needs an image built on top.

What is **not built** on the two binaries is listed by the tool itself: sge's
config file, its data files, compare, digest, and the git and zip script
sources, with the image and rpm builds of them. `sge-oracle` is a line in the
same list with one decided fact behind it - it would ship none of Oracle's
software, the client being the user's and checked at the start - and there is no
Oracle mapping file, no type list and no design. Three engines in, Oracle out.

## The first consumer is a leaf node with the cluster's schema in its own engine

The mapping is not a portability feature looking for a use. Its first consumer
is the open-source lite node, which runs one database under a cluster above it
and has to carry the cluster's tables in an engine the cluster does not run.
Part 4 chapter 14 is that node; what belongs here is its schema.

A lite node points its `migrate` setting at a directory of sge's files - or
`migrate_dir` on the Turso and MySQL forms, or `yt_migrate(dir)` from the SQLite
extension's own SQL. The schemas in it are the cluster's, which is to say
PostgreSQL's; for this node's database they go through the mapping first, their
custom SQL left out, each one said. Each file is recorded in `yt_migrations`
with its MD5, so a second run does nothing and a script changed after it ran is
refused, as sge refuses it.

Then the part that explains why the mapping had to exist. Each column's
PostgreSQL type id is kept in `yt_columns`, so a value written locally goes up
with the type the cluster has rather than the one the local engine inferred - an
`integer` key as `int8`, a `tinyint(1)` as `bool` - and every table the schemas
name that has a primary key is set up to capture, while a table with none is
reported and not synced rather than silently half-joining the cluster.

<figure>
<img src="/cap/img/p2-16-lite-two-types.svg" alt="a lite node's local column types below and the cluster's PostgreSQL types kept beside them">
<figcaption><b>Figure 2.16.5.</b>
Why the mapping had to exist. A leaf node stores the cluster's schema in its
own engine's types and keeps the PostgreSQL type of every column beside it, so
a row written locally goes up with the type the cluster has rather than the one
the local engine inferred.
</figcaption>
</figure>

A test deploys a two-table directory onto an embedded database and asserts the
file order, the keyless table unsynced, a locally written row going up with the
cluster's type ids rather than SQLite's, a second run doing nothing and a
changed script refused. It needs no server and compiles only with the Turso
feature, which the lite project's coverage and end-to-end workflows switch on
through the whole workspace; it passed in coverage run `47476676017` of
2026-12-05. Its MySQL twin adds a
round trip down again, needs a server, and is ignored unless a URL is given.

*Example: `ex/p2/16-lite-migrate/`.*

## One schema is not one rollout

The thesis here is about a declaration, not about a cluster, and the two look
alike in a sentence. Chapters 13 and 14 own the roll - a request row, one deploy
per node, the leader last, and the recovery when it halts - and none of it
travels with the mapping.

A lite node has no cluster-level sge. Its own limits say so, and the consequence
is an obligation rather than a hidden gap: the application owns its schema and
runs the migration again, or `yt_setup` again, after a change. Nothing notices
the change for it, and nothing can - SQLite has no DDL hook and no `TRUNCATE`,
two of the places the PostgreSQL extension takes its notifications from.

The mixed-schema window chapter 12 prices does not arise on a leaf, for a
structural reason: the node is a leaf with one writing az per table and what it
receives is read-only, so there is no second writer for its schema to disagree
with. That is a smaller claim than it sounds, since the cluster above it still
has every mixed-window problem chapter 01 opened with.

One earlier reading should be corrected because it is the natural guess. An
analysis of SQLite as a host for a cluster node proposed that schema changes
would arrive from the cluster through the pull, the way rows do. That document
is **design**, dated 2026-11-12 and headed as analysis with no code written, and
what was built does the opposite. Schema does not ride the replication path
here either, for the reason chapter 01 gives.

## What the evidence covers

Of the checks behind this chapter, the mapping module's two matrix tests run
under each cell of the schema library's `ci.yml` matrix - the default and `slog`
feature sets, each installing PostgreSQL - and under its coverage job as well.
`schema_guard_tokio` 2.6.1 adds a second workflow beside it. `e2e.yml` builds
`--features slog,sqlite,mysql` against a MySQL 8.4 service, with `SG_MYSQL_URL`
set and the `--ignored` live MySQL tests asked for by name, so the SQLite sample
suite, the table-rebuild tests and the in-place MySQL change are all reached
unattended, on every push and nightly. `tests/e2e_evolve.rs` arrives with it:
one schema's life on each of the three engines - made, changed in place, then
nothing to do - **shipped**, committed with the workflow.

In sge the picture is thinner. Its cross-engine module is not behind a database
feature, so two of its tests - the file order, and which kinds run again when
they changed - run in that project's coverage run; the SQLite directory run, the
plan after it, the snapshot round trip and the MySQL form of the history table
are behind `sqlite` or `mysql` and run nowhere unattended. The harness that runs
the built `sge-sqlite` and `sge-mysql` against a real SQLite file and a MySQL
container - `.github/workflows/e2e.yml` with `e2e/run.sh` - is part of `sge`
2.6.0 and ran on its release push, run `46928947673`; its steps S1 and M1 assert
that a second run applies nothing again and that a plan after the run names no
file. On the lite node the migration test needs no server and compiles only
with the `turso` feature, which that project's coverage and end-to-end workflows
build through the workspace; it passed in coverage run `47476676017` and e2e run
`47476676050`, both of 2026-12-05.

Both sample suites carry PostgreSQL-source schemas only, so of the six mapping
files the four that start from MySQL or SQLite are exercised against the
matrix's cells and no further: nothing published shows a MySQL or SQLite schema
deployed to PostgreSQL. The versions in play are the four the files name -
`postgres.16`, `mysql.8.0`, `mysql.5.7` and `sqlite.3`, with version cases for
`mysql.5` and `mysql.8` alone - and the servers behind them are now named in
one place: `e2e.yml`'s MySQL 8.4 service, PostgreSQL from the runner's own
package, and SQLite embedded through turso.

There is no measurement: no timing, no schema size, no comparison of one
migration's cost on the three engines. Nothing here should be read as a claim
that the conversion is cheap; the claim is that it is total, and either the
schema crosses or it is refused with a list.

## What follows

Chapter 17 closes the part by separating what a public check verifies - the
migration path against a live PostgreSQL 18 - from the per-node execution loop
and the secret store that are not wired, and it reads the cross-engine evidence
above with the same ledger.

Beyond this part, three chapters of Part 4 own what this one does not re-argue:
the engine choice between stock SQLite and Turso, the lite node as a leaf az,
and the hybrid topology that puts several engines under one cluster. The
division is simple. Part 4 decides which engines a topology has; this chapter is
what a single declaration can promise once that decision is made.

## Examples

One is **verified**: one schema and the three answers the `source` field
produces, unchanged for its own vendor and mapped for the other two. One is
**simulated** and ran here - the chapter's type table read out of `matrix.yaml`
rather than retyped, all 34 PostgreSQL rows against the three target columns.
The other three are **illustrative**: the refusal list, the table rebuild
against the single in-place statement, and the cluster's schemas in a lite
node's own engine, each needing a server this machine has not got.
`ex/README.md` defines the classes.

- `ex/p2/16-source-field/` - one schema, three targets: PostgreSQL unchanged,
  then `mysql.8.0` and `sqlite.3` beside the original, then the version rule
  against `mysql.5.7` and `mysql.4`.
- `ex/p2/16-types/` - the type table of this chapter regenerated from
  `matrix.yaml` rather than retyped, indexed and unindexed `text` side by side.
- `ex/p2/16-refusals/` - a schema built to be refused: an array column, a
  `numeric` with no precision, a `bpchar` whose length a snapshot dropped, a GIN
  index, a `nextval` default and a partition, so a reader meets the list's shape
  before meeting one in anger.
- `ex/p2/16-rebuild-and-halt/` - one two-step change on both targets: the table
  rebuild in a transaction on SQLite, the in-place statement on MySQL, then a
  narrowing refused on both and `with_size_cut` accepting it. The MySQL half
  needs a server of its own.
- `ex/p2/16-lite-migrate/` - the cluster's schemas deployed into an embedded
  database: the files in sge's order, `yt_migrations` and `yt_columns` after the
  run, the keyless table unsynced, a local row collected with cluster types.

## Sources

Project material:

- `schema_guard/yaml.md`, 3.2 K, its conversion section dated 2026-11-19, and
  `schema_guard/src/mapping.rs`, 1,110 lines, whose module header is the
  normative description: the `source` field, the six pairs, the version
  comparison, the four actions, the fail-closed default, the keyword conversion,
  and the unit tests behind what this chapter says about refusals and notes.
- `schema_guard/src/mappings/` - `matrix.yaml`, 14.5 K, and the six ordered
  pairs. Every type, default and feature named here is read from them.
- `schema_guard/src/sqlite.rs` and `src/mysql.rs`, module headers - the table
  rebuild, the non-transactional DDL, `with_size_cut`, what each target leaves
  out.
- `schema_guard/tests/sqlite_samples.rs`, `tests/mysql_samples.rs`,
  `tests/e2e_evolve.rs`, `Cargo.toml`'s `[features]` and `[[test]]` blocks and
  both workflows, `.github/workflows/ci.yml` and `e2e.yml` - which checks exist,
  which each run compiles and which need a server; the same-vendor assertion and
  the live in-place change are in the first two files. `release-notes/2.4.0.md`
  and `2.4.2.md`, both 2026-11-19, carry the mapping and `sqlite-core` as
  shipped; `2.6.1.md` carries `e2e_evolve` and `e2e.yml`, while `2.6.0.md` still
  says in its first line that it is not published.
- `sge/README.md`, 22.8 K, with `src/xdb.rs` and `src/xdb_test.rs` - the two
  binaries, the schema files, both restriction notices, the file order, the
  history table as a mapped schema, and the snapshot's contents and round trip.
  `sge/.github/workflows/coverage.yml` for what its unattended run builds, and
  `.github/workflows/e2e.yml` with `e2e/run.sh`, part of 2.6.0, run
  `46928947673`. `sge/TODO.md` for what is left on the binaries and for
  `sge-oracle`; `sge/version.md` line 1 is 2.6.0, published 2026-12-02.
- `yt-cluster-lite/yt-core/README.md`, 16.3 K, *Migrate, then sync* with the
  MySQL and Turso forms and the limits; `src/migrate.rs`, header dated
  2026-11-19; `src/turso.rs` and `src/mysql_test.rs` for the two migration
  tests, with `Cargo.toml` and `.github/workflows/coverage.yml` for which
  features the unattended run builds; `yt-sqlite/README.md` for
  `yt_migrate(dir)`.
- `yt-cluster/yt-lite.md`, a plan of 2026-11-12 with an applied section of
  2026-11-13 - the leaf with one writing az per table, no cluster-level sge, no
  DDL hook and no `TRUNCATE`. `yt-cluster/sqlite.md`, 44.7 K, headed *Analysis
  only, 2026-11-12. No code written* - used for one thing: its proposal that
  schema changes reach a lite node through the pull.
- Chapters 04, 07, 08 and 03 for the declaration this chapter makes portable,
  the custom SQL it leaves behind, the dictionary rows and the history.

External:

- SQLite's `ALTER TABLE` documentation, which the engine's own module header
  cites for the rebuild sequence it follows.
- MySQL's refusal to index a `longtext`, the reason an indexed `text` maps to
  `varchar(255)`.

To verify before publication: whether any of this has been measured, since no
timing or size exists for a cross-engine deploy; whether a MySQL or SQLite schema
has in fact been deployed to PostgreSQL, which would turn four mapped files from
exercised-by-matrix into exercised end to end; the text an operator sees for a
refusal list and for a `--plan` on a mapped schema; and the plan's source row for
this chapter, which names two documents that do not carry the subject.

<!-- nav -->
*[&larr; 2.15 Server functions and schema version requirements](15-server-functions-and-schema-version-requirements.md) &middot; [up: Part 2](00-part.md) &middot; [2.17 Verified, and not built &rarr;](17-verified-and-not-built.md)*
<!-- /nav -->
