---
published: false
---

# 3.12 Declaring levels in the schema - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **A row's clearance is a column, and the schema says which one**
   Settles the chapter's claim: LABAC's row side is not application code and
   not a policy file - it is a `security:` key on a table in the same
   declarative YAML a deploy applies, and a level is an ordinary integer
   column of that table. Backed by `schema_guard/README.md` §"Row access:
   security (2.5.0)", `schema_guard/src/schema.yaml` (the `security` and
   `encrypted` entries of the validated schema), and the four shapes in
   `yt-cluster-lite/tests/labac/schema.yaml`.

2. **`schemaPath` is a path of joins, not a predicate**
   Settles what a path is and what bounds it: `schema.table.column` steps,
   each step's column leading to the next step's table by that table's
   one-column primary key, the last column being the entity; keys are resolved
   from the catalog at deploy and nothing of them is stored. From
   `schema_guard/README.md` §Row access (the
   `orders`/`order_items`/`projects`/`tasks` example) and
   `schema_guard/src/labac_test.rs` (`a_path_of_joins_and_the_alias_a_name`,
   `a_schema_yaml_builds_the_proper_paths`).

3. **The alias is said once, by the table that owns the column**
   Settles the naming discipline: `alias` is signon's resource kind, declared
   by the table whose own column is the entity (defaulting to the column
   name), taken silently by every table whose path reaches it, carried to
   dependents' registry rows and policies when it changes, and refused when a
   second table contradicts it. From `schema_guard/README.md` §Row access and
   the named tests `an_alias_is_the_entitys_across_files`,
   `an_alias_against_its_entitys_in_one_file`
   (`schema_guard/tests/labac_rls.rs`), plus `sge/src/lib.rs`
   `a_schema_files_security_is_deployed`, where `order_items` declared above
   its entity takes the alias `department`.

4. **Levels are named paths beside `dml`**
   Settles the syntax that makes a level a schema artifact: `schemaPath` as a
   map - `dml` the attribute path, every other key a level of the row by name
   (`sal`, the security access level, or any name a schema invents, e.g.
   `review`); a bare list is the short form of `dml` alone, and `dml` may be
   omitted entirely, in which case the table carries no alias and no
   `softDelete`. From `schema_guard/release-notes/2.5.0.md` §New,
   `schema_guard/README.md` §Row access, and the four worked shapes of
   `yt-cluster-lite/tests/labac/schema.yaml` (`projects`, `docs`, `tasks`,
   `notices`).

5. **A level is ANDed with the department, 0 reaches nothing, and no row goes
   in above the writer**
   Settles the semantics the declaration buys, each assertion matched to an
   assertion in a real-server test: the person's level of a name must be >=
   the row's, ANDed with the dml condition; a NULL level counts as 0; a person
   with no level of a name reaches no row of a table that declares it; a row
   whose level path reaches no row is reached by nobody; a level's last column
   must be an integer type, checked by name at deploy before any SQL; and
   INSERT/UPDATE refuse a row made or raised above the writer's level, or
   lowered from above it. From `schema_guard/tests/labac_rls.rs`
   `rows_by_the_users_level` and `schema_guard/src/labac_test.rs`
   `levels_in_the_policies_and_the_registry`.

6. **A hidden parent denies**
   Settles the one consequence a reader will not predict: a row that follows
   its path through another declared table is reached only when that table's
   row is itself readable - including by levels the following table does not
   declare - so `tasks`, which declares no level, is hidden when its project
   is above the reader's `sal`; and the choice `labac.any_id(..) OR <compare>`
   sits inside the path's EXISTS, so even a reader with the action on every
   resource of the alias is denied through a hidden or missing parent. Under
   `Rls` PostgreSQL does this because a table's policies apply to a policy
   that reads it; ytproxy's lsr rewrite reproduces it. From
   `schema_guard/README.md` §Row access,
   `schema_guard/release-notes/2.5.0.md`, `schema_guard/tests/labac_rls.rs`
   `rows_by_the_users_level`, and `yt-cluster-lite/tests/labac/README.md` §What the
   checks show.

