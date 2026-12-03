# 16-source-field - one field, and whether the mapping runs at all

**Class: Verified** - every assertion quoted below is an assertion of a test in
`schema_guard/src/mapping.rs`, named in each case. The mapping module is behind
no feature, so `cargo test` compiles those tests under each entry of the
project's CI matrix, unattended, on every push and pull request.
`as-written/S1__orders.yaml` is the `SCHEMA` const of that test module, lifted
verbatim; `mappable/S1__orders.yaml` is the same file with the one line the
tests themselves remove; `version-case/` holds the mapping file and the
one-column schema of one of those tests, both verbatim. `run.sh` is the
operator's view of the same rule and **was not run**: the authoring machine has
no `sge-sqlite`, no `sge-mysql` and no MySQL server, so no output of it is
shown.
**Requires:** for the quoted half, `schema_guard`'s test suite and nothing
else: no database, no connection, no feature flag, because the mapping is a
function from YAML to YAML. For `run.sh`: the `sge-sqlite` binary at **2.4.0 or
later** and a writable directory, which is enough for everything but section 3;
for section 3, `SG_MYSQL_URL` pointing at a MySQL server of its own, since the
script writes to it. No cluster, no container runtime, no client tool - there
is no `.sql` script here.

**Chapter:** 2.16, *One schema, several engines*
**Supports:** the sections *The claim, and what would falsify it* and *The
conversion runs for the target, and never for a schema's own vendor* - that the
contract a reader writes is one field, that a schema without it is
PostgreSQL's, that a schema applied to its own vendor is applied as it is, and
that of a side's version cases the newest at or below the server's version
applies.

## What it shows

One schema and the three answers the `source` field produces, with the fourth
case - a server too old for any case - beside them.

### The field, and what reading it gives

`source: <vendor>.<version>` sits at the top level beside `database:`, and
`Source::parse` takes a vendor of letters, digits and `_` followed by an
optional dot-separated version. All **shipped**, `schema_guard/src/mapping.rs`:

| written | read as | **tested** by |
|---|---|---|
| `source: postgres.16` | vendor `postgres`, version `16` | `a_source_is_a_vendor_and_its_version` |
| `source: MySQL.8.0` | vendor `mysql`, version `8.0` - both lowercased | the same |
| `source: sqlite` | vendor `sqlite`, no version | the same |
| nothing | vendor `postgres`, no version | the same |
| `source: [1]` | the schema is refused by the validator | `a_schema_with_its_source_is_valid_and_reads_as_before` |
| `source: postgres..16`, `source: my sql`, `source: ` | an error naming the field | `a_source_is_a_vendor_and_its_version` |

The fourth row is the one that matters for a reader with existing files:
`DEFAULT_VENDOR` is the constant `"postgres"`, and a schema with no `source` is
PostgreSQL's because every schema written before the field existed was. The
same test also asserts that a schema *with* the field parses to the same number
of schemas as the same text with the line removed, so adding the field to a
file in service changes nothing about how that file deploys to PostgreSQL.

### Case 1: the schema's own vendor, where nothing happens

`the_same_vendor_maps_nothing` applies the `postgres-mysql` mapping to
`as-written/S1__orders.yaml` with the target `postgres.17` and asserts two
things: the schema that comes back **equals the schema that went in**, and the
note list is **empty**. **Tested.**

Both halves earn their place. Equality is the claim that a PostgreSQL deploy
does not enter the mapping at all - no type rewritten, no custom SQL dropped,
no trigger lost - and it is asserted on the hardest schema available, one
carrying table-level `sql`, a table `constraint`, a column `sql`, a foreign
key's `sql`, a GIN index, triggers, a grant and a schema owner, every one of
which the same mapping drops or refuses when the target is MySQL. An empty note
list is the claim that the operator sees nothing either: no line saying
something was considered. The check is in `Mapping::apply` before any rule is
looked at, on the vendor alone, which is why `postgres.17` against a
`postgres.16` schema is still a same-vendor apply.

