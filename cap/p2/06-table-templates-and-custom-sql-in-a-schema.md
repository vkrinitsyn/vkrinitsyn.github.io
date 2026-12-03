---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "06"
order: 206
title: "Table templates and custom SQL in a schema"
permalink: /cap/2/06-table-templates-and-custom-sql-in-a-schema/
---

# 06. Table templates and custom SQL in a schema

> A declarative schema has two ways out of itself, and they are unrelated. A
> table may inherit from a template that is never created, and almost any field
> may carry SQL the tool passes through untouched. Both are shipped and both
> are narrower than they look: a template is a parse-time merge PostgreSQL
> never sees, with a documented list of what it hands down and a shorter
> undocumented list of what it keeps back; custom SQL is written when its
> object is created and never compared again, so drift in it cannot be
> detected. The wider hatch is the other one, the `P` and `A` scripts a real
> `psql` runs, and its sharpest edge is the one opt-out from a per-file
> transaction.

## A template is a table that is never created

`template: true` on a table makes a construct that exists only while the file
is parsed. Every path that would create something checks for it and steps over
it: the table and foreign-key deploy plans on PostgreSQL, the MySQL plan, the
SQLite plan, the row-security deploy, and the Apache Superset bundle.
**Shipped**, and the predicate is one line - the flag, defaulting to false. So
nothing of a template reaches the database: this is not PostgreSQL's
`CREATE TABLE ... LIKE`, not table inheritance, not a partition parent, and
there is no way to tell from the database that a table was built from one.

<figure>
<img src="/cap/img/p2-06-template-not-a-table.svg" alt="three table blocks in one file, one stepped over by every deploy path, and a catalog holding two rows">
<figcaption><b>Figure 2.06.1.</b>
A template is a construct that exists only while the file is parsed: three
tables declared, one flag, and six deploy paths that each check for it and step
over. The catalog on the right has two rows and no column that could say either
of them came from a template.
</figcaption>
</figure>

The order of those checks changes what a template may hold. On MySQL the skip
comes before the plan's own refusals, so a template declaring triggers - which
that plan does not take - is passed over without complaint, and the child
inheriting them is the declaration refused. A template is not validated against
the vendors its children go to.

## What a template hands down, and what it keeps back

The merge is one function with two halves, of which only the first is
documented anywhere.

| declaration | how it comes down |
|---|---|
| `columns` | the template's first, the child's overriding by name - in the template's position, not appended |
| `triggers` | the same rule, matched by trigger name |
| `grant` | the template's, then the child's, appended; nothing is deduplicated |
| `owner`, `description`, `sql`, `constraint` | the template's, and only when the child set none |
| `security` | the template's when the child set none, with its path rewritten to the child |
| `data`, `data_file`, `transaction`, `labelAdmin` | not merged at all |

A column's `index`, `partition_by`, `defaultValue` and `encrypted` are fields
of the column, not of the table, so they ride the merged columns: an index
declared on a template's column is an index on every child. And an overriding
column replaces the template's entry in place, so the child keeps the
template's column order.

A list of several templates does not read the way the key does. Each is merged
in turn, putting the incoming template's columns in front and letting what is
already there win a name collision. So the child wins over every template, the
template named **first** wins over those after it, and the columns come out in
the reverse of the list order: the sample's
`template: [public.base_table, audit_template]` on `orders` gives a column list
beginning with `audit_template`'s `changed_by`. **Derived**.

<figure>
<img src="/cap/img/p2-06-list-order.svg" alt="two arrows running opposite ways over a list of three templates, one for precedence and one for column order">
<figcaption><b>Figure 2.06.2.</b>
A list of templates is applied in order and each merge puts the incoming
template's columns in front, so precedence and column order run opposite ways:
the name written first wins a collision, the name written last supplies the
leading columns. Reading the list left to right gets one of the two right.
</figcaption>
</figure>

