---
published: false
---

# 2.05 Mixing declarative and imperative - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A hybrid schema is one directory, not two tools**
   Kept from the baseline, unchanged in claim: sge/README.md line 49 "Combines
   two ways" (declarative for rapid development with definition, comparison
   and versioning; imperative for full review and control with tracked,
   version- and tag-filtered script execution), realised as the runnable
   directory sge/examples/sql-and-yaml/ (P1_0__sp.sql, S1_0__schema.yaml,
   S2_0__schema.yaml, V1_0__table.sql, V2_0__table.sql, R1_0__table.sql,
   after.sql, test.sh with committed test_result.yaml and test_result.sql),
   with sge/docs/README.md's file-kind legend (S schema, V version, R
   re-runnable, P pre-deploy, D data) and the cross-links in
   sge/examples/versions/README.md and sge/examples/schemas/README.md. Status:
   shipped and tested. p4old/02-pre-and-post-scripts-and-versioning.md figure
   2-2 (cap/p4old/img/2-2.png) is the author's own picture of the same
   directory as one pipeline - design illustration, not evidence.

2. **Which half you reach for is a question about the project's stage, not
   about the object**
   NEW, and the section the baseline most needed:
   cap/p4old/04-from-pet-project-to-production.md §Omnitool is the argument
   under sge/README.md's one line, with three named reasons on each side -
   declarative while the schema changes daily and generation speeds parallel
   work, while other people's changes are read far more easily in a structured
   file than in SQL or in program code, and while the whole structure fits one
   file; controlled scripts once the database carries load, because every
   statement that will run must be known in advance (reviewed once on pre-prod
   rather than dry-run every time), because any generation must be additive
   only and never destructive or incompatible, and because schema-changing and
   application accounts must be separate. This is a routing criterion keyed to
   the project's stage, a different axis from every other section; the
   privilege-separation reason is handed to the part's unowned security
   chapter. Status: design position, the author's own, predating the current
   code and repeating nowhere in sge, schema_guard or yt-cluster.

3. **P before S: the YAML may reference what it has no syntax to create**
   Kept and strengthened from one worked pair to two: sge/man/en.h2m §1 states
   the within-version order (P, S, V, R, after) and
   sge/examples/sql-and-yaml/P1_0__sp.sql creates set_updated_at() and the
   uuid-ossp extension that S1_0__schema.yaml then names in proc: and
   defaultValue: uuid_generate_v4();
   p4old/02-pre-and-post-scripts-and-versioning.md adds a second, independent
   pair - P1__prepare.sql creating make_lower_email() and uuid-ossp against an
   S file whose trigger carries proc: make_lower_email() and whose id column
   carries defaultValue: uuid_generate_v4(). Honest correction to the brief:
   P1_0__sp.sql's own comment already states the intent ("useful to create
   objects used by the schema defined in YAML files, such as: stored
   procedures, function, extensions"), so the article turns one example into
   two rather than supplying the design intent. The order itself is chapter
   03's; this section keeps only the hybrid consequence.

4. **Views, functions and sequences are not declarable - and that was meant to
   change**
   Kept and extended at the end: schema_guard/agent.md Trap 8 draws the
   boundary (data_file, the table transaction key, pg_partman and the
   schema-level roles, functions, procedures, views, sequences are parsed and
   not acted on; a schema-level owner is not used either), and the keys are
   genuinely in the validator at schema_guard/src/schema.yaml lines 34-46 - so
   everything on that list reaches the database only through a P, V or R
   script. Extension from
   p4old/03-developing-and-deploying-code-in-the-database.md, the author's
   marginal note: the format was meant to carry a function's body, structured,
   or a git link to it, which moves functions:/procedures: from "parsed and
   does nothing" to design, not built - and must be printed as design. The two
   nuances stay: sge does act on data_file (sge/man/en.h2m §12) and on
   transaction: table (sge/README.md §Schema files).

