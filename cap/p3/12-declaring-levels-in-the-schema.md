---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "12"
order: 312
title: "Declaring levels in the schema"
permalink: /cap/3/12-declaring-levels-in-the-schema/
---

# 12. Declaring levels in the schema

> Chapter 11 enforced a row in two SQL-side places and left one question to this
> chapter: how does either place know which column of a table holds a row's
> department and its levels? The answer is a key of the table in the same YAML
> schema file Part 2 deploys. The table says where the value is - a column of
> its own, or a path of joins to one - and names its levels beside it; the
> deploy, not the table, says what is made of that, and the deploy checks and
> refuses before it changes anything. The declaration, its modes, its checks,
> its refusals and its registry ship in Schema Guard 2.5.0 and are tested
> against a real PostgreSQL server, and through `sge` 2.5.0; a declared
> encrypted column and the role that alone updates a row's labels ship in Schema
> Guard 2.6.1. What the person holds is `signon`'s, and the part of it only in
> `signon` 1.2.0 is **shipped** in that release. Nothing in it is measured. One
> key in a file the deploy already reads is the whole configuration of a table's
> access, and the choice of mode stays open to the deploy. The reader should
> finish able to read a table's declaration and say which rows it covers,
> through which joins, under which mode, and what a deploy will refuse before it
> runs.

## A row's clearance is a column, and the schema says which one

The model of chapter 09 has no table of rows and no table of row levels. A
row's level is an ordinary column of the row's own table, and its department is
another; which columns they are is the schema's to say. In Schema Guard the
schema is the YAML file of Part 2, and the saying is one key on a table:
`security`.

The declaration is not application code and not a policy file kept beside the
schema. It sits in the file a deploy applies, validated against the same schema
of the format as every other key, and it travels wherever the file goes: into a
plan, into a deploy, into a dump read back from a live database. A table that
carries no `security` key is untouched by everything in this chapter.

What the key holds is small:

- **`schemaPath`** - where the value is, and where each of the row's levels is;
- **`alias`** - the name of the person's attribute the value is compared with;
- **`softDelete`** - the column a soft delete sets, so that an update which
  sets it, or touches a row it already marks, needs the soft-delete values.

The actions and their numbers - select 1 to DDL 6, chapter 09's scale - are
`signon`'s and are no part of a table. A table says where a value is; what a
person may do with it is decided elsewhere. **Shipped** in Schema Guard 2.5.0.

*Example: `ex/p3/12-the-declaration-read/`.*

## `schemaPath` is a path of joins, not a predicate

A path is a list of steps, each `schema.table.column`; `table.column` means a
table of the declaring table's schema, and the first step may be the column
alone. A path of one step is a column of the table itself. A longer path is the
join hops to one: each step's column leads to the next step's table by that
table's one-column primary key. The last step's column is the **entity** - the
value the path ends at.

```yaml
- table:
    tableName: orders
    security: {schemaPath: [dept], alias: dept, softDelete: deleted_at}
- table:
    tableName: order_items
    security: {schemaPath: [public.order_items.order_id, public.orders.dept]}
```

Here an order carries its department, and an order item follows its order to
it. Nothing in the path is a condition. It names columns and nothing else: no
operator, no literal, no SQL. The condition is generated from it - a comparison
of the entity with the ids the person holds, and for a path of joins an
`EXISTS` over the hops, as chapter 11 showed - and the join keys are read from
the catalog at the moment the policies are made. Nothing of them is stored in
the declaration or in the registry, so a key changed later is the key the next
deploy joins by.

The restriction is the point. A path can express "this row belongs to what that
row belongs to", and nothing more; every enforcement place can turn it into the
same condition, and a checker can follow it hop by hop. **Shipped** in Schema
Guard 2.5.0, and **tested** in the crate: a path of joins resolved, and the
paths built from a schema file as a deploy parses it.

*Examples: `ex/p3/12-the-declaration-read/`, `ex/p3/12-one-file-three-modes/`.*

