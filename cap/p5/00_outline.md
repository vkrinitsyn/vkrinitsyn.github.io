---
published: false
---

# Part 5 - what it comes to

*Not book content.* What the part comes to, measured against the section 3
floor of 500 K characters of prose, with each chapter outlined independently
from its own sources before the totals were added up. The per-chapter
reasoning is in `CC_outline.md` beside each chapter.

The chapters project **348 K characters across 14 chapters**, averaging 25 K.
Against the 500 K floor the audit's verdict is **short**, and the arithmetic
is below: a projection is not a realisation, and Part 1 realised about 0.71 of
what it planned.

The honest sum is 348,500 characters
(22.5+30+27+26+22+26+26+20+27+26+24+21+25+26 K), which is 69.7 % of the 500 K
floor - a shortfall of 151,500. The arithmetic only gets worse on contact with
reality: 500 K across 14 chapters is 35.7 K each, i.e. every chapter at or
above the top of PLAN §3's 30-35 K band, while Part 1 realised 22.4 K per
chapter (693,778 characters over 31 files) with sources PLAN §4 calls
"abundant" and Part 5's are "thinnest, ~95 KB". At Part 1's realised rate 14
chapters is ~310 K, and reaching 500 K at that rate would take 23 chapters;
applying Part 1's planned-to-realised ratio (~0.70) to these self-assessed
projections lands Part 5 at 245-290 K, not 348 K. Three chapters report
"abundant" sources (02, 03, 09, 14 - four, counting 14) and eleven
"sufficient", and almost every outline reports no measurement, no screenshot
and no end-to-end test, so the volume cannot be recovered from the
repositories.

## Chapters their sources cannot fill

- 5.08 The no-code plan - projected 20 K, the smallest, and its own first
  section is "Nothing in this chapter is built". One source (nocode.md §6),
  estimates the outline itself says must not be presented as cost, no OpenFlow
  spec in the tree, no BPMN sample, no stored-form example, nothing to
  photograph, and no estimate-versus-actual calibration anywhere. It is the
  second half of 5.07.
- 5.12 LABAC in the interface - projected 21 K with no interface to describe:
  5.09 establishes that yui builds signon with the oauth feature only, so
  labac's tables and predicates are not in this binary; vue-plan.md contains
  no LABAC item; its other named source, Part 3, is a set of ~1 KB stubs. It
  can publish a contract a screen would have to honour, which is one section,
  not a chapter.
- 5.05 Configuration as rows, edited safely - projected 22 K, and its titular
  yui sub-cell editor does not exist (vue-plan phase 7 not started, nocode P2
  design). What is left is ytctl's json_value popup, which overlaps 5.02's
  TUI, plus scope and defaults material that 5.06 also carries. No DDL in the
  tree, no screenshot, no measurement, no per-node compare.
- 5.01 Why a cluster needs a face, and why SQL stays the API - projected 22.5
  K, framing only: no measurement, no operator ever observed, no product
  picture, no written policy for what the face may not do, and its thesis
  clause "never a second control plane" is contradicted in four shipped
  places. Its remaining original content is the Ext JS to Vue story, which
  5.14 owns.
- 5.11 BPMN for approvals and processes - projected 24 K on a subject with
  nothing built: one approval gate per message, no executor, no editor, no
  BPMN element list, no sample XML in any repo, no DDL for the four tables, D9
  unresolvable because the licence text was never fetched, and its two named
  plan sources (etcd/approval.md, Part 3 ch 16) carry no BPMN material at all.
  The title's "and processes" is caption copy from a demo.
- 5.13 Audit in the interface - projected 25 K whose finding is that no screen
  reads the record: one shipped table, seven actions on one subject, the one
  record the interface reads back is sge_history in ytctl, Part 3 ch 18 is a
  964-byte stub, no retention, no privilege model, no ordering, no tamper
  evidence, no test, no figure, no example.

## Sections two chapters both claim

