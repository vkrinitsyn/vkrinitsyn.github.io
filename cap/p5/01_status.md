---
published: false
---

# 5.01 Why a cluster needs a face, and why SQL stays the API - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Evidence base for all of Part 5 (stated once here, cited as "0.4.1" and "the
lab run" in every status file of the part):

- **Shipped** = in `yui` 0.4.1 as published 2026-12-07 00:45 UTC by the
  `Publish yui` workflow, run 47723665764, from commit `f1f521f` (deb
  `yui_0.4.1_amd64.deb`, rpm `yui-0.4.1-1.x86_64.rpm`, tarball
  `paks/yui-0.4.1-bf5c2a47.tar.gz`, image `dbinvent/yui:0.4.1`; read in
  `gh run view 47723665764 -R DBinvent/ytcluster_ui --log`). The git tag
  `v0.4.1` points at the earlier `3375bab`; the published 0.4.1 is the later
  tree. Code present in `f1f521f` but not compiled or not routed is "in the
  tree", never shipped.
- **Tested** = shipped and passed in the lab run of the suites: `tests/run.sh`
  on lab3/lab10, 2026-12-06 23:50 to 2026-12-07 00:03 UTC, tree `8a808fd`
  with uncommitted changes, which were committed at 00:10 as `263e232`;
  `f1f521f` differs from `263e232` only in `.github/workflows/trivy.yml`.
  Read in `target/suites/state` and `target/suites/<suite>.log` under the
  `yui` tree on lab3. 16 suites PASS, S7a FAIL (2 of 13). GitHub's `TestYUI`
  runs only the four login tests (run 47723229542, 2026-12-07, 4 passed).
  `cargo test` unit tests have no recorded run that this book read: a claim
  backed only by a unit test is **shipped**, not tested.

