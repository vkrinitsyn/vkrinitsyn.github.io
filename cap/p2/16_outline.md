---
published: false
---

# 2.16 One schema, several engines - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **One YAML file is portable in form, not in content**
   Settles the premise the rest of the chapter corrects: chapter 04's
   declarative schema is one vendor-neutral file in shape, but every schema
   written by hand is PostgreSQL's and says so by omission - portability is a
   conversion performed at apply time, not a property of the format. Backed by
   schema_guard/yaml.md §'Its source: one database vendor's schema written as
   another's' and schema_guard/README.md §'Features: a database each'.

2. **`source: vendor.version` is the entire portability contract**
   Settles what the reader has to write: one top-level field beside
   `database:` (`postgres.16`, `mysql.8.0`, `sqlite`), absent meaning
   PostgreSQL's, written automatically by sge's `--snapshot`; versions compare
   part by part so a newer server takes an older case's rules by backward
   compatibility. Backed by schema_guard/yaml.md lines 20-26 and the `Source`,
   `version_parts` and `cmp_versions` code plus the module header of
   schema_guard/src/mapping.rs.

3. **The conversion runs for the target alone, and never for a schema's own
   vendor**
   Settles the rule that keeps this from being a translation layer: a
   PostgreSQL dump applied to PostgreSQL is applied as it is, nothing mapped,
   and the same vendor maps nothing - asserted in the docs and checked by a
   test that every sample is unchanged for its own vendor with no notes.
   Backed by schema_guard/yaml.md, mapping.rs's header, and
   schema_guard/tests/sqlite_samples.rs::every_sample_is_a_postgres_schema_and_left_as_it_is_for_postgres.

4. **A mapping is six data files, and anything they do not name is refused**
   Settles the mechanism and its fail-closed default: one file per ordered
   vendor pair (`postgres-mysql`, `postgres-sqlite`, `sqlite-postgres`,
   `sqlite-mysql`, `mysql-postgres`, `mysql-sqlite`), each with `default`
   rules and `versions` cases, three rule kinds (types, defaults, features)
   and four actions (`to` with `$1` groups, `keep`, `drop`, `refuse`), first
   match deciding - and every refusal listed at once before a single statement
   runs. Backed by schema_guard/src/mappings/ (the six files) and mapping.rs's
   header.

5. **Three kinds of type: carried, narrowed, refused**
   Settles the type story as a table a reader can use: carried
   (`int8`→`bigint`, `jsonb`→`json` on MySQL 8), narrowed with the loss named
   (`text`→`longtext` but an indexed `text`→`varchar(255)` because MySQL
   indexes no longtext; `timestamptz`→`datetime(6)` with the zone gone;
   `uuid`→`char(36)`; every date and time to `text` on SQLite, which keeps no
   length), and refused (arrays, `interval` and `timetz` to MySQL, `numeric`
   or `varchar` with no precision or length, a `bpchar` whose length the
   snapshot dropped, `tsvector`, `geometry`, a `nextval` default,
   `gen_random_uuid()` to SQLite, `json` before MySQL 5.7.8). Backed by
   src/mappings/postgres-mysql.yaml, postgres-sqlite.yaml and
   src/mappings/matrix.yaml.

6. **Indexes, triggers, grants and owners are kept, dropped or refused - never
   guessed**
   Settles the non-type half of a schema: `btree` kept everywhere, `USING
   HASH` dropped for MySQL because InnoDB builds a b-tree anyway and refused
   for SQLite, `gin`/`gist`/`brin`/`spgist` refused; `concurrently`, `nulls`
   and `collate` dropped; partitions refused on both targets; triggers, grants
   and owners dropped with each one said, since their bodies and principals
   are PostgreSQL's own. Backed by the `features` blocks of
   src/mappings/postgres-mysql.yaml and postgres-sqlite.yaml, cross-checked
   against matrix.yaml's feature rows.

