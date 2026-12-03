# 05-what-the-record-says - two records of one run, and three questions

**Class: Verified** - `snapshot.expected.yaml` and `pg_dump.expected.sql` are
**byte copies** of `sge/examples/sql-and-yaml/test_result.yaml` and
`test_result.sql`, the two expectations that example's `test.sh` diffs a real
run against. CI runs it on a fresh PostgreSQL 14 on every push and once a day,
as step E1 of `sge/e2e/run.sh` (`sge/.github/workflows/e2e.yml`), and run
`46928947673` of 2026-12-02 passed with 51 assertions and none failed - so
every contrast read off these two files is asserted by a green run rather than
by this book. They are committed expectations, **not output of anything run
here**: no migration, no snapshot and no `pg_dump` was run on the authoring
machine, and the history half of the record is **Illustrative** - nothing
commits it anywhere, so no history row is shown.
**Requires:** nothing to read the two files and the contrasts below. For
`record.sql`, a database a mixed migration has already touched - the shipped
example's, kept alive with `./test.sh sql-and-yaml psql`, which needs a
checkout of `sge` and a container runtime. For `run.sh`'s second half, the
`sge` binary, `pg_dump` and a database of your own. The authoring machine has
none of these, so neither was run.

**Chapter:** 2.05, *Mixing declarative and imperative*
**Supports:** the section *What the record does not say* - that the snapshot
does not say which half made what, that what the snapshot leaves out matters as
much as what it keeps, and that the history row does not say what code is
installed, which is the stated purpose of the practice of marking a function
body with its version and ticket number.

## What it shows

One mixed run, two committed records, and three questions a reviewer asks that
neither answers. Every line below is read off the two files in this directory;
line numbers are theirs.

**Question one: which half made this column?** The snapshot's `test_table`
carries five columns, and `extra` is the fifth
(`snapshot.expected.yaml:118-123`):

```yaml
      - column:
          name: extra
          type: varchar(80)
          defaultValue: uuid_generate_v4()
          constraint:
            nullable: false
```

`extra` was added by `V1_0__table.sql`, an SQL script, with a `NOT NULL` and a
default. Nothing in the snapshot marks it: it has the same shape as the four
columns the `S` file declared, in the same list, in position order. And the
second `S` file never mentions it and does not lose it - a YAML deploy drops
nothing the file leaves out. **Tested**, in the sense that this file is what
CI asserts a real run produces.

**Question two: what did the snapshot leave out?** Hold the two records side by
side. `snapshot.expected.yaml` contains **no mention of a trigger, a function
or an extension** - zero occurrences of any of those words in 124 lines - while
`pg_dump.expected.sql` carries all three, and the function's whole body:

| object | in the snapshot | in the filtered `pg_dump` |
|---|---|---|
| the four declared columns and `extra` | yes, as `column:` entries | yes, inside `CREATE TABLE` |
| the primary key | yes, `primaryKey: true` | yes, `ADD CONSTRAINT ... PRIMARY KEY` (line 139) |
| the uniqueness of `uuid` | yes, but as a column `index:` with `unique: true`, named `test_table_uuid_key` (lines 112-114) | yes, as a table constraint, `ADD CONSTRAINT test_table_uuid_key UNIQUE (uuid)` (line 144) |
| the trigger `tr_ts_tt_updated_at` | **no** | yes, one `CREATE TRIGGER` line (line 148) |
| the function `set_updated_at()` | **no** | yes, with its whole body (lines 24-36) |
| the `uuid-ossp` extension | **no** | yes (line 17) |
| the sequences behind the two `serial` columns | **no** | yes, two `CREATE SEQUENCE` with their `OWNED BY` (lines 77, 111) |
| the table's description | yes, `description: Test table` (line 94) | **no** - `test.sh` filters `COMMENT ON` out of the dump |
| the `sql:` suffixes that produced the `UNIQUE` and the tablespace | **no** `sql:` key at all | only their effect, and `pg_default` is the default so the tablespace is not printed either |

