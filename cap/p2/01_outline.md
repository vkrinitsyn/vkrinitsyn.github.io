---
published: false
---

# 2.01 The industry standard, and what is kept - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 25 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **The standard is four properties, not a tool**
   Keeps the baseline's frame - an ordered set of immutable files, the history
   kept in the target database itself, a checksum per file, promotion as
   replay of an artifact that already ran - from
   vkrinitsyn.github.io/yt/pillars.md pillar 18, the NOTE block and Key
   features of sge/README.md and the hero copy of
   dbinvent/scripts/content/sge.mjs, and now adds the author's own one-line
   statement of what both competitors are for (tracking script execution so a
   script is not run twice) from
   cap/p4old/06-migrating-from-flyway-and-liquibase.md §"Разница между ФВ и
   ЛБ"; status asserted throughout.

2. **Flyway's file names run unchanged - and where that stops**
   Merges baseline sections 2 and 3 into the one tested compatibility claim
   and its sharp edge: the [flyway]-tagged test flyway_file_names_parse,
   FileFilter::parse_type and semver_parse in sge/src/dbm_files.rs
   (V1_2__init.sql is 1.2, V3__more.sql is 3.0.0, R__view.sql is version 0
   that no --target filters out, a sub-directory parses the same; x.y is
   refused, a four-part version is derived to be an error), plus the
   deliberate refusal of an SQL snapshot file - an S prefix is a YAML schema
   and nothing else, which cap/p4old/06 states as a position ("концепция очень
   спорная", use YAML) and the .yaml file_type on schema_deploy in
   sge/src/dbm_files.rs enforces.

3. **Liquibase's changeset chain is the part that is refused**
   Unchanged from the baseline as the statement of the refusal - no predefined
   linked list of changesets, no unique version or order required on a schema
   file, one mutable YAML file per database rather than a changelog that grows
   forever, and the declarative side diffed and merged as text - from the
   Declarative feature list of dbinvent/scripts/content/sge.mjs, with the
   mechanism now carried by the next section and the file itself
   forward-referenced to ch. 04.

4. **The guard that does not exist, and the files that multiply**
   The new why behind that refusal, entirely from
   cap/p4old/01-parallel-backend-development.md: ADD COLUMN IF NOT EXISTS
   exists and ALTER COLUMN ... IF EXISTS does not, so a re-runnable alteration
   cannot be written cleanly and the attempted-create guard has to be copied
   into every file; DROP COLUMN IF EXISTS can delete data or fail on a foreign
   key; a task therefore gets its own file and the file count grows per ticket
   against one declaration; and one clause only on the article's sharpest
   observation, that two concurrent column additions in the script model
   produce no merge conflict at all - the article's defect, with the merge
   case itself left to ch. 06. Status: the author's own assertion and worked
   example, nothing measured, and the article names neither Flyway nor
   Liquibase, so none of it may be printed as a statement about either tool's
   behaviour.

5. **The second refusal: no UNDO, and what is rehearsed instead**
   The undo path as the chapter's second named divergence, now on the record
   rather than by silence:
   cap/p4old/03-developing-and-deploying-code-in-the-database.md §"Пару слов о
   Rollback" (a manual rollback invites a version typo that deletes
   everything; dropping added tables and columns on production can be worse
   than honouring backward compatibility; a rollback script needs the same
   testing as a deploy script, including the "are we still using this"
   judgement only production can answer; backup-deploy-restore is the thing
   worth rehearsing, with regular pushback of production schema and data,
   cleansed and obfuscated, off production) and cap/p4old/06 §"Сравнение с
   процессом деплоя" (never on PROD; the scripts are written and never run; an
   UNDO is a forward script to a believed-prior state, not a restoration; the
   app shipped after the schema needs the column, and data written since the
   roll would go with it). Verified still true of the code: source_type is
   documented P/S/V/R/A with no U in sge/src/hl_table.yaml, Kind is S/V/R only
   in sge/src/xdb.rs, and the single "rollback" in sge/README.md line 75 is a
   transaction's.

