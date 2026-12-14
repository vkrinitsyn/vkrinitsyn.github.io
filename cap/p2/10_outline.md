---
published: false
---

# 2.10 Dry run, plan, approval - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A plan is the same dry run, only read**
   What `sge plan` is mechanically: `migrate` with `dry_run=yes` and
   `createdb=false` forced, run inside a digest scope, with one extra
   read-only connection opened afterwards to ask the database what the run's
   steps hinge on; `plan` prints Markdown on stdout, `plan_text()` returns the
   same text so a caller can compare it between databases, `snapshot_text()`
   sits beside it. Source: sge/src/lib.rs (`plan`, `plan_md`, `plan_text`,
   `snapshot_text`), sge/README.md §Usage; status: shipped, sge 2.6.0 - the
   baseline outline's 2.3.0 is stale and must not be printed as current.

2. **What the dry run writes down, and what it only names**
   The exact content of a plan's SQL file: `dry_run_to` is appended to, a YAML
   (`S`) file hands schema_guard's generated statements to the dry-run
   callback, and a `V`/`R`/`P` script is written as its include line alone -
   `\i [<dir>]V1__a.sql` - so the file is not the migration's SQL. Sources:
   sge/src/lib.rs (the two `DryRun` closures), sge/src/dbm_log.rs
   (`dry_store`, test `a_dry_run_deploy_writes_the_script_it_would_run`),
   sge/examples/dryrun/; and now stated outright rather than inferred, in
   sge/rollout.md §Today ('in a dry run a V or R script shows as its name
   only'), which upgrades this chapter's load-bearing premise from derived to
   documented. Status: shipped and unit-tested, with one example in sge's
   example suite.

3. **What the digest reads, and what a question may ask**
   Merged from the baseline's sections 3 and 4, because they are one reading
   discipline: where each plan line comes from (schema_guard's dry-run
   `Changes` for a schema file, its rows for a data file, sqlparser for an SQL
   script, sge's history as source kind `B`), nothing read back from the
   database, COPY / `INSERT ... SELECT` / psql's own commands counted as
   `statements not read: N`; and the safety contract of each question - `BEGIN
   READ ONLY; SET LOCAL lock_timeout = '10s'; SET LOCAL statement_timeout =
   '60s'`, rolled back, no lock surviving into the next question, and no
   `select ... for update` on the history row that a migrate takes. Sources:
   sge/src/dbm_digest.rs (module doc, `questions`, `describe`, `ask`, `one`,
   test `a_question_holds_no_lock`; 33 tests, re-counted in this pass),
   sge/src/dbm_cfg.rs ([lock] note on `is_dry_run`); status: shipped and
   tested against a throwaway PostgreSQL - and the reading itself has had a
   defect: until 2.5.1 the statements after a `COPY ... FROM STDIN` were taken
   for its data and left out of the plan (sge/release-notes/2.5.1.md, fixed).

4. **What a reviewer actually reads on the plan page**
   The review artifact's shape down to its wording: `## sge plan: <target>`,
   `tables: N, scripts: M`, the row-count caveat line when anything is
   uncounted, then `### PROJ-1` groups ordered numerically with
   `--jira_prefix` (by table without it), each table's scripts as `ddl ... |
   dml insert 3 + 2 statements`, an `other` bucket, and `not read: <err>`.
   Sources: sge/src/dbm_digest.rs (`render`, `group`, `label`, `describe`),
   sge/locales/digest.yml - which also gives the Russian edition its exact
   strings; status: shipped, and the page carries no verdict of any kind
   (neither file contains the string `compatib`).

5. **The weaker gate and the stronger one**
   NEW, and the counter-argument the chapter had no version of: once a
   database is under load what matters is control of every script that will
   run, and 'it is easier to check the scripts once on a pre-production copy
   than to keep doing a dry run and checking what is about to be executed';
   generation, if permitted at all, must guarantee create-and-add only, never
   a drop or an incompatible change. Source:
   cap/p4old/04-from-pet-project-to-production.md §Omnitool (production
   bullets 1 and 3) and its backward-compatible list, with
   cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Сравнение с процессом
   деплоя' making the same move against undo ('write a new script, run it on
   the pre-prods, deploy - it may even be faster than UNDO'); status: the
   author's design position, asserted, not a measurement - and it is what
   gives the next sections their frame, the plan as a review artifact rather
   than the safety mechanism, against a shipped sample that plans freshly
   before every migrate (sge/README.md §GitHub Actions).

6. **Restore production downward, rehearse there, then write the repair
   scripts**
   NEW, and the chapter's missing answer to 'what do you plan against': on a
   uniqueness failure during a deploy, better than finding and fixing it by
   hand is to down-propagate the production database and write scripts that
   repair the situation automatically
   (cap/p4old/04-from-pet-project-to-production.md §'Фаза 1 - Деплой базы'),
   and in full - dump, restore, obfuscate, propagate: a copy close to
   production, a stress test, the schema deploy rehearsed and its statistics
   compared, down to dev and local databases after sampling to an acceptable
   size (cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Сравнение с
   процессом деплоя'). The practice reaches current code as `sge diff`: two
   snapshots of that rehearsal, before the migration and after it, each
   starting with its mark `# sge-mark: {"version","tag"}` read from sge's
   history, made into one marked diff file - shipped, sge 2.6.0,
   sge/src/dbm_rollout.rs (module doc, `Mark`, `diff`, `Rollout::parse`: 'a
   CI's, tested on a staging database'), sge/src/lib.rs (`diff`, `marked`),
   sge/src/dbm_rollout_test.rs (8 unit tests) and src/main.rs
   (`diff_compares_two_snapshot_files`), sge/locales/rollout.yml; and
   designed, nothing built, for the roll that would carry it: sge/rollout.md
   Decided 3 ('a diff on the roll's row, from a CI, tested on staging') and
   §The parts, with yt-cluster/sge_worker.md §12 Later. The verdict over that
   diff, the trial on a spare follower and what to do when a change is
   incompatible are the reserved compatibility chapters', not this one's.

7. **One database: plan, approval, double check, migrate**
   The single-database pipeline as sge documents it: a push on `db/**`,
   environment `db` holding the password and the deployment branches,
   `production` holding the required reviewers and no secrets, the plan posted
   to the run's summary and kept with its SQL as an artifact, no approval
   asked when nothing changes, a concurrency group on migrate, `--target` to
   stop at a version, and the double check - a fresh plan compared with the
   approved one by `cmp`, stopping with 'the database changed since the plan'.
   Source: sge/README.md §GitHub Actions; status: a sample, not a workflow
   that runs in sge's own CI (sge/.github/workflows holds only apt, audit,
   coverage, sbom, scout and trivy) - and the sample still pins the
   `dbinvent/sge:2.3.0` image and produces no before/after snapshot, so `sge
   diff` has no place in it yet.

8. **On a cluster the plan is a row, and every node answers it**
   The cluster form of the same step: `yt_sge_request('yt:plan', version,
   commit)` adds one operator row, each node runs an ordinary `sge plan` on
   its own connection with the scripts a roll would use, the row ends
   `yt:same` or `yt:differs <nodes>`, nothing is applied and `ok` stays false,
   the texts stay on the node the row was written on (last 20 checks kept),
   and the CI therefore names one node's host rather than the DNS alias.
   Sources: yt-cluster/sge_worker.md §5 ('A CI's plan, review and roll', from
   line 383) and §7; status: works per that file's status table, tested by
   yt-cluster-lite/tests/topology/38_sge_worker.sh W18 and W26e.

9. **The commit on the row is what ties a plan to its roll**
   How the cluster replaces the double check: a `yt:plan` and a `yt:roll` row
   may carry a whole commit in `script_tag`, and the worker plans or rolls
   that commit instead of resolving `source_git_ref`; the commit must be on a
   branch of module `M`'s git repository, so a fork's pull-request head is not
   found; a plan given none records the commit it resolved; a branch name is
   refused as 'not a whole commit' and a commit with a folder source as 'not
   git'. Sources: yt-cluster/sge_worker.md §5 and §12 (gaps 1-2, Design 1,
   Decided 1-2); tested by 38_sge_worker.sh W23-W23j, including a branch that
   moves on between plan and roll.

10. **Nothing is tracked between plan and apply, and that was decided**
    The honest weak point, stated as a decision rather than an oversight: the
    CI rolls the commit it planned and the reviewer approves what was shown,
    but a database changed in between is not detected - the roll applies to it
    as any roll does and halts at the first failure; the alternative, a roll
    of `plan:<id>` with a double check on each node at its turn, was
    considered and not chosen. Source: yt-cluster/sge_worker.md §12 Design 2
    and Decided 1, §5 ('Nothing is tracked in between'); status: design
    decision, built as decided.

11. **What the nodes are compared on, and how a plan that differs is
    approved**
    Merged from the baseline's sections 10 and 11, with
    `<history>_check_groups`'s own shape handed to chapter 14 per
    p2/00_outline.md: the md5's basis and the two redesigns behind it - the
    digest's statements plus what each script does to the schema and what
    could not be read, not the DML row counts (a count of 0 drops the line),
    not the plan's title, which names a host, not the folder a script was read
    from, while the kept text has all of it; built first on statements alone,
    which read a node where a versioned script does something else as the same
    (section 2's include line), then without the counts (reviews of
    2026-11-07); and the consequence for review - the run's page shows each
    distinct plan once with `diff -u` against the reference most nodes make,
    and a plan that differs is approved as it is, because each node applies
    its own. Sources: yt-cluster/sge_worker.md §7 ('A plan', 'The groups'),
    §12 gaps 4-5 and Design 3-5; tested by 38_sge_worker.sh W24, W24c, W25g-h.

12. **Neither the application nor the CI holds the right to change a schema**
    NEW first half, the architectural claim the chapter assumed and never
    stated: because the schema change is a separate artifact with its own
    pipeline, the credentials that can change the database are not in the
    application at all ('more secure'), and the privileged accounts able to
    change a schema are separate from the working accounts the program uses -
    cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Правильный CI/CD'
    (bullet 2) and cap/p4old/04-from-pet-project-to-production.md §Omnitool
    (production bullet 3); design position, asserted, and nothing in sge
    enforces it - the README's own quickstart config connects as `db_user=app`
    (sge/README.md §Usage). Then the cluster's least privilege, as the
    baseline had it: `C sge_role` names the role a CI connects as and ytserv
    grants it, in every database on every node and on one that joins later,
    USAGE on the history's schema, EXECUTE on `yt_sge_request` and
    `yt_sge_rows`, SELECT on the check table and its groups - nothing on the
    history itself, because sge redeploys that table before each run and a
    grant its definition lacks fails the run, while a view over it would block
    a column change; the first build, grants plus row security on the history,
    failed every run, could stall its readers and let the CI set any column
    (four reviews, 2026-11-07); rights are revoked when the setting is emptied
    or renamed, found by the oid kept in the function's comment, re-checked
    every 10 minutes. Sources: yt-cluster/sge_worker.md §5 ('Its role'), §12
    gap 6 and Design 7, Decided 4; tested by 38_sge_worker.sh W26-W26l. If the
    part adopts p2/00_outline.md's proposed security-and-privileges chapter,
    this section moves there whole.

13. **Refused with a reason, never left waiting, never marked done for what
    did not run**
    Every answer a CI can get and how long it waits for one: a version already
    done at its commit is marked done because nothing is left to run, at
    another commit refused; a new row of a halted version, another commit of a
    version rolling (answered on the origin when the roll ends), a commit git
    cannot fetch, a version sge cannot read, a kind outside the four and the
    source `halt` are all refused with the reason on the row; rows wait oldest
    first and a waiting row blocks none behind it; a refused or auto-done row
    puts nothing on the notify queue, so the CI polls - a check within
    `CHECK_LIMIT`, 10 minutes, a roll with no deadline but the job's own - and
    GitHub cannot be woken by the bridge at all, since `repository_dispatch`
    wants its own payload shape. Sources: yt-cluster/sge_worker.md §5
    ('Refused', 'One node for a run'), §12 gap 8 and Design 8; tested by
    38_sge_worker.sh W26h-k and W27-W27k.

14. **Where the argument fails**
    Concedes, from the sources: the author's own position is that a dry run
    read every time is the weaker gate (section 5), while the only shipped
    pipeline's safety step is exactly that - a fresh plan compared with the
    approved one before every migrate - and no source reconciles the two; the
    credential separation section 12 opens with is asserted and enforced by
    nothing, the README's quickstart connecting as `db_user=app`; the cluster
    has no double check at all, by decision, so an approval is a statement
    about a commit and not about the databases it will land on; the
    single-database double check compares the dry run's SQL file, which for a
    versioned script holds only its include line, so an edited script body
    between plan and migrate is invisible to it while `checksum` only guards a
    script that already ran (derived - from sge/src/dbm_log.rs and README.md
    §GitHub Actions, with sge/rollout.md §Today supplying the premise); the
    plan still carries no backward-compatibility verdict even now that `sge
    diff` computes one outside it, and §6 marks in the digest remain Later;
    who approved is recorded in GitHub's environment and in no row of the
    cluster; the plan says nothing about ordering against in-flight DML, which
    §10 lists as not built; and the snapshot restriction notice bounds what a
    YAML plan can see. Sources: yt-cluster/sge_worker.md §§6, 10, 12;
    sge/README.md §§Usage, GitHub Actions, Schema snapshot restriction notice;
    sge/src/dbm_rollout.rs.

15. **What follows**
    Hands over: the verdict over a diff, the trial on a node made spare, a
    refusal and the forced all-at-once belong to the two chapters reserved by
    the author's note of 2026-11-30 (restricting a rollout to the cluster;
    node and version compatibility, and what to do when they are incompatible)
    - sge/rollout.md and yt-cluster/sge_worker.md §12 Later are their sources,
    not this chapter's; chapter 12 is the backward-compatibility rule the
    reviewer is left holding (§6), with article 04's two-phase and blue-green
    deploy sequence and article 06's §'Правильный CI/CD' belonging to it and
    to the no-downtime material p2/00_outline.md names as unowned; chapter 13
    the roll the approval releases, provisional while it is rewritten; chapter
    14 the same plan, snapshot and dump compared as an operator's instrument,
    and `<history>_check_groups` itself; chapter 17 what of this is still not
    wired; approval as a modelled process rather than an environment's button
    is Part 3 chapter 16 (Part 5 is unsettled and is not leant on). Source:
    cap/PLAN.md §4 Part 2 and its author's notes of 2026-11-30.

