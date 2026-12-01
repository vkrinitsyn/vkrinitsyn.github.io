---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "06"
order: 206
title: "Mixing declarative and imperative"
permalink: /cap/2/06-mixing-declarative-and-imperative/
---

# 06. Mixing declarative and imperative

> The two models are not two tools and not two repositories: they are file-name
> prefixes in one directory, run in one order by one command and recorded in one
> history table. What that costs to review is this chapter's subject. It settles
> the routing - which change belongs in a declaration, which in a versioned
> script, and why a schema with one trigger in it is a hybrid whether its author
> intended one or not - and then names the two round trips where one half
> silently undoes the other, the two skips that produce no error at all, and the
> two commit boundaries a mixed run has. The practices it prints are the author's
> own, asserted rather than measured: no source compares a hybrid schema with
> either model used alone, and nothing cross-checks a script against a file.

## One directory, and a prefix that routes each file

The tool states its own shape in a line: it combines two ways. Declarative for
rapid development, with schema definition, comparison and versioning; imperative
for full review and control, with script execution tracking filtered by version
and tag. Both are **shipped**, and neither is a mode you switch between.

What makes them one object is the directory. A file's name carries its kind, then
its version, then `__` and a name, and `sge migrate` applies what it finds in the
order the kinds imply - chapter 03 owns the letters and that order. There is no
second tool, no second history table and nothing in a configuration file
declaring this schema a hybrid one: a hybrid schema is a directory with more than
one prefix in it.

The repository ships that directory as a runnable case.
`sge/examples/sql-and-yaml/` holds a `P` script, two `S` files, two `V` scripts,
an `R` script and an `after.sql`, with a `test.sh` that migrates them and then
diffs two committed expectations - a YAML snapshot of the result, and a filtered
`pg_dump` of the same database. It is **tested** as one of the tool's own example
tests, and the all-`V` directory beside it ends by pointing at both the all-`S`
one and this one.

*Example: `ex/p2/06-one-directory/`.*

## Which half you reach for is a question about the project's stage

The decision is not made per object but per stage of the project, and the author
states it that way in the article that takes a database from a pet project to
production. Early, three things argue for the declaration. The schema changes
often, and generating the SQL from a definition removes a step from every change,
which matters most when several people are changing it at once. Other people's
changes are read far more easily in a structured file than in SQL, or in the
schema-shaped code of a programming language. And the whole structure fits in one
file, which no chain of scripts does.

Once the database carries load, one thing argues against it, and it is the
review: every statement that will run there should be known in advance, and
checking the scripts once on a pre-production database is less work than a dry
run before every deploy and a reading of what it proposes. The article concedes
generation at that stage on one condition - that it create and add only, never
dropping and never making an incompatible change - and chapter 05 is where that
condition is held against what the generator actually does. Two further reasons
in the same list belong elsewhere: a program that carries its own schema-change
code and has to restart, the part's no-downtime material, and the split between
schema-changing and application accounts, its security material.

This is a **design position**, the author's own, written when the product had
another name, and no file in `sge`, `schema_guard` or the cluster integration
restates it. It is also a direction of travel rather than a rule: it names no
trigger, no threshold and no procedure for the move, and does not say the
declarative half is ever dropped. A reader can agree with it; nobody can execute
it.

## P before S, and what a declaration cannot create at all

Within one version the kinds run in a fixed order - `P`, then `S`, then `V`, then
`R`, then the `after` scripts - and the hybrid consequence of that order is a
licence: a declaration may reference an object the format has no syntax to
create, provided a `P` script creates it first.

The worked case is in the mixed directory. `P1_0__sp.sql` creates a trigger
function, `set_updated_at()`, and the `uuid-ossp` extension; `S1_0__schema.yaml`
then names that function in its trigger's `proc:` and uses `uuid_generate_v4()`
as a column's `defaultValue:`. Neither object can be declared, and the migration
succeeds because the `P` file ran first - which that file states in its own
opening comment, naming stored procedures, functions and extensions as what it
is for. The article series supplies a second pair of the same shape. What `P` and
the `after` scripts buy beyond this is chapter 07's.

