---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "08"
order: 208
title: "Dump, compare, reverse engineer"
permalink: /cap/2/08-dump-compare-reverse-engineer/
---

# 08. Dump, compare, reverse engineer

> Declaring a schema is half the job; reading the one a database already has is
> the other half, and `sge snapshot` is that read written to a file. Since 2.6.0
> a snapshot opens with the version the database is at and carries each column's
> index. This chapter settles what a snapshot keeps, what the catalog reader
> hands it and the writer then throws away, and what two snapshots can be
> compared for - `sge diff` returns a backward-compatibility verdict on two
> files. It refuses three claims. A snapshot is not a backup and not a round
> trip: triggers and grants are read and written out empty. Comparing two live
> databases is still not a command. And what a snapshot costs on a busy
> production catalog is published nowhere.

## Reading a database is the other half of declaring one

The product page states the claim: the tool reads the schema an existing
database already has, and applies only the declarative changes needed to match
the one declared in YAML. Chapter 04 is the declaration; this chapter is the
read, which is a subsystem rather than a step.

One catalog reader serves four outputs. `load_schema_of` calls
`load_info_schema` and `load_info_schema_owner`, and out of that single model
come the diff a deploy applies, the document `plan` reasons over, the file
`snapshot` writes, and the input `sge diff` takes its verdict from. All four see
the same amount of the database, so the limits below are not peculiarities of a
dump command: they bound everything the tool knows about a live schema.
**Shipped** and **tested**.

<figure>
<img src="/cap/img/p2-08-read-versus-kept.svg" alt="the catalog passes, what one model holds, and the fields the snapshot writes out empty">
<figcaption><b>Figure 2.08.1.</b>
One catalog read behind four outputs, and the drop between what it holds and
what a snapshot keeps: seven passes fill one model, four outputs come out of it,
and five of the model's fields are written out empty.
</figcaption>
</figure>

## What `sge snapshot` writes, and the mark it starts with

The surface is small. `--snapshot_to` takes a file, or a directory, where the
name becomes `D<next>__<database>.yaml`, one above the highest `D` file there;
`--snapshot_version` overrides the number. `--snapshot_format` is `yaml`, `json`
or `superset`. Since 2.4.0, 2026-11-19, a snapshot carries a top-level
`source: postgres.<major>` line read from `server_version_num`.

New in 2.6.0: a YAML snapshot starts with a comment carrying its mark,
`# sge-mark: {"version":"1.4","tag":"v1.4"}` - the last `V` version applied and
the tag the `R` scripts last ran with, read from sge's own history for the run's
target, in the log database when the run writes there. A schema file has no key
for it, so it is a comment and the snapshot is still a schema file. No history,
no mark; a history that cannot be read is logged and the snapshot written
anyway. A JSON snapshot has none.

The mark is **shipped and tested** - a unit test for the comment line, a
committed fixture that opens with it, a live test that migrates three times and
asserts it at each step, and a roll of three schema files across three nodes
whose diff file then carries the marks those snapshots were given: sge's `e2e`
workflow, run `46928947673` of 2026-12-02, 51 assertions and none failed. It is
documented too, in the README's snapshot restriction notice and in the 2.6.0
release note - and 2.6.0 is out: the crate `schema_guard` 2.6.0 went to
crates.io on 2026-12-02 at 16:53:17Z and is the crate's newest version, so the
first line of a snapshot is a line a reader can go and produce.

*Example: `ex/p2/08-snapshot-and-mark/`.*

## What a snapshot records, and where the notice is still wrong

The committed expectations and the live tests are richer than the README admits.
A snapshot holds schemas with their `owner`; tables with `description` and
`owner`; columns with type, `nullable`, `defaultValue`, `primaryKey`,
`foreignKey` and comments; and, since 2.5.0, the `security` row-access
declaration the registry holds for a table. Since 2.6.0 it also holds each
column's index.

The index rule is lossy by design. A column carries one index, the strictest it
is in: a unique one first, then the one of the fewest columns, then by name.
Columns sharing an index name form a composite index. A primary key's index is
not written as an index at all - it is the column's `primaryKey`. What travels
with the index is `unique`, a non-btree `using`, `DESC`, a non-default `nulls`
and a `collate` that is not the column's own. A column in two indexes keeps the
stricter one, so the snapshot does not hold the other, and `sge diff` cannot
judge what the snapshot does not hold.