## What no source provides

- No measurement anywhere of how long a plan takes, on one node or across a
  cluster. `CHECK_LIMIT` (10 minutes) and the plan's own `statement_timeout =
  '60s'` / `lock_timeout = '10s'` are limits, not timings, and no test
  document records a duration.
- No full plan page from a real schema. The output format is reconstructed
  from sge/src/dbm_digest.rs, sge/locales/digest.yml and unit-test fixtures;
  the chapter needs either a Reproduced run against the three-node Docker
  cluster or a trimmed real `plan.md`, and no source holds one.
- No `yt:plan` check-table body in any document. Its shape is visible only
  through test assertions (`body like '%V90_0__pc.sql%add pc%'`), so a figure
  of what a reviewer sees on the cluster's run page has to be produced rather
  than cited.
- Nothing records who approved. GitHub's environment holds the approval; no
  row in `sge_history`, no field in the notify-queue message and nothing in
  sge_worker.md §§5, 7 or 12 carries an approver, a timestamp or a link to the
  run, so the chapter cannot close the audit loop it opens.
- No account of a review that caught something - narrowed by the new material,
  not closed. cap/p4old/04-from-pet-project-to-production.md names the failure
  class from practice (locks, constraints, uniqueness during a deploy) and the
  remedy, asserted; there is still no rejected plan, no incident record and no
  approved plan whose roll then failed.
- No worked pre-production rehearsal anywhere, now that the chapter argues for
  one. No sge example directory, no CI workflow and no test takes a production
  dump, restores it into a lower environment, obfuscates or samples it and
  runs the migration there; the README's sample workflow produces no
  before/after snapshot, so the `sge diff` of section 6 has nothing to consume
  in any documented pipeline.
- `sge diff` is undocumented outside its own code. It appears in
  sge/version.md (2.6.0), sge/src/dbm_rollout.rs, src/main.rs,
  sge/locales/rollout.yml and sge/rollout.md, and in no README section,
  example or man page example; its cluster half (a diff on the roll's row) is
  Later in yt-cluster/sge_worker.md §12 and unbuilt.
- No figure for what a down-propagated copy costs. The articles prescribe
  dump-restore-obfuscate-propagate with sampling 'to acceptable sizes' and a
  statistics comparison, and give no size, no duration and no obfuscation
  tooling, so the chapter can state the practice and not its price.
- Approval outside GitHub Actions is uncovered. The plan row names GitHub
  only; GitLab, Jenkins, Argo and an operator approving at `psql` have no
  source, and etcd/approval.md belongs to Part 3's BPMN chapter rather than to
  sge.
- `--jira_prefix` has no worked example beyond unit tests - no repository with
  real ticket comments, so the grouped-by-ticket page cannot be shown as it
  would really look.
- No data on how often the plan's read-only questions time out or are locked
  out on a busy database. `ask()` says an unanswered question costs no other;
  nothing says how common that is, so the honest cost of planning against
  production traffic is unknown.
- The README's sample workflow pins the `dbinvent/sge:2.3.0` image while the
  crate is at 2.6.0, so the chapter cannot quote the workflow and the current
  version in one breath without saying which is which. PLAN.md §4 also cites
  `p4old/README.md` for which chapters each article feeds, and that file does
  not exist in p4old/.

## In the contract, in no source read

- The plan row's 'double check' exists only for a single database. On a
  cluster it was explicitly decided against (yt-cluster/sge_worker.md §12
  Design 2, Decided 1: nothing is tracked between plan and apply), so the
  chapter states an absence rather than describing a cluster double check.
- A plan that refuses a non-backward-compatible change - still unsupported,
  and the new code changes only where the verdict lives. sge/src/dbm_digest.rs
  and sge/locales/digest.yml contain no verdict at all (no `compatib` string),
  and '§6 marks in sge's plan digest' remains under sge_worker.md §12 Later;
  `sge diff` computes a verdict over two snapshots, outside the plan, and
  refuses nothing by itself, while the refusal it would feed is sge/rollout.md
  Decided 8, designed, unbuilt, and the reserved compatibility chapters'
  subject.
- An approval the cluster itself enforces. Nothing in sge or ytserv checks
  that a roll was approved; the gate is GitHub's environment and branch rules,
  and sge_worker.md §12 Decided 2 states deliberately that which commits reach
  a row is the CI's business.
- A plan tied to the schema it was planned against. The plan records its
  commit, not the database's state; the nearest shipped thing is a YAML
  snapshot's `# sge-mark:` naming the V version and R tag it was taken at
  (sge/src/dbm_rollout.rs `Mark`), which marks a snapshot and not a plan, and
  nothing verifies it at roll time.
