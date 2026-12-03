---
published: false
---

# 2.02 Versioned, immutable, repeatable - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The file name is the whole declaration, and the scan claims the
   directory**
   The grammar `<type><version>__<name>.<ext>` - first byte of the base name
   decides the type, the extension decides too (`.yaml` for S, `.sql` for
   P/V/R), `__` ends the version, `_` becomes `.`, and the version is filled
   out to a semver - from sge/src/dbm_files.rs (`load_dir`,
   `FileFilter::parse_type`, `semver_parse`, test `flyway_file_names_parse`
   [flyway]) and sge/man/en.h2m §1; the chapter's opening illustration is now
   the author's own four-file set in
   cap/p4old/02-pre-and-post-scripts-and-versioning.md (`P1__prepare.sql`,
   `S1_0__schema.yaml`, `V1_0__indexes.sql`, `R1_0_1__random.sql`), the only
   worked example anywhere that shows a patch-level version - no shipped
   directory under sge/examples/ has one. The adoption hazard is the author's,
   from cap/p4old/06-migrating-from-flyway-and-liquibase.md: an existing
   directory whose files already start with P, S, V or R is claimed by the
   scan on the first run (recursive by default, `--source_recur`), so new work
   goes in a separate folder - with the code's sharper corrections, that an
   `S…​.sql` or `S…​.yml` is silently invisible because S requires exactly
   `.yaml`, and that a `.sql` name starting P/S/V/R with no `__` aborts the
   scan outright (`files.no_version`).

2. **Five types, five different promises**
   The per-type contract table - P once before the schema, S compared with the
   live catalog and the difference applied, V once, R again whenever its file
   changes, `after_each.sql`/`after.sql` every time and recorded nowhere -
   from sge/src/i18n/en_clc.yaml (the `migrate` help, one line per type),
   sge/man/en.h2m §1, sge/src/hl_table.yaml (`source_type`), and the type
   codes the code actually writes in sge/src/lib.rs and sge/src/dbm_etl.rs.
   New: cap/p4old/02 prints the author's own five-row table with its own
   mutability column - «не изменяемые» files run once, «изменяемые» run again
   when they change - which is the pre-code statement of the contract the
   baseline said the chapter could not have (design position, not measured);
   the article's set is corrected against the code, which also writes D and
   loads it inside the S step (sge/src/i18n/ru_clc.yaml: «Здесь же загружаются
   данные (D)»), and sge/examples/etl/V1__sample_ddl.sql states the V promise
   in its own first line.

3. **The order is version by version, and `--target` cuts the scan, not the
   run**
   Merges the baseline's sections 3 and 4. The outer loop is the sorted union
   of every version found and inside each version P, then S, then V, then R,
   then `after_each`, with `after.sql` after the history has committed
   (sge/src/lib.rs `migrate_all_versions`, `deploy_pre_files`,
   `deploy_all_schemas`, `deploy_all_files`, the `after` call placed after
   `t.commit()`; `all_versions()` returns a `BTreeSet`, so the order is semver
   order); the target is applied while the directory is read, per phase
   (`--pre_deploy`, `--schema_deploy`, `--version_deploy`, `--rr_deploy`,
   defaulting to `--target`, itself `*`), so files past it are never loaded
   and an R at version 0 is below every target (sge/src/dbm_files.rs,
   sge/examples/versions/test.sh at `--target=1` then `--target=2`). The order
   can now be called intended rather than merely observed: cap/p4old/02 states
   it as a numbered design, in a table, before the code this section reads.

4. **Immutable means the checksum is checked - and clearing it is the only
   lever**
   The identity of a script that ran is its base64-encoded MD5 in
   `sge_history.checksum`; a P or V whose bytes differ fails the migration
   with `--checksum` on (`default_value: "true"` in sge/src/i18n/en_clc.yaml)
   and is passed over with `--checksum=no`, so turning the check off hides the
   change rather than re-applying it (sge/src/dbm_log.rs `deploy`, `hash_md5`,
   tests `a_changed_version_script_is_refused_only_with_checksum_on`
   [checksum], `a_script_checksum_is_the_base64_md5_of_its_bytes` [md5]). New,
   from cap/p4old/03-developing-and-deploying-code-in-the-database.md: the
   column is also the only lever an operator has to force a re-deploy - the
   author's own «ролбак-лайк», wiping the checksum to re-deploy a function -
   and the lever is asymmetric, re-running an R, refusing a V or P, and under
   `--checksum=no` skipping rather than re-running.