## The alias is said once, by the table that owns the column

`alias` is the name of the person's attribute - in `signon`'s terms, the kind
of resource the ids belong to. Two tables in the example above reach the same
department, and only one of them says so.

- **The defining table says it.** The table whose own column is the entity
  declares the alias; left out there, it is the column's name.
- **A table that reaches the entity takes it.** It does not repeat the alias,
  and its position in the file does not matter: a table declared above its
  entity's table still takes the entity's alias.
- **A table that contradicts it is refused**, under either mode, at deploy.
- **A change is carried.** When a defining table's alias changes, the tables
  that reach its entity get the new one, in their registry rows and their
  policies.
- **No definer, the path's own word.** A path to an entity no table defines
  takes the alias it says, else the last column's name.

A second example from the same documentation shows why the name is not the
column: a projects table whose column is `code` defines the attribute
`project`, and tasks that follow their project compare with the person's
project ids, not with anything called `code`. The column name is the schema's;
the attribute name is the vocabulary `signon`'s entries use, and the alias is
where the two meet.

**Shipped** in Schema Guard 2.5.0, and **tested** against a real server: an
alias taken across files from the registry, one that contradicts its entity's
refused in one file, and a new alias carried. Through `sge`, a table declared
above its entity takes the entity's alias.

*Examples: `ex/p3/12-the-declaration-read/`, `ex/p3/12-against-a-real-server/`,
`ex/p3/12-sges-deploy/`.*

## Levels are named paths beside `dml`

A table's levels use the same key. `schemaPath` may be a map instead of a list,
and every entry of the map is a path:

- **`dml`** is the path above - the attribute's value;
- **every other name** is a level of the row, by that name: the security access
  level of chapter 09, or any name of the schema's own.

```yaml
- table:
    tableName: docs
    security:
      schemaPath:
        dml: [public.docs.project_id, public.projects.dept]
        review: [review_level]
```

A level's path is built like the `dml` path: the row's own column, or the hops
to one, so that a document's clearance can be its project's. The list form is
the short form of `dml` alone, and the two spellings read as one declaration.
`dml` may be left out entirely: a table may be covered by levels alone, with no
department at all, and such a table has no `alias` and no `softDelete`, which
belong to the `dml` path.

The public fixture of chapters 09 to 11 has the four shapes in one file:

| table | `dml` | levels |
|---|---|---|
| projects | its own department column | the security access level, its own column |
| documents | its project's department | its project's security access level, and a review level of its own |
| tasks | its project's department | none |
| notices | none | the security access level, its own column |

A level's name is letters, digits and underscores; every step is a plain
name. **Shipped** in Schema Guard 2.5.0, and **tested** in the crate and
against a real server.

*Examples: `ex/p3/12-the-declaration-read/`, `ex/p3/12-one-file-three-modes/`.*

<figure>
<img src="/cap/img/p3-12-named-paths.svg" alt="a documents table's security key as the schema file says it, beside the two tables its paths walk - the dml path from the document's project column by one hop on the project's key to the project's department, the entity, and a review level in the document's own column - over three boxes: the alias said once, a path that names columns only, join keys read from the catalog">
<figcaption><b>Figure 3.12.1.</b>
Named paths. The dml path follows the document's project to the department,
the entity whose table says the alias; every other name is a level, here the
document's own review column. The path names columns and nothing else; the
condition and the join keys are the deploy's.
</figcaption>
</figure>

## A level is ANDed with the department, 0 reaches nothing, and no row goes in above the writer

The declaration buys exactly the semantics of chapter 09, and the real-server
test of the policies asserts each one on the fixture's shapes.

- **ANDed.** A person reaches a row when the `dml` condition holds and, for
  each level the table declares, the person's level of that name is the same as
  or higher than the row's - whatever department the person is of.
- **Every level of the table.** A person with a security access level and no
  review level reaches no document, though the projects are visible to them.
- **0 reaches nothing.** A person with no level of a name reaches no row of a
  table that declares it, whatever ids they hold.
