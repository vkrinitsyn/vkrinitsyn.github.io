# 16-refusals - a schema built to be refused, and the same schema answered

**Class: Illustrative** - not run for the book, so no output is shown. The
authoring machine has no `sge-sqlite`, no `sge-mysql` and no MySQL server, and
a refusal list is the one thing in this chapter that would be worth a
transcript, so its absence is the honest answer. What the README shows instead
are the `refuse:` strings of the two mapping files and the two format strings
that assemble them, each cited to its line in the source.
**Requires:** for `refused/` and `accepted/` on SQLite, the `sge-sqlite` binary
at **2.4.0 or later** and *nothing else* - no server, no file, because every
command is a `--plan` and a plan on a SQLite database that is not there is a
plan on an empty in-memory one. For the MySQL half, the `sge-mysql` binary and
a MySQL server of its own named by `SG_MYSQL_URL`, because the plan reads that
server's catalog and its version. No cluster, no container runtime, no client
tool: there is no `.sql` script here.

**Chapter:** 2.16, *One schema, several engines*
**Supports:** the sections *A mapping is six data files, and what they do not
name is refused* and *Indexes, triggers, grants and owners are kept, dropped or
refused* - that refusals arrive together, each naming its place, before a
single statement runs; that what no rule matches is refused rather than
guessed; and that the difference between a drop and a refusal is the whole
design in two words.

## What it shows

One table carrying one of each refusal the chapter names, and the same table
with each one answered in the schema's own fields.

`refused/S1__orders.yaml` is written in the shape a PostgreSQL snapshot
produces, because two of the six refusals are about how a schema was *written*
rather than about the engines: a key as `int8` with its sequence's default
instead of `bigserial`, and a `char(n)` written `bpchar` with the length gone.
Those two are the plausible-wrong-answer cases, and a schema that came out of a
snapshot is where a reader will meet them.

### The six, and what each file says

The `refuse:` text is the mapping file's own, word for word. All **shipped**,
`schema_guard/src/mappings/postgres-mysql.yaml` and `postgres-sqlite.yaml`:

| the column | what is in it | MySQL says | SQLite says |
|---|---|---|---|
| `app.orders.id` | default `nextval('app.orders_id_seq'::regclass)` | `a sequence's default: MySQL counts with auto_increment, on a key column only` | `a sequence's default: SQLite counts with an integer primary key only` |
| `app.orders.placed` | `partition_by: RANGE` | `a partition: MySQL's are declared on the table, apart` | `a partition: SQLite has none` |
| `app.orders.code` | type `bpchar` | `a char of a length the snapshot left out: write it char(n)` | takes it: `text` |
| `app.orders.total` | type `numeric` | `a numeric with no precision: MySQL keeps decimal(10,0) - give its precision and scale` | takes it: `numeric` |
| `app.orders.tags` | type `int4[]` | `an array: MySQL has no array type` | `an array: SQLite has no array type` |
| `app.orders.doc` | `index: using gin` | `a GIN index: MySQL has none` | `an index method: SQLite's are b-trees only` |

**Six refusals on MySQL and four on SQLite, from one file.** That asymmetry is
the most useful thing in this directory and the chapter's table only implies
it. SQLite holds a `numeric` with no precision and a `bpchar` with no length
because its five affinities are not specific enough to lose anything by them;
MySQL refuses both, and neither refusal is about MySQL's types -
`decimal(10,0)` is an integer where the author meant a number, and `char(1)` is
the plausible wrong answer for a length that went missing. The engine that is
*less* precise refuses fewer schemas.

The `doc` row is the other pair worth reading twice. Both targets refuse a GIN
index, and the two sentences are different claims. MySQL's rule names GIN by
value, one of four such rules beside `gist`, `brin` and `spgist`, with a fifth
catch-all for an index method it has not. SQLite's file has no GIN rule at all:
it names `btree` and keeps it, and everything else falls to one catch-all
saying its indexes are b-trees only. **Shipped**, both. So a new PostgreSQL
index method would be refused on both targets the day it appeared, with no file
changed - which is what the chapter's fail-closed default means in practice.