So the trigger and the function - both products of the `P` script and the `S`
file's own trigger block - exist in the database and in the dump and not in the
snapshot; and the table's description exists in the database and in the
snapshot and not in the dump. **Each record is missing something different, and
neither is the schema.** The example's `test.sh` diffs both, which is why this
contrast is **tested** rather than asserted, and how little a snapshot reads
back is chapter 09's subject.

**And one thing the snapshot asserts that is easy to miss.** Line 94 says
`description: Test table`. That is `S1_0__schema.yaml`'s wording.
`S2_0__schema.yaml` declares `description: Test table description updated`, and
it is the later version. The committed expectation carries the *earlier*
wording, so a green CI run asserts that the second file's new description never
arrived - which is trap 4 working as specified: a table's comment is written
whenever the table changed in the run, and at version 2.0 the table did not
change. **Derived**, by reading the two shipped files against this expectation;
the behaviour it follows from is **shipped** and marked verified in the code.

**Question three: which version of this body is installed?** The history table
has seventeen columns - the source, the target, the kind, the version, the
checksum, a script tag, the catalog, who ran it and when, whether it succeeded,
a message, how long it took, how many times and how big it was - and **no
column for a body** (`sge/src/hl_table.yaml`, read whole). The snapshot in this
directory carries that table's own definition, all seventeen columns of it
(lines 7-88), which is a pleasing accident: the record of the run and the shape
of the record are in the same file, and neither holds a function body.

For a `V` script seventeen columns are enough: the file is immutable and the
checksum identifies it. For an `R` script holding a function it is not, because
the file has been overwritten and the row describes the overwrite. The
repository's own stored-procedure example is that round trip -
`sge/examples/sp/` writes `R1__sp.sql` from `sp_first.sql`, migrates, asserts
the function's return value, overwrites the file with `sp_second.sql`, migrates
again and asserts the new value - and the first body carries the hint in its
own comment: the best practice is to put comments, a ticket number, a version
or any information about the code in there. The comment inside the function is
then the only way to learn which version of that code a database runs.
**Asserted**, enforced by nothing.

`record.sql` is those three questions as six queries, against a database a
mixed run has touched. Query 1 is written to be unanswerable.

## How to run it

```sh
# nothing is needed to read the two expectation files
less snapshot.expected.yaml
less pg_dump.expected.sql

# to check the copies against the files they came from
SGE_SRC=/path/to/sge sh run.sh

# to have a database to ask the three questions of
cd "$SGE_SRC" && ./test.sh sql-and-yaml psql
# at the psql prompt:
\i /path/to/ex/p2/05-what-the-record-says/record.sql
```

`./test.sh sql-and-yaml psql` leaves the container up and writes
`test_result.out.yaml` and `test_result.out.sql` beside the committed pair in
the example's own directory. Those two are the run's output; the two files here
are copies of the committed expectations the run is diffed against.

## What to look for in the two expectations

- **`snapshot.expected.yaml:118`, the `extra` column.** Read the four entries
  above it. There is no difference in kind, and that is the finding: the
  snapshot is a statement about a database, not a record of a directory.
- **Search the snapshot for `trigger`.** No match. Then search the dump:
  one `CREATE TRIGGER` line at 148, and the function it calls at 24, with
  its body printed whole.
- **The two forms of one constraint.** `index: unique: true` in the snapshot
  against `ADD CONSTRAINT ... UNIQUE` in the dump. Same object, two
  vocabularies, and neither is the `sql: UNIQUE` suffix in the `S` file that
  asked for it.
- **`description: Test table` at snapshot line 94**, against
  `S2_0__schema.yaml`'s `description: Test table description updated`. The
  expectation is the older text, on purpose.
- **The `sge_history` block inside the snapshot.** Count the columns. Then look
  for one that could hold a function body.
- **The first two lines of the snapshot.** `# sge-mark: {"version":"2.0"}` and
  `source: postgres.14` - the version it was taken at and the engine it came
  from. Neither says which half of the directory produced any of what follows.
- **In `record.sql`, query 1 against query 2.** Query 1 lists five columns with
  no provenance; query 2 lists the scripts with no contents. The reviewer's
  question lives between the two, and neither record has it.

