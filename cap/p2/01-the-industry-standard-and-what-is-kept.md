---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "01"
order: 201
title: "The industry standard, and what is kept"
permalink: /cap/2/01-the-industry-standard-and-what-is-kept/
---

# 01. The industry standard, and what is kept

> Flyway's file names run here unchanged, and that parse is the only claim about
> Flyway itself SGE tests rather than asserts. What it keeps is four
> properties: an ordered set of immutable files, a checksum per file, the history
> in the target database itself, promotion as the replay of an artifact that
> already ran. What it refuses is the changeset chain and the down migration,
> both argued from mechanism with nothing measured under them. Nothing prices
> the JVM that is dropped, no Flyway project has been run end to end, and the
> comparison table is the vendor's own and undated. The sharpest fact is a
> default: the product page calls a changed checksum a hard stop, and on the
> PostgreSQL path that refusal is off unless it is turned on.

## The standard is four properties, not a tool

What is kept from Flyway is not a feature list. It is four properties, and each
can be held or dropped on its own.

**Scripts are an ordered, immutable set of files**: the version comes from the
file name, the order from the version, and a file that has run is not edited
afterwards. **A checksum identifies each file**, so "has this run" is a question
about bytes rather than about a name. **The history lives in the target database
itself**, as a `select` rather than a file on somebody's laptop. **Promotion
moves an artifact that has already run**, instead of re-running a directory
against the next environment and hoping it matches.

The fourth holds only because of the second and third together. The history is
per target - its row carries a `target` column, and a run reads only the rows
naming its own - so one directory applied to staging and then to production is
the same files twice, recorded twice, rather than a script regenerated for each.
The table and that column are **tested** - the expected `pg_dump` the product's
baseline example is diffed against holds the `target` column, and the cluster
case reads a node's own history back with a `select`: sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed. That a run reads
only the rows naming its own target is **shipped**, in the history read itself.
Promotion as replay is the vendor's own framing and **asserted**, with nothing
in the repository exercising an environment chain.

The author's own reading of both competitors is narrower than any of this: they
track script execution, to stop a script running twice. The rest of this chapter
is the three places where this one does something else. The script types, their
order and the history row itself are chapter 03's.

<figure>
<img src="/cap/img/p2-01-four-properties.svg" alt="the four kept properties as blocks, with two of them feeding the fourth">
<figcaption><b>Figure 2.01.1.</b>
The four properties kept from the industry standard, each holdable or droppable
on its own - and the one dependency between them: promotion as the replay of an
artifact holds only because the checksum identifies the file and the history is
per target.
</figcaption>
</figure>

## Flyway's file names run unchanged, and where that stops

The compatibility claim is narrow, and it is the only claim about Flyway with a
test behind it. A unit test tagged for Flyway pins the parse: `V1_2__init.sql`
is version 1.2, `V3__more.sql` is 3.0.0, and the unversioned repeatable
`R__view.sql` is version 0 - which matters, because a `--target` of 1.0.0 holds
`V1_2__init.sql` back and still lets `R__view.sql` through. A script in a
sub-directory parses the same, a name without the double underscore fails the
load, and `x.y` is refused rather than guessed at. **Tested**, in the unit tests
that need no database. A four-part version is refused too, **derived** from the
parser rather than pinned by a test.

The `S` prefix collides with Flyway, and the order of events runs the opposite
way from how the collision reads. `S` has meant the YAML schema in SGE since
about 2018, years before Flyway gave the same letter to an SQL snapshot. It is
not a position taken against Flyway's meaning: the letter was in use first, for
the declarative form, and it kept that meaning. What follows is narrow and
mechanical - the filter claiming `S` files accepts only a `.yaml` name, so a file
written with the other meaning matches no filter. The filter is **shipped**; the
precedence of the letter is **asserted** by the author.

So "a full replacement of Flyway" is tested at the file name and asserted
everywhere else, and nothing anywhere reads Flyway's own history table - a
decision rather than an oversight, which the adoption path below is built
around.

*Example: `ex/p2/01-flyway-names/`.*

## The changeset chain is refused, and the guard SQL does not have

The declarative half refuses Liquibase's central structure, and the vendor's own
feature list states it: no changeset as a predefined linked list, no unique
version or order required on a schema file, one file easy to handle with `diff`
and `merge`. The file itself - one mutable declaration with no version at all -
is chapter 04's.

