# 03-on-create-only - five declarations an existing object never sees

**Class: Illustrative** - not run for the book, so no output is shown at all.
The run instructions are complete: `run.sh` needs no editing beyond the four
connection lines in `sge.cfg`, and it keeps the two catalog read-outs so that
the comparison is a `diff` rather than a squint.
**Requires:** the `sge` binary, `psql` and a PostgreSQL to connect to, with a
database nobody minds it creating a schema called `app` in - the authoring
machine has none of the three. Nothing cluster-specific, and no container
runtime. Step 4's second half needs no server at all: it is a statement about
where an option lives.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §Declared on create, never revisited - the five keys read when an
object is created and never again, the table comment as the exception in the
other direction, and the consequence a reviewer carries: a file can be a true
statement of intent and a false statement of the database at once, and reading
it will not say which.

## What it shows

One declaration creates four columns and honours every key on each of them.
A second declaration changes four of those keys - and adds one genuinely new
column, so that the run definitely does something. Then the catalog is read
twice and the two read-outs are diffed.

| the key the second file changed | on `tier`, `email` or `code`, which exist | on `phone`, which this file creates |
|---|---|---|
| `defaultValue` rewritten | nothing; defaults are set only at column creation | the default is set |
| `nullable: false` on a nullable column | nothing; `NOT NULL` is never added | `NOT NULL` is in the column's definition |
| a column `description` rewritten | nothing; column comments go in at table creation | the comment is written |
| a changed `sql` suffix | nothing; used only when its object is created | the suffix is in the column's definition |

Every line of that is **shipped**. The reason is one shape in the code rather
than four decisions: a column's full definition - its type, its `NOT NULL`, its
default, its `sql` suffix - is assembled by one function, `PgColumnDfn::def`,
and that function is called in exactly two places, the `CREATE TABLE` and the
`ALTER TABLE ... ADD COLUMN`. For a column the table already has, the diff loop
compares two things and only two: the type, and whether the database has
`NOT NULL` where the file says nullable. There is no branch that could notice a
changed default, because nothing reads the declared default back.

**The nullability case runs one way only.** The comparison in the code is
`!existing_nullable && desired_nullable` - the database has `NOT NULL`, the file
says nullable, so the constraint is dropped. The opposite is not there. A
column first deployed nullable stays nullable however the file is edited, and
nothing says the line was read and discarded.

**The table comment is the exception, and it is in the other direction.** It is
written whenever the table changed - the code sets `changes.comment` inside the
`if exec` branch - so `after.yaml`'s new table description does land, carried in
by the unrelated column it adds. Which makes the asymmetry worth seeing in one
run: the table's comment is current, every column comment is as old as its
column.

**The fifth row has its own file, because it does not go quietly.** `pk.yaml`
declares a composite primary key on a table whose primary key is one column.
The tool's restriction notice says the composite primary key is "only on create
table", and that is right about the expression: a composite key is written as a
composite key only inside `CREATE TABLE`. What the library does with a
*different* primary key on an existing table is not nothing, though - it is a
refusal. Under default options a declared primary key that differs from the
existing one returns an error naming both, because dropping the constraint
would drop the unique index behind it; `with_index_drop` turns that into a
`DROP CONSTRAINT` and an `ADD PRIMARY KEY`. That refusal is chapter 05's
subject, and step 4 of `run.sh` is where to see it.

**And the option is not a config line.** `with_index_drop` is not one of sge's
options: a line for it in `sge.cfg` is reported as ignored and dropped, because
the config loader keeps only keys it knows. Standalone, the tool runs with
schema_guard's defaults. The two ways to reach the option are the cluster's own
`C sg_migration` configuration row, read with `--yt_cluster`, and the library,
where it is a `MigrationOptions` value. The code's own comment gives the reason:
turning one on lets a migration destroy an object, which is not something to
leave on in a properties file.

## How to run it

