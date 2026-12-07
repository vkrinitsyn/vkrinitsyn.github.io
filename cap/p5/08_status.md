---
published: false
---

# 5.08 The no-code plan - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`. "In the tree" = in
`f1f521f`, not compiled into or routed in 0.4.1.

| Claim | Status |
|---|---|
| `src/nocode` 5,096 lines of Rust + 378-line `yt_nc.yaml`; `web/src/nocode` 2,334 lines | **derived** - `wc -l` on the tree, 2026-12-07 |
| Not declared in `main.rs`, not mounted in `mod.rs`, not routed | **in the tree** - `src/main.rs` (no `mod nocode`), `src/ytc/mod.rs` `app_with` (no `nocode::mount`), `web/src/router.ts` (no `ncRoutes`); `src/nocode/mod.rs` doc names the missing lines |
| S7a passed 2 of 13 (the two 404 tests) | **tested (failing)** - lab run `s7a.log`: `d2_open_of_no_such_form_is_404 ... ok`, `f4_an_unknown_cluster_is_404 ... ok`, "2 passed; 11 failed" |
| Placement of each piece; `yt_info('a:...')`; no YT crate; untouched projects | **design** - `nocode.md` §6.1, §6.5 |
| Six tables declared as listed | **in the tree** - `yt_nc.yaml` (`yt_nc_form`, `yt_nc_flow`, `yt_nc_flow_history`, `yt_nc_run`, `yt_nc_step`, `yt_nc_signoff`) |
| Replicated like any table, under `schema_guard` | **design** - `nocode.md` §6.1; the deploy is `store.rs` (in the tree) |
| Published never changed; edit saves a new draft; publishing makes it current; unique index, loser retries once | **in the tree** - `store.rs` module doc; `arch.md` §4.1 |
| Plan: every table gets a history table; only flows have one in the declaration | **design** - `nocode.md` §6.1 ("Each gets a history table"); **derived** - `yt_nc.yaml` |
| The phase table's "delivers" and "depends on" columns | **design** - `nocode.md` §6.2 |
| The "in the tree" column per phase | **derived** - the files; `tasks.md`; `flow.rs` is a 19-line sample (N1.9 not done); `api.rs` doc ("The LABAC caller is wired later (task N2.7)"); N3.15 translations not done (`tasks.md`) |
| P4 is a change to how the cluster runs its etcd server, outside this plan | **design** - `nocode.md` §6.2, §6.5; `tasks.md` "Waiting" (P4: yt-cluster) |
| Four milestones | **design** - `nocode.md` §6.3 |
| The remaining by-hand steps to milestone 1 | **in the tree** - `tasks.md` (N2.6, N2.7, N3.0, N3.14, N3.15 "by hand"), `src/nocode/mod.rs` doc |
| D1-D9 questions; the code's choices for D1, D2, D5, D6, D7, D8; D3, D4, D9 not taken | **design** - `nocode.md` §6.4; `arch.md` §8 ("Open until confirmed") |
| D2 makes `yui` the row filter; group 3 holds `yui`'s rows to the proxy's | **design** - `arch.md` §4.6; `tests/SUITES.md` group 3 note |
| P1+P2 estimated 6,500-10,000 lines; tree 7,808 lines; no counterpart for days and cost | **derived** - `nocode.md` §6.2 (P1 1,800-2,700, P2 4,700-7,300) against `wc -l`; the comparison is of size only |
| Milestones 2-4 wait on etcd auth in the cluster and an `rppd` executor | **design** - `nocode.md` §6.2, `tasks.md` "Waiting" |
| One of five `yui` no-code suites written; the public suite T not written | **not built** - `tests/` (`nocode_forms_test.rs` only); `tests/SUITES.md`; `tasks.md` T "Waiting" |

## Notes for the editor

- Outline corrections: section 1 "Nothing in this chapter is built" is stale -
  P1's form half and most of P2 are code in the tree, not compiled; the
  chapter states that instead. Section 3's "five replicated tables" is six
  (`yt_nc_flow_history` declared); "each with a history table" is the plan,
  not the declaration (only flows have one).
- Section 5 (the critical path through `etcd`'s auth, with `etcd/agent.md`'s
  internals) reduced to the dependency as `yui`'s plan states it; `etcd`
  internals out of scope.
- The estimate-versus-actual row is new (the part outline said "no estimate-
  versus-actual calibration anywhere"); it is size only and flagged so.
- `arch.md` and `tasks.md` describe the code as first implementations
  generated from stubs and reviewed; the chapter does not discuss how the code
  was written.
- Open items: when `src/nocode` is compiled and mounted (no date in any
  source); D3, D4, D9 open; the missing `yt_nc_form` history; S7b-S7e and T
  unwritten.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/08-the-first-no-code-suite/` - S7a's log | **Verified** example of a failing run; **tested (failing)** - lab run, `target/suites/s7a.log` (2 passed, 11 failed, each a 404), `target/suites/state` (`s7a FAIL`) |
| `ex/p5/08-the-form-table/` - `yt_nc_form` and the history tables | **Illustrative** example; **in the tree** - `src/nocode/yt_nc.yaml`, `store.rs` at `f1f521f` |
| Figure 5.08.1 `img/p5-08-phase-graph.svg` | **design** for the graph (the plan's phases and milestones); the state in each box **derived** from the files, as the chapter's table |

Open (steps 3 and 4):

- The figure leaves S1, T, P9 and P10 out of the drawing and says so in its
  note; the chapter's table carries them.