The reason is in the author's article series rather than in the product
material, and it is an argument about SQL rather than about either competitor.
`ADD COLUMN IF NOT EXISTS` exists; `ALTER COLUMN ... IF EXISTS` does not. So an
alteration cannot be written in a form safe to re-run, and the only way to make
one safe is to attempt the create and guard it - which puts that guard into
every file touching the column, so the complaint is maintenance rather than
correctness. The create-table script cannot be reused either, since re-running
it with `IF NOT EXISTS` adds no column, and `DROP COLUMN IF EXISTS` can delete
data or fail on a foreign key. So a task gets a file of its own and the file
count grows per ticket, against one declaration edited in place.

One clause on the collision, which chapter 06 owns: two developers declaring a
column of the same name with different types meet in one merged declaration,
where a reviewer resolves them; as two scripts they never meet, and the
collision reaches the database instead of the review.

All of that is the author's assertion and his own worked example, with nothing
measured, and the missing `ALTER COLUMN ... IF EXISTS` is a property of SQL
rather than of a migrator, so none of it is printed here as a statement about
either tool.

<figure>
<img src="/cap/img/p2-01-chain-vs-declaration.svg" alt="a chain of changesets against one declaration edited in place">
<figcaption><b>Figure 2.01.2.</b>
The structure that is refused, against the one that replaces it: a chain of
changesets, each a link identified by an id and an author, where the state of a
table is read by reading all of them - against one mutable declaration with no
version at all, where a later ticket edits the file rather than appending to it.
</figcaption>
</figure>

## The second refusal: no UNDO, and clearing a checksum instead

There is no down migration and no source describes one. That is **not built** -
considered, refused, reason given - and the reasons are four. A rollback is
dangerous: it is usually a manual undo, so a version typo (1.0 where 10 was
meant) can delete everything, and dropping the tables and columns just added is
worse on production than honouring backward compatibility. It needs the same
testing a deploy script does, including the judgement "are we deleting something
still in use" - harmless to get wrong off production, too late on it. It is not
a restoration but a forward script to a state the developer believes matches the
one before the deploy. And the application shipped after the schema needs the
column, so undoing the schema breaks the application rather than slowing it, and
takes any rows written into that column since. So the scripts get written and
never run. What is worth rehearsing instead is backup, deploy, restore - and off
production, a regular pushback of production schema and data into test and
development, cleansed and obfuscated.

The code agrees. The history's `source_type` is documented as pre-deploy,
schema, version, repeatable and after-migrate, with no undo type; the
per-engine path knows schema, version and repeatable only; the one occurrence
of "rollback" in the README is a transaction's.

What stands in for an undo starts from the standard's second property, and it is
where the model's claim and its default part company. A script's checksum is the
base64 of its MD5, recorded on that script's history row - **tested**, against
the digests of known byte strings. The refusal built on it is optional. A
versioned or pre-deploy script whose bytes changed after it ran is refused only
when `checksum` is turned on; the default is off, and with it off the history has
a row, the checksums differ, and the changed script is passed over, nothing run
and nothing said. Both halves are **tested**, by one test asserting the refusal
with the setting on and the silent pass with it off. The product page states the
property without the setting: immutability is enforced, and a version already
applied under a different checksum is "a hard stop, not a warning". That is the
newer per-engine path, which has no such setting and refuses outright; it is the
PostgreSQL path only when `checksum=true`. So a reader who assumes Flyway's
validate-on-migrate behaviour carries over, or who takes that hard stop as
unconditional, will be wrong on this path until the setting is turned on.

A matching checksum is the only skip, and a row whose run failed is not read at
all, so a script that failed once runs again. Which is why the author's
rollback-like practice works: when a function's body has to go back to its
previous version, clear the checksum on its history row and the next `migrate`
re-deploys what the file now holds. It does **not** work on a versioned or
pre-deploy script, which is **derived** from the code rather than stated
anywhere - such a row is refused or passed over whatever its checksum says, so
the row has to be removed rather than cleared. The article adds its own limit in
the margin: a schema file changed without a new number leaves nothing to go back
to. This is what answers Flyway's `repair` and Liquibase's `clearCheckSums`,
both named from industry familiarity, and there is no `repair` subcommand - the
commands are `migrate`, `prepare`, `plan`, `snapshot`, `info` and `diff`. Which
type is skipped, re-run or refused is chapter 03's; what an operator does after
a roll that succeeded and was wrong is chapter 14's, and on a cluster the two
reserved chapters'.