- The console's own encrypted configuration row (AES-ECB InstanceConfig, two
  writers, the save that lost four fields, finding F1) is a section in five
  chapters: 5.01 ("The console's own state is an encrypted blob"), 5.02 ("The
  control TUI keeps its own encrypted configuration, and shares the row with
  the web UI"), 5.03 ("The key and the instance id are kept"), 5.05 ("The
  operator's own config is one cell too, and the save that used to lose four
  fields") and 5.06 ("The console's own configuration, and the two tables both
  called config"). One owner - 5.02, where the TUI writes it - and a one-line
  pointer in the other four.
- Scope (which database / which row an edit lands in) is written twice at full
  length: 5.05 "A setting's scope decides which database the edit lands in" +
  "One scope rule, three places that enforce it", and 5.06 "Every setting has
  exactly one scope, and the scope decides which row carries it". Give it to
  5.06 (requirements) and have 5.05 cite it.
- Defaults and the absence of type/range/choices: 5.05 "The database states a
  cell's default and its help, and nothing about its type" against 5.06 "No
  table holds a default: yt_info('D') and ('H') publish them" + "What the
  interface still cannot tell an operator about a setting". Same yt_info('H')
  / yt_help_with_defaults material, same nocode.md §1 finding. One owner; the
  table itself belongs in Appendix B.
- The web stub that returns 200 and does nothing: 5.01 "Four routes that print
  and return 200, and a dialog that reports success" and 5.14 "The dialog that
  returns 200 and does nothing" (finding F3). 5.14 owns the findings register;
  5.01 should cite it.
- The twelve findings and the open decisions D1-D3, D9: carried by 5.01 (F1,
  F2, F3, F5), 5.03 (stale dist, phases), 5.05, 5.07/5.08/5.11 (D9 and the
  bpmn.io licence) and 5.14 ("Twelve findings, on the owner's own severity
  scale", "Three gates and six decisions"). Register in 5.14, dated;
  everywhere else a cross-reference.
- The Ext JS to Vue replacement: 5.01 "The UI was replaced wholesale, and the
  cluster did not notice" and 5.14 "Ext JS is gone, and so are 5,801 lines of
  it" + "Twenty-three screens the old interface had and the new one does not".
  5.14 owns it; 5.01 keeps only the argument that the face is disposable.
- "The web side is not built (vue-plan phases 2-8)" is a section in six
  chapters: 5.03 "What the built-in UI does not contain", 5.04 "The web
  dashboard: the API is mounted, the screens are not drawn", 5.05 "The same
  editor in the browser is not built", 5.08, 5.12 and 5.14 "Phases 2 to 8 were
  overtaken before they started". Stated once in 5.14 (or 5.03), then one
  sentence each.
- BPMN as an exchange format, the six-pair subset mapping, and why there is no
  engine (size and licences) appear in 5.07 ("BPMN 2.0: import and export, not
  an engine", "A licence decides more than a feature list"), 5.08 ("Two of the
  open questions are licence readings") and 5.11 ("BPMN as an exchange format,
  and the subset that maps onto a flow", "Why there is no BPMN engine here:
  size, and licences"). All three rest on nocode.md §4.3, §6.4 D9 and §7 Q2 -
  one source sentence feeding three chapters.
- The no-code storage tables and phase order: 5.08 "The engine keeps itself in
  five replicated tables" + "The phase table, and the order the dependencies
  force" against 5.11 "The sign-off is a row" + "Editor, run view, inbox"
  (yt_nc_flow/run/step/signoff). Same §6.1 table list, neither with DDL.
- The six approval levels / the level scale: 5.11 "Six levels, and why the
  interface may not invent a seventh" and 5.12 "A level is a number compared
  with the row's number" + "The action scale and the approval scale are the
  same six numbers". One chapter must own the scale.
- The cookie-not-a-bound-token point: 5.09 "A cookie, not a bound token: the
  origin guard stands in for DPoP" and 5.10 "The console's session is a
  cookie, not a header". 5.10 owns it.
- The approval record's fate: 5.11 "The sign-off is a row; the state key is
  not the record" and 5.13 "The approval record is deleted when the approval
  succeeds". Same etcd/approval.md statement; give the records story to 5.13.
- Six locales and the key-presence-only audit: 5.02 "Six locales, and an audit
  that proves only that the keys exist" and 5.03 "six languages are a test,
  not a review". One of the two.
- signon's account rows and group scopes: 5.09 ("Five groups, and the scope
  three of them must state", "The accounts become rows in yui's own database",
  the 13-vs-12 table count) and 5.12 ("Two access systems, and neither one is
  the other", "provider groups become levels in three tables" - also in 5.11).
  The signon/labac boundary is drawn three times.
- What CI gates (only .github/workflows/audit.yml, no build of web/dist):
  5.03's gap list and 5.14 "What is tested, and what CI actually gates". 5.14
  owns it.
- yui's systemd unit: 5.02 (ytctl modes, --ui) and 5.03 "ytctl --ui installs
  it as yui.service, and yui writes the same unit itself"; 5.09 then reports
  the same unit's missing EnvironmentFile. One owner, 5.03.

## In the author's outline, carried by nobody

- The part page's own annotation promises "a typed editor over a single cell
  of configuration" and the plan's ch 05 thesis says "a typed view over one
  cell of yt_config". 5.05 reports that no type information exists anywhere
  (nocode.md R1 says so outright) and that the only built editor is ytctl's
  ratatui json_value popup. Nothing in the 14 chapters can deliver the
  annotation's central promise; the annotation and the plan row have to be
  rewritten, not the chapter stretched.
- The annotation's "a console installer that shows every command it runs"
  (pillar 25) is reported unsupported as an unconditional property by 5.02 -
  it is -v, -n and --nosudo, not the default. No chapter covers what an
  operator actually sees on a plain --batch run.
- The annotation's "a dashboard built for the five seconds an operator has"
  has no source: 5.04 reports the five seconds is the book's own editorial
  claim and that no design target, operator study or above-the-fold list
  exists anywhere. No chapter supplies dashboard practice to stand in for the
  missing rationale.
- PLAN §4 budgets ~35 examples and ~18 figures for Part 5 ("the most visual"),
  and PLAN §8 makes screenshots of the shipped UI the reason this part is
  written last. Every one of the 14 outlines reports no screenshot, mock-up or
  wireframe in any repository (02 notes test-snaps/ is gitignored; 13 notes
  ex/ has nothing adaptable). No chapter owns producing the example estate or
  the figures, so steps 3 and 4 for this part are unassigned.
- Appendix B (configuration reference) is where 5.04 and 5.06 both send the
  thresholds and defaults they cannot print - the *_pct 80/92 and *_cnt 5/20
  warn/crit values, the C-module atomics, the per-setting defaults. Nothing in
  Part 5 builds that table, and no chapter is tasked with it.
- Appendix D (the numbers) gets nothing: 14 of 14 chapters report no
  measurement of any kind. No chapter is tasked with producing even one - no
  install wall-clock, no dashboard refresh cost, no DPoP signing cost, no
  embed size delta, no page load.
- Multi-cluster operation from one console is unowned. yui's shipped views
  include clusters, alerts.md decision 7 keeps linked clusters strictly
  separate, and 5.04 only records the absence of a roll-up. No chapter covers
  what operating N linked clusters from one face looks like, although the
  recent cluster-link commits suggest it is live work.
- The Windows story is flagged as a gap by 5.02, 5.03 and 5.09 (the README
  claims yui runs on Windows and manages Linux nodes; create_systemd_service
  and write_with_mode are Unix-only) and owned by none of them. Either one
  chapter resolves it with the author or it is a stated non-feature.
- No chapter covers the end-user-facing surface at all - ytproxy, the rls mode
  and yt_session_enter appear only inside 5.10's token discussion and 5.12's
  enforcement contract. The no-code forms of 5.07/5.08 are explicitly for
  application tables, so the part describes an operator console and silently
  drops the data-facing face the no-code plan implies.
- Nothing covers operating yui itself: its logs, its own health, backup and
  restore of the console's configuration row, or what an operator does when
  yui will not start. 5.03 records the absence of an upgrade and rollback
  story for the embedded UI and no chapter picks it up.
- Retention and read privilege for the record (5.13's gaps: nobody prunes
  yt_audit, TRUNCATE is refused, no role is named, ordering across nodes is
  undefined) are the first questions a compliance reader asks, and the part
  has no chapter that answers or even frames them beyond listing them as
  absent.
- The author's nine verbatim bullets are each mapped (dashboard -> 04; sub
  cell editor -> 05; Nocode -> 07, 08; basic configuration -> 06; signon ->
  09; JWT vs DPOP -> 10; BPMn -> 11; labac -> 12; audit -> 13), but "Nocode
  (in progress)" is covered only as candidate selection plus an unbuilt plan -
  no chapter reports what, if anything, is in progress, and 5.14 reports "in
  progress" is unassignable from any source.

## What to do about it

Do not pad. The floor is unreachable here and the honest moves are structural.

1. Merge to ten chapters, so each one has enough source to hold 28-33 K
instead of fourteen holding 20-25 K. Concretely: 5.08 into 5.07 (one chapter,
"No-code: choosing a base and the plan"); 5.11 into that same chapter or into
5.13 (the BPMN subset, D9 and the four tables are the same nocode.md sections
the base chapter already reads); 5.05 into 5.06 (one configuration chapter:
the editable unit, scope, defaults, refusals, requirements, with the terminal
editor as the built case and the web as plan); 5.12 into 5.09 (one access
chapter: how a person gets in, what the console may know, and the contract a
filtered screen would have to honour); 5.01's surviving material split between
5.03 (the face is disposable) and 5.14 (Ext JS, the findings), keeping only a
short part-opening argument. That yields 01 face/argument, 02 ytctl, 03
built-in web UI, 04 dashboard, 05 configuration, 06 no-code and BPMN, 07
sign-in and LABAC, 08 tokens, 09 audit, 10 status and roadmap.

2. Split the two chapters that genuinely have abundant sources and are being
compressed: 5.02 (installer modes, thirteen checks, --copy, locales, exit
codes) is two chapters - the installer and the operator TUI - once the
dashboard material the plan sends to 04 and the config material it sends to 05
are left in place. 5.04 is two: the node self-report model (eleven metrics,
two ladders, lag as missed subterms, rank) and the reading of it (ordering,
colour, alerts, the sampler). That is twelve chapters of real weight rather
than fourteen of thin.

3. Bring in the standards and practice background PLAN §3 already licenses for
Parts 3-5, and tag it as background rather than system: RFC 7519 and RFC 9449
field by field against what yui actually signs, RFC 8705 as the alternative a
cluster with its own CA is placed to use, OAuth 2.0 and PKCE for the signon
chapter, JSON Schema plus JSON Forms' UI schema and the OpenFlow document
shape for the no-code chapters, BPMN 2.0's element set (and why DMN and CMMN
are out) for the subset chapter, NIST SP 800-92 and append-only ledger
practice for the audit chapter, and operator-console practice - Google SRE's
monitoring chapters, dashboard density, time-to-threshold - for the dashboard.
This is the honest substitute for sources that do not exist, and it is where
80-120 K of defensible prose is.

4. Convert the gaps into content by doing the work the outlines say nobody has
done. Run yui against a real PostgreSQL and capture the four routes and six
views; run ytctl --batch and the wizard and capture the thirteen checks
(test-snaps/ is gitignored, so capture fresh); time an install on a stated
host; measure the embed (binary with and without web/dist, first paint, /v
latency); price one DPoP proof (browser RSA-2048 sign, server verify, bytes
per request); run the ignored live_yui_starts_on_a_config_the_tui_saved test.
That single pass fills the ~18-figure budget, gives Appendix D its first Part
5 rows, and turns "no measurement" paragraphs into measured ones across
chapters 02, 03, 04 and 08.

5. Then accept a shorter part and say so. Twelve chapters at 30-33 K with the
standards background and the measured material is 380-430 K - about 80 % of
the floor. State that in PLAN §3 as a declared exception for Part 5 (thinnest
sources, most of the subject unbuilt), rather than meeting 500 K by describing
screens that do not exist. Two other things must change in the plan
regardless: the part annotation's "typed editor" and "shows every command it
runs" are both contradicted by the sources and need rewording, and the source
rows for chapters 02, 03, 10, 11, 12, 13 and 14 name documents that do not
carry their subject - they should be widened to the files the outlines
actually read.

## Chapter by chapter

| ch | chapter | K | sections | sources |
|---|---|---:|---:|---|
| 01 | Why a cluster needs a face, and why SQL stays the API | 22 | 14 | sufficient |
| 02 | `ytctl`: the console installer and operator | 30 | 15 | abundant |
| 03 | The web UI, built in | 27 | 15 | abundant |
| 04 | The dashboard | 26 | 15 | sufficient |
| 05 | Configuration as rows, edited safely | 22 | 15 | sufficient |
| 06 | Basic configuration requirements | 26 | 15 | sufficient |
| 07 | No-code forms and flows: choosing a base | 26 | 14 | sufficient |
| 08 | The no-code plan | 20 | 15 | sufficient |
| 09 | Sign-in through `signon` | 27 | 15 | abundant |
| 10 | JWT against DPoP | 26 | 14 | sufficient |
| 11 | BPMN for approvals and processes | 24 | 14 | sufficient |
| 12 | LABAC in the interface | 21 | 14 | sufficient |
| 13 | Audit in the interface | 25 | 15 | sufficient |
| 14 | Status and roadmap | 26 | 14 | abundant |