The last row of the table is in no document, and it surprises: put dictionary
rows on a template and nothing is wrong with the file and nothing reaches any
child. The prose is thin on the rest too: `sge/README.md`
names columns, triggers and grants, and no document names `security`.

*Example: `ex/p2/06-template-merge/`.*

## Templates do not nest, and do not cross a file

Chaining is impossible by the format rather than by a check. The `template`
key is parsed as a boolean **or** as a list of names, never both, and the
validator's own schema says the same with a `oneOf`. A table that is a template
cannot name templates, so there is no cycle to detect.

Resolution runs over one parsed document: every schema in the file is read
first, then each resolves its tables against a snapshot of all of them, which
is why a reference may be written `schema.table` and reach another schema, and
why it reaches no further. `sge` parses each `S` file alone, so a template in
`S1_0__base.yaml` is invisible to `S2_0__app.yaml`.

Two refusals are coded. **SG-E032** is a table naming as its template a table
that exists and is not marked `template: true`; **SG-E033** is a template name
nothing in the document defines. Both are **shipped**, both fail the parse
before a statement is generated, and neither has a test.

## One declaration for many children: templates and row security

Row security is where a template is more than a saving in typing, because a
row-security declaration names a path through the schema by table and column.
Copy it into four children by hand and you have four paths naming the
template's table, which is not a table. The merge rewrites it: a step naming
the template's own table becomes that step on the child, so `[orders_t.dept]`
becomes `[orders_2025.dept]` on `orders_2025`.

Two checks sit on top, both about the alias - the name of the user attribute a
path's endpoint stands for. An alias must name one entity, and the children of
one template count as **one** definition rather than as many entities sharing
it, because each child has its own copy of the template's column. And a path
from a table that is not a child, naming the template, is refused.

Both are **tested**, by two named cases in the crate's row-security tests that
`cargo test` runs in its CI. The limit is easy to read past: they run only in
the mode that checks a file's traversal, and `sge` links a parsed file with
those checks off, its schema being spread over several files. Under `sge`, a
path naming a template is **not** refused at parse time.

## Status: one worked sample, and what actually covers it

None of the tool's sixteen example directories uses `template:`. The only
worked sample in either repository is the crate's own
`tests/example_template.yaml`, whose comment records why it is worth reading:
until 2026-11-19 it did not parse, because its `orders` table named a second
template nothing defined - SG-E033 against the documentation's own example. The
README still links it at a path the repository does not have.

Nothing reads the sample by name, and it is read all the same. Two of the
crate's integration tests take every YAML file in the test directory as a
sample. One maps each to SQLite, deploys it against an in-memory database, then
asserts that every table which is not a template has every column of its
declaration - and since templates are resolved at parse time, that is the merge
checked against a real catalog, after the deploy rather than before it. The
second does the same against a live MySQL.

Both sit behind a feature the build does not enable by default, and the
workflow that runs the suite twice - with the default features and with logging
added - builds neither. Since 2026-12-01 a second workflow does: it builds with
`--features slog,sqlite,mysql` and brings a MySQL service with it, so both
suites now run, the MySQL one included, on every push and once a day.
**Shipped**. What is still missing is the vendor the documentation is written
for: no test deploys a template against PostgreSQL. The newest end-to-end test
there - one schema made, changed in place, then nothing to do - writes its
schema in the test file, as the three older PostgreSQL tests do, so none of them
reads the sample.

What the row-security pair above covers, besides itself, is the column merge
under it, since those cases declare children with no columns of their own.
Triggers, grants, owner, description, `sql`, `constraint` and the list-order
behaviour have no test anywhere. Nothing in the cluster material mentions
templates, so this chapter stays single-node.

*Example: `ex/p2/06-template-refusals/`.*

## Where custom SQL may be written in a declaration

The other hatch is a set of fields. A table carries a `sql` suffix appended to
its `CREATE TABLE` and a `constraint` written into the same statement. A
column's own `sql` suffix lands in the `CREATE TABLE` when the table is new and
in the `ALTER TABLE ... ADD COLUMN` when the column is; a foreign key's lands
on its `ADD CONSTRAINT`. An index's method, order, nulls and collation are
fields, with a `sql` beside them deprecated in favour of them. A trigger is
nearly all custom SQL already: its `event`, `when` and `proc` are written as
given.