### The place, and the two format strings

A refusal names where it is, and the naming is two `format!` calls in
`schema_guard/src/mapping.rs`. **Shipped:**

```rust
// a type or a default
self.refused.push(format!("{} `{}`: {}", what, value, why));
// a feature, with its value when it has one
self.refused.push(format!("{} ({}{}): {}", what, at,
    value.map(|v| format!(" {}", v)).unwrap_or_default(), why));
```

`what` is built as the walk descends: `schema <name>`, then `table
<schema>.<table>`, then `column <schema>.<table>.<column>`, and for a type or a
default the word is appended - `column app.orders.total: type`. An index's
features are reported against `column app.orders.doc index`, because the walk
enters the index hash with a `what` of its own. A reader who has one of these
lines therefore has the YAML path to edit, which is the whole purpose: the
refusal is found by the person holding the schema, not by the application weeks
later.

`sge` wraps the list once more, in `for_target`: `refused for <target>:` and
then one indented line per refusal, and `run` prefixes the file's name.
**Shipped**, `sge/src/xdb.rs`. The lite node's `migrate_dir` wraps it the same
way with the file name first. **Shipped**,
`yt-cluster-lite/yt-core/src/migrate.rs`.

**The lines above are not a transcript.** They are the format strings and the
`refuse:` texts, quoted from the two files. Assembling them into the list a
terminal would print needs the walk's order as well, and the order - a schema's
own features, then each table's, then each column's type, default, custom SQL,
partition, foreign key and index in that sequence - is **derived** from reading
`Walk::schema`, `Walk::table` and `Walk::column` rather than asserted by any
test. The chapter records the text an operator sees for a refusal list among
what has to be verified before publication, and this directory does not settle
it.

### Together, and before anything runs

Two properties the chapter claims, each with a test behind it:

- **Every refusal is collected, not the first.** `Mapping::apply` walks the
  whole schema and returns `Err(w.refused)` at the end; a column whose type is
  refused still has its default, its custom SQL and its index walked.
  `every_refusal_is_listed_at_once` builds a mapping with one `int` rule and
  nothing else, applies it to the five-column test schema, and asserts a
  refusal naming *each* of the five columns' types. **Tested**, and it runs
  under each entry of `schema_guard`'s CI matrix, because the mapping module is
  behind no feature.
- **A literal default needs no rule.** The same test asserts that `total`,
  whose default is `"0"`, is *not* in the refusal list while `placed`, whose
  default is `now()`, is. The refused line is
  ``app.orders.placed: default `now()`: no rule maps it``. A number, a quoted
  string, `true`, `false` and `null` cross with no
  rule; anything else in a `defaultValue` is an expression, and an expression
  with no rule does not cross. **Tested**, with `is_literal`'s own cases
  asserted beside it.
- **Nothing has run when the list arrives.** The refusal is returned by the
  mapping, which is a function from YAML to YAML; `sge` calls it in
  `for_target` before `deploy`. On MySQL this matters more than on SQLite,
  because MySQL's DDL is not transactional - the chapter's *One declaration is
  not one set of guarantees* is where that goes, and
  `ex/p2/16-rebuild-and-halt/` is the example.

### What is dropped instead, which produces no list at all

The schema in `refused/` carries no trigger, grant or owner, deliberately:
those are **dropped**, each one said, and a drop goes to the note list rather
than the refusal list and the deploy goes on. `ex/p2/16-source-field/` is where
that half is, on a schema that carries all three. The two words divide the file
cleanly - `drop: true` and `refuse: why` - and `every_cell_of_the_matrix_holds`
checks a dropped feature by asserting both that the key is gone *and* that a
note mentions its place, so a silent drop would fail the build. **Tested.**

### The repairs, and the one that depends on the server

