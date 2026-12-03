# 16-types - the chapter's type table, read out of the file rather than retyped

**Class: Simulated** - `type_table.py` is a self-contained reader, no database,
no network, standard library only, run on the authoring machine, and every
block of output below is its real output. It reads `matrix.yaml`,
`postgres-mysql.yaml` and `postgres-sqlite.yaml`, which are verbatim copies of
`schema_guard/src/mappings/matrix.yaml` and two of the six mapping files beside
it. It exercises none of the product's code: it prints the cells and then
checks that the chapter's prose says what they say.
**Requires:** Python 3 and nothing else - no arguments, no network, and the
three YAML files in this directory. To check the copies against the product
instead, `cargo test matrix` in `schema_guard`, which needs no database and no
feature.

**Chapter:** 2.16, *One schema, several engines*
**Supports:** the sections *Three kinds of type: carried, narrowed, refused*
and *The matrix is the test, and a rule no row reaches fails the build* - that
the chapter's table is a reading of a checked file, that the three kinds are
carried, narrowed and refused, and that an indexed `text` is a different cell
from an unindexed one.

## What it shows

**Why this is not Verified.** The cells themselves are: `matrix.yaml` is the
input of two tests in `schema_guard/src/mapping.rs` -
`every_cell_of_the_matrix_holds`, which builds a one-column schema for every
row, maps it to each target of that row and compares the result with the cell,
and `every_rule_of_every_mapping_is_reached_by_the_matrix`, which fails when a
mapping rule has no row that reaches it *first*. The mapping module is behind
no feature, so `cargo test` compiles both under each entry of the project's CI
matrix (`.github/workflows/ci.yml`, features `""` and `--features slog`).
**Tested.**

What this directory adds is a different thing: the step from a checked data
file to a table in a book. Nobody tests that, and a retyped table is worth as
much as the care of whoever typed it. So the program reads the file and prints
it, and its last three parts are the chapter's own rows checked against the
cells. The output is the program's, which is what **Simulated** means here.

### Part 1: every PostgreSQL row of the matrix

```text
PostgreSQL      mysql.8.0                mysql.5.7                sqlite.3
--------------  -----------------------  -----------------------  -------------
smallserial     smallint auto_increment  smallint auto_increment  integer
serial          int auto_increment       int auto_increment       integer
bigserial       bigint auto_increment    bigint auto_increment    integer
int2            smallint                 smallint                 integer
int4            int                      int                      integer
int8            bigint                   bigint                   integer
bool            tinyint(1)               tinyint(1)               integer
float4          float                    float                    real
float8          double                   double                   real
NUMERIC(12, 2)  decimal(12,2)            decimal(12,2)            numeric(12,2)
numeric(10)     decimal(10)              decimal(10)              numeric(10)
numeric         refused                  refused                  numeric
money           decimal(19,2)            decimal(19,2)            numeric
varchar(80)     varchar(80)              varchar(80)              text
varchar         refused                  refused                  text
bpchar(10)      char(10)                 char(10)                 text
bpchar          refused                  refused                  text
char            char(1)                  char(1)                  text
text            longtext                 longtext                 text
text, indexed   varchar(255)             varchar(255)             text
bytea           longblob                 longblob                 blob
bytea, indexed  varbinary(255)           varbinary(255)           blob
date            date                     date                     text
timestamptz(3)  datetime(3)              datetime(3)              text
timestamptz     datetime(6)              datetime(6)              text
time(3)         time(3)                  time(3)                  text
time            time(6)                  time(6)                  text
timetz          refused                  refused                  text
interval        refused                  refused                  text
uuid            char(36)                 char(36)                 text
jsonb           json                     refused                  text
inet            varchar(43)              varchar(43)              text
int4[]          refused                  refused                  refused
tsvector        refused                  refused                  refused

        34 type rows x 3 targets = 102 cells
```

Three readings the chapter's thirteen-row table leaves out:

- **`NUMERIC(12, 2)` is written as the loader writes it,** with its space and
  its capitals, because the regex is matched whole and case-insensitive and
  that is the spelling a snapshot produces. A row of the matrix is a *string*,
  not a type.
- **A fraction is kept where the target has one.** `timestamptz(3)` is
  `datetime(3)` and `timestamptz` is `datetime(6)`, which is not a default but
  the rule's own `$1`.
- **`money` reaches MySQL as `decimal(19,2)`** and SQLite as bare `numeric`, so
  the column the chapter does not mention is the one that loses its scale on
  one target and keeps it on the other.

### Part 2: the two rows that depend on the index

```text
PostgreSQL  the column      mysql.8.0       mysql.5.7       sqlite.3
----------  --------------  --------------  --------------  --------
text        no index        longtext        longtext        text
text        an index on it  varchar(255)    varchar(255)    text
bytea       no index        longblob        longblob        blob
bytea       an index on it  varbinary(255)  varbinary(255)  blob
```

