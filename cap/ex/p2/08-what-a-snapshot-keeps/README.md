# 08-what-a-snapshot-keeps - the catalog is read deeper than the file keeps

**Class: Verified** - the asymmetry this directory exists to show is already in
sge's repository as two committed fixtures of one example directory, diffed
against a real PostgreSQL in the same CI run: `sge/examples/sql-and-yaml/`
declares a trigger, its `test_result.sql` holds `CREATE TRIGGER` and its
`test_result.yaml` holds no trigger key at all. Both are quoted below with
their line numbers, and `sge/examples/sql-and-yaml/test.sh` is the script that
compares them. That script is one of the sixteen run by **assertion E1** of
sge's `e2e` workflow, so the class is earned by a named public check: run
`46928947673` of 2026-12-02, 51 assertions and none failed. `src/` and
`run.sh` here widen the same question to every case the chapter names and
**were not run**, so no output of theirs is shown.
**Requires:** for the quoted half, nothing - it is read out of sge's example
suite. For `run.sh`: the `sge` binary at **2.6.0 or later** (without the index
lines half of it reads as a bug), `pg_dump` of the server's major or newer, a
database whose connection you may put in `sge.cfg` and in which the user may
create a schema, a loginless role and a function. No cluster, no container
runtime.

**Chapter:** 2.08, *Dump, compare, reverse engineer*
**Supports:** the sections *What a snapshot records, and where the notice is
still wrong* and *The catalog is read deeper than the snapshot keeps* - that
the reader makes six passes over the catalog, that the writer then zeroes most
of what they fetched, and that the restriction notice is wrong on the two
things the fixtures do carry.

## What it shows

Three questions, and the third is the one nothing in the repository answers.

**One: what is read.** Six passes, each its own query, all in
`schema_guard/src/loader.rs`, `load_info_schema`:

| pass | from | status |
|---|---|---|
| columns, with the table and column comments | `information_schema.columns` joined to `pg_class` on `relkind IN ('r','v','m','p')`, then `obj_description` and `col_description` | shipped |
| the primary key, with its column order | `pg_constraint` where `contype = 'p'` | shipped |
| the indexes, with order, nulls, collation and method | `pg_index`, joined to `information_schema.tables`, primary-key indexes skipped | shipped |
| the foreign keys, with match, update and delete rules | `information_schema.table_constraints` and its two companions | shipped |
| the triggers, with event, orientation and function | `pg_trigger` where `NOT tgisinternal` | shipped |
| the privileges, with the grant option | `information_schema.table_privileges` | shipped |

and a seventh, the row-access registry, only where `labac.tables` exists.
`PgTable` carries all of it in memory at once.

**Two: what is kept.** Building each table, the writer in
`sge/src/dbm_log.rs`, `load_schema_of`, sets five fields to empty and leaves
two unset:

```rust
label_admin: String::new(),
sql: "".to_string(),
constraint: "".to_string(),
triggers: OrderedHashMap::new(),
grant: vec![],
// per column
encrypted: None,
partition_by: None,
```

**Shipped.** The triggers pass and the privileges pass have both already run
when those two lines execute. That is the gap the chapter exists to publish: a
trigger and a declared `GRANT` go into a database through YAML and do not come
back out, and no document in either repository says so.

**Three: and the evidence is in CI already.** One example directory, one
`test.sh`, one database, two committed expectations:

| in `test_result.sql` | line | in `test_result.yaml` |
|---|---|---|
| `CREATE TRIGGER tr_ts_tt_updated_at BEFORE UPDATE ON test_schema.test_table FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();` | 148 | nothing |
| `CREATE FUNCTION public.set_updated_at() RETURNS trigger` | 24 | nothing |
| `CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA public;` | 17 | nothing |
| `CREATE SEQUENCE test_schema.test_table_id_seq` and its `OWNED BY` | 111, 123 | nothing - `type: serial` carries it |
| `ADD CONSTRAINT test_table_uuid_key UNIQUE (uuid)` | 144 | `index: {name: test_table_uuid_key, unique: true}` on the column |
| `GRANT ALL ON SCHEMA public TO PUBLIC;` | 153 | nothing |

The declaration that produced both is `S1_0__schema.yaml` in the same
directory: it declares the trigger by name, event, `when` and `proc`, and it
sets `sql: tablespace pg_default` on the table and `sql: UNIQUE` on the `uuid`
column. The dump is 157 lines and the snapshot is 124. **Tested**: `test.sh`
runs `sge snapshot` into `test_result.out.yaml` and `diff -B`s it against
`test_result.yaml`, then `pg_dump -s` through
`grep -Ev "\-\-|SET|COMMENT ON|pg_catalog.set_config|^\\(un)?restrict "` into
`test_result.out.sql` and diffs that against `test_result.sql`;
`sge/e2e/run.sh` step E1 runs every `examples/*/test.sh` against a fresh
PostgreSQL 14 on push, on pull request and daily
(`sge/.github/workflows/e2e.yml`), and all sixteen passed in run
`46928947673` of 2026-12-02.

