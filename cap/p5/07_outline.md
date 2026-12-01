---
published: false
---

# 5.07 No-code forms and flows: choosing a base - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **The ask, and what it rules out before any candidate is read**
   The brief as the owner set it on 2026-11-25 and the four constraints that
   eliminate candidates before the comparison starts: database-driven forms in
   yui's web only (ytctl's TUI keeps its own screens and gets none of it),
   BPMN-style flows with approvals, built on what YT already has (yui, etcds,
   rppd, signon), reusing published formats where they fit, and taking no AGPL
   code; PostgreSQL only, a lite node's SQLite or MySQL out of scope. Source:
   ytcluster_ui/nocode.md lines 3-9 and §5 R7.

2. **What already exists, so a base only has to supply a definition format**
   The engine pieces are built and the forms exist in part, which is why the
   search is for a format rather than a product: etcd's queues (src/queue.rs,
   ~4,200 lines, built and used by rppd), etcd's approval gate
   (src/approve.rs, ~500 lines, feature approvals, built and tested in etcd
   0.25 but not in YT yet), rppd as the step runner, signon's levels, and
   ytctl's three TUI config editors that already build screens from the
   database's own metadata. What is missing is named exactly: a definition
   format, the same forms in yui, and an executor. Source:
   ytcluster_ui/nocode.md §1 and its reuse table.

3. **Twenty-three candidates, in one table**
   The candidate table reproduced as the source gives it - project, licence as
   of 2026-11-25, stars, flows, forms, and what can be reused without taking
   code - across flow engines (Windmill, Kestra, Flowable, Camunda 8/Zeebe,
   Airflow dag-factory, n8n), app builders (Appsmith, ToolJet, Budibase,
   Retool), database tools (NocoDB, Baserow, Directus), form libraries (JSON
   Forms, react-jsonschema-form, SurveyJS, Form.io, form-js), the BPMN 2.0
   standard itself, bpmn-js, and SQLPage; with the source's own rule that
   where a project's docs said nothing the cell says so. Source:
   ytcluster_ui/nocode.md §2.

4. **A licence decides more than a feature list**
   The licence column is what removes most of the field, and the removals are
   stated by name: AGPL-3.0 (Windmill's core, ToolJet), GPL-3.0 (Budibase's
   core), the Sustainable Use License (n8n, and NocoDB which moved off
   AGPL-3.0 in 2026 to internal use only), MSCL 1.0 with a four-year GPL delay
   (Directus), Camunda License 1.0 since 8.6 in October 2024 (production needs
   a licence), bpmn.io's own non-SPDX licence, and Retool closed. What
   survives: Apache-2.0 (Kestra, Flowable, dag-factory, Appsmith,
   react-jsonschema-form), MIT (JSON Forms, SurveyJS's library, Form.io,
   Baserow's core, SQLPage). Source: ytcluster_ui/nocode.md §2 licence column,
   §4 "Not bases", §7 Q1-Q4.

5. **A format with no spec is a dependency on someone's next release**
   The second filter, applied to the formats rather than the code: the app
   builders' files (Appsmith's page and widget JSON in its git sync, ToolJet's
   and Budibase's app JSON, Retool's unpublished .rsx) and the database tools'
   form views (NocoDB's meta API, Baserow's) are internal shapes with no
   published spec, so reading them ties YT to another product's next release;
   and wmill.yaml is not a flow format at all but the Windmill CLI's sync
   settings over a repo layout - only its idea, forms and flows as files in
   git synced both ways, is worth keeping. Source: ytcluster_ui/nocode.md §2
   closing note and §3 "Reuse".

