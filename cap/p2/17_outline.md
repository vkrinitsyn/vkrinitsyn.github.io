---
published: false
---

# 2.17 Verified, and not built - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 21 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A claim worth checking is a claim that can fail**
   Unchanged from the baseline, with one addition. Restates Part 2's chapter
   claims as propositions a check could falsify - the roll, the generator's
   refusals, the declarative schema, the migration in, several engines - each
   naming the chapter that made it; built from cap/PLAN.md section 4 and
   cap/p2/00-part.md, introducing no evidence of its own. New: PLAN's author
   note of 2026-11-30 takes the part to 19 chapters with two reserved for the
   rollout questions, so this section says plainly that two of the part's
   claims are not this chapter's to check and names cap/p2/00_rollout.md as
   where they are collected.

2. **The evidence comes from four estates, and the nightly gates two of them**
   REVISED - the correction the new material's logdb row forced, generalised.
   yt-cluster-lite/tests/nightly/nightly.sh says in its own build() comment that
   sge, rppd, schema_guard and signon are repositories "the nightly does not
   use" - it clears their build output and nothing more. So: sge's own cargo
   tests are gated by sge's own CI (sge/.github/workflows/coverage.yml - cargo
   llvm-cov over the whole cargo test, 93% of src/ lines by hand per
   sge/tests/README.md, the badge drawn from lcov.info, no --fail-under gate
   yet); sge's 16 example directories are gated by nothing - all 16 carry a
   test.sh, all 16 assert by diff against a committed fixture, sge/test-all.sh
   runs them in turn and sge/test.sh starts a Docker postgres:14 for each, and
   none of the six workflows under sge/.github/workflows/ (apt, audit,
   coverage, sbom, scout, trivy) invokes either; the cluster's topology
   scripts and the package suites lxc/ and migrate/ are the two estates the
   nightly does gate (yt-cluster-lite/tests/README.md, nightly/nightly.sh).

3. **W1 to W27: the roll taken apart assertion by assertion**
   Unchanged. What yt-cluster-lite/tests/topology/38_sge_worker.sh actually
   asserts, grouped rather than listed: order and origin (W3, W7), a halt and
   its recovery (W4, W15, W16, W17, W27), a worker that dies mid-roll (W5,
   W14), a node away and returned to (W6, W21), all at once by cluster and by
   table (W8, W9), an archive on the origin alone carried to the rest (W11,
   W12), git resolved to one commit while the branch moves (W13), the plan,
   snapshot and pg_dump compares (W18, W19, W20, W25), and the CI role's
   narrow rights (W23, W24, W26).

4. **One check argues correctness; the rest catch regressions**
   Unchanged. W10 of yt-cluster-lite/tests/topology/38_sge_worker.sh is the only
   assertion of the set that is an argument rather than a smoke test - nodes
   killed, paused, cut off and two down together during one roll with writes
   going on, ending with every node on one schema, every acknowledged write on
   every node and no row on some nodes only; beside it
   yt-cluster-lite/tests/topology/32_schema_change.sh compares each column's type,
   nullability, default and position, the constraints and the named indexes
   before, during and after a roll, and states why triggers are left out of
   that comparison (installed per node by register_table).

5. **The migration in: 145 checks, 31 minutes, on the real package**
   Figures refreshed, argument unchanged. yt-cluster-lite/tests/migrate/README.md -
   Ubuntu 24.04 LXC containers, PostgreSQL 18 from apt.postgresql.org, the
   real .deb, ytctl --batch, systemd and one genuine PostgreSQL restart
   (max_prepared_transactions 0 to 100, shared_preload_libraries); four nodes
   joined one at a time, each from a dump of the one before, while every node
   already in the cluster keeps writing; a new term forced at the end by
   restarting the leader's ytserv (40_term.sh).
   yt-cluster-lite/tests/nightly/results.yaml records the suite at 145 passed, 0
   failed, 31 to 33 minutes, green in every entry through run 20261130-040041,
   whose totals were 8903 passed / 0 failed and which published 1.21.9.

6. **The writers' own logs are the oracle: lost, phantom, foreign**
   Unchanged. yt-cluster-lite/tests/migrate/writer.sh sends one plain
   BEGIN/INSERT/COMMIT a second over TCP with a password and records what it
   was told - OK, ERR (clean error, nothing committed), NOC (nothing sent) or
   UNK (connection broke mid-transaction) - and migrate/verify.py judges the
   nodes' rows against that log with three named failures: a row acknowledged
   and missing, a row refused and present, a row no writer sent.
   migrate/50_compare.sh adds the digests of mig_seq and mig_hot across every
   node, the roster count, one term, and mig_local - a table never put on the
   cluster, which reaches a new node in the dump alone.

