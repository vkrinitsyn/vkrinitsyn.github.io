---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "08"
order: 508
title: "The no-code plan"
permalink: /cap/5/08-the-no-code-plan/
---

# 08. The no-code plan

> Chapter 07 chose the formats. This chapter is the plan that builds on them,
> and the honest state of each part of it: a sequence of phases with their
> dependencies, four milestones, a set of decisions, and - unlike when the
> plan was written - a first body of code in the tree that is not yet in the
> binary. The reader should finish able to say which phase each piece of
> `yui`'s no-code tree belongs to, what stands between that tree and a form a
> person can open, which phases wait on other repositories, and which
> decisions the code has already taken on the plan's behalf.

## The state, before the plan

In 0.4.1 everything this chapter describes is **design** or **in the tree**;
nothing is shipped. The tree holds the server side of the forms in `src/nocode` -
5,096 lines of Rust and a 378-line table file - and their pages in
`web/src/nocode`, 2,334 lines. The server module is not declared in
`src/main.rs`, so it is not compiled; its mount, one line in
`src/ytc/mod.rs`, is not there; its pages are not added to the router. The
first suite written against it, S7a, ran in the lab run and passed 2 of 13:
the two that expect a 404. **In the tree**, and **tested (failing)** in that
sense.

0.4.2, published the next day, shipped milestone 1: the module declared,
mounted and routed, the `signon` caller wired, and on top of the plan a cell
drawn by another form and forms over etcd keys. S7a passes 18 of 18, and the
suites S7e, S7f, S17s, S17q and S17p pass (chapter 14). **Shipped**; the
phase table below keeps the 0.4.1 column and says what 0.4.2 changed.

*Example: `ex/p5/08-the-first-no-code-suite/`.*

## Where the code goes, and what it does not touch

The plan places each piece:

| piece | where |
|---|---|
| form and flow documents, their validation, metadata sources, the schema reader for references and history, a table's cluster settings, the BPMN conversion | `yui` itself |
| the tables | `schema_guard` YAML in the cluster's database, replicated like any table |
| the flow executor | `rppd`, as a feature `flows` |
| approvals | the etcd server's approval gate, one per approval step |
| a `history` key for `schema_guard`, if chosen | `schema_guard` |

A table's cluster settings are read over SQL from the extension's
`yt_info('a:<db>.<schema>.<table>')`, so `yui` links no crate of the cluster.
Untouched by the plan: `ytctl`, because the forms are web only; `signon`,
whose access API is used as it is; the proxy that rewrites queries per
person; and the lite node. **Design**.

## The tables the forms keep themselves in

`src/nocode/yt_nc.yaml` declares six tables in the cluster's database:

| table | holds |
|---|---|
| `yt_nc_form` | a form document per path and version, draft or published |
| `yt_nc_flow`, `yt_nc_flow_history` | a flow document per path and version, and its history |
| `yt_nc_run` | a flow's instance: its input, who started it, when |
| `yt_nc_step` | each step's attempt: its state, result, error, times |
| `yt_nc_signoff` | each approval or veto: the account, the action, the reason, the time, a hash of what was signed |

They are ordinary tables of the cluster, so they replicate and are subject to
`schema_guard`'s discipline like any other: the no-code layer is not a
second store beside the cluster. A published version is never changed; an
edit saves a new draft version, and publishing makes it the version forms
open. Two saves of one path meet at a unique index on path and version, and
the loser retries once with the next version. **In the tree**:
`yt_nc.yaml`, `store.rs`.

The plan says every one of these tables gets a history table by its own rule
for history. The declaration file has one, for flows. The form table, where
the documents people edit live, has none. **Derived** from `yt_nc.yaml`;
chapter 13 takes up what that means for the record.

*Example: `ex/p5/08-the-form-table/`.*

## The phases, as a dependency graph

The plan's phases, with what each delivers and what the tree holds of it:

| phase | delivers | depends on | in the tree |
|---|---|---|---|
| P0 | the decisions; the licence readings | - | partly: the code takes six decisions (below) |
| P1 | the tables, form and flow types, validation, metadata sources, generated forms, the schema reader, the table-settings reader | P0 | the form half: `model`, `store`, `meta`, `sg`, `generate`, `tblcfg`, `validate`; the OpenFlow types are not written - `flow.rs` is a sample |
| P2 | forms in `yui`: the query runner, the renderers, access on actions, rows and fields, the settings beside the form, the form editor, the cell views | P1 | `access`, `runner`, `cells`, `draft`, `api`, and every page in `web/src/nocode`; the access path for `signon` callers not wired; the pages' texts not in the six languages. In 0.4.2 shipped, the `signon` caller wired |
| P4 | the etcd server's authentication adopted in YT, so approvals can be built in | - | outside `yui`; in 0.4.2 approvals run without it, on an etcd server of their own (chapter 11) |
| P5 | the flow executor in `rppd` | P1, P2's runner | outside `yui`; not started |
| P6 | approval steps: a gate per step, groups as access entries, self-approval refused, deadlines, a signed resume link, the sign-off with its hash | P4, P5 | nothing; in 0.4.2 a queue's gate, its groups' levels as access entries, voted on through forms over etcd keys - no step around it |
| P7 | flows in `yui`: editor, run view, my-tasks inbox | P5, P6 | nothing |
| P8 | BPMN processes in and out | P6, P7 | nothing |
| S1 | `schema_guard`'s `history` key | a decision | nothing |
| T | an end-to-end suite of the no-code features | each phase | the plan's per-feature suites S7a-S7e are named in `yui`'s suite plan; S7a is written. In 0.4.2 S7a and S7e pass, with S7f, S17s, S17q and S17p; S7b-S7d are not written |
| P9, P10 | optional: files in git; read-only imports of other flow formats | P1, P5 | nothing |

Read as a graph rather than a schedule, the order is forced. P1 is the root,
P2 hangs off it, and those two are milestone 1 - forms - which needs nothing
from any other repository. P5, P6 and everything after them do. P4 depends on
nothing in this plan and is not this plan's work: it is a change to how the
cluster runs its etcd server, and until it lands the approval phases cannot
start. **Design** for the graph; the "in the tree" column is **derived** from
the files.

<figure>
<img src="/cap/img/p5-08-phase-graph.svg" alt="the no-code phases as a dependency graph inside four milestone outlines, each phase box marked in the tree, outside yui or nothing, with a warn box listing what stands between the tree and milestone 1">
<figcaption><b>Figure 5.08.1.</b>
The plan's phases as a graph, grouped into its four milestones, each box
with what the tree holds of it; below, the steps between the tree and a form
a person can open.
</figcaption>
</figure>

## Four milestones

1. **Forms in `yui`** (P0-P2): the configuration editor and a table's rows
   through forms generated from metadata or stored as documents, with
   dropdowns, history, access by level and the table's cluster settings.
   Usable alone, before any flow.
2. **Flows without approvals** (P5): scheduled and triggered runs of SQL and
   Python steps.
3. **Approvals** (P4, P6): N of M, veto, override, self-approval refused,
   deadlines.
4. **The flow pages and BPMN** (P7, P8).

Milestone 1 is the one the tree is working on. What stands between the tree
and a form a person can open is listed in `yui`'s own task list as small
steps done by hand: declare the module, add its mount line, add the routes to
the router, wire the `signon` caller, translate the pages' texts. Then the
suites S7a to S7e, of which one exists. **Design** for the milestones; the
remaining steps **in the tree** as `tasks.md` and `tests/SUITES.md` list
them.

0.4.2 shipped milestone 1, and ahead of milestone 3 the approval itself: a
queue's gate voted on through no-code forms over etcd keys, with no flow
around it (chapter 11). **Shipped**.

## The decisions, and the ones the code took

The plan names nine decisions to make before P1. The code in the tree did not
wait for all of them; `arch.md` records which it took, each "open until
confirmed" and each in one place in the code:

| decision | the question | the code's choice |
|---|---|---|
| D1 | OpenFlow as the flow format, or YT's own with a converter | OpenFlow |
| D2 | a form's rows read by `yui` with `signon`'s predicate applied by `yui`, or through the proxy with the person's token | `yui` reads and applies the predicate; in 0.4.2 the proxy is an option beside it (`[labac]`) |
| D3 | the executor in `rppd` or in `ytserv` | not taken |
| D4 | a small expression language of YT's own, or an embedded JavaScript engine | not taken |
| D5 | applications of pages and widgets on the same form rows, or apart | later, on the same rows |
| D6 | history by a `schema_guard` key with a naming convention as fallback, or the convention alone | the key, else the convention |
| D7 | a dropdown's label named in the form, or a new key on the foreign key | named in the form, else the first unique text column |
| D8 | a field's level set in the form and checked by `yui`, or a column rule in `signon` | in the form, checked by `yui`; 0.5.0, not released, also reads `signon` 1.3.0's column level, the stricter deciding |
| D9 | the BPMN editor: a third-party modeler, or `yui`'s own step editor that reads and writes BPMN | not taken |