*Example: `ex/p2/01-checksum-clear/`.*

<figure>
<img src="/cap/img/p2-01-checksum-default.svg" alt="one changed script down four paths: hard stop, silent pass, refusal, re-deploy">
<figcaption><b>Figure 2.01.3.</b>
The sharpest fact in the chapter, drawn: one script whose bytes changed after it
ran, sent down the paths the sources describe - the product page's unconditional
hard stop, the PostgreSQL path with the setting off, and the same path with it
on - beside the repeatable script, for which a moved checksum is the trigger
rather than the offence.
</figcaption>
</figure>

## The comparison table, read honestly

Ten rows are published on the product page, reproduced here as the vendor's -
undated, naming no version of either competitor - with a column of this book's
own saying what the difference in each row is.

| row | Flyway | Liquibase | SGE | difference |
|---|---|---|---|---|
| SQL execution tracking | yes | yes | yes | none |
| Can create SQL for you | no | one migration | whole database, one file | capability |
| Full control of the SQL | yes | no | yes | capability |
| Full `psql` support | no | no | yes | capability |
| Built-in ETL | no | no | yes | category |
| Can create the target database | no | no | the history one too | category |
| Schema comparison | no | a change set between instances | YAML dumps compared | capability |
| Copy of the history journal | no | yes | yes | capability |
| JVM or heavy dependency | required | required | a binary and `psql` | packaging |
| Open source | community edition | community edition | MIT | licensing |

The first row is no difference at all, and the two **category** rows are the
ones most easily misread: a "no" against built-in ETL or creating the target
database says the competitor does not take that job on, not that it does it
badly. Chapter 08 has the ETL.

The schema-comparison row is the one the articles expand. Flyway compares no
schemas - it tracks the versions of the scripts it migrated; Liquibase compares
two live databases and generates the migration between them; SGE writes the
schema into a readable text file, and those files can be compared in any order,
edited and deployed. Two live databases against two texts, so the comparison is
only as good as the dump; chapter 09 has its limits. Since 2.6.0 that text says
more about where it came from: a YAML schema dump opens with a mark naming the
last version applied to that database and the tag its repeatable scripts last ran
with, and each column carries its indexes - **shipped**, with no mark where there
is no history to read one from.

The licensing row is MIT, with no license key, activation or expiry, against
"community edition only" twice; the page adds that there is no split into free
and pro as both competitors' paid editions have, and no source names a feature
either edition holds back. Nothing establishes that any row still holds of a
current competitor release, so the table is **asserted**.

## The row the table does not have: how many databases

The published rows say nothing about engine coverage, which is the first question
the `psql` row raises: if SQL reaches the server through the database's own,
native client, what happens on a database that is not PostgreSQL. The answer is
three engines, and a different shape of support on two of them.

|  | Flyway | SGE |
|---|---|---|
| engines covered | many, through one JDBC driver layer | three: PostgreSQL, MySQL, SQLite |
| how SQL reaches the server | a driver | the engine's own client, the native DB client - `psql`, `mysql`, `sqlite3` |
| declarative schema | none | the same YAML schema on all three, converted on apply |
| what the two newer binaries leave out | - | sge's config file, its data files, compare, digest, and the git and zip script sources |

Flyway's list is the longer one, and the narrower list is a trade made knowingly.
What it buys is two things. The YAML schema is one declaration on all three
engines, converted for the target when it is applied - chapter 16 is that
conversion, its refusals and what a target loses. And SQL is handed to the
engine's own, native client rather than to a driver, so a script is not
reinterpreted on the way to the server and the client's own syntax works
unchanged: this is what the author calls a transparent pipeline, and it is the
mechanism under the table's `psql` row. A fourth engine is named on the tool's
own not-built list, and chapter 16 has it.

