---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "03"
order: 203
title: "Non-versioned schema control"
permalink: /cap/2/03-non-versioned-schema-control/
---

# 03. Non-versioned schema control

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

<figure>
<img src="/cap/img/p2-03-two-inputs.svg" alt="one YAML file and a seven-stage catalog read meeting in a diff that emits only the difference">
<figcaption><b>Figure 2.03.1.</b>
The two inputs of a declarative apply, and nothing else: one YAML file saying
what must exist, and the catalog read at the start of the run in seven stages,
meeting in a diff that emits the difference alone - with the slot a versioned
tool would keep its chain in left visibly empty.
</figcaption>
</figure>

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

*Example: `ex/p2/03-absence/`.*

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
table that changes nothing hands back no changes rather than an empty set. A
whole declaration applied a second time is **tested** the same way, and on
PostgreSQL as well as SQLite and MySQL: an end-to-end test makes a schema,
changes it in place, then applies the changed file again, where `migrate1`
reports no tables changed on PostgreSQL and no statement is prepared on either
of the others. The tool's plan digest is built from these
fields and not from the SQL, so a reviewer reads what the run decided rather than
parsing statements - chapter 11's subject.

<figure>
<img src="/cap/img/p2-03-eleven-fields.svg" alt="the eleven fields of the Changes type with a twelfth slot drawn as absent">
<figcaption><b>Figure 2.03.2.</b>
The whole vocabulary of a declarative apply: eleven fields of one type, handed
back per table touched, with the field a drop would need drawn as absent rather
than as switched off - and a table that matches reporting no changes at all
rather than eleven empty ones.
</figcaption>
</figure>

*Example: `ex/p2/03-twice/`.*

## One file, one call, one transaction, and no history row

The pure non-versioned path is one function call. `migrate1` takes a validated
file and a database URL, connects, opens one transaction, applies with default
options, commits, and returns the number of tables changed. Failfast is the
default, so a change the generator refuses returns an error and the single
transaction takes everything back. There is no version, no history table and no
record: nothing afterwards says the run happened, and what shape the database is
in is chapter 09's compare and chapter 11's plan rather than any history.
**Shipped**, and documented as one line of code.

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
author's line and a merge that keeps the wrong side. One merged file is applied
end to end and asserted, and it is the merge that works: the two schema files
the repository documents for the purpose each add one column to the base
declaration, `git merge-file` merges them as text without a conflict, and the
tool applies the merge, after which the table carries both authors' columns.
That much is **tested** - sge's `e2e` workflow, run `46928947673` of
2026-12-02, 51 assertions and none failed. The three that pass unremarked are
asserted nowhere, and nor is the refusal above.

*Example: `ex/p2/03-merge-clash/`.*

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

<figure>
<img src="/cap/img/p2-03-read-once.svg" alt="five declaration keys split between a column being created and a column that already exists">
<figcaption><b>Figure 2.03.3.</b>
Five keys, read on the way in and never again: against a column being created
every one is honoured, against a column that already exists each produces
nothing - while the table's own comment, the exception in the other direction,
is written whenever anything about the table changed.
</figcaption>
</figure>

The consequence is what a reviewer carries: a file can be a true statement of
intent and a false statement of the database at once, and reading it will not say
which. A column first deployed nullable stays nullable however the file is
edited, a default rewritten in the YAML reaches no existing row and no future
insert, and nothing reports that the declaration was read and discarded. What the
generator will not do under any option is chapter 05's.

*Example: `ex/p2/03-on-create-only/`.*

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
back. Because the row is written only when something changed, its absence is no
evidence either way.

The author's second article classes `S` as a changeable type that runs if it has
not run or if its file changed. The code is one step off: a schema file is
applied on every pass whatever the history holds, the history recording the
outcome rather than gating the run.

<figure>
<img src="/cap/img/p2-03-two-halves.svg" alt="one history table read by the script half of the tool and not by the schema half">
<figcaption><b>Figure 2.03.4.</b>
One history table, two halves of one tool: a `P`, `V` or `R` file whose
recorded checksum matches the file on disk is not run again, while a schema
file is applied on every pass whatever the table holds - the row recording the
outcome, written when something changed and absent when nothing did.
</figcaption>
</figure>

*Example: `ex/p2/03-s-every-pass/`.*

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