<figure>
<img src="/cap/img/p2-08-one-index-per-column.svg" alt="three indexes over one column and the single one a snapshot keeps">
<figcaption><b>Figure 2.08.2.</b>
A column carries one index, the strictest it is in - unique first, then the
fewest columns, then by name - so of the three indexes over region two are not
in the file at all, and what the file does not hold sge diff cannot judge.
</figcaption>
</figure>

The restriction notice was updated at 2.6 for the indexes and the mark, and on
one count it is still wrong: it says only column name, type and primary key are
written, "but not null and fk constraint", while every committed fixture with a
nullable column carries `nullable` and every one with a reference carries
`foreignKey`. The fixtures win.

## The catalog is read deeper than the snapshot keeps

The bound this chapter exists to publish is an asymmetry rather than a list of
omissions.

The reader goes well past columns, a pass each: the primary key from
`pg_constraint` where `contype = 'p'`, the indexes from `pg_index`, the foreign
keys through `information_schema.table_constraints`, the triggers from
`pg_trigger`, the privileges from `information_schema.table_privileges`, and the
row-access registry. `PgTable` carries all of it in memory.

The writer then drops most of it. Building each table it sets `triggers`,
`grant`, the table-level `sql` and `constraint`, and `label_admin` to empty, and
leaves a column's `partition_by` and `encrypted` unset. So a trigger and a
declared `GRANT` go into a database through YAML and do not come back out. What
counts as a table is the next surprise: the column query joins `pg_class` on
`relkind IN ('r','v','m','p')`, so a view and a materialised view come back as
their columns with the query lost, and a partitioned table as a plain table.

Never read at all: sequences, functions, `CHECK` constraints, table-level unique
constraints, policies as objects, an index's expression and `WHERE`, and the
second index on a column that already has a stricter one. Part of this is
published: `sge help snapshot` warns that a limited amount of column information
is converted from the catalog, so a dump and a hand-written YAML may differ, and
the 2.6.0 release note and `rollout.md` list the "not judged" half, the view
read as its columns included. In the code and in no document is the gap between
read and kept - triggers and privileges fetched, held in memory, then written
out empty. A snapshot is not a backup, and the round trip is lossy.

*Example: `ex/p2/08-what-a-snapshot-keeps/`.*

## A snapshot compares by its text

One decision makes comparison possible at all. Asked for the comparison form,
the loader sorts schemas and tables by name, so the order objects were created
in does not show, and a `skip` list keeps a database's own bookkeeping tables
out. `snapshot_text(cfg, skip, log)` and `plan_text(cfg, log)` are the library
entry points a caller compares between databases; that form also leaves the
`source:` line empty, so two servers of different major versions still produce
texts that can be set side by side.

**Tested** against a real throwaway PostgreSQL: two databases given the same
tables in different orders, each skipping one table of its own, give equal
texts, with the application tables in both and the skipped ones in neither,
while the same database read without the skip list differs. That is the whole
mechanism of a cross-database compare, and it is a library call.

*Example: `ex/p2/08-two-databases-one-text/`.*

## The examples verify themselves by snapshot and dump

The project's own test method is this chapter's technique, which is the best
argument for it. An example runs `sge snapshot` into `*.out.yaml` and `diff -B`s
it against a committed fixture, then runs `pg_dump -s` filtered through
`grep -Ev "\-\-|SET|COMMENT ON|pg_catalog.set_config"` and diffs that against a
committed `.sql`. Normalise, then compare - the same shape the cluster's own
check later formalises, which is chapter 14's.

