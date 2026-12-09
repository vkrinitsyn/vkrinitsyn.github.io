---
published: false
---

# 5.14 Status and roadmap - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| 0.4.1 published 2026-12-07 in four forms from `f1f521f` | **shipped** - `Publish yui` run 47723665764 |
| 0.4.1's release notes list a dependency fix, two test changes, the banner (and copyright lines) only | **shipped** - `release-notes/0.4.1.md`; tag `v0.4.1` at `3375bab` (2026-12-02) |
| The shipped table, row by row | **shipped** - see ch01-ch10 status rows; "API only" **derived** from `web/src/api.ts` |
| Ten pages, seven sign-in | **shipped** - `web/src/router.ts` |
| Suites start from nothing and clean up | **shipped** - `tests/SUITES.md` "Every suite stands alone" |
| The suite results table | **tested** - lab run, `target/suites/state` and each `<suite>.log`; S4's 10 = 9 + the restart test |
| S16 `b3` ignored; `ytserv` 1.21.11 does not act on `node_run`; `yui` answers 409 with the state | **tested** - `s16.log` (`b3 ... ignored, yt 1.21.11: ytserv does not act on node_run`); `tests/SUITES.md` Open |
| `test.yml` runs the four login tests on push and PR to `main`/`master` on a self-hosted runner | **shipped** - `test.yml`; run 47723229542 (4 passed) |
| `audit.yml`: push (not Dependabot branches), PR, weekly; two advisories ignored with reasons | **shipped** - `audit.yml`, `.cargo/audit.toml` |
| `trivy.yml`: same triggers; fails on HIGH and CRITICAL | **shipped** - `trivy.yml` (`severity: HIGH,CRITICAL`, `exit-code: "1"`) |
| `publish.yml` after `TestYUI` passes on `main` | **shipped** - `README.md`, run event `workflow_run` |
| Suites not in CI; group 1 meant to run in GitHub as a matrix | **shipped** - `tests/SUITES.md` "Runner" and "Where they run" (the matrix is stated, `test.yml` runs only `login_test`) - the suite plan and the workflow disagree; recorded as **open** |
| Unit tests in no workflow; no recorded run read | **derived** - the four workflows' steps |
| In the tree: Monitor, Jobs, Diff pages; no-code; `diff_cluster.rs` not compiled; OpenFlow sample | **in the tree** - `router.ts`; `main.rs`; `src/ytc/mod.rs` (no `mod diff_cluster`); `flow.rs` |
| The open-findings table | **derived** (code rows: ch01, ch04, ch05, ch03, ch10, ch13 status files) and **shipped** as recorded (`tests/SUITES.md` Open: pause, one DPoP key per login, no rename, 500 not 404, job error text) |
| What waits and on what | **design** - `tasks.md` "Ready" (N tasks) and "Waiting" (W2, W4, W6, W7, A1, P4-P8, S1, T, AP), `TODO.md` [audit] |
| The two gates are the config-model and trigger/wipe decisions | **design** - `tasks.md` W2 ("G1: the config split with ytctl"), W4 ("G2: trigger and wipe semantics") |
| One size comparison of estimate and tree | **derived** - ch08 |
| The lab run's tree had uncommitted changes, committed minutes later | **derived** - `state` (`8a808fd+`), commit `263e232` at 00:10 UTC |

## Notes for the editor

- Scope and the author's rule: the outline's sections 3 (Ext JS gone, 5,801
  lines), 5 (twenty-three screens the old interface had), 6 (phases 2-8
  overtaken), 8 (the twelve findings F1-F12 of `vue-plan.md`, dated
  2026-11-09) and 9 (what arrived after the plan) are history and are
  dropped. The chapter keeps the current state only. For the record, read
  against the code on 2026-12-07: F1 (field loss) fixed - the TUI's fields are
  carried, one key-file format; F2 stands; F3 fixed and tested (S16); F4
  partly - a `jti` replay check exists, the per-login in-memory key stands;
  F5 stands; F6 moot - `yui` no longer builds `ytctl`; F7 fixed - `/api/v1`
  mounted with ids in bodies; F8 fixed (`[trigger-all]`, S14); F9 and F10
  moot with Ext JS gone (`/auth/cert` now a mounted 501); F11 as was; F12
  stands. Gates G1 and G2 are still listed as waits in `tasks.md`; G3 is
  closed by the mounted API.
- R4: one open finding of `tests/SUITES.md` (about a log line) is left out of
  the register and reported to the author directly. The audit ignore list's
  advisory ids are not named.
- Open items: the release notes and the tag do not describe the published
  0.4.1; the suite plan's GitHub matrix is not what `test.yml` runs; unit
  tests have no CI run; `ytserv`'s `node_run` handling (a yt-cluster item)
  blocks pause.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/14-the-suite-run/` - `target/suites/state` | **Verified** example; **tested** - the lab run's state file, 17 lines, read on lab3 |
| `ex/p5/14-what-ci-runs/` - `TestYUI` run 47723229542 | **Verified** example; **tested** - GitHub's log, 4 passed, on `f1f521f` (`headSha` `f1f521f4937d...`) |
| Figure 5.14.1 `img/p5-14-state-map.svg` | each chip carries its chapter's tag; the last lane, "no code, no plan", collects three things no source read builds or plans (certificate renewal, a record with the person, `dnf` provisioning) - **derived**, and deliberately not tagged **not built**, which R2 keeps for what was considered and deferred |
| 0.5.0 built, not published: encrypted text columns through ytproxy; column level by signon's tree | **in the tree** - `ytcluster_ui/release-notes/0.5.0.md` ("Not published yet"), `version.md` |
| Needs signon 1.3.0, checked against ytproxy 0.4.0, neither published | **in the tree** - `ytcluster_ui/Cargo.toml` (`signon = 1.3.0`, `[patch.crates-io]`); both release notes "Not published yet" |
| 309 unit tests 2026-12-09; S17p 2 passed 2026-12-08; colenc demo asserts the envelope | **in the tree** - session run; `tests/SUITES.md` S17p; `tests/labac_proxy_test.rs` `demo_colenc` |

Open (steps 3 and 4):

- `TestYUI` run 47723229542 is of `f1f521f` itself, where the lab run is of
  `8a808fd` with uncommitted changes; the chapter's evidence base already
  says so.
