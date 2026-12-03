---
published: false
---

# 2.06 Table templates and custom SQL in a schema - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 25 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A template is a table that is never created**
   Unchanged. `template: true` makes a parse-time construct, not a database
   object: skipped by table deploy and by FK deploy
   (`schema_guard/src/schema.rs:120,167`, `is_template()` at
   `src/table.rs:1147`), left out of the Apache Superset bundle
   (`schema_guard/README.md` §Apache Superset datasets, `src/lib.rs:332`),
   skipped equally on MySQL (`src/mysql.rs:325`) and SQLite
   (`tests/sqlite_samples.rs:65-84`); named in prose only by `sge/README.md`
   §Schema files and `schema_guard/agent.md` §YAML in short. Shipped and
   unit-tested.

2. **What a template hands down, in what order, and what it keeps back**
   Unchanged. Field-by-field from `Table::merge_from`
   (`schema_guard/src/table.rs:1153-1219`): columns and triggers
   template-first with the child overriding by name, grants appended without
   dedupe, owner/description/`sql`/`constraint` inherited only when the child
   set none, indexes riding the inherited columns; a list of templates applies
   in list order and the child wins over all (`src/schema.rs:226-230`, worked
   in `schema_guard/tests/example_template.yaml`); `data`, `data_file`,
   `partition_by` and `transaction` are not merged - derived from the
   omission, documented nowhere.

3. **Templates do not nest, and do not cross a file**
   Unchanged. The `template` key is a boolean *or* a list and never both
   (`schema_guard/src/table.rs:353-363`, validator `oneOf` at
   `src/schema.yaml:312-320`), so chaining is impossible by the format;
   resolution runs over one parsed document (`src/lib.rs:366-374`) and sge
   parses each `S` file alone (`sge/src/dbm_files.rs:183-193`), so
   `schema.table` crosses schemas but never files; two coded refusals, SG-E032
   and SG-E033 (`schema_guard/locales/schema.yml`, raised at
   `src/schema.rs:213-222`).

4. **One declaration for many children: templates and row security**
   Unchanged, and still the one place a template buys what copy-pasted columns
   would not: `Security::of_child` rewrites the path step naming the
   template's table to the child's (`schema_guard/src/table.rs:1213-1218`),
   the children count as one definition for alias uniqueness, and a path from
   an outside table *to* a template is refused
   (`schema_guard/src/labac_test.rs:393-495`; stated in
   `schema_guard/README.md` §Row access).

5. **Status: the only worked template example did not parse until November**
   Unchanged and reinforced: none of sge's sixteen example directories uses
   `template:`, the only worked example is
   `schema_guard/tests/example_template.yaml` whose own comment records that
   it did not parse until 2026-11-19, coverage is parse- and link-level
   (`src/labac_test.rs`, `src/schema.rs`) - and the seven new articles add
   nothing here, since none of `cap/p4old/0*.md` contains the word template or
   шаблон at all. Shipped and unit-tested, not measured.