How long the list of undeclarable things is, is published, and chapter 04 is
where it is read off. The part that decides routing is this: the library that
migrates an `S` file parses, and does not act on, the schema-level `functions`,
`procedures`, `views` and `sequences`, among others, and the validator's own
schema carries those keys under a comment reserving them for future use. So
everything on that list reaches a database through a `P`, `V` or `R` script or
not at all - the largest single reason a schema of any size is a hybrid one
whether its author intended that or not. Two entries are the library's boundary
rather than the product's: the tool around it does act on `data_file`, chapter
08's subject, and on a table's `transaction` key.

One entry was meant to stop being on the list. The author's marginal note in the
article on code in the database records both halves: there is no code in the
schema today, and one could be put there - structured, a function's body, or a
git link to it. That is **design**. The validator admits the shape; no code acts
on it.

An `S` file is therefore not self-contained. Reading it alone does not tell you
whether it will deploy, because whether the objects it names exist is a fact
about files with other prefixes.

## What has to leave the declaration, and where it goes

Two further kinds of change leave the declarative half, for unrelated reasons.
With the undeclarable list they are the whole of why a directory ends up mixed.

The first kind is invisible to the comparison. A `nullable: false` against a
column the database already holds as nullable produces nothing; so does a changed
`defaultValue`, a changed `sql` suffix, or a composite primary key, all of which
are used only when their object is created. That is **shipped** behaviour, each
case recorded in the library's trap list as verified in the code, and chapter 04
is where the whole set is established, chapter 05 the refusals around it.

The routing rule they force is this chapter's, and it has two halves. Each of
those changes is a `V` script or it is nothing - and the `V` script alone is not
enough. The `S` file has to be edited in the same change so that declaration and
database agree afterwards, or the next comparison undoes the script. That second
half is **derived**: both behaviours are documented, their composition is not.

The second kind is code that lives inside the database. An `R` script's job, in
the author's words, is `CREATE OR REPLACE FUNCTION`, and that is the whole of
where triggers, stored procedures and functions live in this model, since none of
them can be declared. Whether a given `R` is edited in place or copied under a
new version - the choice turns on whether its body depends on the schema change
going out with it - is chapter 03's question. What belongs here is the
consequence: a schema with one trigger function in it already has an SQL script
in its directory, so a hybrid is less often a decision a team makes than a fact
about the schema it inherited. The mechanism is **shipped and tested** -
`sge/examples/sp/` writes an `R` file from one source, migrates, asserts the
function's return value, overwrites the file with a second body, migrates again
and asserts the new value.

## Three mutability contracts in one directory

One directory, three different answers to whether a file may be edited after it
has run. A `P` or `V` script fails the migration when its file changed after it
ran, and `--checksum=no` turns that check off. An `R` script runs again whenever
its file changes. An `S` file is compared with the database on every run, and
editing it is how it is used at all. All three are **shipped**; chapter 03
establishes each.

The hybrid consequence is a review consequence. A reviewer reads three kinds of
diff in one directory, and the same edit means three different things. A changed
`V` is a mistake unless the checksum check is off. A changed `R` is a deployment.
A changed `S` is a request whose effect depends on the database it meets - and
the author adds the sharpest case of that in a note to himself: an `S` file
edited without changing its number leaves nothing to go back to.

On top sits a practice the author states twice and nothing enforces: write SQL
that is safe to run twice. A script that opted out of the single transaction and
failed partway has committed part of its work, and on the next migration it is
re-executed from the first line of the file - where it can stop earlier than it
did before, because the statements at the top may be the ones already applied.
Hence `ADD COLUMN IF NOT EXISTS` and the guarded forms throughout. The practice
is **asserted**, exercised by no test in the tool; what giving up one transaction
per file costs is chapter 07's.

*Example: `ex/p2/06-three-contracts/`.*

## Two developers, one column each

The case the author argues from is the smallest one available: two developers,
one table, a column each. In the declarative model both edit the same `S` file,
and the format's own notes make the claim that follows - aggregate changes from
multiple committers, and tolerate the order they execute in. YAML merges like any
other text, and the author's own worked comparison of the two edited files is
labelled a merge conflict: a human resolves it, before anything reaches a
database.