The crate's README prints a declaration with every one of those slots filled.
The worked version is `sge/examples/sql-and-yaml/S1_0__schema.yaml`, worth more
because it shows what they are for: `sql: UNIQUE` on a column,
`sql: tablespace pg_default` on the table, and a trigger's `proc` and a
column's `defaultValue` naming two things that do not exist until the `P` file
beside them has run. That directory checks itself, and unattended: its own
`test.sh` migrates, snapshots and diffs a `pg_dump` against an expected one kept
beside it, and sge's `e2e` workflow starts a fresh `postgres:14` for each of the
sixteen example directories and runs that directory's `test.sh` against it, on
every push and once a day. **Tested** - case E1 of run `46928947673` of
2026-12-02, 51 assertions and none failed. Which settles three of that file's
four slots by reading them back out of a database the check itself built: the
column's `sql`, its `defaultValue` and the trigger's `proc` are all in the
expected dump, and the table's `sql: tablespace pg_default` leaves no trace in
it at all. The rest of the list above is a reading of the source that no
assertion touches.

Nothing validates any of it: a fragment is inserted verbatim and the only gate
it meets is PostgreSQL's refusal at apply time. Column, trigger and grant names
are sanitised; `type`, `defaultValue`, `sql`, `constraint` and `proc` are not.

*Example: `ex/p2/06-sql-slots/`.*

## Custom SQL is applied once and never compared again

Three sources state the same limit from three directions. A `sql` suffix is
used only when its object is created: change it in the file and nothing
happens, then or later. Adding `sql` or `constraint` to a column or table the
database already has produces no `ALTER TABLE`, a foreign key being the one
exception and even there not its `sql`. And a snapshot writes none of it back.
The YAML it produces carries column names, types, the primary key and, since
2.6.0, each column's index and a mark naming the last version the database
applied; it carries no `NOT NULL`, no foreign key, no check constraint and no
special SQL, and of an index neither the expression nor the `WHERE`. **Shipped**
in 2.6.0, in the notice's own two new lines. An index is the one place where a
fragment's effect comes back while the fragment does not: `sql: UNIQUE` on a
column is a unique constraint in the database and a unique index in the
snapshot, and nothing in either says a fragment put it there. **Derived**.

Together those make custom SQL write-once and undiffable: there is no state to
compare, so there is no drift to detect. What a snapshot reads is chapter 09's;
a declaration recreating what a later script dropped is chapters 05 and 06's.
What this chapter cannot settle is how much of a real schema ends up in those
fields, which is what decides whether the gap is a footnote or the main risk.

Custom SQL also does not travel. Applied to another vendor's database a schema
goes through a mapping first, and a table's, column's, index's or foreign key's
`sql`, and a table's `constraint`, are left out of it - each omission reported
rather than dropped quietly. A column's `sql` of keywords every vendor reads
alike is converted into the schema's own fields instead: `UNIQUE` into a unique
index, `NOT NULL` and `NULL` into `nullable`, `PRIMARY KEY` into `primaryKey`.
Which is why the worked example writes `sql: UNIQUE`: it is the one fragment
that survives a vendor change. Chapter 16 is that mapping at full length.

<figure>
<img src="/cap/img/p2-06-write-once.svg" alt="a custom SQL fragment passing one way into a CREATE statement, with three return paths blocked">
<figcaption><b>Figure 2.06.3.</b>
Custom SQL is write-once and therefore undiffable. A fragment goes into the
statement that creates its object and never into an ALTER, never back out
through a snapshot, and never across a vendor change - so there is no state to
compare, and no drift to detect.
</figcaption>
</figure>

## What a roll's verdict cannot see