5. **A change the diff cannot see belongs in a versioned script**
   Kept unchanged - the DDL routing rule for the four changes the declarative
   layer silently will not make, from schema_guard/agent.md §What it generates
   (database nullable and YAML nullable: false produces nothing; a changed
   defaultValue produces nothing) plus Traps 2, 3 and 10 (a column first
   deployed nullable stays nullable; a NOT NULL column added to a table with
   rows needs a defaultValue; a changed sql suffix does nothing) and
   sge/README.md §Schema/Table deploy by definition restriction notice (a
   composite primary key exists only at create). Each is a V script or it is
   nothing. Status: shipped mechanism, the traps marked verified in the code.

6. **Where in-database code goes: R while the schema holds still, a versioned
   R when it moves**
   NEW, and the hybrid-routing half the baseline's §4 lacked, from
   p4old/03-developing-and-deploying-code-in-the-database.md: the R script's
   job is CREATE OR REPLACE FUNCTION, and R itself splits two ways - a
   re-runnable R for a fix or an addition that needs no schema change (the
   file is edited, no new file appears), a versioned R when the body depends
   on the schema change, with the trigger function that reads the table's own
   context as the named hard case; keep backward compatibility inside an R.
   The repository demonstrates only the first contract, at sge/examples/sp/
   (R1__sp.sql overwritten between two runs, the new return value asserted in
   test1_result.txt / test2_result.txt). Status: the mechanism is shipped and
   tested; the routing rule is the author's design position, stated nowhere in
   the repositories.

7. **Three mutability contracts, and the SQL that has to survive a second
   run**
   Kept, and now with the practice the baseline's §13 conceded did not exist.
   The contracts, from sge/man/en.h2m §1: a P or V script fails the migration
   when its file changed after it ran (--checksum=no turns the check off), R
   re-runs whenever its file changes, an S file is compared with the database
   on every run and is meant to be edited. The practice, from
   p4old/02-pre-and-post-scripts-and-versioning.md and repeated in p4old/03:
   write SQL that is safe to run twice, because a script that opted out of the
   single transaction and failed partway is re-executed from the first line of
   the file and can stop earlier than it did before - hence ADD COLUMN IF NOT
   EXISTS and the guarded forms, with the asymmetry named in the next section
   but one. Status: contracts shipped and tested; the practice asserted, the
   author's own, measured by nothing and exercised by no test in sge.