`sqlite_samples.rs`'s
`every_sample_is_a_postgres_schema_and_left_as_it_is_for_postgres` makes the
same assertion over every sample schema the crate ships, and adds that each of
them has no `source` and is therefore read as PostgreSQL's. It is the broader
check and the weaker one: it needs the `sqlite` feature to compile and the CI
matrix builds the default and `slog` sets, so it does not run unattended.
**Tested**, with that caveat, which is the shape of most of this chapter's
evidence.

### Case 2 and 3: the two targets, with the field rewritten

`a_postgres_schema_written_as_mysqls` and
`a_postgres_schema_written_as_sqlites` take `mappable/S1__orders.yaml` - the
same schema with the GIN index line gone - and assert the result column by
column. **Tested**, both:

| column | as written | `mysql.8.0` | `sqlite.3` |
|---|---|---|---|
| `id` | `bigserial` | `bigint auto_increment` | `integer` |
| `placed` | `timestamptz` | `datetime(6)` | `text` |
| `placed` default | `now()` | `CURRENT_TIMESTAMP(6)` | `CURRENT_TIMESTAMP` |
| `total` | `numeric(12,2)` | `decimal(12,2)` | `numeric(12,2)` |
| `total` default | `"0"` | `0` | not asserted |
| `tags` | `jsonb` | `json` | `text` |
| `customer` | `varchar(80)` | `varchar(80)` | not asserted |

and the first assertion of each is the one the chapter rests on: **`source` in
the result is the target's**, `mysql.8.0` or `sqlite.3`. The schema MySQL is
handed says it is MySQL's, so a snapshot of what was deployed and the schema
that was deployed agree about the vendor. What the file on disk says is
untouched - the rewrite is of the schema in memory on its way to the deploy.

The MySQL test also asserts what is **not** in the result, which is the half a
reader is likelier to be surprised by: the column's `sql`, the foreign key's
`sql`, the table's `sql` and the table's `constraint` are all gone, with **at
least four notes mentioning custom SQL**; the table's `triggers` and `grant`
are gone and so is the schema's `owner`. The foreign key's `references`
survives, because `app.customers` is not one vendor's text. A column's
`constraint` map survives too - `id` is still `primaryKey: true`.

### Case 4: the version rule, and the server that is too old

`version-case/` is the whole of
`of_its_cases_the_newest_at_or_below_the_version_applies`: a mapping file with
a `default` rule and two version cases, and a one-column `jsonb` schema. The
test maps that schema five times. **Tested:**

| target | the type that comes out | because |
|---|---|---|
| `mysql.5.7` | `longtext` | the `mysql.5` case |
| `mysql.8.0` | `json /* 8 */` | the `mysql.8` case |
| `mysql.9.1` | `json /* 8 */` | the newest case at or below 9.1 |
| `mysql.4.1` | `json` | no case that old: the default |
| `mysql` | `json` | no version set: the default alone |

Three readings:

- **A newer server takes what an older one takes.** 9.1 has no case of its own
  and takes 8's. This is the assumption the chapter says a reader accepts on
  trust, and it is the reason six files with a few cases stand in for every
  pair of every version.
- **`mysql.4.1` falls through to the default rather than being refused.** A
  version below every case is not an error; it gets the vendor-wide rules,
  which may then refuse a particular type on their own.
  `a_version_case_applies_to_its_version_and_every_newer_one` adds the
  comparison that makes this exact: versions compare part by part with a
  missing part the lesser, so `8` < `8.0` < `8.0.13` < `8.4` < `9`, and a
  vendor's own form sorts by its leading number - `19c` < `23ai`, which is
  Oracle's shape in a file that has no Oracle mapping.
