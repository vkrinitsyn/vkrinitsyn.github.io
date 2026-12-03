# 11-versioned-r - a function body bound to its schema change, by a number

**Class: Verified** - the mechanism this directory rests on is settled in sge's
repository by three named unit tests and one CI-run example directory, all four
cited with their paths below: `flyway_file_names_parse`,
`a_directory_is_read_by_each_scripts_letter` and
`a_target_and_no_recursion_narrow_what_is_loaded` in `sge/src/dbm_files.rs`,
which `cargo test` runs on every push, and `sge/examples/sql-and-yaml/`, which
step E1 of `sge/e2e/run.sh` runs on a fresh PostgreSQL. The eight files here
arrange the same mechanism around a trigger function instead and **were not
run**: no output of theirs is shown anywhere below.
**Requires:** for the cited half, nothing but sge's tree - the three unit tests
need no database at all, because they write a directory of file names and read
it back. For `run.sh`: the `sge` binary, `psql`, a PostgreSQL reachable by the
four lines of `sge.cfg`, a password in `PGPASSWORD`, and a user who may create
the schema `app`, a function in it and a function in `public`. No cluster, no
container runtime, no local PostgreSQL on the authoring machine - which is why
nothing here was run. No migration options either: the defaults are in force
throughout, because every schema change in this directory only adds.

**Chapter:** 2.11, *Backward compatibility: the rule that matters*
**Supports:** the section *Code that ships with the schema* - that a trigger
function and its table's schema change are one unit with no "before" for the
code to occupy, that the versioned form of a repeatable script is the answer,
that the file is copied under a new name rather than edited in place, and the
two obligations that come with it.

## What it shows

Eight files, one function, and a version number doing the binding.

| file | version | what it is |
|---|---|---|
| `P1_0__orders_email.sql` | 1.0 | the function's name, with no body |
| `S1_0__orders.yaml` | 1.0 | the table and the trigger |
| `R1_0__orders_email.sql` | 1.0 | the body at 1.0, marked `1.0#PROJ-1234` |
| `S1_1__orders.yaml` | 1.1 | one nullable column, `email_domain` |
| `R1_1__orders_email.sql` | 1.1 | **a copy** of R1_0, marked `1.1#PROJ-1301` |
| `R__orders_audit.sql` | 0 | the editable form, for contrast |

**Why the copy and not an edit, mechanically.** The version is the outer loop,
and within one version the order is `P`, then `S`, then `V`, then `R`, then
`after_each`. **Shipped**, `migrate_all_versions` in `sge/src/lib.rs`, with
`deploy_all_files` putting `R` after `V` in the same function. So inside
version 1.1's pass, `S1_1__orders.yaml` adds `email_domain` and
`R1_1__orders_email.sql` then replaces the body that reads it, in that order,
in one run. Editing `R1_0__orders_email.sql` in place would have put the new
body in **version 1.0's** pass, before 1.1's column existed.

**And the second reason is the target.** Scripts past the target are not
loaded - **tested**, `a_target_and_no_recursion_narrow_what_is_loaded` asserts
that with `target = 1.1` a `V2__more.sql` is not in the versions map at all. A
database stopped at 1.0 therefore gets R1_0's body and not R1_1's, which is the
right body for it. That is only true because the 1.0 file was left alone.

**The editable form is not a near-miss, it is a different slot in the run.** An
unversioned `R__name.sql` is read as **version 0** - **tested**,
`flyway_file_names_parse` asserts `R__view.sql` parses to version 0.0.0 - and
version 0 sorts first, so it runs in the *first* pass of a run, before version
1.0's schema let alone 1.1's. **Tested** in the same file:
`a_directory_is_read_by_each_scripts_letter` asserts that a directory holding
`P1__pre.sql`, `S1__schema.yaml`, `V1_1__init.sql`, `nested/V2__more.sql` and
`R__view.sql` has `all_versions()` equal to

```rust
assert_eq!(all, ["", "1", "1.1", "2"]);
```

with `R__view.sql` the one entry of the `re_runnable` map. A target does not
filter it out either - `flyway_file_names_parse` asserts that too, with a
filter of 1.0:

```rust
let upto = FileFilter { filter: Some(Version::new(1, 0, 0)), file_type: ".sql".into() };
assert_eq!(v(&upto, "V1_2__init.sql", 0), None, "past the target");
assert_eq!(v(&upto, "R__view.sql", 0), Some(Version::new(0, 0, 0)));
```