6. **The comparison table, read honestly**
   The ten rows of dbinvent/scripts/content/sge.mjs block #why-us2 sorted into
   real capability differences, category differences where "No" means "not
   that tool's job" and the one packaging fact, with two additions: the
   schema-comparison row's competitor half from cap/p4old/06 §"Разница между
   ФВ и ЛБ" (Flyway tracks migrated versions only; Liquibase diffs two live
   databases and generates the migration between them; this tool writes the
   schema to text files that can be compared in any order, edited and deployed
   - two live databases against two texts, which ch. 09 states one-sidedly),
   and the licensing row folded in from the baseline's own section, MIT with
   no key, activation or expiry against "community edition only", beside the
   honest note that the product's older examples repository still describes a
   license check (rdbm-dbi/README.md). The table remains the vendor's own,
   undated and naming no competitor version.

7. **Liquibase's YAML, key by key**
   Fills the baseline's own gap that Liquibase exists in the sources as five
   table rows: the six-row mapping of cap/p4old/06 §"Использование на
   существующем проекте Liquibase" - databaseChangeLog to database, changeSet
   to schema (with schemaName and owner), changes to tables, id and author
   unused, createTable/addColumn to table, column:constraints to
   column:constraint with foreignKey.references and foreignKey.sql - plus
   defaultValue, description and sql as additional fields, and the article's
   note that the YAML is validated against an internal schema so a wrong
   indent or key fails the deploy. Every row checked against
   schema_guard/src/schema.yaml (uri: database, uri: schema with
   schemaName/owner/tables) and schema_guard/src/column.rs (defaultValue,
   description, sql, constraint with foreignKey.references and .sql) and still
   exact.

8. **No JVM, no JDBC: one 10 MB binary and the programs it calls instead**
   Merges the baseline's packaging, psql and credential sections into one: a
   musl-static sge of about 10 MB, an Alpine image of about 12 MB, the same
   version in five forms, no JVM, no Python, no NodeJS, Linux x86-64 only
   (sge/README.md §§Packages, Key features, the FAQ system-requirements
   answer, pillar 30); the price of replacing JDBC, that psql must be
   installed beside the binary, that the limitation line says Postgres only,
   and that the image carries psql but deliberately no sqlite3 or
   mariadb-client because their Alpine packages have unfixed HIGH CVEs
   (sge/README.md §§Features, Limitations, Packages); and the design reason
   that is not binary size - git is shelled out for the same reason psql is,
   so ssh-agent, credential helpers, ~/.gitconfig, insteadOf rewrites, proxies
   and CA bundles already work and there is no second authentication model
   (sge/README.md §"Git as a script source", module comments of
   sge/src/dbm_git.rs), with ch. 10 taking the sources themselves.

9. **The migrator is a separate binary, or a failed script is the outage**
   The "what is kept" argument the chapter previously made only as "no JVM",
   from cap/p4old/04-from-pet-project-to-production.md §Omnitool point 2: if
   the schema-change code lives inside the application and the application has
   to restart, a failing script delays the restart and the delay is the
   outage, so either the migrator has its own lifecycle or the application
   must support two copies running - with the article's two companion points,
   that production wants every script controlled rather than generated at
   start-up, and that the schema-changing account is separated from the
   account the application runs as; reinforced by cap/p4old/06 §"Правильный
   CI/CD" items 1-3 (less downtime, credentials with schema access never in
   the application, database then check then application then check). Status:
   the author's assertion, no restart timing and no incident anywhere; the
   framing that Flyway, Liquibase, Rails, Django and EF all share the
   embedded-migrator model is the book's background - the article names none
   of them.

10. **One tool for many databases, and a history database of its own**
    The adoption model the chapter never argued, from
    cap/p4old/05-microservices-devops-and-monitoring.md: migration as an
    out-of-band tool run against many service databases rather than a library
    compiled into each service, because the reason given is not loading every
    microservice with deploy settings and deploy algorithms (and cap/p4old/06
    §"Правильный CI/CD" item 4, microservice ready); the article's own
    mechanism for it is the dedicated history database, which is shipped -
    logdb=primary or a copy, logdb_url and the logdb_* keys, the target column
    that identifies which database a row is about and db_target defaulting to
    host/db_name (sge/README.md line 70, sge/src/dbm_cfg.rs, sge/src/lib.rs,
    sge/src/hl_table.yaml) - while the article's web page for reading schema
    versions across environments is an idea with no code behind it. Status:
    design position asserted, the logdb keys shipped with config-parse tests,
    the comparison of the two adoption models unmeasured.

