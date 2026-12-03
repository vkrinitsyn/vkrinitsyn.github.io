# 04-absent-means-unchanged - one line, identical in two dumps

**Class: Verified** - the schema pair and the two primary-key lines are lifted
from `sge/examples/schemas/`, which `.github/workflows/e2e.yml` runs on a fresh
PostgreSQL 14 through `e2e/run.sh` (assertion E1, the loop over
`examples/*/test.sh`): run `46928947673` of 2026-12-02, 51 assertions and none
failed. `expected-pk.txt` holds the repository's own committed expectation,
which that run diffs the real `pg_dump` output against - not a transcript
produced here. `pk.sh` is written for the book, is in neither repository, and
was **not run**: it shows no output.
**Requires:** for `pk.sh`, any host with `psql`, `pg_dump` and the `sge` binary,
and the four connection lines of `sge.cfg` filled in. No cluster, no container
runtime. Nothing in this directory needs either.

**Chapter:** 2.04, *What the generator will not do*
**Supports:** the chapter's claim that the whole verification of the
absent-means-unchanged class is one line present in two dumps, and the account
of the primary-key defect that the `!desired_pk.is_empty() &&` clause closed.

## What it shows

The repository's worked pair, migrated in order. `S1_0__schema.yaml` declares
`test_table` and `test_ref_table`, each with an `id serial` primary key.
`S2_0__schema.yaml` declares `test_ref_table` with exactly one column - `extra
varchar(250)` - and nothing else: not its primary key, not its existing columns.
Its own comment states the licence in the file itself, "You can copy the columns
from the previous version or just type the new columns here" (**shipped**).

An incremental file like that is what the defect fed on. The engine computes
`desired_pk` from the declaration and `existing_pk` from the catalogue
(`schema_guard/src/table.rs`, **shipped**). A file that restates no key computes
`desired_pk` as the empty list, which is unequal to any real key, so the
pre-October-2026 comparison `if desired_pk != existing_pk` read the table as a
primary-key *removal* - from a file that had said nothing about the key.

So the evidence is an equality, and it is narrow on purpose:

| line, in test_schema | after S1_0 | after S2_0 |
|---|---|---|
| `ADD CONSTRAINT test_ref_table_pkey PRIMARY KEY (id);` | present | present |
| `ADD CONSTRAINT test_table_pkey PRIMARY KEY (id);` | present | present |

`expected-pk.txt` is those lines as the two golden dumps carry them,
`test1_result.sql` lines 133-139 and `test2_result.sql` lines 134-140, identical
(**tested**). The `extra` column does arrive - `test2_result.sql` has it in
`CREATE TABLE test_schema.test_ref_table` and `test1_result.sql` does not - so
the second file was applied and was not a no-op (**tested**).

Three things that equality is chosen over, and `pk.sh` asserts the shape rather
than the direction for each:

- **"the table still has a primary key"** passes on a key dropped and recreated
  under `with_index_drop`, which is a different outcome from a key never touched.
  `pk.sh` diffs the two dumps instead.
- **"the migration succeeded"** passes on the pre-fix code with the defaults in
  force, because the primary-key path sits behind `with_index_drop` and that
  option defaults off: the pre-fix engine could not drop anything, it raised
  `SG-E047` (**shipped**). A success check would have found nothing either way.
- **"the whole dump is unchanged"** is what the product's own example already
  asserts, and it catches this class by accident. A failure there says the dump
  differs; it does not say the primary key moved.

What the fix cost is one clause. Commit `63721f9` of 2026-10-09 adds fifteen
lines and removes one in the table module: fourteen of comment, headed ABSENT
MEANS UNCHANGED, and `!desired_pk.is_empty() &&` in front of the existing
comparison. **No test came with it** (**shipped**, read from the commit and from
the test tree), which is why this directory exists at all.

## How to run it

Nothing here has to be run to read the evidence: `expected-pk.txt` is the
repository's own file. To exercise it live:

```sh
# the product's own run, which is what CI runs - from the sge repository root
./test.sh schemas          # a PostgreSQL 14 container, migrate, snapshot, pg_dump, diff

# the named regression check, from this directory
$EDITOR sge.cfg            # the four connection lines
sh pk.sh                   # add -h HOST -p PORT -U USER for pg_dump's own connection
```

`pk.sh` prints every command before running it and writes only `after1.out` and
`after2.out` beside itself. It stops on the first failure, so an empty `diff` and
the final `ok:` line are the pass.

## What to look for

- **`diff after1.out after2.out` empty.** Not "a key is there" - the same key,
  the same constraint name, the same column.
- **`extra` in the second dump and not the first.** Without it the second file
  did nothing and the equality means nothing, which is the failure mode a
  single-dump version of this check could not tell from success.
- **The run says nothing about the primary key.** No `SG-E047`, no skipped
  block, no `ALTER TABLE ... DROP CONSTRAINT` in the generated SQL. The correct
  behaviour here is silence, which is why it took a build failure elsewhere to
  find the defect.

## What it cannot show

- **It is one table and one shape of omission.** A declaration that names a
  *different* key is a change and is meant to be refused; this directory never
  exercises that direction. The option that guards it, `with_index_drop`, stays
  off throughout.
- **It cannot measure the defect's blast radius.** The published account says
  that without the clause every such file would have dropped a key on every
  table on every node; that is an assertion, not a figure, and nothing here
  bears on it. With the defaults in force the pre-fix code refused rather than
  dropped.
- **Columns are not shown to be incremental, only assumed.** The engine contains
  no `DROP COLUMN` on the PostgreSQL path at all - the only occurrence of the
  phrase is the comment quoted above (**shipped**) - so there is nothing to
  provoke and no statement to catch.
- **The example's own harness is not this check.** Running `./test.sh schemas`
  passes or fails on the whole dump. Adding `pk.sh` to the repository is the open
  item; nothing here does that.

## Source

`sge/examples/schemas/` - the pair, the harness `test.sh`, and the golden files
`test1_result.sql` and `test2_result.sql`; `README.md` there states the pair's
purpose ("we add a new column without providing full columns list from the
previous schema version"). `sge/.github/workflows/e2e.yml` and `sge/e2e/run.sh`
for assertion E1, committed in `3e24aa9` of 2026-12-02 and green in run
`46928947673`, which is what makes this **Verified** rather than Illustrative.
`schema_guard/src/table.rs` for `desired_pk`, `existing_pk`, the ABSENT MEANS
UNCHANGED comment and the `!desired_pk.is_empty() &&` clause, and for the
`with_index_drop` guard and `SG-E047` on the primary-key path;
`schema_guard/locales/table.yml`, key `table.pk_changed`, for that code's
message. Commit `63721f9` of 2026-10-09 for the fix and for the absence of a
test with it. Chapter 2.04 for the argument; chapter 2.03 and
`ex/p2/03-absence/` for the same pair read as a question about versioning rather
than about dropping.