7. **The mode belongs to the deploy, not to the table**
   Settles the chapter's sharpest design point and the one that makes the
   declaration portable across the three enforcement places of chapter 11: a
   table has no `rls` key - a YAML that still says one is refused by name -
   and `MigrationOptions::security` (`Off` the default, `Lsr(traversal)`,
   `Rls`) decides for every table of the deploy. sge exposes it as
   `security=lsr|rls` in the cluster's `C sg_migration` row, off unless said,
   a word that is no mode logged as off. Proof that it is the deploy's:
   `yt-cluster-lite/tests/labac/schema.yaml` is one file deployed twice, into
   `app_lsr` under lsr and `app_rls` under rls, and `30_setup.sh` asserts 4
   registered tables with 0 policies in one and 4 forced tables in the other.
   From `schema_guard/README.md`, `sge/README.md` §YT Cluster,
   `sge/release-notes/2.5.0.md`, `yt-cluster-lite/tests/labac/30_setup.sh`.

8. **What the file is checked for before any DDL runs**
   Settles why there are two lsr variants: nothing in the database tests an
   lsr path, so `Lsr(true)` checks the file first - every step a column of a
   table defined in the same file, each hop's table with a one-column primary
   key, a foreign key the YAML declares on the hop's column pointing at the
   next table, aliases unique - before anything is changed; `Lsr(false)`
   leaves those checks out for a schema spread over several files, which is
   sge's case, and the database's registry answers for an entity's alias
   instead. From `schema_guard/README.md` §Row access,
   `schema_guard/src/labac_test.rs` `the_files_checks`,
   `a_levels_path_in_the_files_checks_and_recursion`, and `sge/agent.md` (sge
   reads several schema files, so its lsr is `Lsr(false)`).

9. **What the deploy refuses outright**
   Settles the refusal list as content, not as apology: under `Rls` a path
   whose policy would come back to its own table - a tree, or two tables
   reading each other - is refused, and such a schema deploys under lsr
   instead; a first step naming another schema is refused; a step that is not
   a string is refused rather than dropped, because one step fewer would
   define a different entity; `rls:`, `kind:`, `level:` and `levels:` are
   refused by name; a non-integer level column is named in the error. From
   `schema_guard/src/labac_test.rs` (`a_tree_path_and_the_first_steps_schema`,
   `policies_recurse_through_another_table`,
   `a_step_that_is_no_string_is_refused`, `levels_are_read_and_checked`) and
   `schema_guard/tests/labac_rls.rs` `two_tables_reading_each_other`.

10. **`labac.tables` is the contract the rest of the cluster reads**
    Settles where the declaration lives once deployed and who consumes it: the
    SQL part (schema `labac`, installed once with its own version stamp,
    `labac.ids`, `labac.level`, `labac.any_id`, the registry `labac.tables`
    holding path, alias, entity and the levels as a JSON name-to-path map)
    plus a registry row per table and `GRANT EXECUTE` to the table's grantees;
    the loader reads the declarations back, so a snapshot of a live database
    writes them out again; and ytserv republishes each table's declaration
    into etcd under `schema/cluster:<uuid>/<db>/<schema>/<table>`, which is
    what ytproxy reads covered tables and join keys from. A registry written
    by an older version is still read. From `schema_guard/README.md` §Row
    access, `schema_guard/agent.md` §security,
    `schema_guard/tests/labac_rls.rs` `a_registry_of_an_older_version`,
    `yt-cluster-lite/tests/labac/README.md` §Notes and `30_setup.sh` (the
    `security.schemaPath` assertion on the etcd key).

11. **A template's declaration is each child's own**
    Settles the interaction with the one sge feature that multiplies tables: a
    `template: true` table is never created, a `template: [name]` child
    carries the template's columns, triggers and grants, and the template's
    `security` becomes each child's own - a step naming the template's table
    names the child's, and the children of one template count as one entity
    definition rather than as many under one alias. From `sge/README.md`
    §Schema files and `schema_guard/src/labac_test.rs`
    (`a_templates_children_are_one_definition`,
    `a_templates_path_naming_its_table`).

