---
published: false
---

# Part 2 - what it comes to

*Not book content.* What the part comes to, measured against the section 3
floor of 500 K characters of prose, with each chapter outlined independently
from its own sources before the totals were added up. The per-chapter
reasoning is in `CC_outline.md` beside each chapter.

The chapters project **442 K characters across 17 chapters**, averaging 26 K.
Against the 500 K floor the audit's verdict is **short**, and the arithmetic
is below: a projection is not a realisation, and Part 1 realised about 0.71 of
what it planned.

The audit's own total is **494 K**, more than the table below, because it
counts chapters the table cannot: it says in the verdict what it assumed for
them.

The 13 re-outlined chapters rise from 305,500 to 338,000 characters and the
four untouched ones hold 104,000 (2.12 at 24 K, 2.09 at 27 K, 2.13 at 26 K
provisional, 2.16 at 27 K), so the 17 chapters now project 442,000 against the
previous audit's 409,500: the seven articles are worth +32,500, or 7.9%, which
closes about a third of the 90,500 gap and no more. Counting the two reserved
chapters at 26,000 each - the assumption I used is the part's own post-article
mean of 26.0 K, defensible because cap/p2/00_rollout.md already holds 18 K of
collected source for them and eight chapters hand them material - gives
494,000 across 19 chapters, still 6,000 under the floor on paper (98.8%) and
nearer 425,600 in realisation terms (19 x Part 1's realised 22.4 K), because
Part 1's 0.70 ratio is a realised-against-plan ratio and applying it to
projections already below plan would double-discount. So the articles moved
the part from 18% short to 1.2% short as a projection and from ~110 K short to
~75 K short as a forecast; the floor is still reached by chapter count and
step 3, not by the articles, and ~15-20 K of the gain is contingent on sge
2.6.0 publishing.

## Chapters their sources cannot fill

- 2.15 Server functions and schema version requirements - 19,500, the only
  chapter that still calls itself thin and the only one the articles did not
  move materially (+500). Its own verdict: the article supplies a requirement,
  not a mechanism, so 00_outline's recommendation to fold it into 2.11 stands.
- 2.12 Why schema is the hard part of high availability - 24,000, not
  re-outlined and gaining nothing from the seven articles, while seven of its
  fourteen sections are owned by 2.11, 2.13, 2.14 and 2.17 and its section 12
  is now factually stale on the nightly. The merge with 2.01 is more
  attractive than before, because 2.01 rose to 25,000 on exactly the argument
  2.12 lacked.
- 2.06 Table templates and custom SQL in a schema - 25,000, but the gain is
  entirely on the custom-SQL half. No article in the series mentions templates
  at all, so template coverage stays parse-level only, none of the 16 example
  directories uses `template:`, and the chapter is one subject propped up by a
  second.
- 2.17 Verified, and not built - 21,000, unchanged by the articles and with
  its evidence base weakened by them: article 05's logdb note forced the
  correction that the nightly gates two of four estates rather than all four.
  It still cannot close the part the way Part 1 ch30 did.
- 2.03 Non-versioned schema control - 24,500, a +500 gain, and its merge case
  has no repository artefact at all: sge/docs/S1_0__schema_alise.yaml and
  S1_0__schema_john.yaml are byte-identical post-merge files while
  sge/docs/README.md still describes them as two developers' changes.
- 2.08 Dump, compare, reverse engineer - 27,000 on paper but conditional, not
  thin: five of its fifteen sections rest on sge/rollout.md's 'Built in sge
  (2.6.0, 2026-12-01, not published)', dated tomorrow. Confirmed present in
  sge/version.md line 1; if 2.6.0 does not publish, 2.08, 2.10, 2.14 and 2.17
  lose most of the pass's gain.
- 2.13 Rolling across the cluster - 26,000 held provisional, since the chapter
  is being rewritten in the YTT session and three of its sections (10, 13, and
  the operator-interface material) are the ones other chapters hand to it or
  take from it.

## Sections two chapters both claim

- The undo path, which the previous audit recorded as owned by nobody, is now
  claimed by five chapters at once: 2.01 sections 5 and 11 (the second
  refusal, clearing the checksum as all there is of a rollback), 2.02 section
  4 (clearing it is the only lever), 2.03 section 11 (nothing to go back to),
  2.10 section 6 (restore production downward, rehearse, write repair scripts)
  and 2.14 sections 11-12 (the sanctioned ledger edit, the forward fix
  rehearsed on a restored copy). Article 06 section 2 and article 03's ranked
  options are the single source behind all five. One owner needed before step
  2.
- The schema gate during a mixed window had four claimants - 2.12 section 8,
  2.04 section 13, 2.13 section 13, 2.14 section 13 - and its mechanics (the
  three-valued verdict, with_size_cut) have also been handed to the reserved
  compatibility chapter by 2.11. The old ruling was one owner, 2.14, and it
  stayed unexecuted because 2.12 and 2.13 were never re-outlined.

  **Ruled, 2026-12-01, and the split is deliberate.** PLAN.md's corrected
  contract for 2.12 of the same date turns that chapter's whole thesis on the
  gate: what a cluster whose nodes disagree about a column loses is the
  consistency *check*. A chapter cannot argue that without the gate in it, so
  one owner is no longer the right answer. The gate divides by what it is being
  used to say:
  - **2.12 owns the verdict as an argument**: that a column skew reports as one
    schema difference instead of N divergent rows, the three-valued verdict with
    `Unknown` not blocking and why a gate failing closed would be worse, and
    that while the gate holds a table recon neither compares nor repairs its
    rows while no row is refused a write. It states these to make its thesis and
    points here for the rest.
  - **2.14 owns the gate as an operator surface**: reading `yt_info('W')`,
    the `ignore_col` suggestion and when to take it, `with_size_cut` and how a
    widening is judged against a rename, clearing the gate by converging the
    schema, and what the cross-node plan, snapshot and dump compare does and
    does not see.
  - **2.04 and 2.13 cite one of the two and add nothing.** 2.04 needs only that
    an absent column is not a dropped column; 2.13 needs only that a roll can
    leave a table held.
- `--etl=clean` as the only generated statement that deletes rows from a user
  table is now a section in two chapters: new 2.04 section 9 (taken from
  article 07 section 3, verified at sge/src/dbm_etl.rs:890) and 2.07 section 9
  (clean deletes by the keys the file holds). 00_rollout.md states the cluster
  consequence a third time.
- The single-transaction opt-out and its cost is a section in both 2.05
  (section 11, 'the controls come in a symmetric pair') and 2.06 (section 12,
  'One transaction per file, and what it costs to give it up'), both drawn
  from article 02 - and 2.05's own note refuses the symmetric-pair framing its
  section title still carries.
- The hazard of a declaration recreating what a versioned script dropped is a
  section in both 2.04 (section 11, 'Contract is two edits') and 2.05 (section
  10, 'Two hazards, one in each direction'), and 2.06's note hands the same
  article-02 material to both chapters rather than to one.
- Baseline has three readings and no owner: 2.01 section 12 (adoption -
  prepare, baseline, a second folder), 2.02 section 12 ('The baseline row is
  the lock'), while 2.01's own note records that it refused the baseline
  section because it is 2.03's - and 2.03's new section list no longer
  contains one.
- Expand-and-contract and the breaking-change list: 2.12 sections 4, 5 and 7
  against 2.11 sections 2, 3 and 5. Unchanged from the previous audit because
  2.12 was not re-outlined, and 2.11's re-outline sharpened its own version
  (five changes plus a sixth, the four-slot gate), which widens the overlap
  rather than closing it.
- 'No HTTP way in; a roll takes a database connection' is still in 2.12
  section 11 and 2.17 section 10 ('no way in, and no view out'), with 2.13 -
  the chapter 00_outline assigned it to - being rewritten elsewhere.
- 'What the nightly proves': 2.12 section 12 against 2.17 sections 2 and 5.
  2.12's version is now also stale: 2.17 established that no workflow under
  sge/.github/workflows/ runs sge/test-all.sh (confirmed - apt, audit,
  coverage, sbom, scout, trivy only), so the nightly gates two of the four
  estates, not all four.
- The shipped `sge diff` is newly described in 2.08 section 8, used as a
  plan-time artifact in 2.10, and its verdict half handed to the reserved
  chapters by 2.11 and 2.14. Three chapters plus the YTT session now touch one
  subcommand that no outline owned a week ago; state the owner before that
  session writes its own account.
- Article 05's external log database and version read-out appears in 2.02
  section 11, 2.08 section 7 and 2.17's new design row. 2.08 points at 2.02
  bullet 11, so this is nearly resolved, but the status row is a third
  telling.

## In the author's outline, carried by nobody

- Security, the third item in the author's bullet 'app dependencies, backward
  compatibles, security and no downtime deployments', still has no chapter.
  The articles did not help and made the hole more visible: 2.05 explicitly
  hands article 04's privileged-account split to 'the unowned security
  chapter'. Source exists - schema_guard/src/grant.rs, with_revoke, the
  `security:` key, row-security declarations, and 2.04's correction that
  MigrationOptions has an eighth field, security: SecurityMode, whose lsr mode
  emits DROP POLICY at schema_guard/src/security.rs:771-777 outside all seven
  guards and outside fail-fast.
- 'No downtime deployments', the same bullet's second half, is still unowned,
  and 2.06 now points a clause at 'the unowned no-downtime chapter'. Its
  material is scattered across four chapters: lock levels and CREATE INDEX
  CONCURRENTLY under --single-transaction=false (2.06),
  statement_timeout/lock_timeout (2.10), with_ddl_retry - which 2.14 has now
  grounded as 100 DO-block attempts at lock_timeout='1000ms', cluster-settable
  in the C sg_migration row, off by default, declared tables only - and the
  dump's 10 s lock wait (2.08).
- The undo question has flipped from unsourced to sourced-and-unowned. Article
  06 section 2 and article 03's ranked options now answer 'the roll succeeded
  and was wrong', and 2.08 and 2.17 both hand that material to the reserved
  incompatibility chapter while 2.01, 2.10 and 2.14 keep pieces of it. No
  chapter answers it for a cluster, and the reserved chapters are specified
  from a change request where every line is design.
- Backfill across the mixed window - populating a new column at size on a
  running cluster - is still unowned. 2.11's note hands it away by name ('the
  no-downtime, privileged-account and backfill material to the chapters that
  should own it'), and those chapters do not exist.
- The industry and standards background the plan promises is still carried by
  nobody, and 2.01 closed the door on getting it from the articles: it refused
  'any phrasing that would turn the articles' SQL critique or their framework
  framing into a sourced statement about Flyway's or Liquibase's documented
  behaviour'. So PostgreSQL ALTER TABLE lock levels, gh-ost,
  pt-online-schema-change, Rails/Django/Alembic/EF models, Liquibase changelog
  formats, preconditions, contexts, rollback blocks and repair/clearCheckSums
  remain unassigned - and they are the part's one legitimate route to prose
  length.
- Sequencing one migration across several databases on one cluster, and
  whether two rolls in two databases may run at once, is still unanswered:
  2.13's recorded gap, 00_rollout.md's open ruling 6, with the per-target row
  lock in sge/src/dbm_log.rs load_all as the only primitive.
- Observability of a roll. 91_otel.sh exports no sge metric, an internal note puts
  sge outside the sink, and the external read-out article 05 proposes is
  unavailable by construction - logdb* is on the worker's refuse list under
  'Not part of a roll' and refused at the statement. 2.17 records the absence;
  no chapter shows the operator's view while a roll is halted, which the part
  page promises.
- Oracle. sge/TODO.md names sge-oracle and the part still never states plainly
  which engines are in and out; only 2.16's gap list mentions it.
- The part's own annotation at cap/p2/00-part.md line 18 still asserts that 'a
  schema change has to be ordered against ordinary writes on every node',
  which 2.12, 2.11, 2.15 and 2.17 all establish is not built. Uncorrected
  since the previous audit.
- Figures: the 16 PNGs now in cap/p4old/img/ are source material, PLAN's Part
  4 row still budgets ~12 figures, and no chapter outline claims any article
  figure except 2.07, which refuses 7-1 as a third-party meme. Step 4's budget
  for this part has not been reconciled with the new source.

## What to do about it

Do not pad, and do not try to reach 500 K from 19 chapters: that needs 26,316
each, which is above Part 1's realised 22,893 on far better sources. Five
moves, in order. (1) Write the 13 re-outlines to disk first - all 18 sidecars
in cap/p2/ are still pre-article (zero occurrences of 'p4old', and
cap/p2/02_outline.md still reads 'Projected 21 K characters across 15
sections'), so the +32,500 exists only in this pass's output and step 2 would
consume the stale version. (2) Execute the two merges the sources already
justify and spend the budget on chapters the author's own outline asks for:
fold 2.12 into 2.01 and 2.15 into 2.11 (-43,500, 19 chapters to 17), then add
the three unowned chapters - security-and-privileges, no-downtime, and
recovery-after-a-wrong-roll, which the articles have just turned from
unsourced into sourced - at the part's 26,000 average (+78,000). That is 20
chapters at 528,500 projected, every chapter standing on sources it actually
has, and at Part 1's realised 22,893 it lands near 458,000. (3) Take the rest
from step 3, as the plan already says this part must: 20 chapters x 5 examples
at Part 1's better Examples sections (5-8 K, as p1 ch18 at 7,638 and ch19 at
8,025) is 100-120 K, which clears 500 K honestly - but all 16 sge example
directories are single-database, so the cluster examples have to be derived
from the topology scripts and actually run, since Simulated or Illustrative
does not count as tested in the part index. (4) Settle the eleven ownership
questions above before writing, three of them urgently because the YTT session
is drafting against them: one owner for the undo material (the new recovery
chapter), one for the schema gate (2.14, per the existing ruling), and one for
`sge diff`. (5) Correct what is wrong before step 2 writes to it: PLAN.md's
Part 2 source rows 07, 09, 13, 16 and 17, where row 13 still says 'the leader
expands, the scheduler executes' and no source supports it; the p2/00-part.md
annotation at line 18; PLAN.md's new author's note and p4old/README.md, which
both state that the repository does not have the sge/examples/{etl,...} source
when etl, s1etl, s2etl and s3etl all exist with fixtures; the four chapter
notes claiming cap/p4old/README.md does not exist when it does, at 6,110
bytes, carrying the article-to-chapter map those notes went looking for; and
32_schema_change.sh's header, which still credits the node order to the
dropped yt_migrate().

## Chapter by chapter

| ch | chapter | K | sections | sources |
|---|---|---:|---:|---|
| 01 | Why schema is the hard part of high availability | 24 | 14 | sufficient |
| 02 | The industry standard, and what is kept | 25 | 15 | sufficient |
| 03 | Versioned, immutable, repeatable | 29 | 15 | abundant |
| 04 | Non-versioned schema control | 24 | 15 | sufficient |
| 05 | What the generator will not do | 26 | 15 | sufficient |
| 06 | Mixing declarative and imperative | 29 | 15 | sufficient |
| 07 | Table templates and custom SQL in a schema | 25 | 15 | sufficient |
| 08 | Dictionaries and built-in ETL | 30 | 15 | sufficient |
| 09 | Dump, compare, reverse engineer | 27 | 15 | abundant |
| 10 | Where scripts come from | 27 | 13 | sufficient |
| 11 | Dry run, plan, approval | 29 | 15 | sufficient |
| 12 | Backward compatibility: the rule that matters | 26 | 15 | sufficient |
| 13 | Rolling across the cluster | 26 | 15 | sufficient |
| 14 | Checking state, and recovering a halted roll | 27 | 15 | sufficient |
| 15 | Server functions and schema version requirements | 20 | 14 | thin |
| 16 | One schema, several engines | 27 | 15 | sufficient |
| 17 | Verified, and not built | 21 | 15 | sufficient |