Read the fifth row twice. A table-level `UNIQUE` constraint comes back as a
*column's index*, under the name PostgreSQL chose for the constraint's backing
index. So the snapshot is not silent about it - it says something else about
it, and a deploy from that file would make an index where a constraint was.

**And the notice is wrong on two counts, which the fixtures settle.**
`sge/README.md`'s *Schema snapshot restriction notice* says "Only column name
and type, pk, will be created, but not null and fk constraint". Every committed
expectation with a nullable column carries `nullable`, and
`sge/tests/test_scen/case2/test.result.yaml` carries

```yaml
      - column:
          name: tr
          type: int4
          constraint:
            nullable: true
            foreignKey:
              references: test_schema.test_ref_table
```

**Tested**, by `sge/tests/integration-test.rs`, which diffs that file against a
real snapshot line by line. One of the two is wrong, the notice or the
fixtures, and the fixtures are the ones a CI run checks.

**What `src/` adds.** The committed fixtures prove the trigger, the function,
the sequence, the extension and the schema grant. They do not reach a `CHECK`,
a table-level unique constraint over two columns, a second index on one
column, a partial index, an expression index, a view, a materialised view, a
partitioned table or a table `GRANT`. `src/` declares or creates every one of
those in one schema, and what each should do is written on it in the file, with
the catalog pass or the writer line it comes from. Those are **shipped** and
**derived**, not run: nothing here has met a database, and `run.sh` is the
shortest path to settling them.

## How to run it

The quoted half needs only sge's example suite:

```sh
cd sge/examples/sql-and-yaml && ./test.sh <port>   # or sge/test-all.sh
```

`test.sh` takes a port of a PostgreSQL that is already up and `test.cfg`
points at localhost; `sge/e2e/run.sh` is the one that brings the server up
itself.

The wider half, which was not run for the book:

```sh
$EDITOR sge.cfg                 # the connection lines
sh run.sh
psql -c 'drop schema keeps cascade'
```

`run.sh` migrates `src/`, snapshots into `out/keeps.yaml`, writes a filtered
`pg_dump -s` into `out/keeps.sql` with the same filter the example suite uses,
and then asks three questions of the pair by `grep`. It ends with
`diff -u src/S1_1__keeps.yaml out/keeps.yaml`, which is **not** a pass-or-fail
comparison - the snapshot is sorted by name, carries the history table, spells
defaults as the database spells them and opens with a mark, so it can never
equal the hand-written declaration. The diff is there to be read.

## What to look for when it is run

- **No `triggers:` key and no `grant:` key anywhere in the snapshot.** Both
  were declared in `src/S1_1__keeps.yaml`, both were created, both were read,
  and `grep` finds neither. The same two greps over `out/keeps.sql` find
  `CREATE TRIGGER` and two `GRANT` lines.
- **`region` carries `everything_region_uq` and nothing else.** It is in three
  indexes - the declared `everything_region_ix`, the composite
  `everything_code_region_uq` and the unique single-column
  `everything_region_uq` - and the rule is unique first, then the fewest
  columns, then by name. The index the declaration beside it asked for is not
  in that declaration's own dump.
- **`code` carries `everything_code_region_uq`.** It is the only index `code`
  is in, and it is named on `code` alone, because `region` kept the stricter
  one. A composite index is written as its name on each of its columns, so a
  name that appears once is a composite with half of it missing.
- **`everything_state_open_ix` is on `state` with no sign of its `WHERE`.** A
  snapshot of this database and a snapshot of one whose index was made without
  the `WHERE` are the same text, so `sge diff` reads them as the same schema.
- **`everything_lower_code_ix` is absent entirely.** An expression's `indkey`
  entry is 0, which is no column, so the index pass matches no row for it.
- **`everything_touched_hash_ix` carries `using: hash`, and
  `everything_owner_desc_ix` carries `order: DESC` and `nulls: LAST`.** These
  are the two cases that do travel, and they are the control: if they are
  missing too, the `sge` being run is older than 2.6.0 and nothing else in
  this list means anything.
- **`keeps.open_items` and `keeps.item_counts` are in the snapshot as
  tables.** A view and a materialised view, as their columns, with their
  queries gone. `item_counts_region_ix` is not there: the index pass joins
  `information_schema.tables`, which holds no materialised view.
- **`keeps.by_month` and `keeps.by_month_2026` are two plain tables.** Nothing
  in the file says one is a partition of the other, and no column carries
  `partition_by`.
- **`keeps.ticket_no` is nowhere.** Nor is `set_touched_at()`, nor the
  `CHECK`. Three objects created by the run, in the dump, absent from the
  snapshot.
- **The comments did travel.** `keeps.by_month`'s table comment is its
  `description` and `everything.qty`'s column comment is the column's. The
  passes that read comments are not the ones whose results are thrown away,
  and that contrast is the whole shape of the finding.

## What it cannot show