All sixteen example directories carry a `test.sh`; five compare a YAML snapshot
across seven fixtures, and seven compare a filtered `pg_dump`. `test-all.sh`
walks them by hand, and the whole `cargo test` runs in CI beside them, which
chapter 17 weighs. The walkthroughs run there as well: sge's `e2e` workflow
builds the binaries and calls `e2e/run.sh`, whose first case puts every
example's `test.sh` against a fresh PostgreSQL 14 in a container, on every
push, every pull request, `workflow_dispatch` and a daily cron. All sixteen
passed - run `46928947673` of 2026-12-02, 51 assertions and none failed,
sixteen of them that case. So the snapshot each walkthrough takes is diffed
against its committed expectation unattended, which makes those expectations a
check rather than a record: all seven open with the `source:` line a snapshot
has written since 2.4.0, and the four from directories that carry a `V` script
open with the mark above it, while the three from directories with no `V`
script carry none - there is no version for a mark to name. **Tested**. That
they are the day's expectations at all is one of 2.6.0's own repairs: the
release regenerated them with the mark, the indexes and the descriptions a
snapshot now writes, and the run is what compares them.

## `info` answers from the history, not from the catalog

The second instrument asks a different question. `sge info` prints, per
`--db_target` and `--db_catalog`, the version each database is at, whether the
last run succeeded, its tag and who ran it - as YAML, or as JSON with
`--snapshot_format=json`. And it answers from the **log** connection: the
command opens the target as well and reads nothing from its catalog, resolving
to `StatementLog::load_formatted` against the log client. Its own help points at
an `--info_format` option the tool does not define.

So `info` reports what was deployed and a snapshot reports what is there. The
two can disagree, and the disagreement is the finding: a database somebody
changed by hand answers with the version its history holds and the shape its
catalog holds, and only comparing them shows it.

Which suggests not comparing two catalogs at all. The author's position, from
the article series, is to point every environment's run at one log database and
read that single ledger, keyed by target, with a web application over it that
checks the schema version across environments. That is **design**: the ledger
mechanism is shipped and is chapter 03's, and no such application exists in any
repository.

<figure>
<img src="/cap/img/p2-08-info-against-snapshot.svg" alt="two instruments reading two different places about one database">
<figcaption><b>Figure 2.08.3.</b>
info answers from sge's history and a snapshot answers from the catalog, so the
two can disagree - and only comparing them shows a database somebody changed by
hand. The one-ledger alternative on the right is design, and the application
over it exists nowhere.
</figcaption>
</figure>

## The sixth subcommand: `sge diff` compares two files

`sge` has six commands: `migrate`, `prepare`, `plan`, `snapshot`, `info` and
`diff`. The sixth is new, and it is this chapter's most useful instrument.

`sge diff --diff_before=<file> --diff_after=<file>` reads two YAML snapshots -
taken before a migration and after it, on a staging database or in a CI - writes
the diff document on standard output and logs the verdict on standard error. The
document holds `from` and `to`, the two marks; `compatible`; `incompatible`, a
line each in sge's language; `added`, the columns added to tables that were
there before, with their defaults and nullability; and diff-doc-rs's `patch`, so
that the snapshot before plus the patch is the one after. `Rollout::parse` reads
such a file back and refuses one whose verdict does not match its own lines.

<figure>
<img src="/cap/img/p2-08-verdict-both-ways.svg" alt="the same schema change read in both directions, with opposite verdicts">
<figcaption><b>Figure 2.08.4.</b>
The backward-compatibility verdict has a direction: the same pair of snapshots
read the other way round is the opposite answer, and what the snapshot does not
hold is not judged at all.
</figcaption>
</figure>

**Shipped and tested**, and the line between those two is worth drawing. Eight
unit tests, one of which migrates a database of its own three times and checks
the marks, the indexes and the verdict at each step; and six assertions in
sge's own end-to-end run, over the snapshots of a roll across three nodes - a
narrowed type gives `compatible: false` and the incompatible lines name the
narrowed column, a column added nullable gives `compatible: true` and is listed
under `added:`, the document carries the `from:` and `to:` marks its two
snapshots were given, and a `--diff_before` with no `--diff_after` is refused.
Run `46928947673` of 2026-12-02, 51 assertions and none failed. What that run
does not reach is **shipped** and not tested, which is most of the surface
above: the rest of the verdict's rules, the `patch`, `Rollout::parse`'s refusal
of a file whose verdict does not match its lines, and `Mark::of` reading a mark
back out of a snapshot. Documented in the README and the 2.6.0 release note -
the release itself is on crates.io as `schema_guard` 2.6.0, published
2026-12-02 at 16:53:17Z - while the man page still has no `diff` section. The
verdict's own rules, and what a cluster does with the answer, belong to the two
reserved chapters on node and version compatibility.