11. **The checksum is kept, the refusal is optional; clearing it is all there
    is of a rollback**
    The baseline's sharpest divergence, with its operator-facing half added: a
    script's checksum is the base64 of its MD5 recorded per history row, a V
    or P script that changed after it ran is refused only when checksum=true
    and otherwise silently passed over, while the newer per-engine path
    refuses it outright (sge/src/dbm_log.rs StatementLog::deploy with
    cfg.get_bool("checksum", false), hash_md5 and the [md5] and [checksum]
    tests; Decision::Changed in sge/src/xdb.rs) - and cap/p4old/03 §"Но
    все-же: ролбак-лайк" states the practice that answers Flyway repair and
    Liquibase clearCheckSums, clearing the checksum on the history row so the
    next migrate re-deploys that function, which the code bears out because a
    matching checksum is the only skip and a non-V/P type with a different one
    is re-run. The competitor commands are background; the practice is the
    article's, and there is no repair subcommand - the commands are migrate,
    prepare, plan, snapshot, info (sge/src/main.rs). The article's own
    marginal caveat belongs here too: a schema file changed without a new
    number leaves nothing to go back to.

12. **Taking over a database that already runs: prepare, baseline, and a
    second folder**
    Merges the baseline's prepare/baseline section with the adoption path the
    gap list said no source described: prepare creates the history table and
    nothing else, the baseline row carries source baseline with no checksum
    and is the row the migration locks and the version check reads, and the
    table may be named whatever the config says (sge/README.md §Usage,
    sge/examples/baseline/README.md with its test.cfg and test.sh, the
    BASELINE handling in sge/src/dbm_log.rs, and the §"Upgrading from rdbm"
    warning about --table=rdbm_history); then cap/p4old/06 §§"Использование на
    существующем проекте" and "... Flyway": existing R/V/P files go into a
    different folder so nothing is re-run, Flyway keeps running in parallel
    until all its scripts are in production, and new scripts go to the new
    tool - an adoption path that deliberately never reads
    flyway_schema_history, with out-of-order insertion accepted (decide in
    sge/src/xdb.rs runs any file the history has not seen).

13. **Where the single-database model stops: the cluster**
    Kept but trimmed to the limit of the standard rather than the mechanism of
    the roll: the Flyway model assumes one database, a rolling migration means
    the cluster serves a mixed schema for the whole roll, sge connects to no
    peer, and the node-by-node rolling is YT Cluster's own worker - design,
    with its code written against sge 2.6.0 and not in a release, and no
    public check behind it (sge/README.md §YT Cluster - the yt_cluster and
    yt_config_table keys, the C sg_migration list, the boxed warning that
    migrations rolled this way must be backward compatible, and the note that
    src/dbm_yt.rs is not a public API - plus sge/TODO.md item 00 and pillar
    19). The roll itself, restricting a rollout to a cluster and checking node
    and version compatibility are ch. 13's and the two reserved chapters',
    named and handed over here, not previewed.

14. **Where the argument fails**
    Concedes, with the new material's own weaknesses added to the baseline's:
    the comparison table is the vendor's own, undated and naming no competitor
    version, and the five articles name no version either - the extracted
    files carry no date line, only article 01's link to the earlier
    instalment; "full replacement of flyway" is tested only at the file-name
    parse, with no Flyway corpus applied end to end and no import of
    flyway_schema_history by design; the model's main safety property is off
    by default on the PostgreSQL path; a four-part version is refused;
    PostgreSQL plus psql plus Linux x86-64 is the whole supported surface; the
    refusal of UNDO, the case against the embedded migrator and the
    out-of-band adoption model are all the author's design position with no
    measurement, no incident and no restart timing behind them, and an article
    screenshot (cap/p4old/img/) is an illustration, not a benchmark; nothing
    anywhere prices the dropped JVM; and the articles speak of the product
    under its older name, which the book maps forward and never prints as
    current. Sources: sge/src/dbm_files.rs, sge/src/dbm_log.rs, sge/TODO.md,
    dbinvent/scripts/content/sge.mjs, cap/p4old/01, 03, 04, 05, 06.

15. **What follows**
    Hands off what the chapter deliberately does not spend: ch. 03 the script
    types, their order and the history row (and the per-row detail of the
    separate history database introduced here); ch. 04 the declarative file
    that has no version at all, and the history table declared in the format
    the tool deploys, which is ch. 04's argument and only a clause here; ch.
    06 the two-developers merge case; ch. 10 where the scripts come from; ch.
    11 the plan and the double check; ch. 12 backward compatibility, which
    takes the two-phase deploy, the blue-green and canary sequencing and the
    no-renames/no-type-change definition from cap/p4old/04; ch. 13 and the two
    reserved chapters the roll, the restriction to a cluster and the
    node-and-version compatibility check that cap/p4old/06 raises as item 5 of
    its CI/CD list. Backed by cap/PLAN.md §4 and cap/p2/00-part.md.