A snapshot's blindness stopped being only a reviewer's problem when 2.6.0 gave
the file a second reader. `sge diff` reads two snapshots and writes a diff file
saying whether the change between them is backward compatible and naming what is
not - **shipped** in 2.6.0, with the verdict's own table and the widening rules
belonging to the backward-compatibility chapter and the diff file to the chapter
on snapshots and comparison. The rollout part written for YT Cluster hands that
verdict to a cluster, which takes it before any node runs the roll. That half
is **design**: the code for it is written against sge 2.6.0 and is in no
release, no public check covers any of it, and the topology test that would
cover it has not run at all.

Which puts both of this chapter's hatches outside the verdict's reach by
construction. A diff can only compare what a snapshot holds, so it cannot judge
a check constraint, a function, a trigger, a view's query or an index's
expression and its `WHERE` - and every one of those is a field this chapter is
about. A table's `constraint`, a column's `sql`, a trigger's `proc` and the whole
of a `P` or an `A` script are invisible to the thing meant to say whether the
roll is safe to run. So a roll whose columns are all compatible can still carry
a change no snapshot held - a check tightened in a `V` script, a trigger body
rewritten, a function's signature changed - and the verdict will not have seen
it. **Derived**, from what a snapshot keeps set against what the verdict is
computed from.

The gate that verdict opens reads the same way from the other end. As designed it
names the columns the roll adds and holds them to their constant default until
every node has them, which is what lets a write that leaves a new column alone
commit while a roll is open rather than fail on the first node to have the
column. A default that is an expression is not a constant
and is never taken for the value a row holds, and `uuid_generate_v4()` - the
default this chapter's own `P` file installs an extension to supply - is exactly
that: a column defaulted from it is set once the roll has ended rather than
carried through it by the gate. **Design**, again with the code written against
2.6.0 and awaiting a release, and no public check behind any of it.

## `--` cuts a value, and an identifier is truncated rather than refused

Every SQL-bearing field passes through one function on its way out of the YAML,
and that function treats a `--` as the author's comment and drops everything
from it to the end of the value. Since 2.3.1 a `--` inside a quoted text is
kept, and the quoting honoured is PostgreSQL's three forms: `'...'`, `"..."`
and `$tag$...$tag$`, the empty tag `$$` included, so a default of `'a--b'` is
the whole string where before 2.3.1 it was `'a`. A `description` is exempt: it
is text written into a `COMMENT` as one literal.

The edge is a value that *begins* with `--`, which comes out empty, and it is
not a contrived case. The documentation's own illustrative schema fills four
slots with a line of the form `-- some SQL suffix on table create`, and read
through this function each of those is nothing at all. They are placeholders,
but the shape they teach is the shape that vanishes.

Identifiers go through a different function, and its behaviour is the one to
remember: a column, trigger or grant name is truncated at the first space, dot,
semicolon, newline or tab rather than refused. `order id` is the column
`order`; `a;b` is the column `a`; a name starting with one of those characters
is the empty string. Nothing warns, and the statement is valid SQL for the
wrong object. Both rules are why the crate's own guidance reads as it does: a
schema file is code, to be reviewed as code and never built from user input.

<figure>
<img src="/cap/img/p2-06-value-cut.svg" alt="one declaration's values fanning into three lanes: cut at a double dash, truncated at a separator, or untouched">
<figcaption><b>Figure 2.06.4.</b>
Every SQL-bearing field passes through one of two functions, and the two behave
differently enough that knowing one is worse than knowing neither: a value is
cut at its first unquoted double dash, a name is truncated at its first
separator, and a description goes through untouched.
</figcaption>
</figure>

*Example: `ex/p2/06-comment-cut/`.*

## Two letters are this chapter's: P before, A after

Five file-name letters carry a migration, and their order against the version
number is chapter 03's. Two are the hatch: `P` runs before the schema files of
its version, `A` after everything.

