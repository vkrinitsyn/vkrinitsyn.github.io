# 03-absence - a full declaration, then a file that names one column

**Class: Verified** - the two schema files here are byte copies of
`sge/examples/schemas/S1_0__schema.yaml` and `S2_0__schema.yaml`, a shipped
example directory whose own `test.sh` migrates at `--target=1`, dumps the
schema as YAML and as SQL and diffs both against golden files, then migrates at
`--target=2` and diffs again; CI runs it on a fresh PostgreSQL 14 on every push
and once a day, as case E1 of `sge/e2e/run.sh` under
`sge/.github/workflows/e2e.yml` - `examples/schemas` is one of the sixteen E1
ran in run `46928947673` of 2026-12-02, 51 assertions and none failed. The
two states below are those golden files, which the job's `diff` asserts.
Nothing was re-run here, so no transcript of a run is shown, and `catalog.sql`
and `run.sh` were **not run**.
**Requires:** nothing to read the two files and the two states beside them. To
run `run.sh`: the `sge` binary, `psql` and a PostgreSQL to connect to - the
authoring machine has none of the three. Nothing cluster-specific, and no
container runtime. To re-run the product's own example: a checkout of `sge`,
Docker and the PostgreSQL client binaries, through `examples/test.sh schemas`.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §Absence means unchanged, so a file names only what it needs -
that a column the database has and the YAML does not mention is left where it
is, that a partial table definition is therefore the normal shape of a
declarative file, and that a file trimmed to the new columns and a file its
author believed described the database both pass. Also §The file and the
catalog, and nothing else, for the two inputs and the seven-stage read.

## What it shows

Two inputs decide what a run does, and only two: one YAML file and the catalog
read at the start of the run. `catalog.sql` is the second of them, written out
as a reader can run it - seven stages in the generator's own order, columns,
primary keys, indexes, foreign keys, triggers, grants, and the row-access
registry where the database has one (**shipped**,
`schema_guard/src/loader.rs`, `load_info_schema`). Each stage reads the whole
database and is filtered afterwards; none of them is a per-table query.

The first file declares two tables in full. The second declares
`test_ref_table` with a single column, `extra`, and nothing else - and then
declares `test_table` again, unchanged. So the second file is three things at
once, and each one is the section's claim:

- **a partial table definition**, naming one column of a table that has two
  already;
- **a file that leaves columns alone**: `id` and `test` are not in it, and no
  `DROP COLUMN` is generated for either;
- **a file with nothing to do in it**: `test_table`'s declaration repeats what
  the first file already built, and produces no statement at all.

`test_ref_table` after the second target carries three columns - `id` and
`test` untouched from the first file, and `extra` added. That is **shipped**
behaviour and the crate names it as the first of its two rules; the code says
it in those words, in the comment above the primary-key guard in
`schema_guard/src/table.rs`: absent means unchanged, and only an explicitly
different declaration is a change.

**What the second file does not say is the whole point.** Read on its own it
describes a one-column table, which no database here ever had. It is correct,
and a file whose author believed it described the database would be equally
correct to the tool and wrong to its next reader. Both pass, because the only
thing checked against the database is what the file names. What absence means
in the other direction - that no declaration can express a drop - is chapter
05's.

## The two states, as the product's example asserts them

`sge/examples/schemas/test1_result.sql` and `test2_result.sql`, each diffed
against a `pg_dump -s` of the migrated database with comments, `SET` lines and
`COMMENT ON` filtered out. Only the table this example is about is quoted; the
history table and `test_table` are in those files too and are identical between
the two.

After `--target=1`:

```sql
CREATE TABLE test_schema.test_ref_table (
    id integer NOT NULL,
    test character varying(20)
);
```

After `--target=2`:

```sql
CREATE TABLE test_schema.test_ref_table (
    id integer NOT NULL,
    test character varying(20),
    extra character varying(250)
);
```

One column added, in the position a column added last takes, and the two
columns the second file never mentions unchanged - same names, same types, same
nullability. The difference between the two golden SQL files is that one line
and nothing else.