6. **Where custom SQL may be written in a declaration**
   Unchanged. The field list and what each lands in - a table's `sql` suffix
   and `constraint`, a column's `sql`, an FK's `sql`, the index fields, a
   trigger's `event`/`when`/`proc` (`schema_guard/README.md` §Merging YAML
   defined schema, `schema_guard/yaml.md` §Support plain SQL,
   `schema_guard/agent.md` §What it generates) - worked in
   `sge/examples/sql-and-yaml/S1_0__schema.yaml`; the new article's own
   `S1_0__schema.yaml` listing
   (`cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Примеры скриптов)
   shows the same trigger slot in the author's hand.

7. **Custom SQL is applied once and never compared again**
   Unchanged. Three sources from three directions - a changed `sql` suffix
   changes nothing because it is used only at object creation
   (`schema_guard/agent.md` trap 10, `schema_guard/yaml.md` NOTE); adding
   `sql` or `constraint` to an existing column or table produces no ALTER, FK
   excepted (`sge/README.md` §Schema/Table deploy by definition restriction
   notice); a snapshot writes back no constraint and no special SQL, and since
   2.6.0 it does write each column's index and opens with its mark
   (`sge/README.md` §Schema snapshot restriction notice) - so custom SQL is
   write-once and undiffable, and drift in it can never be detected.

8. **`--` cuts a value, and an identifier is truncated rather than refused**
   Unchanged, and `p2/00_outline.md` confirms these mechanics are 2.06's
   against 2.03 and 2.05: `utils::as_esc` drops everything from the first `--`
   outside a quoted text, honouring `'...'`, `"..."` and `$tag$...$tag$`
   (`schema_guard/src/utils.rs:16-59`; agent.md trap 1, `description` exempt
   since 2.3.1), while `safe_sql_name` truncates an identifier at the first
   space, dot, semicolon, newline or tab rather than refusing
   (`src/utils.rs:138-146`) - agent.md trap 9 is the sentence to end on.

9. **On another vendor, custom SQL is dropped, and each omission is named**
   Unchanged. `schema_guard/yaml.md` §Its source: conversion happens only on
   apply to a different vendor, a table's/column's/index's/FK's `sql` and a
   table's `constraint` are left out with each omission said, while a column's
   `sql` of universal keywords is converted into the schema's own fields
   (`UNIQUE` → a unique index `<table>_<column>_key`, `NOT NULL`/`NULL` →
   `nullable`, `PRIMARY KEY` → `primaryKey`); six built-in mappings
   (`schema_guard/src/mappings/`), everything unmapped refused before any
   statement runs.

10. **Two letters are this chapter's: P before, A after**
    NARROWED - `p2/00_outline.md` gives 2.02 the five-letter table and the
    version-is-the-outer-loop order, and 2.06 'only the A/P escape hatch', so
    the baseline's section 11 is handed over with the author's own table
    (`cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Порядок
    выполнения, with figure `p4old/img/2-2.png`) cited there, not here; what
    stays is what P and A buy - `sge/examples/sql-and-yaml/P1_0__sp.sql`
    creating `set_updated_at()` and `CREATE EXTENSION "uuid-ossp"` that the
    YAML beside it then depends on (the author's own `P1__prepare.sql` is the
    same shape), and `sge/examples/sp/after.sql` using `\echo` and `\sf` as
    ordinary content - plus the dispatch on the first byte and the silent `_
    =>` that ignores an unknown letter with no message
    (`sge/src/dbm_files.rs:236-262`).

