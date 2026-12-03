---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "02"
order: 202
title: "Versioned, immutable, repeatable"
permalink: /cap/2/02-versioned-immutable-repeatable/
---

# 02. Versioned, immutable, repeatable

> A migration tool's contract lives in two places: the name of a file, and a
> row in a table. This chapter publishes both - five script types with five
> different promises about how often each one runs, one order by version and
> then by type, seventeen columns of history keyed by target, type and version,
> and one checksum that decides whether a script which already ran may run
> again. The checksum is an identity check and not a tamper seal; the only
> lever over it is to clear the recorded value, and that lever points different
> ways for different types. A version added below one already applied is
> accepted in silence. Nothing checks that a re-runnable script is safe to run
> twice, although the contract requires it. No source measures any of this, so
> no figure for what a migration costs appears here.

## The name is the whole declaration

A script declares everything about itself in its file name. The grammar is
`<type><version>__<name>.<ext>`: the first byte of the base name picks the
type, the extension confirms it, a double underscore ends the version, and a
single underscore inside the version is a dot. The version is filled out to a
semver - `1` becomes `1.0.0`, `1.2` becomes `1.2.0` - so `V1_2__orders.sql` is
a versioned script at 1.2. Flyway's names are read as Flyway writes them, its
unversioned repeatable `R__name.sql` at version `0.0.0`.

Nothing inside the file is consulted to decide any of it: no manifest, no
changeset header, no declared dependency between scripts. The two questions an
operator asks - what will run, in what order - are answerable from `ls`. The
scan reads sub-directories too by default; `--source_recur=no` stops at the top
level.

| name | the scan |
|---|---|
| `V1_2__orders.sql` | version 1.2, a versioned script |
| `V1__orders.SQL` | version 1: the extension matches case-insensitively |
| `R__view.sql` | version `0.0.0`, repeatable, below every target |
| `S1_0__schema.yaml` | version 1.0, a schema declaration |
| `S1_0__schema.yml` | no type at all: passed over in silence |
| `after.sql`, `after_each.sql` | the after scripts, by name, with no version |
| `After_Each.SQL` | passed over in silence |
| `Vfirst.sql` | `SGE-E203`: the scan stops, nothing is deployed |

Five of those rows are **tested**, by checks that run on every push to the
repository, and three of the eight cost an afternoon each. An `S` file must end
in exactly `.yaml`, so one written `.yml` or `.sql` is invisible rather than
wrong. A name with a type letter and the right extension but no `__` aborts the
run before a statement is issued. And the after scripts are matched by a
lower-cased key and then by a case-sensitive suffix, which is where
`After_Each.SQL` goes. The other three rows are **derived**: the mechanism under
each is in the scan, but no test feeds it an uppercase `.SQL`, an `S` file
written `.yml`, or `After_Each.SQL`.

The adoption hazard follows from the same mechanism, and it is the author's own
warning. If a project already keeps files beginning `P`, `V` or `R` - the
Flyway convention - or `S` with a `.yaml` extension, the first run claims that
whole tree, recursively, and applies everything in it. The working answer is a
second folder, with the old tool keeping its directory until nothing in it is
left to deploy.

The grammar's third component, the patch level, has one worked example
anywhere, in the author's article rather than in the code: `P1__prepare.sql`,
`S1_0__schema.yaml`, `V1_0__indexes.sql`, `R1_0_1__random.sql`. No shipped
example directory and no test scenario uses a three-part version. The names are
printed here and the bodies are not; the article's index statement is
incomplete SQL.

*Example: `ex/p2/02-names/`.*

## Five types, five different promises

The types are not five flavours of one thing. Each makes a different promise
about how often it runs, and the promises are what a reviewer approves.

| code | file | runs | recorded |
|---|---|---|---|
| `P` | `.sql` | once, before the schema file of its version | yes |
| `S` | `.yaml` | every run: catalog compared, difference applied | on change or failure |
| `V` | `.sql` | once | yes |
| `R` | `.sql` | again whenever the file's bytes change | one row, updated in place |
| `D` | `.csv` | with the `S` file of its version | yes, keyed by file name |
| after | `.sql` | every run, and it cannot fail the migration | no |

Three of these are additions to Flyway's set, and what each adds is a position
in the order around the schema file. Flyway has `V` and `R`: versioned SQL that
runs once, repeatable SQL that runs again when its bytes change. This tool keeps
both, runs them after the schema, and adds the three Flyway has no slot for.

