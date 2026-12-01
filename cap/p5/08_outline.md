---
published: false
---

# 5.08 The no-code plan - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 20 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Nothing in this chapter is built**
   The status frame, stated once so the rest of the chapter can be read as a
   plan: `ytcluster_ui/nocode.md` opens with "Analysis and plan, nothing
   built", and the no-code UI is scoped to yui's web only - ytctl's TUI keeps
   its own screens and gets none of it. Everything after this section is R2
   **Design**; the chapter's job is to publish the shape of the plan and its
   unanswered questions, not to describe a feature. Source: `nocode.md` head
   and §6.

2. **Where the code would live, and what it would not touch**
   The placement decisions of `nocode.md` §6.1 with the negative list of §6.5:
   the model, validation, OpenFlow types, the sg-schema reader and the BPMN
   conversion in yui itself; the executor in rppd behind a feature; approvals
   in etcds; the table's cluster config read over SQL via
   `yt_info('a:<db>.<schema>.<table>')` so yui links no YT crate. Not touched:
   ytctl (web only), signon, ytproxy, yt-cluster-lite. Sources: `nocode.md`
   §§6.1, 6.5.

3. **The engine keeps itself in five replicated tables**
   `yt_nc_form`, `yt_nc_flow`, `yt_nc_run`, `yt_nc_step`, `yt_nc_signoff` are
   declared as schema_guard YAML in the cluster's own database and synced like
   any other table, each with a history table by the plan's own R3 rule; a
   form row holds JSON Schema plus UI schema as YAML text, read as JSON by
   JSON Forms. The point the section settles: the no-code layer is subject to
   Part 1's replication and Part 2's schema discipline rather than sitting
   beside them. Sources: `nocode.md` §§6.1, 8 (the form-format paragraph).