- **An empty level is 0.** A row whose level is NULL is the lowest row.
- **No row at the end, nobody.** A row whose path to a level reaches no row -
  a document with no project - is reached by nobody, not even by a person who
  may select in every department.
- **Writes.** An `INSERT` of a row above the writer's level is refused, and so
  is one into another department; an `UPDATE` may not raise a row above the
  writer's level, and may not lower a row that is above it.
- **A whole number.** A level's last column must be an integer type. The
  deploy says so by name - which level, of which table, which column - before
  any SQL is made.

So a level is enforced on both sides of a statement: what may be read, and
what may be written. A writer cannot hide a row from its own readers by
raising it, or declassify one it could not read. **Tested** against a real
PostgreSQL server under the row-level security mode, and stated for the
rewrite in `ytproxy`'s documentation, as chapter 11 said.

*Example: `ex/p3/12-against-a-real-server/`.*

## A hidden parent denies

One consequence of a path is easy to miss. Tasks in the fixture follow their
project for the department only, and declare no level. A task of a project
above the reader's security access level is still hidden.

The rule: a row that follows its path through another declared table is
reached only when that table's row is itself readable - for its department,
and for its levels, including levels the following table does not declare.

- **The task is as visible as its project.** A member cleared to 2 sees the
  task of a project at 2, not the task of a project at 3.
- **A person with no level sees no task.** They read no project of a table
  that declares a level, so none of the projects' tasks.
- **Every resource does not help.** A person with the action on every
  resource of the attribute is asked nothing of the department, and is still
  denied through a hidden or a missing parent: the choice between "every
  resource" and the comparison sits inside the path's existence check, where
  the parent's own rules apply.

Under row-level security PostgreSQL does this itself, because a table's
policies apply to a policy that reads it; the rewrite of `ytproxy` reproduces
it, and chapter 11 has both. For the declaration it means one thing: a table
inherits its parent's restrictions by following it, and a schema author who
leaves a level off a child table has not made the child's rows more visible
than their parent. **Tested** against a real server under row-level
security. End to end in both modes it is what the public fixture's scripts
assert, and no run of them is recorded (**asserted**).

*Example: `ex/p3/12-against-a-real-server/`.*

## The mode belongs to the deploy, not to the table

A table has no key that says how it is enforced. The declaration says where
values are; the deploy says what is made of every declaration in the file, in
one of three modes, as chapter 11 listed them:

- **off**, the default: the declarations are ignored - nothing installed,
  registered or changed;
- **the rewrite mode**: the tables are registered for `ytproxy`, with no
  policy, and policies an earlier deploy made are taken off;
- **the row-level security mode**: row-level security is enabled and forced
  on every declared table, with a policy per action.

Read from text, the mode is one of two words, in any case; any other text is
off. `sge` takes the mode from its migration options, with `security=lsr` or
`security=rls`; on a YT cluster the options are one row of `yt_config`, the
same options the cluster judges a schema difference by. Not said, or `off`,
nothing of a table's `security` is deployed, and a word that is no mode is
taken as off and said in the log.

The proof that the mode is the deploy's is the public fixture: one schema file,
deployed twice, into one database under the rewrite mode and into another
under row-level security. The setup asserts four registered tables and no
policy in the first, and four registered tables with row-level security forced
on each in the second. The same declarations serve both places of chapter 11
without an edit.

Two details complete the mode:

- **Data rows go in.** A table's `data` rows (Part 2's) are inserted with the
  forcing lifted for them wherever the table's row-level security is forced,
  also when this deploy takes it off, which it does after the rows.
- **A rewrite-mode deploy leaves no policy behind.** A table moved from the
  row-level security mode to the rewrite mode is registered only, and its
  policies go.

**Shipped** in Schema Guard 2.5.0 and `sge` 2.5.0, and **tested**: the modes
and the data rows against a real server, and `sge`'s words and its deploy in
its own test against a throwaway server - including a commit after each
table. The fixture's two databases are what its setup asserts, with no
recorded run (**asserted**).