*Example: `ex/p2/08-diff-verdict/`.*

## Nothing compares two live databases, and the rows are a second tool

`sge diff` compares two *files*, which narrows what this chapter's title
promises.

The only reference-against-target comparer in the tool is `sge::dbm_compare`.
Per table it answers `Match`, or `TargetSuperset` with the extra columns named,
or `Excluded` for a table an exclude list names, or `Mismatch` with the reason -
the target lacks the table, lacks a reference column, or has a column of another
type. Columns and types only: it ignores defaults, keys, owners, comments and
indexes, which makes it weaker than the snapshot text diff in the same crate. It
is a public library module reachable from no subcommand, named in no README, and
covered by unit tests over hand-built `PgTable` values rather than by anything
that has met a database.

Its purpose is to feed the data half, which is a different program. `data_pairs`
passes on only the tables the schema compare let through, because a mismatched
table's rows cannot be written into the target as they are. The rows are
`diff_data`'s, which ships beside `sge` in the deb and the rpm. A comprehensive
diff is two tools, and each says so of the other.

## Reverse engineering, and the vendor a schema came from

Reverse engineering here has two jobs, and neither is reconstruction.

The first is adoption: take a database that exists into a declared schema. The
`baseline` example is the mechanics - `prepare` creates the history table, with
an `A` script run beside it, then `snapshot` writes the shape already there, and
from then on the file is the declaration. What to *do* with that file
afterwards - commit it, regenerate it per release, treat it as throwaway - is a
habit no document in the repository states.

The second is moving a schema between engines, and the `source:` line is what
makes it possible: it names the vendor and version a schema was taken from, and
`schema_guard_tokio::mapping` converts by declared rules on apply only, never on
the way out. The `sge` binary calls none of that; `sge-sqlite` and `sge-mysql`
do, through `src/xdb.rs`, which makes `agent.md`'s blanket "nothing in sge calls
the mapping yet" stale against the code. Chapter 16 owns the several-engines
argument.

What it is not for is rebuilding a database, for every reason in the asymmetry
above. The full data snapshot by `pg_dump` that `TODO.md` asks for, "for
featuring reverse eng", is **not built**.

## A snapshot's data, and the path that breaks its round trip

`--snapshot_data` takes table names - bare, schema-qualified, optionally with a
colon and a view to read instead of the table - and writes
`D<next>__<schema>_<table>.csv` beside the schema file. A wildcard is not
supported: any `*` ends in SGE-E403, and table patterns and value masking are
both open TODOs, with a masked view as today's workaround. Every PostgreSQL
type's CSV form and its NULL handling are covered by an integration test.

The surface exists to serve a round trip, and the contract is stated three
times. The author's article states it: `snapshot` writes the schema and its CSVs
as a pair, the schema carries a **relative** file name, and the loader resolves
it against `--snapshot_to`, or against `--source_dir` when that is unset. sge's
own `--etl` help says the same words, and the man page's example of the key is a
bare `data_file: D1__customer.csv`.

The shipped code does not keep it. `dump_to` builds the file name with the
directory already in front of it and assigns that whole path into the table's
`data_file`; the committed fixture duly records
`data_file: ./tests/test_scen/case2/D2__test_schema_test_table.csv` where the
hand-written input beside it carries a bare `D1__test.csv`; and the loader then
prepends its own directory again. Harmless only while that directory is the
default `./`. Which is the directory the one checked `--snapshot_data` run uses:
`examples/etl` extracts a table into `./`, so the name it records is
`./D1__test_schema_test_copy.csv`, and the step that loads the rows back reads
the bare name in the hand-written declaration beside it rather than the file
the dump wrote. So the harmless case is the only one any assertion exercises -
**derived**, from that directory's own `test.sh`, which the `e2e` run executes
with the other fifteen. Chapter 08 owns the load rules and the divergence
between `data_file` and the `etl:` key the article's result shows.

