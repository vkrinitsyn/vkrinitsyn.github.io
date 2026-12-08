---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "07"
order: 507
title: "No-code forms and flows: choosing a base"
permalink: /cap/5/07-no-code-forms-and-flows-choosing-a-base/
---

# 07. No-code forms and flows: choosing a base

> A cluster that stores an application's data invites the next request: let
> people edit those rows through a form someone configured rather than a
> screen someone built, and let an approval move through steps rather than be
> a button. `yui` is where that would live. This chapter is about the choice
> under it - what kind of definition a form and a flow should be, and whose
> format to take - and about what that choice already looks like in `yui`'s
> tree: forms as JSON Schema with a UI schema, drawn by JSON Forms in Vue;
> flows as OpenFlow documents; BPMN read and written, not executed. In 0.4.1
> none of it was in the binary; 0.4.2 ships the forms, and the flows and BPMN
> are still design. The reader should finish able to say what a `yui`
> form document is, why it is that and not a page of SQL or another product's
> export, and what the choice commits the project to.

## The ask, scoped by what `yui` is

The no-code work has a narrow brief, and each limit is one `yui` already had:

- **`yui`'s web only.** `ytctl`'s terminal keeps its own screens and gets
  none of the no-code forms.
- **PostgreSQL only.** A form edits a table, calls a function, or sets a
  configuration module in the cluster's PostgreSQL databases.
- **On what YT has.** `yui`'s session and JSON API, `signon` for who may do
  what, `rppd` to run code steps, the etcd server's queues and approval gate.
- **Published formats where they fit, and no code under a licence that would
  bind `yui`'s own.**

**Design**, as the project's no-code plan states it; the code that follows it
is described below with its state.

Two things were already true, and they shape the choice. First, the forms
exist in part: a table's columns, a function's arguments and a configuration
module's settings are all in the database's own catalog, so a form can be
generated with no definition at all, and a stored definition only has to say
what the catalog does not. Second, the engine pieces exist outside `yui`. What
was missing was a **definition format** for forms and flows, the forms in
`yui`'s pages, and an **executor** that walks a flow. So the search was for a
format, not a product.

## How a base was chosen

The project's plan measures candidates four ways, and the measures, more than
any single candidate, explain the result:

| measure | what it asked |
|---|---|
| reuse | is the format published, so that reading it does not tie `yui` to another product's next release? |
| popularity | will people bring files in this format, and know it? |
| extensibility | can `yui` add its own widgets and step kinds without forking? |
| complexity | how much would `yui` have to build or carry? |

Two filters removed most of the field before the measures were applied. A
format with no published specification - an application builder's export, a
database tool's internal form view - is a dependency on that product's
internals, and was not taken. And code under a licence that would bind `yui`
(copyleft network licences, source-available licences that restrict use) was
not taken either; where a project's format was published but its engine's
code was not usable, the format could still be followed, rebuilt from its
documentation. The plan records each candidate's licence and star count as
read from the project's own pages on one day; this book does not reproduce
that table, because both columns move.

What survived is three published formats and one rendering library, one for
each part of the problem.

## Forms: JSON Schema, a UI schema, and JSON Forms

A form is a **document**, one row per version in a table `yt_nc_form` in the
cluster's database: its path (`shop/orders`), its version, its state (draft
or published), its base, and the document itself as YAML text. The base names
what the form edits:

```
table:<db>.<schema>.<table>
function:<db>.<schema>.<name>
config:<module>
```

The document's parts:

| part | what it holds |
|---|---|
| `schema` | JSON Schema overrides, merged over the schema generated from the base |
| `uischema` | a JSON Forms UI schema: layout, groups, rules; absent, one control per field in order |
| `meta` | where defaults, help, types, ranges and choices come from, first source winning: inline, a `SELECT`, the columns' comments |
| `fields` | per-field options: a dropdown's label column, a range, a cell view, a level under which the field is hidden or read only |
| `access`, `rows`, `soft_delete` | the level each action needs, which rows a caller reaches, the column a soft delete sets |

The rendering is JSON Forms' Vue renderer, with its vanilla renderers and
`yui`'s own registered above them for the cells chapter 05 described - a blob,
an encrypted value, a JSON value as a table, a reference as a dropdown. The
application's dependencies include `@jsonforms/core`, `@jsonforms/vue` and
`@jsonforms/vue-vanilla` 3.6, and `FormView.vue` and `FormEditor.vue` render
through them. **Shipped** in 0.4.2, the pages routed (in 0.4.1 the
dependencies were in the build and the pages not routed); **tested** in a
browser by S7e.

0.4.2 adds a cell drawn by another form: a field that names a form gets that
form's schema in its place, and the renderers draw it as one object or as a
table of rows - the basis a configuration value nested in another, like
`yt_config`'s, is edited on. A form named again below itself is refused, and
forms nest four deep at most.

