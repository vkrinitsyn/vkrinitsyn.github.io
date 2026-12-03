# 05-one-directory - four prefixes in one directory, and what the order buys

**Class: Verified** for half 1 - the mixed directory is
`sge/examples/sql-and-yaml/`, which CI runs on a fresh PostgreSQL 14 on every
push and once a day: step E1 of `sge/e2e/run.sh` runs `examples/*/test.sh`, one
container per example (`sge/.github/workflows/e2e.yml`), and run `46928947673`
of 2026-12-02 finished green with 51 assertions and none failed. The assertion
is that example's own two diffs, not a reading of its log. Half 2 - the same
`S` file with the `P` file taken out - is **Illustrative**: no test anywhere
exercises a declaration whose prerequisite is missing. Nothing was re-run
here, so no transcript of either half is shown.
**Requires:** nothing to read the file table below and the shipped directory it
describes. For half 1 of `run.sh`, a checkout of `sge` and a container runtime;
the example's `test.sh` starts its own PostgreSQL and tears it down. For half 2,
`psql`, the `sge` binary, a database you may create a schema in, and the four
connection lines of `sge.cfg`. No cluster. Both halves **not run** - the
authoring machine has no PostgreSQL and no container runtime.

**Chapter:** 2.05, *Mixing declarative and imperative*
**Supports:** the sections *One directory, and a prefix that routes each file*
and *P before S, and what a declaration cannot create at all* - that a hybrid
schema is a directory with more than one prefix in it rather than a mode, and
that the within-version order buys a licence: a declaration may name an object
the format has no syntax to create, provided a `P` script creates it first.

## What it shows

**A hybrid schema is a file-naming fact.** There is no second tool, no second
history table and nothing in a configuration file declaring a schema hybrid.
`sge/examples/sql-and-yaml/` holds six files that the one `migrate` command
applies in the order their prefixes imply - **shipped**, `sge/man/en.h2m` §1
states the order and `sge/src/i18n/en_clc.yaml` prints it as
`(P)->(S)->(V)->(R)->(after)`:

| file | what it does | what it needs first |
|---|---|---|
| `P1_0__sp.sql` | `CREATE OR REPLACE FUNCTION set_updated_at()`, and `CREATE EXTENSION IF NOT EXISTS "uuid-ossp"` | nothing |
| `S1_0__schema.yaml` | declares `test_schema.test_table`: four columns, a trigger whose `proc:` is `set_updated_at()`, a column whose `defaultValue:` is `uuid_generate_v4()`, a `sql: UNIQUE` suffix on that column, and `sql: tablespace pg_default` on the table | the `P` file, for both of those names |
| `V1_0__table.sql` | `ALTER TABLE ... ADD COLUMN extra character varying(80) not null default uuid_generate_v4()`, then inserts one row | the table, so the `S` file |
| `R1_0__table.sql` | updates the row with `id = 1` | the row, so the `V` file |
| `S2_0__schema.yaml` | the same table at version 2.0, with the table's `description:` changed and nothing else | - |
| `V2_0__table.sql` | inserts a second row | - |
| `after.sql` | prints the table, its rows and the history; recorded nowhere | all of it |

Each prefix is doing the thing only it can do, in the only position that works,
and the directory is one object: one command, one history table, one commit of
the repository. That is the chapter's claim about shape, and the directory is
the whole of the evidence for it.

**The licence is the `P` file.** Neither `set_updated_at()` nor the `uuid-ossp`
extension can be declared: the library that migrates an `S` file parses, and
does not act on, the schema-level `functions`, `procedures`, `views`,
`sequences` and `roles` keys - **shipped**, trap 8 of
`schema_guard/agent.md`, marked verified in the code, with
`schema_guard/src/schema.yaml` carrying those keys under a comment reserving
them for future use. The `S` file may nonetheless name both, because `P` runs
first, and the shipped `P` file says so in its own opening comment: P-files are
executed before the schema has been changed, and are useful for stored
procedures, functions and extensions.

**So an `S` file is not self-contained, and half 2 is that sentence as a run.**
`no-p/S1_0__schema.yaml` is a **byte copy** of the shipped `S` file and the only
file in its directory. The trigger's `proc:` and the column's `defaultValue:`
are inserted verbatim into the generated SQL - identifiers are sanitised, SQL
fragments are not (**shipped**, trap 9) - so what reaches PostgreSQL is a
`CREATE TRIGGER` naming a function that is not there and a default calling a
function the extension has not installed. The run is expected to fail. This
example does not print what it says, because this example has not run it.

**What the failure should leave behind is the second half of half 2.** One `S`
file is one transaction by default: `--schema_transaction=file` is the default
and its help says the guarantee is all or no changes applied by the file
(**shipped**, `sge/src/i18n/en_clc.yaml`). So the table should not survive the
refusal. Whether the history carries a failed `S` row is worth reading rather
than assuming.

One stale detail, **derived** by reading the repository: the shipped example's
own README says to run it with `../test.sh complex`. There is no `test.sh` in
`sge/examples/` and no directory called `complex`; the script is `sge/test.sh`
and the directory is `sql-and-yaml`, so the command is `./test.sh sql-and-yaml`
from the repository root. `run.sh` here uses that form.

## How to run it

```sh
export SGE_SRC=/path/to/sge          # for half 1 only
sh run.sh

# or by hand, half at a time:
cd "$SGE_SRC" && ./test.sh sql-and-yaml         # the shipped example, in Docker
cd "$SGE_SRC" && ./test.sh sql-and-yaml psql    # ...and keep the container up

$EDITOR sge.cfg                                 # the four connection lines
sge -c sge.cfg --source_dir=./no-p migrate      # expected to fail
```