<figure>
<img src="/cap/img/p2-03-nothing-held.svg" alt="a schema file edited in place beside the four things its history row keeps">
<figcaption><b>Figure 2.03.5.</b>
What is left after a schema file changes without a number: a row holding a
path, a version, a digest and an outcome, and no copy of either declaration
anywhere - set against the bumped version beside it, which keeps the earlier
file addressable and still reverses nothing.
</figcaption>
</figure>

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
renamed table with its seventeen columns.

One thing has joined that snapshot since. From 2.6.0 a YAML snapshot opens with
its mark, a comment and not a key - `# sge-mark: {"version":"1.4","tag":"v1.4"}`
- carrying the last `V` version applied and the tag its `R` scripts last ran
with, read out of sge's history; no history, no mark. **Shipped.** Neither of
the two example directories this chapter quotes applies a `V` script, and
neither of their golden snapshots begins with a mark, while the goldens of
`simple`, `sql-and-yaml` and `versions` do; each golden is asserted by a byte
diff, so one job asserts the mark where the history has something to give and
its absence where it has not - **tested**, sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed. The reading this
chapter takes from it is the narrow one: the only history a snapshot carries is
the versioned half's, so a database the library path alone has touched has
nothing for a mark to be read from. That last step is **derived**, and the
snapshot itself is chapter 09's.

What the baseline row means beyond that is elsewhere - chapter 02's adoption,
chapter 03's lock.

*Example: `ex/p2/03-history-table/`.*

## The cluster declares its own schemas rather than migrating them

Three uses of the declarative path sit inside the product, and only one is this
chapter's. The crate is a linked dependency of the cluster daemon, which is why
the node schema gate can read a node's columns and primary key at all; that gate
is chapter 14's. The cluster's migration options are a configuration row the tool
reads with its cluster flag on, which is **tested**: in run `46928947673` each
of three nodes carried its own row, and sge applied a schema by it, a node at a
time. That assertion is a regression test as much as a demonstration - the two
settings it turns on were ignored as unknown until 2.6.0 made them sge options,
so the row went unread on a cluster, and what that cost is chapters 12 and 13's.
Rolling across nodes is chapter 13's too.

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

Whether re-applying one declaration on every node of a multi-writer cluster
lands the same schema on each has an answer now, for one case: on the
three-node cluster of that run the history of each node holds all three schema
files, and each node's snapshot comes back md5-identical, comments stripped, to
the first node's - one column narrowed, under `with_size_cut`, a node at a time.
**Tested**, and no wider than that: no other node count, no two rolls at once,
no ordering across groups. The tool connects to no peer; that argument is
chapter 12's.

What the tool does not do, the cluster is specified to, and one line of that
specification is this chapter's rule moved off the file and onto the row. It is
**design**: the behaviour is written down in sge's `rollout.md`, which is
documentation and changes nothing the `sge` command does; the cluster daemon's
code for it is written, and written against the released 2.6.0 library; it is
in no release; and no public check covers any of it, the topology test that
would cover it not having run, so no run id is cited for it here or anywhere.
The line itself: absence means unchanged is what lets a declaration name only
the new column, and said of a write while a roll is open it means that a row
leaving the roll's new column at its constant default is applied on a node that
has not got the column yet - so a write on a migrated node that touches none of
it commits on every node, where before the first node to gain a new column
failed every write naming it until the roll was done. The mechanism that decides
that, and everything it refuses, are chapters 12 and 13's.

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

Three are **verified**. One stands on a committed test that `cargo test` runs
today - the second apply that changes nothing, asserted against a throwaway
PostgreSQL cluster. The other two quote the golden files a shipped example
directory's own `test.sh` diffs, the repository's two-file case and the history
table read back as an ordinary snapshot, and the end-to-end runner puts every
one of the sixteen example directories past a fresh PostgreSQL 14 on every push
and once a day, so both of those comparisons are now made by a job rather than
by hand. Two are **simulated** and were run while this chapter was written -
the merge parse, with its one refusal and three acceptances, and the schema
path's commit-or-rollback across four passes. The sixth is **illustrative**: one
declaration per row of the declared-on-create table, written to be run and not
run. `ex/README.md` defines the classes.

- `ex/p2/03-absence/` - the repository's two-file case as a lesson: the full
  declaration, then the one-column second file, the catalog read after each.
- `ex/p2/03-twice/` - the same file applied three times: to an empty database, to
  the database it just made, and once more. The apply that must change nothing
  is now asserted on PostgreSQL by a committed test, not only on the two other
  engines.