7. **Custom SQL does not cross a vendor boundary; three keywords do**
   Settles the price of chapter 07's escape hatch: the `sql` of a table,
   column, index or foreign key and a table's `constraint` are left out on a
   cross-vendor apply, each one reported, while a column's `sql` of keywords
   every vendor reads alike is converted into the schema's own fields instead
   - `UNIQUE` to an index's `unique: true` named `<table>_<column>_key`, `NOT
   NULL`/`NULL` to `nullable`, `PRIMARY KEY` to `primaryKey`. Backed by
   schema_guard/yaml.md §'Custom SQL is ignored on a cross-vendor apply' and
   mapping.rs's header.

8. **Dictionary rows cross exactly as written, which is where the mapping
   stops helping**
   Settles the one place the conversion declines: `table.data` and
   `table.data_file` are `keep` with the explicit note that PostgreSQL's
   literals are not converted, so chapter 08's CSV and inline rows arrive with
   `t`, `f` and `'{...}'` intact even though a boolean column *default* of
   `0`/`1` is converted. Backed by the `table.data` and `table.data_file`
   rules in both postgres-* mapping files and their rows in matrix.yaml.

9. **The matrix file is the test, and a rule no row reaches fails the build**
   Settles why these mappings can be trusted more than a hand-written table:
   src/mappings/matrix.yaml holds a section per source vendor and a row per
   type, default and feature with a column per target version, and
   mapping.rs's unit tests check every cell and additionally that every rule
   in every mapping file is reached by some row - a rule added without a
   matrix row fails the tests. Backed by matrix.yaml's header and the tests
   `every_cell_of_the_matrix_holds` and
   `every_rule_of_every_mapping_is_reached_by_the_matrix` in src/mapping.rs,
   which are not behind a database feature and so run in CI.

10. **SQLite rebuilds the table; MySQL cannot roll a migration back**
    Settles that one declaration does not buy one set of guarantees: on SQLite
    what `ALTER TABLE` cannot do is done by SQLite's own table rebuild in one
    transaction with foreign keys checked before the commit and nothing
    dropped, while MySQL commits each DDL statement by itself, so the whole
    run is planned and every refusal found before the first statement, and a
    failure reports how many statements already ran; a narrower type needs
    `with_size_cut` on both, as on PostgreSQL. Backed by the module headers of
    schema_guard/src/sqlite.rs and src/mysql.rs, schema_guard/README.md
    §Features, and
    tests/mysql_samples.rs::a_change_is_made_in_place_and_a_refusal_runs_nothing.

11. **One binary per engine, one history table, the same file order**
    Settles the operator surface: `sge-sqlite` and `sge-mysql` since 2.4.0
    apply a directory in sge's order, each file once, into the same
    `sge_history` - `S<version>__name.yaml` schemas through the driver
    (another vendor's mapped for the target first), `V` scripts once and `R`
    again when changed, both by the database's own client (`sqlite3`, `mysql`)
    - with `--plan` and `--snapshot FILE` writing the schema back with its
    `source`; the history table's own definition is itself a YAML schema
    mapped to the target, and the `dbinvent/sge` image carries both binaries
    but neither client. Backed by sge/README.md §'sge-sqlite and sge-mysql'
    and the module header of sge/src/xdb.rs.

12. **The first consumer is a leaf node deploying the cluster's PostgreSQL
    schema into its own engine**
    Settles what the mapping is actually for in this system: a lite node
    points its `migrate` setting (or `yt_migrate(dir)` in the SQLite
    extension, or `migrate_dir` on Turso and MySQL) at a directory of sge's
    files, maps the cluster's PostgreSQL schemas for its own database, records
    each file with its MD5 in `yt_migrations`, keeps each column's PostgreSQL
    type id in `yt_columns` so a value goes up with the type the cluster has,
    names a cluster table `s.t` locally, and sets up capture on each table
    with a primary key - a table with none is reported, not synced. Backed by
    yt-cluster-lite/yt-core/src/migrate.rs's module header, yt-core/README.md
    §§'Migrate, then sync' and 'Beside MySQL: yt-lite-mysql', and
    yt-sqlite/README.md's `yt_migrate` row.

13. **One schema is not one rollout: no cluster roll, no DDL hook, no second
    writer**
    Settles the boundary against chapters 13 and 14: a lite node has no
    cluster-level sge, so the application owns its schema and must run the
    migration or `yt_setup` again after a change; SQLite has no DDL hook and
    no `TRUNCATE`, so nothing detects a schema change for you; and the node is
    a leaf with one writing az per table, so the mixed-schema problem chapter
    12 prices never arises there because there is no second writer to be mixed
    with. Backed by an internal note and
    yt-core/README.md §Limits.

14. **Where the argument fails**
    Concedes, from the sources' own words: the schema is one declaration but
    the `.sql` scripts are not - each runs in its own dialect by its own
    client and nothing maps them; schema_guard's CI matrix runs only the
    default and `slog` feature sets, and both `sqlite_samples` and
    `mysql_samples` carry `required-features`, so the SQLite end-to-end
    samples (which need no server, in-memory turso) and the live MySQL tests
    are not run in CI, the live MySQL ones additionally being `#[ignore]`
    behind `SG_MYSQL_URL` and recorded only as 'tried on a live MySQL 8.0';
    sge's remaining options on the new binaries - config file, data files,
    compare, digest, git and zip sources - plus their image and rpm builds are
    listed as 'Left'; `sge-oracle` exists in the TODO only; a snapshot round
    trip loses more than any mapping does (name, type and primary key only, no
    indexes, constraints or custom SQL); and there is no measurement of any
    kind, so R3 has nothing to attach conditions to. Backed by sge/TODO.md,
    sge/README.md §'Schema snapshot restriction notice' and §'Schema/Table
    deploy by definition restriction notice',
    schema_guard/.github/workflows/ci.yml, schema_guard/Cargo.toml's
    `[[test]]` entries, and the `#[ignore]` attributes in
    tests/mysql_samples.rs.