| Claim | Status |
|---|---|
| `yui` is one program needing its own PostgreSQL database, a 32-byte key file, an instance id; serves HTTPS on its own address and port | **shipped** - `src/main.rs` (key, `--db`, `--uuid`, `--config`), `src/http.rs`, `src/ytc/mod.rs` `launch` |
| It reaches nodes by PostgreSQL (`tokio-postgres`, `bb8` pool per node) and SSH (`russh`) | **shipped** - `Cargo.toml`, `src/ytc/db.rs`, `src/ytc/ssh.rs`, `src/api/yt_info.rs` `pool_within` |
| `yui` never connects to `ytserv`'s port; `yt_port` is stored and passed as `--bind` to the installer only | **derived** - `grep yt_port src/`: config fields and `node_exec_api.rs` `bind_arg` only; no gRPC/tonic dependency in `Cargo.toml` |
| The table of what goes over each wire | **shipped** - `src/ytc/*_api.rs`, `tabl.rs`, `job.rs`, `purge_api.rs`, `node_setup_api.rs`, `provision.sh.hbs`; `--sso` tables `src/ytc/sso.rs` |
| Reads use `yt_info('e')`, `('t')`, `('roei')`, `('r')`, `('h')` as tabled | **shipped** - `src/api/yt_info.rs`, `src/api/health.rs`, `src/ytc/db.rs` (lines 146-172), `src/ytc/node.rs`, `src/ytc/tabl.rs` `leader_of`, `src/ytc/purge_api.rs` |
| `pg_stat_database` and `pg_stat_activity` for samples and sessions | **shipped** - `src/api/sampler.rs` module doc |
| Node health, sample, activity reads pass on three live nodes and on the stub | **tested** - S13 `b1_every_nodes_health_with_its_report`, `b2_the_sample_and_the_activity_of_live_nodes`; S6 `a1`, `b1`, `b2` - lab run |
| The read modules are copies of `ytctl`'s reads, taken so as not to build `ytctl` | **shipped** - module docs of `src/api/mod.rs`, `yt_info.rs`, `sampler.rs` |
| Table settings written as module `A` rows via `yt_ct_encode($2)` on the leader; the extension takes config rows on the leader only | **shipped** - `src/ytc/tabl.rs` `upsert_table_config`, `leader_of` doc (YT-E1823); **tested** - S14 `b1_a_tables_config_is_put_and_deleted`, `b3_trigger_all_and_config_all_reach_every_node_then_the_table_is_synced` |
| Pause writes `node_run` through `yt_complete`; state read back from `yt_info('e')` | **shipped** - `src/ytc/purge_api.rs` module doc and `C`-row writer; **tested** - S16 `b1_a_node_pause_writes_the_leaders_row_and_answers_the_state`, `b2_a_cluster_pause_writes_every_nodes_row`; `b3` (the node acting on it) ignored: `ytserv` 1.21.11 does not act on `node_run` |
| `yui` writes the trigger DDL itself: `yt_sync_<table>`, AFTER INSERT OR UPDATE OR DELETE, FOR EACH ROW, `yt_synchronize()`; quoted identifiers; one trigger only | **shipped** - `tabl.rs` `create_table_trigger`, `create_trigger_all_nodes`, `quote_ident`; one statement **derived** from the handler; made and dropped **tested** - S14 `b2_a_tables_trigger_is_made_and_dropped`, `b3` |
| Jobs run given SQL on named nodes; `/c/exec/{cid}/{node}/sql` runs one statement | **tested** - S15 `a1`, `a2`; S12 `a2_sql_runs_on_the_nodes_database`; S8 `b1`, `b2` |
| The rule "the face calls the function and does not write out what it does" | **derived** - the book's rule, from the routes; no project document states it |
| trigger-all reports refusing nodes and errors | **shipped** - `create_trigger_all_nodes` (`[trigger-all]`); **tested** - S14 `f2_trigger_all_on_a_missing_table_fails` |
| config-all and wipe-all skip unreachable nodes, ignore failed statements, answer `true` | **derived** - `tabl.rs` `add_config_all_nodes`, `wipe_table_all_nodes` (`continue`, `let _ =`) |
| `yui`'s configuration is one JSON sealed with AES-256-GCM in one `bytea` of one row of `public.ytcc_cfg` by default, keyed by instance | **shipped** - `config.rs` `[ytcc2]` (`ytcc2_seal_row`), `src/schema.yaml`, `main.rs` `DEFAULT_TABLE_NAME`; release-notes 0.4.0 |
| Jobs and diffs live in memory maps; 4 running per cluster, newest 200 finished kept; lost on restart | **shipped** for the maps and caps - `job.rs` `JOBS`, `MAX_RUNNING_JOBS`, `MAX_KEPT_JOBS`; `diff.rs` `DIFF_JOBS`; lost on restart **derived** - no table written; `arch.md` §1 says the same |
| Sessions, DPoP keys, failed-login counters, setup token in process memory | **shipped** - `src/ytc/mod.rs` `DPOP_KEYS`, `SETUP_TOKEN`; `auth.rs` failed-login map |
| 60 route paths under `/auth`, `/health`, `/c`, `/api/v1` | **derived** - count of `.route(` in `src/ytc/*.rs` and `src/api/mod.rs` (auth 8, diff 4, health 2, job 3, node_api 15, exec 5, setup 3, test 2, purge 6, tables 9, api 3) |
| The Vue app routes ten pages as tabled | **shipped** - `web/src/router.ts` |
| The routed app calls `/c/cfg`, `/c/stat/{cid}`, `/c/cfg/{cid}`, `/c/tree/{cid}` and no cluster-writing route | **derived** - `web/src/api.ts` (the `admin-api.ts` writers are imported only by the unrouted views) |
| S9 drives list, cluster page and runtime tab, language switch, logout, Guest | **tested** - S9 `a1`, `a2`, `b1`, `c1`, `d1`, lab run |
| Monitor, Jobs, Diff views in the tree with no route; no-code not compiled and not routed | **in the tree, not built into the product** - `web/src/views/*View.vue`, `router.ts`; `src/main.rs` has no `mod nocode`; `web/src/nocode/routes.ts` not spread into `router.ts`; `tests/SUITES.md` Open |
| Table settings stored encoded, written and read through encode/decode functions | **shipped** - `tabl.rs` (`yt_ct_encode`, `yt_ct_decode`) |
| README cons: one node reached, potentially everything reached; no group access | **shipped** - `README.md` head matter (its "no group access" predates the groups; the chapter quotes only the first con) |
| No source states the least privilege a node's role needs | **open** - absence across `README.md`, `arch.md`, `tests/SUITES.md` |
| No measurement of operator tasks; no recorded operator use | **open** - absence |

