# 04-not-null - the one destructive statement nothing stands in front of

**Class: Verified** - the behaviour is asserted by a test that runs in the
product's CI: `schema_guard/tests/plan.rs`, test
`each_table_comes_with_its_changes`, run by `cargo test` in
`schema_guard/.github/workflows/ci.yml` (both feature sets) and again in
`e2e.yml`. `baseline.sql` is that test's own two statements, verbatim. The
declarations beside it and `run.sh` are written for the book and were **not
run**: they show no output.
**Requires:** nothing to read the cited assertion. For `run.sh`, `psql` and the
`sge` binary, a database you may create two tables in, and the four connection
lines of `sge.cfg`. No cluster, no container runtime, and **no options** - the
defaults are in force throughout, which is the whole point.

**Chapter:** 2.04, *What the generator will not do*
**Supports:** the section *The `NOT NULL` that goes with no guard at all* - the
asymmetry the never-drop rule does not cover, reachable by accident, together
with the claim that no `SET NOT NULL` is generated anywhere, so a declaration
cannot tighten an existing column either.

## What it shows

Two files, one column, and a difference that only goes one way.

**The first file restates `name` and says nothing about its nullability.** The
column is `varchar(10) NOT NULL` in the database; the file declares
`varchar(10)` with no `constraint:` block at all. The type is identical, so
there is no type change - this example has nothing to do with `with_size_cut`.
What the file does have is a parse default: `nullable` is read as
`as_bool(constraint, "nullable", true)` (**shipped**,
`schema_guard/src/column.rs`), so an omitted constraint is not "unchanged", it
is `nullable`. The comparison then reads

```rust
// Check nullability: DB has NOT NULL but schema is nullable -> drop constraint
// Skip for primary key columns - they are always NOT NULL by definition
if !existing_nullable && desired_nullable && !dc.is_pk() {
```

and appends `ALTER TABLE public.t ALTER COLUMN name DROP NOT NULL`
(**shipped**, `schema_guard/src/table.rs`). No `MigrationOptions` field is
consulted, no error code covers it, and `without_failfast` never comes into it,
because nothing about this is treated as a refusable change.

**The second file asks for the constraint back and generates nothing.** The
condition above is one-directional. After the first run `existing_nullable` is
true, so it is false, and there is no other branch: searching the whole engine
for `SET NOT NULL` finds no occurrence on any path (**shipped**). So:

| the declaration says | the database has | what is generated |
|---|---|---|
| nothing about `name` | `NOT NULL` | nothing - absence is unchanged |
| `name`, no `nullable` | `NOT NULL` | `ALTER ... DROP NOT NULL`, unguarded |
| `name`, `nullable: false` | `NULL` | nothing - no `SET NOT NULL` exists |
| `name`, no `nullable`, `name` is the key | `NOT NULL` | nothing - the pk exclusion |

Row 1 and row 2 are the chapter's point side by side, and the distance between
them is one line of YAML that a reader deletes without thinking. Row 3 is why
the mistake is not cheap to undo through the tool: the statement that puts the
constraint back has to be a versioned script, which is the two-edit shape of
`ex/p2/04-contract-two-edits/` arriving from an unexpected direction.

**Why this is Verified and not Illustrative.** The CI test creates exactly
`public.t (id int primary key, name varchar(10) not null)`, declares `name` as
`varchar(20)` with no `nullable`, and asserts the changes record for that table
is `columns: ["email"], altered: ["name"], primary_key: true, owner: true`. Its
doc comment names the three column outcomes in order - "a column added, one
widened and its NOT NULL dropped" - so the dropped constraint is **tested**
rather than incidental. Two things the test does that this directory does not:
it widens the column in the same declaration, so `altered` covers the widening
and the drop together rather than the drop alone; and it sets
`with_index_drop: true`, because the same declaration also moves the primary
key. The pair here isolates nullability and leaves every option off.

