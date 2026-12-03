# 16-rebuild-and-halt - one change, rebuilt on one engine and halted on the other

**Class: Illustrative** - not run for the book, so no output is shown. The
authoring machine has no `sge-sqlite`, no `sge-mysql`, no MySQL server and no
PostgreSQL. Every behaviour described below is an assertion of a named test in
`schema_guard`, and none of those tests runs in that project's CI: the SQLite
ones need the `sqlite` feature, the MySQL ones need `mysql` and the live ones
are further ignored unless a server URL is given, while the CI matrix builds
the default and `slog` sets. `live-mysql/`'s three schemas are the three of one
of those tests, with one line added and the addition explained in each file.
**Requires:** for sections 1 to 4, the `sge-sqlite` binary at **2.4.0 or
later** and a writable directory; `sqlite3` as well if you want the row and the
index that the rebuild has to carry, which is the interesting half. For section
5, the `sge-mysql` binary and a MySQL 8.0 server of its own named by
`SG_MYSQL_URL`, since the run writes to it and `live-mysql/` drops and remakes
a database. For section 6, `schema_guard`'s test suite built with `--features
sqlite` or `--features mysql`. No cluster, no container runtime.

**Chapter:** 2.16, *One schema, several engines*
**Supports:** the section *One declaration is not one set of guarantees* - that
SQLite reaches what its `ALTER TABLE` cannot do by a documented table rebuild
in one transaction, that MySQL works in place and cannot roll a migration back,
that the dangerous change is opt-in on both, and that the declaration is
portable while the recovery procedure is not.

## What it shows

One two-step change written once, in PostgreSQL's schema language, applied to
both targets; then two narrowings of the same table, one of which only one
engine can see.

`change/S1__t.yaml` and `change/S2__t.yaml` make four edits between them, every
one on the compatible side of chapter 11's rule: `name` widened from
`varchar(20)` to `varchar(80)` and made `NOT NULL`, `active`'s default changed
from `true` to `false`, and `note text` added nullable with no default.

### What each engine does with the same four edits

**Shipped**, the module headers of `schema_guard/src/sqlite.rs` and
`src/mysql.rs`:

| | SQLite | MySQL |
|---|---|---|
| how `ALTER TABLE` is used | adds a column, and little more | in place: `ADD COLUMN`, `MODIFY COLUMN`, `ADD PRIMARY KEY`, indexes, foreign keys |
| a type, nullability, default or key changed | the table rebuilt | `MODIFY COLUMN` |
| a column added that is nullable with a default or none | `ADD COLUMN` | `ADD COLUMN` |
| a column added that is a key, unique, or `NOT NULL` with no default | the table rebuilt | `ADD COLUMN` |
| the four edits of `change/S2__t.yaml` | a rebuild of `t`, plus one `ADD COLUMN` | **one** statement |
| DDL in a transaction | yes, the rebuild is atomic | no: each statement commits by itself |
| a narrower or incompatible type | needs `with_size_cut` | needs `with_size_cut` |
| a changed index or key | - | needs `with_index_drop` |

**The expensive engine is the one where less changed.** After the
`postgres-sqlite` mapping, `varchar(20)` and `varchar(80)` are both plain
`text`, so SQLite sees no type change at all on `name` - and still rebuilds the
whole table, because the nullability changed and `active`'s default changed,
and its `ALTER TABLE` can do neither. MySQL sees all four, including a real
`varchar(20)` to `varchar(80)`, and does them in one statement in place. The
target that loses more information from the declaration does more work with it.

### The rebuild, and what survives it

SQLite's rebuild follows the sequence its own `ALTER TABLE` documentation
gives, which the module header cites: the table made again under a new name
with the columns it should have, the rows copied, the old one dropped, the new
one renamed, its indexes and triggers made again - in one transaction, with
foreign keys off around it and checked before the commit. **Shipped**,
`schema_guard/src/sqlite.rs`.

`what_alter_cannot_do_is_a_rebuild_that_keeps_rows_indexes_triggers_and_columns`
asserts the whole of it on an in-memory database, and the list is why section 1
of `run.sh` inserts a row and makes an index the schema never mentions.
**Tested**, behind the `sqlite` feature:

| what it asserts | why it is the interesting one |
|---|---|
| exactly one rebuild, naming the column and `NOT NULL` | the plan says what forced it |
| the row still there after it | a rebuild is a copy, and a copy can lose rows |
| a column the schema does not name still there, with its value | nothing is dropped, which is the deploy's rule on every engine |
| an index on that column made again | an index the schema never declared survives |
| a trigger made again, and firing after the rebuild | the same |
| the foreign key still pointing at its table | the reference survives the drop and rename |
| `PRAGMA foreign_keys` back to the value it had, which was on | off only around it |

And the failure case has its own test.
`a_rebuild_over_a_row_with_no_parent_is_refused` leaves a row whose parent is
missing, and asserts both that the error says `1 row(s) break a foreign key`
and that the column is still nullable afterwards - **rolled back, nothing
changed.** **Tested**, same feature. That assertion is the chapter's sentence
that the expensive operation is atomic, in the one shape where atomicity is
worth having.

### The halt, and the count

MySQL's DDL is not transactional: each statement commits by itself. The design
around that is stated in the module header and is two things, both **shipped**:
everything is planned and every refusal found before the first statement runs,
and a statement that then fails stops the run and the error says how many ran
before it.

`a_change_is_made_in_place_and_a_refusal_runs_nothing`, whose three schemas
`live-mysql/` holds, asserts both ends on a live server. **Tested**, needs
`--features mysql` and is ignored unless `SG_MYSQL_URL` is set:

- **The four edits are one statement.** `assert_eq!(p.statements.len(), 1)`,
  then the catalog read back: `name` is `varchar(80)`, not nullable; `active`'s
  default is `0`; `note` is there.
- **A third run does nothing.** The same schema applied again plans no
  statement.
- **The narrowing is refused with nothing run.** `varchar(80)` to `varchar(10)`
  fails with a message containing `set with_size_cut`, and the catalog is read
  again to assert the column is still `varchar(80)`.

The refusal's own wording is **shipped**, `schema_guard/src/mysql.rs`: `mysql:
table <t>: column <c> type <from> to <to> is narrower or incompatible: set
with_size_cut`. SQLite's is the same sentence with its own prefix,
`schema_guard/src/sqlite.rs`. Both are format strings read from the source, not
transcripts.

### The two narrowings, and the one the boundary hides

This is the half the chapter's table does not reach, and it is why there are
two narrow directories rather than one.

| the edit | MySQL's type before and after | SQLite's, after the mapping | the answer |
|---|---|---|---|
| `name` `varchar(80)` to `varchar(10)` | `varchar(80)` to `varchar(10)` | `text` to `text` | **MySQL refuses. SQLite sees no change and runs nothing.** |
| `total` `numeric(12,2)` to `numeric(6,2)` | `decimal(12,2)` to `decimal(6,2)` | `numeric(12,2)` to `numeric(6,2)` | refused on both |

**Derived**, from three sourced facts. The `postgres-sqlite` mapping writes
every sized character type as plain `text`, with no capture group, so both
lengths arrive identical (**shipped**, `postgres-sqlite.yaml`); it writes
`numeric(p,s)` as `numeric($1,$2)`, so both numbers arrive (**shipped**, same
file); and `analyze_type_change` calls a smaller size on the same base type a
`SizeReduction`, which needs `with_size_cut` on either engine (**shipped**,
`schema_guard/src/table.rs`). No test asserts the pair, which is why this is
derived rather than tested, and section 3 of `run.sh` is how to settle it.

The reading is not that SQLite is unsafe. SQLite never held the length, so
there is nothing to cut: a value of eighty characters stays in the column after
the declaration says ten, which is SQLite's documented behaviour and is the
note the mapping already prints when the column crosses. The reading is
narrower and more useful: **`with_size_cut` is a guard on the target's type,
not on the declaration's**, so which of a reader's narrowings are caught
depends on what the target's type kept. A schema reviewed on PostgreSQL and
MySQL, where the length is real, gets a refusal; the same schema on SQLite does
not, and the application is the thing that finds out.

### What no binary reaches

`with_size_cut` is a field of `MigrationOptions`, and both binaries deploy with
`MigrationOptions::default()` - `sge/src/xdb.rs`, in each `Target::deploy`. The
shared command line has `--plan`, `--snapshot`, `--target`, `--client`,
`--verbose` and, on `sge-sqlite`, `--attach`, and no flag for any migration
option. **Shipped**, `sge/src/xdb_cli.rs`. sge's own `sg_migration =
with_size_cut` config line is read by `sge` on PostgreSQL (`sge/src/lib.rs`),
and the config file is on the list of sge's options not yet built on the two
binaries (`sge/TODO.md`).

So the chapter's sentence that the dangerous change is opt-in on every engine
is true of the library and of `sge` on PostgreSQL, and on `sge-sqlite` and
`sge-mysql` today the option is **off with no way to turn it on**: a narrowing
is refused and that is the end of it. Section 6 of `run.sh` is the accepting
half, as a library test. `a_narrower_type_needs_with_size_cut` asserts the
refusal, then the same change with the option on, then that the rebuilt table
has the new type, its unique index made again and both its rows. **Tested**,
behind the `sqlite` feature.

### The run that halts

`live-mysql/` holds three files in sge's order, and one run of the directory is
the halt itself: `S1__t.yaml` and `S2__t.yaml` apply, `S3__t.yaml` is refused,
the run stops, and the failure is kept in `sge_history` with its `ok` false
while no later file is attempted. That is sge's own behaviour and
`a_directory_runs_on_sqlite_once_and_a_failure_is_kept_and_stops` in
`sge/src/xdb_test.rs` asserts it on SQLite: the failing file in the history as
failed, the file after it absent. **Tested**, behind sge's `sqlite` feature.
The three files are the live MySQL test's; the halting behaviour around them is
asserted on SQLite, and nothing asserts the pair.

## How to run it

```sh
cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
SGE_SQLITE=../sge/target/release/sge-sqlite sh run.sh
SG_MYSQL_URL=mysql://user:pw@host:3306/rh sh run.sh      # section 5 as well
rm -f rh.db
```

`run.sh` prints each command before running it and its exit code after.
Sections 1 to 4 write `./rh.db` and leave it; section 5 writes to the server
the URL names and `live-mysql/` drops and remakes `sg_change` there.

The assertions, which need no server for the SQLite half:

```sh
cd schema_guard && cargo test --features sqlite a_narrower_type_needs_with_size_cut
cd schema_guard && cargo test --features sqlite \
    what_alter_cannot_do_is_a_rebuild_that_keeps_rows_indexes_triggers_and_columns
