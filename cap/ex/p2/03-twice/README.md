# 03-twice - the same file three times, and the type that says what changed

**Class: Verified** - the first two applies are
`postgres_made_changed_in_place_then_nothing_to_do` in
`schema_guard/tests/e2e_evolve.rs`, which makes a throwaway PostgreSQL cluster
of its own and asserts that a second `migrate1` of the same declaration returns
0; the no-changes case of the eleven-field type is
`each_table_comes_with_its_changes` in `schema_guard/tests/plan.rs`, on a
cluster of the same kind. Both run in that repository's CI - `cargo test` in
`ci.yml` on every push, and again under `e2e.yml` with every feature and a
daily schedule. `twice_cases.rs` is a verbatim copy of them, with its two
elisions marked. Nothing was re-run here, so no transcript of either is shown,
and the third apply is **Illustrative**: no test anywhere asserts it, and
`run.sh` was **not run**.
**Requires:** nothing to read `twice_cases.rs` and the table below. To re-run
the tests: a Rust toolchain, a checkout of `schema_guard`, and the PostgreSQL
server binaries - without them each test prints that it skipped and passes. To
run `run.sh`: the `sge` binary, `psql` and a PostgreSQL to connect to. The
authoring machine has none of these.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §Eleven changes a run can make, and the one the type cannot
express - that the vocabulary of a declarative apply is a type rather than a
documentation list, that it has no field for a drop, and that a table which
changes nothing hands back no changes rather than an empty set. Also §One file,
one call, one transaction, and no history row, for `migrate1` and the count it
returns.

## What it shows

One declaration, three applies, and the question each one answers differently.

| pass | the database before | what the generator emits | `migrate1` returns |
|---|---|---|---|
| 1 | empty | `CREATE TABLE`, the index, the primary key | more than 0 |
| 2 | what pass 1 made | nothing | 0 |
| 3 | the same again | nothing | 0 |

**Pass 1 is not the interesting one.** Every migration tool creates a table.

**Pass 2 is the whole model.** The same file, unchanged, against the database it
just built, and the generator decides there is nothing to do. It decides that
from the catalog and the file and from nothing else - no version was recorded
for it to compare, no checksum was kept, nothing says pass 1 happened. The
decision is made again from scratch and comes out the same, which is why the
same file applies to an empty database, to one three versions old, or twice in a
row.

**Pass 3 is there because the model promises it, and nothing checks it.** If
idempotence held only for the first repeat it would not be idempotence. The
assertion exists for the second apply on PostgreSQL, SQLite and MySQL; for a
third, nowhere.

### The eleven fields, and the field that is absent

What a dry run hands a caller, per table touched, is a `Changes` value - a type
with eleven fields, **shipped**, `schema_guard/src/changes.rs`:

| field | what it records |
|---|---|
| `create` | the table is created, so every column is its own |
| `columns` | columns created with the table, or added to it |
| `altered` | columns whose type or `NOT NULL` changes |
| `indexes` | indexes created, or dropped and created again |
| `grants` | grantees granted to or revoked from |
| `triggers` | triggers created, or dropped and created again |
| `foreign_keys` | foreign keys added, by their column |
| `primary_key` | the primary key changes |
| `owner` | the owner changes |
| `comment` | the table's comment is set |
| `rows` | how many of its `data` rows went in |

Count them in `schema_guard/src/changes.rs`, where the struct is one screen
with a comment per field. There are eleven, there is no twelfth, and in
particular there is no field for a drop. The refusal is not a rule somebody
keeps; it is the shape of the value a caller is handed, so a caller cannot
report a drop even by mistake. What the generator will not do under any option
is chapter 05's, and the plan digest built from these fields rather than from
the SQL is chapter 11's.

### No changes, not empty changes

The type draws a distinction the chapter leans on, and `plan.rs` pins it. Three
tables go past one callback: `public.n`, which does not exist; `public.t`, which
exists and differs; and `public.same`, which exists and matches. What the
callback is handed for the third is this:

```rust
    assert_eq!(seen[2], (Some("public.same".into()), None, 5));
```

`None`, not `Some(Changes::default())`. A table that changes nothing is not
reported as changing eleven nothings. `Changes::some()` is the function that
makes that choice - it returns the value, or `None` when `is_empty()` - and its
own unit test asserts both halves (`changes_are_some_only_when_there_are_any`,
in `changes.rs`, which needs no database at all).

The 5 beside it is the number of SQL parts the dry run was handed even for the
unchanged table. The statements are prepared and the callback sees them; what
is empty is the changes, not the call.

## How to run it

The two assertions, in a checkout of `schema_guard`:

```sh
sudo apt-get install -y postgresql    # the server binaries; the test makes its own cluster
cargo test --test e2e_evolve postgres_made_changed_in_place_then_nothing_to_do
cargo test --test plan each_table_comes_with_its_changes
```

Without PostgreSQL installed each prints that it skipped and passes, so a green
run is not by itself evidence that it ran.

The three passes with the tool, against a database of your own:

```sh
# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

`run.sh` prints every command before running it, and reads `history.sql` back
after each pass. `plan` is `migrate`'s dry run and changes nothing; it connects
before it reads a file, so it does not run without a server.

## What to look for

- **Pass 2's `plan` prints no statement for `public.e2e_items`.** Not a
  statement that would be harmless - none.
- **Pass 2 and pass 3 write no history row.** `times` stays at 1 for the `S`
  row of pass 1, because the row is written only when something changed. Its
  absence after a pass is no evidence either way, which is the trap
  `ex/p2/03-s-every-pass/` is about.
- **The index is in `indexes` on pass 1 and absent afterwards.** An index the
  database has and the file names is not dropped and created again just because
  the file still names it.
- **`would_run` runs before the third `migrate1` in the test, not after.** The
  dry run is captured so that a failure can say *what* it was about to run. A
  test that only asserted `0` would tell you it failed and nothing more.

## What it cannot show

- **Nothing here was run.** Both assertions run in schema_guard's CI; this
  example cites them, and the authoring machine has no PostgreSQL and no Rust
  toolchain for the repository.
- **The third apply is asserted nowhere, on any engine.** The second is -
  `postgres_made_changed_in_place_then_nothing_to_do` on PostgreSQL, the one
  test each of `schema_guard/tests/sqlite_samples.rs` and `mysql_samples.rs`
  whose name ends `applied_again_with_nothing_to_do`, and the per-engine
  halves of `e2e_evolve.rs` beside them. The third is this example's own
  addition, it is **Illustrative**, and `run.sh` is the whole of it.
- **`migrate1` returning 0 is a count of tables, not of statements.** The test
  asserts no table changed. That no statement at all was issued is what the
  captured dry run would show, and the test prints it only on failure.
- **The eleven fields are the library's, not the tool's output format.** What
  `sge plan` prints is built from them (chapter 11), and this example does not
  show that rendering.
- **No timing.** Neither test measures how long an apply takes, and no
  published figure times one, so none is printed.

## Source

The eleven fields, their order and their meanings are
`schema_guard/src/changes.rs`, the `Changes` struct with its field comments -
**shipped**. That there is no field for a drop is that file read whole. That
no changes is `None` rather than a default value is `Changes::some()` in the
same file, with its unit test `changes_are_some_only_when_there_are_any` -
**tested**, and needing no database.

That a table which matches hands back `None` through a real dry run is
`each_table_comes_with_its_changes` in `schema_guard/tests/plan.rs`, on a
throwaway cluster the harness builds with `initdb`
(`schema_guard/tests/common/mod.rs`) - **tested**, run by `cargo test` in
`schema_guard/.github/workflows/ci.yml` and again in `e2e.yml`.

That a second apply of the same declaration to PostgreSQL changes no table is
`postgres_made_changed_in_place_then_nothing_to_do` in
`schema_guard/tests/e2e_evolve.rs` - **tested**, in both workflows, with
`V2` the declaration and `migrate1` the call. The SQLite and MySQL sample
suites carry the same assertion over every sample schema in `tests/*.yaml`;
they need the `sqlite` and `mysql` features, so `ci.yml`'s two-cell matrix does
not reach them and `e2e.yml` does.

The same property is asserted through the tool's own binaries as well, which is
pass 2 of the table above at one remove: cases S1 and M1 of `sge/e2e/run.sh`
run `sge-sqlite` against a file database and `sge-mysql` against `mysql:8.4`,
each twice over one directory of a schema file and a script, and check that the
second run leaves the script's single row as it was and that `--plan` after it
names no file - **tested**, run `46928947673` of 2026-12-02, 51 assertions and
none failed. Neither case reaches pass 3, and neither asserts anything about
the schema half's rollback when nothing changed, which is
`ex/p2/03-s-every-pass/`'s.

`migrate1` - connect, one transaction, default options, commit, return the
number of tables changed - is `schema_guard/src/lib.rs`, documented as one line
of the API table in `schema_guard/agent.md` - **shipped**. That the eleven
fields are what the tool's plan digest is built from, rather than the SQL, is
`sge/src/lib.rs` passing `dbm_digest::changes` as the dry-run callback -
**shipped**, and chapter 11's subject.