6. **The four measures, and what each one actually found**
   Reuse, popularity, extensibility and complexity applied in turn: only
   published formats are worth taking (OpenFlow, BPMN 2.0 XML, JSON Schema
   plus JSON Forms' UI schema); the star leaders - n8n at 212k, NocoDB 65.6k,
   Appsmith and ToolJet at 41.3k, Directus 38.7k - are none of them takeable,
   while of the usable ones Kestra (30.4k) and Windmill (18.7k) carry the flow
   formats people know and BPMN 2.0 is the one every enterprise BPM tool
   reads; OpenFlow's module kinds and per-step controls map one by one onto
   rppd steps, sub-flows and etcd's gate, and JSON Forms' renderers are a
   registry that custom widgets extend; a BPMN engine is large and YT needs a
   subset only. Source: ytcluster_ui/nocode.md §3.

7. **Flows: OpenFlow as the format, the executor ours**
   The first preferred base: a flow is an OpenFlow document - YAML in git,
   JSON in a row - the executor is YT's own in Rust, steps run on rppd in
   Python and as SQL by the caller's role, and an approval step is an etcd
   approval gate; with the check the source itself leaves open, that the
   suspend step's fields (number of approvals, resume form, groups that may
   approve, self-approval) are to be read against openflow.openapi.yaml, and
   that etcd's gate has need and the groups' levels from signon but no
   self-approval check yet. Source: ytcluster_ui/nocode.md §4.1, §5 R5;
   ytcluster_ui/TODO.txt [flows].

8. **Forms: JSON Schema plus a UI schema, one row per form**
   The second preferred base: one row per form holding the data schema and the
   UI schema, rendered by JSON Forms' Vue renderer (MIT, Controls, Layouts and
   Rules) plus YT's custom renderers, with an OpenFlow input schema and an
   approval's resume form being the same kind of row; and why the Vue renderer
   is what settles it over react-jsonschema-form (Apache-2.0, React only),
   SurveyJS and Form.io, which carry comparable formats but no Vue renderer -
   it takes most of plan C's 2,500-3,500 line renderer off the work. Source:
   ytcluster_ui/nocode.md §4.2, §2 JSON Forms row, §3 "Complexity";
   ytcluster_ui/TODO.txt [apps] item 4.

9. **BPMN 2.0: import and export, not an engine**
   The third preferred base, deliberately narrower than the others: the subset
   that maps onto OpenFlow - user task to an approval or form step, service
   and script task to a script step, exclusive gateway to branch one, parallel
   gateway to branch all, sub-process to a sub-flow, timer to sleep - so a
   file from Camunda or Flowable comes in as a flow and a flow goes out as
   BPMN, with elements outside the subset refused by name and a user task's
   form-js JSON converted to a form row; no engine is built, because Flowable
   and Camunda are Java services and YT needs the subset only. Source:
   ytcluster_ui/nocode.md §4.3, §3 "Complexity".

10. **The imports that stay read-only, and the files in git**
    The two bases that are accepted but deferred: Kestra YAML and Airflow
    dag-factory YAML read into OpenFlow where their tasks are SQL or Python,
    and Directus' schema snapshot fields read into form rows - read-only,
    later; and the wmill.yaml way, a sync file of ytctl's naming which forms
    and flows go to which cluster with ytctl --sync pull|push. Both are marked
    optional in the plan's own phase table (P9, P10), which is how the chapter
    states their status without borrowing chapter 08's content. Source:
    ytcluster_ui/nocode.md §4.4-4.5, §6.2 rows P9 and P10.

11. **SQLPage, measured against the requirements**
    The one candidate given its own evaluation: a Rust web server (actix-web,
    sqlx, handlebars) under MIT, 2.6k stars, release 0.48 of November 2026,
    server-rendered Tabler HTML, 44 components, forms of every HTML input
    type, dropdowns from a query, OIDC single sign-on, five database backends;
    its page format is SQL, shown with the source's own worked orders.sql and
    orders_save.sql pair where a select whose first column is component picks
    the component and the rows that follow fill it; pages can live in a table
    sqlpage_files instead of files; then the requirement-by-requirement table
    - R1 yes, R2/R3/R6 by hand, R4 only through ytproxy, R5 not at all, R7
    yes, no-code no, one UI with yui no. Source: ytcluster_ui/nocode.md §8.