The breadth of Flyway's support is the vendor's claim, **external** and as
undated here as the rest of the table. All three binaries are **tested**, each
against its own engine in the same run: sixteen example directories on a fresh
`postgres:14`, `sge-sqlite` against a file database, `sge-mysql` against
`mysql:8.4` in Docker, and on each of the three a YAML schema applied and the
schema read back out. Those two cases carry the regression test for another of
2.6.0's fixes: a second run applies nothing again, and a plan taken after the
run names no file, where before a plan read any statement about the history
table as the table being missing and listed every file to run again. Chapter 16
has it. What the two newer ones leave out is **shipped** - the tool lists the
gaps itself. That the narrower coverage is worth the pass-through
is **asserted** by the author.

<figure>
<img src="/cap/img/p2-01-transparent-pipeline.svg" alt="a driver layer against three engine clients, with the schema above both">
<figcaption><b>Figure 2.01.4.</b>
The row the published table does not have: how the SQL reaches the server. A
driver layer that reinterprets a script on the way, against the engine's own,
native client handed the script unchanged - and above both, the one YAML
declaration that is converted for whichever of the three engines is being applied
to.
</figcaption>
</figure>

A YAML schema also lets a program manage its own database's schema itself, at
startup - above all in early development and delivery, and in microservices,
where each service has its own database. SGE will also create the database when
it is absent: that is the `createdb` option, which chapter 10 turns off for a
dry run. It is especially useful for microservices, and the author calls the
feature unique. Database creation is **shipped** - `sge/README.md` lists it
among the key features and `sge/src/lib.rs` reads `createdb`; the startup
convenience and the uniqueness are **asserted** by the author.

## Liquibase's YAML, key by key

Liquibase arrives in these sources as more than table rows in one place: a
six-row key mapping from the author's migration article, re-checked here against
the declarative library's own schema definition and still exact.

| Liquibase YAML | SGE YAML |
|---|---|
| `databaseChangeLog` | `database`, the root document level |
| `changeSet` | `schema`, with `schemaName` and `owner` |
| `changes` | `tables`, the list of tables |
| `id`, `author` | not used |
| `createTable`, `addColumn` and the rest | `table` |
| `column:constraints` | `column:constraint`, with `foreignKey.references` |

Three fields are listed beside the mapping rather than inside it, as additions
this format has and the mapping pairs with nothing: a column's `defaultValue`,
its `description` and its `sql`. A foreign key carries its own `sql` beside
`references`. The constraint key is singular here against Liquibase's plural,
and `id` and `author` go unused because there is no chain for them to identify a
link in. The file is validated against the library's own schema definition
before anything is deployed, and a key that definition does not contain is
refused by name - **tested**. A wrong indent fails earlier, as a parse error.
The mapping itself is **asserted** by the article and **derived** as still
exact.

That is the whole of Liquibase here. Its other changelog formats, its
preconditions, contexts and labels, its placeholders and callbacks are described
nowhere in this estate, so the comparison stops at the mapping.

*Example: `ex/p2/01-liquibase-keys/`.*

## No JVM, no JDBC: one binary, and the programs it calls instead

One version in five forms - a Debian package, an rpm, a Docker image, a static
tarball and the crate - from one static musl binary of about 10 MB, the Alpine
image about 12 MB. No JVM, no Python, no NodeJS. The stated requirement is Linux
on x86-64 with the PostgreSQL client installed. **Shipped**, and the binary this
chapter is about is PostgreSQL's: each other engine gets a binary of its own,
which is chapter 16's.

One version in five forms is not one moment, and 2.6.0 is the example: the
crate was on crates.io at 16:53 UTC on 2026-12-02 and the Docker image only at
20:09, a little over three hours later, because the image build's first two
attempts failed and its third is the one that published it. Those two times are
**external** - the registry's own, and the `Publish sge` run `46928949685`,
whose third attempt finished that build at 20:09:06Z. The cause, an expired
Docker Hub login on the build host, is the author's account of it and
**asserted**.

Dropping JDBC has a price, stated as a limitation rather than buried: `psql`
must be installed beside the binary, and the limitations line reads "Postgres DB
only, psql client required". The image carries `psql` and deliberately not
`sqlite3` or `mariadb-client`, because those Alpine packages have unfixed
high-severity vulnerabilities, so there the other engines deploy YAML schemas
and not `.sql` scripts.