Why this and not another form format: JSON Schema is a standard with
validators in every language, JSON Forms' UI schema is published and
documented, and JSON Forms has a Vue renderer, which is what `yui` is written
in. Comparable form libraries carry comparable formats and render in React
only. The renderer is a registry, so `yui`'s widgets are additions, not a
fork.

**A form with no document.** `src/nocode/generate.rs` builds the form a base
gets when no document exists: for a table, from `pg_attribute`, its primary
key and its single-column foreign keys; for a function, from `pg_proc`'s
input arguments, the last ones with defaults optional; for a configuration
module, from `yt_help_with_defaults`. Each field is a property typed from the
column's PostgreSQL type, titled with its name, described by its comment; a
field is required when it is not nullable, has no default and is not
generated. A stored document only overrides. **Shipped** in 0.4.2;
**tested** by S7a.

0.4.2 adds a fourth base, etcd keys (`etcd:<prefix>`): a row is a key, its
value a JSON object of the form's fields, and etcd's own permissions and
approval gate decide who reads, puts and votes, with `yui` as an etcd client
carrying the person's `signon` session (chapter 11). **Shipped**; **tested**
by S17q.

*Example: `ex/p5/07-a-form-document/`.*

## Flows: OpenFlow as the format, the executor `yui`'s own

A flow is an **OpenFlow** document - the flow format Windmill publishes - kept
in a row the same way as a form. OpenFlow is a list of modules, each a step
kind: a script, a sub-flow, a loop, a branch that takes the first match, a
branch that takes all, with per-step controls - skip and stop conditions,
retries, sleep, and a suspend that waits for approvals. `src/nocode/flow.rs`
holds a sample document and nothing else: an order approval with a SQL check,
an approval step that needs two events from the group `finance` within a day
and refuses self-approval, and a branch on the amount.

The mapping the plan intends is one module kind to one thing YT already runs:
a script step to `rppd` (Python) or to SQL run as the caller's role, an
approval step to the etcd server's approval gate, a branch and a loop to the
executor. The executor would be YT's own, in Rust, built from OpenFlow's
documentation; no Windmill code is taken. **Design**: no executor exists in
`yui` or elsewhere, and the sample is the whole of `flow.rs`.

The tables a flow's state would live in are declared: `yt_nc_flow` and its
history, `yt_nc_run` for an instance, `yt_nc_step` for each step's attempts
and result, `yt_nc_signoff` for each sign-off with the account, the action,
the reason, the time and a hash of what was signed. They are in
`src/nocode/yt_nc.yaml`, a `schema_guard` file, which the no-code module
deploys whole at a form's first save in 0.4.2 (S7f); no flow runs, so
nothing writes the flow tables. **Design.**

*Example: `ex/p5/07-the-sample-flow/`.*

## BPMN: read and written, not run

BPMN 2.0 is the format every enterprise process tool reads, which makes it
the format for exchange and the wrong one to execute: a BPMN engine is a large
service, and YT needs a subset. The plan maps that subset onto OpenFlow - a
user task to an approval or form step, a service or script task to a script
step, an exclusive gateway to a first-match branch, a parallel gateway to an
all branch, a sub-process to a sub-flow, a timer to a sleep - so a file from
another tool comes in as a flow and a flow goes out as BPMN, and an element
outside the subset is refused by name. **Design**; nothing of it is in the
tree. Chapter 11 takes it up.

<figure>
<img src="/cap/img/p5-07-three-formats.svg" alt="three lanes - a form, a flow, BPMN - each with its format, the table it is kept in and what follows or runs it, solid where it is in the tree and dashed where it is design">
<figcaption><b>Figure 5.07.1.</b>
The base as three formats, one per part of the problem: where each is kept
and what renders, runs or translates it, with the state of each piece; below,
the filters and measures the choice was made by.
</figcaption>
</figure>

## What was evaluated and not taken: pages of SQL

One candidate was evaluated in full, because it is close to what `yui` is: a
Rust web server that builds an application from SQL files, where a query
whose first column is `component` picks a component - a form, a table, a
chart - and the rows after it fill it. It meets the metadata requirement
outright, since any value can be a query; the rest it meets by hand or not
at all.

It was not taken as the base, and the reasons are about checking, not
features. A page of SQL is code: it cannot be checked before it runs against
the caller's access, against the table's cluster settings, or against a change
of schema, all of which a form document can be checked against, field by
field, before it is saved. It renders apart from `yui`'s pages and session.
And it connects as one database user, so a person's rows would come to it only
through a proxy that rewrites the query - every requirement about who sees
what would be rewritten by hand in every page. The plan keeps it in mind for
read-mostly operator pages, not for forms. **Design** decision, recorded in
the plan.

## A form drafted by a model, checked like any other