<figure>
<img src="/cap/img/p2-08-data-file-twice.svg" alt="a snapshot's CSV name, and the directory that ends up in the path twice">
<figcaption><b>Figure 2.08.5.</b>
The contract says a data file is a relative name resolved against the data
directory; the code writes the directory into the name and the next migration
prepends it again, which is harmless only while that directory is the default.
</figcaption>
</figure>

*Example: `ex/p2/08-snapshot-data-round-trip/`.*

## A second dump format: the Apache Superset bundle

`--snapshot_format=superset` writes not a schema file but Superset's v1 import
bundle, the format Superset 2.1 and later read: one database, a dataset for each
table with every column and its SQL type, a time column marked for charts, the
`count` metric, template tables left out, and no extracted data at all, the
bundle being built from `load_schema`. The password in the URI is written
masked, as Superset's own export writes it, and the import's web form asks for
it; `superset import-datasources` on the command line has no way to supply one,
so there the only route is `--superset_uuid`, naming a connection Superset
already holds.

One sharp edge earns a warning. An import takes over the dataset Superset holds
for that table of that connection - a hand-made one too, on the first import,
with nothing asked - and with the overwrite the command line always uses it
deletes that dataset's own metrics and calculated columns, so a curated table is
kept out of the bundle rather than refreshed into it. **Shipped** behind the
`superset` feature; an `sge` built without it refuses the format.

## Why comparing nodes needed pg_dump, and what has changed since

The limits above are why a cluster-wide compare could not be built on `snapshot`
alone, and the project recorded that in those terms. The analysis of 2026-11-06
lists it as a gap: the snapshot compare keeps column names, types and the
primary key, while constraints, indexes, triggers, functions, views, sequences,
grants and policies are not compared, "and that is where a hand-made change on
one node hides". The decision: `pg_dump --schema-only` now, a deeper
`sge snapshot` later.

The nightly then measured both halves, **tested** in the public topology suite.
The snapshot check agrees across every node, and a table created on one node
alone names that node. The whole-schema dump check carries the cases
the snapshot could not: an index created on one node and a function redefined on
one node each name that node, the diff between the groups showing
`+CREATE INDEX sw_one_ix`, and with the object put back the nodes read the same
again. That dump check waits at most ten seconds for a lock, a bound somebody
chose rather than a measurement.

sge's own end-to-end run puts a second public check beside that one, from the
other direction. It rolls three schema files across a three-node cluster a node
at a time, then snapshots two of the nodes and compares each against the first
node's snapshot: equal, md5 for md5, with the comment lines dropped first, so
the mark is outside what it asserts. **Tested** - run `46928947673` of
2026-12-02. What it asserts is agreement after a roll that went through, not
the finding of a difference; naming the node a hand-made change sits on is
still W19 to W21's.

Then the update no document makes. The "later" arrived: 2.6.0's snapshot carries
indexes, so the first of those two cases is no longer invisible to a snapshot,
while a redefined function still is. The gap's own wording is stale on not-null
and foreign keys, which the fixtures carry. Nothing re-measures the decision and
the suite still uses `pg_dump` for the job. The per-node mechanics are chapter
14's.

## What this chapter cannot settle

Two boundaries, and both are about evidence this chapter does not have.

The first is how far 2.6.0's new surface is checked, now that the release
itself is settled. `schema_guard` 2.6.0 went to crates.io on 2026-12-02 at
16:53:17Z and is the crate's newest version, so `sge diff`, the mark and the
snapshot's indexes are a surface a reader can install. That release was not one
moment, though: the crate landed at 16:53 and the release's own Docker image at
20:09, three and a quarter hours later and on the third attempt of the publish
workflow, so a reader who takes the image and a reader who takes the crate are
not looking at the same afternoon. Why the first two attempts failed is the
author's account rather than a checked fact, and is **asserted**. Inside the
release the evidence is uneven, and the sections above say which is which: six
assertions cover `sge diff`, and the rest of its rules, the `patch`, the
refusal of a mismatched diff file and `Mark::of` are read in the code and the
release note and run by nothing named.

The second is cost. No timing, no output size and no lock profile for
`sge snapshot` against a catalog of a stated size appears in any source read
here. So this chapter can say what a snapshot keeps and what it drops, and
nothing about what taking one costs on a busy primary.

## What follows