*Examples: `ex/p3/12-against-a-real-server/`, `ex/p3/12-sges-deploy/`,
`ex/p3/12-one-file-three-modes/`.*

<figure>
<img src="/cap/img/p3-12-mode-of-the-deploy.svg" alt="one schema file whose tables say where their values are and carry no mode, an arrow to the deploy's mode as sge's two option words or one row of yt_config with anything else off, and three outcomes - off, the rewrite mode registering with no policy, row-level security enabled and forced with a policy per action - over a band on data rows">
<figcaption><b>Figure 3.12.2.</b>
The mode belongs to the deploy. A table says where its values are and
nothing of how they are enforced; the deploy's mode decides for every table
at once: nothing, a registration for the proxy's rewrite, or forced policies.
A word that is no mode is off.
</figcaption>
</figure>

## What the file is checked for before any DDL runs

Under row-level security the database tests a path: a policy that names a
column that does not exist is not made. Under the rewrite mode nothing in the
database tests a path at all; the proxy follows it at query time. So the
rewrite mode has two variants, and the stricter one checks the file first,
before anything is changed:

- **every step** is a column of a table defined in the same file;
- **each hop's table** has a one-column primary key;
- **a foreign key the YAML declares** on a hop's column points at the next
  step's table - the path goes the way the schema's own keys say;
- **the aliases are unique**: an alias names one entity, and an entity has one
  alias.

A level's path is checked the same way as the `dml` path. The other variant
leaves these checks out, for a schema spread over several files, where a path
may lead to a table the current file does not define; the database's registry
then answers for an entity's alias - the defining file deployed first, or the
alias said. Text that names the rewrite mode selects the checked variant.

`sge` reads several schema files, so it deploys the rewrite mode without the
file's checks. Its release note gives the operator's rule: deploy the file that
defines an attribute before the files that reach it, or say the `alias`. A
program that deploys table by table, as `sge` does, links the file's
declarations before its tables and deploys the declarations after them, and
Schema Guard's own one-call deploy does both itself. **Shipped** in Schema
Guard 2.5.0 and `sge` 2.5.0; the checks are **tested** in the crate, and the
across-files case against a real server.

*Examples: `ex/p3/12-the-declaration-read/`, `ex/p3/12-sges-deploy/`,
`ex/p3/12-one-file-three-modes/`.*

## What the deploy refuses outright

Refusal is part of the declaration's contract: a schema that cannot be
enforced as written does not deploy, and the error names what is wrong.

- **A path back to its own table under row-level security.** A tree - a table
  whose path runs through its own parent rows - or two tables whose paths read
  each other would make a policy that reads its own table, and it would
  recurse. The deploy refuses it; such a schema deploys under the rewrite
  mode, which takes it. A level's path is checked for this as the `dml` path
  is.
- **A first step in another schema.** The path starts at the declaring
  table.
- **A step that is not a string** is refused, not dropped: one step fewer
  would define another entity.
- **A path with no step**, a map with no name, a level's name that is not a
  plain name, an `alias` or `softDelete` on a table of levels alone.
- **A mode on the table.** A declaration that carries a mode key of its own is
  refused by that name, not ignored, so a table never appears to choose a mode
  the deploy did not; so is a level given anywhere but in `schemaPath`.
- **A level that is not a whole number**, by name, before any SQL.
- **An alias that contradicts its entity's**, under either mode.

Every name and step must be a plain name because each goes into DDL. Most of
these are refused when the file is read or linked, before any statement runs;
the recursion and alias checks also consult the registry of what earlier
deploys made. **Shipped** in Schema Guard 2.5.0, and **tested** in the crate,
with the two tables reading each other also against a real server: refused
under row-level security and taken under the rewrite.

*Examples: `ex/p3/12-the-declaration-read/`, `ex/p3/12-against-a-real-server/`.*