**Design**, with the code's choices **in the tree**. D2 is the one with the
widest consequence: it makes `yui` itself the place a person's rows are
filtered, so the access rules of chapter 12 run in `yui`'s code, and the
planned group-3 suite holds `yui`'s rows to the proxy's row by row for every
person and table. 0.4.2 made the proxy an option beside it, so the person's
token route is built too (chapter 12).

## What the plan estimated, and what the tree measured

The plan gives each phase a range of lines of code. P1 and P2 together are
estimated at 6,500 to 10,000 lines before tests. The tree's no-code code is
7,808 lines in 0.4.1 - Rust, the table file and the pages - with the OpenFlow types,
the `signon` caller and the translations still to write. That is within the
range, for a body of code that is not yet compiled. It is one data point, of
size and not of effort or correctness, and the plan's own day and cost columns
have no counterpart in any source. **Derived** from `wc -l` and `nocode.md`
§6.2.

## Where the argument fails

**Milestone 1 runs, the rest does not.** In 0.4.1 the code was complete
enough to be counted and not to be compiled; 0.4.2 compiled and shipped it,
so the forms' properties are the product's, each tested by one run of its
suite. Flows, approval steps and BPMN are still source text and plans.

**The critical path is elsewhere.** Milestones 2 to 4 wait on an executor in
`rppd` and, for approval steps in the cluster's own etcd, on the etcd
server's authentication there, neither of which this repository can
deliver; the approval itself did not wait (chapter 11).

**Decisions were taken by default.** Six of nine are in the code as "open
until confirmed"; a different answer to D2 in particular would move the row
filter out of `yui`.

**The record of edits to forms is thin.** The form table has no history
table, though the plan says each table gets one.

**The end-to-end suite is half a list.** Two of the five planned no-code
suites in `yui` are written (S7a, S7e), with S7f and the access and approval
suites S17s, S17q and S17p beside them; S7b to S7d are not, and neither is
the suite the plan puts in the public test repository.

## What follows

Chapter 09 is sign-in through `signon`, which the no-code access rules
depend on. Chapter 11 is the approval half of the plan, and chapter 12 the
access the forms apply. Chapter 14 keeps the register this chapter's phase
table feeds.

## Examples

One is **verified**, in the narrow sense its README gives: suite S7a's
failing run, which shows the routes absent. One is **illustrative**: the
form table's declaration, read from the source with no output.
`ex/README.md` defines the classes.

- `ex/p5/08-the-first-no-code-suite/` - what S7a asks of the forms' API,
  and its log: eleven failures that are each a 404 where the test wanted the
  design's answer, and two passes that expect a 404 anyway. It marks that
  nothing in the run reaches the forms' code.
- `ex/p5/08-the-form-table/` - the `yt_nc_form` declaration's columns, why
  its unique key is made by the code, and which of the six tables has a
  history table beside it. It marks that nothing deploys the tables in
  0.4.1.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `nocode.md` §6.1 (where the code goes), §6.2 (the phases and their
  estimates), §6.3 (milestones), §6.4 (decisions D1-D9), §6.5 (other
  projects).
- `arch.md` §3 (modules and their state), §4.1 (the tables), §4.6 (access),
  §5 (the web), §6 (flows), §8 (decisions the stubs take).
- `tasks.md` - the task list and the "Waiting" table.
- `src/nocode/*.rs`, `src/nocode/yt_nc.yaml`, `web/src/nocode/*`;
  `src/main.rs`, `src/ytc/mod.rs`, `web/src/router.ts` (the missing lines).
- `tests/SUITES.md` - S7a to S7e, group 3, "Not built in yui yet"; the lab
  run's `s7a.log` (2 passed, 11 failed).

External: none.

<!-- nav -->
*[&larr; 5.07 No-code forms and flows: choosing a base](07-no-code-forms-and-flows-choosing-a-base.md) &middot; [up: Part 5](00-part.md) &middot; [5.09 Sign-in through `signon` &rarr;](09-sign-in-through-signon.md)*
<!-- /nav -->