So a body in the editable form that used a column version 1.1 adds would be
deployed before that column existed, on every node, on every run. The editable
form is for a fix or an addition that needs no schema change, and
`R__orders_audit.sql` is written to touch nothing of `app.orders` at all.

**The two obligations, and where each one lives.** They are stated as rules
rather than advice: keep backward compatibility in repeatable scripts, and mark
the body with a version and a ticket comment so an operator can read which code
version a given database runs. Both are a **design position** - the author's
article, written under the product's older name, for one database.

Obligation 2 is the comment *inside* the function:

```sql
    -- 1.0#PROJ-1234: fix email caps
    NEW.email := lower(NEW.email);
    -- 1.1#PROJ-1301: fill email_domain from email, for any writer
    NEW.email_domain := nullif(split_part(NEW.email, '@', 2), '');
```

It is inside the body on purpose. `pg_get_functiondef` on any node prints it,
so the code version is readable from the database rather than only from the
file that produced it - which is the nearest thing in this part of the book to
the article's closing requirement that application code and database version be
checked against each other. That requirement itself goes to the reserved
chapters.

Obligation 1 is why the 1.1 body **derives** `email_domain` from a column the
old writers already set instead of expecting them to supply it. While version
1.1 rolls, the old release is still writing, and a body that required the new
column of its callers would break them. `run.sh` step 4 is that check: an
insert that names neither `email_domain` nor a lower-case address - exactly
what the old release's code does - and both columns come back filled.

**Why the P file exists.** A trigger declared in `S1_0__orders.yaml` needs the
function to exist already, or `CREATE TRIGGER` has nothing to point at, and a
`P` script runs before its version's schema. sge's own `sql-and-yaml` example
does precisely this: `P1_0__sp.sql` creates `set_updated_at()` and the
`uuid-ossp` extension, and `S1_0__schema.yaml` then declares a trigger calling
the one and a column defaulting to the other. That example runs on a fresh
PostgreSQL in CI, so the arrangement is **tested** rather than asserted, and
`ex/p2/02-order/` reads the dependency chain in full. The `P` file here is
deliberately almost empty: putting the real body in it would put the body
before the columns it reads.

## How to run it

The cited half, from sge's repository root, needs no database:

```sh
cargo test --lib flyway_file_names_parse
cargo test --lib a_directory_is_read_by_each_scripts_letter
cargo test --lib a_target_and_no_recursion_narrow_what_is_loaded
```

These three write a temporary directory of file names and read it back, so a
green run is evidence - unlike the integration tests beside them, which skip
silently without the PostgreSQL server binaries.
`sge/.github/workflows/coverage.yml` and `e2e.yml` run the whole `cargo test`
on every push and pull request.

The half that was not run, through the binary:

```sh
$EDITOR sge.cfg              # the four connection lines
export PGPASSWORD=...        # not in the file
sh run.sh
```

`run.sh` plans first, then deploys with `--target=1.0`, reads the body out of
the database, deploys everything, reads the body again, and writes a row the
way the old release writes one. It drops the schema and clears the history at
the end.

## What to look for when `run.sh` is run

- **After step 1, the body carrying `1.0#PROJ-1234` and no second comment, and
  no `email_domain` column.** A 1.0 database with its own 1.0 body. If the
  second comment is there, the target did not hold.
- **`R__orders_audit.sql` having run in step 1 all the same.** A target never
  filters an unversioned repeatable out. That is the assertion quoted above,
  seen from the command line.
- **After step 3, the body carrying both comments.** One pass, two files, in
  order: the column, then the body that fills it.
- **Nothing re-running at 1.0 in step 3.** A `V` script runs once and `R1_0`'s
  checksum has not changed, so neither does anything. If `R1_0` runs again, its
  file was edited - which is the mistake this directory is about.
- **Step 4's insert coming back with both columns filled**, from a statement
  that supplied neither. That is obligation 1, demonstrated rather than stated.
- **Two history rows with two different checksums for `R1_0` and `R1_1`.** That
  is the whole point of the copy: a database's history says which body it got.
  `R__orders_audit.sql`'s single row at version 0, and its `times` column, are
  the other form's record.

## What it cannot show

- **Any of it on a cluster, and the consequence is the sharpest thing in this
  directory.** The order P, S, V, R holds inside one node. **Nothing orders a
  body's arrival across nodes**, so the mixed window applies to code in the
  database exactly as it applies to the schema: while 1.1 rolls, some nodes run
  the 1.0 body against the 1.0 table and some the 1.1 body against the 1.1
  table. That consequence is **derived** and stated by no source.