## What it cannot show

- **Nothing here was run.** The two files are committed expectations copied
  into this directory. No migration, no `snapshot`, no `pg_dump`, no history
  row and no timing from the authoring machine appears anywhere in it.
- **No history row is shown at all.** A mixed run writes them and `after.sql`
  prints them to the log, which no expectation file in the example captures -
  so there is nothing for this directory to copy and nothing here quotes a row.
  `ex/p2/03-history-table/` has the table's shape, and `record.sql` query 2 is
  how to read the rows back.
- **The snapshot is read as a file, not as a program.** What `sge snapshot`
  does and does not read back from the catalog is `sge/man/en.h2m` §11's own
  warning and chapter 09's subject; this directory reads one snapshot of one
  schema.
- **The two records are not compared on a cluster.** `yt-cluster/sge_worker.md`
  §*Gaps* 3 says the cluster's snapshot compare keeps column names, types and
  the primary key, and that NOT NULL, foreign keys, unique and check
  constraints, indexes, triggers, functions, views, sequences, grants and
  policies are not compared - while the snapshot in this directory does carry
  `nullable: false` and a unique index. Which of those is the cluster compare's
  actual reach is not read here, and the two statements are worth reconciling
  before either is quoted.
- **The `sp` round trip is cited, not re-run.** Its two expectations are one
  line each and they are in its own directory; `ex/p2/03-twice/` and
  `ex/p2/02-repeatable/` are where the repeatable contract is established.
- **No measurement.** What a reviewer gets wrong reading these two files, how
  long it takes, how often a function's version is unknown in production:
  counted nowhere.

## Source

Both expectation files are `sge/examples/sql-and-yaml/`: `test_result.yaml`,
diffed against the `--snapshot_to` output, and `test_result.sql`, diffed
against `pg_dump -s` filtered by that `test.sh`'s own
`grep -Ev "\-\-|SET|COMMENT ON|pg_catalog.set_config|^\\(un)?restrict "`.
CI runs the example as step E1 of `sge/e2e/run.sh` under
`sge/.github/workflows/e2e.yml`, green in run `46928947673` of 2026-12-02:
**tested**. The objects in each record, and
the absences, are read off the two copies in this directory.

Both are the release's own expectations: 2.6.0 refreshed the examples' expected
snapshots and dumps, which is where the `# sge-mark:` first line comes
from - a snapshot now opens with the last `V` version applied and the tag its
`R` scripts last ran with, **shipped** in 2.6.0. That this file carries it is
covered by the same diff and so by the same run.

That a schema file creates what is missing, alters what differs and drops
nothing it merely leaves out is `sge/man/en.h2m` §13 - which is why `extra`
survives the second `S` file. That a table's comment is written whenever the
table changed in the run, and a column's only when the table is created, is
trap 4 of `schema_guard/agent.md`, marked verified in the code. That
uniqueness is expressed as a unique index rather than a column constraint is
that file's *YAML in short*. All **shipped**.

The history table's columns, and the absence of one for a script's body, are
`sge/src/hl_table.yaml`: seventeen columns, with `source_type` carrying the
description "P: Pre-Deploy, S: Schema, V: Version, R: Re-Runnable, A:
After-Migrate". **Shipped**, and chapter 2.03 with `ex/p2/03-history-table/`
owns the columns.

The round trip for a body is `sge/examples/sp/`: `test.sh` copies
`sp_first.sql` to `R1__sp.sql`, migrates, diffs `select test_sp()` against
`test1_result.txt`, copies `sp_second.sql` over the same file, migrates again
and diffs against `test2_result.txt`. **Tested**, in the same CI sweep. The
hint asking for comments, a ticket number, a version or any information about
the code is in `sp_first.sql`'s own body; the author asks for the same thing in
`cap/p4old/03`, in the same breath as backward compatibility in repeatable
scripts. **Asserted.**

`sge/man/en.h2m` §11 is the snapshot's own warning that not every column
property is read back from the catalog and that some types are not supported,
so a snapshot can differ from the YAML it was deployed from. **Shipped**, and
the whole of chapter 09.