The design reason for shelling out is in the code, and it is two reasons rather
than one: the binary stays small, about 10 MB being a stated selling point, and -
the source's own ordering, more important than size - it inherits the operator's
existing credentials, so there is no second authentication model to configure.
Chapter 10 owns the sources themselves. What no source does is price
the JVM: the product page's line about no JVM to install, tune or pause for
garbage collection is about this estate's own Rust components, so the table's
JVM row is a packaging fact and not a cost.

## The migrator is a separate binary, and one tool for many databases

The "what is kept" half of this chapter's title is usually read as "no JVM". The
stronger argument in the sources is about where the migrator lives: if the code
that changes the schema is inside the application, and the application restarts
to pick the change up, then either it supports running two copies at once or a
failing script delays the restart, and that delay is the outage.

Two companion points travel with it and belong elsewhere: generation that only
creates and adds, which is chapter 05's, and the schema-changing account kept
apart from the application's, which this part has no chapter for yet. What
keeping that code out is claimed to buy is less downtime, the schema credentials
out of the application, and a deploy that can go database, check, application,
check. That is the adoption model: one out-of-band tool against many service
databases, because separating the database work into one tool is easier than
loading every microservice with deploy settings and algorithms.

The default is **tested**: `logdb` is `primary` or `copy`, `copy` is the
default, and `db_target` takes the target's host and database name as soon as a
log database is named - which is how the history row's `target` column can say
which database each row is about. The product's own log-database example, in
the same `e2e` run, migrates with one named, dumps the external history and the
local one, and diffs them; the only difference it allows is the line `psql`
prints about what it connected to. With `logdb=primary` the history table is
not created on the target at all - **shipped**, and demonstrated by no example;
the row-level detail is chapter 03's and chapter 10's. The article's own note
is against the feature: it is more reliable to keep the history beside the
schema, and the dedicated database is for the narrower case where the target
must not be touched and the files are YAML schemas and repeatable scripts. The
web application it proposes on top, for reading schema versions across
environments, is **design** and **not built**.

The two adoption models are nowhere compared, and the framing that Flyway,
Liquibase, Rails, Django and Entity Framework share one embedded model is this
book's own: the article names none of them.

*Example: `ex/p2/01-logdb/`.*

## Taking over a database that already runs

`prepare` creates the history table and nothing else, in the schema and under
the name the configuration gives rather than only the default - which the
tool's own baseline example demonstrates, putting it in a schema of its own
under another name and dumping the result: that table, its sequence, its
primary key and nothing more. **Tested** - that example is one of the sixteen
the end-to-end runner starts on a fresh `postgres:14`, and the dump it takes is
diffed against the file committed beside it, in run `46928947673`. The expected
files the examples are diffed against were refreshed for 2.6.0, so what that run
asserts is what the published build writes rather than what an older one did.
Its first row is the baseline, carrying no checksum, and chapter 03 owns that
row.

Then the second folder. Where a project's existing SQL files already begin with
`R`, `V` or `P`, the new files go into a different folder so nothing already
applied is run again; from there the choice is to declare the schema in YAML or
to keep writing SQL as before. For a Flyway project the two folders are what
makes the transition gradual: Flyway keeps running in parallel until every
script it created is in production, and new scripts go to the new tool.

Adoption therefore leaves Flyway's history where it stands, and the new tool's
begins at the baseline row. Out-of-order insertion is accepted by construction -
a file the history has not seen runs whatever its version. The article calls
that a setting on by default; there is no setting of that name, and nothing to
turn off.

*Example: `ex/p2/01-second-folder/`.*

<figure>
<img src="/cap/img/p2-01-two-folders.svg" alt="two script folders, two histories, one database">
<figcaption><b>Figure 2.01.5.</b>
Taking over a database that already runs: the inherited folder and the other
tool's history left exactly where they stand, the new folder and a history that
begins at the baseline row, and the parallel period that ends when the last
script the old tool created is in production.
</figcaption>
</figure>

## Where the single-database model stops: the cluster

Everything above assumes one database - one connection, one history table, one
target - and promotion as the replay of an artifact is an argument about
environments in sequence rather than about nodes at the same time. A cluster
breaks that, which chapter 01 settled: a rolling migration means the cluster
serves a mixed schema for the whole roll, and shortening that window does not
make the change safe.