| code | what it adds | why it exists |
|---|---|---|
| `P` | SQL *before* the schema file of its version | a table has to exist, or be reshaped, before a declaration can be applied to it |
| `S` | the YAML schema itself | the declarative form, which is the subject of this part |
| `D` | data | a CSV loaded with the table its version declares |

So a version is applied in one order, and the order is the contract: `P` first,
then `S`, then `V` and `R` as Flyway would run them, then `D`.

<figure>
<img src="/cap/img/p2-02-five-types.svg" alt="six script codes in the order they run, with Flyway's two marked off from the three additions">
<figcaption><b>Figure 2.02.1.</b>
The six codes in the order one version applies them, each with the promise it
makes about how often it runs and whether it is recorded. Flyway's `V` and `R`
are marked off from the three slots this tool adds around them, and the after
script sits outside the recorded region entirely.
</figcaption>
</figure>

The run is three steps:

1. **Scan the versions**, from the last one applied up to `--target`, or to the
   last one found when no target is given.
2. **Apply each version in turn**, and inside a version the types in the order
   `P`, `S`, `V`, `R`, `D`.
3. In practice **`V` is what runs**. Most versions carry versioned SQL and
   nothing else, and the other four slots stay empty - which is why the tool
   reads as a Flyway replacement at the surface and diverges underneath.

The order is **tested**: `sge/examples/sql-and-yaml/` applies `P`, `S`, `V` and
`R` at one version, and `sge/examples/etl/` loads a `D` file with the table its
version declares, both on a fresh PostgreSQL in sge's `e2e` workflow, run
`46928947673` of 2026-12-02, 51 assertions and none failed. That `P`, `S` and
`D` are the additions is **derived** by comparing the two sets; the reason each
was added is **asserted** by the author.

The tool states this itself, one line per type, in `sge help migrate` and in
the man page. The contract also predates the code: the author's article on
versioning prints the same types with a mutability column of its own, where `P`
and `V` are the not-mutable kind that runs once and is refused if it changed,
and `S`, `R` and the after scripts are the mutable kind that runs again when it
changes. That is a **design position** stated before the implementation this
chapter reads, which is why the types can be called intended rather than merely
observed.

Two corrections against the code. The article's set has five types; the code
writes six codes, because `D` - a CSV loaded with its table - gets a history row
of its own, inside the `S` step, as the help says in as many words. And the
after type is advertised more widely than it exists: the history table's own
column description promises an `A: After-Migrate` row, and nothing writes one.

`D` files and the ETL rules over them are chapter 08's; what an `S` file may
declare is chapter 04's, and what its generator refuses to do is chapter 05's.

## The order is version by version, and `--target` cuts the scan

The outer loop is the sorted union of every version the scan found, held in a
sorted set, so it is semver order and not directory order. Inside one version
the types run `P`, then `S`, then `V`, then `R`, then `after_each`; `after.sql`
runs last of all, after the history transaction has committed. The tool prints
the order as `(P)->(S)->(V)->(R)->(after)`, and the author's article states it
as a numbered design, in a table, before the code that implements it.

One shipped directory proves it by dependency rather than by assertion, and CI
gives that proof a run of its own. In `sge/examples/sql-and-yaml/` all four
types sit at version 1.0: the `P` file creates a trigger function and an
extension, the `S` file declares a table whose trigger and column default need
both, the `V` file alters that table using the extension's function, and the
`R` file updates a row the `V` file inserted. No other order runs at all, so a
green run of that directory is the order - and sge's `e2e` workflow makes one
on every push and on a daily cron, deploying the four files to a fresh
PostgreSQL 14 and diffing the schema they leave against the YAML and the SQL
shipped beside them. The test scenarios check the same arrangement rather
than merely running it - at version 1.2 a `V` script inserts into a table its
own version's `S` file declares - against a live PostgreSQL the test starts for
itself, on every push.

<figure>
<img src="/cap/img/p2-02-one-version-chain.svg" alt="four scripts at one version, each needing what the one before it did">
<figcaption><b>Figure 2.02.2.</b>
One version from `sge/examples/sql-and-yaml/`: the `P` file's function and
extension, the `S` file's trigger and column default that need them, the `V`
file's alter and insert that need the table, and the `R` file's update that
needs the row. No other order runs at all, which is why the example is worth
more than the table.
</figcaption>
</figure>