cd schema_guard && cargo test --features sqlite a_rebuild_over_a_row_with_no_parent_is_refused
cd sge && cargo test --features sqlite a_directory_runs_on_sqlite_once
cd schema_guard && SG_MYSQL_URL=mysql://user:pw@host/db cargo test --features mysql \
    --test mysql_samples a_change_is_made_in_place -- --ignored
```

## What to look for when it is run

- **Section 2 on SQLite: one rebuild, naming `name: NOT NULL` or `active`, and
  one `ADD COLUMN` for `note`.** `--verbose` prints the statements. Two
  rebuilds would mean the planner is not collecting a table's changes.
- **The row and the index after the rebuild.** `SELECT extra FROM t` should
  still answer `kept`, and `t_extra` should still be in `PRAGMA index_list(t)`.
  The column `extra` is in no schema file at all.
- **Section 3 on SQLite: exit 0 and no statement.** Not a refusal and not a
  rebuild - *nothing*. That is the finding, and if it is instead a rebuild, the
  mapping has started keeping a character length and this README is wrong.
- **Section 4 on SQLite: exit 1, and `narrower or incompatible: set
  with_size_cut`.** Then check the catalog: `total` should still be
  `numeric(12,2)`.
- **Section 5 on MySQL: one statement for the four edits.** `--verbose` prints
  it; it should be a single `ALTER TABLE` with several clauses, not four.
- **Section 5 on MySQL, `narrow-string`: exit 1 where SQLite exited 0.** The
  same file, the same declaration, opposite answers. This is the pair the
  directory exists for.
- **`live-mysql`: two files applied, the third refused, and the run stopped.**
  Then `SELECT source, ok FROM sge_history` - `S3__t.yaml` should be there with
  `ok` false, and nothing after it.
- **What the error says about how many ran.** The chapter's claim is that a
  failed MySQL run reports the count. On a refusal nothing ran, so the count is
  zero and the sentence is not exercised; the case that exercises it is a
  *statement* that fails, which needs a schema the plan accepts and the server
  does not.

## What it cannot show

- **Nothing in this directory was run.** No timing, no statement text, no
  transcript. Every behaviour above is a named test's assertion or a module
  header's sentence.
- **The recovery procedure, which the chapter says does not travel.** A failed
  MySQL run leaves part of a change in place and a count of what ran, and
  nothing published compares the three engines' outcomes or tells an operator
  what to do about the MySQL one. No file here supplies that, and inventing a
  procedure would be the worst thing this directory could do.
- **A statement that fails after others have run.** That is the case where
  MySQL's non-transactional DDL actually costs something, and producing it
  needs a plan the server rejects - a duplicate key on existing rows, say.
  Every refusal here is found before the first statement, which is the half
  that is designed.
- **No measurement of the rebuild.** The rebuild copies every row; how long
  that takes, and on what size of table, is unmeasured, and the chapter says
  plainly that nothing published measures a cross-engine deploy. Nothing here
  should be read as a claim that a rebuild is cheap or dear.
- **PostgreSQL's own answer to the same four edits.** The pair here is SQLite
  against MySQL. The PostgreSQL column is chapter 2.04's and
  `ex/p2/04-not-null/` has it.
- **`with_index_drop`.** MySQL's module header names it for a changed index or
  key, and no file here changes an index. SQLite's rebuild makes indexes again
  rather than needing an option, which is a third asymmetry this directory does
  not exercise.
- **Whether `live-mysql/`'s files work through `sge-mysql` at all.** Each
  carries a `source: mysql.8.0` line this directory added so that
  `xdb::for_target` treats them as a same-vendor apply. The reasoning is
  sourced - a schema with no `source` is PostgreSQL's, and `int auto_increment`
  has no rule in `postgres-mysql.yaml` - but the three files as they stand here
  have been run by nobody.

## Source

`schema_guard/src/sqlite.rs`, module header: SQLite's `ALTER TABLE` and the
exact list of what it cannot do, the rebuild sequence with its citation of
SQLite's own `ALTER TABLE` documentation, the one transaction with foreign keys
off around it and checked before the commit, `with_size_cut`, and what SQLite
has not - owners, grants, comments, partitions, a trigger of a function. Its
test module, behind `#[cfg(all(test, feature = "sqlite"))]`, for
`what_alter_cannot_do_is_a_rebuild_that_keeps_rows_indexes_triggers_and_columns`,
`a_rebuild_over_a_row_with_no_parent_is_refused`,
`a_rebuild_in_an_attached_database_makes_its_objects_there`,
`a_narrower_type_needs_with_size_cut`, `a_plan_runs_nothing` and
`a_rebuild_keeps_what_the_schema_does_not_say`, and for the refusal's wording.