12. **What the schema never says: the key, the person, the ACL**
    Settles the division of labour, which is the honest answer to "a schema
    artifact": the table declares only where a value is; the person's level
    comes from a signon mapping rule, a `labac_levels` row for one person, or
    an OPA answer; the ACL (`labac_rules`, `labac_resources`, `labac_entries`,
    `labac_actions`) and the action scale - select 1 through ddl 6 - are
    signon's and no part of a table; and the key itself is never in a YAML.
    From `signon/schema_labac.yaml` (the seven tables of the subject side),
    `signon/README.md` §LABAC, and `schema_guard/README.md`'s closing
    paragraph of §Row access.

13. **Declared encryption and label columns: built, not released**
    Settles what the next version of the declaration adds and states its
    status plainly: `encrypted: true` or `encrypted: {versionColumn: ...}`
    makes the column `bytea` whatever its declared `type`, with a CHECK
    refusing a value that is no envelope and a version column beside it for
    rotation; `labelAdmin` grants UPDATE on the row's label columns to
    ytproxy's admin role alone and the other grantees by column. The code is
    in the tree (`schema_guard/src/column.rs` `Encrypted`, `src/schema.yaml`
    §§encrypted/labelAdmin, `src/grant.rs`) and
    `schema_guard/release-notes/2.6.0.md` opens with "Not published yet" -
    built, not in a release. The same note records that labac's SQL part at
    `labac:sql:6` deploys no key. Hands off to chapter 13.

14. **Where the argument fails**
    Concedes the real things: there is no measured cost anywhere in the
    sources for an EXISTS-per-row policy or the lsr rewrite, so this chapter
    prints no performance figure under R3; a level name is a free string on
    both sides and nothing checks a table's `sal` against the names signon
    issues, so a typo yields a table nobody reaches and no error (derived from
    "a user with no level of a name (0) reaches no row",
    `schema_guard/README.md`); the security helpers are the postgres
    feature's, so a declaration means nothing to `sge-sqlite` and `sge-mysql`
    (`sge/release-notes/2.5.1.md`) and no mapping rule covers it cross-vendor
    (`schema_guard/yaml.md` §Its source); and rolling a declaration node by
    node is planned in YT Cluster, not built (`sge/README.md` §YT Cluster),
    while `sge_worker.md` says nothing about the security pass at all.

15. **What follows**
    Hands chapter 13 the encrypted column and the `labac_groups` row that keys
    it (`signon/schema_labac.yaml`, `signon/README.md` §Groups that encrypt
    columns), chapter 14 the filtering ytproxy does over the same registry,
    chapter 19 the `yt-cluster-lite/tests/labac/` end-to-end check that runs the
    file in both modes, and Part 2 the versioning, dump and rolling machinery
    this chapter borrowed and the backward-compatibility rule that governs it
    (`sge/README.md` §YT Cluster warning).

## What no source provides

- No number of any kind. Nothing in any source measures what a level costs:
  not the per-row cost of a policy whose level path is an EXISTS, not the lsr
  rewrite's added latency, not deploy time for a file of declared tables.
  Under R3 the chapter can therefore print no figure, and a reader asking
  "what does this cost" gets no answer from the book.
- No guidance on modelling a level scale. The sources establish `sal`,
  `review` and `enc` and say "any name of the schema's own", but nothing says
  how many levels a schema should have, what they should mean, or how a team
  should pick between a level and an ABAC attribute. A working engineer needs
  that and must be given either practice from outside the project or nothing.
- Level names are unvalidated across the boundary. A table declares `sal`;
  signon issues `sal`. No source describes any check that the names agree, and
  the documented consequence of a mismatch (level 0 reaches no row) is silent.
  The chapter can derive the hazard but cannot cite a check, a warning or a
  lint for it.
- No cross-vendor story. `sge-sqlite` and `sge-mysql` exist and the
  `security=` helpers are explicitly PostgreSQL-only; the cross-vendor mapping
  documentation (`schema_guard/yaml.md`) lists what is mapped, kept or refused
  and does not mention `security` at all. Whether a declaration is dropped,
  refused or silently ignored on a MySQL apply is not stated anywhere.