`--target` is applied while the directory is read, not while it runs. Each
phase has its own filter - `--pre_deploy`, `--schema_deploy`,
`--version_deploy`, `--rr_deploy` - and each defaults to `--target`, itself
`*`. A file past the target is therefore never loaded: not skipped at execution
time, absent. Two consequences follow. A repeatable with no version in its name
is `0.0.0` and below every target, so a target holding the schema at 1.1 does
not hold the mutable repeatables back. And because the filter is per phase, a
schema taken to 2.0 with versioned scripts held at 1.4 is one command.

<figure>
<img src="/cap/img/p2-02-target-gates.svg" alt="one directory, four phase filters, and what reaches the run">
<figcaption><b>Figure 2.02.3.</b>
`--target` is applied while the directory is read, not while it runs. Each
phase has its own filter, defaulting to `--target`, so a file past its filter
is absent from the plan rather than skipped in it - and an unversioned
repeatable, which is `0.0.0`, passes every filter there is.
</figcaption>
</figure>

One behaviour the help does not mention: `after_each` runs at the end of every
version, and a second time inside the same version when a `P` file ran there.
That is **derived** from the two call sites, and covered by no test.

*Examples: `ex/p2/02-order/`, `ex/p2/02-target/`.*

## Immutable means the checksum is checked

The identity of a script that ran is the base64 encoding of its MD5 digest,
kept in `sge_history.checksum`. It is **tested** against fixed digests, pinned
deliberately, so that changing the hashing library cannot make every applied
script read as modified. Everything the word immutable means here is one
comparison between that recorded value and the file on disk now:

| the file against its recorded row | `P` and `V` | `R` |
|---|---|---|
| no row | runs | runs |
| checksum equal | skipped | skipped |
| checksum differs, `--checksum` on | the migration fails | runs |
| checksum differs, `--checksum=no` | skipped | runs |
| recorded checksum cleared | fails, or skipped with `--checksum=no` | runs |

The last row is the same comparison as the third - an empty recorded value
differs from any computed one - and it is the only lever an operator has over
any of this. It is the author's own rollback-like move: to put a function back
to an earlier version, clear the recorded checksum for its row and deploy
again. The table is the whole of the lever's asymmetry. On an `R` it re-runs
the script, which is what the move is for; on a `P` or a `V` it fails the
migration; and with the check turned off it skips rather than re-runs, which is
the trap. `--checksum=no` does not mean apply my changed script, it means do
not look. The default is on.

<figure>
<img src="/cap/img/p2-02-checksum-fork.svg" alt="one comparison, two outcomes, forking by script type">
<figcaption><b>Figure 2.02.4.</b>
The whole of what immutable means here: one comparison between the recorded
checksum and the file now. The branch is identical for every type until the
point where `P` and `V` leave it, a cleared checksum rejoins the same branch as
a changed file, and the schema path never reaches the comparison at all.
</figcaption>
</figure>

A failed row is not in the already-deployed set a run reads, because that query
selects on `ok`: a script that failed is retried and its row updated in place,
one that succeeded is not. This is also why the check is an identity check and
not a tamper seal. MD5 answers whether these are the same bytes, which is the
question being asked, and says nothing about whether somebody arranged for them
to be.

*Example: `ex/p2/02-checksum/`.*

## Why code lives in the database, and what that does to versioning

The repeatable type exists because of a position about where logic belongs.
Triggers and stored procedures remain in wide use, the author's article argues,
for three reasons: they run inside the database and so move less data to get
more throughput, they enforce data consistency continuously rather than per
caller, and they are independent of the backend's release cycle. All three are
**asserted** - a design position and worked practice. Nothing in this material
measures what in-database code costs or saves, and the article's own
illustrations are diagrams.

What the position creates is a versioning problem, and the article names it:
procedure code now has to be versioned against each particular database. A
function is not a row and not a column. It has no catalog shape for a
declaration to be compared against, and it is replaced wholesale rather than
altered. The answer is `CREATE OR REPLACE FUNCTION` applied again whenever the
text changes, which is the `R` contract exactly, and the tool's shipped example
for the type is a stored function written that way.

## Repeatable means "when it changed", and there are two kinds