- `ex/p2/03-merge-clash/` - two authors, one table, a column each: the merge that
  works, the same-name-different-type merge and its parse error, and the three
  collisions that pass unremarked.
- `ex/p2/03-on-create-only/` - one declaration per row of the declared-on-create
  table, each against an object that already exists, each producing nothing.
- `ex/p2/03-s-every-pass/` - a schema file at a version already recorded, run
  again: the rollback when nothing changed, the row and its counter when
  something did.
- `ex/p2/03-history-table/` - `prepare` against an empty database, and the
  snapshot that reads the seventeen-column history table back as an ordinary
  declared table.

## Sources

Project material:

- `schema_guard/agent.md`, 34 K - the two rules, the API, what the generator
  emits per situation, the options and the ten traps. Its header says it was
  checked at 2.4.0 while the manifest beside it reads 2.6.1, so the traps are
  read against the code. That repository's crate is `schema_guard_tokio`; the
  crate this chapter's library claims rest on is `schema_guard`, published from
  sge, and its 2.6.0 has been on crates.io since 2026-12-02 and is the newest
  version there - **external** evidence rather than a reading of a repository.
- `schema_guard/src/` - `changes.rs` for the eleven fields and no field for a
  drop, `loader.rs` for the seven-stage catalog read, `table.rs` and `utils.rs`
  for the diff, the map that refuses a repeated column name, the error naming
  file, table and column, the comment filter and the identifier truncation, and
  `schema.yaml` for the validator schema and its reserved comment, with
  `README.md` §Merging YAML defined schema and data.
- `schema_guard/tests/` with `tests/common/mod.rs` against
  `.github/workflows/ci.yml` and `e2e.yml`: `plan.rs`, `data_rows.rs` and
  `e2e_evolve.rs` run on a throwaway cluster the harness builds, both workflows
  installing PostgreSQL, while `e2e.yml` adds `--features slog,sqlite,mysql` and
  a MySQL service, so the SQLite and MySQL sample suites that carry the
  apply-again-expect-nothing assertion are reached rather than left outside the
  matrix.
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
  `sge/docs/` for the paired merge example and its versioned twins;
  `sge/e2e/run.sh` with `sge/.github/workflows/e2e.yml` for the cases cited
  here - E1 every example directory on a fresh PostgreSQL, E2 the documented
  merge, Y1 and Y2 the roll across three nodes.
- `rppd/README.md` §Schema and `rppd/rppd/src/schema.rs` for the in-process apply
  and its 2026-10-16 build note, with `92_rppd.sh` R0 in the nightly;
  `yt-cluster/resilience.md` §Configuration (D4) for the cluster options row and
  `rdbm.md`, 2026-09-19, headed as analysis with nothing implemented.
- `cap/p4old/` articles 01, 02 and 03 - design position and worked practice,
  never measurement. The first supplies the closing rule and the merge argument,
  the second the script-type table this chapter corrects against the code, the
  third the rollback position and the margin note behind the rollback section.
  `yt/pillars.md` pillar 20 is the claim the first section answers.

Three questions this list carried are answered. A second apply of a schema file
to PostgreSQL emits nothing: `schema_guard/tests/e2e_evolve.rs` makes a schema,
changes it in place and applies the changed file again, and the third call
reports no tables changed - **tested**, under both of that repository's
workflows. The paired merge files have been repaired: each now adds one column
to the base declaration, which is what the note beside them says, so the choice
between repairing them and correcting the note has been made. And sge's
end-to-end runner and the workflow that calls it are in the repository and
released with 2.6.0: run `46928947673` of 2026-12-02 ran them, 51 assertions
and none failed, so the merge step and the class of two of this chapter's
examples rest on a job that has run rather than on one that is written.

To verify before publication: what re-running an earlier schema version with
`--target` does once a later one has been applied, and whether the derived limit
printed here - that it reverses nothing - is right. And whether the author stands
by the rollback position, and whether backup-deploy-restore is practice or a
command the tool should grow.

<!-- nav -->
*[&larr; 2.02 Versioned, immutable, repeatable](02-versioned-immutable-repeatable.md) &middot; [up: Part 2](00-part.md) &middot; [2.04 What the generator will not do &rarr;](04-what-the-generator-will-not-do.md)*
<!-- /nav -->
