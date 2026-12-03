---
published: false
---

# 2.04 What the generator will not do - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A YAML schema is an increment, not a desired state**
   Settles the model the chapter depends on - an S file names what should
   exist, not the complete desired state, so Terraform-style convergence is
   the wrong frame: schema_guard/src/table.rs:659-672 (the ABSENT MEANS
   UNCHANGED comment block, shipped), schema_guard/yaml.md:10 ('will not
   perform destructive SQL'), the worked pair
   sge/examples/schemas/S1_0__schema.yaml and S2_0__schema.yaml with its
   README - and now cap/p4old/02-pre-and-post-scripts-and-versioning.md §Final
   mix, which states the same rule outright in prose in the pre-rename rdbm
   era ('выполнение схемы YAML файла никогда не удаляет сущности,
   отсутствующие в файле схемы'), cited as asserted and undated.

2. **The condition the author put on autogeneration in production**
   NEW, and the chapter's missing 'why':
   cap/p4old/04-from-pet-project-to-production.md §Omnitool admits generated
   SQL into production only if it guarantees 'только создание и добавление, и
   никогда удаление, или uncompatible changes', which turns the next section
   from observed behaviour into a kept promise and names the principle the
   four guard options are exceptions to - status asserted/design, written by
   the author before the code in §3, with the same article's breaking-change
   list left to 2.11 and its blue-green sequence left to the reserved rollout
   chapters (cap/p2/00_rollout.md).

3. **For PostgreSQL the generator emits no DROP of its own**
   Settles the inventory by grep rather than by assumption: no DROP COLUMN,
   DROP TABLE or DROP SCHEMA exists in schema_guard/src for the PostgreSQL
   path (the only occurrence of the phrase is the comment at
   src/table.rs:663), and every destructive statement the engine can emit is
   named - src/table.rs:587 (DROP NOT NULL), :627 (DROP TRIGGER),
   src/index.rs:143-148 (DROP INDEX), src/grant.rs:115-185 (REVOKE),
   src/security.rs:735,771,777 (DROP POLICY, DISABLE ROW LEVEL SECURITY) and
   src/sqlite.rs:746 (the rebuild's own DROP TABLE).

4. **Seven options and a security mode, and the four that guard a destructive
   class**
   Publishes MigrationOptions field by field from
   schema_guard/src/lib.rs:119-148 and corrects two counts: the struct now
   carries seven booleans plus an eighth field, security: SecurityMode (:148),
   so 'seven options' is stale, and of the seven only with_size_cut,
   with_index_drop, with_trigger_drop and with_revoke guard a destructive
   class - defaults asserted at src/lib.rs:426-430 and the builder's
   last-call-wins at :451, against the claim in
   dbinvent.github.io/where-rows-live.md Part 09.

5. **Fail-fast is the default: a refusal is an error carrying the SQL it
   declined**
   Settles what a refusal looks like to the engineer who hits it - seven
   numbered codes naming the table, the from and to values and the exact
   statement not run, and what without_failfast turns them into:
   schema_guard/locales/table.yml:46-... (SG-E044, E045, E046, E047, E061,
   E062, E063 in six languages) and the '-- SKIPPED (with_x=false)' writers in
   src/table.rs, src/index.rs and src/grant.rs.

6. **The primary-key defect: one missing clause from dropping every key**
   The chapter's centre - an incremental file that did not restate the primary
   key computed desired_pk = [] and read as a removal, so columns and keys
   disagreed about what absence means: schema_guard/src/table.rs:656-730 with
   commit 63721f9 of 2026-10-09 ('- if desired_pk != existing_pk' becoming '+
   if !desired_pk.is_empty() && desired_pk != existing_pk', +15/-1, no test
   added), narrative in where-rows-live.md Part 09.

7. **Why it surfaced as a build failure, and the one line that holds the
   regression**
   Merges the baseline's sections 6 and 7 because both are about how the
   defect was caught rather than paid for: the PK path sits behind
   with_index_drop, which defaults false, so the bug could only raise SG-E047
   (schema_guard/src/table.rs:691-729, the else branch that errors), and the
   whole verification of this class is one line present in both dumps -
   sge/examples/schemas/test2_result.sql:63-69 ('ADD CONSTRAINT
   test_ref_table_pkey PRIMARY KEY (id);' after an S2 that restates only
   `extra`), with where-rows-live.md Part 09's blast-radius sentence marked as
   the article's assertion.

8. **The NOT NULL that is dropped with no guard at all**
   The asymmetry the rule does not cover: a restated column whose YAML omits
   `nullable: false` reads as nullable and produces ALTER ... DROP NOT NULL
   unconditionally, behind none of the options and with its only exclusion
   `!dc.is_pk()` - schema_guard/src/column.rs:146 (`as_bool(constraint,
   "nullable", true)`), src/table.rs:584-593, the tested expectation in
   schema_guard/tests/plan.rs:24 ('one widened and its NOT NULL dropped'), and
   the same behaviour restated from the cluster's side in
   yt-cluster/sge_worker.md §2.

9. **`--etl=clean` is the one generated statement that deletes rows**
   NEW, and the bound on the chapter's central claim:
   cap/p4old/07-etl-extract-transform-load.md §3 calls clean load
   'единственная команда... которая генерирует SQL, который может удалять
   данные' and that still holds on the current build - sge/src/dbm_etl.rs:890
   ('DELETE FROM {} WHERE (pk) NOT IN (...)') is the only generated DELETE
   against a user table in either repository, it sits outside all four guards
   and outside fail-fast, its only brakes are the operator typing the flag,
   --snapshot_data narrowing it to named tables (dbm_etl.rs:500-512) and the
   dry run printing it (:886); the ETL rule table, the CSV NULL convention and
   the path-resolution matrix are 2.07's, and the cluster consequence is
   already collected in cap/p2/00_rollout.md.

10. **What the generator does not look at at all**
    The published restriction notices read as a refusal set rather than as
    caveats - `sql` and `constraint` added to an existing column or table
    produce no ALTER except for foreign keys, a composite primary key is
    honoured only on create, a snapshot keeps name, type and PK alone:
    sge/README.md §§'Schema/Table deploy by definition restriction notice' and
    'Schema snapshot restriction notice', with both still open in sge/TODO.md.

11. **Contract is two edits: the V script, and the declaration it has to
    leave**
    REVISED, and the one place the new material changes what the chapter tells
    an operator to do: yt-cluster/sge_worker.md:578 gives only half the rule
    ('Always an explicit sge script (V…sql), never a YAML schema'), and
    cap/p4old/02-pre-and-post-scripts-and-versioning.md §Final mix supplies
    the other half - the dropped entity must also be removed from the S file,
    or the next run's compare recreates it while the V, run once and recorded
    (sge/README.md:35), never runs again; one clause notes that
    non-destructive is not reversible (article 06's 'IF NOT EXISTS и UNDO
    перпендикулярны'), and the reverse path itself is handed to the reserved
    compatibility chapter.

12. **One replicated row sets the guards on every node**
    Settles where the options come from in a cluster and what that
    centralisation costs - `C sg_migration` is a synced config row, read once
    per migrate and parsed case-insensitively into MigrationOptions for every
    node's run, so one row relaxes the guards cluster-wide and no node can
    hold a stricter setting: sge/src/lib.rs:232-248 with its doc comment, the
    read at :361, the test
    `migration_options_follow_the_clusters_sg_migration` at :1123-1140, and
    the row's `security=lsr|rls` field at :190-200 and :1800-1826.

13. **The refusal set is the cluster's rule set, and that is why the gate
    never converges**
    MERGES the baseline's sections 12 and 13 and narrows them to this
    chapter's own payoff, because cap/p2/00_outline.md gives the gate's
    mixed-window operation to 2.14: what the generator declines to change is
    what the cluster declines to compare, and a background check could not
    converge a difference without turning the destructive defaults off, which
    it has no business doing - yt-cluster/ytserv/src/state/schema.rs:26-47
    (module contract and verdict table), :663 (only with_size_cut consulted)
    and :89-102 (Verdict), with yt-cluster/rdbm.md §6 ('a background path must
    never be able to set it').

14. **Where the argument fails**
    Eight concessions, each from a named file: the shipped rule is narrower
    than the author's own prose, since the article states the never-drop rule
    as an absolute while schema_guard/src/column.rs:146 with src/table.rs:587
    drops a NOT NULL unconditionally and src/sqlite.rs:746 and
    src/security.rs:771-777 drop objects of their own; the Google Docs export
    carries no date, so the article places the rule in the rdbm era but not
    before commit 63721f9, leaving 'the bug that made the rule explicit' as
    the defensible form; MigrationOptions has eight fields, not seven; the
    gate holds a version-pinned copy of the type rules
    (ytserv/src/state/schema.rs:215-232 against
    schema_guard/src/table.rs:1372+ and version.md 2.6.0) and reads one option
    of the seven; `without_failfast` in one replicated row would let every
    node's roll succeed while changing nothing; no test in schema_guard
    asserts any refusal code and the PK fix added none; and the example suite
    the 'destructive changes fail the build' claim depends on is run by
    sge/.github/workflows/e2e.yml, assertion E1 of run 46928947673.

15. **What follows**
    Hands off precisely and hands over what is not this chapter's: 2.07 for
    the ETL rules and paths behind the one destructive statement, 2.05 for the
    hybrid once contract has to be a script, 2.08 for how little a snapshot
    sees, 2.10 for the plan that makes a refusal cheap, 2.11 for
    expand/contract and the article's breaking-change list, 2.14 for the gate
    during a mixed window, 2.16 for the MySQL and SQLite paths, the security
    chapter cap/p2/00_outline.md proposes for the `security` mode's DROP
    POLICY - and sge/TODO.md entry 00 with sge/rollout.md (2026-12-01, whose
    diff and verdict shipped in 2.6.0 and whose YT Cluster part is written
    against it and in no release), the open item that would change this
    chapter's rule and which belongs to the two reserved rollout chapters,
    not here.

## What no source provides

- No test in schema_guard asserts a refusal: schema_guard/tests/ has no case
  for SG-E044/045/046/047/061/062/063, and commit 63721f9 added none. The
  'absent PK means unchanged' regression is covered only by the golden files
  in sge/examples/schemas - run by hand through sge/test-all.sh, and in CI by
  sge/.github/workflows/e2e.yml as assertion E1 of run 46928947673; SG-E044
  is asserted by that run's step Y1 and by nothing in schema_guard.
- No defect record for the primary-key bug beyond three artefacts - the code
  comment, the commit message 'agent and pk fixes' (2026-10-09) and
  where-rows-live Part 09's prose. No issue, no review note, no reproduction
  case.
- No measurement of anything in this chapter: no count of how often a refusal
  stops a build or a roll, no survey of which options real deployments enable,
  no figure for how many tables carry a composite key the generator will not
  alter after create. The chapter is shipped-and-tested throughout, measured
  nowhere - and the articles cannot supply a number, being design position and
  worked practice only.
- The article series is undated. The Google Docs exports carry no date and
  cap/p4old/README.md says the earlier 'use1-ru' instalment is not in the
  repository, so the rule's prose statement can be placed before the rdbm->sge
  rename but not before a specific commit. The chapter's priority claim is
  therefore ordinal, not dated.
- Nothing says what the `security` mode is guarded by.
  schema_guard/src/lib.rs:148 adds it to MigrationOptions and
  src/security.rs:771-777 emits DROP POLICY and DISABLE ROW LEVEL SECURITY
  under `lsr`, behind none of the seven booleans and outside fail-fast; the
  security declaration has no chapter at all (cap/p2/00_outline.md).
- `--etl=clean` has no end-to-end test and no stated cluster behaviour.
  sge/src/dbm_etl.rs's unit test asserts the key set a clean keeps ('the keys
  a clean keeps', the_databases_columns_shape_the_statements) but never the
  DELETE text at :890; sge/README.md documents no --etl at all; and
  yt-cluster/sge_worker.md does not say whether a roll may carry etl=clean -
  cap/p2/00_rollout.md derives the consequence rather than citing a source for
  it.
- No source establishes whether the ytserv copy of the type rules has ever
  produced a verdict different from the crate's. The staleness is visible;
  whether it ever turns an Amendable into a Differs is unobserved.
- Nothing documents the generator's behaviour when the YAML set itself differs
  between nodes - a table declared on some nodes and not others. The
  never-drop rule has no stated interaction with a divergent script set.
- The MySQL and SQLite paths are not covered. src/mysql.rs:468 and
  src/sqlite.rs:746,780 emit drops of their own and src/mysql.rs carries the
  same PK guard, but there is no equivalent of the restriction notices or the
  error-code set for them, so 2.16's 'one schema, several engines' cannot be
  anticipated here.

## In the contract, in no source read

- 'No DROP' as an absolute - including in the author's own prose.
  cap/p4old/02-...md §Final mix states it without qualification ('никогда не
  удаляет сущности, отсутствующие в файле схемы'), and the code contradicts
  the absolute at schema_guard/src/table.rs:587 with src/column.rs:146
  (unconditional DROP NOT NULL), src/sqlite.rs:746, src/security.rs:771-777,
  and under with_index_drop / with_trigger_drop / with_revoke. The defensible
  rule stays 'no DROP by default, and never for something merely absent'.
- where-rows-live Part 09's 'seven migration options, all defaulting to off,
  every one of them guarding a destructive class'. Four guard a destructive
  class; without_failfast converts a refusal into a logged skip;
  exclude_triggers suppresses trigger handling; with_ddl_retry concerns lock
  retries and sge turns it on from schema_transaction=retry
  (sge/src/lib.rs:241). And the count is now wrong as well:
  schema_guard/src/lib.rs:119-148 has eight fields.
- The thesis's 'the primary-key bug that proved the rule'. The article now
  gives the rule prose priority over the fix, but the export is undated and
  the comment and the clause arrive in the same commit (63721f9, 2026-10-09),
  so 'the bug that made the rule explicit in code' is as far as the sources
  go.
- where-rows-live Part 09's worked case, 'the schema file adds a single tr int
  column to an existing table'. In the repository `tr int` is declared in
  S1_0__schema.yaml and the incremental step in S2_0__schema.yaml adds `extra
  varchar(250)` to test_ref_table; the narrated file and the shipped example
  are not the same thing.
- 'Destructive changes fail the build' as a CI claim. sge/.github/workflows
  holds apt, audit, coverage, sbom, scout and trivy; none runs the examples,
  and schema_guard's CI asserts the defaults but exercises no refusal. The
  guard is real; the red build is an argument about what a pipeline would do.
- sge_worker.md §2's 'the cluster applies and checks by one setting'. One row,
  two readers: the gate consults only with_size_cut
  (ytserv/src/state/schema.rs:663), hard-codes the PK and NOT NULL rules, and
  holds a version-pinned copy of the type analysis.
- cap/p4old/06-...md's IF NOT EXISTS framing as a description of this
  generator. The article's idempotency argument is about a developer
  re-running plain SQL by hand; the generator's non-destructiveness is a
  different mechanism, and the article's 'у нас нет UNDO' argument is already
  collected for the reserved compatibility chapter in cap/p2/00_rollout.md.
  Refused as a section; kept as one clause.

## On the sources

Read all four articles in full rather than trusting the summary, and three of
the four claimed gains are there: 04 §Omnitool supplies the design position
the chapter had no source for ('только создание и добавление, и никогда
удаление'), which becomes new section 2 and reframes sections 3 and 4; 02
§Final mix supplies the missing operational half of the contract rule (remove
the entity from the S file too, or the next compare recreates it while the V,
run once per sge/README.md:35, never runs again) and states the never-drop
rule in prose in the rdbm era, which gives the rule ordinal priority over
commit 63721f9 but not a date, since the export carries none; and 07 §3
supplies the bound on the chapter's central claim as new section 9, verified
still true against the current build - sge/src/dbm_etl.rs:890 is the only
generated DELETE against a user table in either repository. I refused article
06 as a section: its UNDO argument is already collected for the reserved
rollout chapters in cap/p2/00_rollout.md, so it survives as one clause in
section 11, and I refused the articles' absolutes, keeping the chapter's
narrower 'no DROP by default, never for something merely absent'. Two
corrections the code forced independently of the articles: MigrationOptions
now has eight fields, not seven (schema_guard/src/lib.rs:148 adds security:
SecurityMode, whose lsr mode emits DROP POLICY at src/security.rs:771-777
behind none of the seven and outside fail-fast), and the sge test has moved to
src/lib.rs:1123. To stay at 15 sections I merged the baseline's 6+7 into one
and collapsed its two gate sections into one, narrowed to this chapter's
payoff, because cap/p2/00_outline.md gives the gate's mixed-window operation
to 2.14.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. YAML-схема описывает добавляемое, а не конечное состояние
2. Условие, при котором автогенерация допустима на проде: только создание и
   добавление
3. Для PostgreSQL генератор не выдаёт ни одного DROP от себя
4. Семь опций и режим security: разрушительное изменение охраняют только
   четыре
5. Отказ по умолчанию: ошибка несёт тот SQL, который не выполнили
6. Дефект первичного ключа: одно условие отделяло схему от удаления всех
   ключей
7. Почему это проявилось упавшей сборкой, а доказательством стала одна строка
   эталонного файла
8. NOT NULL снимается без всякой защиты
9. `--etl=clean` - единственный генерируемый запрос, который удаляет строки
10. На что генератор вообще не смотрит
11. Шаг contract - это две правки: скрипт V и объявление, которое он должен
    покинуть
12. Одна реплицируемая строка задаёт защиту на всех узлах
13. Правила отказов генератора - это правила кластера, и поэтому шлюз не
    сводит схемы сам
14. Где довод не работает
15. Что дальше