And the same table as the tool's own snapshot writes it back out, from
`test2_result.yaml` - the declarative format again, now a statement of the
whole table rather than of a change to it:

```yaml
  - table:
      tableName: test_ref_table
      columns:
      - column:
          name: id
          type: serial
          constraint:
            primaryKey: true
            nullable: false
      - column:
          name: test
          type: varchar(20)
      - column:
          name: extra
          type: varchar(250)
      owner: postgres
```

That round trip is chapter 09's subject. It is here for one reason: the
snapshot and the second file are the same format, they describe the same table,
and they do not resemble each other. A snapshot is the state; a declaration is
a demand.

## How to run it

```sh
# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

`run.sh` prints every command before running it: `plan` and then `migrate` at
`--target=1`, `catalog.sql`, the same two at `--target=2`, `catalog.sql` again,
and a snapshot at the end. `plan` is `migrate`'s dry run and changes nothing.
Both commands connect to the history database before they read a file, so
neither runs without a server.

The product's own version of the same two files, with the golden comparisons
above, runs from a checkout of `sge`:

```sh
cd examples && ./test.sh schemas        # Docker, psql and pg_dump
```

## What to look for

- **The diff between the two golden SQL files is one line.** Not "the columns
  are still there" as a matter of trust: the comparison is a byte diff against
  a committed file, and a generated `DROP COLUMN` would fail it.
- **`--target=2` does not drop the first file.** A target drops every file
  *above* it, so the second run loads `S1_0` and `S2_0` both, in that order.
  `S1_0` is read, parsed and compared again, and has nothing to do. Reading the
  file list is `ex/p2/02-target/`.
- **`test_table` appears in the second file in full and changes nothing.** The
  repository's own comment on it is the lesson: you can copy the columns from
  the previous version, or just type the new columns here.
- **Stage 7 answers `false` on a database with no registry.** That is not a
  missing feature; the registry is read if it is there, and the row-access
  material is elsewhere in the book.

## What it cannot show

- **Nothing here was run.** The states above are the product's committed
  golden files, asserted by its own `diff` in CI. No output of `run.sh` or
  `catalog.sql` is shown, because the authoring machine has no PostgreSQL.
- **The seven-stage read is cited, not demonstrated.** `catalog.sql` is written
  from `load_info_schema` and reads the same seven things in the same order,
  but it is `psql` asking, not the generator, and its queries are narrowed to
  one schema so the output fits a page. What the generator actually loads is
  every schema the connection can see.
- **No timing.** No published figure times a declarative apply, so none is
  printed here or in the chapter.
- **The second file was not read by a human reviewer here**, which is the
  section's real hazard and not something an example can stage. The claim is
  that a correct file and a misleading one are the same file; demonstrating the
  misreading needs a reader, not a run.

## Source

That the model is declarative and append-only is **shipped**: pillar 20 of the
product page, `yt/pillars.md`, for the open-source half, and the first of the
two rules in `schema_guard/agent.md` §What it is, with
`schema_guard/README.md` §Merging YAML defined schema and data for the format.
The behaviour itself is
`schema_guard/src/table.rs` - the diff loop that adds a declared column the
table lacks and compares one it has, and generates nothing for a column the
file does not name - with the `ABSENT MEANS UNCHANGED` comment above the
primary-key guard in the same function stating the rule in the code's own
words.

The seven stages and their order are `load_info_schema` in
`schema_guard/src/loader.rs`: `load_info_cc`, `load_info_pk`, `load_info_idx`,
`load_info_fk`, `load_info_tg`, `load_info_grant`, `load_info_security` -
**shipped**.

The two files, the two golden SQL dumps and the golden snapshot are
`sge/examples/schemas/`, and its `test.sh` is what diffs them; CI runs every
example's `test.sh` on a fresh PostgreSQL as case E1 of `sge/e2e/run.sh`
(`sge/.github/workflows/e2e.yml`, on every push, on every pull request and on a
daily cron) - **tested**, run `46928947673` of 2026-12-02. The author's closing
rule, that a declaration adds columns when the table exists and creates the
table with the whole set when it does not, is
**design position**, from the first of the articles in `cap/p4old/`.