4. **The phase table, and the order the dependencies force**
   Ten phases in the core (P0 decisions, P1 model and metadata, P2 forms in
   yui, P4 etcd auth, P5 flow executor, P6 approval steps, P7 flows in yui, P8
   BPMN, S1 the schema_guard key, T the end-to-end suite) and two optional (P9
   files in git, P10 read-only imports), read as a dependency graph rather
   than a schedule: P1 is the root, P2 hangs off it, P4 depends on nothing in
   this plan, and P6 needs both P4 and P5. Source: `nocode.md` §6.2 (the phase
   table's `depends on` column).

5. **The critical path runs through another repository**
   P4 is not this plan's work: etcd's own documentation records that ytserv
   does not build etcds with `approvals` because it needs `auth` adopted
   first, and that adoption means `peer_token` from the cluster's secret
   store, `auth_db_url` on a database carrying signon's tables, and ytserv's
   and rppd's in-process etcd calls sent as a peer's. Until that lands,
   approvals - and so milestones 3 and 4 - cannot start. Sources:
   `etcd/agent.md` §§"Approvals - not adopted yet", "Auth - not adopted yet";
   `nocode.md` §§1, 6.2.

6. **The approval gate exists; the process around it does not**
   What is shipped in etcd 0.25 is one gate per queue: a definition `{need,
   alias}`, votes on the six-level signon scale (view, comment, recommend,
   approve, veto, override), the leader deciding, at-least-once release. What
   P6 adds is everything a process needs and the gate has not: a gate per
   step, candidate groups as signon ACL entries on that queue, deadlines and
   escalation by rppd cron, a sign-off kept with the hash of what was signed -
   and a self-approval refusal that does not exist in etcd's `vote()` today.
   Sources: `etcd/approval.md`, `nocode.md` §§1, 5 (R5), 6.2 (P6).

7. **Forms are usable before any flow exists**
   The four milestones of `nocode.md` §6.3, and the reason the order is the
   right one: milestone 1 (P0-P2) delivers the config editor and a table's
   rows through generated or stored forms, with dropdowns, history, LABAC and
   the table's cluster config, and is stated as usable alone before any flow;
   milestone 2 is flows without approvals, 3 is approvals, 4 is the flow UI
   and BPMN. Only milestone 1 is independent of the etcd-auth dependency of
   the previous section. Source: `nocode.md` §6.3.

8. **The plan is costed in days and in model tokens**
   The estimating method, which is itself the artefact worth examining: lines
   of code with unit tests adding 30-40%, days of effort, and a token budget
   derived from a stated rate of about 0.4M tokens per thousand lines with
   tests - totalling 15,700-24,600 lines of code (20,400-34,400 with tests),
   32-44 days and 6.6-10.2M tokens for the core, plus 2,000-3,300 lines
   optional. The section states plainly that these are the plan author's
   estimates, unvalidated against any delivered phase. Source: `nocode.md`
   §6.2 (header note and the totals table).

9. **Nine decisions that have to be answered before the first line**
   D1-D9 as they stand, grouped by what each one moves: the flow format
   (OpenFlow itself or a format of YT's own with a converter), where a form's
   rows come from (yui applying signon predicates, or ytproxy with the
   person's labac token), the executor's home (rppd or ytserv), the expression
   language (a small one of YT's own, or an embedded JavaScript engine,
   rejected once already), whether plan C's applications share the form rows,
   and three that decide whether schema_guard and signon change at all (the
   `history` key, a foreign key's `label:`, a column-level LABAC rule). P0
   exists because P1's scope is not fixed until these are answered. Source:
   `nocode.md` §6.4.

10. **Two of the open questions are licence readings, not engineering**
    Q1 and Q4 of `nocode.md` §7 gate names and reuse rather than code:
    Windmill's LICENSE notice lists the OpenFlow and OpenAPI specs under
    Apache-2.0 while its docs page states no licence, which has to be read
    from the LICENSE text before YT calls its format OpenFlow-compatible; and
    the bpmn.io licence text - not fetched by the plan - decides D9, because
    shipping bpmn-js or form-js inside yui is the alternative to writing a
    BPMN editor. The licence landscape itself belongs to chapter 07; what this
    section settles is which phases the two unread documents block. Sources:
    `nocode.md` §7 (Q1, Q2), §6.4 (D9).

11. **Four other repositories get a version bump**
    The cross-project ledger of `nocode.md` §6.5, which is what makes this a
    cluster plan rather than a UI plan: an etcd minor for the self-approval
    refusal, a ytserv minor for etcd auth and an `approvals` build, an rppd
    minor for the executor and the same auth settings, schema_guard 2.6.0 only
    if D6 or D7 choose sg keys, and a `nocode/` suite in the public test
    repository. Each row names the phase that needs it and the requirement
    behind it. Source: `nocode.md` §6.5.

12. **The end-to-end suite is a phase, not an afterthought**
    Phase T names nine checks before any of them can be written: a form
    rendered in yui, a reference dropdown, a history panel, a field hidden by
    level, a write refused on a read-only zone, a flow surviving a node's
    restart, a two-step BPMN approval process, two of three approving with a
    veto and an override, and self-approval refused. The section reads them as
    the acceptance criteria the rest of the plan lacks, and notes they land
    per phase rather than at the end. Source: `nocode.md` §6.2 (row T).

13. **The model drafts the form, the validator refuses it**
    The one piece of the plan that is a design choice about authoring rather
    than about runtime: forms generated from the sg schema without a model,
    then refined or drafted by local `yt_llm` calls, with every answer
    validated before it is saved - a valid form, tables and columns the schema
    actually has, allowed widgets, access levels signon knows - at a cost of
    about 400-800 lines added to P1-P2. This is why a generated-and-validated
    form row beat a page of SQL that cannot be checked before it runs. Source:
    `nocode.md` §8 (the decision paragraph and the form-format paragraph).

14. **Where the argument fails**
    The real concessions: not one line of this exists, so every band in the
    phase table is an estimate with no delivered phase to calibrate it
    against; P1's scope is undefined until D1-D9 are answered, which makes the
    line counts estimates of an undecided thing; the plan's hardest dependency
    (etcd auth in ytserv and rppd) is outside it, and if that slips, three of
    four milestones slip with it while only forms can proceed; the phase
    numbering skips P3 with no explanation in the source; the scope decision
    that the no-code UI is web only leaves ytctl's operators with the three
    TUI editors and none of the forms, so the two interfaces diverge rather
    than converge; and a plan whose first phase is "answer the decisions" is
    one whose later phases cannot yet be promised. Sources: `nocode.md` §§6.2,
    6.4, head; `etcd/agent.md` §§"Approvals - not adopted yet", "Auth - not
    adopted yet".

15. **What follows**
    Chapter 09 leaves the plan and returns to what is shipped - sign-in
    through `signon` and the `--sso` file, documented in
    `ytcluster_ui/README.md`; chapter 10 takes the token question that sign-in
    raises; chapter 11 models an approval as a BPMN process against the gate
    this chapter costed; and chapter 14 collects the whole part's status,
    including where this plan sits beside the Vue port's own unfinished phases
    2-8. Sources: `ytcluster_ui/README.md` §Sign-in, `vue-plan.md` §5, PLAN.md
    §4 Part 5.

## What no source provides

- No estimate-versus-actual calibration exists anywhere in the tree.
  `vue-plan.md` §5 records phase 1 as built with its line counts, but those
  are the delivered figures, not an earlier estimate measured against them, so
  the chapter cannot tell the reader whether this plan author's bands have
  historically held. A good chapter would want one data point and there is
  none.
- No schedule. §6.2's "days" are effort, not dates; there is no staffing
  assumption, no calendar, no sequencing against yt-cluster releases, and no
  rollback or de-scoping order if a phase overruns. The plan's thesis word
  "milestones" implies more than §6.3 supplies.
- The phase numbering jumps P2 to P4 with no P3 anywhere in §6.2 or the totals
  line ("core: P0-P8, S1, T"). Either a phase was dropped or the numbering is
  an artefact; the source does not say, and the chapter can only note it.
- `openflow.openapi.yaml` is named repeatedly but is not vendored anywhere
  under M:/vk-home/git, so the chapter cannot show what an OpenFlow document
  actually looks like, nor check §4's claim about the suspend step's fields,
  without fetching an external specification. Likewise no BPMN 2.0 sample file
  and no `BPMN20.xsd` are in the tree.
- No worked example of a stored form. §5.1 gives a seven-line `fields:`
  snippet; there is no complete `yt_nc_form` row, no UI schema, and no
  OpenFlow flow document, so Part 5's example estate for this chapter has
  nothing to lift and would have to be authored and marked Illustrative.
- Nothing to photograph. The part plans ~18 figures as its most visual; for
  this chapter no form, flow editor, run view or inbox exists, so every figure
  here must be a dependency graph or a phase diagram drawn from the tables,
  not a screenshot.
- The bpmn.io licence text is not in the sources - the plan says so itself
  (Q2, "its text not fetched here") - so the chapter cannot resolve the
  question that decides D9, only state it.
- No risk register, no success criteria beyond phase T's nine checks, and no
  statement of who would do the work or against what capacity. The token
  budget implies model-assisted authoring but the sources do not state the
  assumption behind the 0.4M-per-kloc rate.

## In the contract, in no source read

- "Milestones" in the plan's thesis, read as scheduled commitments. §6.3 gives
  four ordered capability bundles with no dates, no release targets and no
  owner; the chapter can publish the order and the independence of milestone
  1, and must not imply a timeline.
- Any claim that the plan has been reviewed, approved, resourced or scheduled.
  The sources show it written down and the bases chosen; nothing shows it
  accepted into a release plan. `ytcluster_ui/TODO.txt` records only that the
  bases are chosen and the estimates are in nocode.md.
- Any description of what the no-code UI will look like, feel like, or be like
  to use. Six views and about 1,400 lines of Vue exist (clusters, runtime
  stats, sign-in, DPoP); nothing of forms or flows exists in any form a
  chapter could describe.
- The estimates' accuracy. R3 requires numbers to carry their conditions;
  these are planning bands, not measurements, and no condition in the sources
  makes them checkable. The chapter may report them only as the plan author's
  estimates and must not present days or tokens as a cost.
- Any statement that the BPMN subset round-trips with Camunda or Flowable. §4
  names the mapping (user task, exclusive gateway, parallel gateway,
  sub-process, timer) as a design intention; no file has been converted in
  either direction and no tool has read one.
- A comparison of this plan against plan C's earlier numbers as a revision.
  `TODO.txt` `[apps]` and `[flows]` carry their own estimates (9,000-16,000
  and 6,000-9,300 lines) and nocode.md does not state that it supersedes them,
  only that its forms reuse the TUI editors' queries and rules. Treating §6 as
  a replacement for plan C would be a reading, not a source.

## On the sources

Sources read in full: ytcluster_ui/nocode.md (34.5K, all eight sections - §6
is the chapter's assigned source and runs ~87 lines across 6.1 placement, 6.2
the phase table, 6.3 four milestones, 6.4 decisions D1-D9, 6.5 the
cross-project ledger; §7 holds Q1-Q4, the open licence questions, which belong
here as decisions still open while §§2-4 and 8's comparison belong to chapter
07); ytcluster_ui/TODO.txt (6.8K, `[nocode]`, `[apps]`, `[flows]`);
etcd/approval.md (4.7K, the shipped gate's whole contract); etcd/agent.md
§§Approvals, "Approvals - not adopted yet", "Auth - not adopted yet", Known
gaps; ytcluster_ui/README.md (7.8K); ytcluster_ui/vue-plan.md §5 (the phased
plan table and its three gates). House style absorbed from
cap/p1/16-consistency-as-configuration.md (29.9K, 14 H2 sections) and
cap/p4/01-the-glue-moved-into-the-database.md (15.8K, 10 H2 sections); the
Russian standing titles are taken verbatim from
cap/ru/p1/16-consistency-as-configuration.md ("Где довод не работает", "Что
дальше"). Every source the plan row names exists; nothing was missing. Three
notes for the author. (1) R4 bites hard here: nocode.md is an ytcluster_ui
design doc, classed internal, and PLAN.md §2 R4 forbids reproducing decision
logs, owner names, dated internal deliberations or TODO lists verbatim. Almost
every paragraph of §6 carries a date and an "(owner, 2026-11-25)" attribution,
and §6.4 is literally a decision log. The skeleton above is written to publish
structure, dependency and open question while dropping dates and attributions;
the token-budget section (8) is the one most exposed to that rule and is the
author's call to keep or cut. (2) The plan row for 5.08 names only `nocode.md`
§6. The chapter as outlined needs §7 as well, plus `etcd/agent.md`'s two "not
adopted yet" sections and `etcd/approval.md` for the dependency that dominates
the phase order, and `vue-plan.md` §5 for the handoff to chapter 14; the row
should be widened rather than the chapter narrowed. (3) Boundaries held: the
candidate and licence comparison stays in 07, the cell views and editors of
§5.1 stay in 05, BPMN as a modelling notation stays in 11, and
done/in-progress/not-started for the Vue port stays in 14. The overlap worth
watching is 07 and 08 both touching Q1/Q2 - 07 owns the licence landscape, 08
owns only which phase each unread licence blocks. Existing stub files:
cap/p5/08-the-no-code-plan.md and cap/ru/p5/08-the-no-code-plan.md, with
cap/p5/08_status.md awaiting per-claim tags; all of Part 5 is still at step 1.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Ничего из описанного в этой главе не построено
2. Где будет жить код и что он не затронет
3. Движок хранит себя в пяти репликуемых таблицах
4. Таблица фаз и порядок, который навязывают зависимости
5. Критический путь проходит через чужой репозиторий
6. Шлюз согласования есть, процесса вокруг него нет
7. Формы становятся полезными раньше первого потока
8. План оценён в днях и в токенах модели
9. Девять решений, которые нужно принять до первой строки
10. Два открытых вопроса - это чтение лицензий, а не инженерия
11. Четыре соседних репозитория получат новые версии
12. Сквозной набор тестов - это фаза, а не послесловие
13. Модель пишет черновик формы, валидатор его отклоняет
14. Где довод не работает
15. Что дальше