- **Nothing in this directory was run here.** The two fixtures quoted are
  sge's, with their paths, line numbers and the `test.sh` that compares them.
  Everything `src/` and `run.sh` assert is **shipped** or **derived** from the
  loader and the writer, named line by line above and in the files.
- **Whether the lossy index rule is intended.** A column in two indexes keeps
  the stricter one and the snapshot does not hold the other, which the doc
  comment on `column_index` states as the design. Whether losing the second
  one was *meant*, as against accepted because a schema file has one `index`
  key per column, is said nowhere. The chapter lists it to verify.
- **Whether the notice or the fixtures will be corrected.** One of the two is
  wrong on not-null and foreign keys. This directory establishes which has a
  CI run behind it, and not what the author intends to do about it.
- **A snapshot read back as a declaration.** The diff at the end of `run.sh`
  is read, not applied. What happens when a file in which a view is a table
  and a constraint is an index is deployed into an empty database is chapter
  04's, and `ex/p2/04-absent-means-unchanged/` is where a schema file's
  leaving something out is argued.
- **What it costs.** The six passes are six queries inside one transaction
  (**shipped**, `snapshot_text` and `load` both open one). No timing, no output
  size and no lock profile against a catalog of a stated size appears in any
  source read for the chapter, and nothing here measures one.
- **Types a snapshot refuses.** `sge/man/en.h2m` section 11 warns that "some
  types, arrays among them, are not supported, so a snapshot can differ from
  the YAML it was deployed from" (**shipped**), while
  `schema_guard/src/loader.rs` reads an array's `udt_name` and writes it back
  with `[]`. Which types are meant is unsettled, the chapter lists it, and
  `src/` uses none of them on purpose.
- **A cluster.** That the snapshot compare was too shallow for a node-by-node
  check, and that `pg_dump` was chosen instead, is the same asymmetry read from
  the other end; it is chapter 14's, with the per-node mechanics.

## Source

`schema_guard/src/loader.rs`, read entire: `load_info_schema` for the order of
the passes; `load_info_cc` for the `relkind IN ('r','v','m','p')` join, the
`char(n)` and array type spellings, and the comment queries that follow it;
`load_info_pk` for `contype = 'p'`; `load_info_idx` for the `pg_index` query,
its `information_schema.tables` join, its `indoption` bit tests for `DESC` and
`NULLS`, its collation join and its `if is_primary { continue }`;
`load_info_fk`, `load_info_tg` and `load_info_grant` for the three passes whose
results the writer drops; `load_info_security` for the registry;
`PgTable`, `PgIndex`, `PgTrigger` and `PgGrant` for what is held in memory.
`schema_guard/src/schema.yaml` for the schema language - `uri: grant` as a flat
map per grantee, and `roles`, `functions`, `procedures`, `views` and
`sequences` as keys marked "reserved for future usage - not yet implemented".

`sge/src/dbm_log.rs`: `LoadResult::load_schema_of` for the five emptied fields
and the two unset ones, the sort by name under `skip`, and the `constraint`
block that writes `nullable`, `primaryKey` and `foreignKey`; `column_index` for
the one-index rule and its doc comment, with `unique`, a non-btree `using`,
`DESC`, a non-default `nulls` and a collation that is not the column's own;
`LoadResult::load` for the `source:` line.

`sge/examples/sql-and-yaml/`: `S1_0__schema.yaml` for the declared trigger, the
table `sql:` and the column `sql: UNIQUE`; `P1_0__sp.sql` for the function and
the extension; `test_result.yaml` and `test_result.sql` for the two
expectations compared above, with `test.sh` for the two diffs and the pg_dump
filter this directory's `run.sh` copies. `sge/examples/simple/` *not* as a
second case: it declares a trigger whose `proc` is empty and a foreign key
whose `references` is a comment, and its own `test_result.sql` holds no
`CREATE TRIGGER` at all, so nothing was created there to lose.
`sge/tests/test_scen/case2/`
`test.result.yaml` for the `foreignKey` and `nullable` the notice denies, with
`sge/tests/integration-test.rs` for the diff that checks it. `sge/e2e/run.sh`
step E1 and `sge/.github/workflows/e2e.yml` for the run that makes those
fixtures **tested** - `46928947673` of 2026-12-02, 51 assertions and none
failed; `sge/test-all.sh` for the same set by hand.

`sge/README.md`, *Schema snapshot restriction notice*, for the four lines and the
two that are wrong. `sge/man/en.h2m` section 11 for the published warning that a
limited amount of column information is converted and that some types are not
supported. `sge/release-notes/2.6.0.md` for the indexes and for the *Not judged
by `diff`* list - CHECK constraints, functions, triggers, a view's query, an
index's expression and WHERE - which is the same list from the verdict's side.
`sge/rollout.md`, *Built in sge (2.6.0, 2026-12-01, published 2026-12-02)*, for
the release this rests on. Chapter 2.08 for the argument;
`ex/p2/08-diff-verdict/` for what the verdict does with what is kept, and
`ex/p2/08-snapshot-and-mark/` for the first line of the same file.