11. **The trade: a client binary for the whole of psql**
    NEW, and the article's main gain - the author states the trade himself:
    every SQL script is executed by calling the PostgreSQL client, so psql is
    mandatory, and in exchange the whole of psql's syntax is supported
    (`cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Full psql support)
    - a **design position**, not a measurement; the repository states both
    halves separately, `sge/README.md` §Key features 'use psql client for
    script execution, include native psql script support' and §Limitations
    'Postgres DB only, psql client required', and gives the second reason at
    §Git ('for the same reason it shells out to `psql`: the operator's
    existing credentials just work … no second authentication model'); the
    invocation is `psql -X -v ON_ERROR_STOP=1 -f <file>` with cwd `source_dir`
    and credentials and TLS as libpq environment, `PGAPPNAME` on a cluster
    (`sge/src/dbm_log.rs:352-405`), and the script therefore runs on psql's
    own connection, not the one the YAML deploy and the history row use.

12. **One transaction per file, and what it costs to give it up**
    REVISED by the article's second gain. Every file gets `-1`, so a failed
    script leaves nothing behind and the failure is written to the history row
    (`sge/src/dbm_log.rs:387-390`, `:422-440`; `ok` and `msg` in
    `sge/src/hl_table.yaml`); only a **V** file may opt out, by the config key
    `version_transaction` (values `single`/`statement`,
    `sge/src/i18n/en_clc.yaml:233-241`) or by a `--single-transaction=false`
    marker in a comment line, and the key when set wins over the marker
    (`dbm_log.rs:379-386`, `find_single_transaction` at `:577-628`).
    Correction the chapter makes while citing it: the article says the marker
    goes 'in the first line of the SQL file', and
    `sge/examples/simple/V1_1__sample_ddl.sql` puts it on line **2** - the
    scanner reads comment lines whose first two non-blank characters are `--`,
    and in fact never stops at the first SQL line, so a marker in a later
    comment is still honoured (verified against a faithful port of
    `find_single_transaction`), which the code's own doc comment at
    `dbm_log.rs:1003-1005` overstates. The cost no repository source states is
    the article's: without the transaction, a re-run starts again at the
    file's first line and 'may break even earlier than last time', because
    what ran before the failure stayed committed - hence the author's rule to
    write re-runnable SQL (`IF NOT EXISTS`) beside the marker. The retry that
    makes this bite is shipped and unit-tested (`sge/src/xdb.rs:144-150`,
    `src/xdb_test.rs:57` 'a failed one runs again'; the PostgreSQL side reads
    only `and ok` rows, `dbm_log.rs:144`). One clause for the YAML side's own
    switch - `transaction:` on a table plus `--schema_transaction table`,
    which the article states in the same breath and which
    `schema_guard/agent.md` trap 8 says schema_guard parses and does not act
    on - then forward. Derived, and the single documented route to `CREATE
    INDEX CONCURRENTLY`, since `concurrently: true` always fails inside
    `migrate`'s transaction (`schema_guard/agent.md` trap 5).

13. **What the plan does not read**
    Unchanged. `sge plan` reads a script with sqlparser and never reads SQL
    back from the database; its own header says COPY data, `INSERT ... SELECT`
    and psql's commands are not read (`sge/src/dbm_digest.rs:1-10`), the
    reader is `\i`/`\ir`-aware to depth 8 and leaves out every other backslash
    command, taking a trailing `\g`, `\gset`, `\gexec` or `\watch` as a
    statement end (`dbm_digest.rs:1075-1100`, `ends_statement` at `:2124`) -
    so the escape hatch is the part of a migration that review and chapter
    11's approval gate see least.

14. **Where the argument fails**
    REVISED. Concedes as before that templates have no end-to-end deploy test
    and no example directory, that grants merge without dedupe, that
    `data`/`partition_by`/`data_file` are silently not inherited, that
    `pg_partman` passes validation and nothing acts on it, and that undiffable
    custom SQL lets a schema be right in YAML and wrong in the database; adds
    what the article sharpens - the hatch is a subprocess by deliberate trade,
    not by oversight, which is exactly why `yt-cluster/rdbm.md:62-66` says
    ytserv must not inherit the dependency on a client binary and `rdbm.md` §6
    lists 'no in-process executor for the imperative `V*.sql` half' as an open
    gap; and adds the opt-out's own soft edges: the marker is read for V files
    only though a `P` fixture carries it
    (`sge/tests/test_scen/case1/P1_1__data.sql`), `--
    single-transaction=false` with a space is silently not matched, any value
    but exactly `false` means true, and nothing anywhere tests what a
    half-applied file actually leaves behind.

15. **What follows**
    REVISED pointer list on the sources' own terms: the five letters and the
    version-by-version order are chapter 03 (`sge/src/lib.rs:489-510`,
    `sge/src/hl_table.yaml`, and the author's own table and figure in
    `cap/p4old/02-pre-and-post-scripts-and-versioning.md`); `data`/`data_file`
    rows, left out of templates here, are chapter 08; the snapshot limits that
    make custom SQL one-way are chapter 09; the digest's plan and its double
    check are chapter 11; the YAML-side transaction switch and `CREATE INDEX
    CONCURRENTLY` belong to the no-downtime chapter `p2/00_outline.md` says
    nobody owns; and the per-node roll that runs this same `psql` on every
    node is chapter 13 (`yt-cluster/sge_worker.md` §§1, 5, 11).

## What no source provides

- CORRECTED FROM THE BASELINE: the baseline gap 'no shipped example uses
  --single-transaction=false' is false.
  `sge/examples/simple/V1_1__sample_ddl.sql:2` carries it, as do four fixtures
  under `sge/tests/test_scen/case1` and `case2`. What is genuinely missing is
  an assertion of its effect: `examples/simple/test.sh` diffs the resulting
  schema and pg_dump output, never the transaction boundary, and
  `.github/workflows/` (apt, audit, coverage, sbom, scout, trivy) does not run
  the example suite at all. No test anywhere shows a half-applied file after a
  failure.
- No source states that `version_transaction`, when set, overrides a file's
  marker entirely; the precedence is read from `sge/src/dbm_log.rs:379-386`
  and documented nowhere. The CLI help names the values `single` and
  `statement` (`sge/src/i18n/en_clc.yaml:233-241`) while the article writes
  `--version_transaction=no`, which works only because the code compares for
  equality with 'single'.
- No source states that the marker is read for `V` files only.
  `sge/tests/test_scen/case1/P1_1__data.sql` carries it and the unit test at
  `dbm_log.rs:831-834` asserts the scanner's answer for it, but at deploy a P
  file always gets `-1` (`dbm_log.rs:379-390`). A reader who copies the marker
  into a P or R file will get no warning and no effect.
- Nothing documents the spellings that silently fail: `--
  single-transaction=false` with a space is not matched, and any value other
  than the exact five characters `false` means true. Derived from
  `find_single_transaction` (`sge/src/dbm_log.rs:577-628`), verified against a
  faithful port.
- The code's own doc comment (`sge/src/dbm_log.rs:1003-1005`) says the marker
  is 'read up to the first SQL line'; the loop does not stop there, so a
  marker in a comment line after SQL is still honoured. No test covers that
  case, so the correct statement is derived from the code and contradicted by
  the nearest thing to documentation.
- No source measures or tests what the opt-out leaves behind. That statements
  before the failure stay committed is the article's account plus PostgreSQL's
  ordinary semantics, not anything sge states, logs or asserts.
- The article's own re-runnability advice carries an error the chapter must
  not repeat: it says to add `IF NOT EXISTS` when dropping a table or column,
  where PostgreSQL's clause is `IF EXISTS`
  (`cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Full psql support).
