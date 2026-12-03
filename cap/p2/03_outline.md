---
published: false
---

# 2.03 Non-versioned schema control - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Non-versioned means the file and the catalog are the only inputs**
   Settles the chapter's object: no changeset chain and no prior state to
   replay - read the live catalog, diff it against one YAML, emit only the
   difference, so the same file applies to an empty database, an old one, or
   twice in a row; `schema_guard/agent.md` §What it is ("declarative and
   append-only", "each time it produces only what is missing"), the loop's two
   halves in `schema_guard/src/loader.rs` and `schema_guard/src/table.rs`,
   pillar 20 in `vkrinitsyn.github.io/yt/pillars.md` as the product claim it
   answers - and NEW, the author's own closing statement of the rule in
   `cap/p4old/01-parallel-backend-development.md` §«Важно помнить!» ("adds
   columns if the table already exists, creates the table with the whole set
   of columns if it is absent"), tagged design position, not measurement.

2. **Absence means unchanged, so a declaration names only what it needs**
   Settles what a partial file means - a column, key, index, trigger or grant
   in the database but not in the YAML is left alone, so "make sure these
   columns exist" is the normal shape of a file; `schema_guard/agent.md` §What
   it is, the worked case `sge/examples/schemas/S2_0__schema.yaml` with
   `sge/examples/schemas/README.md` saying it in as many words, consequences
   (no DROP, the primary-key case) deliberately left to 2.04.

3. **The eleven changes a run can make, and the one the type cannot express**
   Settles the complete vocabulary of a declarative apply by enumerating
   `Changes` in `schema_guard/src/changes.rs` (create, columns, altered,
   indexes, grants, triggers, foreign_keys, primary_key, owner, comment, rows
   - and no field for a drop), so the model is a property of the type a dry
   run hands back; checked by `schema_guard/tests/plan.rs`
   (`each_table_comes_with_its_changes`) and consumed by
   `sge/src/dbm_digest.rs`.

4. **One file, one call, one transaction, and no history row**
   Settles the pure non-versioned path -
   `migrate1(load_schema_from_file("file.yaml"), url)` connects, opens one
   transaction, applies, commits, returns the number of tables changed, with
   no version and no history table (`schema_guard/README.md` §Merging YAML
   defined schema and data, `schema_guard/agent.md` §API) - and closes with
   ONE paragraph only on the practical payoff the author's article makes its
   subject, that a declaration is text and so two authors' column additions
   resolve as a text merge (`cap/p4old/01-parallel-backend-development.md`,
   `schema_guard/yaml.md` §Key features), handing the worked comparison to
   2.05 and recording that `sge/docs/`'s paired example cannot carry it as it
   stands.

5. **The file is validated before anything reaches the database**
   Settles the one guarantee the non-versioned path does give: the YAML is
   checked against a schema of its own (`schema_guard/src/schema.yaml`, the
   vendored `src/yaml_validator`) before a statement runs, so a misspelled key
   is a load error rather than a half-applied database - and NEW, the merge
   hazard the author's article says a single declaration makes controllable is
   caught exactly here, because `OrderedHashMap::append` in
   `schema_guard/src/utils.rs:168-178` refuses a repeated name and
   `schema_guard/src/table.rs:287` turns it into a `table.column` error naming
   the file, the table and the column's position, so two authors who both add
   a differently-typed column of the same name get a parse error, not a
   database (shipped, read off the code;
   `cap/p4old/01-parallel-backend-development.md` §«Важно помнить!» for the
   claim).

6. **The format is wider than the engine**
   Settles which declarations pass validation and do nothing - `data_file`, a
   table's `transaction` key, `pg_partman`, and the schema-level `roles`,
   `functions`, `procedures`, `views`, `sequences`, plus a schema-level
   `owner` read from `schemaName` instead; `schema_guard/agent.md` trap 8 and
   `schema_guard/src/schema.yaml`'s "reserved for future usage" comment, with
   `partition_by` working while the `pg_partman` block beside it does not.
   Status: parsed, validated, not built. Security declarations have left this
   list since 2026-11-22 - `sge/src/lib.rs:683` calls
   `schema_guard_tokio::security::deploy_all` - which agent.md at 2.4.0 does
   not yet record.

7. **Declared on create, never revisited: the keys an existing object does not
   see**
   Settles the sharpest edge of desired-state control - `defaultValue` changed
   on an existing column does nothing, `NOT NULL` is never added to one, a
   column comment is written only at table creation, a changed `sql` suffix
   changes nothing, a composite primary key only on create - so a file that
   reads like current truth is not; `schema_guard/agent.md` §What it generates
   and traps 2, 3, 4, 10, and `sge/README.md` §Schema/Table deploy by
   definition restriction.

8. **A schema file is code: identifiers are sanitised, SQL fragments are not**
   Settles the review discipline a non-versioned file needs, because nothing
   else gates it: names go through `safe_sql_name` while `type`,
   `defaultValue`, `sql`, `constraint` and `proc` are inserted verbatim, every
   SQL field passes `as_esc` so a bare `--` cuts the value, and `data` values
   are written as one literal with quotes doubled; `schema_guard/agent.md`
   traps 1, 7, 9 with `src/utils.rs`, tested against a real server in
   `schema_guard/tests/data_rows.rs` - its own conclusion is the section's,
   never build a schema file from user input (the escaping and truncation
   mechanics go to 2.06).

9. **In sge the version is a filter, not an identity**
   Settles what the `S<version>__name.yaml` name buys once the declaration is
   wrapped in a tool - the version orders the file against V, R and P files in
   one namespace and is compared against `--target`, and an empty version part
   parses as 0.0.0; `sge/src/dbm_files.rs` (`FileFilter::parse_type`,
   `semver_parse`, the test `flyway_file_names_parse`) and
   `yt-cluster/rdbm.md` §1 for `source_type||version` as the single ordered
   key (analysis, dated 2026-09-19, re-check before citing).

10. **An S file runs on every pass, and is recorded only when it changed
    something**
    Settles the mechanical difference between sge's two halves -
    `deploy_all_schemas` in `sge/src/lib.rs:645` picks the file by version
    alone (`files.schemas.get(ver)`) and never consults `logs`, rolls its
    transaction back when nothing changed, and `sge/src/dbm_log.rs`
    (`StatementLog::deploy`, `persist_into`) writes the row only when
    something did, upserted with `times = times + 1`; the checksum written
    there is never compared, that refusal being for V and P files with
    `checksum=true` - and the chapter must print this mechanism, not the
    author's article table, which classes S as "changeable, runs if it
    changed" (`cap/p4old/02-pre-and-post-scripts-and-versioning.md` §Порядок
    выполнения: design intent, one step off the code).

11. **Change the file without changing the number, and there is nothing to go
    back to**
    NEW, and the chapter's answer to the part's unowned undo question, in the
    author's own words: an S edited in place leaves no earlier declaration
    anywhere - the history row carries no prior YAML and its checksum is never
    read (§10), and a snapshot is not a backup (`cap/p2/09_outline.md` §3) -
    so the declarative path forfeits even the rollback-like move an R file
    has, which is to make a function body's checksum differ and let it
    re-deploy (`cap/p4old/03-developing-and-deploying-code-in-the-database.md`
    §§«Пару слов о Rollback», «Но все-же: ролбак-лайк» and its closing margin
    note, with the mechanism confirmed at `sge/src/dbm_log.rs:337-348`, where
    a non-V, non-P file whose checksum differs runs again); the convention
    that answers it, which no repository source states, is to bump the S
    version and ship either the whole declaration again or only the delta,
    which "absence means unchanged" makes legal - and the honest limit, stated
    here as derived: that keeps the earlier declaration addressable as a file,
    it reverses nothing, because the generator emits no DROP (2.04). The
    article's position that schema rollback is dangerous and unnecessary, and
    that backup-deploy-restore plus a regular production pushback to test and
    dev is the real answer, is tagged asserted: the author's design position,
    with no incident, procedure or measurement behind it in any source.

12. **sge's own history table is declared in this format**
    Settles that the imperative half's bookkeeping is itself non-versioned -
    `sge_history` is a YAML table definition compiled into the binary and
    deployed by the same per-table code path as any user table, recorded as an
    `S` row whose version is `baseline`; `sge/src/hl_table.yaml` (the 17
    columns, including `times`, `checksum`, `target`, `script_tag`),
    `sge/src/lib.rs` (`STATEMENT_LOG_TBL`, `baseline_deploy`, `BASELINE`), the
    operator surface `sge -c sge.cfg prepare` in `sge/README.md` §Usage and
    the worked case in `sge/examples/baseline/`. 2.03 owns this per
    `p2/00_outline.md`; 2.01 and 2.02 keep a clause.

13. **The cluster declares its own schemas rather than migrating them**
    Settles where the non-versioned path is used inside the product with each
    use's status stated - `schema_guard_tokio` is a linked dependency of
    ytserv (`ytserv/Cargo.toml`, `^2.6`) and the node-schema gate built on
    `load_info_schema`/`PgTable` compares nodes before any data compare
    (`yt-cluster/rdbm.md` §2, recorded working, with a stale `^1.10` figure
    beside it), while rppd's own tables are declared in `rppd.yaml` and
    applied in process by `schema_guard_tokio::migrate_opt` over
    `rppd::get_schema_def(schema)` - which `yt-cluster/resilience.md`
    §Configuration (D4) records as existing and called by nothing, and
    `yt-cluster/combined-config.md` confirms as the intended shape; the reason
    given there is the append-only rule, a database predating the columns gets
    them and nothing is dropped.

14. **Where the argument fails**
    Concedes, from the sources themselves: a non-versioned apply leaves no
    proof of what ran, because an S row's checksum is written and never
    compared (`sge/src/dbm_log.rs`), so the answer has to be the snapshot and
    plan of 2.08 and 2.10; idempotence is asserted in `schema_guard/agent.md`
    and tested only on SQLite and MySQL, never on PostgreSQL; the keys of §7
    mean a reviewed file can be a true statement of intent and a false
    statement of the database; "one file" is a practice, not a property - sge
    reads a directory of S files and the crate's own one-file checks are
    disabled for sge (`schema_guard/agent.md`, `sge/agent.md`); `concurrently:
    true` is refused by the one transaction the model applies in (trap 5); and
    NEW, the repository cannot presently demonstrate the merge argument this
    chapter points at, because `sge/docs/S1_0__schema_alise.yaml` and
    `sge/docs/S1_0__schema_john.yaml` are byte-identical (md5
    9d40acb637efb7bc1af6411603fd783b), both already carrying `name` and `code`
    - the post-merge state of the article's figure `p4old/img/1-6.png` - while
    `sge/docs/README.md` still describes them as "two developers' changes to
    it, a column each".

15. **What follows**
    Hands off what this chapter deliberately did not settle - the refusals and
    the no-DROP rule to 2.04, the two-developer merge worked out in full to
    2.05 (once the example files are repaired or the article's figures are
    used instead), templates and the custom-SQL escape hatch with the `--` and
    truncation mechanics to 2.06, the snapshot and cross-environment compare
    that substitute for a chain to 2.08, the plan and its double check to
    2.10, and the imperative half of the undo question - nothing reverses an
    applied V version - left open where `p2/12_outline.md`'s gap list leaves
    it; backed by `cap/PLAN.md` §4's chapter theses and by `sge/README.md`'s
    own section order, which separates deploy-by-definition from snapshot
    restrictions the same way.

## What no source provides

- No measurement of any kind, unchanged by the articles. Nothing times a
  declarative apply: no cost for the catalog read on a large schema (loader.rs
  reads information_schema and pg_catalog per table), no figure for a
  no-change pass, no schema-size ceiling. The 'measured' tier stays empty, and
  the articles cannot fill it - a Google Docs screenshot is not a benchmark.
- No PostgreSQL idempotence evidence. Asserted in schema_guard/agent.md and
  tested only against SQLite (tests/sqlite_samples.rs) and MySQL
  (tests/mysql_samples.rs); the PostgreSQL harness
  (sge/examples/schemas/test.sh, sge/tests/integration-test.rs) compares a
  YAML snapshot and a pg_dump after each target but never asserts that a
  second run emits nothing.
  CLOSED 2026-12-02: schema_guard/tests/e2e_evolve.rs asserts it on PostgreSQL
  under both of that repository's workflows, and the chapter prints it tested.
- NEW - the repository's own merge example is broken.
  sge/docs/S1_0__schema_alise.yaml and S1_0__schema_john.yaml are identical
  (both carry name and code, i.e. the post-merge state), while
  sge/docs/README.md describes them as a column each. Either the files are
  repaired to the pre-merge state the article's figures img/1-3.png and
  img/1-4.png show, or the README is corrected. 2.05 cannot write its merge
  section from them, and this chapter's §14 has to say so until it is fixed.
  CLOSED 2026-12-02: the files were repaired and the repair committed in
  3e24aa9, each now adding one column, and case E2 of sge/e2e/run.sh asserts
  the one-column difference on each - run 46928947673.
- NEW - nothing states what re-applying an earlier S version does. The
  convention the article gives (bump the number, ship the whole declaration or
  only the delta) is sourced; what happens when you then run with --target at
  the earlier version is described nowhere, and the no-DROP rule means the
  later columns stay. §11 marks the consequence derived; the author should
  confirm or correct it.
- NEW - the article's alternative to rollback has no procedure in the product.
  'Backup, deploy, restore' and a regular production pushback to test and dev
  with cleansing and obfuscation are recommended in p4old/03; sge has no
  backup or restore command, 2.08 establishes the snapshot is not one, and no
  source describes the obfuscation step. It is advice, not a shipped path.
- NEW - the rollback position rests on no case. The article's two reasons
  rollback is dangerous (a mistyped version deleting everything; a production
  drop being worse than keeping a compatible column) are reasoning, not an
  incident. No post-mortem, defect row or test in any source.
- No concurrency story for the non-versioned path. Nothing says what two
  simultaneous declarative applies to one database do; the pid-file claim and
  the `for update` lock on the baseline row under commit_each are about
  scripts and about a rolling migration. Must not be extrapolated.
- No statement about catalog staleness. sge carries one InfoSchemaType (dbc)
  from version to version inside a run and computes the plan against it; no
  source says whether or when it is refreshed, or what a mid-run change does.
  The GitHub Actions double check addresses the window between plan and
  migrate, not within a run.
- No figure the chapter can use. The articles' images are Google Docs
  screenshots (an editor pane, a merge-conflict view, img/1-6.png the merged
  result) and yaml.md's only illustration is a commit-history screenshot. The
  chapter still needs a drawn figure of the loop (file + catalog -> Changes ->
  DDL) and a second showing which keys act only on create; neither exists in
  any source.
- Nothing on review cost. The chapter's own conclusion is that a schema file
  is code and must be reviewed like code; no source offers guidance, a
  checklist, or an account of what reviewing a 3,000-line declaration is like.
- yt-cluster/rdbm.md needs re-checking before it is cited: labelled analysis,
  dated 2026-09-19, and its ^1.10 figure for the linked crate is three minor
  versions behind ytserv/Cargo.toml's ^2.6. Whether the S0 schema gate still
  works as described is an open question for the author.
- Version caveats the prose must carry: schema_guard/agent.md documents 2.4.0
  while that repo is 2.6.0 (release-notes/2.6.0.md adds declared encrypted and
  label columns, and security declarations are now deployed from
  sge/src/lib.rs, so agent.md's parsed-not-acted-on list behind §6 is a step
  behind the code); sge's Cargo.toml is 2.5.1 against an agent.md state entry
  of 2.5.0.
  CORRECTED 2026-12-02: sge's released version is 2.6.0, and the two crates
  these numbers belong to are separate - schema_guard_tokio, built in the
  schema_guard repository, and schema_guard, published from sge and on
  crates.io at 2.6.0 since that day. ytserv/Cargo.toml line 145 pins
  schema_guard 2.6.0 as sge. 2.6.1 is documentation only and moves no claim
  about what sge does, so no caveat in the prose rests on it.
- PLAN.md says p4old/README.md records which chapters each article feeds. That
  file does not exist. The directory also holds seven unprocessed 'use2-ru
  (N).md' duplicates beside the extracted NN-slug.md files, which a later pass
  should remove so nothing cites the raw export.

## In the contract, in no source read

- 'One file' as a property. The sources support one file as a practice and an
  argument (schema_guard/yaml.md, sge/docs/README.md, and p4old/01's fourth
  point about SQL file proliferation), not as a constraint: sge reads a whole
  directory of S files and schema_guard's single-file checks are explicitly
  disabled for sge. The chapter may argue for one file; it cannot claim the
  system requires or guarantees one.
- 'No version required', literally. No example, test or doc in either
  repository ships a version-less S__name.yaml. The claim rests on
  semver_parse("") returning 0.0.0 in sge/src/dbm_files.rs - exercised by
  flyway_file_names_parse through R__view.sql, not an S file - and on the
  library path, which has no file name at all. State it exactly that way, not
  as a feature.
- 'No changeset chain' inside sge. True of the declaration itself; not true of
  sge, where S files sit in the same ordered source_type||version namespace as
  V, R and P files and are filtered by --target. The chain-free case is
  schema_guard called as a library, which is the honest subject of the thesis.
- Convergence across nodes. Nothing in any named source states that
  re-applying one declaration on every node of a multi-master cluster lands
  the same schema on each, or what happens when it does not. sge connects to
  no peer (sge/README.md §YT Cluster), and the mixed-schema argument belongs
  to 2.11 and to the two reserved rollout chapters, not here.
  PARTLY CLOSED 2026-12-02: case Y2 of sge/e2e/run.sh answers it for one
  narrowing across three nodes - run 46928947673 - and the chapter prints that
  and no wider. What happens when it does not converge is still unsourced. The
  cluster side of it is now specified in sge/rollout.md with the daemon code
  written against 2.6.0, in no release and under no public check, so the
  chapter carries one line of it as design and leaves the mechanism to 2.12
  and 2.13.
- Any verdict that non-versioned control is safer, or less safe, than a
  versioned chain. The sources give the two models' mechanics and sge's own
  framing ('declarative for rapid development', 'imperative for full review
  and control'); a verdict is the author's position and needs a status row
  marked asserted - which the articles now supply for the rollback half of it,
  and for nothing else.
- NEW - that bumping an S version restores or reverses anything. The author's
  note says only that a schema changed without a number cannot be rolled back.
  That the renumbered earlier declaration can be re-applied to undo the later
  one is contradicted by the no-DROP rule (2.04) and stated in no source; §11
  prints it as a derived limit, not a feature.
- NEW - that the declarative path is safe against a bad merge in general. What
  is shipped is narrow: a repeated column name inside one table is a parse
  error (schema_guard/src/utils.rs:172, src/table.rs:287). Two columns of
  different names and incompatible intent, a dropped line, or a merge that
  silently loses one author's column all pass validation unremarked, and no
  test in either repository covers a merged file.
- NEW - the article's three limits of the SQL alternative (ADD COLUMN IF NOT
  EXISTS exists but ALTER COLUMN IF EXISTS does not; DROP COLUMN IF EXISTS can
  lose data or fail on a foreign key; a create-table script cannot carry a
  later column) are PostgreSQL background the article states without citation.
  True of PostgreSQL, but asserted in no source in either repository, so they
  must be labelled background and sit with 2.01's standards material rather
  than as a property of sge.
- NEW - the article's claim that stored procedures and triggers give better
  performance, permanent data consistency and independence from backend code.
  Three bare assertions in p4old/03's opening, with no measurement, no
  comparison and no source behind them. If the book wants them, they are the
  author's design position in a status row - and the performance one belongs
  to Part 4, not here.

## On the sources

The two articles are the author's own Russian series, signed 'rdbm help
migrate' and naming the product by its old name, which I mapped forward to YT
Cluster and sge throughout; they are design position and worked practice,
never measurement. Their real gain is one new section, §11, which draws the
consequence §§9-10 set up and no repository source states - an S edited in
place leaves no earlier declaration anywhere, so the declarative path forfeits
even the rollback-like move an R has (checksum made to differ, body
re-deployed, which I confirmed at sge/src/dbm_log.rs:337-348) - plus the
convention that answers it; and a second gain the brief undersold, because
article 01's claim that one declaration makes a same-name type clash
controllable turns out to be shipped code (OrderedHashMap::append refusing a
repeated column name, table.rs:287 reporting it with file, table and
position), which I added to §5 where it belongs rather than to the merge
argument. I refused three things: the two-developer merge drops to a single
paragraph in §4 with the worked comparison handed to 2.05, both because
00_outline assigns it there and because sge/docs/S1_0__schema_alise.yaml and
S1_0__schema_john.yaml are byte-identical post-merge files that cannot carry
it - recorded as a repo defect in §14 and in the gaps rather than written
around; the article's 'rollback is dangerous and unnecessary' and its
backup-deploy-restore alternative are tagged asserted with their missing
evidence and missing command named; and I did not let the article's
script-type table (p4old/02) stand as the mechanism for §10, since
sge/src/lib.rs:645 applies an S file on every pass without reading the history
at all.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. «Без версий» значит, что входных данных только два: файл и каталог базы
2. Чего нет в файле - то не меняется: объявление перечисляет только нужное
3. Одиннадцать видов изменений за прогон - и то, для чего в типе нет поля
4. Один файл, один вызов, одна транзакция - и ни одной строки истории
5. Файл проверяется до того, как что-то дойдёт до базы
6. Формат шире движка
7. Применяется при создании и больше никогда: ключи, которых существующий
   объект не увидит
8. Файл схемы - это код: имена обезвреживаются, фрагменты SQL - нет
9. В sge версия - это фильтр, а не удостоверение
10. S-файл применяется на каждом прогоне, а в историю попадает только когда
    что-то изменил
11. Если схема изменилась без нового номера, откатить её уже нельзя
12. Собственная таблица истории sge объявлена в этом же формате
13. Свои схемы кластер объявляет, а не прогоняет через миграции
14. Где довод не работает
15. Что дальше
