# 06-sql-slots - where a declaration may put SQL, and what becomes of it

**Class: Verified** - the slots and the statement each one lands in are lifted
from `sge/examples/sql-and-yaml/`, one of the sixteen example directories sge's
`e2e` workflow runs on a fresh `postgres:14`, case E1 of its assertions: run
`46928947673` of 2026-12-02, 51 passed and 0 failed. The output quoted below is
that example's own expected `pg_dump`, kept in the repository at
`test_result.sql` and diffed against the live dump on every run.
`P1_0__sp.sql` here is that directory's file verbatim.
`S1_0__slots.yaml` and `S2_0__unchanged.yaml` fill the slots the shipped
example leaves empty and were **not run**: no output is shown for them.
**Requires:** `run.sh` needs `psql`, `pg_dump`, the `sge` binary, a database it
may create a schema called `slots` in, and the four connection lines of
`sge.cfg`. No cluster, no container runtime, no Python.

**Chapter:** 2.06, *Table templates and custom SQL in a schema*
**Supports:** the section *Where custom SQL may be written in a declaration* -
the whole list of slots and the statement each lands in; and the section *Custom
SQL is applied once and never compared again*, for which `S2_0__unchanged.yaml`
is the whole experiment.

## What it shows

**The slots, with the statement each one is written into.** Every row is
**shipped**, from the source file named in the last column:

| slot | where the fragment goes | source |
|---|---|---|
| table `sql` | appended after the `CREATE TABLE`'s closing parenthesis | `table.rs`, the `suffix` in the `CREATE TABLE` format |
| table `constraint` | into the same statement, after a comma, *inside* the parenthesis | the same format string |
| column `sql` | into the `CREATE TABLE` when the table is new; into `ALTER TABLE ... ADD COLUMN` when the column is | `column.rs` `column_def`, `table.rs`'s three `ADD COLUMN` arms |
| column `type` | verbatim, and it is the column definition | `column.rs`, `column_type` |
| column `defaultValue` | verbatim, as the column's `DEFAULT` | `column.rs`, `default_value` |
| foreign key `references` | the table of the `REFERENCES` clause; its columns are that table's primary key, read from the document | `table.rs`, the `pks(...)` call |
| foreign key `sql` | appended to `ALTER TABLE ... ADD CONSTRAINT ... FOREIGN KEY (...) REFERENCES ...` | `table.rs`, the fk format string |
| index `using` | `CREATE INDEX ... USING <using>` | `index.rs`, `build_create_index_sql` |
| index `collate`, `order`, `nulls` | `(<column> COLLATE <collate> <order> NULLS <nulls>)` | the same function |
| index `sql` | **deprecated in favour of the four above** - read for one thing only, whether it contains the word `UNIQUE` | `index.rs`, the two `is_unique` expressions |
| trigger `event`, `when`, `proc` | `CREATE TRIGGER <name> <event> ON <schema>.<table> <when> EXECUTE PROCEDURE <proc>;` | `column.rs`, `trig_def` |
| `description` | into a `COMMENT ON`, as one literal | `table.rs`, `sql_literal` |

**Nothing validates any of it.** A fragment is inserted verbatim and the only
gate it meets is PostgreSQL's refusal at apply time. Column, trigger and grant
names *are* sanitised - by truncation rather than refusal, which is
`ex/p2/06-comment-cut/` - while `type`, `defaultValue`, `sql`, `constraint` and
`proc` are not sanitised at all (**shipped**, the `as_str_esc` and
`safe_sql_name` call sites in `schema_guard/src/column.rs` and `src/table.rs`).
That pair of facts is why the crate's own guidance reads as it does: a schema
file is code, to be reviewed as code and never built from user input.

**The shipped example is worth more than the README's declaration**, because it
shows what the slots are *for*. `sge/examples/sql-and-yaml/S1_0__schema.yaml`
fills three of them - `sql: UNIQUE` on a column, `sql: tablespace pg_default` on
the table, and `defaultValue: uuid_generate_v4()` - and two of those three name
things that do not exist until the `P` file beside them has run. The crate's
README, by contrast, fills four slots with placeholder lines beginning `--`,
every one of which reads as the empty string: see `ex/p2/06-comment-cut/`.