<figure>
<img src="/cap/img/p3-12-before-any-ddl.svg" alt="three gates left to right before the DDL - reading the file with its refusals, linking the file with the checked rewrite variant's four checks and the alias check under either mode, and the checks at deploy for a level's type and a path back to its own table - each with what tested it, ending at the DDL a passing deploy makes">
<figcaption><b>Figure 3.12.3.</b>
What a deploy checks. The file is read, then linked, then checked at deploy;
a schema that cannot be enforced as written stops at the gate that finds it,
with an error that names what is wrong, and most refusals come before any
statement runs.
</figcaption>
</figure>

## The registry is the contract the rest of the cluster reads

A declaration does not stay in the YAML. The first deploy that makes anything
of one installs a small SQL part into the database, once, with its own version
stamp: the functions the policies call, chapter 11's, and a registry of the
declared tables. Each declared table gets a registry row holding its path, its
alias, its entity and its levels as a map from name to path. The policies are
made again only when the declaration changed, so a second deploy of the same
file leaves them as they are.

Three consumers read the declaration back.

- **The loader.** Reading a live database, Schema Guard takes each table's
  declaration from the registry, and a declaration is written out as it is
  read: the list form for a `dml` path alone, the map when there are levels.
  The mode is never written, because it is the deploy's. So a snapshot of a
  database writes its declarations back, and `sge`'s snapshot does - the dump
  of Part 2 chapter 08 carries row access with it.
- **Later deploys.** The registry answers for an alias across files, as
  section 8 said. A database an earlier Schema Guard deployed is read as it is:
  its registry answers for the aliases before the SQL part is brought up to
  date.
- **The proxy.** In YT Cluster, `ytserv` keeps a schema map in etcd - each
  table's structure, its primary key, its grants and its `security`
  declaration, under the database, schema and table names - and `ytproxy`
  reads the covered tables and their join keys from it. The fixture, which
  runs no cluster node, puts the same keys into etcd itself and asserts that
  the documents table's paths arrive there as the map of its named paths.

That is the sense in which the declaration is a schema artifact: it is written
in the schema file, kept in the database beside the schema, read back by the
loader, and republished to the proxy - one statement of where a row's values
are, with no second copy maintained by hand. **Shipped** in Schema Guard 2.5.0
and `sge` 2.5.0; the read-back and the older registry are **tested**; the
schema map is **shipped** in `ytproxy` 0.2.0, and the fixture's check of it,
with the map put by its own scripts, has no recorded run (**asserted**).

*Examples: `ex/p3/12-the-registry-read-back/`,
`ex/p3/12-against-a-real-server/`.*

<figure>
<img src="/cap/img/p3-12-the-registry.svg" alt="the schema file deployed into a database holding the SQL part with its version stamp and a registry row per declared table, read back by three consumers - the loader writing the declaration as it was read, later deploys taking aliases and older registries from it, and the proxy through the schema map in etcd">
<figcaption><b>Figure 3.12.4.</b>
The registry. One statement of where a row's values are, written in the
schema file, kept in the database beside the schema, read back by the loader
and by later deploys, and republished to the proxy.
</figcaption>
</figure>

## A template's declaration is each child's own

Part 2 chapter 06 has templates: a `template: true` table is never created, and
a `template: [name]` table carries the template's columns, triggers and grants
before its own. The `security` key follows the same rule. A template's
declaration becomes each child's own, and a step that names the template's
table names the child's: a template of documents whose `dml` path starts at
its own department column gives every child a path that starts at the child's
column, and a level's path the same.

The children of one template are counted as one entity definition, not as many
tables defining one alias - which is what the uniqueness check of section 8
would otherwise refuse. Two unrelated tables that each declare the column are
two definitions, and the check applies. A path from another table to a
template is said as that. **Shipped** in Schema Guard 2.5.0, and **tested** in
the crate.

*Example: `ex/p2/06-template-refusals/`.*

## What the schema never says: the person, the ACL, a secret