- **No version means the default alone.** `is_case_of` returns false when
  either side has no version, so `source: sqlite` with no `3` after it gets the
  vendor-wide rules and no case. A reader who writes the bare vendor has opted
  out of version cases rather than into the newest.

The real `postgres-mysql.yaml` uses this to carry an *empty* `mysql.8` case:
without it, `mysql.5`'s refusals would be the newest case at or below 8.0 and
would reach every modern server. The file says so in a comment. **Shipped**,
and `a_version_case_goes_before_the_default` is the test that 5.7 refuses
`jsonb` before the default maps it.

### What `run.sh` adds: who chooses the target version

The library takes the target as an argument. The binaries do not let you:

- **`sge-sqlite` always reports `sqlite.3`.** Its `source()` is
  `Source::parse("sqlite.3")`, a constant. **Shipped**, `sge/src/xdb.rs`.
- **`sge-mysql` asks the server.** Its `source()` runs `SELECT VERSION()`,
  takes the first two groups of digits and makes `mysql.<major>.<minor>`.
  **Shipped**, same file. So which version case applies is decided by the
  server you point at, and pointing at a 5.7 instead of an 8.0 changes what the
  same directory does - the refusal of `jsonb` in particular.

That is the operational form of the chapter's version rule, and it is why
section 3 of `run.sh` cannot be checked on a machine with no MySQL: the answer
depends on the server's own version string.

## How to run it

The quoted half, which needs no database and no feature:

```sh
cd schema_guard && cargo test mapping::tests          # the mapping module's tests
cd schema_guard && cargo test the_same_vendor_maps_nothing
cd schema_guard && cargo test of_its_cases_the_newest_at_or_below_the_version_applies
```

The broader same-vendor check, which needs the feature the CI matrix does not
build:

```sh
cd schema_guard && cargo test --features sqlite --test sqlite_samples \
    every_sample_is_a_postgres_schema_and_left_as_it_is_for_postgres
```

The command-line half, which was not run for the book:

```sh
cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
SGE_SQLITE=../sge/target/release/sge-sqlite sh run.sh
SG_MYSQL_URL=mysql://user:pw@host:3306/sf sh run.sh      # section 3 as well
rm -f sf.db
```

`run.sh` prints each command before running it and its exit code after, and
section 3 skips itself with a message when `SG_MYSQL_URL` is unset. Give it a
MySQL of its own: it deploys to the database the URL names.

## What to look for when `run.sh` is run

- **`sge-sqlite ./sf.db mappable --plan` makes no file.** A plan on a database
  that is not there is a plan on an empty in-memory one, so `sf.db` should not
  exist until the second command. If it does, the plan wrote.
- **The plan's first line is `sge_history`.** sge's own history table is
  declared as a YAML schema and mapped to the target like any other, so on a
  fresh database it is the first thing planned. That is the detail worth more
  than the rest: the tool reaches a new engine by the mechanism it offers its
  users.
- **The second run reports nothing, and `--verbose` reports it as
  `unchanged`.** The file is recorded in `sge_history` by its MD5.
- **A `note:` line under the schema's statement count for each thing the
  mapping left out.** Four of them are about custom SQL on this schema, one
  each for the triggers, the grant and the owner, and one saying a
  `varchar(80)` keeps no length on SQLite. The notes are what the chapter calls
  the conversion being total: either it crosses, with the loss said, or it is
  refused.
- **`--snapshot -` writes `source: sqlite.3` on its first line.** And it leaves
  `sge_history` out.
- **`as-written --plan` exits non-zero with nothing run.** The GIN index is
  refused on both targets, and the refusal arrives before the first statement.
- **On MySQL, which version case applied.** A 5.7 server refuses `tags` for
  being `jsonb`; an 8.0 takes it. The directory is the same.

## What it cannot show

- **No server took any of this.** The quoted assertions end at a mapped schema
  in memory. A cell of the matrix says what the target's schema would say, not
  that MySQL or SQLite accepted it; `ex/p2/16-rebuild-and-halt/` is the deploy
  and is itself not run here.