`P` exists because a declaration can depend on something no declaration can
express. `sge/examples/sql-and-yaml/P1_0__sp.sql` is the canonical shape: it
creates the trigger function `set_updated_at()` and runs
`CREATE EXTENSION IF NOT EXISTS "uuid-ossp"`, and the `S` file beside it then
names that function in a trigger's `proc` and that extension's
`uuid_generate_v4()` as a column default. Neither is a thing the YAML schema
can declare, and the author's own preparation script is the same file with
different contents.

`A` is the other end, and its content is where the psql dependency stops being
an implementation detail. `sge/examples/sp/after.sql` opens with `\echo`,
queries the history table, calls a stored procedure, and ends with `\sf`. Two
of those four lines are psql meta-commands, in a shipped example directory, as
ordinary content.

The dispatch is a match on one byte, the file name's first character after the
last path separator. `S`, `P`, `V` and `R` match in upper case only, `A` in
either, and anything else falls through a catch-all arm that does nothing and
says nothing, so `s1_0__schema.yaml` is not a schema file and not an error
either.

## The trade: a client binary for the whole of psql

The author states the trade in his own words, and it is the clearest statement
of design position in the article series: every SQL script is executed by
calling PostgreSQL's client, so `psql` must be present - and in exchange the
whole of psql's syntax is supported. That is a **design** position, not a
measurement.

The repository states both halves separately rather than as a trade.
`sge/README.md` lists "use psql client for script execution, include native
psql script support" among its key features and the same dependency among its
limitations - and gives the same reason, the operator's existing credentials,
for shelling out to `git`, which is chapter 10's.

The invocation is `psql -X -v ON_ERROR_STOP=1 -f <file>`, with the database and
host from the configuration and credentials as libpq's own environment
variables. **Shipped**. One consequence is easy to miss: the script runs on
psql's own connection, while the history row describing its outcome is written
on the tool's connection after the subprocess exits, so nothing in the script's
transaction can see or affect that row.

The cluster's recorded position is that the daemon on every node must not
acquire this dependency, and the in-process executor the imperative half would
need for that is **not built**.

## One transaction per file, and what it costs to give it up

By default every script file runs with psql's `--single-transaction`, and the
consequence is what makes the hatch safe: a script that fails part way leaves
nothing behind, and the failure is written to the file's history row, with
psql's own message in `msg` and `ok` false. **Shipped**.

Exactly one kind of file may opt out, in two ways. A **V** file - versioned,
run once - may be excluded by the `version_transaction` key, whose shipped
values are `single` and `statement`, or by a `--single-transaction=false`
marker in a comment line. When the key is set it decides and the marker is not
read; that precedence is **derived** and in no document. `P`, `S`, `R` and `A`
files always get the transaction. The scanner itself is not restricted to `V`
files: a `P` fixture carries the marker and a unit test asserts the scanner's
answer for it. What narrows the opt-out is the executor, which reads that
answer for a `V` file only.

The marker is not where the article and the command-line help put it, which is
the file's first line. The scanner reads any comment line, and the shipped
example `sge/examples/simple/V1_1__sample_ddl.sql` puts it on line **2**. More
than that: a line of SQL does not end the search, so a marker in a comment
*after* the first statement is still honoured - against the code's own
documentation comment, the nearest thing to a specification for it. That is
**derived**, and nothing tests the case it covers.

The match is on `--single-transaction=` followed by the five characters
`false`. Anything else means true, a shorter value included, so three
spellings fail silently:

| written | effect |
|---|---|
| `--single-transaction=false` | the transaction is given up |
| `-- single-transaction=false` | no match; the transaction is kept |
| `--single-transaction=FALSE`, `=no`, `=off` | the transaction is kept |

`=no` is covered by a unit test asserting exactly that, so the behaviour is
**tested** while documented nowhere - and the author's article recommends
`--version_transaction=no`, which works only because that key is compared for
equality with `single`.

<figure>
<img src="/cap/img/p2-06-marker-where.svg" alt="a script's lines as a strip, with the documented marker position against the positions that actually work">
<figcaption><b>Figure 2.06.5.</b>
The one opt-out from a per-file transaction is a comment the documents place on
the first line. The scanner reads any comment line, the shipped example puts it
on the second, a marker after the first statement still counts - and three
spellings of it fail without a word.
</figcaption>
</figure>