The repository holds that case at `sge/docs/`: a base `S` file, and the same two
changes written the other way as one `ALTER TABLE ... ADD COLUMN` script each,
one column in each script. What it no longer holds is the middle. The two
developer YAML files beside the base are byte-identical today, both already
carrying `name` and `code` - the merged result, not a column each - while the
directory's own README still describes them as two developers' changes. The
intermediate states survive only as four figures in the article, which are
screenshots of a document diff.

Against the declarative half the author sets the cost of a script per ticket,
which is chapter 02's argument; one note on it belongs here, because the two `V`
scripts in `sge/docs/` carry no guard at all.

What stays is the collision, and it needs stating precisely because it is easy to
overclaim. Two authors declaring the same column name with different types is not
admissible. Merged into one declaration the two column entries sit on the same
lines of the same file, so the clash is visible while the change is being merged
and is cheap to avoid. As two separate scripts it produces no text conflict
whatever - the files do not overlap - and it is first seen when the second script
runs and fails. What the declarative half buys is not that the error is caught;
it is that it is caught by a merge rather than by a deployment. That is the
review argument for a hybrid leaning declarative, a **design position**, and
nothing measures it.

*Example: `ex/p2/06-two-models-one-merge/`.*

## Two hazards, one in each direction

Both halves can undo the other, and the two cases do not look alike.

In the first direction the declaration wins. The library's own table records that
a database `NOT NULL` against a file declaring the column nullable produces
`ALTER COLUMN ... DROP NOT NULL`, never for a primary-key column, and the cluster
integration says the same of a deploy under default options - a `NOT NULL` the
YAML does not have is dropped. So a constraint added by a `V` script is removed
by the next `S` deploy of a file that declares that column without
`nullable: false`. That is **derived**: both statements are documented, the round
trip between them is not, and nothing in the tool runs a `V` and then an `S` in
one directory to show it. The unguarded drop itself is chapter 05's.

In the second direction the script loses. An `S` file declares a table or a
column, a later SQL script drops it, and the next run recreates it, because the
`S` file is compared with the database every time while a `V` will not run twice
and an unchanged `R` will not either. The author states both the case and his
remedy: remove the entity from the `S` file, rather than merely dropping it in
SQL. Underneath sits the rule the declarative half rests on - a YAML deploy never
drops what the file leaves out.

Together they are one instruction: a change that removes something is two edits,
the script that removes it and the declaration that stops asking for it. Chapter
05 states that as the contract rule for a single database and chapter 12 places
it in the expand-and-contract sequence. What this chapter adds is that both
hazards are hybrid-only: neither can happen in a directory with one prefix in it.

*Example: `ex/p2/06-round-trip/`.*

## One run is not one transaction

The two halves do not reach the database the same way. YAML goes through the
`schema_guard_tokio` library on a driver connection, inside a transaction. SQL
scripts go through `psql`, a separate process. A mixed run therefore has at least
two commit boundaries, and a `V` script that fails after a successful `S` deploy
in the same run leaves the schema change committed and its own work rolled back.
That is **derived** from the architecture description of 2.4.0; no source gives a
mixed run a single boundary, and no test exercises that failure.

Each side has a control over its own boundary, and they are not the matched pair
they are sometimes presented as. On the SQL side a file opts itself out with a
first-line comment - the reader of that line is **tested** by a unit test - and a
run can override the file with one of two values. But the code reads that first
line only for `V` files, so a `P`, `S` or `R` script always runs in one
transaction whatever its first line says. On the YAML side the choice is per run
or per table, and it has three values rather than two.

## The two silent skips a hybrid invites

Two of the library's traps are specifically hybrid traps: they fire when an
object the declaration needs was made by a script instead, and neither produces
an error.

A foreign key is added only when the referenced table is in the same YAML run,
because the referenced primary key is read from the YAML and not from the
database. An `S` file declaring a foreign key to a table a `V` script created is
skipped, with the migration reported as successful. And data rows declared in an
`S` file are inserted only in a run where that table had a DDL change, so
dictionary rows added to a table whose shape did not move do not arrive; chapter
08 owns those rows.

Both are **shipped** behaviour, both marked verified in the library's code, and
neither is demonstrated by any example directory. Neither is a failure anybody is
paged for, which is why they belong in a chapter about review: the migration says
it worked, and it did everything it was willing to do.

## What the record does not say