An `R` script runs when the history holds no successful row for its type and
version, or when that row's checksum differs from the file's. The row is then
updated in place, with `times = times + 1`, rather than appended: one script
keeps one row for the life of a target, and `times` is how many runs it has
had. The same comparison that refuses a changed `V` falls through for an `R`,
and that is the entire difference between the two types.

`sge/examples/sp/` is the round trip, and it is **tested**: `R1__sp.sql`
written from one source file, migrated, overwritten from a second, migrated
again, and the function's answer diffed against a golden file for each pass -
all of it on a fresh PostgreSQL in sge's `e2e` run `46928947673`, on every push
and on a daily cron. What that run compares is the two answers; the history row
behind them, with `times` at 2, is printed by the directory's own after script
and diffed against nothing. Only the after scripts run every time
unconditionally, and they are the ones recorded nowhere - no row, no checksum,
and a failure in them does not fail the migration.

Then the choice the type forces, which the article states and the order above
makes mechanically true. A versioned `R` runs after its own version's `S` and
`V`, so it may use anything that version introduced:
`sge/examples/etl/R1__view_ddl.sql` is the worked case, a view selecting
columns the `S` file at the same version declares, which could not be a mutable
repeatable without breaking on every database that has not reached that
version. A mutable `R`, the kind edited in place to keep the file count down,
has the opposite obligation - stay compatible with every database it may land
on. The author's rule for telling them apart is one sentence: if the function
starts using fields that appear in 1.1, copy the file under a new name.

Two obligations go with such a file, and the tool enforces neither. The SQL
must be safe to run again, and the body should carry version and ticket
comments so the code version in a given database can be read back out of it.
There is no mention of idempotence anywhere in the tool's source, README, man
page or documentation: no lint, no check, no example of an unsafe repeatable
failing. The shipped example carries the comment habit as a comment about the
habit, which is a convention and not a rule.

*Example: `ex/p2/02-repeatable/`.*

## A schema file is not gated by its checksum

The `S` path does not consult the checksum at all. Every run parses the YAML,
loads the information schema, compares them and applies the difference, then
writes its history row directly rather than through the comparison above. The
checksum is still computed and still stored; nothing reads it back. A row is
written only when something changed, or when the deploy failed - so an `S` row
does not record the last time the file was read, it records the last time the
file changed the database.

The article draws the consequence the code leaves implicit, and it is a limit
rather than a detail: with no checksum gate on the `S` path, the lever of the
previous section does not exist for a schema file. A declaration edited without
a new version number cannot be put back by clearing a recorded value, because
no recorded value was ever consulted. What a declaration can and cannot express
is chapter 04's, and why that asymmetry is deliberate is chapter 05's.

## One row per target, type and version

The history table is seventeen columns, published as a declaration rather than
as a migration, and read back out of a live database by the test scenarios'
golden files:

| column | what it holds |
|---|---|
| `id` | the row's serial primary key |
| `source` | the file name, as the scan read it under the source directory |
| `target` | `--db_target`, a free-text label, and part of the key |
| `source_type` | one character: `P`, `S`, `V`, `R` or `D` |
| `version` | the version, as the scan first spelled it |
| `checksum` | base64 of the file's MD5; empty on the baseline row |
| `script_tag` | `--script_tag`, or the revision a git source deployed from |
| `catalog` | `--db_catalog` |
| `executed_on`, `executed_by` | when this row last ran, and who the run said it was |
| `created_on` | when the row was first inserted |
| `ok` | whether the last run of it succeeded |
| `msg` | the client's own words on failure, cut to the column's width |
| `took_sec` | whole seconds the script took |
| `times` | runs of this row, from 1, incremented on every update |
| `size` | the file's length in bytes |
| `scheduled_on` | declared, and written by nothing |

The key is the triple `target`, `source_type`, `version` - by `source` for `D`
rows, since several CSV files share a version. A run looks that key up, updates
the row in place if it is there and inserts it if it is not, which is why
`times` counts runs and why the table does not grow with re-deploys. The
already-deployed set a run reads back is keyed `source_type || version`, from
the rows where `target` matches and `ok` is true, excluding any row whose `msg`
begins `yt:` - those are a cluster roll's own bookkeeping, and chapters 13 and
14 have them.