The cluster's own documentation lists the behaviour among what the defaults do -
"a NOT NULL the YAML does not have is dropped" (**shipped**,
`yt-cluster/sge_worker.md` §2) - so it is published as well as tested, and this
is the one place where the author's prose and the shipped code disagree outright:
the prose says never remove what the file does not mention, and here a
`NOT NULL` is removed precisely because the file does not mention it.

## How to run it

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop table public.t, public.same'
```

`run.sh` does a dry run before each real one, because the dry run is the cheapest
place to meet this statement and it is the only warning there is. Nothing in the
script sets an option.

To see the cited assertion instead, from the schema_guard repository root:

```sh
cargo test --test plan each_table_comes_with_its_changes -- --nocapture
```

That needs the PostgreSQL server binaries: the test makes a throwaway cluster of
its own with `initdb` on a unix socket. Without them it returns early, says so,
and passes - which is worth knowing before reading a green run as evidence.

## What to look for

- **`is_nullable` going `NO` to `YES` across the first migration**, with no
  message about it beyond the generated SQL. The absence of a warning is the
  finding, not a gap in the script.
- **The `ALTER` in the dry run's output.** It is the whole notice an operator
  gets, and `ex/p2/04-refusals/` is where the statements that *do* announce
  themselves are collected, for contrast.
- **`update public.t set name = null` succeeding.** The schema difference is a
  sentence in a dump; this is what it permits.
- **`is_nullable` still `YES` after the second migration**, and the second run
  reporting nothing to do. If a `SET NOT NULL` appears, the source reading is out
  of date and the chapter's claim needs restating - say so rather than assuming
  the script is wrong.
- **`public.same` never mentioned in either run.** A table declared as it already
  is produces no changes record at all, which is what the CI test's third
  assertion is about.

## What it cannot show

- **It does not reach the primary-key exclusion.** `dc.is_pk()` is the desired
  column's flag, not the database's, so the exclusion depends on what the file
  says rather than on what the key is. A column that is the key in the database
  and is restated here *without* `primaryKey: true` is the case that would
  settle how the two interact, and neither this directory nor any test exercises
  it. Row 4 of the table above is read from the condition, so it is **derived**
  and not **tested**.
- **It is one column of one type.** Whether a default, a `CHECK`, a generated
  column or an identity column behave the same way under an omitted constraint
  is not asked. The published restriction notice says a `sql` fragment or a
  `constraint` added to an existing declaration produces no `ALTER` at all
  (**shipped**, `sge/README.md`), which suggests the nullability check is the
  exception rather than the pattern - but that is a reading of the notice, not a
  run.
- **Nothing here measures how often it happens.** The chapter says the asymmetry
  is reachable by accident; no count of real schemas with a restated `NOT NULL`
  column exists, in this book or anywhere cited.
- **The dry run's exact text is not shown**, because it was not produced here. It
  is a plain `ALTER TABLE ... ALTER COLUMN ... DROP NOT NULL` built by the format
  string cited above, with the schema and table interpolated; reading the format
  string is not the same as reading a run.

## Source

`schema_guard/tests/plan.rs`, `each_table_comes_with_its_changes` - the fixture,
the declaration, the `altered: ["name"]` assertion and the doc comment naming the
dropped `NOT NULL`; `schema_guard/.github/workflows/ci.yml` and `e2e.yml` for the
`cargo test` runs that make it CI. `schema_guard/src/table.rs` for the
nullability check, its comment and the primary-key exclusion, and for the absence
of any `SET NOT NULL`; `schema_guard/src/column.rs` for the `nullable` parse
default. `yt-cluster/sge_worker.md` §2 for the behaviour as the cluster's own
documentation lists it. `sge/README.md`, *Schema/Table deploy by definition
restriction notice*, for what an added `sql` or `constraint` on an existing
column does not produce. Chapter 2.04 for the argument, and Part 1 chapter 07 for
why a dropped constraint is a schema question and not a data one.