5. **Why code lives in the database, and what that does to versioning**
   New section, the account the published R contract had no source for.
   cap/p4old/03 asserts three properties of triggers and stored procedures -
   greater throughput from running inside the database, continuously enforced
   data consistency, and independence from backend releases - and names the
   problem they create: procedure code now has to be versioned against each
   particular database. That is what the R type is for, and the article's
   answer is `CREATE OR REPLACE FUNCTION`; sge's own shipped example says the
   same thing (sge/examples/sp/README.md, sge/examples/sp/sp_first.sql).
   Tagged design position and worked practice, never measurement: the
   article's two figures (cap/p4old/img/3-1.png, 3-2.png) are diagrams, and no
   source in sge measures what in-database code costs or saves.

6. **Repeatable means 'when it changed', not 'every time'**
   An R runs when the history has no successful row for its type and version
   or when its checksum differs, and its row is updated in place with `times =
   times+1` rather than appended - the same decision that refuses a changed V
   falls through for R (sge/src/dbm_log.rs `deploy`, `persist_into`;
   sge/src/i18n/en_clc.yaml `--rr_deploy` and the R line of the migrate help).
   The evidence improves: sge/examples/sp/ is a tested round trip -
   `R1__sp.sql` written from sp_first.sql, migrated, overwritten from
   sp_second.sql, migrated again, with the function's output diffed against
   test1_result.txt and test2_result.txt - which the baseline missed, citing
   only sge/examples/sql-and-yaml/R1_0__table.sql. Only the unrecorded `after`
   scripts run every time.

7. **A versioned repeatable or a mutable one - and what the author must
   guarantee**
   New section: the choice the baseline never made. cap/p4old/03 states both
   kinds («Дaже в R есть два варианта: версионный и обновляемый») and the rule
   - if the function uses fields that appear in 1.1, copy the file under a new
   name - which the order of section 3 makes mechanically true: an R carrying
   a version runs after that version's S and V, exactly as
   sge/examples/etl/R1__view_ddl.sql does when its view selects the column
   sge/examples/etl/S1_0__schema.yaml declares, while a mutable R must stay
   compatible with every database it may land on. The same article puts two
   obligations on the author - SQL that is safe to run again, and
   version-and-ticket comments in the function body so the code version in a
   given database can be read back - and sge enforces neither: grep finds no
   mention of idempotence in sge/src, sge/README.md, sge/man or sge/docs, and
   sge/examples/sp/sp_first.sql carries the comment hint as a convention only.

8. **A schema file is not gated by its checksum**
   The S path never consults the checksum: every run parses the YAML, compares
   it with the loaded information schema and applies the difference, and a row
   is written only when something changed or the deploy failed, so an S row
   records the last time the file changed the database rather than the last
   time it was read (sge/src/lib.rs `deploy_all_schemas`, `do_persist`, and
   the `instance('S', …).persist(…)` that bypasses `deploy`'s gate;
   sge/README.md §Schema files, sge/man/en.h2m §13). New: cap/p4old/03's own
   marginal note draws the consequence the code leaves implicit - because the
   S path has no checksum gate, an S file edited without a new version number
   cannot be re-deployed by the lever of section 4 at all («если схема
   меняется без номера, то ролбак уже не сделать»).

9. **What the history table records, column by column**
   Unchanged from the baseline and still this chapter's alone under
   p2/00_outline.md: the seventeen columns published as a declaration -
   `source`, `target`, `source_type`, `version`, `checksum`, `script_tag`,
   `catalog`, `executed_on`/`executed_by`, `created_on`, `ok`, `msg`,
   `took_sec`, `times`, `size`, `id`, and `scheduled_on`, which appears in the
   declaration and nowhere else - from sge/src/hl_table.yaml, read back out of
   a live database in sge/examples/versions/test1_result.yaml, and
   sge/man/en.h2m §8.