## Notes for the editor

- Outline corrections, code wins: (1) the outline's section 3 ("the UI's reads
  are five queries, printed in its README") is wrong - the README's TODO SQL
  (`yt_help_with_defaults`, `yt_info('riode')`, a union over `yt_config`) is a
  wish list; no code in `src/` calls `yt_help_with_defaults`; the chapter
  tables the reads the code makes. (2) "no second wire" is wrong: SSH is the
  second wire (install, provision, cmd, purge); the chapter says there is no
  third. (3) Finding F1 (AES-ECB, SHA3, lost TUI fields) is fixed in the code:
  the row is AES-256-GCM (0.4.0 release notes, `[ytcc2]`) and the TUI's fields
  are carried (`config.rs` `[tui]` `Other`); the chapter states the current
  format and points to ch02. (4) F2 stands in substance: `yui` still writes its
  own trigger DDL; the chapter states what `yui` does and does not describe
  what the extension's own set-up makes (yt-cluster internals, out of scope).
  (5) F5 stands: jobs and diffs in memory. (6) F7 (`/api/v1` unmounted) is
  stale: it is mounted (`src/ytc/mod.rs`), POST-only with ids in the body.
- Sections dropped: 2 ("three views and 29 functions" - the extension's own
  SQL surface, yt-cluster internals, out of scope); 5 ("the database's own
  metadata is the form definition" - no-code, not compiled; ch07/08); 7 ("the
  UI was replaced wholesale" - history, dropped by the author's rule); 8 merged
  into "What the face keeps that is not a row" with a pointer to ch02, which
  owns the shared row; "Two faces over one row" moved to ch02.
- New from the code: the routed application is read-only for clusters; the
  all-nodes config and wipe routes answer `true` for a partial write.
- Open items: least privilege of a node's role for `yui` (no source); no
  measurement or operator record; the tag `v0.4.1` vs the published 0.4.1
  tree; the 0.4.1 release notes list none of pause/purge, tables, suites.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/01-a-table-under-replication/` - the four table routes and their SQL; S14's ten tests | **Verified** example; the routes' behaviour **tested** - lab run, `target/suites/s14.log` (10 passed); the statements quoted from `src/ytc/tabl.rs` at `f1f521f` |
| `ex/p5/01-the-pages-a-browser-reaches/` - the route table and its guards; S9 in Chrome | **Verified** example; the pages **tested** - lab run, `target/suites/s9.log` (5 passed); routes from `web/src/router.ts`, the guard's calls from `web/src/stores/session.ts` at `f1f521f` |
| Figure 5.01.1 `img/p5-01-two-wires.svg` | **shipped** for the wires; **derived** for "never dialled" - as the chapter's rows |
| Figure 5.01.2 `img/p5-01-three-writes.svg` | each column carries the chapter's own tag; the all-nodes band: `trigger-all` **tested** (S14 `f2`), `config-all` and `wipe-all` **derived** from `src/ytc/tabl.rs` |
| Figure 5.01.3 `img/p5-01-ten-pages.svg` | **shipped** - `web/src/router.ts` and the views' `api.*` calls at `f1f521f`; drawn from the code, no screenshot |

Open:

- `tests/SUITES.md` lists "rename in settings" and the Monitor, Jobs and Diff
  pages under S9; `tests/screens_test.rs`'s own header says none of them is
  tested, and the run has five tests, none of them. The chapter follows the
  test and the run.
- No test compares a table put under replication by `yui`'s trigger route
  with one set up any other way; the chapter's "only statement" stays
  **derived**.