- No roll story for the security pass. `sge/README.md` places the security
  deploy after the table pass and before the foreign keys, and warns at length
  that a rolling migration runs a mixed schema; nothing anywhere says what a
  mixed schema means for a table that gains or loses a policy mid-roll, which
  is the obvious operational question. `sge_worker.md` - Part 2's main source
  - does not mention `security`, `labac` or `lsr`.
- No published dump round-trip. That a declaration is read back from the
  registry and written out again is stated in `schema_guard/agent.md` and
  asserted in tests, but no user-facing doc or example shows a `--snapshot` of
  a database with declarations, so the chapter must describe the round trip
  without a runnable example until step 3.

## In the contract, in no source read

- The thesis says the level is "carried by Schema Guard" across a cluster. For
  a single database that is Shipped and Tested. For the cluster it is not:
  node-by-node rolling is described in `sge/README.md` as planned in YT
  Cluster, Part 2's own plan row 17 lists the per-node execution loop as not
  built, and the propagation to ytproxy runs through ytserv's etcd schema map
  rather than through sge. The chapter must split the claim into a shipped
  half and a design half rather than assert the whole.
- The plan names `schema_labac.yaml` as a main source for this chapter. It
  does not support the chapter's subject: it is signon's own schema for the
  subject side (rules, levels, subjects, resources, entries, actions, groups),
  not a declaration of a level on an application table. It supports exactly
  one section - the division of labour - and the plan row should say so or
  drop it.
- The plan names `sge` as the source. The declaration is defined, parsed,
  checked and deployed in `schema_guard` (`schema_guard_tokio`), which sge
  embeds; sge contributes the mode flag, the multi-file case and the history.
  A chapter written from `sge/README.md` alone would miss the entire syntax
  and semantics. The plan row needs `schema_guard/README.md` §Row access
  added.
- Nothing supports a claim that the end-to-end LABAC check exercises sge.
  `yt-cluster-lite/tests/labac/30_setup.sh` deploys through its own `labac-host
  deploy ... lsr|rls`, built on `schema_guard_tokio` 2.5 directly. sge's own
  path is covered separately, by `a_schema_files_security_is_deployed` in
  `sge/src/lib.rs` against a throwaway server. The chapter must not merge the
  two into one end-to-end claim.
- Nothing supports an audit claim for the declaration. Who changed a table's
  `security`, when, and under which approval is not recorded by anything in
  these sources beyond the ordinary `sge_history` row for the file. Chapter
  18's audit record does not reach the declaration, and this chapter should
  not imply it does.

## On the sources