Here is what that example's own CI run produces, quoted byte for byte from
`sge/examples/sql-and-yaml/test_result.sql` lines 93-99, 143-144 and 148 - the
expected `pg_dump` the run diffs against:

```
CREATE TABLE test_schema.test_table (
    id integer NOT NULL,
    test character varying(250),
    uuid uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    updated_at timestamp without time zone,
    extra character varying(80) DEFAULT public.uuid_generate_v4() NOT NULL
);
```

```
ALTER TABLE ONLY test_schema.test_table
    ADD CONSTRAINT test_table_uuid_key UNIQUE (uuid);
```

```
CREATE TRIGGER tr_ts_tt_updated_at BEFORE UPDATE ON test_schema.test_table FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
```

Three slots, three readings:

- **`sql: UNIQUE` on the `uuid` column became a unique constraint**, named by
  PostgreSQL rather than by the file. The fragment went into the column's
  definition inside the `CREATE TABLE` and PostgreSQL did the rest. This is also
  the one fragment that survives a vendor change: a column's `sql` of keywords
  every vendor reads alike is converted into the schema's own fields on another
  vendor - `UNIQUE` into a unique index, `NOT NULL` and `NULL` into `nullable`,
  `PRIMARY KEY` into `primaryKey` (chapter 16).
- **`defaultValue: uuid_generate_v4()` came through verbatim** and resolved to
  `public.uuid_generate_v4()`, a function that exists only because
  `P1_0__sp.sql` ran `CREATE EXTENSION IF NOT EXISTS "uuid-ossp"` first.
  Likewise the trigger's `proc: set_updated_at()`, which that same `P` file
  creates. Neither is a thing the YAML schema can declare.
- **`sql: tablespace pg_default` on the table left no trace in the dump at
  all.** `pg_default` is the default tablespace, so `pg_dump` has nothing to
  print. A table's `sql` can be a fragment whose only record is the statement
  that is no longer anywhere - which is the next finding's shape in miniature.

**And the next finding, which `S2_0__unchanged.yaml` exists for.** That file
changes every write-once slot of `S1_0__slots.yaml` and nothing else: the
table's `constraint` and `sql`, two columns' `sql` - including taking `UNIQUE`
off - and the foreign key's `sql`. The table already exists by then, so none of
it produces a statement. Two repository notices say so from two directions
(**shipped**, `sge/README.md`):

- "Adding sql & constraint on existing column/tables won't produce an ALTER
  TABLE (except FK but sql)"
- a snapshot writes "Only column name and type, pk, will be created, but not
  null and fk constraint", and "No CHECK constraint, special sql on table or
  column definition"

Together those make custom SQL write-once and **undiffable**: there is no state
to compare, so there is no drift to detect. The declaration ends up saying one
thing and the database another, and no tool in the set can tell you.

The trigger and the index are deliberately left unchanged in that file, because
both *are* compared - a changed trigger is `SG-E046` and a changed index
`SG-E063` - which is chapter 2.04's subject and `ex/p2/04-refusals/`. Changing
them would stop the migration on the first difference and hide this one.

## How to run it

```sh
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # two passes, two dumps, one diff
```

Pass 1 applies `P1_0__sp.sql` and `S1_0__slots.yaml` and dumps the schema. Pass
2 adds `S2_0__unchanged.yaml` and dumps it again. The two dumps are then
diffed, which is the finding in one command.

## What to look for

- **In pass 1's `plan`, the statements rather than the summary.** Each
  fragment should be visible in the row of the table above that names it: the
  `CHECK (amount >= 0)` inside the parenthesis, `tablespace pg_default` after
  it, `on delete restrict on update cascade` on the `ADD CONSTRAINT`, and
  `USING btree (label COLLATE "C" DESC NULLS LAST)` on the `CREATE INDEX`. If
  any of them is somewhere else, that row of the table is wrong.
- **Whether the `CHECK (amount < 1000000)` on a column's `sql` survives at
  all.** A column's `sql` goes into the column definition, and PostgreSQL turns
  a column-level `CHECK` into a table constraint of its own naming. Read the
  dump for its name.