7. **A physical copy must catch what committed while it was being taken**
   Unchanged. yt-cluster-lite/tests/migrate/35_copy.sh and the migrate README's
   copy row: node 5 added by ytctl --copy - PostgreSQL stopped through
   systemd, the data directory moved aside, pg_basebackup, the request undone,
   identity rows cleared, the backup's end written beside the copy row - while
   hot.sh updates mig_hot as fast as the leader commits, each transaction
   touching shared row 0 and a row of its own (MIG_HOT_ROWS, 20000). Checked:
   the copy follows, is in every roster, yt_info('E') copy_end says the backup
   held at least one such write, divergent stays 0, its copy rows go once it
   holds records of its own, and every node ends on the same mig_hot.

8. **What the migration test does not run**
   Unchanged. yt-cluster/migration.md names its own holes in the sentence
   rather than a footnote: the suite's first server starts at
   max_prepared_transactions = 0, so it exercises the restart path and the
   no-restart install "is not in a suite yet"; EL and the PGDG packages are
   untried (the commented include_dir line, the service name postgresql-18);
   and the way back out is covered in parts only - retirement under load in
   rmc/ and topo/ t7, the purge and DROP EXTENSION in lxc/ - with Part 1
   chapter 11 carrying the author's correction about the sharded case, cited
   here rather than restated, and migration.md's own stale "not yet as one run
   under load" wording not repeated.

9. **Not built: nothing orders a migration against in-flight DML**
   REVISED to record the status and hand the design over.
   yt-cluster/sge_worker.md section 10 states the gap plainly - a migration
   landing on the wrong side of a subterm does not corrupt rows, it corrupts
   their meaning, on some nodes and not others - and gives the operating
   instruction that follows; section 11 adds that the worker is "not enough to
   order a migration against concurrent writes", and yt-cluster/rdbm.md
   section 3 is the design that exists for it. New: sge/rollout.md is now the
   authoritative change request, dates itself 2026-12-01 and says "nothing is
   built yet"; sge/TODO.md item 00 records sge's own half as built at 2.6.0
   and unpublished (sge diff, the snapshot's indexes and mark) with YT
   Cluster's half open, and nothing in yt-cluster/ or yt-cluster-lite/tests/
   references diff_before or diff_after. The compatibility rules, the trial
   node, the refusal and the forced all-at-once roll are the two reserved
   chapters' subject (PLAN's author note of 2026-11-30, cap/p2/00_rollout.md):
   this section hands them over by name and lists none of them.

10. **Not built: no way in, and no view out**
    REVISED, and carries the new material's one genuinely new inventory row.
    Two absences the part has been conflating. There is no HTTP way in, so
    starting a roll takes a database connection (yt-cluster/sge_worker.md
    section 10) - stated once in 2.13 and reduced here to a status row. And
    there is no read-out either:
    cap/p4old/05-microservices-devops-and-monitoring.md proposes a web
    application over the external copy of the deploy history showing which
    environment is at which schema version, and nothing serves it - sge info
    "returns one node's deployment status as JSON" (sge_worker.md section 7),
    the yt:plan / yt:snapshot / yt:dump texts stay on the node the row was
    written on, and logdb* sits under "Not part of a roll" in the worker's
    refused-key list (sge_worker.md section 2), so the external copy the
    design rests on is refused for a roll at the statement. Status: design,
    asserted by the author, not built; the --logdb mechanism itself is 2.02's
    and is cited, not restated. Beside it: rdbm.md sections 4 and 5 design
    schema archives, deltas and promotion between environments and none exists
    (a roll carrying a script zip is not that), and mutate() was declared but
    left todo!() so that a peer calling it crashed the node, removed in ytserv
    1.1.83.