- The YAML-side transaction switch (`transaction:` on a table,
  `--schema_transaction table|retry`) has no owner. It is one clause here;
  `p2/00_outline.md` assigns it to the no-downtime chapter that does not
  exist.
- Unchanged from the baseline: no end-to-end test or example deploys a
  template against a live database; no source documents what a template does
  NOT hand down; no source explains why template grants are appended without
  dedupe; no source says whether `plan` attributes an inherited column to the
  child or the template; no source relates the five letters to the `D`
  data-file source kind (chapter 08's); nothing gives a sense of proportion
  for how much of a real schema ends up in `sql:` fields; no source covers the
  minimum psql version the reachable meta-commands assume, or what sge does
  when psql is a different major version than the server.
- The chapter takes no figure from the new material: `p4old/img/2-2.png` is
  the version-by-version P/S/V/R/A diagram, which belongs to 2.02, and
  `p4old/img/2-1.png` is the article's header image.
- Balance: nine of fifteen sections are the template and declaration-SQL half,
  resting on parse-level evidence, while the psql half the new material
  strengthened is six. If the part's merge of 2.05 into 2.06 goes ahead, that
  ratio is what should be rebalanced.

## In the contract, in no source read

- `tpl2.md`, the plan's first named source for row 07, supports nothing in
  this chapter: `yt-cluster/tpl2.md` is an audit of `PeerAzLevel` and
  hierarchical topology and contains no occurrence of a table template or of
  schema SQL. The plan row's source cell is wrong and should be corrected to
  the schema_guard repository plus
  `cap/p4old/02-pre-and-post-scripts-and-versioning.md`.
- `sge/README.md`, the plan's second named source, carries three sentences on
  templates (§Schema files) that understate the feature: they name columns,
  triggers and grants and omit owner, description, `sql`, `constraint` and
  `security`, which the code also merges.
- Nothing supports table templates in a cluster context: `sge_worker.md` and
  `migration.md` contain no occurrence of 'template', and neither do any of
  the seven new articles, so there is no node-by-node, roll-order or
  mixed-schema story to tell and the chapter stays single-node on this point.
  Nothing here belongs to the two reserved rollout chapters.
- Nothing supports a link to PostgreSQL's own `CREATE TABLE ... LIKE`, table
  inheritance, or partition templates. schema_guard's templates are a
  YAML-level merge PostgreSQL never sees, and the `pg_partman` block passes
  validation with nothing acting on it.
- Nothing supports a claim that custom SQL is validated, parsed or checked
  before being sent; it is inserted verbatim after `as_esc` strips a trailing
  comment, and the only gate is PostgreSQL's refusal at apply time.
- The plan's thesis word 'escape hatch' is still not one mechanism. The
  sources describe two unrelated ones - `sql:`/`constraint` fields inside a
  declaration, and P/V/R/A scripts run by a real psql - and the new article
  covers only the second, so the chapter must keep them apart rather than
  present one. What the article does now support is the thesis's other half,
  'keeps psql features reachable': that is no longer an unsourced framing but
  the author's stated design trade.

## On the sources

I read `cap/p4old/02-pre-and-post-scripts-and-versioning.md` in full and
checked every claim of its §Full psql support against `sge/src/dbm_log.rs`,
`src/xdb.rs`, `src/hl_table.yaml`, `src/i18n/en_clc.yaml`, `sge/README.md` and
`yt-cluster/rdbm.md`; both claimed gains are genuinely there. The article
changed two things: it turned the psql dependency from a README feature bullet
into the author's own stated trade - the client binary accepted in exchange
for complete psql syntax support - which earns a new section 11 and gives
sections 11 and 14 the design position `rdbm.md`'s 'no in-process executor'
gap was bought against; and it supplied the one written account of the
`--single-transaction=false` opt-out's cost (a failed script restarts at the
file's first line and may break earlier than before, so the marker needs
re-runnable SQL beside it), which no repository source states and which now
anchors section 12. Three corrections go with the citation: the marker is not
confined to the first line (`sge/examples/simple/V1_1__sample_ddl.sql` puts it
on line 2, and `find_single_transaction` at `dbm_log.rs:577-628` in fact never
stops scanning at the first SQL line); the article's
`--version_transaction=no` is not one of the shipped values, which are
`single` and `statement`; and its advice to add `IF NOT EXISTS` when dropping
is `IF EXISTS` in PostgreSQL. I also had to retire the baseline's own gap that
no shipped example uses the marker - one does. I refused the rest of the
article: its five-letter table, its version-by-version order and its figure
`2-2.png` go to 2.02, which `p2/00_outline.md` says owns them, so the
baseline's section 11 ('The version is the outer loop') is handed over and
section 10 narrowed to the P/A hatch this chapter is left; its 'Final mix'
hazard (a YAML schema recreating what a later script dropped) belongs to 2.04
and 2.05; and its `transaction:`/`--schema_transaction` pair stays one clause
pointed at the unowned no-downtime chapter. No article in the series mentions
templates at all, so the chapter's whole first half gains nothing and its
parse-level status stands. The article names the product Rumba[rdbm] and signs
off 'rdbm help migrate'; where it is quoted the book writes `sge` and YT
Cluster, and the old name is never printed as current.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Шаблон - это таблица, которую никогда не создают
2. Что шаблон передаёт, в каком порядке и что оставляет себе
3. Шаблоны не вкладываются друг в друга и не выходят за пределы файла
4. Одно объявление на всех потомков: шаблоны и построчный доступ
5. Статус: единственный рабочий пример шаблона не разбирался до ноября
6. Где в объявлении можно написать свой SQL
7. Свой SQL применяется один раз и больше ни с чем не сравнивается
8. `--` обрезает значение, а идентификатор не отвергают, а укорачивают
9. При переносе на другую СУБД свой SQL отбрасывают, и о каждом пропуске
   сообщают
10. Этой главе принадлежат две буквы: P - до, A - после
11. Сделка: зависимость от клиента в обмен на весь psql
12. Одна транзакция на файл - и чего стоит от неё отказаться
13. Что план не читает
14. Где рассуждение не работает
15. Что дальше