The declaration is deliberately one-sided. It says where a value is, and
nothing else.

- **The person's level** comes from `signon`: a mapping rule, a level set for
  one person, or an OPA policy server's answer, as chapter 09 has them.
- **The access-control entries**, the resources, the actions and the action
  scale are `signon`'s tables, chapter 09's seven. No table of the application
  holds them, and no YAML names a group, a person or a number on the scale.
- **No secret.** A declaration holds no key and no token. The SQL part that
  Schema Guard 2.6.1 deploys holds no key either: it reads what the cluster
  extension's session lock entered, as chapter 11 said.

The split matters for change. A new department, a new reviewer or a raised
clearance is a change in `signon` and touches no schema file and no deploy. A
new table covered by a level is a schema change and touches no entry. The two
meet only in the names: the alias and the level names a table declares are the
names `signon`'s entries and rules use. **Shipped**; the division is stated in
Schema Guard's documentation and **derived** for the change consequence.

## Declared encryption and label columns ship in Schema Guard 2.6

Schema Guard 2.6 adds two things to the declaration on the column side, for
the column encryption of chapter 13.

- **An encrypted column.** A column declared encrypted is `bytea` whatever its
  declared type, with a CHECK that it holds an envelope - what `ytproxy`'s
  column encryption writes - and a version column beside it, made when the
  table does not declare one.
- **Label columns.** A table may name the role that alone updates the row's
  labels - the columns its security paths start from - and UPDATE on those
  columns is granted to that role, `ytproxy`'s admin role, while the other
  grantees get UPDATE on the other columns only.

Both are in Schema Guard 2.6.0's notes and are carried by 2.6.1, which is
published; a deploy that finds the envelope CHECK already in place counts no
change. **Shipped** and **tested** in the crate. What the proxy does with an
encrypted column, and which groups' members it opens one for, is chapter 13's;
the table of groups that encrypt columns is in `signon` 1.2.0 and is
**shipped**.

*Example: `ex/p3/12-the-registry-read-back/`.*

## Where the argument fails

**Nothing is measured.** No source gives the per-row cost of a policy whose
path is an existence check, the rewrite's added latency for a declared table,
or the deploy time of a file of declared tables. This chapter prints no
figure.

**No guidance on a level scale.** The sources establish the security access
level and a review level, and allow any name. Nothing says how many levels a
schema should have, what they should mean, or when a team should use a level
rather than an attribute.

**A level is matched by its name.** A table's level and a person's level meet
only by spelling. The sources describe no check that compares the names a
schema declares with the names `signon`'s rules issue. The failure is closed -
a name nobody holds is level 0 for everyone, so its table shows no row - and
it is found by what readers do not see (**derived**).

**PostgreSQL only.** The declaration is deployed on PostgreSQL. `sge`'s
SQLite and MySQL builds carry none of the mode's helpers, and Schema Guard's
cross-vendor mapping documentation does not list a table's `security`.

**A roll is a mixed schema.** On a cluster a declaration rolls with its file,
node by node, as Part 2 chapter 13 rolls any schema. While it rolls, nodes
differ in what a table shows, so a declaration change falls under the
backward-compatibility rule of Part 2 chapter 11 like any other (**derived**).
No source describes a roll of a declaration in particular.

**Two test estates.** Schema Guard's real-server tests and `sge`'s own test
exercise the deploy; the public fixture deploys its file with a small program
of its own built on Schema Guard 2.5, not through `sge`. No single run takes a
declaration from `sge` through a cluster roll to a person's rows.

## What follows

Chapter 13 takes the encrypted column this chapter declared and the groups
that key it. Chapter 14 is the filtering `ytproxy` does over the same registry
and schema map, and the list of refusals on the way in. Chapter 19 owns the
public fixture that runs one declared file in both modes. Part 2 owns the
versioning, the dump, the roll and the backward-compatibility rule this chapter
borrowed.

## Examples