`accepted/S1__orders.yaml` answers each refusal in the schema's own fields:

| was | becomes | MySQL then | SQLite then |
|---|---|---|---|
| `int8` + `nextval(...)` | `bigserial` | `bigint auto_increment` | `integer` |
| `partition_by: RANGE` | the key removed | nothing to map | nothing to map |
| `bpchar` | `char(10)` | `char(10)` | `text` |
| `numeric` | `numeric(12,2)` | `decimal(12,2)` | `numeric(12,2)` |
| `int4[]` | `jsonb` | `json` | `text` |
| `using: gin` | `using: btree` | kept | kept |

Every cell in the two right-hand columns is a row of `matrix.yaml` and
therefore **tested** by `every_cell_of_the_matrix_holds`; `ex/p2/16-types/`
prints them.

Five of the six repairs are decisions nobody but the file's author could make,
which is the argument for refusing rather than guessing: whether `code` is
`char(10)` or `char(3)`, whether `total` keeps two decimal places or four, and
whether a list of integers becomes a document, a child table or a delimited
string are all facts about the application. The sixth, `gin` to `btree`, is a
change of meaning rather than of spelling - a b-tree will not answer the
containment queries a GIN index was built for - and the honest reading of that
row is that the schema crossed and the query plan did not.

And one repair is answered on one server and refused on the next: **`jsonb`
reaches MySQL 8.0 as `json` and is refused on 5.7**, with the advice to map it
by hand, because `json` arrived at 5.7.8. **Shipped**, the `versions: - for:
mysql.5` case. So `accepted/` is accepted by an 8.0 and refused by a 5.7, from
the same directory, and `sge-mysql` takes the version from the server's own
`SELECT VERSION()` rather than from a flag. A reader who has repaired a schema
against one server has not finished.

## How to run it

```sh
cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
SGE_SQLITE=../sge/target/release/sge-sqlite sh run.sh
SG_MYSQL_URL=mysql://user:pw@host:3306/r sh run.sh      # sections 3 and 4 as well
```

Every command in `run.sh` is a `--plan`, so nothing is written and no file is
made even where the schema is accepted. The script prints each command before
running it and its exit code after, and skips sections 3 and 4 with a message
when `SG_MYSQL_URL` is unset.

The library half needs no binary, no server and no feature:

```sh
cd schema_guard && cargo test every_refusal_is_listed_at_once
cd schema_guard && cargo test what_a_target_would_lose_is_refused_or_said
cd schema_guard && cargo test every_cell_of_the_matrix_holds
```

## What to look for when it is run

- **Exit 1 from section 1, with four lines, not six.** `app.orders.id`,
  `.placed`, `.tags` and `.doc`. If `.code` or `.total` is in SQLite's list,
  the `postgres-sqlite` file has gained a rule it did not have.
- **Exit 1 from section 3, with six lines.** The same four plus `.code` and
  `.total`. Six lines rather than one is the property worth checking first: a
  mapping that stopped at the first refusal would make a reader run the plan
  six times.
- **Every line names a column of `app.orders`, and `customer` appears in none
  of them.** A refusal list is a list of places to edit, and the column with
  nothing wrong with it is reported nowhere.
- **No statement in either refused plan.** Not one `CREATE TABLE`, and no
  `sge_history` row either: the refusal is returned before the deploy is called
  at all.
- **Section 2 plans a `CREATE TABLE` and a mapped `sge_history`.** sge's own
  history table is a YAML schema mapped like any other, so on an empty database
  it is the first thing in the plan.
- **Section 4's answer depends on the server.** An 8.0 plans; a 5.7 refuses
  `app.orders.tags` and `app.orders.doc` for being `jsonb`. Running section 4
  against both versions is the single most informative thing a reader with two
  servers can do with this directory.
- **The wording.** Each refusal should end in the mapping file's own sentence,
  as the table above quotes it. A difference means the file moved and this
  README did not.

## What it cannot show