The cost is the part no repository source states, and the article does: when a
script fails and is run again it starts at the file's first line, and it may
break even earlier than the time before, because what ran before the failure
stayed committed. That a failed script runs again is **tested**. So the rule
beside the marker is right - a script that gives up its transaction has to be
re-runnable - though the article's own example of how has the clause backwards,
adding `IF NOT EXISTS` to a drop where PostgreSQL's clause is `IF EXISTS`.

The declarative half has a switch of its own - `transaction:` on a table, which
the library parses without acting on and `sge` acts on by committing after each
changed table - and it belongs with the lock levels in the unowned no-downtime
chapter. One use of the file marker belongs there too: an index declared
`concurrently: true` always fails inside the library's migration, which runs in
a transaction, so a `V` file with the marker is the only place it can run.
**Derived**.

*Example: `ex/p2/06-single-transaction/`.*

## What the plan does not read

The last limit is about review rather than execution. `sge plan` produces what
a migration would change, per table, for a person to approve, and for a script
it does that by reading the SQL with a parser, never by reading SQL back from
the database. Its own header names what the reader leaves out: `COPY` data,
`INSERT ... SELECT`, and every psql command bar the `\i` and `\ir` includes.

So the two hatches sit at opposite ends of what a reviewer sees. A `sql` suffix
in a declaration is in the plan, built from the changes the declarative dry run
hands over; a psql meta-command in a `V` script is not, by design - and the
`\sf` and `\echo` in the shipped `A` file above are exactly that shape. The
escape hatch is the part of a migration the approval gate of chapter 11 sees
least.

## What follows

The five letters and the version-by-version order that puts `P` before `S`
before `V` are chapter 03, with the author's own table and diagram of them. The
`data` and `data_file` rows a template does not hand down are chapter 08; the
snapshot limits that make custom SQL one-way are chapter 09; the plan this
hatch is largely invisible to is chapter 11; chapter 16 is the cross-vendor
mapping; the per-node roll that runs this same `psql` on every node is chapter
13. The declarative transaction switch with its lock levels, and the rest of
`security:`, wait on the two chapters the part's outline records as unowned.

## Examples

Three are **verified**: the two parse refusals with the row-security pair
beside them, every slot a declaration may put SQL in as the shipped example's
own output prints it, and the 22 comment-cut pairs two named unit tests assert,
re-run here through a port of the same three functions. Two are **simulated**
and ran - one template with every mergeable declaration filled against two
children, field by field, and a port of the marker scanner checked first
against the ten answers two of the tool's own tests assert. `ex/README.md`
defines the classes.

- `ex/p2/06-template-merge/` - one template, two children, the merge field by
  field; then two templates on one child, for the precedence and the column
  order a list produces.
- `ex/p2/06-template-refusals/` - SG-E032, SG-E033, and the row-security
  refusal of a path from an outside table into a template, built from the
  repository's own sample with its 2026-11-19 defect reproduced then fixed.
- `ex/p2/06-sql-slots/` - every slot a declaration may put SQL in, in one file
  derived from `sge/examples/sql-and-yaml/`, with the statement each lands in.
- `ex/p2/06-comment-cut/` - a `--` inside a quoted text against one outside it,
  a value beginning with `--`, and the separators that truncate a name.
- `ex/p2/06-single-transaction/` - the marker in its three spellings, the key
  that overrides it, a marker on line two and a marker after a statement, and a
  script that fails half way with the transaction and without it.

## Sources

Project material:

- `schema_guard/src/` - the template flag and the boolean-or-list parse of
  `template`, the merge as the whole of what a template hands down, resolution
  over one parsed document, the two coded refusals, the skip on every deploy
  path and on the Superset bundle, the comment cut with its three quoting
  forms, and the identifier truncation. With `security.rs` and `labac_test.rs`,
  review marks dated 2026-11-22, for the path rewrite and the alias rule.