- **A worse consequence, also derived.** The 1.1 body is a `BEFORE` trigger
  that *fills* `email_domain`, and the cluster's synchronising trigger fires
  after it, so on a node that has reached 1.1 every write to `app.orders`
  carries the new column with a value. Under the write rule those writes are
  refused by the members that have not migrated - which they would have been
  anyway, the rule turning on the column being named rather than set. But under
  the *designed* relaxation, which lets a member drop a new column only while
  the row holds its default or NULL, they would **still** be refused, because
  this body sets it. A trigger that fills a new column opts its table out of
  the relaxation. `ex/p2/11-write-asymmetry/` is where both rules are
  enumerated; nothing in either source says this about triggers, and no test
  covers it.
- **Clearing a checksum.** The one rollback-like move for a function body
  follows from the same mechanism - make the recorded checksum differ and the
  previous body redeploys - and it is impossible if the schema moved without a
  version number. No source documents clearing a checksum as an operation, so
  it is the author's position and not a feature, and `run.sh` does not do it.
  `ex/p2/01-checksum-clear/` is that move modelled.
- **A plan showing which body a node would get.** A dry run writes a `V` or an
  `R` script as its *name* only, so the plan page does not carry the body, let
  alone its version comment. `ex/p2/10-plan-text/` is that asymmetry asserted.
- **The trigger in a comparison between nodes.** A snapshot holds no trigger
  and no function, so a node running the 1.0 body beside nodes running the 1.1
  body is invisible to `yt:snapshot`. A `yt:dump` does see both, and that is
  the check to use. `ex/p2/08-what-a-snapshot-keeps/` is the list.
- **The signature changed in place.** This directory changes a function's
  *body* and never its signature, which is deliberate: a signature changed in
  place is one of the five shapes no deploy order rescues, and
  `ex/p2/11-classify/` is where that is enumerated.
- **How often any of this is needed.** No source counts the migrations that
  bind a function body to a schema change, and nothing here measures anything.

## Source

`sge/src/dbm_files.rs` for the three cited tests and the code they pin:
`flyway_file_names_parse` for `R__view.sql` as version 0 and for a target
filtering a later `V` out while never filtering the unversioned repeatable;
`a_directory_is_read_by_each_scripts_letter` for each letter's map, for
`R__view.sql` being the one `re_runnable` entry and for `all_versions()`
beginning at `""`; `a_target_and_no_recursion_narrow_what_is_loaded` for
scripts past the target not being loaded; `semver_parse` and its `[flyway]`
comment for the empty version being 0.

`sge/src/lib.rs`, `migrate_all_versions`, for the per-version order - P, then
the schemas, then the files, then `after_each` - and `deploy_all_files` for `R`
following `V` inside one version. `sge/README.md` for `R__name.sql` running
again when changed and for the two script sources, and
`sge/examples/sql-and-yaml/` for the layout this directory follows, with its
own `P1_0__sp.sql`,
`S1_0__schema.yaml`, `V1_0__table.sql` and `R1_0__table.sql` at one version and
its committed expectation files. `sge/e2e/run.sh` step E1 and
`sge/.github/workflows/e2e.yml` for that example running on a fresh PostgreSQL
in CI; `coverage.yml` for the whole `cargo test` on every push.

`cap/p4old/03`, *Developing and deploying code in the database*, for the two
usable forms of a repeatable script, for the versioned form being the answer
when the body uses fields that will appear in a later version, for the rule
that the file is copied under a new name rather than edited in place, for the
two obligations in their own words - keep backward compatibility, mark the body
with a version and a ticket comment - and for the checksum as the only
rollback-like move and its impossibility where the schema moved without a
number. A design position and worked practice under the product's older name,
for one database; no figure in it is a measurement.

`yt-cluster/sge_worker.md` section 6 for the write rule the derived
consequences above rest on, and `sge/rollout.md` item 7 for the designed
relaxation a filling trigger would opt out of.

Chapter 2.11 for the argument, chapter 2.03 for the repeatable script's
mechanism and chapter 2.15 for how a server function declares the schema
version it requires, which is category (2) moved inside the database.
`ex/p2/02-order/` for the five types at one version in the only order that
works, `ex/p2/02-repeatable/` for the versioned and editable forms as chapter
02 reads them, `ex/p2/01-checksum-clear/` for the rollback-like move,
`ex/p2/11-write-asymmetry/` for the two write rules, and `ex/p2/10-plan-text/`
for the script that lands in a plan as a file name.