- That checking scripts once on a pre-production copy is safer than a dry run
  before every migrate. The claim is the author's, in
  cap/p4old/04-from-pet-project-to-production.md, with no defect count, no
  comparison and no incident on either side - and sge's own shipped sample
  does the opposite. It may be stated as a design position only.
- That the application never holds credentials able to change a schema.
  Asserted in cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Правильный
  CI/CD' and cap/p4old/04-...md §Omnitool; nothing in sge or ytserv enforces
  or checks it, no source shows an application role without DDL rights, and
  sge/README.md §Usage hands sge `db_user=app` and the password in the sample
  workflow's `DB_PASSWORD`.
- Any HTTP or UI way to start a plan or record its approval - sge_worker.md
  §10: YT Cluster has none, starting a roll takes a database connection. A UI
  story would have to come from Part 5, which is unsettled.
- Plan and approval for the non-PostgreSQL binaries. `sge-sqlite` and
  `sge-mysql` have `--plan` but no digest, no history-backed review surface
  and no workflow, so nothing supports extending this pipeline to them.

## On the sources

Both claimed gains are genuinely in the articles, read in full:
04-from-pet-project-to-production.md §Omnitool does argue that checking
scripts once on a pre-production copy beats doing a dry run every time
(production bullet 1), and its §'Фаза 1' does prescribe down-propagating the
production database and writing automatic repair scripts, which
06-migrating-from-flyway-and-liquibase.md §'Сравнение с процессом деплоя'
expands into dump-restore-obfuscate-propagate with a stress test, a statistics
comparison and sampling down to dev and local databases; 06's §'Правильный
CI/CD' bullet 2 does carry the architectural credential claim. They gave the
chapter two new sections (5, 6) and the first half of section 12, cost it two
merges to stay inside 15 (the baseline's 3+4, and 10+11 with
`<history>_check_groups` handed to chapter 14 per p2/00_outline.md), and
reframed the pipeline sections as a review artifact rather than a safety
mechanism - the tension with sge's shipped double check is now conceded in
'Where the argument fails' rather than hidden. I refused article 04's
two-phase and blue-green deploy sequence and its lock/constraint remedies,
article 06's undo argument, its Flyway/Liquibase comparison and the rest of
§'Правильный CI/CD', and the whole compatibility verdict in sge/rollout.md
(Decided 7-9, the trial on a spare follower, the forced all-at-once): those
belong to chapters 12, 02, the no-downtime material 00_outline names as
unowned, and the two reserved rollout chapters. Checking the code against the
baseline caught three drifts a stale article or outline would otherwise have
carried into step 2: sge is 2.6.0, not 2.3.0; `sge diff` over two marked
snapshots is shipped and unit-tested (src/dbm_rollout.rs,
src/dbm_rollout_test.rs, locales/rollout.yml, version.md) while its cluster
half is Later and unbuilt, so the diff is a plan-time artifact here and a
verdict elsewhere; and sge/rollout.md §Today now documents outright that a dry
run shows a V or R script by name only, which turns this chapter's premise
from derived into documented while leaving the `cmp`-double-check consequence
derived. Old-name mapping applied throughout: Rumba[rdbm]/РБ in both articles
is YT Cluster and `sge` in the book, never printed as current. PLAN.md §4
cites `p4old/README.md` for the article-to-chapter mapping and that file does
not exist.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. План - это тот же прогон вхолостую, только прочитанный
2. Что прогон вхолостую записывает, а что только называет
3. Что дайджест читает и о чём ему позволено спросить базу
4. Что ревьюер на самом деле читает на странице плана
5. Какой барьер слабее: прогон вхолостую каждый раз или скрипты, проверенные
   один раз
6. Спуск прода вниз: репетиция на реальных данных и скрипты-исправления
7. Одна база: план, согласование, двойная проверка, миграция
8. В кластере план - это строка, и отвечает на неё каждый узел
9. План с раскаткой связывает коммит в строке
10. Между планом и применением ничего не отслеживается - так решено
11. По чему сравнивают узлы и как согласуют расходящийся план
12. Менять схему не вправе ни приложение, ни CI сверх необходимого
13. Отказ с причиной - ни бесконечного ожидания, ни ложной отметки о
    выполнении
14. Где довод не работает
15. Что дальше