<figure>
<img src="/cap/img/p2-02-history-key.svg" alt="one history row with the key boxed, and the two statements that touch it">
<figcaption><b>Figure 2.02.5.</b>
Seventeen columns, three of them the key. A run looks that triple up, updates
the row in place with `times + 1` if it is there and inserts it if it is not -
which is why `times` counts runs and the table does not grow with re-deploys -
and reads back only `source_type || version`, for the rows where `ok` is true.
</figcaption>
</figure>

The version in that key is the first spelling met. Versions compare by number
and are stored as text, and the sorted set of them keeps whichever spelling it
saw first, taking schema files before the rest. So a `V1__x.sql` beside an
`S1_0__y.yaml` is recorded at version `1.0`, not `1`, and `sge/examples/etl/`
is laid out exactly that way. Renaming either file changes the history key and
the script runs again. That a version compares by its number while keeping the
spelling it was written with is **tested**, by
`a_version_compares_by_its_number`; which spelling a sorted set keeps when two
of them are equal, and what a rename then does to a history key, is **derived**
- no source states it, no test covers it, no example prints it.

`target` and `catalog` are labels, and the project's wording is more honest
than "environment": `--db_target` is a database name, or empty when the history
lives in the same database, or "environment(dev|prod)+host(node)+database for
orchestration", while `--db_catalog` names a set of schemas - a module, or a
microservice. Unset, `target` is empty, or the connected `host/db_name` when an
external log database is in use. Nothing verifies either label against the
database actually connected to, so an operator who labels a production run
`dev` gets a successful migration and a wrong history, silently.
`sge/examples/tag/` is the one worked instance, with both labels set and the
read-out keyed by both diffed against a golden file on every push and on a
daily cron, in the same `e2e` run.

One user-facing promise falls out of that key, and it is what an adopting team
asks first. The lookup holds no version watermark, so a script inserted into
the middle of an already-deployed list is not an error: it is found absent and
it runs. The author's migration article makes exactly that promise to teams
coming off Flyway, and the promise holds. The framing does not - it calls the
behaviour a default that is on, and there is no such setting in the tool. The
behaviour is unconditional, which is the stronger statement and the less
comfortable one.

One kind of `yt:` row is newer than the behaviour this chapter reads, and it is
**design**: the schema rollout's YT Cluster part makes an operator's row
reading `yt:roll force` the way a roll refused as backward-incompatible is
driven on anyway. The code for it is written, against sge 2.6.0, and is waiting
on a release with no public check behind it; what a forced roll then does to
the nodes is chapters 13 and 14's.

Where the recorded rows come from when scripts arrive from git, a zip or a
signed package - and what `script_tag` is for - is chapter 10's.

*Example: `ex/p2/02-history/`.*

## The history can live in another database, and by default should not

`--schema` and `--table` move the history inside the target database.
`--logdb_name` moves it out: with `--logdb=copy`, the default, it is written to
both, and with `--logdb=primary` no log table is created in the target at all
and the external one is the only copy. Any `--logdb_*` setting left unset
inherits its `--db_*` value, and the copy's transaction commits only if the
main one did.

The default is also the recommendation, and the author's article on
microservices states the reasoning: the history belongs beside the schema,
because that is the arrangement in which a database cannot be separated from
the record of how it got that way. Two things justify the exception. One is an
estate where a single migration tool owns many service databases, so that
deploy settings and deploy logic live in that tool instead of in every
microservice. The other is a read-only copy kept for reporting - an application
that reads which schema version each environment is at, without touching any of
them. The article adds a condition the code does not enforce: the exception is
sound only where the scripts are declarative YAML plus repeatable SQL, because
only then does the target database need no history of its own to behave
correctly.

One upgrade trap sits here. The tool was renamed from `rdbm` and the default
history table name changed with it, so a database that `rdbm` migrated looks
unmigrated until `sge` is pointed at the old table with `--table=rdbm_history`.
`sge/examples/logdb/` runs a migration with a copy and exports both histories
row by row - type, version, source, `ok`, checksum and `times` - for a reader
to set side by side. Its CI run asserts that the migration and both exports
succeed, not that the two agree; the copy case itself is covered by a test
that runs on every push.

## The baseline row is the lock

The history table is deployed by the same declarative mechanism it records. Its
definition is a table declaration compiled into the binary, the `prepare`
subcommand deploys that and nothing else, and the deploy writes one row about
itself: `source_type` `S`, `source` and `version` both `baseline`, no checksum.