Sources read in full or in the relevant part: schema_guard/README.md (§"Row
access: security (2.5.0)", lines ~121-215, the chapter's spine),
schema_guard/release-notes/2.5.0.md and 2.6.0.md, schema_guard/src/schema.yaml
(§§security, encrypted, labelAdmin), schema_guard/src/column.rs (Encrypted,
ENVELOPE_HEX), schema_guard/src/grant.rs, schema_guard/tests/labac_rls.rs (646
lines, 9 real-server tests), schema_guard/src/labac_test.rs (804 lines, test
doc comments read in full), schema_guard/agent.md §security,
schema_guard/yaml.md, schema_guard/version.md; sge/README.md (full, esp.
§§Schema files, YT Cluster, GitHub Actions), sge/release-notes/2.5.0.md and
2.5.1.md, sge/agent.md, sge/src/lib.rs (a_schema_files_security_is_deployed),
sge/version.md; signon/schema_labac.yaml (full), signon/README.md §§LABAC,
Groups that encrypt columns; yt-cluster-lite/tests/labac/README.md (full),
schema.yaml (full), 30_setup.sh; yt-cluster/arch1_22.md §6 and the Levels/Mode
records; yt-cluster/secrets.md (targeted); vkrinitsyn.github.io/yt/pillars.md
(18, 19, 20); house style from cap/p1/16-consistency-as-configuration.md
(headings) and cap/p4/01-the-glue-moved-into-the-database.md (read in full).
PLAN CORRECTION NEEDED (R4). The plan's disclosure table does not list
`schema_guard`, which is where this chapter's primary source lives. It is
public: MIT (sge/README.md §License states "MIT, as Schema Guard is"),
published on crates.io as `schema_guard`, and `sge/README.md` links
github.com/vkrinitsyn/schema_guard. Treating it as quotable with attribution
is right, but the plan should say so rather than leave it to inference. Two
cautions inside it: the test files carry dated `[review YYYY-MM-DD]` comments
and `agent.md` carries dated owner attributions - those are internal-style
decision logs even in a public repo, so the chapter cites behaviour and test
names, not the deliberation.  STATUS SPLIT, to be carried in the sentences.
Shipped and Tested (schema_guard_tokio 2.5.0, published 2026-11-22): the
`security` declaration, named level paths, the three modes, the file checks,
the registry, the policies, the alias carry, the refusals; 219 tests pass, 15
on a real PostgreSQL, 9 of the policies. Tested through sge:
`security=lsr|rls` in `sg_migration`, including `schema_transaction=table`, by
`a_schema_files_security_is_deployed`. Tested end to end against an identity
provider: `yt-cluster-lite/tests/labac/run_all.sh`, one file in both modes,
FerrisKey 0.10.0, built on signon 1.1 and schema_guard_tokio 2.5 from
crates.io. Built but not in a release (schema_guard_tokio 2.6.0, "Not
published yet"): declared encrypted columns, `labelAdmin`, and the keyless
`labac:sql:6` SQL part. Design, not built: node-by-node rolling of the
declaration, and (per arch1_22.md) the approval scale for flows with etcd,
rppd and signon.  R4 BOUNDARIES OBSERVED. `yt-cluster/arch1_22.md` is
internal: its §6 and the Levels and Mode records are dated decision logs with
owner attributions, used here for understanding only - every behavioural claim
above is also carried by `schema_guard/README.md`, a release note, or a named
test, which is what the chapter will cite. `yt-cluster/secrets.md` §Findings
is mechanisms-only: it records V1 (the labac key formerly copied in plain into
`labac.key` of every database) as fixed 2026-11-26, and this chapter takes
from it only the forward-looking mechanism - that labac's SQL part at
`labac:sql:6` deploys no key and a session's identity is locked by the
extension's session lock instead. The weakness is not published. `signon` is
internal: the chapter describes its shipped behaviour and quotes
`schema_labac.yaml`'s column descriptions as structure, not as a decision log.
No key, certificate or credential was read.  ONE SOURCE NOT FOUND where the
plan implies it. `sge_worker.md` - Part 2's main source and the natural place
for the rolling story - contains no match for `security`, `labac`, `lsr` or
`rls`. That is the single real hole behind this chapter's "carried by Schema
Guard" thesis and is listed in both gaps and unsupported.  ADEQUACY NOTE. The
plan rates Part 3's sources "thin" overall. This chapter is the exception and
should be planned as one: roughly 20 K of directly on-topic prose plus ~1,450
lines of densely documented tests and a complete four-shape worked schema,
against a part whose other chapters lean on standards background. 27 K is a
measured projection, not a target: the section skeleton above has a cited
source for every line, and the two closing sections concede the four things no
source covers.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Допуск строки - это столбец, и схема указывает какой
2. `schemaPath` - путь по соединениям, а не предикат
3. Псевдоним объявляется один раз - таблицей, которой принадлежит столбец
4. Уровни - именованные пути рядом с `dml`
5. Уровень складывается с отделом по И, нуль не достаёт ничего, и строка не
   записывается выше пишущего
6. Скрытый родитель запрещает
7. Режим принадлежит развёртыванию, а не таблице
8. Что проверяется в файле до первой DDL
9. Что развёртывание отклоняет сразу
10. `labac.tables` - контракт, который читает остальной кластер
11. Декларация шаблона принадлежит каждому потомку
12. Чего схема не говорит никогда: ключ, человек, список доступа
13. Объявленное шифрование и столбцы меток: собрано, но не выпущено
14. Где рассуждение не работает
15. Что дальше
