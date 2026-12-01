---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "04"
order: 204
title: "Non-versioned schema control"
permalink: /cap/2/04-non-versioned-schema-control/
---

# 04. Non-versioned schema control

> A versioned migration is a chain, and the chain is the state: to know what a
> database holds you read what ran. A declarative schema has no chain. Two inputs
> decide what a run does - one YAML file, and the catalog the live database
> answers with - so the same file applies to an empty database, to one three
> versions old, or twice in a row, and each time emits only the difference. This
> chapter settles the vocabulary of that difference, the validation that precedes
> any statement, the keys an existing object never sees, and the consequence the
> model's own author draws: a schema edited without a new number leaves no
> earlier declaration anywhere. No published figure times a declarative apply,
> so the chapter prints no timing.

## The file and the catalog, and nothing else

Chapter 03 is the chain at length. This chapter is what is left when that
apparatus is removed: two inputs. The first is a YAML file saying what must
exist. The second is the catalog, read at the start of the run: columns with
their types, defaults and nullability, then primary keys, indexes, foreign keys,
triggers, grants and the row-access registry - seven stages over
`information_schema` and `pg_catalog`, none of them a per-table query. The
generator diffs each declared table against that and emits the difference.

The model is **declarative and append-only**, and both halves are **shipped**.
Declarative, because the file states what must exist rather than the complete
state of the database. Append-only, because what the database has and the file
does not name is left alone. Pillar 20 of the product page makes that claim for
the open-source half, and the crate's own first rule states it in the same
words.

The author states the same rule as the closing point of his first article, as
**design position**: a declaration adds columns when the table exists, and
creates the table with the whole set when it does not. Chapter 02 has the
standards background.

## Absence means unchanged, so a file names only what it needs

A column, primary key, index, trigger or grant that the database has and the YAML
does not mention is left where it is, and no `DROP` is generated for it. So a
partial table definition is the normal shape of a declarative file: make sure
these columns exist. **Shipped**, and the crate names it as the first of its two
rules.

`sge/examples/schemas/` works it in one directory, with the committed results of
applying two files in order. The first declares two tables in full. The second
declares `test_ref_table` with a single column, `extra`, and nothing else, then
declares `test_table` again, unchanged, which produces nothing. After the second
target `test_ref_table` carries three columns: `id` and `test` untouched from the
first file, and `extra` added.

A file its author trimmed to the new columns is correct; a file its author
believed described the database is not. Both pass. What absence means in the
other direction - that no declaration can express a drop - is chapter 05's.

*Example: `ex/p2/04-absence/`.*

## Eleven changes a run can make, and the one the type cannot express

The vocabulary of a declarative apply is not a documentation list that can drift
from the code but a type, `Changes`, with eleven fields, one handed back by a dry
run per table touched:

| field | what it records |
|---|---|
| `create` | the table is created, so every column is its own |
| `columns` | columns created with the table, or added to it |
| `altered` | columns whose type or `NOT NULL` changes |
| `indexes` | indexes created, or dropped and created again |
| `grants` | grantees granted to or revoked from |
| `triggers` | triggers created, or dropped and created again |
| `foreign_keys` | foreign keys added, by their column |
| `primary_key` | the primary key changes |
| `owner` | the owner changes |
| `comment` | the table's comment is set |
| `rows` | how many of its `data` rows went in |

There is no twelfth field, and in particular no field for a drop: the refusal is
a property of the type a dry run hands a caller rather than a rule kept by
discipline. One further property is **tested** against a throwaway cluster: a
table that changes nothing hands back no changes rather than an empty set. The
tool's plan digest is built from these fields and not from the SQL, so a reviewer
reads what the run decided rather than parsing statements - chapter 11's subject.

## One file, one call, one transaction, and no history row

The pure non-versioned path is one function call. `migrate1` takes a validated
file and a database URL, connects, opens one transaction, applies with default
options, commits, and returns the number of tables changed. Failfast is the
default, so a change the generator refuses returns an error and the single
transaction takes everything back. There is no version, no history table and no
record: nothing afterwards says the run happened, which the concessions below
take up. **Shipped**, and documented as one line of code.