8. **Two developers, one column each: what the two models do to a merge**
   Kept and finally completable, but only from the articles.
   sge/docs/README.md plus S1_0__schema.yaml, S1_0__schema_alise.yaml,
   S1_0__schema_john.yaml and V1_0__schema_alise.sql / V1_0__schema_john.sql
   hold the comparison in principle, and schema_guard/yaml.md line 9 carries
   the claim the script pair does not make ("Aggregate changes from multiple
   commiters and tolerate to execution order"). Corrected 2026-12-02: the two
   YAML files in the repository hold a column each again - alise name
   varchar(60), john code varchar(3) - repaired in 2.6.0 and asserted by case
   E2 of sge/e2e/run.sh, so the repository does carry the comparison's middle
   step. The article's intermediate states remain as
   p4old/01-parallel-backend-development.md figures 1-3 (base to Alice), 1-4
   (base to John), 1-5 (Alice against John, the merge conflict) and 1-6 (the
   merged file), at cap/p4old/img/. Status: shipped mechanism; the worked
   sequence is the author's screenshots, which are illustration and not
   measurement.

9. **What one script per ticket costs, and the collision it hides**
   NEW, both halves from p4old/01-parallel-backend-development.md, and
   together the chapter's sharpest review argument. The cost case, four
   numbered points: the CREATE script cannot be reused because the table may
   already exist and re-running it, even guarded, adds no column; ADD COLUMN
   IF NOT EXISTS exists while ALTER COLUMN ... IF EXISTS does not, so a
   guarded alteration has to be re-stated in every file that touches the
   column; DROP COLUMN IF EXISTS either loses data or fails on a foreign-key
   reference; so every such change lives in its own file per ticket, against
   one YAML file describing the table. The collision: two authors declaring
   the same column name with different types is inadmissible, and the merged
   declaration makes it a text conflict a reviewer must resolve, while two
   separate scripts produce no text conflict at all and the clash is first
   seen when the second script runs. Honest limit: the repository's
   V1_0__schema_alise.sql and V1_0__schema_john.sql carry no IF NOT EXISTS, so
   the guarded-alteration argument has no artefact behind it. Status: design
   position, dated, no measurement.

10. **Two hazards, one in each direction**
    The baseline's §5 kept, and the second hazard the baseline's gap list said
    flatly it did not have. Direction one, derived: schema_guard/agent.md
    records "database NOT NULL, YAML nullable -> ALTER COLUMN ... DROP NOT
    NULL" and yt-cluster/sge_worker.md line 148 says the same of a cluster
    deploy under default options ("a NOT NULL the YAML does not have is
    dropped"), so a constraint a V script added is removed by the next S
    deploy of a file that declares the column without nullable: false.
    Direction two, from p4old/02-pre-and-post-scripts-and-versioning.md §Final
    mix, attributable and with the author's own remedy: an S file declares a
    table or column, a later SQL script drops it, and the next run recreates
    it, because the S file is compared with the database on every run while a
    V will not re-run and an unchanged R will not either - the remedy is to
    remove the entity from the S file, not merely to drop it in SQL, and the
    article restates the rule underneath (a YAML deploy never drops what the
    file omits). Status: both derived or asserted; no example and no test in
    sge exercises either round trip. The expand-and-contract rule itself stays
    with chapter 12 and the no-DROP rule with chapter 05.

11. **One run is not one transaction, and the controls come in a symmetric
    pair**
    The baseline's §9, reshaped by
    p4old/02-pre-and-post-scripts-and-versioning.md from two unrelated
    commit-boundary facts into one deliberate design: YAML goes through
    schema_guard_tokio on a driver connection inside a transaction while SQL
    scripts go through psql, a separate process (sge/agent.md §What it is), so
    a mixed run has at least two commit boundaries - and each side is
    controlled either per file or per run. SQL side: psql runs with
    --single-transaction by default, a first-line comment
    --single-transaction=false opts a file out, and
    --version_transaction=single|statement overrides per run
    (sge/src/i18n/en_clc.yaml lines 233-242, implemented at
    sge/src/dbm_log.rs:379-388, the first-line reader unit-tested at
    dbm_log.rs:1006). YAML side: a table's own transaction: table or
    --schema_transaction=file|table|retry per run (sge/README.md §Schema
    files, sge/src/i18n/en_clc.yaml). Correction to the article: the code
    reads the opt-out only for V files (source_type == 'V'), so the pair is
    not as symmetric as the article presents it. schema_guard/agent.md adds
    that failfast is the default and that concurrently: true cannot run inside
    the transaction at all (Trap 5).

12. **The two silent skips a hybrid invites**
    Kept unchanged, from schema_guard/agent.md Traps 6 and 7: a foreign key is
    added only when the referenced table is in the same YAML run, its primary
    key read from the YAML and not from the database, so an FK pointing at a
    table a V script created is skipped without an error; and data rows are
    inserted only in a run where that table had a DDL change, so dictionary
    rows added to an unchanged table do not arrive. Both produce no error,
    which is why they are review items and not operational ones. Status:
    shipped behaviour, marked verified in the code; demonstrated by no
    example.

13. **What the record does not say: no provenance in the snapshot, no body in
    the history row**
    The baseline's §11 merged with a NEW second half, and the baseline's
    --jira_prefix material handed to chapter 11. The snapshot: in
    sge/examples/sql-and-yaml/test_result.yaml the column extra (added by
    V1_0__table.sql) stands at lines 108-111 indistinguishable from the
    columns S1_0__schema.yaml declared, S2_0__schema.yaml does not mention it
    and does not lose it, test.sh diffs both the YAML snapshot and a filtered
    pg_dump against committed expectations, and sge/README.md §Schema snapshot
    restriction notice bounds what a snapshot reads back at all. The history
    row: sge/src/hl_table.yaml declares sge_history with source, source_type,
    version, checksum, script_tag, size and the rest, and no column for the
    body, so the row says which file ran and not what code is installed -
    which is the actual stated purpose of the comment habit
    p4old/03-developing-and-deploying-code-in-the-database.md asks for and
    sge/examples/sp/sp_first.sql demonstrates ("put comments, ticket number,
    version or any information about the code"): the version-and-ticket
    comment inside the function is the only way to learn which code version a
    given database runs. Status: snapshot shipped and tested; the comment
    habit asserted, the author's practice, enforced by nothing.

14. **Where the argument fails**
    Rewritten: the baseline's central concession - that no document anywhere
    states best practices for a hybrid schema, so every practice is derived
    from two reference tables - no longer holds, because p4old/01 to p4old/04
    are the author's own stated practices and routing criteria, publishable as
    a dated design position. What is conceded instead: those practices are
    asserted and not measured, their figures are document screenshots and not
    benchmarks, they name the product by its older name and predate the
    current code, and no source enumerates them as a practice set; nothing
    measures whether a hybrid schema is reviewed better than either pure
    model; no linter, validator or report cross-checks that a V script agrees
    with an S file, and neither hazard in §10 has an example or a test; the
    repository's own merge comparison has its intermediate state back
    (sge/docs, a column each, asserted by case E2); and
    yt-cluster/sge_worker.md §2 lists
    dry_run* and snapshot* as "not part of a roll", so every review artefact
    in this chapter is the single-node one.

15. **What follows**
    Hands off, and hands back: chapter 03 owns the script-type letters, the
    within-version order and the history columns; chapter 04 the review
    argument for a declaration as code; chapter 05 the no-DROP rule and the
    type-change refusals; chapter 07 the templates and the sql: escape hatch
    plus the comment and escaping mechanics this chapter no longer carries;
    chapter 08 the dictionary rows Trap 7 disqualified from the S file;
    chapter 09 the snapshot and the cross-environment compare; chapter 11 the
    plan, --jira_prefix grouping and the double check; chapter 12 expand and
    contract. Handed over outside this chapter: p4old/03's rollback argument
    (dangerous and unnecessary on production; the rollback-like checksum wipe)
    belongs to the part's unowned undo question; p4old/04's two-phase and
    blue-green deploy belongs to chapters 12 and 13 and possibly to the two
    reserved rollout chapters, which are specified elsewhere and are not
    invented here; p4old/04's privileged-against-application account split
    belongs to the security chapter nobody yet owns.

## What no source provides

- No measurement of reviewability, still. The four articles are design
  position and worked practice; their figures are Google Docs screenshots of a
  diff, not benchmarks. Nothing anywhere reports review time, reviewer error
  rate or an incident caused by a hybrid schema, so no comparative claim about
  hybrid against either pure model can be made.
- No tooling cross-checks the two halves. No linter, validator or report in
  sge, schema_guard or yt-cluster tells an operator that a V script
  contradicts an S file, or that the next S deploy will drop a NOT NULL a V
  script added.
- Neither hazard in §10 has an example or a test. sge/examples/sql-and-yaml/
  covers happy paths only: nothing runs a V and then an S in one directory and
  shows the constraint dropped, and nothing shows an entity dropped in SQL and
  recreated by the next comparison. Both are now attributable to the author
  rather than derived, which is an improvement in provenance and not in
  evidence.
- Settled 2026-12-02, the other way: the repository has the merge case's
  intermediate state. sge/docs/S1_0__schema_alise.yaml adds name varchar(60)
  and S1_0__schema_john.yaml adds code varchar(3) to the base, which is one of
  2.6.0's fixes, so §8 shows 'a column each' from the repository and case E2
  of sge/e2e/run.sh asserts the merge of the two. The article figures
  p4old/img/1-3.png to 1-6.png are illustration beside it, not the only
  record.
- The articles' SQL is not runnable as printed and must not be reproduced
  verbatim: ADD COLUMN IF NOT EXIST (missing S) in p4old/01, and CREATE INDEX
  iemails ON emails; with no column list in p4old/02. The repository's
  V1_0__schema_alise.sql and V1_0__schema_john.sql carry no IF NOT EXISTS at
  all, so the guarded-alteration cost argument has no repository artefact
  behind it.
- No statement of when a hybrid is collapsed back to one model. p4old/04 gives
  a direction of travel (declarative early, controlled scripts under load) but
  names no trigger, no threshold and no procedure, and does not say the
  declarative half is dropped - so the criterion is a tendency, not a rule.
- The stage criterion is undated against the current code and repeated nowhere
  in the repositories. p4old/04 predates the present naming and no file in
  sge, schema_guard or yt-cluster restates it, so it cannot be presented as
  the product's documented guidance.
- The transaction controls are less symmetric than the article's framing.
  sge/src/dbm_log.rs:379 reads the opt-out only when source_type == 'V', so a
  P, S or R file always runs in one transaction, while the YAML side's
  --schema_transaction takes three values (file, table, retry) against the SQL
  side's two. §11 has to say so.
- No measured or tested claim about a mixed run's commit boundaries. The
  two-boundary fact comes from sge/agent.md's architecture description, and no
  test exercises a V script failing after a successful S deploy in the same
  run.
- No directory-layout guidance for a large hybrid schema - one S file or many,
  how to name and order them, where V scripts live relative to them. sge reads
  several schema files and the ordering consequence is stated only for
  security declarations.
- p4old/README.md, which PLAN.md says records which chapters each article
  feeds, does not exist in cap/p4old/. Seven extracted articles and sixteen
  figures are there; the mapping file is not.

## In the contract, in no source read

- 'The practices that keep a hybrid schema reviewable' as an enumerated,
  product-documented practice set. The articles state practices and the
  concession changes shape, but no source lists them as such, and nothing
  measures reviewability. The chapter must label every practice asserted, the
  author's own, and dated.
- Any claim that the hybrid model is easier, safer or better reviewed than
  either model used alone. No source compares them on any measure, and the
  articles argue a position rather than report one.
- Any claim about how Flyway or Liquibase handle mixed declarative and
  imperative schemas. PLAN.md row 02 names a dbinvent.com/rdbm comparison and
  cap/p4old/06-migrating-from-flyway-and-liquibase.md exists, but both belong
  to chapter 02; a comparison written from here would be invention.
- Any claim that the schema format carries a function's body or a git link to
  it. p4old/03's marginal note is the author's intent only;
  schema_guard/agent.md Trap 8 says functions:, procedures:, views: and
  sequences: are parsed and not acted on, and schema_guard/src/schema.yaml
  merely admits the keys. Print it as design, not built.
- Any claim that a mixed run rolls back as one unit. YAML and psql commit
  separately (sge/agent.md), and nothing in the sources gives a mixed run a
  single boundary.
- Any claim that the rolling deploy treats S and V differently.
  yt-cluster/sge_worker.md §1 says each node runs an ordinary sge run; chapter
  13 and the two reserved rollout chapters own the roll.
- Any hybrid-specific drop hazard beyond the two in §10. with_index_drop and
  with_trigger_drop apply to an index or trigger whose definition changed and
  with_revoke to a privilege no longer granted; 'absent means unchanged' holds
  and chapter 05 owns it.
- PLAN.md row 2.05's source cell, '`sge/README.md` §sql-and-yaml, examples',
  names a section that does not exist. The material is sge/README.md line 49
  plus the directory sge/examples/sql-and-yaml/, and the row should add
  schema_guard/agent.md, sge/man/en.h2m, sge/src/hl_table.yaml, sge/docs/ and
  p4old/01 to p4old/04. The row cannot be fixed from inside the chapter.

## On the sources

I read all four articles in full rather than trusting the brief, and checked
every repository claim against sge and schema_guard. Three of the four claimed
gains are there and are substantial:
p4old/04-from-pet-project-to-production.md supplies the stage-based routing
criterion that the baseline's §1 had only as a single README line and becomes
a new §2; p4old/01-parallel-backend-development.md supplies the four-point
cost case against one script per ticket and the same-name-different-type
collision, which together become a new §9 and are the review argument the
chapter's contract was short of; and
p4old/02-pre-and-post-scripts-and-versioning.md supplies the second,
opposite-direction hazard with the author's own remedy (remove the entity from
the S file) plus the re-runnable-safe-SQL practice and the symmetric framing
of the transaction controls.
p4old/03-developing-and-deploying-code-in-the-database.md supplies the
hybrid-routing rule for in-database code (new §6) and the stated purpose of
the version-and-ticket comment, which pairs with sge/src/hl_table.yaml having
no column for a function body. Taken together these let §14 drop the
baseline's flat concession that no source states practices for a hybrid schema
- the author's own articles do - while keeping every honest limit: asserted,
not measured, dated, and named by the product's older name. What I refused:
the brief's claim that article 02 turns §3 from an artefact into a stated
design intent is overstated, because sge/examples/sql-and-yaml/P1_0__sp.sql's
own comment already states that intent, so the article adds a second worked
pair and no more; the brief's claim that the type collision 'reaches the
database' silently, which it does not - the second script fails when it runs,
and what the declarative model buys is that the clash is a text conflict at
review time instead; and the article's framing of the transaction controls as
a matched pair, since sge/src/dbm_log.rs:379 reads the first-line opt-out only
for V files. I also refused to reproduce the articles' two unrunnable SQL
fragments (ADD COLUMN IF NOT EXIST, CREATE INDEX iemails ON emails;), dropped
the baseline's §7 (a schema file is code) and the --jira_prefix half of its
§12 because p2/00_outline.md assigns both to chapters 04, 07 and 11, and
handed p4old/03's rollback argument, p4old/04's two-phase and blue-green
deploy and its privileged-account split to the part's undo question, to
chapters 12 and 13 or the two reserved rollout chapters, and to the unowned
security chapter rather than keeping them. Two factual corrections to the
baseline's own source note: it cites sge/examples/docs/README.md, which does
not exist (the files are in sge/docs/), and the two developer YAML files there
were byte-identical when this outline was written, which is no longer so - they
hold a column each as of 2.6.0, and the chapter's merge case has its
repository artefact for the middle step.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Гибридная схема - это один каталог, а не два инструмента
2. С какой половины начинать - вопрос стадии проекта, а не типа объекта
3. P перед S: YAML вправе ссылаться на то, что не умеет создавать
4. Представления, функции и последовательности не объявляются - а задумывалось
   иначе
5. Изменение, невидимое для diff, должно уйти в версионный скрипт
6. Куда попадает код в базе: R, пока схема стоит, версионный R, когда она
   меняется
7. Три контракта изменяемости и SQL, который обязан выдержать второй запуск
8. Двое разработчиков, по колонке каждый: что две модели делают со слиянием
9. Чего стоит «один скрипт на тикет» и какое столкновение он прячет
10. Две опасности, по одной в каждую сторону
11. Один запуск - не одна транзакция, и у рычагов симметричная пара
12. Два молчаливых пропуска, которые провоцирует гибрид
13. Чего не говорит запись: ни происхождения в снимке, ни тела в истории
14. Где довод не работает
15. Что дальше