11. **The inventory in one table: design, assertion, or parsed and doing
    nothing**
    NEW, and it absorbs the baseline's standalone secret-store section, which
    cap/p2/00_outline.md assigns to 2.09. One table, a row per absence, each
    with its R2 status and the chapter that owns the mechanism, nothing
    restated: the secret store exists and the script source deliberately does
    not use it, for a stated reason (2.09's rule, one row here, cited from
    yt-cluster/sge_worker.md sections 2 and 3); the schema format's
    schema-level functions: and procedures: blocks parse, validate and do
    nothing (schema_guard/src/schema.yaml, "reserved for future usage - not
    yet implemented"; schema_guard/agent.md trap 8, "Parsed but not acted on";
    2.03 owns the list) - and their provenance is now the author's own
    marginal note in
    cap/p4old/03-developing-and-deploying-code-in-the-database.md, which
    proposes putting a function body, or a git link to one, into the schema
    structurally; masking and the obfuscated pushback from production into
    test and dev (sge/TODO.md's masking entry with its masked-view workaround,
    and the # todo line in sge/src/i18n/*_clc.yaml; 2.07 owns the gap) -
    provenance likewise article 03, which recommends a regular pushback with
    cleaning and obfuscation; 2.15's required_version, stored and read by
    nothing; and 2.16's unbuilt engine work.

12. **One declaration, three engines: two binaries built, the rest a plan**
    Unchanged in argument, refreshed to the repository at 2.6.0. Bounds
    chapter 16's claim with its own repository's words. sge/README.md:
    sge-sqlite (embedded, through turso) and sge-mysql (through sqlx) exist
    since 2.4.0, each a binary of its own, with the history table on each,
    schemas mapped for the target, .sql files applied by the database's own
    client, --plan and --snapshot. sge/TODO.md, dated 2026-11-19, names what
    is left on them - the config file, data files, compare, digest, git and
    zip sources, and the image and rpm builds - records MySQL as tried on one
    live MySQL 8.0, puts Oracle at the plan stage with none of Oracle's
    software shipped, and names a per-vendor matrix test as wanted and absent.

13. **The generator publishes its own limits, and 2.6 moved one of them**
    REVISED against the code: the baseline's version of this limit is stale.
    sge/README.md still carries two restriction notices in its own voice -
    schema and table definitions in YAML only, SQL or a constraint added to an
    existing column producing no ALTER TABLE (a foreign key excepted, by SQL),
    a composite primary key only at create - but the snapshot notice now reads
    indexes at 2.6 (each column's, one a column, the strictest unique one
    where a column is in several; an index's expression and WHERE not read)
    and starts the file with a # sge-mark naming the database's last V version
    and its R tag, while NOT NULL, foreign keys, CHECK constraints and special
    SQL are still out. So the limit that chose yt:dump over pg_dump
    --schema-only for the cross-node whole-schema compare
    (yt-cluster/sge_worker.md section 7, section 12 gap 3) is narrower than it
    was when that choice was made; 2.08 owns the catalog limit and its list
    needs this correction, and this section cites it and records the status.

14. **Where the argument fails**
    REVISED - six concessions, two of them new. Every green figure here comes
    from one lab, one network, four to six nodes and one PostgreSQL major. The
    migrate suite is exempt from the coverage measurement, so its 145 checks
    are a pass and not a coverage number (yt-cluster-lite/tests/nightly/nightly.sh
    COV_EXEMPT, yt-cluster-lite/tests/README.md). NEW: sge's 16 example directories
    each diff against a committed fixture and no CI runs any of them, so
    "tested" there means a human ran sge/test-all.sh against a Docker
    postgres:14. A green roll still says nothing about whether the change was
    backward compatible as application code reads it - sge 2.6's diff file
    judges the schema side, and sge/README.md says in its own voice that
    whether a column is still read is a fact about application code, while
    nothing in the cluster reads the file yet. NEW: the status table this
    chapter inherits is dated 2026-11-04 at sge 2.3.0 and ytserv 1.20
    (yt-cluster/sge_worker.md header) while the repository is at sge 2.6.0 and
    the nightly published 1.21.9, so some rows the chapter carries are older
    than the code. And the one problem section 10 calls the real correctness
    problem in a cluster has no check at all, because nothing orders it.

15. **What follows**
    REVISED - hands the part over three ways rather than one. What Part 2
    leaves the operator doing by hand in rows (a yt:roll row, a yt:plan row,
    reading yt_info('E') and sge_history, from yt-cluster/sge_worker.md
    sections 5 and 7); what the two reserved chapters take, named and not
    invented - restricting a roll to the cluster, judging node and version
    compatibility, and acting on an incompatible verdict (PLAN section 4's
    author note of 2026-11-30, cap/p2/00_rollout.md, sge/rollout.md); and what
    Part 5 is then asked to put a face on (cap/p2/00-part.md, PLAN.md section
    4 Part 5), with the note that Part 5 is unsettled pending the no-code work
    and that nothing in Part 2 is waiting on the interface to be correct.

## What no source provides

- No per-script check counts exist for the topology suite. migrate reports 145
  checks because it is its own suite; 38_sge_worker.sh's 27 assertions sit
  inside topology-1..4 and nightly/results.yaml reports those only in
  aggregate, so the roll's evidence cannot be given as a number the way the
  migration's can.
- No measurement of a roll anywhere. Nothing in any source times a roll, or
  says how long the mixed-schema window lasts - serially or all at once - at
  any node count or table size. Part 2 cannot close the way Part 1 chapter 30
  did, with every number in one table and its conditions: there are almost no
  numbers, only check counts and suite durations.
- No coverage map from the part's claims to named checks. Building one is this
  chapter's own work and no source cross-checks it, so a claim this chapter
  calls covered is covered on my reading of a test's header comment and
  nothing more.
- No coverage figure for the worker itself. sge has 93% of its lines under
  cargo llvm-cov; ytserv's state/sge_worker.rs has no separate figure, and the
  instrumented nightly measures the whole Rust workspace with migrate and
  jepsen excluded.
- No independent operator. Every run cited was run by this project on its own
  hardware; no source records a rolling migration performed on a production
  cluster by anyone else, nor a failure report from one.
- No defect history for the schema path. Part 1 chapter 25 could name nine
  topology defects and Jepsen's 51 findings; nothing in sge_worker.md, sge/ or
  yt-cluster-lite/tests collects the schema path's own historical defects in that
  form, so this chapter cannot do defect-first what the house style prefers.
- Almost no evidence for engines other than PostgreSQL. MySQL rests on one
  live MySQL 8.0 trial with no suite behind it, SQLite on the embedded use in
  yt-lite, Oracle on nothing; no cross-engine matrix test exists (sge/TODO.md
  names one as wanted).
- The two install paths migration.md marks untested - the no-restart install,
  and EL/PGDG - have no source saying what covering them would take, so the
  chapter can name the hole but not price it.
- NEW: nothing in any source says what the designed cross-environment web view
  would read on a cluster. Article 05 names the want; logdb* is refused at the
  statement in module M (sge_worker.md section 2) and the environment-variable
  route is a silent bypass the same section warns about, so the chapter can
  state the absence and cannot price it or sketch a route.
- NEW: sge diff's verdict is unexercised beyond one unit test.
  sge/src/main.rs's diff_compares_two_snapshot_files asserts two error codes
  (SGE-E714, SGE-E715) and that a run on an int4-to-int8 widening succeeds; it
  does not assert the verdict text. No example directory uses the flags, and
  no sge workflow runs the examples at all.
- NEW: the article series carries no internal dates. Nothing in cap/p4old/*.md
  dates itself; the only date available is 2026-11-30, when PLAN added the
  series as source material. The two provenance rows this pass gains are
  therefore the author's own prior statement of intent, not a dated roadmap,
  and the chapter must not present them as the latter.
- The option refuse list in sge_worker.md section 2 (which keys are not part
  of a roll) is owned by no Part 2 outline. 2.13 owns roll-row refusals, not
  module M's key refusals. This chapter needs one clause of it for the logdb
  row and should flag the list as unassigned rather than take it.

## In the contract, in no source read

- PLAN row 17's "the per-node execution loop ... not wired yet" is still
  contradicted by the sources. sge_worker.md's status table marks the worker,
  its trigger, its gRPC calls and the archive transfer as working and tested
  by topology/38_sge_worker.sh, and the nightly runs it. Correct the row
  rather than write it as given.
- PLAN row 17's "the secret store ... not wired yet" has no designed feature
  behind it. Nothing in sge_worker.md, secrets.md or sge/ describes a planned
  route from a roll's git credentials into the secret store. What the sources
  support is a deliberate choice with a stated reason - db_password never in a
  row, credentials left as file paths because the config row replicates, a
  token in the git URL refused at the statement - so this is an absence, not
  an unfinished wiring job.
- Any claim that a rolling migration is safe under concurrent writes to the
  tables it touches. sge_worker.md sections 10 and 11, rdbm.md section 3 and
  sge/rollout.md's own Today section all say the opposite.
- Any figure for cluster size, table size or duration at which the roll has
  been demonstrated. The sources name 4 to 6 nodes in LXC and docker and no
  table-size or elapsed-time bound at all.
- A verdict on whether Part 2's claims hold outside a lab. The nightly is
  strong evidence that the code does what its tests say; nothing in the
  sources speaks to a production estate, and a green badge must not stand in
  for one.
- NEW: that the external history copy is a cluster feature. Article 05's web
  view rests on it, and logdb* is on the worker's refused-key list, so the
  arrangement the design assumes is unavailable to a roll by construction. The
  chapter must not present the view as a near-term cluster feature.
- NEW: that a compatibility verdict now closes Part 2's central gap. sge diff
  exists at 2.6.0 and TODO.md marks it unpublished; nothing in yt-cluster/ or
  yt-cluster-lite/tests/ reads diff_before or diff_after; rollout.md dates itself
  2026-12-01 and says "nothing is built yet". The cluster half is design, and
  it is the reserved chapters' subject, not this one's.
- NEW, against the baseline outline itself: its line that the snapshot keeps
  "not NOT NULL, foreign keys, indexes or special SQL" is stale.
  sge/README.md's snapshot restriction notice reads each column's index at
  2.6. Carrying the old wording would put a false statement in the book.

## On the sources

I read both new article files rather than trusting the summary, and both
claimed gains are there, with one correction: the articles carry no internal
date, so the provenance they give is the author's own prior statement of
intent, not a dated statement - the only date is 2026-11-30, when PLAN added
the series. Article 05 earns a real new row that the chapter did not have and
that is genuinely a different absence from the six-times-recorded \"no HTTP
way in\": it proposes a web application over the external copy of the deploy
history showing which environment is at which schema version, and nothing
serves a read-out - sge info answers for one node as JSON
(yt-cluster/sge_worker.md section 7), the check texts stay on the origin node,
and logdb* is refused at the statement under \"Not part of a roll\" (section
2), so the external copy the design rests on is unavailable to a roll; status
design, asserted by the author. Article 03 is marginal as promised and changed
only provenance, so instead of a section it gave two rows in a new
consolidated status table (section 11) that also absorbs the baseline's
standalone secret-store section, which cap/p2/00_outline.md assigns to 2.09.
Article 05's logdb status note also forced a correction larger than itself:
nightly.sh's own build() comment says sge is a repository \"the nightly does
not use\", and no workflow under sge/.github/workflows/ runs sge/test-all.sh,
so the baseline's \"all gated by the nightly\" was wrong for two of the four
estates - section 2 is rewritten and section 14 gains the concession.
Re-reading the code at 2.6.0 forced two more: the snapshot now reads indexes
and carries a mark (section 13 rewritten; 2.08's limit list needs the same
fix), and sge's half of TODO item 00 is built and unpublished while the
cluster's is not (section 9). What I refused: the compatibility rules, the
trial node, the refusal and the forced all-at-once roll in sge/rollout.md - I
record only that the change is not built and hand the design to the two
reserved chapters by name; the --logdb mechanism, which is 2.02's; the
parsed-but-not-acted-on list, which is 2.03's; the masking gap's mechanism,
which is 2.07's; the rollback material in article 03, which is substantial and
sourced but belongs to the reserved incompatibility chapter and the part's
unowned no-undo question, not here; and the older product name - Rumba[rdbm] /
РБ in both articles is mapped forward to YT Cluster and sge and never printed
as current."

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Утверждение стоит проверки только тогда, когда оно может не сработать
2. Доказательства приходят из четырёх хозяйств, а ночной прогон закрывает
   только два
3. W1-W27: раскатка, разобранная по утверждениям
4. Один тест доказывает корректность, остальные ловят регрессии
5. Миграция внутрь: 145 проверок, 31 минута, на настоящем пакете
6. Оракул - это журналы самих писателей: потеря, фантом, чужая строка
7. Физическая копия обязана догнать то, что закоммитилось во время её снятия
8. Чего тест миграции не прогоняет
9. Не построено: миграция не упорядочена относительно идущих DML
10. Не построено: ни входа извне, ни сводного вида по окружениям
11. Инвентарь в одной таблице: проект, заявление, разбор без действия
12. Одно описание, три движка: два бинарника собраны, остальное - проект
13. Генератор публикует собственные ограничения, и в 2.6 одно из них
    сдвинулось
14. Где аргумент не работает
15. Что дальше