10. **One row per target, type and version - and a script may still arrive
    late**
    Merges the baseline's sections 9 and 10. The key is (`target`,
    `source_type`, `version`) - by `source` for D files - updated in place if
    found and inserted if not, so `times` counts runs; the already-deployed
    set a run reads is keyed `source_type||version` where `target = $1 and
    ok`, excluding rows whose `msg` starts `yt:`, so a failed script is
    retried and a successful one is not (sge/src/dbm_log.rs `persist_into`,
    `load_all`, `load_ok` behind `info`). `--db_target` is a free-text label -
    the project's own wording, 'environment(dev|prod)+host(node)+database for
    orchestration' - and `--db_catalog` names a set of schemas, i.e. a module
    or microservice (sge/src/dbm_log.rs:51, sge/src/i18n/en_clc.yaml,
    sge/man/en.h2m §8, sge/examples/tag/README.md), and nothing verifies the
    label against the database connected to. New: because that lookup holds no
    version watermark, cap/p4old/06's user-facing promise holds - a script
    inserted into the middle of an already-deployed list is not an error -
    which is what an adopting team asks and what no section said; the
    article's framing of it as a default that is 'ON' is corrected, since sge
    has no such switch.

11. **The history can live in another database - and by default should not**
    `--schema` and `--table` move the history inside the database,
    `--logdb_name` moves it out as a copy (`--logdb=copy`, the default) or as
    the only copy (`--logdb=primary`, which then creates no log table in the
    target), with any unset `--logdb_*` inheriting its `--db_*` value and the
    copy's transaction committing only if the main one did (sge/man/en.h2m §9,
    sge/src/i18n/en_clc.yaml, sge/src/lib.rs `migrate_db`,
    sge/examples/logdb/); the `rdbm`-to-`sge` rename changed the default table
    name, so an old database looks unmigrated until `--table=rdbm_history`.
    New: cap/p4old/05-microservices-devops-and-monitoring.md turns the option
    list into the house style's recommendation-with-exception - the history
    belongs beside the schema in the target database, the external store is
    the exception, justified by an estate where one migration tool owns many
    service databases instead of each service carrying deploy settings and
    deploy logic, or by a read-only copy kept for reporting across
    environments, and sound only when the files are declarative YAML plus
    repeatable SQL so the target need not be touched at all. The condition is
    the author's; the code does not enforce it.

12. **The baseline row is the lock**
    Unchanged: the history table is deployed by the same YAML mechanism it
    records, and its `source_type='S', source='baseline'` row is what every
    later run selects `for update` before reading the history, so concurrent
    migrations against one target serialise on that row and a dry run
    tolerates its absence (sge/src/lib.rs `baseline_deploy`, `prepare_only`;
    sge/src/dbm_log.rs `load_all`'s lock and `load_ok`'s `version <>
    'baseline'`; sge/examples/baseline/README.md, sge/man/en.h2m §3).

13. **The history and the change it records are not one transaction**
    A V or P runs in a separate `psql` process and its own transaction while
    the history rows live in one transaction committed at the end of the run,
    so a crash in between can leave a change applied and unrecorded; with
    `yt_cluster` the history commits row by row and retakes the lock
    (sge/src/dbm_log.rs `deploy`'s `Command::new("psql")`,
    `find_single_transaction`, `persist_into`'s `commit_each` [yt];
    sge/src/lib.rs `migrate_db`). cap/p4old/02 supplies the author's statement
    of the psql single-transaction rule and the restart warning - a failed
    script re-runs from the top of the file and may stop even earlier than
    last time, which is his reason for the `IF NOT EXISTS` habit - and the
    code corrects two details that must not be printed from the article: only
    a V consults `--version_transaction` or the file's first
    `--single-transaction=false` line (P and R are always passed `-1`), and
    the documented values are `single` and `statement`, not the article's
    `no`.