- **No refusal list as a terminal prints it.** Nothing in this directory was
  run. The strings are the mapping files' and the format strings are the
  module's; their assembly and their order are derived from reading the walk.
  The chapter lists the operator-visible text of a refusal list, and of a
  `--plan` on a mapped schema, among what has to be verified before
  publication.
- **Nothing about a refusal *during* a run.** Every refusal here is found
  before the first statement, which is the design. What happens when a
  statement fails *after* others have run is MySQL's non-transactional DDL, and
  the count of what ran is in `ex/p2/16-rebuild-and-halt/` - also not run.
- **No refusal from the four mapping files that do not start at PostgreSQL.**
  `refused/` is a PostgreSQL schema. `sqlite-postgres`, `sqlite-mysql`,
  `mysql-postgres` and `mysql-sqlite` each have refusals of their own in
  `matrix.yaml` - `geometry` on every target, `(lower('A'))` and `(rand())` as
  defaults, MySQL's `fulltext` index - and no directory here exercises one,
  because no binary in the project applies another vendor's directory to
  PostgreSQL.
- **Whether a reader's own schema is refused for a reason the chapter lists.**
  The six here were chosen to be one of each kind. A real schema is likelier to
  be refused for a type that no rule names at all, whose message is the generic
  `no rule maps it` rather than one of the sentences above - which is the
  fail-closed default working, and reads less helpfully than the six.
- **No measurement.** Nothing here times anything. The chapter is explicit that
  no timing or size exists for a cross-engine deploy.

## Source

`schema_guard/src/mappings/postgres-mysql.yaml` and `postgres-sqlite.yaml` for
every `refuse:` string quoted above, for the four index-method rules and the
catch-all on each side, and for the `versions: - for: mysql.5` case that
refuses `jsonb`. Their header comments for the first-match rule and for what no
rule matches being refused. `schema_guard/src/mappings/matrix.yaml` for the
cells behind the repairs table and for the refusals of the four files that do
not start at PostgreSQL.

`schema_guard/src/mapping.rs`: the module doc comment for the fail-closed
default in the author's words; `value_rules` for the regex being anchored and
case-insensitive (`(?i)^(?:...)$`), which is why a bare `varchar` is not
matched by the `varchar(n)` rule; `action_of` for the four actions and for a
type or default never being droppable; `is_literal` for the five literal
shapes; `Walk::value` for the type and default refusal format string;
`Walk::feature` for the feature one and for a feature with no rule being
*kept*; `Walk::feature_key`, `Walk::table` and `Walk::column` for the places
named and the order they are walked; `Mapping::apply` for every refusal
collected and returned at the end, with nothing written. Its test module for
`every_refusal_is_listed_at_once`,
`what_a_target_would_lose_is_refused_or_said` - the `bpchar`, the `spgist` and
the `hash` cases are in that one - and `every_cell_of_the_matrix_holds` for a
dropped feature needing its note. `schema_guard/.github/workflows/ci.yml` and
`Cargo.toml`'s `[features]` for those tests running unattended.

`schema_guard/src/schema.yaml` for `partition_by` being a column's field, which
is why `refused/` can carry one and still validate. `schema_guard/yaml.md`,
*Its source: one database vendor's schema written as another's*, for the
refusals listed at once before any statement runs.

`sge/src/xdb.rs` `for_target` for the `refused for <target>:` wrapper and `run`
for the file name before it; `sge/src/xdb_cli.rs` for `--plan`;
`sge/src/bin_sqlite.rs` for a plan on a missing database being a plan in
memory, which is why section 1 needs nothing.
`yt-cluster-lite/yt-core/src/migrate.rs` for the lite node's identical wrapper.

Chapter 2.16 for the argument. `ex/p2/16-types/` for the cells,
`ex/p2/16-source-field/` for the field that decides whether any of this runs
and for the dropped half, and `ex/p2/16-rebuild-and-halt/` for what the
accepted schema then costs on each engine.