What the tool does about it is narrow. With the cluster option set it reads the
cluster's own migration options from one row of the cluster configuration table
and applies YAML schemas by them, so it judges a schema difference by the same
options the cluster does. That it reads them at all is 2.6.0's repair:
`yt_cluster` and `yt_config_table` had been ignored as unknown keys, so on a
cluster the `sg_migration` row was never read and a column narrowed under
`with_size_cut` was refused like any other narrowing. **Tested**, on three
nodes, by the assertion that is that repair's own regression test: with the
cluster's `sg_migration` option set to `with_size_cut`, all three narrow the
same column, and a standalone PostgreSQL carrying no such row refuses the same
two schemas with `SG-E044` - run `46928947673`, one narrowing across three
nodes and nothing wider. It connects to no peer: in that run sge is invoked
against one node's own database at a time, from outside, and rolling node by
node is the cluster's work rather than the tool's.

The part of it built here is the diff file: two snapshots compared, with a
verdict on whether the change between them is backward compatible. It is
**shipped** in 2.6.0 - the crate `schema_guard` 2.6.0 went to crates.io on
2026-12-02 and is that crate's newest version there - and four of its
judgements are **tested** in the same run: a narrowed type gives
`compatible: false` and names the column, a column added nullable gives
`compatible: true`, the file carries the marks its two snapshots took from the
roll's own scripts, and a `--diff_before` with no `--diff_after` is refused.
The rest of the verdict it can return is shipped and not covered by that run;
chapter 09 has it.

The roll that consumes the file is **design**, and the design is further along
than that word alone says: the code of the cluster's half is written against
this 2.6.0 and waits on a release, with no public check behind it. What it buys
is one sentence long. The roll declares its new columns to every node before the
first node migrates, so a write on a migrated node that leaves a new column
alone commits on every node - where before, the first node to get the column
failed every write that named it until the roll reached the last node. None of
that has run in public: not the declaration, not the trial node that produces a
diff file for a roll that brought none, not the verdict, not the forced roll and
its paused writes, and the topology test written for all four has not had a
first run. Restricting a rollout to one cluster and checking that nodes and
versions are compatible are chapter 13's and the two reserved chapters', with
the roll itself.

## What is argued rather than measured

No UNDO, the case against the embedded migrator, and one out-of-band tool
against many service databases are the author's design position, argued from
mechanism and from worked examples on his own schema, with no measurement, no
incident and no restart timing behind any of them, and no account of a team that
moved off either tool onto this one.

## What follows

Chapter 03 takes the script types, their order and the history row, the separate
history database's row-level detail with them; chapter 04 the declarative file
that has no version at all. Then 05 what the generator refuses to do; 06 the
merge case reduced to a clause here; 07 templates and the custom-SQL escape
hatch; 08 the ETL two rows of the table stand on; 09 the schema-comparison row
and the diff file; 10 where the scripts come from; 11 the plan and the double
check; 12 backward compatibility, with the two-phase deploy and the
breaking-change list the articles carry. Chapter 13 and the two reserved
chapters take the roll.

## Examples

Four are **verified**, lifted from the name-parse unit tests and from the
product's own `prepare` and log-database examples, each naming the test or the
case that runs it. Two of those four stand on unit tests that `cargo test`
runs; the other two stand on the product's own example directories, each
started on a fresh `postgres:14` by the end-to-end runner, which asserts the
outcome each of them names - so what those two carry is an assertion that
passed on a named run, not a transcript somebody kept. The fifth is
**simulated** - a program with no database, run here, which recomputes the four
digests the product's own test pins. Where a directory also carries the hands-on
version, a `plan` or a `migrate` an operator would run, it shows no output: this
machine has no PostgreSQL and no container runtime. `ex/README.md` defines the
classes.

- `ex/p2/01-flyway-names/` - the parse as the test asserts it: the names that
  work, one in a sub-directory, the target that holds a versioned script back
  and lets the repeatable through, and the two refusals.
- `ex/p2/01-liquibase-keys/` - a Liquibase changelog beside its translation, key
  by key, with the singular `constraint` marked, the three added fields, and an
  unknown key refused by name.