12. **Why SQLPage was refused, and where it stays**
    The owner's decision of 2026-11-25, with its reasons quoted rather than
    paraphrased: a SQLPage page is SQL code, which cannot be checked for
    access, cluster config or a schema change before it runs; it renders apart
    from yui and connects as one database user; R2-R6 would be rewritten by
    hand in every page and R5 not at all. What it keeps: the operator's
    read-mostly screens - yt_alert, yt_job and yt_stat as tables and charts,
    CSV export, the TODO's "HyperDX + sqlpage" idea - with its pages in
    sqlpage_files synced like any table. And what replaces it: YAML forms in
    rows generated from the sg schema without a model, drafted or refined by
    calls to the local model and every answer validated before it is saved,
    which adds 400-800 lines to P1-P2. Source: ytcluster_ui/nocode.md §8
    verdict and decision; yt-cluster/llm/agent.md for the model service the
    decision calls.

13. **Where the argument fails**
    The concessions the sources force: nothing in this chapter is built -
    nocode.md's own first line reads "Analysis and plan, nothing built", so
    every preference here is Design; the licences and star counts are one
    day's reading of outside repositories (2026-11-25) which the book cannot
    re-verify and which the source itself flags as stale in one row (ToolJet,
    "as fetched - recheck"); OpenFlow's own licence is unconfirmed (Q1) and
    openflow.openapi.yaml is in none of the sibling repositories, so the
    module kinds and the suspend step rest on this one summary; the bpmn.io
    licence text was not fetched (Q2) and the BPMN editor choice is still open
    (D9); no candidate was installed or run, so "complexity" is a line
    estimate and "extensibility" a reading of docs; and popularity, one of the
    four measures, decided nothing - every leader failed the other three.
    Source: ytcluster_ui/nocode.md lines 3, 11-13, §2 ToolJet row, §6.4 D9,
    §7.

14. **What follows**
    Chapter 08 is the plan these bases imply - the five tables, the phases P0
    through P10 with their line, day and token estimates, the four milestones,
    and the nine decisions still open before P1 - and it is labelled Design
    throughout. Source: ytcluster_ui/nocode.md §6; cap/PLAN.md §4 Part 5 row
    08.

## What no source provides

- No candidate was installed, run or benchmarked. Extensibility and complexity
  are a reading of docs plus line-count estimates, so the chapter cannot show
  a single rendered form, a single executed flow, or a measured cost for any
  option.
- openflow.openapi.yaml is present in none of the sibling repositories.
  OpenFlow's module kinds, per-step controls and the suspend step's fields
  rest entirely on nocode.md's summary; the chapter cannot quote or check the
  spec, and nocode.md itself lists that check as outstanding.
- form-js's docs/FORM_SCHEMA.md and the bpmn.io licence text are not present
  locally. The form JSON's shape is one line of summary, and Q2 - whether
  bpmn-js or form-js may ship inside yui - cannot be answered, which leaves D9
  open.