## What no source provides

- No dated or independent benchmark of the comparison:
  dbinvent/scripts/content/sge.mjs #why-us2 names no Flyway or Liquibase
  version and carries no date, and the five articles name no version either -
  the extracted cap/p4old/NN-*.md files carry no date line at all, only
  article 01's link to the earlier use1-ru instalment - so nothing establishes
  that any row or any contrast is still true of current competitor releases.
- No measurement of the JVM's cost anywhere: the articles argue the model and
  never price it, and no startup, memory or install-footprint number exists
  for Flyway or Liquibase beside sge's "about 10 MB".
- No end-to-end compatibility test against a real Flyway project: only the
  file-name parse is unit-tested (sge/src/dbm_files.rs). cap/p4old/06's
  adoption path deliberately does not read flyway_schema_history, and no code
  does, so an import path still does not exist and adoption leaves Flyway's
  own history where it stands.
- Liquibase beyond the key mapping: cap/p4old/06 fills
  databaseChangeLog/changeSet/changes/id,author/createTable/constraints plus
  defaultValue, description and sql (all still exact against
  schema_guard/src/schema.yaml and schema_guard/src/column.rs), and the
  rollback-block question is now answered by refusal - but changelog XML and
  JSON formats, preconditions, contexts and labels, placeholders, callbacks
  and repair/clearCheckSums are in no source, so the chapter still cannot say
  what the answer to each is.
- No user or case evidence: no account anywhere of a team that moved off
  Flyway or Liquibase onto this tool and no record of what broke. The articles
  are the author's own argument and worked examples on his own schema.
- The out-of-band model's claims are unmeasured: cap/p4old/04's
  two-copies-or-outage mechanism and cap/p4old/05's "do not load every
  microservice with deploy settings" are asserted, with no restart timing, no
  incident and no comparison against an embedded migrator; the chapter's own
  earlier finding that no source compares the two adoption models is narrowed,
  not closed - the article only states which side the product is on.
- The "paid editions" claim is still unquantified: no source names a single
  feature either competitor edition holds back.
- Platform coverage beyond Linux x86-64 is unstated: nothing says whether the
  crate builds or is supported on macOS, Windows or arm64.
- The separate history database has no owner in Part 2: logdb=primary or copy,
  logdb_url and the logdb_* keys, the target column and db_target's
  host/db_name default are shipped (sge/README.md line 70, sge/src/dbm_cfg.rs,
  sge/src/lib.rs, sge/src/hl_table.yaml) and cap/p4old/05 is the only prose
  about them; this chapter introduces them as the model's mechanism, but the
  row-level detail belongs to ch. 03 or ch. 10 and no outline currently claims
  it.
- cap/p4old/05's web application for reading schema versions across
  environments is an idea in the article with nothing behind it - no code, no
  screenshot of the product, status design and not built.
- PLAN.md §4 says p4old/README.md records which chapters each article feeds;
  that file does not exist - cap/p4old/ holds the seven extracted articles,
  img/ and the seven raw use2-ru exports only - so the article-to-chapter
  assignment is written down nowhere and this pass inferred it.
- Handed over rather than kept: app-code-to-schema-version compatibility
  checking (cap/p4old/06 §"Правильный CI/CD" item 5) goes to the reserved
  compatibility chapter and ch. 15; the two-phase deploy, blue-green and
  canary sequencing and the backward-compatible definition - no renames, no
  string-to-number/date/bool type changes, widening is fine (cap/p4old/04) -
  go to ch. 12; the two-developers merge case (cap/p4old/01) goes to ch. 06,
  which keeps only a clause here.
- Dropped from the baseline, not lost: section 11, "the tool's own history
  table is declared in the format it deploys", is ch. 04's argument per
  cap/p2/00_outline.md and is a clause here only.

## In the contract, in no source read

- "The model that works": no source in the estate analyses Flyway's or
  Liquibase's design, cites their documentation, or offers evidence for the
  model beyond industry familiarity. cap/p4old/01 and cap/p4old/04 now argue
  the cost side from mechanism, but that is the author's assertion about plain
  SQL and about in-process migrators, not an evaluation of either tool - the
  chapter still carries the model's merits as background and must say so.