Chapter 10 is where the scripts a plan reads come from - git, a zip, the commit
recorded on the row. Chapter 11 is `plan` as the third comparison instrument,
and the double check against the plan approved. Chapter 14 runs these across
every node at once. Chapter 16 takes the snapshot's `source:` line as the entry
point into another engine. Chapter 08 owns the load side of a snapshot's CSVs,
and chapter 04 the declarative schema a database is read back into.

Handed over whole rather than kept here: the compatibility verdict's own rules,
the trial on a follower paused to spare, the forced all-at-once roll with writes
paused, and the apply that leaves a new column out on a node that has not got it
yet. One part of that is this chapter's own instrument read from the cluster's
end, and so earns a sentence here. A CI's `sge diff` on staging writes the diff
file, and the roll carries it among its own scripts as `rollout-<version>.yaml`,
the shallowest of that name, which sge never reads as a script because a
script's name begins with `S`, `P`, `V` or `R`; the cluster takes its verdict
from that file before any node but a trial runs the roll; and because the file
names the columns the roll adds, a write that leaves one of those columns alone
commits on every node while the roll is open, where the first node to gain a new
column used to fail every write naming it until the roll had finished. That is
**design**: the behaviour is specified, the code for it is written and builds
against the released 2.6.0, it is in no release of its own, and no public check
covers a line of it - the topology test that would, `38b_rollout.sh`, has not
run - so no run is cited for any of it and none exists. The two reserved
chapters on node and version compatibility own the rest.

## Examples

Four are **verified**, built from committed fixtures and from the assertions
that diff them: the file-naming rules with the mark, the six catalog passes
against the five fields the writer then empties, the same tables in two orders
in two databases giving one text, and the three verdicts with their refusal
lines. The expectations behind the first two are diffed against a fresh
snapshot by the sixteen walkthroughs sge's `e2e` workflow runs, and the
verdicts are that same run's `diff` case: run `46928947673` of 2026-12-02. The
third rests on the whole `cargo test`, which that workflow runs as well. The
fifth is **simulated** and ran here - the relative-path contract for a
snapshot's CSV, stated three times in the documentation and not kept by the
shipped code. `ex/README.md` defines the classes.

- `ex/p2/08-snapshot-and-mark/` - one versioned script, one repeatable script
  with a tag, then `snapshot` three times: with no history, into a directory,
  and with `--snapshot_version`. Read the first line each time.
- `ex/p2/08-what-a-snapshot-keeps/` - one table declared with what the notice
  denies and what it does not mention: a trigger, a `GRANT`, a `CHECK`, a
  table-level unique constraint, two indexes on one column, a view over it, a
  sequence. Snapshot, then diff against the declaration.
- `ex/p2/08-two-databases-one-text/` - the same tables created in two orders in
  two databases, each with one bookkeeping table of its own, compared by
  `snapshot_text` with a skip list and then by plain `diff`.
- `ex/p2/08-diff-verdict/` - a snapshot, a migration, a second snapshot and
  `sge diff`, three times over: a compatible change, an incompatible one, one
  that changes nothing. Then the `patch` checked against the second snapshot.
- `ex/p2/08-snapshot-data-round-trip/` - `--snapshot_data` into a directory that
  is not `./`, then a fresh database migrated from the pair of files that came
  out. This one is expected to fail.

## Sources

Project material:

- `sge/src/dbm_log.rs` - the one catalog read behind four outputs, the fields
  the writer zeroes, `column_index`'s one-index rule, the `source:` line, what
  `info` reads.
- `sge/src/lib.rs` - `snapshot_text`, `marked`, `diff`, `load`, and
  `a_snapshot_text_compares` against a throwaway PostgreSQL.
- `sge/src/dbm_rollout.rs`, 423 lines, with `dbm_rollout_test.rs` and its eight
  tests, of which the live `two_migrations_snapshotted_and_compared` is the
  strongest single piece of evidence here.
- `sge/src/dbm_compare.rs`, the comparer with no subcommand; `dbm_etl.rs`, where
  `dump_to` puts the directory into `data_file` and the loader prepends it
  again; `main.rs`, the six commands; `xdb.rs`, the mapping.