- `schema_guard/tests/` with `.github/workflows/ci.yml`, the `e2e.yml` added on
  2026-12-01 and `Cargo.toml` - `example_template.yaml`, the only worked
  template sample in either repository, recording its own failure to parse
  before 2026-11-19; the SQLite and MySQL sample tests against the features the
  two workflows between them build; and the PostgreSQL tests, `e2e_evolve.rs`
  with the three older ones, which build their schemas inline and so never see
  it.
- `schema_guard/README.md`, 16 K, `agent.md`, 34 K, state notes dated
  2026-11-21 and 2026-11-19, and `yaml.md`, 3.2 K with an owner's note of
  2026-11-19 - the declaration with every custom-SQL slot filled, the trap list
  four sections draw on, and the cross-vendor rule.
- `sge/README.md`, 24 K - the three sentences on templates, the restriction
  notices that make custom SQL write-once, the index and the mark the snapshot
  notice gained in 2.6, and the `psql` dependency stated from both sides. Every
  behaviour read here is 2.6.0's: the `v2.6.0` tag of 2026-12-02, on crates.io
  the same day as `schema_guard` 2.6.0 at 16:53:17Z and the crate's newest
  version, which is what `sge/rollout.md` now records. The version after it,
  2.6.1, is that same file's YT Cluster part and a version line and no code at
  all, so nothing in this chapter moves on it.
- `sge/src/` - the `psql` invocation, the single-transaction default and the
  V-only opt-out with its precedence, the marker scanner and the unit test
  pinning `=no` to true, the history row written after the subprocess exits,
  the rule that a failed script runs again, and the dispatch on a file name's
  first byte.
- `sge/examples/sql-and-yaml/`, `examples/sp/` and `examples/simple/` - the
  worked `P` file and the schema depending on it, the `A` file whose ordinary
  content is psql meta-commands, the marker on line two, and the example
  suite's own checks: the resulting schema and a `pg_dump`. What runs those
  checks is `sge/.github/workflows/e2e.yml` with case E1 of `sge/e2e/run.sh`, a
  fresh `postgres:14` for each of the sixteen directories, on every push, on
  every pull request and on a daily cron: run `46928947673` of 2026-12-02, 51
  assertions and none failed.
- `yt-cluster/rdbm.md`, 2026-09-19, headed as analysis with nothing
  implemented - the rule against a subprocess dependency on a client binary and
  the recorded absence of an in-process executor.
- `cap/p4old/02-pre-and-post-scripts-and-versioning.md` - the author's own
  article: the stated trade, the two ways to give up the per-file transaction,
  and the one written account of what that costs on a re-run. Its five-letter
  table and execution order are chapter 03's. Chapter 2.12 is the contract this
  chapter writes inside.

External:

- PostgreSQL documentation - `IF EXISTS` on a drop against `IF NOT EXISTS` on a
  create, where the article's advice is corrected; the three quoting forms the
  comment cut honours; and `CREATE INDEX CONCURRENTLY` inside a transaction.

To verify before publication: whether the merge is meant to behave as it does
on a list of several templates, since the first name listed wins a collision
while the last supplies the leading columns; whether the four declarations it
excludes are excluded deliberately or merely not reached; and whether the
comment about the marker being read to the first SQL line is corrected to match
the loop, or the loop to match it. The question whether the SQLite and MySQL
sample tests belong in a workflow is answered: `e2e.yml`, added on 2026-12-01,
builds both and brings MySQL a server, so the only end-to-end cover a template
has now runs. What it does not answer is PostgreSQL, which the sample tests do
not touch.

<!-- nav -->
*[&larr; 2.05 Mixing declarative and imperative](05-mixing-declarative-and-imperative.md) &middot; [up: Part 2](00-part.md) &middot; [2.07 Dictionaries and built-in ETL &rarr;](07-dictionaries-and-built-in-etl.md)*
<!-- /nav -->