- The outside facts (licences, star counts, Camunda's 8.6 licence change,
  NocoDB's 2026 move to the Sustainable Use License) were gathered on
  2026-11-25 from project repositories that are not in this estate. No source
  in the estate corroborates them, and one row carries the source's own
  "recheck".
- No comparison of cost against the alternative already on the books:
  vue-plan.md (52 K) holds phases 2-8 of hand-written screens that plan C's
  forms would displace, and nothing in nocode.md prices the two against each
  other.
- No example material exists for this chapter. The only runnable thing in the
  sources is SQLPage's orders.sql pair, which is the rejected option; the
  preferred bases have no example directory, no fixture and no test (the
  nocode/ suite is phase T, not built).

## In the contract, in no source read

- "The preferred base", singular. The sources name five preferred bases,
  ranked: OpenFlow for flows, JSON Schema plus JSON Forms' UI schema for
  forms, BPMN 2.0 as import and export only, read-only imports later, and
  files in git the wmill.yaml way. Nothing in nocode.md picks one base
  covering both forms and flows, and the chapter should not invent one; the
  plan row's wording is the thing to correct.
- The four measures as a per-candidate score. §3 applies the four measures as
  four narrative findings over the usable subset, not as four marks against
  each of the 23 candidates. A scored matrix would have to be constructed by
  the book, and the sources do not support the per-row judgements it would
  need.
- A reason, beyond licence and the absence of a spec, for rejecting the app
  builders and database tools. Appsmith is Apache-2.0 and was rejected on "no
  published spec" alone; whether its JSON would in fact have served is
  untested, and the sources offer no functional comparison to stand in for
  one.

## On the sources

Primary source is ytcluster_ui/nocode.md (34,486 chars), which is NOT in the
site repo and has no abridged copy there - the PLAN.md source-location table
does not cover it, so the path is worth adding. The chapter's assigned
sections measure: §2 The candidates 3,538 chars, §3 By the four measures
1,600, §4 Preferred bases 1,894, §8 SQLPage evaluated 4,689 - 11,721 chars in
all, almost all of it table. Two neighbouring sections are needed to make
those four coherent and are cited in the skeleton: §1 \"What YT has\" (4,551
chars, for what a base must supply and what it need not) and §7 \"Open:
license questions for the owner\" (771 chars, Q1-Q4, which are the unresolved
half of the licence argument). §5 and §6 belong to chapters 06 and 08 and are
drawn on only for status labels (P9/P10 optional, phase T not built).
Secondary, read and usable: ytcluster_ui/TODO.txt (6,843 chars) - [nocode],
[apps] plan C with its per-item line estimates, and [flows], which is where
\"no code taken from Windmill\" was decided and where the Vue renderer's
2,500-3,500 lines are costed. yt-cluster/llm/agent.md (35,068 chars) confirms
the local model the §8 decision calls is a real, running text-to-SQL service
(XiYanSQL-QwenCoder-7B GGUF on llama-server behind Caddy with mutual TLS), so
the drafting step is design over a shipped service rather than design over
nothing - worth one sentence, no more, since the LLM belongs to Part 4.  Named
sources not found: openflow.openapi.yaml, docs/FORM_SCHEMA.md (form-js), and
any bpmn.io licence text exist nowhere under . Every external fact in §2 is
dated 2026-11-25 and single-sourced to the projects' own pages; these are
R2-tag rows for 07_status.md and VERIFY.md, not claims the book can stand
behind on its own.  Status to state in the chapter, per rule 2: nocode.md's
own opening is \"Analysis and plan, nothing built\" - the whole chapter is
Design except the YT-side facts it leans on (etcd queues built; etcd approvals
built and tested in 0.25 but not adopted in YT; ytctl's three config editors
built; yui phase 1 at 6 views and ~1,400 lines).  Size: 26,000 chars is the
honest projection - above Part 1's 22 K median, because §2's 23-row table and
§8's worked SQL plus requirement matrix are the densest source in Part 5, and
each candidate row unpacks to a sentence or two of real content. Part 5's
other chapters will not sustain this; this one can.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Задача и то, что она отсекает до первого кандидата
2. Что уже есть: основе остаётся только формат определения
3. Двадцать три кандидата в одной таблице
4. Лицензия решает больше, чем список возможностей
5. Формат без спецификации - это зависимость от чужого релиза
6. Четыре мерки и что показала каждая
7. Процессы: OpenFlow как формат, исполнитель - свой
8. Формы: JSON Schema и UI-схема, по строке на форму
9. BPMN 2.0: импорт и экспорт, а не движок
10. Импорт только на чтение и файлы в git
11. SQLPage, сверенный с требованиями
12. Почему SQLPage отвергли и где он остаётся
13. Где довод не работает
14. Что дальше