Two of the matrix's thirty-four rows carry `indexed: true`, and they are the
only place in the file where the same type has two cells for one target. The
rule is in `postgres-mysql.yaml` with the reason beside it: MySQL indexes no
`longtext` (its error 1170), so a schema that would have failed on the index
succeeds with a length limit the reader can see. **Shipped**, and the dated
comment in that file says the review it came from. SQLite's column is the same
either way, which is the other half of the finding: the index changes the type
on one target and not on the other.

### Part 3: the shape of each target's refusal

```text
target     types taken  types refused  defaults refused  features kept  dropped  refused
---------  -----------  -------------  ----------------  -------------  -------  -------
mysql.8.0  27           7              2                 3              8        5
mysql.5.7  26           8              5                 3              8        5
sqlite.3   32           2              3                 3              7        6
```

```text
  mysql.8.0 refuses the types: numeric, varchar, bpchar, timetz, interval, int4[], tsvector
  mysql.5.7 refuses the types: numeric, varchar, bpchar, timetz, interval, jsonb, int4[], tsvector
  sqlite.3 refuses the types: int4[], tsvector

  mysql.8.0 refuses the features: column.index.using gin, column.index.using gist, column.index.using brin, column.index.using spgist, column.partition_by RANGE
  mysql.5.7 refuses the features: column.index.using gin, column.index.using gist, column.index.using brin, column.index.using spgist, column.partition_by RANGE
  sqlite.3 refuses the features: column.index.using hash, column.index.using gin, column.index.using gist, column.index.using brin, column.index.using spgist, column.partition_by RANGE
```

The two columns are the chapter's argument in numbers. **SQLite refuses two
types and MySQL seven,** because SQLite's five affinities hold almost anything
and MySQL's types are specific; but **SQLite refuses one feature more than
MySQL**, `USING HASH`, which MySQL drops because InnoDB builds a b-tree for it
anyway and SQLite refuses because its indexes have no method to name. The
engine that takes more types takes fewer index methods. Two of MySQL's
refusals, `numeric` and `bpchar` with no size, are not about the engine at all
but about a schema that lost a number, which the chapter argues and this count
makes visible: they are a quarter of MySQL's list.

### Part 4: the rules that say what the target lost

```text
  postgres-mysql.yaml
    text|citext                  an index on it: MySQL indexes no longtext - varchar(255), a longer value fails
    bytea                        an index on it: MySQL indexes no longblob - varbinary(255), a longer value fails
    table.data                   its rows as written: PostgreSQL's literals are not converted
    table.data_file              its file's rows as written: PostgreSQL's literals are not converted

  postgres-sqlite.yaml
    (?:numeric|decimal)\s*\(\s*(\d+)\s*,\s*(\d+)\s*\) SQLite keeps the value, not its precision and scale
    (?:varchar|character varying|char|character|bpchar)\s*\(\s*\d+\s*\) SQLite holds no length: a longer value is kept
    table.data                   its rows as written: PostgreSQL's literals are not converted
    table.data_file              its file's rows as written: PostgreSQL's literals are not converted
```

A rule's `note:` is what the module prints when the rule maps rather than
refuses, and these eight are every one of them on the two PostgreSQL-source
files. **Shipped.** They are the whole of the chapter's *narrowed* category:
four about a type, four about rows. Which means the narrowed category is small
and nameable rather than a direction of travel: two MySQL types, two SQLite
types, and two statements that a data block crosses unconverted on each.
Anything with no note either carried or was refused.

Two of the four type notes name the index, and the other two name a length or a
scale that SQLite does not hold. Nothing on the MySQL side notes a lost length,
because MySQL keeps every length it is given - the losses there are the index
rows, where the length is *added* rather than dropped.

### Parts 5 to 7: the chapter's prose against the cells

```text
  ok   int8             mysql.8.0  bigint
  ok   int8             sqlite.3   integer
  ok   bigserial        mysql.8.0  bigint auto_increment
  ok   bigserial        sqlite.3   integer
  ok   bool             mysql.8.0  tinyint(1)
  ok   bool             sqlite.3   integer
  ok   NUMERIC(12, 2)   mysql.8.0  decimal(12,2)
  ok   NUMERIC(12, 2)   sqlite.3   numeric(12,2)
  ok   varchar(80)      mysql.8.0  varchar(80)
  ok   varchar(80)      sqlite.3   text
  ok   text             mysql.8.0  longtext
  ok   text             sqlite.3   text
  ok   text ix          mysql.8.0  varchar(255)
  ok   text ix          sqlite.3   text
  ok   timestamptz      mysql.8.0  datetime(6)
  ok   timestamptz      sqlite.3   text
  ok   uuid             mysql.8.0  char(36)
  ok   uuid             sqlite.3   text
  ok   inet             mysql.8.0  varchar(43)
  ok   inet             sqlite.3   text
  ok   jsonb            mysql.8.0  json
  ok   jsonb            sqlite.3   text
  ok   numeric          mysql.8.0  refused
  ok   numeric          sqlite.3   numeric
  ok   varchar          mysql.8.0  refused
  ok   varchar          sqlite.3   text
  ok   interval         mysql.8.0  refused
  ok   interval         sqlite.3   text
  ok   timetz           mysql.8.0  refused
  ok   timetz           sqlite.3   text
  ok   int4[]           mysql.8.0  refused
  ok   int4[]           sqlite.3   refused
  ok   tsvector         mysql.8.0  refused
  ok   tsvector         sqlite.3   refused
```