- **In pass 2, that the diff is empty.** Five changed values, no statement, no
  refusal, no message. A migration that reports success and changes nothing it
  was asked to change is this chapter's version of chapter 2.04's
  `without_failfast`, except that here nothing was ever treated as a change.
- **The `uuid` column in pass 2.** The declaration no longer says `UNIQUE` and
  the unique constraint is still there. That is the clearest single reading of
  write-once: a declaration cannot take back what it put in.
- **The snapshot at the end.** It should carry the column names, the types and
  the primary key, and none of the `CHECK`, the foreign key, the `UNIQUE` or the
  tablespace. Round-tripping a schema through a snapshot loses every slot in the
  table above. That is chapter 09's, measured there.

## What it cannot show

- **Nothing in this directory was run here.** This machine has no PostgreSQL,
  no container runtime and no cluster. What makes the class **Verified** is that
  the three quoted blocks are the *shipped* example's expected output, which
  sge's `e2e` workflow produces and diffs on every push, on every pull request
  and on a daily cron (**tested**, `sge/.github/workflows/e2e.yml` with
  `e2e/run.sh` check E1: "every example (examples/*/test.sh): migrate, snapshot
  and pg_dump on a fresh PostgreSQL", run `46928947673` of 2026-12-02, 51
  assertions and none failed). The two YAML files written here were not part of
  that run.
- **Most of the slot list is a reading of the source, not a test.** Three rows
  are asserted - a column's `sql`, its `defaultValue` and a trigger's
  `event`/`when`/`proc` - because case E1 diffs the expected dump that carries
  all three, in run `46928947673`. For the other nine rows no test in either
  repository asserts where the fragment lands. The rows above were read on
  2026-12-01 against crate version 2.6.0 and sge 2.6.0, and a reader should
  re-read `build_create_index_sql` and the `CREATE TABLE` format string before
  trusting them against a later version.
- **How much of a real schema ends up in these fields is not settled, and that
  is what decides the size of the risk.** This directory shows that the fields
  exist and are undiffable. Whether a production schema puts one `UNIQUE` in
  them or every check constraint it has is the chapter's own open question, and
  nothing here answers it.
- **The deprecated index `sql` is not exercised.** `S1_0__slots.yaml` uses the
  four fields, as current guidance says to. What an `index: { sql: ... }` does
  beyond the `UNIQUE` test is not shown, and the chapter does not claim it.
- **No vendor other than PostgreSQL appears.** Custom SQL does not travel: a
  table's, column's, index's or foreign key's `sql`, and a table's `constraint`,
  are left out of the cross-vendor mapping, each omission reported rather than
  dropped quietly. That is chapter 16's at full length, and the only piece of it
  visible here is why the shipped example writes `sql: UNIQUE`.

## Source

`sge/examples/sql-and-yaml/` for the whole of the verified half:
`S1_0__schema.yaml` for the three filled slots, `P1_0__sp.sql` for the function
and the extension they depend on, `test.sh` for the method, and
`test_result.sql` for the three quoted blocks.
`sge/.github/workflows/e2e.yml` and `sge/e2e/run.sh`, check E1, for its running
in CI, with run `46928947673` of 2026-12-02 as the run the quoted blocks were
diffed in. `schema_guard/src/table.rs` for the `CREATE TABLE` format
string with its `constraint` and `suffix`, for the three `ADD COLUMN` arms, for
the foreign-key `ADD CONSTRAINT` and the `pks(...)` lookup, and for
`sql_literal` behind a `COMMENT`; `schema_guard/src/column.rs` for
`column_def`, `trig_def`, and for which fields go through `as_str_esc` and
`safe_sql_name` and which through neither; `schema_guard/src/index.rs`
`build_create_index_sql` for the four index fields and the two `is_unique`
expressions that are all that is left of an index's `sql`.
`schema_guard/README.md` for the declaration with every slot filled - whose
four `--` placeholders are `ex/p2/06-comment-cut/`'s subject - and
`schema_guard/yaml.md` for the field reference. `sge/README.md` for both
restriction notices, which are the write-once claim. Chapter 2.06 for the
argument; `ex/p2/04-refusals/` for `SG-E046` and `SG-E063`, the two comparisons
`S2_0__unchanged.yaml` stays away from, and `ex/p2/06-comment-cut/` for what
happens to a fragment that begins with `--`.