`sge/test.sh` starts a PostgreSQL 14 in Docker itself, builds the binary if it
is not already there, and removes the container afterwards; with `psql` as a
second argument it leaves it up, which is when the history is worth reading.

Half 2 wants a database that does **not** already have `set_updated_at()` or
the `uuid-ossp` extension. A database left over from half 1 has both, and then
there is nothing to demonstrate.

## What to look for when it is run

- **Half 1 is silent when it passes.** `test.sh` ends with two `diff`
  invocations; output from either is a failure. The run itself prints the
  migration, the snapshot and the dump along the way.
- **The `id` column of the history is the order within a version.** Rows are
  written as the scripts run, so version 1.0 reads `P`, `S`, `V`, `R`.
  `executed_on` can be equal across a whole version and is not the thing to
  sort by.
- **`after.sql` has no history row**, by design: after scripts are not tracked
  and do not fail the migration. Its output is in the log only.
- **In half 2, which name is refused first.** Both the trigger's function and
  the column default are missing, and the generator emits the column before the
  trigger; the message that arrives is the first statement PostgreSQL refuses,
  not a summary of everything the file could not have.
- **In half 2, whether `test_schema.test_table` exists afterwards.** It should
  not. If it does, the file was not applied in one transaction, and the reason
  is worth more than this example is.
- **In half 2, whether the run is reported as a failure at all.** A refused `S`
  file is `Err` and the migration stops - failfast is the default
  (**shipped**, `schema_guard/agent.md`). The two hybrid traps that are *not*
  reported, where an object a declaration needs was made by a script instead,
  are a different mechanism; chapter 2.05 names them and nothing in this
  directory exercises them.

## What it cannot show

- **Nothing here was run.** Half 1 runs in the product's CI and is cited, not
  reprinted; half 2 has never been run anywhere. No transcript, no timing and
  no row count appears in this directory.
- **Half 1 proves the order negatively.** A green run shows that `P`, `S`, `V`,
  `R` works. Nothing in the repository runs the other orders and watches them
  fail, and half 2 is the only negative case in this book's tree - one
  prerequisite, removed by hand.
- **Half 2 is one shape of missing prerequisite.** A function named by a
  trigger and an extension behind a default. A view an `S` file does not create
  and a `V` script selects from, a sequence, a role: all on the same list, none
  of them tried here.
- **`D` has no part in this directory.** The shipped example carries no CSV;
  `data_file` and the `D` prefix are chapter 08's.
- **The second version is almost a no-op and that is not an accident.**
  `S2_0__schema.yaml` says in its own comment that there are no schema changes
  from 1.0. What it does change - the table's `description:` - does not arrive,
  and `ex/p2/05-what-the-record-says/` is where that is read off the committed
  expectation.
- **No review measurement.** What a reviewer spends on a directory with four
  prefixes in it, against one with a single prefix, is measured nowhere in the
  sources or here.

## Source

The two ways the tool combines are `sge/README.md`: declarative for rapid
development, with schema definition, comparison and versioning; imperative for
full review and control, with script execution tracking filtered by version and
tag. **Shipped.**

The within-version order is `sge/man/en.h2m` §1 - `P` pre-deploy SQL run once,
`S` schema YAML compared with the database, `V` versioned SQL run once, `R`
re-runnable SQL run again whenever its file changes, then the after scripts -
and `sge/src/i18n/en_clc.yaml`'s `migrate` help states it in one line. The
implementation is `migrate_all_versions` in `sge/src/lib.rs`. All **shipped**,
and chapter 2.02 with `ex/p2/02-order/` owns the order itself.

The directory is `sge/examples/sql-and-yaml/`, with the file list above read
from it; its `test.sh` migrates, snapshots to `test_result.out.yaml` and diffs
against `test_result.yaml`, then filters a `pg_dump -s` into
`test_result.out.sql` and diffs against `test_result.sql`. CI runs it as step E1
of `sge/e2e/run.sh` under `sge/.github/workflows/e2e.yml`, each example on its
own fresh container, and run `46928947673` of 2026-12-02 passed with 51
assertions and none failed: **tested**. `sge/examples/versions/README.md`, the
all-`V` directory, ends by pointing at the all-`S` one and at this one.

What cannot be declared at all is trap 8 of `schema_guard/agent.md` (state of
2026-11-21), each trap marked verified in the code: `data_file`, the table
`transaction` key, `pg_partman`, and the schema-level `roles`, `functions`,
`procedures`, `views` and `sequences` are parsed and not acted on. The keys are
in `schema_guard/src/schema.yaml` under a comment reserving them for future
usage. Two of those entries are the library's boundary rather than the
product's: the tool does act on `data_file` (chapter 08) and on a table's
`transaction` key. Chapter 2.04 reads the whole list off. **Shipped.**

That SQL fragments are inserted verbatim while identifiers are sanitised is
trap 9 in the same file; that a refused change returns `Err` and the whole
migration rolls back under the default failfast is that file's *Failfast is the
default*. The default `--schema_transaction=file` and the all-or-nothing
guarantee it states are `sge/src/i18n/en_clc.yaml`. **Shipped.**

That the shipped example's README names a script and a case that do not exist
is **derived**, from `sge/examples/` having no `test.sh` and no `complex`
directory while `sge/test.sh` takes a case name.