- `ex/p2/01-checksum-clear/` - the practice and its limit: a repeatable script
  re-deployed after its row's checksum is cleared, the same done to a versioned
  row where nothing happens, and the run repeated with the setting off.
- `ex/p2/01-second-folder/` - `prepare` against a history table the
  configuration names, the baseline row read back, and a second folder whose
  scripts run while the inherited folder's do not.
- `ex/p2/01-logdb/` - the history in a database of its own, from the
  repository's `logdb` case: the copy it demonstrates, the primary mode beside
  it, and the `target` column per row.

## Sources

Project material:

- `sge/README.md` - the Flyway note, the key features and limitations, the
  commands, the package forms, the git source and why it is shelled out to, the
  cluster options and the boxed warning, the license. `sge/version.md` is the
  tool's own release log, and its 2.6.0 line is the release the `v2.6.0` tag of
  2026-12-02 names, published the same day: the crate `schema_guard` 2.6.0 is
  on crates.io, not yanked, and is that crate's newest version - an **external**
  fact, read from the registry rather than from the repository. `sge/TODO.md`
  item 00 and `sge/rollout.md`, dated 2026-12-01, carry the rollout.
- The author's release note for 2.6.1, `cap/sge261.md` - the day's changes, the
  2.6.0 release and its three fixes, and the rollout's YT Cluster part, which is
  where this chapter's design claim about the roll comes from. 2.6.1 itself adds
  documentation and no code: the command `sge` and the crate `schema_guard` are
  2.6.0's, so no claim here about what the tool does rests on it.
- `sge/.github/workflows/e2e.yml` and `sge/e2e/` - the end-to-end harness, on
  `main` since 2026-12-02 and tagged with that release: a fresh `postgres:14`
  per example directory, a three-node cluster from the published
  `dbinvent/yt:1.21` image, `sge-sqlite` against a file database and
  `sge-mysql` against `mysql:8.4`. The run this chapter cites throughout is
  `46928947673` of 2026-12-02 - 51 assertions, none failed, 94.30% of lines
  covered against the workflow's own gate of 85%.
- `sge/src/` - the code every claim was checked against: `dbm_files.rs` for the
  Flyway-tagged test, the `.yaml` schema filter and the version parse;
  `dbm_log.rs` for the checksum, its optional refusal, their two tests and the
  history read; `xdb.rs` for the per-engine decision; `hl_table.yaml`,
  `dbm_cfg.rs`, `main.rs`, `dbm_git.rs`. `schema_guard/src/schema.yaml`,
  `column.rs` and `lib.rs` carry the Liquibase mapping and the validation;
  `sge/examples/baseline/` and `logdb/` are the `prepare` and external-history
  cases.
- The author's article series, as extracted prose carrying no date line:
  *Parallel backend development* for the SQL guard argument, *Code in the
  database* for the rollback refusal and the clear-the-checksum practice, *From
  a pet project to production* for the two-copies-or-outage mechanism,
  *Microservices, DevOps and monitoring* for the log database, *Migrating from
  Flyway and Liquibase* for what both competitors are for, the key mapping and
  the two folders. `cap/p4old/README.md` maps each article to the chapters it
  feeds and lists what in them has gone stale.
- `dbinvent/scripts/content/sge.mjs` for the four properties, the declarative
  feature list, the ten-row table, the enforced-immutability and hard-stop
  statements and the system requirements; `yt/pillars.md` pillars 18 and 30;
  chapter 01 of this part for the mixed window.

External: none. Flyway's and Liquibase's documented behaviour - validate on
migrate, undo as an edition feature, CRC32 checksums, `repair` and
`clearCheckSums`, baseline semantics - is background here, named from industry
familiarity. Nothing in this estate cites either vendor's documentation, so no
statement here describes what either tool does today.

To verify before publication: whether any row of the table still holds against a
named, dated competitor release; whether the page's unconditional hard stop or
the PostgreSQL path's default is the intended behaviour; whether clearing the
checksum is meant to work on repeatable and schema scripts only; whether not
importing Flyway's history is permanent or not yet built; and whether the crate
builds beyond Linux on x86-64.

<!-- nav -->
*[up: Part 2](00-part.md) &middot; [2.02 Versioned, immutable, repeatable &rarr;](02-versioned-immutable-repeatable.md)*
<!-- /nav -->