That row is the concurrency control for the whole tool. Every run selects it
`for update` before reading the history, so two migrations against one target
serialise on it - the second waits at the select rather than discovering the
first halfway through a version. A dry run skips the lock and tolerates the row
being absent, because a dry run changes nothing to serialise.

Two properties of the arrangement are **derived** rather than documented, and
both matter to an operator. The lock is taken per `target`, so two runs under
different labels against one table do not serialise at all - the same
silent-mislabelling problem, from the other side. And a select matching no row
takes no lock while still succeeding, so the serialisation rests on the
baseline row being there: a history table created by hand, or one whose
baseline row was deleted, is migrated just the same, without the lock.

Adoption - `prepare`, and a baseline against a database that already has a
schema - is chapter 02's.

## The history and the change it records are not one transaction

A `P` or a `V` script does not run on the connection that writes the history.
It runs in a separate `psql` process, in its own transaction, over its own
connection, while the history rows accumulate in one transaction on the log
connection and commit at the end of the run. The gap is real: a crash after
`psql` returned and before the history commits leaves a change applied and
unrecorded, which on the next run is a script that appears not to have run.

The transaction the script itself gets is the author's rule, stated in the
article: `psql` is started in single-transaction mode, so each file is all or
nothing, and a failure rolls it back and records the failure. Two details of
the shipped code differ from the article and are the ones to trust. Only a `V`
consults a setting at all - `--version_transaction`, whose documented values
are `single` and `statement`, or, when that is unset, the file's own first
`--single-transaction=` comment line, read down to the first line of real SQL.
A `P` and an `R` always get the single-transaction flag, with no opt-out. Both
are **tested**.

The warning that goes with the opt-out is the author's, and it is the reason
for a habit rather than a rule: a script that failed re-runs from the top of
the file and may stop earlier than last time, because the statements before the
failure point have already been applied. Hence `IF NOT EXISTS` throughout a
script that is not in one transaction. What the opt-out buys and what it costs
is chapters 06 and 07. Under a cluster the history behaves differently again -
each row commits as it is written and the lock is retaken - and why a rolling
migration needs that is chapters 13 and 14.

## What follows

The declarative half of the `S` file - what one YAML document can say about a
schema, and why it needs no version at all - is chapter 04, and what its
generator refuses to do, including the case where a declaration re-creates on
the next run what a later versioned script dropped, is chapter 05. The
practices that keep a directory holding both kinds reviewable are chapter 06;
templates and the custom-SQL escape hatch, chapter 07; `D` files and the ETL
rules, chapter 08. Where the scripts and the recorded revision come from is
chapter 10, and the dry run that prints this order without running it is
chapter 11. Chapter 02 carries Flyway and Liquibase, and with them the author's
argument that an undo path is both dangerous and unnecessary - of which
clearing a checksum is the only piece this chapter needs. The stricter contract
the SQLite and MySQL binaries publish over this same table is chapter 16. And
this same table is the operator interface a cluster-wide roll is driven through
- a request row, one child row per node, `yt:` in the message column - which is
chapters 13 and 14.

## Examples

Five are **verified**: each is lifted from a unit or integration test the
repository's own checks run on every push, or from a shipped example directory
that the same CI deploys to a fresh PostgreSQL and diffs against a golden file
of its own, with the file and the test named, and nothing in them was re-run
here. The example directories have a workflow to themselves: `sge/e2e/run.sh`,
driven by `sge/.github/workflows/e2e.yml`, deploys all sixteen of them on a
fresh PostgreSQL 14 on every push and on a daily cron, and the four this
chapter lifts from are among them - run `46928947673` of 2026-12-02, 51
assertions and none failed. The sixth,
`ex/p2/02-history/`, is **simulated** - a model of `sge_history` and the two
statements that touch it, run here, where ten migrations leave thirteen rows
accounting for sixteen runs. Scripts written for a live server carry their
instructions and no output. `ex/README.md` defines the classes.

- `ex/p2/02-names/` - a directory of file names and what the scan makes of
  each: the ones read, the ones that vanish, the one that stops the run.
- `ex/p2/02-order/` - the full `P`, `S`, `V`, `R`, after sequence at one
  version, from `sge/examples/sql-and-yaml/`, where the order is proved by the
  run succeeding.
- `ex/p2/02-target/` - the same directory at `--target=1` and then `--target=2`,
  from `sge/examples/versions/`: a target filters the scan, not the run.