15. **What follows**
    Hands over to chapter 17, which separates what the migration path has
    verified against a live PostgreSQL 18 from the per-node execution loop and
    secret store that are not wired, and points sideways to Part 4 chapters 13
    to 15, which own the engine choice and the hybrid topology this chapter
    deliberately does not re-argue. Backed by the plan's Part 2 row 17 and
    Part 4 rows 13-15 in cap/PLAN.md.

## What no source provides

- No measurement of any kind exists for cross-vendor schema work: no timing,
  no schema size, no comparison of a migration's cost on the three engines. R3
  cannot be satisfied because there is no number to carry conditions, so the
  whole chapter is mechanism and status with no figures.
- No public test document in yt-cluster-lite/tests/ covers a cross-vendor deploy.
  The only evidence is crate-level tests in schema_guard and yt-cluster-lite,
  two of which the CI matrix does not enable; the book's usual 'covered by a
  named public check' tag is therefore unavailable for most of this chapter.
- The reverse directions are mapped but not exercised end to end.
  src/mappings/ holds `mysql-postgres`, `sqlite-postgres`, `sqlite-mysql` and
  `mysql-sqlite`, and matrix.yaml covers their cells, but tests/ carries
  PostgreSQL-source samples only - no source shows a MySQL or SQLite schema
  actually deployed to PostgreSQL.
- Nothing describes the workflow a team uses to keep one declaration honest
  across three engines over time: no review discipline, no rule about which
  vendor the canonical file is written for, no account of what happens when a
  target-only refusal is discovered after the schema is already in production
  on another engine.