```sh
# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

Four steps, each printed before it runs:

1. `before.yaml` staged as `one/S1__customers.yaml`, planned, migrated, and the
   catalog read into `before.out.txt`.
2. `after.yaml` the same way, into `after.out.txt`. **Read the plan of step 2
   before the migrate** - it is the shortest statement of the whole finding.
3. `diff before.out.txt after.out.txt`.
4. `pk.yaml` on its own, planned, with what the refusal says and where the
   option that would allow it actually lives.

`plan` is `migrate`'s dry run and changes nothing; it connects before it reads
a file, so it does not run without a server. `run.sh` removes its staging
directory at the end and writes nothing else outside the database.

## What to look for

- **The diff in step 3 is short, and every line of it is about `phone`.** One
  column added, one table comment changed. Four declarations rewritten and no
  trace of any of them.
- **`tier`'s default is still `'standard'`.** The file says `'premium'`, has
  said so since step 2, and will go on saying so. No error, no warning, no
  history row about it - the default a row gets is the one from the day the
  column was made.
- **`email` is still nullable.** The second file states a constraint the
  database does not have, and the two will stay out of step for as long as the
  file exists.
- **`tier`'s column comment is the first file's sentence; the table's comment is
  the second file's.** Same run, same table, two different vintages.
- **`phone` has everything.** Default, comment, type: on a column being created
  every key is honoured. The keys are not ignored - they are read once.
- **Step 4's refusal names the old key and the new one.** A refusal that says
  what it refused is worth more than a silent skip, which is exactly what the
  four columns above did not get.

## What it cannot show

- **Nothing here was run.** No output is shown for any step, because the
  authoring machine has no PostgreSQL. The classes are defined in
  `ex/README.md`, and this is what Illustrative means: the instructions are
  complete and nobody has run them.
- **The `diff` in step 3 is a claim, not a transcript.** What the two read-outs
  will differ in is derived from the code paths cited below. Running it is the
  check, and it is the first thing to do with this directory.
- **The composite-PK row of the chapter's table is the tool's restriction
  notice**, `sge/README.md` §Schema/Table deploy by definition restriction
  notice - **asserted**. The library's behaviour, read for this example, is a
  refusal under default options rather than silence, which is a sharper
  statement than "nothing" and belongs to chapter 05. The notice and the code
  are not in conflict about the expression; they read differently about what
  happens to an existing table.
- **No timing, no row counts.** Nothing here measures anything, and no
  published figure times a declarative apply.
- **Only five keys.** These are the five the chapter lists. The format has more
  keys than this, and a key not listed here is not thereby revisited; what is
  claimed is these five.

## Source

That a column's definition - type, `NOT NULL`, default, `sql` suffix - is
assembled by `PgColumnDfn::def` in `schema_guard/src/loader.rs`, and that this
function is reached only from the `CREATE TABLE` branch and the
`ALTER TABLE ... ADD COLUMN` branch of `Table::deploy_plan_pg` in
`schema_guard/src/table.rs`, is **shipped**. That the existing-column branch of
the same loop compares the type and then nullability in one direction only -
`!existing_nullable && desired_nullable`, dropping `NOT NULL` and never adding
it - is the same function, **shipped**.

That a column `description` becomes a `COMMENT ON COLUMN` only in the create
branch is `Table::comments` in `schema_guard/src/table.rs`, called from the
create branch and from nowhere else - **shipped**. That the table's own
comment is written whenever the table changed is the `if exec` branch of the
same function, which sets `changes.comment` - **shipped**, and the `comment`
field of `Changes` is `ex/p2/03-twice/`'s.

The tool states the same restriction, adding `sql` and `constraint` on an
existing column: `sge/README.md` §Schema/Table deploy by definition restriction
notice, three lines - YAML only, no `ALTER TABLE` for `sql` and `constraint` on
an existing object with foreign keys excepted, and the composite primary key
only on create table. **Asserted**; the foreign-key exception is
`Table::deploy_fk_pg` in `schema_guard/src/table.rs`, which does add a foreign
key to an existing column - **shipped**.

The primary-key path on an existing table is the `desired_pk != existing_pk`
guard in `Table::deploy_plan_pg`, with the `ABSENT MEANS UNCHANGED` comment
above it explaining why a file that names no primary key is not read as
removing one: under `with_index_drop` a `DROP CONSTRAINT` and an
`ADD PRIMARY KEY`, and otherwise an error from `table.pk_changed` naming both
keys - **shipped**, and chapter 05's.

That `sg_migration` is not an sge option is **derived**: the option names the
tool accepts are the `args` list of `sge/src/i18n/en_clc.yaml`, which
`CONFIG_APP` in `sge/src/lib.rs` is built from, and `ConfigMap::load` in
`sge/src/dbm_cfg.rs` prints `cfg.ignored` and drops any key not in it.
`sg_migration` reaches the tool from the cluster's configuration row
(`dbm_yt::sg_migration`) - **shipped** - and from a `MigrationOptions` value
through the library. The reason given for keeping it off a properties file is
the doc comment on `migration_options` in `sge/src/lib.rs` - **design
position**.