What that buys is the author's first article's subject: a declaration is text, so
two authors each adding a column to one table resolve it as a text merge, in the
version control they already have, and the merged file is the next apply's input.
Chapter 06 works that out.

## The file is checked before anything reaches the database

The one guarantee the non-versioned path does give is that a bad file is a load
error rather than a half-applied database: both loaders validate the document
against `src/schema.yaml`, the format's own schema, before any statement runs, so
a misspelled key fails there.

One sharper check sits in the same place, and the merge argument rests on it. A
table's columns go into an ordered map that refuses a name it already holds, and
the table parser turns that refusal into an error naming the file, the table and
the column's position. So two authors who both add a column called `name` with
different types get a parse error rather than a database. **Shipped**, and the
shipped half of the article's claim that a single declaration makes a same-name
clash controllable.

The boundary belongs in the same breath: that is all it catches. Two columns of
different names and incompatible intent pass, as do a merge that drops one
author's line and a merge that keeps the wrong side. No test in either repository
exercises a merged file.

*Example: `ex/p2/04-merge-clash/`.*

## The format is wider than the engine

Some declarations pass validation and do nothing. They are legal input, they
survive a snapshot, and no statement comes of them:

| declaration | state |
|---|---|
| `data_file` on a table | parsed; acted on by the tool, not the crate |
| `transaction` on a table | parsed; acted on by the tool, not the crate |
| `pg_partman` on a column | parsed, validated, **not built** |
| schema-level `roles`, `functions`, `views`, `sequences`, `procedures` | parsed, validated, **not built** |
| schema-level `owner` | parsed and ignored; the owner comes from `schemaName` |

The validator schema marks the second group with a comment saying as much, while
`partition_by` beside it works: one column, one method, `PARTITION BY` in the
`CREATE TABLE`. So a table can be declared partitioned and have its `pg_partman`
block do nothing.