Four are **verified**: two from Schema Guard's unit tests as the nightly's
`deps` run of 2026-12-04 logged them, Schema Guard's tests against a real
PostgreSQL server as its own `ci` workflow logged them on the commit of
2.6.1, and `sge`'s two tests as its own `e2e` workflow logged them on a
PostgreSQL the job installed, each trimmed where marked. One is
**illustrative**: a declaration file written from the public README's keys,
with what each mode would make of it and no output, because it was not
deployed. `ex/README.md` defines the classes.

- `ex/p3/12-the-declaration-read/` - Schema Guard's tests of a declaration
  read and a schema file linked as a deploy does: the key and its three
  parts, a path of joins and its entity, the alias said once and taken
  whatever the order, the levels as named paths and levels alone, the
  checked rewrite variant's four checks and a level's path under them, and
  the refusals made when the file is read. It marks that they connect to no
  database.
- `ex/p3/12-against-a-real-server/` - Schema Guard's tests on a throwaway
  PostgreSQL server: the rows a person at a level reaches, level 0 and an
  empty level, the reviewer of every department, the hidden parent of a
  task, the writes refused above the writer, a level's type said by name;
  the three modes and the data rows; an alias across files, against its
  entity, and carried; two tables reading each other; an older registry. It
  marks that no proxy, node or cluster is in them.
- `ex/p3/12-sges-deploy/` - `sge`'s test of its mode words and its deploy of
  one schema file under each mode, in one transaction and table by table,
  with the item table above its entity taking the entity's alias. It marks
  that the cluster's options row is read from the README, not tested.
- `ex/p3/12-the-registry-read-back/` - Schema Guard's tests of a registry
  row read back, a declaration written as it was read with the mode never
  written, an older row, and the 2.6 columns: an encrypted column, the
  label columns given to one role, and an envelope CHECK already there
  counting no change. It marks that the schema map is not in them.
- `ex/p3/12-one-file-three-modes/` - one file of three tables - a defining
  table with a level, a documents table with a path of joins, a level
  through the same hop and one of its own, and a tasks table with none -
  and what off, the rewrite mode and row-level security would make of it,
  with the checks the stricter rewrite variant would make first. It marks
  that nothing was deployed.

The templates of section 11 are Part 2's example
`ex/p2/06-template-refusals/`, which this chapter does not repeat.

## Sources

Public, quotable with attribution:

- `schema_guard/README.md` (MIT), section Row access: the declaration, paths,
  alias, levels, the deploy's mode, the file's checks, the hidden parent, the
  refused paths, templates and the registry.
- Schema Guard's tests (MIT): the declaration read and checked, paths,
  levels, the file's checks, refusals and templates in the crate; the
  policies, levels, aliases across files and the older registry against a real
  PostgreSQL server; read in the nightly's `deps` run `20261204-050027` and in
  Schema Guard's `ci` workflow run `46926610278`.
- `sge/README.md` (MIT), sections Schema files and YT Cluster: templates, the
  migration options and the mode words, the backward-compatibility rule; and
  `sge`'s test of a schema file's declarations deployed, read in its `e2e`
  workflow run `47284153669`.
- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial): its schema file with the four shapes, its README,
  and its setup script's checks of the two databases and the schema map.

Release notes: `schema_guard/release-notes/2.5.0.md` (2026-11-22: the
declaration, named paths, the modes, the hidden parent, the SQL part, the
loader; 219 tests), `2.6.0.md` and `2.6.1.md` (encrypted and label columns, the
SQL part with no key); `sge/release-notes/2.5.0.md` (2026-11-22: row access
with a schema file, the snapshot) and `2.5.1.md` (the mode's helpers in the
PostgreSQL build only).

Read for mechanism and not reproduced: `schema_guard/agent.md` on the
migration options and the security pass.

<!-- nav -->
*[&larr; 3.11 RLS against LABAC](11-rls-against-labac.md) &middot; [up: Part 3](00-part.md) &middot; [3.13 Column encryption &rarr;](13-column-encryption.md)*
<!-- /nav -->