- "The JVM that does not have to come with it" as a cost argument: the sources
  state that no JVM is required, never what requiring one costs. Pillar 30's
  "no JVM to install, tune or pause for garbage collection" is an assertion
  about this product's own daemons.
- Flyway's and Liquibase's own documented behaviour - validate-on-migrate,
  undo migrations as an edition feature, CRC32 checksums, repair and
  clearCheckSums, baseline semantics, the out-of-order default - remains
  external background. cap/p4old/06's statements that both tools recommend
  DO-UNDO-DO rather than IF NOT EXISTS, and its citation of a habr post, are
  the author's reading, not vendor documentation; and its "out of order
  execution is on by default" is verified only of this tool (decide in
  sge/src/xdb.rs runs any file the history has not seen), not of Flyway.
- The framing that Flyway, Liquibase, Rails, Django and Entity Framework share
  one embedded-migrator model is the book's own: cap/p4old/04 names none of
  them and argues only "if the schema-change code is inside the program". Any
  version-specific claim about those frameworks would be invented.
- Any claim that the comparison table's rows were verified by the book: they
  are reproduced as the vendor's and must be tagged asserted.
- Anything presenting cap/p4old/01's SQL critique as a statement about
  Flyway's or Liquibase's behaviour: the article names neither tool, and the
  missing ALTER COLUMN ... IF EXISTS is a property of SQL, not of a migrator.
- The articles' product name and links - Rumba[rdbm], dev.dbinvent.com/rdbm,
  github.com/DBinvent/rdbm - are the older product's; nothing supports
  printing them as current, and the book maps them forward to YT Cluster and
  sge.

## On the sources

The five articles are genuinely there and they turn this chapter from
background into argument: cap/p4old/01 supplies the mechanism behind refusing
the changeset chain (ADD COLUMN IF NOT EXISTS exists, ALTER COLUMN ... IF
EXISTS does not, so the guard is copied into every file and a ticket gets its
own file, while two concurrent changes produce no merge conflict at all);
cap/p4old/03 and cap/p4old/06 put the undo path on the record as the second
refusal with seven stated reasons and the backup-deploy-restore policy that
replaces it, plus the clear-the-checksum practice that is this tool's answer
to repair and clearCheckSums; cap/p4old/04 and cap/p4old/05 give the "what is
kept" half the chapter argued only as "no JVM" (a migrator inside the
application makes a failing script the outage; one out-of-band tool against
many service databases, with the shipped logdb history database behind it);
and cap/p4old/06 fills the Liquibase key mapping - re-checked row by row
against schema_guard/src/schema.yaml and schema_guard/src/column.rs, still
exact - and the real Flyway adoption path, two folders and no import of
flyway_schema_history. I verified the code claims rather than trusting them:
source_type is P/S/V/R/A with no U (sge/src/hl_table.yaml), Kind is S/V/R
(sge/src/xdb.rs), the only "rollback" in sge/README.md is a transaction's
(line 75), there is no repair subcommand (migrate, prepare, plan, snapshot,
info in sge/src/main.rs), an S file must end .yaml, and an unseen file runs
whatever its version (decide); what I refused to keep is the two-developers
merge section (ch. 06's), the two-phase/blue-green deploy and the
backward-compatible definition (ch. 12's), app-to-schema version compatibility
and the restriction of a rollout to a cluster (the reserved chapters'),
baseline section 11 (ch. 04's), and any phrasing that would turn the articles'
SQL critique or their framework framing into a sourced statement about
Flyway's or Liquibase's documented behaviour.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Стандарт - это четыре свойства, а не инструмент
2. Имена файлов Flyway работают как есть - и где это заканчивается
3. Цепочка changeset'ов Liquibase - то, от чего отказались
4. Защиты, которой нет в SQL, и файлы, которые множатся
5. Второй отказ: UNDO нет - и что отрабатывают вместо него
6. Таблица сравнения, прочитанная честно
7. YAML Liquibase, ключ за ключом
8. Без JVM и без JDBC: один бинарник на 10 МБ и программы, которые он вызывает
9. Миграция - отдельный бинарник, иначе упавший скрипт и есть простой
10. Один инструмент на много баз - и своя база истории
11. Контрольная сумма сохранена, отказ - опция; её затирание - всё, что похоже
    на ролбак
12. Приём базы, которая уже работает: prepare, baseline и вторая папка
13. Где модель одной базы заканчивается: кластер
14. Где довод не работает
15. Что дальше