- `ex/p2/02-repeatable/` - the stored-function round trip from
  `sge/examples/sp/`, and beside it the versioned variant from
  `sge/examples/etl/`.
- `ex/p2/02-checksum/` - the decision table made executable: a changed
  versioned script refused, the same script passed over with the check off, and
  the recorded checksum cleared to force a re-deploy of each type.
- `ex/p2/02-history/` - the table read back: one row per target, type and
  version, `times` climbing on a repeatable, and a run under a second
  `--db_target` label. That last part has no shipped example behind it.

## Sources

Project material:

- `sge/src/dbm_files.rs`, `dbm_log.rs` and `lib.rs` - the directory scan, the
  type and version grammar and the per-phase target filter; the history row,
  the checksum comparison that decides whether a script runs, the base64 MD5,
  the insert-or-update by key, the `psql` invocation and the single-transaction
  comment reader; the order of a migration, the baseline deploy with its row
  lock, and the schema path that writes its row directly.
  `sge/src/hl_table.yaml` is the history table's declaration, all seventeen
  columns.
- `sge/src/i18n/en_clc.yaml` - the command line and the help: the order in one
  line, one line per type, and the defaults, `--checksum` at `true` among them.
  `sge/man/en.h2m` sections 1, 8, 9 and 13 - the same contract as worked
  examples, with the history's placement and labelling.
- `sge/README.md` sections *Usage*, *Schema files* and *Upgrading from rdbm* -
  the Flyway file-name claim, what `schema_guard` does with an `S` file, and
  the default history table name that changed with the rename. The tree read
  here is the one whose `sge/version.md` opens at 2.6.0, released on 2026-12-02
  and tagged `v2.6.0`; the crate that release published, `schema_guard` 2.6.0,
  went to crates.io the same day and is the crate's newest version.
- `sge/examples/` - the seven directories this chapter reads: `sql-and-yaml/`,
  `versions/`, `sp/`, `etl/`, `logdb/`, `tag/`, `baseline/`. All seven are
  among the sixteen that `sge/e2e/run.sh` deploys to a fresh PostgreSQL in CI,
  and `./test.sh <name>` runs any one of them against a container by hand.
- `sge/tests/`, with `sge/.github/workflows/coverage.yml` and `e2e.yml` as the
  two checks that run them, each integration test starting a PostgreSQL of its
  own: a scenario of `P`, `S`, `V`, `R` and `after_each` files at two versions,
  the schema compared against a golden dump and the deployment read-out
  asserted with its version, tag and executor; and the external-history case.
- The author's article series, `cap/p4old/02`, `03`, `05` and `06`: the five
  types with their mutability column and the order as a numbered design; the
  single-transaction rule and the restart warning; why code in the database is
  worth versioning, the two kinds of repeatable script and the two obligations
  on the author, with clearing a checksum as the only move resembling a
  rollback; the history beside the schema as the recommendation, and the two
  cases that justify an external log database; the two adoption consequences of
  the file-name rules, and the out-of-order promise. All four are design
  position and worked practice; none carries a measurement.
- Chapter 01 of this part, for the mixed window these scripts are rolled
  through, and chapter 02 for the model they keep.

External:

- Flyway's migration naming, as the tool's own README names it in claiming to
  read those names unchanged. No behaviour of Flyway's is described here from
  anything but that claim.

To verify before publication: the vendor's own page on script versions and
types, which every example README links and which is outside this repository -
a policy stated there on out-of-order scripts, duplicate versions or baseline
semantics could differ from what this chapter publishes. No source states a
duplicate-version policy at all. The version-spelling behaviour, that a rename
changes a history key, is an inference with nothing in any source behind it,
and wants confirming as intended or filing as a defect. The semantics of
`times`, `took_sec` and `size` are documented by their column names and nothing
else, `scheduled_on` by nothing at all. Nothing demonstrates two environments
in one history table, so the per-environment reading of `target` is a mechanism
plus a stated intention and never a worked pair of rows. And whether the author
stands by the idempotence obligation being unenforced by design decides whether
the last concession is a gap or a decision.

<!-- nav -->
*[&larr; 2.01 The industry standard, and what is kept](01-the-industry-standard-and-what-is-kept.md) &middot; [up: Part 2](00-part.md) &middot; [2.03 Non-versioned schema control &rarr;](03-non-versioned-schema-control.md)*
<!-- /nav -->