Two records exist after a mixed run, and neither answers the question a reviewer
of a hybrid schema asks first. The snapshot does not say which half made what.
Run the mixed directory, and the column `extra`, which a `V` script added with a
`NOT NULL` and a default, stands in the YAML snapshot indistinguishable from the
columns the `S` file declared; the second `S` file never mentions it and does not
lose it. What the snapshot leaves out matters as much. In that same directory the
committed YAML expectation carries no trigger and no function, while the
committed `pg_dump` expectation carries the trigger, the unique constraint, the
extension and the function's whole body - each a product of the `P` script or of
the `S` file's own `sql:` and trigger blocks. The example's `test.sh` diffs both,
so the contrast is **tested** rather than asserted; how little a snapshot reads
back is chapter 09's.

The history row does not say what code is installed. The history table carries
the source, the target, the kind, the version, the checksum, a script tag, who
ran it and when, whether it succeeded, how long it took and how big it was - and
no column for a body. For a `V` script that is enough: the file is immutable and
the checksum identifies it. For an `R` script holding a function it is not,
because the file has been overwritten and the row describes the overwrite. That
gap is the stated purpose of a practice the author asks for and the repository's
own stored-procedure example carries as a hint in its first lines - put comments,
a ticket number, a version or any information about the code into the body. The
comment inside the function is then the only way to learn which version of that
code a database runs. **Asserted**, enforced by nothing; chapter 03 owns the
history columns.

*Example: `ex/p2/06-what-the-record-says/`.*

## Where the argument fails

Seven places, listed here rather than later because a reader deciding whether to
run a hybrid schema should have them first.

**The practices are asserted, not measured.** They come from a dated article
series whose figures are screenshots of a document diff. Nothing reports review
time, reviewer error rate or an incident caused by a hybrid schema.

**Nothing cross-checks the two halves.** No linter, validator or report tells an
operator that a `V` script contradicts an `S` file, or that the next `S` deploy
will drop a `NOT NULL` a `V` script added. The review is one person reading two
kinds of file whose rules differ, unaided.

**Both round trips are unexercised.** The mixed example directory covers happy
paths only. Each behaviour above is documented on its own; the composition is
tested nowhere, and neither is the second commit boundary.

**The repository has lost the merge case's middle.** The two developer files are
the merged result, so that comparison leans on screenshots instead - against a
README in the same directory that still describes them as a column each.

**The stage criterion is not a rule.** A direction of travel, no trigger, no
threshold, no procedure, and no statement that the declarative half is ever
dropped. Agreeable as guidance; not a decision procedure.

**No source lays out a large hybrid schema.** One `S` file or many, how to name
and order them, where the `V` scripts sit beside them: none of it is written
down. The one documented ordering consequence is the foreign key's, and it
constrains what may be split rather than advising how to split it.

**Every review artefact here is a single-node one.** The cluster's worker refuses
by name the options that produce them: the dry-run and snapshot settings are on
its list of what is **not part of a roll**. The plan, the dry run and the
snapshot a hybrid schema is reviewed with are done to one database before a roll,
never during one.

## What follows

Chapter 03 carries the script-type letters, the within-version order, the three
mutability contracts and the history columns this chapter reads from, and the
author's rule for when a repeatable script is copied under a new version instead
of edited. Chapter 04 is the declarative model on its own terms: the keys the
format admits and does nothing with, and the changes an existing object never
sees. Chapter 05 is the generator's refusals, the unguarded `NOT NULL` drop, no
`DROP`, and absent meaning unchanged. Chapter 02 weighs the versioned-script
chain as a model and carries the cost of a script per ticket; chapter 07 the
templates, the `sql:` escape hatch, the `P` and `after` letters and the price of
giving up one transaction per file; chapter 08 the dictionary rows the second
silent skip disqualifies; chapter 09 the snapshot; chapter 11 the dry run and the
plan; chapter 12 expand and contract, whose contract step is the two edits above.

Three things this chapter hands outside itself. The author's rollback argument -
that a schema rollback on a production database is dangerous and unnecessary,
with clearing a checksum to re-deploy a version as the nearest thing to one -
belongs to the part's undo question, which no chapter yet owns. The two-phase and
blue-green deploys the stage article ends with belong to the rollout material.
And the privileged-against-application account split belongs to the security
chapter the part's plan asks for and does not have.

## Examples