- **`mysql.4` has no case and no test on a real 4.x.** The version arithmetic
  is tested; whether a MySQL 4 server would take what the default rules write
  is not, and nothing in the project claims it.
- **Which servers were run against.** The chapter records this among what has
  to be verified before publication: the four versions the files name are
  `postgres.16`, `mysql.8.0`, `mysql.5.7` and `sqlite.3`, and nothing published
  says which servers answered.
- **The reverse direction end to end.** Both sample suites carry
  PostgreSQL-source schemas, so `sqlite-postgres`, `sqlite-mysql`,
  `mysql-postgres` and `mysql-sqlite` are exercised against the matrix's cells
  and no further. A `source: mysql.8.0` schema deployed to PostgreSQL is the
  gap, and `run.sh` has no section for it because no binary in the project is
  PostgreSQL's directory tool for another vendor's file.
- **The text an operator sees.** The notes and the refusal list above are
  described from the format strings in `schema_guard/src/mapping.rs` and the
  wrapper in `sge/src/xdb.rs`, not from a transcript. What a refusal list
  actually looks like on a terminal is on the chapter's own
  verify-before-publication list, and `ex/p2/16-refusals/` is where it would be
  seen.
- **The schema is a test's, not a product's.** `as-written/S1__orders.yaml` was
  written to carry one of everything the mapping handles, which makes it good
  evidence about the rule and poor evidence about a real schema's shape. The
  sixteen example directories sge ships are all single-database and
  PostgreSQL's.

## Source

`schema_guard/src/mapping.rs`, read entire. The module doc comment for the
`source` field, the six pairs, the version comparison and the same-vendor rule
in the author's own words; `Source::parse`, `Source::of`, `DEFAULT_VENDOR`,
`Source::name`, `is_case_of`, `version_parts` and `cmp_versions` for how the
field is read and compared; `Mapping::rules_for` for the order the rules are
tried - the target's case, the source's, then the default, each the newest at
or below its side's version; `Mapping::apply` for the same-vendor return before
any rule and for `source` being set to the target's name. Its test module for
the `SCHEMA` const that `as-written/` lifts, for the inline mapping and schema
that `version-case/` lifts, and for the eight named tests quoted above.

`schema_guard/.github/workflows/ci.yml` for the two feature sets (`""` and
`--features slog`) those tests run under, on every push and pull request, with
the coverage job gating on 71% of lines. `schema_guard/Cargo.toml`'s
`[features]` for the mapping module being behind none of them, and its
`[[test]]` blocks for `sqlite_samples` and `mysql_samples` needing theirs.
`schema_guard/tests/sqlite_samples.rs` for the broader same-vendor assertion.

`schema_guard/yaml.md`, *Its source: one database vendor's schema written as
another's*, dated 2026-11-19: the conversion in short, the field beside
`database:`, and the statement that a PostgreSQL dump applied to PostgreSQL is
applied as it is. `schema_guard/release-notes/2.4.0.md` and `2.4.2.md` for the
mapping as shipped.

`sge/src/xdb.rs` for `for_target` - the vendor compared, `Mapping::builtin`
chosen by the pair, and the refusal wrapped as `refused for <target>:` with one
line each - and for the `Target::source` of each binary: `sqlite.3` as a
constant, MySQL's from `SELECT VERSION()`. `sge/src/xdb_cli.rs` for the flags
`run.sh` uses and for there being no target-version flag.
`sge/src/bin_sqlite.rs` for a plan on a missing database being a plan in
memory. `sge/README.md` for the two binaries and the image that carries neither
client.

Chapter 2.16 for the argument. `ex/p2/16-types/` for the cells behind the two
target columns, `ex/p2/16-refusals/` for the schema as written and what its six
refusals say, and `ex/p2/16-lite-migrate/` for the other consumer of the same
field.
