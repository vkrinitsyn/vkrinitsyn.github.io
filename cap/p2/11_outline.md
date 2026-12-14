---
published: false
---

# 2.11 Backward compatibility: the rule that matters - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **The mixed window is the mechanism, not a transient**
   Unchanged from step 1: while node 3 of 6 migrates three nodes have the new
   schema and three the old and both serve traffic, there is no window in
   which this is untrue, and it is structural because DDL deliberately does
   not travel the row-replication path (yt-cluster/sge_worker.md §0, §1 'Is
   not: replication of DDL', §6 opening) - with the all-at-once mode
   compressed to one sentence here and handed to 2.13 as 00_outline directs,
   since it shortens the interval and leaves the mixed schema intact
   (yt-cluster/sge_worker.md §5 'All at once', release note 1.20.10).

2. **Two ways to be safe, and there is no third**
   The two categories as before - (1) backward compatible: nullable column,
   new table/index/view, widened type, optional function parameter, and this
   should be the overwhelming majority; (2) schema-adaptive code deployed
   before the migration, never with it (yt-cluster/sge_worker.md §6 (1) and
   (2); sge/README.md §YT Cluster) - now opening with the provenance clause
   the new material supplies: the same rule, in the same words, with 'widening
   a string or a number is quite OK', is the author's position for a single
   database with no cluster and no replication in
   cap/p4old/04-from-pet-project-to-production.md §'Backward compatible', so
   the rule is older than the replication constraint that now enforces it
   rather than something the strict no-drop decision of 2026-10-12 invented
   (design position, undated).

3. **Five changes break both halves of the cluster - and a sixth breaks a data
   file instead**
   The five asserted breaking shapes unchanged (dropping a column still read,
   renaming a column or table in place, NOT NULL without a default, narrowing
   a type or tightening a constraint, changing a function signature in place)
   with the symmetry that makes it a rule - such a change breaks the
   un-migrated nodes and equally the migrated ones (yt-cluster/sge_worker.md
   §6 'What breaks'; sge/README.md; the mechanical mirror of the widening rule
   is schema_guard/agent.md's 'type narrowed or incompatible - refused unless
   with_size_cut') - plus one new paragraph the list did not contain: changing
   a column's nullability silently changes what an already-shipped CSV means,
   because under NOT NULL→NULL the word NULL begins loading as SQL NULL and
   under NULL→NOT NULL the same word loads as the three-character string
   (cap/p4old/07-etl-extract-transform-load.md §1.1), which holds in the
   current build since escapability is computed per column from the live
   catalog and the YAML at load time and unesc_null runs only for a nullable
   text/char column (sge/src/dbm_etl.rs:744-787, :993-994, :120, :136), and
   since a D row is keyed by file name and gated on its checksum an unchanged
   file is not re-loaded, so nodes that loaded either side of the flip keep
   different values (sge/src/dbm_log.rs:155, :484-485 - derived; the column
   reference and the ETL rules are 2.07's, pointed to, not restated).

4. **The classification is a human obligation, and the tool says so**
   Unchanged: sge cannot detect the category because whether a column is still
   read is a fact about application code, the unattended-operator invariant is
   to refuse rather than assume and to state the classification in the report
   before the roll, and marking the non-compatible statements in the plan
   digest is listed as later work, not built (yt-cluster/sge_worker.md §6, §9
   invariant 4 and 'Before a roll', §12 gap 7 and 'Later').

5. **Expand and contract: three rolls, each one safe alone**
   Unchanged: expand (add the new column alongside the old - compatible),
   deploy code (write both, read new with fallback to old, backfill), contract
   (drop the old once nothing reads it - compatible because by then it is
   genuinely unused), and a rename is expand/contract with a copy in the
   middle, never a rename (yt-cluster/sge_worker.md §6 'Expand / contract').

6. **The contract step is an explicit script, never a declaration**
   Unchanged: the drop is always a versioned V…sql and never a YAML schema
   because SchemaGuard's YAML only adds and amends, and the schema gate holds
   a column one node still has out of comparison until the drop has rolled
   everywhere (yt-cluster/sge_worker.md §6 item 3; sge/README.md §Schema files
   and the deploy-by-definition restriction notice, which also fixes what YAML
   will not express - constraints on existing columns, FKs only as SQL; the
   no-DROP rule itself is 2.04's and is cited).

7. **Backward compatible is about reading; replication is stricter**
   Unchanged in substance - a row carries every column of the node it was
   written on and a member never drops a column it does not have (decided
   2026-10-12, strict), so a write on a migrated node reaches members lacking
   the column as a statement naming an unknown column and fails (`party short`
   / `no response from any nodes`), writes on un-migrated nodes commit, a
   failed write leaves nothing behind anywhere and nothing fails once every
   node has the change (yt-cluster/sge_worker.md §6 'Writes to the changing
   table, while it rolls'; release note 1.18.86 §Changed;
   topology/32_schema_change.sh header S2) - with two additions: the
   operator's third option from the new material, a read-only maintenance mode
   entered without closing the application or its connections, beside pausing
   writes and letting the application retry
   (cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Правильный CI/CD' -
   design position), and a one-clause cross-reference to the schema gate,
   whose mechanics this chapter hands over (Part 1 ch. 23, 2.14, and the YTT
   compatibility chapters).

8. **The column the extension kept counting**
   Unchanged: the release that decided the strict no-drop rule also fixed its
   mirror-image defect in the extension - after ALTER TABLE … DROP COLUMN it
   still counted the dropped column in the rows it sent, and inserts, updates
   and deletes now skip it - so the contract step was the dangerous one in the
   cluster's own code as well as the application's
   (yt-cluster-lite/tests/release-notes/1.18.86.md §Fixed, published 2026-10-13,
   beside §Changed's decision of 2026-10-12).

9. **The deploy order has four slots, not two**
   The step-1 three-slot section, revised by the new material into the
   author's own gate with a verification step between each pair - database,
   verify the database, application, verify the application, argued as 'more
   safe' alongside less downtime and credentials the application never holds
   (cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Правильный CI/CD'
   points 1-3, 5; the two phases with their checks and their typical failures
   - locks, constraints, uniqueness - in
   cap/p4old/04-from-pet-project-to-production.md §§'Фаза 1', 'Фаза 2') - over
   the cluster's own slots, where only a backward-compatible change goes
   before the application release, schema-adaptive code goes before its
   migration and never with it, the contract step is its own roll after the
   application is out, and a failed roll's message stops the release rather
   than letting it proceed on a half-rolled schema (yt-cluster/sge_worker.md
   §5 'From an outside CI' steps 1-3 and its closing paragraph, §6 (2)).
   Design position; the article's checks are single-database.

10. **Code that ships with the schema: the case where 'before, never with it'
    is impossible**
    Wholly new, and the third case of category (2) beside the application
    release and the rppd function updated by a row (2.15 §9): PL/pgSQL that
    lives in the database and ships in the same migration run as the schema
    change, where a trigger function uses the table's context so the schema
    change and the function change are one unit, and the author's answer is to
    bind them deliberately in one version - a versioned (R) file rather than
    one repeatable file edited in place, and 'if you use fields that will
    appear in 1.1, copy the file under a new name' - with the body marked by
    version and ticket comment so an operator can read which code version a
    given database runs, the obligation stated as 'keep backward compatibility
    in (R)epeatable scripts', which is what the body must satisfy while the
    roll is mixed and some callers are still on the old release, and the only
    rollback-like move for a function body being to make the checksum differ
    so the previous body redeploys, which is impossible if the schema moved
    without a version number
    (cap/p4old/03-developing-and-deploying-code-in-the-database.md §§'Код в
    базе', 'Важно', 'ролбак-лайк' - design position and worked example; the
    mechanism is cited from 2.02's routing rule, not restated: R runs when its
    checksum differs, the version is the outer loop and (P)→(S)→(V)→(R) puts
    the body after the schema inside one version, sge/src/i18n/en_clc.yaml
    lines 24-34 and §--rr_deploy, sge/examples/sql-and-yaml/R1_0__table.sql).

11. **The order is one-way, and the reverse script is the dangerous one**
    Wholly new, and the forward-only consequence of expand-and-contract stated
    as a deploy-process rule rather than a schema rule: once the application
    that needs the column has shipped, reversing the schema does not make the
    application slow, it breaks it, and the data written into the new column
    since the roll is destroyed by the reverse script - with the secondary
    arguments that a reverse script must be tested as thoroughly as the
    forward one and on production never is, that a manual reverse invites the
    wrong version number, and that the honest substitute is backup, deploy,
    restore, practised, plus a regular obfuscated push-back of production into
    test (cap/p4old/06-migrating-from-flyway-and-liquibase.md §'Сравнение с
    процессом деплоя';
    cap/p4old/03-developing-and-deploying-code-in-the-database.md §'Пару слов
    о Rollback'). Design position, scoped to the rule's one-way order; the
    Flyway/Liquibase UNDO comparison stays with 2.01, and sge's own limit -
    transactional rollback inside a script, nothing that reverses an applied
    version - is cited from sge/README.md.

12. **What is tested, and the one test that is not in the nightly**
    Unchanged: 38_sge_worker.sh runs the roll end to end in the nightly with
    nodes killed, paused and cut off and writes going on beside it, while
    32_schema_change.sh is the test of this chapter's subject - nine
    assertions covering writes across the mixed window, the gate reporting and
    clearing, the new column replicating, an index, a NOT NULL column with a
    default, and the contract step - and it is held out of the automated run
    by the owner's call of 2026-10-12 until a TCP spare stops missing rows
    committed during a roll, run by hand on a running fixture meanwhile
    (yt-cluster/sge_worker.md §10 'Tested'; topology/32_schema_change.sh
    header; topology/run_a.sh lines 145-147; topology/README.md line 76).
    Nothing in the new material is a test, and no article's screenshot is
    cited as one.

13. **The claim that is ahead of the code**
    Unchanged: public pillar 19 says each migration is ordered against
    ordinary writes on every node and the integration's own document says
    there is no ordering against in-flight DML, a migration landing on the
    wrong side of a subterm corrupts the meaning of rows on some nodes and not
    others, and the advice is not to roll under heavy write load on the tables
    touched (vkrinitsyn.github.io/yt/pillars.md pillar 19 against
    yt-cluster/sge_worker.md §10 'Not built' and §11; yt-cluster/rdbm.md §3,
    design only) - stated once here as the rule's limit, with 2.17 owning it
    as status.

14. **Where the argument fails**
    Five concessions now: the ordering gap is the real correctness problem and
    exists only as analysis; the strict no-drop rule converts a compatible
    migration into failing writes for the length of the roll with no measured
    figure for how long; the classification rests on human judgement with no
    tooling to check it and a contract step reads like any other line in an
    approved plan; the one test that exercises writes across the window is out
    of the nightly; and the new concession the articles force - the four-slot
    gate, the one-way order and the versioned-code answer are the author's
    design positions, worked on a single database under the product's older
    name, with nothing in any source showing
    database-verify-application-verify executed against a rolled cluster
    (yt-cluster/rdbm.md §3, §6; yt-cluster/sge_worker.md §10, §12 gap 7;
    topology/run_a.sh; cap/p4old/03, 04, 06).

15. **What follows**
    The rule hands off to the mechanism, with the two handovers this pass
    makes stated plainly: chapter 13 for the roll as rows, the order that puts
    the leader last and the all-at-once mode; 2.14 and Part 1 chapter 23 for
    the schema gate, whose three-valued verdict and with_size_cut asymmetry go
    to the two chapters being specified separately on restricting a rollout
    and on checking node and version compatibility, together with the
    articles' requirement that application code and database version be
    checked for compatibility (cap/p4old/06 §'Правильный CI/CD' point 5);
    chapter 15 for a server function declaring the schema version it requires;
    2.07 for the data file whose meaning a nullability change moves; 2.01 for
    the Flyway and Liquibase UNDO comparison; 2.17 for the
    verified-and-not-built ledger; and Part 1 chapter 22 for the same shape on
    data (cap/PLAN.md §4 Part 2 and its author's notes of 2026-11-30;
    yt-cluster/sge_worker.md §§5, 7, 8).

## What no source provides

- No measurement of the mixed window's duration. Nothing says how long a
  node-by-node roll takes on a table of a given size, so the chapter's central
  operational decision - pause writes, retry, or the articles' new third
  option of a read-only maintenance mode - still has no number behind it. The
  only timing facts are incidental: 38_sge_worker.sh takes about 12 minutes in
  the nightly, a node away for 30 s is skipped, a check fails after 10
  minutes, a roll has no deadline.
- No measured cost of the write failures. 32_schema_change.sh asserts failures
  during the window are clean and that nothing fails afterwards; nothing
  measures how many writes fail, for how long, or what a retry loop costs. A
  chapter arguing an availability trade still cannot price it.
- No SQL state for the application to catch. The window's failure is outcome
  text (`party short`, `no response from any nodes`), not a SQLSTATE, so the
  chapter cannot tell a reader which code to branch on - unlike Part 1 ch. 16.
- Still no example of application-side schema-adaptive code. The new material
  narrows this gap from the application side only: cap/p4old/03 gives a worked
  in-database (R) function with a version/ticket comment, but no source shows
  an application detecting which shape it is talking to.
- No expand/contract example to lift. sge/examples has 16 single-database
  directories and none is an expand/contract pair; the articles add none. The
  part's example plan ('an expand/contract migration rolled node by node')
  still has to be written and run.
- The articles carry no dates. The provenance clause in section 2 rests on the
  old product name (Rumba[rdbm]) and on the articles' single-database frame
  with no cluster and no replication, not on a timestamp, so the chapter may
  say the rule is older than the replication constraint but may not say by how
  long.
- No source shows the nullability / data-file case on a cluster. The
  conversion table is the article's statement and the per-column escapability
  is verified in sge's current build; 'the same file, two meanings, across the
  same roll' is derived, and no test covers it.
- The four-slot gate's verification steps have no cluster definition. The
  article's checks are single-database - logs, the history version, locks,
  constraints, uniqueness - and no source says what 'verify the database'
  consists of across six nodes, nor what the CI does with a partial verdict.
- Nothing on rolling a change to a sharded, tiered or ignore_col table. The
  no-drop rule is stated for a plain synced table only.
- Nothing on the state of an rppd function mid-window. required_version exists
  and is 2.15's subject; no source says what happens when it is met on some
  nodes and not others.
- No account of what the operator sees. yt_info('E')'s sge row and
  yt_info('W') are documented as surfaces; no source prints their output
  during a mixed window.
- Handed over rather than kept: the schema gate's mechanics, its three-valued
  verdict, unknown-never-blocks and the with_size_cut asymmetry (a follower
  that widened ahead of the leader reads as a size cut) go to the two chapters
  being specified separately on restricting a rollout and on checking node and
  version compatibility, with 2.14 keeping the two-signal framing; the
  all-at-once mode goes to 2.13; the articles' app-code/database-version
  compatibility requirement goes with them. This chapter keeps one clause
  each.
- Not taken, and still owned by nobody in the part: backfill at size during
  the mixed window (expand/contract's middle step), the no-downtime material
  the articles supply (maintenance read-only mode, separating privileged
  deploy accounts from application accounts, blue-green with the active
  environment on the master), and the undo question as a whole.
- cap/p4old/README.md, which PLAN.md's note of 2026-11-30 says records which
  chapters each article feeds, does not exist in the directory.

## In the contract, in no source read

- That a rolled migration is ordered against concurrent writes. Pillar 19
  claims it publicly; sge_worker.md §10 and rdbm.md §3 say it is not built and
  name it the real correctness problem. The chapter carries the discrepancy,
  not the pillar.
- That the breakage list is observed. The five shapes come from the project's
  own statement, and cap/p4old/04 restates them as the author's position. No
  source shows an application breaking on one: asserted, not measured.
- That expand/contract has been exercised end to end on a cluster.
  32_schema_change.sh's S8 includes a contract step but the test is out of the
  automated run, so the strongest status for the three-roll sequence is tested
  by hand on a running fixture.
- That all-at-once removes the failure window. It shortens the interval in
  which writes fail and leaves the mixed schema and the bad-migration exposure
  intact.
- That the schema gate protects the data during a roll. It stops comparison,
  not writes; no source claims it prevents a bad migration or a lost write.
- That the strict no-drop rule can be relaxed. No setting, flag or mode lets a
  member drop a column it lacks; the decision of 2026-10-12 is recorded as
  strict with no opt-out.
- That the four-slot gate has been run against a cluster. cap/p4old/06's
  database-verify-application-verify sequence is a single-database CI design
  position; nothing shows it executed over a rolled cluster, and the book must
  not print it as practice.
- That a versioned R script is ordered against the schema change across nodes.
  Inside one node the (P)→(S)→(V)→(R) order puts the body after the schema;
  nothing orders the body's arrival across nodes, so the mixed window applies
  to code in the database exactly as to the schema. Derived, and stated by no
  source.
- That the article's 'rollback-like' checksum wipe is a supported procedure.
  sge's R rule makes it mechanically possible - an R file runs when its
  recorded checksum differs - and --checksum governs only (P) and (V), but no
  source documents wiping a checksum as an operation, so it is the author's
  position, not a feature.
- That two-phase or blue-green deploy is part of the cluster's roll.
  cap/p4old/04's phases and its blue-green sequence are written for one
  database and one application server; the cluster's slots come from
  sge_worker.md §5, and the two must not be printed as one mechanism.

## On the sources

I read all four articles in full rather than trusting the summary, and three
of the four claimed gains are real and now in the outline: cap/p4old/03
supplies the genuinely missing third case of schema-adaptive code - PL/pgSQL
shipping in the same migration run, answered by binding schema and function in
one version instead of editing one repeatable file, with 'keep backward
compatibility in (R)epeatable scripts' as the body's obligation while the roll
is mixed (new section 10); cap/p4old/06 supplies the author's four-slot gate
with a verification step between each pair, which replaces the three-slot
section, and the forward-only argument that a reverse script does not slow a
shipped application but breaks it and destroys the data written since the roll
(new section 11); cap/p4old/07 §1.1's conversion table holds in the current
build - I verified escapability is computed per column from the live catalog
and the YAML at sge/src/dbm_etl.rs:744-787 and that unesc_null (:120) runs
only behind hidx_null_str (:993-994), and added that a D row keyed by file
name and gated on checksum (sge/src/dbm_log.rs:155, :484-485) means the flip
never re-loads, so nodes either side of it keep different values - and it is
one paragraph in section 3 pointing to 2.07, not a section. cap/p4old/04 gave
what the summary predicted, almost nothing: its breaking list is sections 2
and 3 already and better sourced there (schema_guard/agent.md's with_size_cut
row gives the widening rule mechanically), so it earned one provenance clause
and a citation. What I refused: I would not date the provenance ('years before
the cluster') because no article carries a date - the ordering rests on the
old product name and the single-database frame, and I said so in gaps; I would
not print the four-slot gate, the blue-green sequence or the checksum-wipe
rollback as practice, since all three are single-database design positions and
no article screenshot is a measurement; I left the Flyway/Liquibase UNDO
comparison to 2.01 and the no-downtime, privileged-account and backfill
material to the chapters that should own it. To stay inside 8-15 sections I
dropped the two sections 00_outline says this chapter should not hold:
all-at-once goes to 2.13 as one sentence, and the schema gate's mechanics -
its three-valued verdict and the with_size_cut asymmetry, which is exactly
'checking node and version compatibility' and 'what to do when they are
incompatible' - are handed to the two chapters being specified in the separate
session, with one clause kept here. One stale-comment warning from step 1
stands and should go to the author with this chapter: 32_schema_change.sh's
header credits the node order to yt_migrate(), which sge_worker.md's status
table records as dropped, and PLAN.md's row 13 still says 'the leader expands,
the scheduler executes', which no source supports - chapter 12's leader-last
reasoning about DDL locks depends on it. PLAN.md's note also names
cap/p4old/README.md as the article-to-chapter map; that file does not exist.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Окно смешанной схемы - не переходный момент, а само устройство механизма
2. Два безопасных пути, и третьего нет
3. Пять изменений ломают обе половины кластера - а шестое ломает файл данных
4. Классификацию делает человек, и инструмент прямо об этом говорит
5. Expand и contract: три наката, каждый безопасен сам по себе
6. Шаг contract - всегда явный скрипт, никогда не декларация
7. Обратная совместимость - про чтение; репликация строже
8. Колонка, которую расширение продолжало считать
9. В порядке развёртывания четыре шага, а не два: база - проверка - приложение
   - проверка
10. Код, который едет вместе со схемой: случай, когда «раньше, но не вместе»
    невозможен
11. Порядок односторонний: обратный скрипт ломает приложение и стирает данные
12. Что проверено, и какой тест не входит в nightly
13. Заявление, которое опережает код
14. Где этот аргумент не работает
15. Что дальше