Five directories, and **none is written yet**. Four can be built from the tool's
own example directories, which run as its tests, so they can carry real output;
the merge case has to supply its own middle. `ex/README.md` defines the classes.

- `ex/p2/06-one-directory/` - the mixed directory end to end, and then the
  licence the order buys shown by removing it: the `P` script taken out, and the
  `S` file that named its function failing.
- `ex/p2/06-three-contracts/` - the three mutability contracts as three edits to
  one directory, each re-migrated; then a file that opted out of the single
  transaction and failed partway, with the guarded statements and without them.
- `ex/p2/06-two-models-one-merge/` - the column-each case with its middle
  restored: two edits to one `S` file merged, against two `V` scripts that
  produce no text conflict. Then the same-name-different-type clash both ways.
- `ex/p2/06-round-trip/` - the two hazards, one run each, both ending with the
  remedy: an edit to the declaration.
- `ex/p2/06-what-the-record-says/` - the snapshot, the `pg_dump` and the history
  rows of one mixed run side by side, with the question marked on each: which
  half made this column, and which version of this body is installed.

## Sources

Project material:

- `sge/README.md` - the two ways the tool combines, in its own words; *Schema
  files*, and the two restriction notices bounding a deploy by definition and a
  snapshot. `sge/man/en.h2m` adds the within-version order and the mutability
  contracts (1), `data_file` (12), and the rule that a schema file creates what
  is missing, alters what differs and drops nothing it leaves out (13).
  `sge/version.md` line 1 puts the tool at 2.6.0, which `sge/rollout.md` records
  as not published.
- `sge/examples/sql-and-yaml/` - the runnable mixed directory. Every statement
  here about what a snapshot keeps and what only a `pg_dump` keeps is read from
  the two expectations its `test.sh` diffs. Beside it `sge/examples/sp/`, the
  re-runnable round trip and the hint comment asking for a version and a ticket
  number in a function's body, and `sge/examples/versions/`, which points at both
  the declarative directory and the mixed one.
- `sge/docs/` - the merge case: the base `S` file, the two developer files that
  are byte-identical today, the two `V` scripts that are the same change written
  the other way, and the README that still describes a column each.
- `sge/src/` - `hl_table.yaml` for the history table's columns and the absence of
  one for a script's body; `dbm_log.rs` for the first-line opt-out, read only for
  `V` files, and for its unit test; `i18n/en_clc.yaml` for the two transaction
  options. `sge/agent.md`, for 2.4.0, carries the two commit boundaries.
- `schema_guard/agent.md`, state of 2026-11-21 - what the migration generates in
  each situation and the ten traps marked verified in the code; `src/schema.yaml`
  for the keys reserved and not implemented; `yaml.md` for the claim that the
  format aggregates changes from several committers.
- `yt-cluster/sge_worker.md`, status of 2026-11-04 - the `NOT NULL` dropped under
  the cluster's defaults, and the settings that are not part of a roll.
- `cap/p4old/01` to `04` of the author's article series, with
  `cap/p4old/README.md` - the stage criterion, the merge case's intermediate
  states as figures, the type collision, the second hazard with its remedy, the
  re-runnable-safe practice, and the marginal note on code in the schema. Design
  position and worked practice, not measurement, and predating the current code.

External:

- PostgreSQL documentation, `ALTER TABLE` - that `ADD COLUMN IF NOT EXISTS`
  exists while no `IF EXISTS` form of `ALTER COLUMN` does. The guarded-form
  practice uses nothing else.

To verify before publication: whether the two developer files in `sge/docs/` are
restored to a column each, since the repository contradicts that directory's own
README. Whether the stage criterion is still the author's position as stated
here, and whether he will name a trigger or a threshold for the move. Whether the
structured function body or git link is still intended, since it is printed here
as design on the strength of one marginal note. And whether a cross-check between
a `V` script and an `S` file is wanted: it would answer both round trips at once,
and it is the one tool this chapter asks for and does not find.

<!-- nav -->
*[&larr; 2.05 What the generator will not do](05-what-the-generator-will-not-do.md) &middot; [up: Part 2](00-part.md) &middot; [2.07 Table templates and custom SQL in a schema &rarr;](07-table-templates-and-custom-sql-in-a-schema.md)*
<!-- /nav -->