The plan's replacement for "a page someone writes" is "a document someone - or
something - drafts, and a validator checks". `src/nocode/validate.rs` checks
every document before it is saved, whoever wrote it, against thirteen rules
(fourteen in 0.4.2, the last for a form over etcd keys: no row rule, soft
delete or history table, since etcd's permissions decide):
among them, a later version may not change what a path edits, every field
named is a field of the generated form, a cell's view fits its column's type,
a nested form is a known form and not the document itself, a level is 1 to 6,
every UI schema control points at a field, and every metadata query is one
`SELECT`. Each failure is a problem with its place in the document, and a
document with any is not saved. A route `forms/draft` is meant to ask a model
service for a first
document from a request in words; no model service is configured, and the
route answers 501. **Shipped** in 0.4.2; the suite that exercises the forms'
API, S7a, includes `e1_draft_has_no_model_service_yet`.

*Example: `ex/p5/07-a-form-document/`.*

<figure>
<img src="/cap/img/p5-07-form-layers.svg" alt="a form in five layers left to right - the base, the form generated from the catalog, the document's overrides, the thirteen-rule validator, the saved version in yt_nc_form - with a model's draft feeding the validator and answering 501">
<figcaption><b>Figure 5.07.2.</b>
How a form is made (in the tree in 0.4.1, shipped in 0.4.2): generated from its base, overridden by a
document, checked, and saved as a version; a model's draft enters at the
same check.
</figcaption>
</figure>

## What the choice commits `yui` to

**Three formats to follow, and one to build an executor for.** JSON Schema and
JSON Forms' UI schema are followed and rendered by a library. OpenFlow is
followed and has no executor. BPMN is a translation in both directions. The
cost sits with OpenFlow.

**Documents, not code, in rows.** A form or a flow is data that `yui` can read,
check and refuse before it runs. That is what makes the access and cluster
checks of chapters 05 and 12 possible, and it is the property the pages of
SQL lacked.

**Generated first.** A table, a function and a configuration module have a
form with no document, so the no-code feature has something to show before
anyone writes a definition.

## Where the argument fails

**Only the forms are in the binary.** In 0.4.1 the no-code module was not
compiled and S7a failed 11 of 13, its routes answering 404; 0.4.2 ships the
forms, S7a passes 18 of 18 and S7e passes in a browser, each one run. S7b to
S7d are not written, and flows and BPMN are design. Chapter 08 has the plan
and its state.

**The flow format has no engine.** The choice of OpenFlow is a choice of what
to build, not of what to reuse.

**The evaluation read documentation, not code.** Licences and capabilities
were taken from each project's own pages on one day; no candidate was run
against `yui`'s requirements.

**Types still come from somewhere else.** A generated form is typed by
PostgreSQL's column types; a configuration module's settings have no types in
the cluster, so its generated form is text fields until a `meta` query or the
document supplies them.

## What follows

Chapter 08 is the plan that builds this: the phases, what each delivers, and
what is in the tree today. Chapter 11 is the approval half of flows, and
chapter 12 the access checks a form applies.

## Examples

Both are **illustrative**: read from the no-code module's source as it stood
in 0.4.1, not compiled into the binary, with no output. `ex/README.md` defines the
classes.

- `ex/p5/07-a-form-document/` - a form over a table of four columns, as
  the validator's tests write it, with what each part of it says, and the
  thirteen rules with the place a problem is reported at for the cases the
  tests break. It marks that no run of the tests was read and no page
  renders the form.
- `ex/p5/07-the-sample-flow/` - the order approval that is the whole of
  `flow.rs`, read step by step with the module kind of each and what the
  plan would run it on. It marks that nothing can run it.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `nocode.md` - the head matter (the ask, web only, PostgreSQL only), §1
  (what YT has), §3 (the four measures), §4 (preferred bases, not bases), §5
  (requirements R1-R8), §8 (the SQL-page server evaluated). Used for its
  reasoning; its dated candidate table is not reproduced.
- `arch.md` §4.1 (the tables), §4.2 (the form document).
- `src/nocode/mod.rs`, `model.rs` (`Base`), `generate.rs`, `meta.rs`,
  `validate.rs`, `draft.rs`, `flow.rs`, `store.rs`, `yt_nc.yaml`.
- `web/package.json` (the JSON Forms packages); `web/src/nocode/FormView.vue`,
  `FormEditor.vue`, `renderers/index.ts`.
- `src/main.rs` (no `mod nocode`); `web/src/router.ts`.
- `tests/SUITES.md` - S7a to S7e, "Not built in yui yet"; the lab run's
  `s7a.log`.

External: the JSON Schema specification; JSON Forms' documentation (UI
schema, the Vue renderer); Windmill's OpenFlow documentation; the OMG BPMN 2.0
specification. Cited for what each format is; no claim about them is
measured here.

<!-- nav -->
*[&larr; 5.06 Basic configuration requirements](06-basic-configuration-requirements.md) &middot; [up: Part 5](00-part.md) &middot; [5.08 The no-code plan &rarr;](08-the-no-code-plan.md)*
<!-- /nav -->
