---
published: false
---

# 5.07 No-code forms and flows: choosing a base - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`. "In the tree" = in
`f1f521f`, not compiled into or routed in 0.4.1.

| Claim | Status |
|---|---|
| The brief: web only, PostgreSQL only, on what YT has, published formats, no binding licence | **design** - `nocode.md` head matter, §5 R7 |
| Forms exist in part in the catalog; a stored definition only overrides | **design** - `nocode.md` §1; built as code **in the tree** - `src/nocode/generate.rs` |
| Missing: a definition format, forms in `yui`, an executor | **design** - `nocode.md` §1 closing paragraph |
| The four measures | **design** - `nocode.md` §3 |
| No spec -> not taken; binding licence -> not taken; a format may be followed from its docs | **design** - `nocode.md` §3 "Reuse", §4 "Not bases" |
| The candidate table not reproduced (licences and stars as of one day) | editorial - R4 (internal deliberation) and R2 (moving facts) |
| Form document in `yt_nc_form`: path, version, state, base, YAML doc | **in the tree** - `src/nocode/yt_nc.yaml`, `store.rs`; `arch.md` §4.1 |
| Base text forms `table:`, `function:`, `config:` | **in the tree** - `model.rs` `Base` |
| The document's parts as tabled | **in the tree** - `arch.md` §4.2; `model.rs` (`FormDoc`, field options); `meta.rs` |
| JSON Forms Vue renderer, vanilla renderers, `yui`'s ranked above | **in the tree** - `web/src/nocode/renderers/index.ts`, `FormView.vue`, `FormEditor.vue` |
| `@jsonforms/*` 3.6 in the application's dependencies | **shipped** as dependencies - `web/package.json` (the shipped build's tree-shaking of unused imports not checked) |
| Why JSON Schema + JSON Forms: standard, published UI schema, Vue renderer; others React only; registry | **design** - `nocode.md` §3, §4.2 |
| Generated form: table from `pg_attribute`, key, single-column FKs; function from `pg_proc` inputs; config from `yt_help_with_defaults`; typing, title, description, required rule | **in the tree** - `generate.rs` module doc, `sg.rs` |
| A flow is an OpenFlow document in a row; module kinds and controls | **design** - `nocode.md` §3 "Extensibility", §4.1; `TODO.md` `[flows]` |
| `flow.rs` is a sample document only, with the order-approval content described | **in the tree** - `src/nocode/flow.rs` (19 lines, doc comment only); `tests/SUITES.md` "Not built" |
| Mapping to `rppd`, SQL as the caller's role, etcd's gate; executor YT's own in Rust; no Windmill code | **design** - `nocode.md` §4.1, §3; `TODO.md` `[flows]` |
| No executor exists | **not built** - `tests/SUITES.md` ("the executor (rppd `flows`)... not built") |
| Flow tables declared: `yt_nc_flow` and history, `yt_nc_run`, `yt_nc_step`, `yt_nc_signoff` with account, action, reason, time, hash | **in the tree** - `src/nocode/yt_nc.yaml`; `arch.md` §4.1 |
| BPMN subset mapping; refused by name; no engine | **design** - `nocode.md` §4.3; nothing in the tree |
| The SQL-page server: component-by-first-column format; reasons not taken (code not checkable, renders apart, one DB user) | **design** - `nocode.md` §8 (summarised; the dated decision not quoted) |
| `validate.rs` checks every document against thirteen rules (those named) | **in the tree** - `validate.rs` doc of `validate`; its unit tests (not in a read run) |
| `forms/draft` answers 501; no model service configured | **in the tree** - `draft.rs`; `api.rs` `forms_draft`; S7a `e1_draft_has_no_model_service_yet` (failed in the lab run with the rest: route not mounted) |
| S7a 2 of 13 passed, routes 404 | **tested (failing)** - lab run `s7a.log`; `tests/SUITES.md` Open |
| S7b-S7e not written | **not built** - `tests/SUITES.md` ("Not built: S7a-S7e" heading; only `nocode_forms_test.rs` exists in `tests/`) |
| The evaluation read documentation, not code | **design** - `nocode.md` head matter ("gathered from their repositories and docs") |

## Notes for the editor

- R4: `nocode.md` is an internal design document of a private repository.
  The chapter summarises its reasoning and does not reproduce its candidate
  table, its dated owner decisions or its licence-by-project column; the
  outline's sections 3 (the 23-candidate table) and 4 (licence removals by
  name) are folded into "How a base was chosen" at the level of the
  criteria. Section 10 (read-only imports, files in git) dropped: optional
  phases with nothing in the tree; ch08 may mention them as phases.
- Outline corrections: the outline (2026-11-25 state) says "nothing built";
  the code now has `src/nocode` (5,096 lines of Rust and a 378-line
  `yt_nc.yaml`) and `web/src/nocode` (2,334 lines) in the tree, not
  compiled or routed. The SQL-page section is kept, shortened, without the
  owner's dated quote.
- Licence and star facts about outside projects were not re-verified (no web
  access used); the chapter avoids stating them.
- Open items: whether the shipped Vue build includes JSON Forms code (the
  dependency is declared; the no-code pages are not routed, so it may be
  tree-shaken out); a date or condition for compiling `src/nocode`.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/07-a-form-document/` - a form document and the thirteen rules | **Illustrative** example; **in the tree** - `src/nocode/validate.rs` and its unit tests at `f1f521f`, not compiled, no run read |
| `ex/p5/07-the-sample-flow/` - the OpenFlow sample, step by step | **Illustrative** example; **design** - `src/nocode/flow.rs` is the sample only; the mapping column is the plan's |
| Figure 5.07.1 `img/p5-07-three-formats.svg` | forms **in the tree** (`web/package.json`, `FormView.vue`); flows and BPMN **design**; the filters and measures **design**, the plan's |
| Figure 5.07.2 `img/p5-07-form-layers.svg` | **in the tree** - `src/nocode/generate.rs`, `model.rs`, `validate.rs`, `api.rs` (`forms/draft` 501) |

Open (steps 3 and 4):

- None new. The forms' API has a suite, S7a, which failed in the lab run
  (chapter 08's example shows its log).