Two entries are dead in the library and live in the tool, a distinction the
crate's own notes draw from the crate's side only: `data_file` is the source of a
dictionary load (chapter 08's), and `transaction` read as `table` or `retry`
commits after each changed table instead of once for the file (chapter 07's).
Row-access declarations are on no such list - the crate deploys them from 2.5.0,
and the tool runs the same step itself, reviewed on 2026-11-22 and **tested**
against a real server - and they belong to the security material this part has
not placed. The honest reading is per key: parsed everywhere, acted on where a
caller acts on it.

## Declared on create, never revisited

Several keys are read when an object is created and never again. Each line is
**shipped** behaviour:

| declaration | on an existing object |
|---|---|
| `defaultValue` changed | nothing; defaults are set only at column creation |
| `nullable: false` on a nullable column | nothing; `NOT NULL` is never added |
| a column `description` | nothing; column comments go in at table creation |
| a changed `sql` suffix | nothing; used only when its object is created |
| a composite primary key | nothing; expressed only in `CREATE TABLE` |

The tool states the same restriction, adding that `sql` and `constraint` on an
existing column produce no `ALTER TABLE`, foreign keys excepted. The table
comment is the exception in the other direction, written whenever the table
changed.

The consequence is what a reviewer carries: a file can be a true statement of
intent and a false statement of the database at once, and reading it will not say
which. A column first deployed nullable stays nullable however the file is
edited, a default rewritten in the YAML reaches no existing row and no future
insert, and nothing reports that the declaration was read and discarded. What the
generator will not do under any option is chapter 05's.

*Example: `ex/p2/04-on-create-only/`.*

## A schema file is code

Because nothing else gates a declarative file - no version freezes it, no
checksum is compared, no reviewer is in the path unless chapter 11's plan is put
there - the review discipline around it is the whole of its control.

Identifiers are sanitised: column, trigger and grant names pass through a
function that truncates rather than escapes, cutting the name at the first space,
dot, semicolon, newline or tab. SQL fragments are not sanitised at all - `type`,
`defaultValue`, `sql`, `constraint` and `proc` go into the generated statement
verbatim. Every SQL field does pass one filter, which drops whatever follows the
first `--` outside a quoted text, so a stray comment marker truncates it. A
`data` row's values are written as literals with their quotes doubled, and a
value that reads as SQL is a value and not a statement, which is **tested**
against a real server.

The crate's own conclusion is this section's: a schema file is code, review it
like code, and never build one from user input. Escaping mechanics in full are
chapter 07's.

## In sge the version is a filter, and an S file runs on every pass

Wrapped in a tool, the declaration acquires a file name, `S<version>__name.yaml`.
The version does two things: it orders the file against the `P`, `V` and `R`
files of the same directory in one namespace, which is chapter 03's, and it is
compared against `--target`, which drops every file above it. An empty version
part parses as `0.0.0`, which a parser test asserts through an `R` file's name;
no example or test in either repository ships a version-less `S` file, and the
library path has no file name at all, which is the honest home of the no-version
claim. Nor is the version an identity: two schema
files whose versions parse equal are one key in the loader's map, so the second
read replaces the first - **derived** from the code.

The two halves of the tool then diverge. The script half consults the history: a
`P`, `V` or `R` file whose recorded checksum matches the file on disk is not run
again. The schema half consults nothing. It picks the file by version alone,
never reads the history, opens a transaction, steps through the file's schemas,
the row-access declarations, the foreign keys and the data load, and ends with
one question: did anything change. If nothing did, the transaction is rolled back
and no row is written. If something did, it commits and writes a row, upserted so
a later run increments a `times` counter rather than adding a second. The row
carries a checksum of the file, and for a schema file that checksum is never read
back.

The author's second article classes `S` as a changeable type that runs if it has
not run or if its file changed. The code is one step off: a schema file is
applied on every pass whatever the history holds, the history recording the
outcome rather than gating the run.

*Example: `ex/p2/04-s-every-pass/`.*

## Change the file without changing the number, and nothing is left to go back to

Put the two preceding sections together and the consequence is the author's own,
written as a margin note at the end of his third article: if a schema changes
without a number, there is no rolling it back.

A schema file edited in place leaves no earlier declaration anywhere. The history
row keeps a path, a version, a digest and an outcome; it does not keep the YAML,
and for a schema file the digest is never compared. So the declarative path
forfeits even the rollback-like move the same article grants a repeatable script,
where making the recorded checksum differ makes the body deploy again: that lever
is real, and for a schema file there is none, because nothing is held to compare.

The convention that answers it is the author's, in the same margin note and in no
repository source: bump the version, and ship either the whole declaration again
or only the delta, which absence-means-unchanged makes legal. Bumping the number
keeps the earlier declaration addressable as a file; it reverses nothing, because
the generator emits no `DROP`, and no documentation says what re-applying that
earlier version with `--target` does, the append-only rule leaving the later
columns in place. That limit is **derived**.

The wider position in that article is **asserted**, with no incident, procedure
or measurement behind it: schema rollback is dangerous, because it is run by hand
and a mistyped version can delete everything, and unnecessary, because the real
answer is backup, deploy and restore, with a regular pushback of production data
into test and development, cleansed and obfuscated. The tool has no backup or
restore command, and the obfuscation step has no procedure anywhere in the
product, so it is advice rather than a shipped path. The imperative half - that
nothing reverses an applied `V` version - is chapter 01's.

## sge's own history table is declared in this format

The bookkeeping of the versioned half is itself non-versioned, the neatest
demonstration the repository offers. `sge_history` is a YAML table definition
compiled into the binary: seventeen columns, among them `times`, `checksum`,
`target` and `script_tag`, declared exactly as a user table is. At startup the
tool clones that definition, renames it to whatever the configuration says, and
deploys it through the same per-table code path any declared table takes. The
deploy is recorded as an `S` row whose version is the word `baseline` and whose
checksum is empty, there being no file to digest.

The operator surface is one subcommand: `prepare` creates the history table and
nothing else. The baseline example runs it against a configuration that
moves the table into a schema of its own, and its committed snapshot is that
renamed table with its seventeen columns. What the baseline row means beyond that
is elsewhere - chapter 02's adoption, chapter 03's lock.

*Example: `ex/p2/04-history-table/`.*

## The cluster declares its own schemas rather than migrating them

Three uses of the declarative path sit inside the product, and only one is this
chapter's. The crate is a linked dependency of the cluster daemon, which is why
the node schema gate can read a node's columns and primary key at all; that gate
is chapter 14's. The cluster's migration options are a configuration row the tool
reads with its cluster flag on; rolling across nodes is chapter 13's.

The one that belongs here is the server-function subsystem. It declares its own
tables in a YAML file compiled into its binary and applies them in process, with
triggers excluded and failfast off, so a difference the generator cannot converge
without destroying something is skipped rather than fatal, and a missing column
leaves its feature off instead of failing a startup. The reason recorded for
choosing this over hand-written DDL is the append-only rule itself: a database
that predates the columns gets them, and nothing is dropped. **Built
2026-10-13**, in that subsystem's 0.2.14, and **tested** - the nightly's
`92_rppd.sh` asserts on every node that the five tables exist and that a column
only the YAML declares is present.

Nothing published says whether re-applying one declaration on every node of a
multi-writer cluster lands the same schema on each. The tool connects to no
peer; that argument is chapter 12's.

## Where the argument fails

Seven places.

**A non-versioned apply leaves no proof of what ran.** The row carries a checksum
nothing reads, and is written only when something changed, so its absence is no
evidence either way. What shape the database is in is chapter 09's compare and
chapter 11's plan, not the history.

**Idempotence is asserted and unproven on PostgreSQL.** Where a second run is
checked to emit nothing, it is on the other two engines: the SQLite and MySQL
sample suites deploy every sample, read it back, apply it again and assert the
second run produced no statements - and neither suite is in the
continuous-integration matrix. No PostgreSQL test asserts it, and the example
harness compares snapshots without ever asserting an empty second run.

**A reviewed file can be a false statement of the database.** Every key in the
declared-on-create table is a way for a file to read as current truth and not be
it, with no run reporting the discrepancy.

**One file is a practice, not a property.** The tool reads a whole directory of
schema files, two of the sixteen example directories hold two each, and the
crate's single-file checks on row-access paths are disabled for the tool. At most
one schema file per version is read, so a directory with two at one version
silently loses one, as the documentation directory's three files at version 1.0
would.

**`concurrently: true` is refused by the model it runs in.** A concurrent index
build cannot run inside a transaction block, and every entry point to the
declarative path opens one, so the declaration is legal, passes validation and
fails at the server.

**The repository cannot presently demonstrate the merge argument.** The two
paired files kept as the worked example of two developers adding a column each
are byte-identical, and both already carry both columns - the post-merge state,
not the two inputs - while the note beside them describes a column each. Until
they are repaired, chapter 06 has no artefact for its merge section.

**There is no measurement of any kind.** Nothing times a declarative apply: no
cost for the catalog read on a large schema, no figure for a no-change pass, no
schema-size ceiling, no comparison against the equivalent scripts. Every
performance intuition a reader forms here is unmeasured.

*Example: `ex/p2/04-twice/`.*

## What follows

Chapter 05 takes the refusals this chapter left at the door: no `DROP` under any
option, and the primary-key case that proved the rule. Chapter 06 is the
two-developer merge against the versioned alternative. Chapter 07 is templates
and the escape hatch, with the price of giving up the single transaction; chapter
08 is what `data_file` becomes in the tool's hands. Chapter 09 is the snapshot
and compare that stand in for a chain, chapter 11 the plan that stands in for a
reviewer, chapter 12 backward compatibility and chapter 14 the node schema gate.
What to do after a change that succeeded and was wrong stays open for the
imperative half, where chapter 01 left it.

## Examples

Six directories, and none of them is built yet. Each needs a PostgreSQL server
and the tool's binary, none a cluster; `ex/README.md` defines the classes a built
example declares.

- `ex/p2/04-absence/` - the repository's two-file case as a lesson: the full
  declaration, then the one-column second file, the catalog read after each.
- `ex/p2/04-twice/` - the same file applied three times: to an empty database, to
  the database it just made, and once more. The second and third are the
  assertion no PostgreSQL test makes.
- `ex/p2/04-merge-clash/` - two authors, one table, a column each: the merge that
  works, the same-name-different-type merge and its parse error, and the three
  collisions that pass unremarked.
- `ex/p2/04-on-create-only/` - one declaration per row of the declared-on-create
  table, each against an object that already exists, each producing nothing.
- `ex/p2/04-s-every-pass/` - a schema file at a version already recorded, run
  again: the rollback when nothing changed, the row and its counter when
  something did.
- `ex/p2/04-history-table/` - `prepare` against an empty database, and the
  snapshot that reads the seventeen-column history table back as an ordinary
  declared table.

## Sources

Project material:

- `schema_guard/agent.md`, 34 K - the two rules, the API, what the generator
  emits per situation, the options and the ten traps. Its header says it was
  checked at 2.4.0 against a manifest reading 2.6.0, whose release notes say
  2.6.0 is not published, so the traps are read against the code.
- `schema_guard/src/` - `changes.rs` for the eleven fields and no field for a
  drop, `loader.rs` for the seven-stage catalog read, `table.rs` and `utils.rs`
  for the diff, the map that refuses a repeated column name, the error naming
  file, table and column, the comment filter and the identifier truncation, and
  `schema.yaml` for the validator schema and its reserved comment, with
  `README.md` §Merging YAML defined schema and data.
- `schema_guard/tests/` with `tests/common/mod.rs` against
  `.github/workflows/ci.yml`: `plan.rs` and `data_rows.rs` run on a throwaway
  cluster the harness builds, while the SQLite and MySQL sample suites carry the
  apply-again-expect-nothing assertion and sit outside the matrix.
- `sge/README.md` §§Usage, Schema files, Schema/Table deploy by definition
  restriction notice, YT Cluster, with `sge/agent.md`, 2026-11-23 - `prepare`,
  the per-table commit, the restrictions on an existing object, the cluster
  options row, no peer.
- `sge/src/lib.rs`, `dbm_log.rs`, `dbm_files.rs` and `hl_table.yaml` - the schema
  deploy that never reads the history, the rollback when nothing changed, the
  upsert that increments the counter, the checksum written and never compared,
  the version parser and its empty case, one schema file per version, and the
  history table's seventeen columns.
- `sge/examples/`, all sixteen surveyed, `schemas/` and `baseline/` in full;
  `sge/docs/` for the paired merge example and its versioned twins.
- `rppd/README.md` §Schema and `rppd/rppd/src/schema.rs` for the in-process apply
  and its 2026-10-16 build note, with `92_rppd.sh` R0 in the nightly;
  `yt-cluster/resilience.md` §Configuration (D4) for the cluster options row and
  `rdbm.md`, 2026-09-19, headed as analysis with nothing implemented.
- `cap/p4old/` articles 01, 02 and 03 - design position and worked practice,
  never measurement. The first supplies the closing rule and the merge argument,
  the second the script-type table this chapter corrects against the code, the
  third the rollback position and the margin note behind the rollback section.
  `yt/pillars.md` pillar 20 is the claim the first section answers.

To verify before publication: whether a second apply of a schema file to
PostgreSQL emits nothing, asserted in prose and checked on two other engines.
What re-running an earlier schema version with `--target` does once a later one
has been applied, and whether the derived limit printed here - that it reverses
nothing - is right. Whether the author stands by the rollback position, and
whether backup-deploy-restore is practice or a command the tool should grow. And
whether the paired merge files are to be repaired or their note corrected.

<!-- nav -->
*[&larr; 2.03 Versioned, immutable, repeatable](03-versioned-immutable-repeatable.md) &middot; [up: Part 2](00-part.md) &middot; [2.05 What the generator will not do &rarr;](05-what-the-generator-will-not-do.md)*
<!-- /nav -->