```text
  ok   default nextval('s'::regclass)   on int8         mysql.8.0  refused
  ok   default nextval('s'::regclass)   on int8         sqlite.3   refused
```

```text
  ok   type    jsonb                on -            mysql.5.7 refused                (mysql.8.0 json)
  ok   default current_date         on text         mysql.5.7 refused                (mysql.8.0 (CURRENT_DATE))
  ok   default gen_random_uuid()    on uuid         mysql.5.7 refused                (mysql.8.0 (uuid()))
  ok   default now()                on date         mysql.5.7 refused                (mysql.8.0 (CURRENT_DATE))
  ok   default now()                on timestamptz  mysql.5.7 CURRENT_TIMESTAMP(6)   (mysql.8.0 CURRENT_TIMESTAMP(6))
```

```text
all checks passed: the chapter's table is this matrix, cell for cell
```

Forty-one checks, and the last one earns its line: **`now()` on a timestamp
column is taken by MySQL 5.7 and only the date case is refused.** The chapter
says an expression as a default is refused on MySQL 5 and names three, and a
reader could take that as every expression. The matrix says otherwise -
`CURRENT_TIMESTAMP` on a `datetime` was taken long before 8.0.13, and what
8.0.13 brought is an expression on any other column. The version case in
`postgres-mysql.yaml` is written to match exactly that, which is why its
`now()` rule carries `type: 'date'`.

Two of the three refusals on 5.7 are the same mechanism read twice:
`current_date` as a default and `now()` on a date column both reach MySQL 8 as
`(CURRENT_DATE)`, parenthesised because that is how MySQL spells a default that
is an expression, and both are refused before 8.0.13. The chapter's sentence
that one of them "reads like a constant and is not one" is the finding; the
parentheses in the 8.0 column are how the file says it.

## How to run it

```sh
python3 type_table.py
```

No arguments, no files written, no network. It prints 137 lines and ends in
`all checks passed`. A `FAIL` line is the only thing in this directory worth
acting on: it means the mapping file moved and the chapter's table did not, and
the chapter is then wrong.

To check that the three copies here are still the product's:

```sh
cd schema_guard && cargo test matrix          # the two matrix tests, no database, no feature
diff matrix.yaml schema_guard/src/mappings/matrix.yaml
```

## What it cannot show

- **A cell is not a server.** Both matrix tests end at the mapped schema: a
  cell says what the target's schema *would say*, not that MySQL or SQLite took
  it. The chapter states that limit and this directory inherits it.
  `ex/p2/16-rebuild-and-halt/` is the deploy.
- **Nothing about the four other mapping files beyond their cells.** The matrix
  carries a section for `sqlite` and one for `mysql` too, and part 1 prints
  only PostgreSQL's, because PostgreSQL's is the direction every shipped
  consumer uses. The chapter records that no MySQL or SQLite schema is known to
  have been deployed to PostgreSQL end to end.
- **No timing and no size.** Nothing here measures anything, because nothing
  published measures a cross-engine deploy.
- **The note is not the whole loss.** Part 4 lists the rules that *say* what
  went. A rule with no note can still lose something a reader would want told -
  `uuid` becomes `char(36)` and the type's own checking goes with no note at
  all. The chapter's `uuid`, `inet` row is exactly that case, and it is the one
  place where the chapter's table is more honest than the file.
- **A copy can go stale.** The three YAML files were copied, not linked; the
  `diff` above is how to find out, and no test in either repository checks
  them.

## Source

`schema_guard/src/mappings/matrix.yaml`, copied verbatim, with its header
comment for what a cell holds and what `default_type` and `feature_type` mean.
`schema_guard/src/mappings/postgres-mysql.yaml` and `postgres-sqlite.yaml`,
copied verbatim: the type, default and feature rules part 1 and part 4 read,
the `indexed: true` rules of part 2 with their dated review comments, and the
`versions: - for: mysql.5` case of part 7.

`schema_guard/src/mapping.rs`, the module doc comment for the four actions and
the first-match rule, and its test module for `every_cell_of_the_matrix_holds`
and `every_rule_of_every_mapping_is_reached_by_the_matrix` - how a cell is
checked, including that a refused cell is matched against a refusal naming
`public.t.c: type` or `: default` and a feature cell against the place's own
name. `schema_guard/.github/workflows/ci.yml` for the two feature sets those
tests run under, and `schema_guard/Cargo.toml`'s `[features]` for the mapping
module being behind none of them.

`schema_guard/yaml.md`, *Its source: one database vendor's schema written as
another's*, dated 2026-11-19, for the conversion in the author's own words and
for the six built-in pairs.

Chapter 2.16 for the table these cells stand behind. `ex/p2/16-source-field/`
for the field that decides whether the mapping runs at all,
`ex/p2/16-refusals/` for what a refused cell looks like when a whole schema
carries six of them, and `ex/p2/16-rebuild-and-halt/` for what the two targets
then do with the schema that was accepted.