- `sge/src/i18n/en_clc.yaml` - the help for the six commands and the
  `snapshot_`, `superset_` and `etl` options, with the relative-path rule and
  the warning that a dump and a hand-written YAML may differ; `locales/etl.yml`
  for the codes.
- `sge/README.md` - Usage, the snapshot restriction notice (the stale part), the
  2.6 diff file. `man/en.h2m` sections 10 to 12: `info`, `snapshot`, the ETL
  rules, no `diff`.
- `sge/release-notes/` - 2.4.0 (2026-11-19), 2.5.0 (2026-11-22), 2.5.1 and
  2.6.0, the last for `sge diff`, the indexes, the mark, the regenerated
  expectations and the "not judged" list. Everything this chapter describes is
  2.6.0's: tagged `v2.6.0` on 2026-12-02 and on crates.io as `schema_guard`
  2.6.0 since 2026-12-02T16:53:17Z, the crate's newest version, with the
  release's Docker image three and a quarter hours behind it. The version after
  it, 2.6.1, is `rollout.md`'s YT Cluster part and a version line and no code
  at all, so no sentence here rests on it. `TODO.md` - wildcards, masking, the
  data snapshot.
- `sge/rollout.md`, *Change request: a schema rollout across nodes*, and its
  section on what 2.6.0 built. `agent.md`, whose claim that nothing in sge
  calls the mapping `src/xdb.rs` contradicts.
- `sge/examples/`, all sixteen directories, with `baseline/README.md`, the
  `test.sh` of `baseline`, `schemas` and `etl`, the committed
  `test*result*.yaml` fixtures and `test-all.sh`. `.github/workflows/`, where
  `coverage.yml` runs the whole `cargo test` and `e2e.yml` runs it and then
  `e2e/run.sh`: case E1 for the sixteen walkthroughs, Y1 and Y2 for the roll
  across three nodes and the nodes' snapshots compared, D1 for the verdicts.
  The run is `46928947673` of 2026-12-02, 51 assertions and none failed.
- `sge/tests/`, the integration tests and the fixtures under `test_scen/case1`
  and `case2` - the committed marks, the `source:` line, the
  directory-qualified `data_file`, every type's CSV form.
- `schema_guard/src/loader.rs` - `PgTable`, the catalog passes, the
  `relkind IN ('r','v','m','p')` join; `README.md` for the Superset datasets;
  `yaml.md`, *Its source: one database vendor's schema written as another's*,
  owner's note of 2026-11-19. `diff-data/README.md` for the data half.
- `yt-cluster/sge_worker.md` sections 7 and 12, analysis of 2026-11-06 - gap 3,
  decided 3 and the "later" list.
  `yt-cluster-lite/tests/topology/38_sge_worker.sh`, W19 to W21 for the snapshot
  check and W25a to W25k for the dump check.
- `cap/p4old/05-microservices-devops-and-monitoring.md`, the dedicated log
  database and the version read-out across environments;
  `cap/p4old/07-etl-extract-transform-load.md` sections 1, 2 and 5, the bare
  `D1___public_test_ref.csv` result with the relative-path rule. Both are
  positions and worked practice, not measurement.
- `yt/pillars.md` pillar 20, the claim narrowed here.

External:

- Apache Superset's dataset import, the v1 export format of Superset 2.1 and
  later.

To verify before publication: whether the restriction notice is corrected on
not-null and foreign keys, or the fixtures are, because one of the two is
wrong. What a snapshot costs - a time, an output size and a lock profile on a
catalog of a stated size. Whether the second index a column carries is meant to
be lost. Whether the rest of `sge diff`'s rules, the `patch` and `Mark::of` are
meant to stay unasserted now that six of them are checked on every push.
Whether a snapshot's own schema file is ever meant to be migrated from, which
is the one path the `data_file` fault sits on and the one nothing runs. Which
types beyond arrays a snapshot refuses. Whether `--info_format` was dropped or
never added. And whether a cross-environment comparison was ever intended as an
operator-facing command.

<!-- nav -->
*[&larr; 2.07 Dictionaries and built-in ETL](07-dictionaries-and-built-in-etl.md) &middot; [up: Part 2](00-part.md) &middot; [2.09 Where scripts come from &rarr;](09-where-scripts-come-from.md)*
<!-- /nav -->