- Oracle is named as `sge-oracle` in sge/TODO.md with one fact about it (it
  ships none of Oracle's software; Instant Client and sqlplus/SQLcl are the
  user's, checked at start). There is no mapping file, no type list and no
  design, so the chapter can state that it is not built and nothing more.
- The versions actually exercised are only those the files name -
  `postgres.16`, `mysql.8.0`, `mysql.5.7`, `sqlite.3` in matrix.yaml, with
  version cases for `mysql.5` and `mysql.8` alone. No source says which server
  versions were run against, or how the `cmp_versions` backward-compatibility
  rule behaves for a version nobody has tried (`mysql.4` is documented as
  matching no case).
- No source describes what an operator sees: the exact text of a refusal list,
  a `--plan` output on a mapped schema, or the 'notes' a drop or a left-out
  custom SQL produces. The `Report`/`notes` structures exist in code but no
  document or test output shows them, so the chapter cannot print a real
  refusal the way Part 1 printed real SQL states.

## In the contract, in no source read

- The plan row's two named sources do not support the chapter. an internal note is
  an analysis of SQLite/Turso as a *host for a cluster node* - hooks, virtual
  tables, a closed `cdylib`, the engine choice - and contains nothing about
  one declaration deployed to several engines; its only type content is the
  four-row wire subset (`INTEGER`/`REAL`/`TEXT`/`BLOB` to
  `int8`/`float8`/`text`/`bytea`, §8.6), which is what the replication wire
  carries, not a schema mapping. an internal note carries one line about
  `yt-lite-mysql` and the clause 'the schema migrated from the cluster's
  PostgreSQL first', plus the limits. The chapter as contracted has to be
  written from `schema_guard/yaml.md`, `schema_guard/src/mappings/*`,
  `schema_guard/README.md`, `sge/README.md` + `src/xdb.rs` + `TODO.md`, and
  `yt-cluster-lite/**`; the plan's Main sources column should be corrected
  rather than the chapter widened to fit it.
- 'PostgreSQL, MySQL, SQLite from one declaration' holds for the YAML schema
  only, not for a migration. The `V<version>__name.sql` and `R__name.sql`
  scripts are run by each database's own client in that database's own
  dialect, and no source claims anything maps them. A reader could take the
  thesis as covering a whole migration directory; the sources do not.
- Nothing supports a claim that one declaration yields the same guarantees on
  all three engines. MySQL commits each DDL statement by itself (so a failed
  run leaves part of the change in place, with only a count of what ran),
  SQLite's rebuild is one transaction, and PostgreSQL's is sge's transactional
  deploy - and no source compares the three outcomes or says what an operator
  should do after a half-applied MySQL run.
- an internal note cannot be cited as current. an internal note records that its
  sections 3, 5, 6 and 8.4 are wrong and 'not yet corrected there' - Turso
  refuses a trigger's write to a virtual table, and SQL `load_extension()` is
  off by default - and that §§8.0, 8.1, 8.4, 8.5 and 9.3 were replaced by the
  yt-lite plan. Only §§9.1 and 9.2, the engine choice, are marked still valid,
  and those belong to Part 4 chapter 13.
- No source supports a cross-engine story for chapter 13's rolling migration
  or chapter 15's rppd schema-version requirements. The roll is PostgreSQL's
  alone (internal code), and an internal note lists 'no
  cluster-level sge' as a limit of the lite form, so the chapter must not
  imply that the node-by-node roll travels with the schema.

## On the sources

PLAN.md read: §4 'Part 2 - SGE: schema in a cluster' (line 798), the author's
verbatim outline (the bullet 'hybrid approach - same schema for different DB:
Postgres, MySQL and SQLite' is this chapter's), and row 16: thesis
'PostgreSQL, MySQL, SQLite from one declaration, and the honest limits of
that', sources an internal note, an internal note'. Part annotation read at
cap/p2/00-part.md ('One declaration against PostgreSQL, MySQL and SQLite, with
the limits of that stated rather than implied'). House style absorbed from
cap/p1/16-consistency-as-configuration.md (29.9 K, 14 H2) and
cap/p4/01-the-glue-moved-into-the-database.md (15.8 K, 11 H2), whose job -
publish each subsystem's own contract rather than let Part 1's guarantees
travel - is the same job this chapter does for the schema. Russian titles
modelled on cap/ru/p1/16-consistency-as-configuration.md.  BOTH NAMED SOURCES
EXIST AND WERE READ IN FULL: an internal note (44,749 bytes, 766 lines,
dated 'Analysis only, 2026-11-12. No code written.') and an internal note
(44,825 bytes, 721 lines, a plan of 2026-11-12 with an 'Applied (2026-11-13)'
section). Neither is about schema portability; see `unsupported`. From
an internal note this chapter uses only: line 30-32 (`yt-lite-mysql`, yt-core
feature `mysql`, 2026-11-19, 'the schema migrated from the cluster's
PostgreSQL first'), §6.1/§6.2 (leaf only, one writing az per table, 'No
cluster-level sge'), §8.1 (no DDL hook, no TRUNCATE), §15 (what in an internal note
is superseded or wrong), §16.4 ('One schema name (embedded)': SQLite has no
schemas, so two tables of the same name in different schemas above cannot both
come down).  THE ACTUAL GROUND TRUTH, all read: schema_guard/yaml.md (3,202
bytes; §'Its source', the `source` field, the six built-in pairs, the
custom-SQL rule, owner-dated 2026-11-19); schema_guard/README.md (16,422
bytes; §'Features: a database each', the `mysql` and `sqlite`/`sqlite-core`
paragraphs); schema_guard/src/mapping.rs (1,108 lines; module header is the
normative description, plus `Source`, `cmp_versions`, `Action`, and the tests
at :989 and :1066); all seven files in schema_guard/src/mappings/ -
matrix.yaml (14,498 bytes), postgres-mysql.yaml, postgres-sqlite.yaml,
mysql-postgres.yaml, mysql-sqlite.yaml, sqlite-postgres.yaml,
sqlite-mysql.yaml; the module headers of src/sqlite.rs (1,277 lines) and
src/mysql.rs (518 lines); tests/sqlite_samples.rs and tests/mysql_samples.rs;
Cargo.toml's `[features]` and `[[test]]` blocks; release-notes/2.4.0.md and
2.4.2.md; .github/workflows/ci.yml. sge/README.md (22,832 bytes; §'sge-sqlite
and sge-mysql', §'Schema files', the two restriction notices), sge/src/xdb.rs
header, sge/Cargo.toml `[[bin]]` entries, sge/TODO.md (the 2026-11-17/18/19
owner items, the 'Left:' list, `sge-oracle`). yt-cluster-lite/ - README.md,
yt-core/README.md (16,343 bytes; §§'Migrate, then sync', 'Beside MySQL:
yt-lite-mysql', 'Inside an application: Turso', 'Limits'),
yt-core/src/migrate.rs header (owner, 2026-11-19: 'yt-lite supports sge 2.4,
cross db migrate and cluster sync'), yt-sqlite/README.md (`yt_migrate(dir)`,
feature `lite-migrate`), the yt-core/src listing (main_mysql.rs, mysql.rs,
migrate.rs, turso.rs, lite.rs) and yt-core/tests listing.  STATUS FACTS
ESTABLISHED FOR R2, each from a file rather than inference. Shipped: the six
mappings and the `source` field (schema_guard_tokio 2.4.0, 2026-11-19);
`sqlite-core` (2.4.2); `sge-sqlite` and `sge-mysql` binaries (2.4.0,
sge/src/xdb.rs, `required-features = ["cli", "sqlite"|"mysql"]`); the lite
node's `migrate_dir`/`yt_migrate` and `yt_migrations`/`yt_columns`. Tested in
CI: the mapping itself - `pub mod mapping;` in src/lib.rs is not
feature-gated, so `every_cell_of_the_matrix_holds` and
`every_rule_of_every_mapping_is_reached_by_the_matrix` run under both matrix
entries. NOT in CI: ci.yml's matrix is `features: ["", "--features slog"]`,
while Cargo.toml gives `sqlite_samples` `required-features = ["sqlite"]` and
`mysql_samples` `required-features = ["mysql"]` - so the SQLite end-to-end
samples test (in-memory turso, needs no server) and every MySQL test are
compiled only when someone asks. The live MySQL tests additionally carry
`#[ignore = "needs a MySQL server: SG_MYSQL_URL=..."]`; sge/TODO.md records
MySQL as 'tried on a live MySQL 8.0'. Not built: `sge-oracle`; sge's config
file, data files, compare, digest, git and zip sources on the two new
binaries; their image and rpm builds ('run once on lab10'). Design/plan only:
everything in an internal note, and the parts of an internal note outside its 'Applied'
section.  Two plan defects worth reporting to the author beyond this chapter's
row: (1) PLAN.md line 739 (Part 4 row 15, 'Hybrid clusters: PostgreSQL, MySQL,
SQLite') cites 'Part 2 ch. 15', but Part 2 ch. 15 is 'Server functions and
schema version requirements' - the cross-reference almost certainly means Part
4 ch. 16, this chapter. (2) Part 4 rows 13-15 own the engine choice (an internal note-9.2), the lite node as a leaf az and the hybrid topology; this skeleton
deliberately leaves all three to them and keeps to the schema, so the two
parts do not argue the same material twice.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Один YAML-файл переносим по форме, а не по содержанию
2. `source: вендор.версия` - и есть весь контракт переносимости
3. Преобразование выполняется только под цель и никогда - для своей же СУБД
4. Отображение - шесть файлов данных, и всё, чего в них нет, отвергается
5. Типы делятся на три разряда: переносимые, суженные и отвергнутые
6. Индексы, триггеры, права и владельцы сохраняются, отбрасываются или
   отвергаются - но не угадываются
7. Свой SQL через границу вендора не переходит - переходят три ключевых слова
8. Строки словарей переходят как написаны - здесь отображение перестаёт
   помогать
9. Матрица и есть тест: правило, до которого не доходит ни одна строка, валит
   сборку
10. SQLite пересобирает таблицу, а MySQL не умеет откатить миграцию
11. По бинарнику на СУБД, одна таблица истории, тот же порядок файлов
12. Первый потребитель - листовой узел, разворачивающий у себя схему кластера
    на PostgreSQL
13. Одна схема - не одна раскатка: ни обхода узлов, ни перехвата DDL, ни
    второго писателя
14. Где довод не работает
15. Что дальше