`schema_guard/src/mysql.rs`, module header: the in-place `ALTER TABLE` and what
it covers, the statement that DDL is not transactional with the design around
it, `with_size_cut` and `with_index_drop`, and what MySQL has not. Its
`with_size_cut` branch for the refusal's wording and for `skipped` under
`without_failfast`.

`schema_guard/src/table.rs` `analyze_type_change` and `TypeChange` for what
counts as a size reduction, an extension, compatible or incompatible, with the
base-type normalisation that makes `bigserial` and `int8` the same type.
`schema_guard/src/mappings/postgres-sqlite.yaml` for a sized character type
arriving as plain `text` and a `numeric(p,s)` keeping both numbers, which is
the whole of the two-narrowings finding.

`schema_guard/tests/mysql_samples.rs` for
`a_change_is_made_in_place_and_a_refusal_runs_nothing`, whose three schemas
`live-mysql/` holds, and for its `#[ignore]` with the URL it wants;
`schema_guard/Cargo.toml`'s `[features]` and `[[test]]` blocks and
`.github/workflows/ci.yml` for none of these tests being in the unattended run.

`sge/src/xdb.rs` for both `Target::deploy` implementations passing
`MigrationOptions::default()`, and for `run` stopping at a failing file and
keeping its failure in the history; `sge/src/xdb_cli.rs` for the flags, and for
there being none for a migration option; `sge/src/xdb_test.rs` for
`a_directory_runs_on_sqlite_once_and_a_failure_is_kept_and_stops`;
`sge/src/lib.rs` for `sg_migration`'s `with_size_cut` on PostgreSQL;
`sge/TODO.md` for sge's config file being among what is not built on the two
binaries.

Chapter 2.16 for the argument, chapter 2.11 for the compatibility of the four
edits, and chapter 2.04 for PostgreSQL's own answer to them. `ex/p2/16-types/`
for the cells that decide what each target's type is, `ex/p2/16-refusals/` for
the refusals found before a deploy rather than during one, and
`ex/p2/16-source-field/` for the `source` line `live-mysql/` depends on.