14. **Where the argument fails**
    The baseline's concessions, each from the source: two files sharing a type
    and version collide in a map keyed by semver, so one is silently dropped
    and which one depends on directory order; a file whose first byte is not
    S/P/V/R/a is skipped without a word (`load_dir`'s `_ => {}`), while
    `after.SQL` is skipped on a case-sensitive `ends_with(".sql")` that
    `V1__x.SQL` passes; `scheduled_on` is declared and touched by nothing, and
    `source_type`'s own description advertises an `A: After-Migrate` row the
    code never writes; the checksum is MD5, an identity check and not a
    tamper-proof one; `--checksum=no` skips rather than re-runs; nothing
    refuses a version added below one already applied; and `target` is a label
    an operator can get wrong in silence. Three added by this pass: an R is
    required to be safe to run again and nothing checks it (cap/p4old/03
    against the absence of any idempotence check in sge); the version string
    recorded is the first spelling of that semver the scan met, so a V named
    `V1__x.sql` beside an `S1_0__y.yaml` is recorded at version `1.0` and a
    rename makes it run again (derived from sge/src/dbm_files.rs
    `all_versions` and sge/src/lib.rs `deploy_all_files`, covered by no test
    and no example); and the four-file illustration's `V1_0__indexes.sql` is
    printed as SQL that cannot run.

15. **What follows**
    Hands off each thread: the S file's declarative half to 2.03 and what the
    generator will not do to 2.04 - including cap/p4old/02's 'Final mix',
    where a YAML schema re-creates on the next run what a later SQL script
    dropped, which belongs to the absent-means-unchanged rule and not here;
    the UNDO argument of cap/p4old/03 and cap/p4old/06 to 2.01, which owns the
    Flyway and Liquibase comparison; `script_tag` and the git/zip provenance
    of these rows to 2.09; the dry run that prints this order without running
    it to 2.10; the stricter contract the sge-sqlite and sge-mysql binaries
    publish over the same table to 2.16, which p2/00_outline.md assigns the
    binaries, reducing the baseline's own section 14 to a pointer; and the
    fact that this same table is the operator interface a cluster-wide roll is
    driven through - a request row, one child row per node, `yt:` in `msg` -
    to 2.13 and 2.14, quoting nothing (yt-cluster/sge_worker.md §5,
    internal-licensed under R4). The chapter now also names one `yt:` row
    itself, the operator's `yt:roll force`, as design, and still hands what a
    forced roll does to 2.13 and 2.14.

## What no source provides

- No cost or timing figure exists for any of it, and the four articles add
  none: their illustrations are diagrams and screenshots
  (cap/p4old/img/2-1.png, 2-2.png, 3-1.png, 3-2.png, 5-1.png, 5-2.png,
  6-1.png), so the chapter still cannot carry an R3-style number and must not
  read one out of a figure.
- The canonical vendor prose on script types is still unread and outside the
  repository set: sge/examples/sp/README.md and the other example READMEs link
  dbinvent.com/sge/guide/script-versions-and-types. The author's own article
  now covers the intent, but a policy stated on that page - out-of-order,
  duplicate versions, baseline semantics - could still differ from what the
  chapter publishes.
- Still no named check asserts the full P -> S -> V -> R order, or the
  resulting history rows, against a live PostgreSQL. The example test.sh
  scripts diff schema dumps and function output, never history contents: no
  example records a single history row as expected output, and the
  test*_result.yaml files are snapshots of the table's structure, not its
  rows. The order is now intended (cap/p4old/02) and derived (sge/src/lib.rs)
  - it is not tested, and the chapter must say both.
- Nothing demonstrates two environments in one history table. cap/p4old/05 now
  supplies the intent - a web application reading schema versions across
  environments off a dedicated log database - but no example runs the same
  directory twice under different `--db_target` and shows the rows, so the
  per-environment story is design plus mechanism and never a worked row.
- The semantics of `times`, `took_sec` and `size` are documented only by their
  column names, and `scheduled_on` nowhere at all; no article touches any of
  the four.
- No source states a duplicate-version policy. Two files sharing a type and
  version collide in a map keyed by semver (sge/src/dbm_files.rs) and neither
  the articles, sge/README.md, sge/man/en.h2m nor the help says what should
  happen. The out-of-order case is now covered by an intent statement; this
  one is not.
- Nothing checks that an R file is safe to run again. cap/p4old/03 makes it
  the author's obligation; grep finds no mention of idempotence in sge/src,
  sge/README.md, sge/man or sge/docs, there is no lint, no test, and no
  example of an unsafe R failing - so the chapter states the rule and must
  state that it is unenforced.
- The author's four-file illustration carries SQL that cannot run:
  `V1_0__indexes.sql` is printed as `CREATE INDEX iemails ON emails;`, with no
  column list. If the set opens the chapter it must be corrected in print with
  the correction marked, or shown as Illustrative with no output at all.
- The chapter's natural figure - the decision table from (file, history row)
  to run / skip / refuse - exists in no source and has to be drawn, now with
  the extra column the articles make necessary: what clearing the recorded
  checksum does to each type (re-runs an R, refuses a V or P, skips under
  `--checksum=no`).
- PLAN.md's note of 2026-11-30 says `p4old/README.md` states which chapters
  each article feeds. That file does not exist in cap/p4old/, so the
  article-to-chapter assignment used in this pass came from the task text and
  from reading the seven articles' own subjects.

## In the contract, in no source read

- 'Per environment' in the plan's thesis is still only partly supported.
  `target` is a free-text label set by `--db_target`, the already-deployed
  lookup filters on it, and the help calls it
  'environment(dev|prod)+host(node)+database' - but nothing verifies the label
  against the database connected to, and no source shows one table serving two
  environments. cap/p4old/05 raises this from mechanism-plus-convention to
  mechanism-plus-stated-intent; it is still not a demonstrated or enforced
  property.
- The plan's Main sources row for this chapter - `sge/README.md` §§Usage,
  Schema files - still does not contain the chapter's subject matter. The row
  should now read sge/man/en.h2m §1, sge/src/i18n/en_clc.yaml,
  sge/src/hl_table.yaml, sge/src/{dbm_files,dbm_log,lib}.rs,
  sge/examples/{versions,sql-and-yaml,sp,etl,logdb,baseline,tag}/ and
  cap/p4old/{02,03,05,06}. Correct the plan rather than narrowing the chapter.
- No out-of-order or duplicate-version *policy* exists in any source.
  cap/p4old/06's 'Out of order execution - by default is ON' names a
  configuration switch sge does not have: grep over sge/ and schema_guard/
  finds no `out_of_order` in source, man, docs or help, so the behaviour is
  unconditional rather than a default. The promise may be printed as the
  author's intent; the switch may not be printed at all.
- One behaviour no source states in any form, article or code comment: because
  `all_versions()` keeps the first spelling of a semver it meets, a V named
  `V1__x.sql` deployed beside `S1_0__y.yaml` is recorded at version `1.0`, so
  renaming the file changes its history key and the file runs again. Report as
  derived from sge/src/dbm_files.rs and sge/src/lib.rs, with no test and no
  example behind it.
- A worked cross-environment history comparison (dev against prod rows side by
  side) is supported by no example or test and must not be fabricated; the
  compare that does exist is `plan_text`/`snapshot_text` and belongs to 2.08
  and 2.14.

## On the sources

I read all four articles against the code and the claimed gains are real:
cap/p4old/02 gives this chapter the pre-code statement of intent for the
P->S->V->R->after order and the five-type mutability contract that the
baseline twice conceded it could not have, plus the only worked patch-level
file name anywhere (no directory under sge/examples/ has a three-part version)
and the author's own Russian «не изменяемые»/«изменяемые» vocabulary;
cap/p4old/03 adds two whole sections - why an R type exists at all, and the
versioned-against-mutable choice rule with the two obligations it puts on the
author - and the choice rule turned out to be demonstrated as well as
asserted, by sge/examples/etl/R1__view_ddl.sql, whose view selects a column
its own version's S file declares, and by sge/examples/sp/, a tested R round
trip the baseline had missed; cap/p4old/05 turns the log-database option list
into a recommendation with a stated exception; cap/p4old/06 supplies the two
adoption-side consequences of the file-name rules. I refused the articles'
stale mechanics and cited the code instead - `--checksum=y` as though the
check were off by default (its `default_value` is `true`),
`--version_transaction=no` (the documented values are `single` and
`statement`, and only a V consults them, P and R always getting `-1`), the
five-type set that omits D, and 'out of order execution - by default is ON',
which names a switch that does not exist - and I handed material away rather
than keeping it: cap/p4old/02's 'Final mix' to 2.04, the UNDO argument of 03
and 06 to 2.01, and the sqlite/mysql contract to 2.16, which with two merges
(sections 3+4 and 9+10) brought the baseline's sixteen sections to fifteen
while adding two. Nothing in these four articles belongs to the two reserved
rollout chapters - all four are single-database and say nothing about
restricting a roll or checking node and version compatibility - so this
chapter hands them nothing beyond its existing pointer to 2.13
and 2.14.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Имя файла - это и есть объявление, а сканирование забирает весь каталог
2. Пять типов - пять разных обещаний
3. Порядок - по версиям, а не по типам, а `--target` отсекает при
   сканировании, а не на ходу
4. Неизменяемость - это проверка контрольной суммы, и её обнуление -
   единственный рычаг
5. Почему код живёт в базе, и что это делает с версионностью
6. «Повторяемый» значит «когда изменился», а не «каждый раз»
7. Повторяемый с версией или изменяемый - и что обязан гарантировать автор
8. Файл схемы контрольная сумма не сдерживает
9. Что хранит таблица истории, колонка за колонкой
10. Одна строка на среду, тип и версию - и скрипт всё ещё может прийти позже
11. История может жить в другой базе - и по умолчанию не должна
12. Строка baseline - это блокировка
13. История и изменение, которое она фиксирует, - разные транзакции
14. Где довод не работает
15. Что дальше
