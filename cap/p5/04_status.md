---
published: false
---

# 5.04 The dashboard - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| The five parts and their state | **shipped** - `web/src/router.ts` (cluster, cluster-runtime), `src/api/mod.rs` `routes`; MonitorView **in the tree, not routed** |
| No routed page calls `/api/v1` | **derived** - `web/src/api.ts` (no `/api/v1`); only `MonitorView.vue` calls it |
| Node data tab: configured fields, secrets `*****` | **shipped** - `ClusterView.vue`, `config.rs` `NodeConfig::screen`, `SCREENED`; **tested** - S4 `c1_a_node_is_added_changed_and_dropped_its_secrets_screened` |
| Runtime card contents | **shipped** - `ClusterView.vue` template |
| Built from `/c/stat`, `/c/cfg`, `/c/tree`; runtime matched by position; versions optional | **shipped** - `ClusterView.vue` `load`, `rows`; `types.ts` (`NodeRuntime` has no uuid) |
| Runtime tab shows three live nodes; cluster page and tab against the stub | **tested** - S13 `c1_the_runtime_tab_shows_the_three_nodes`; S9 `a2_a_clusters_page_shows_its_node_and_the_runtime_tab` |
| The statistics line is never fed: one reader in a comment, the other not called; count always zero | **derived** - `src/ytc/node.rs` lines 259-313 (`/* ... */` around `ssh_stat_call`), `pg_stat_call` `#[allow(dead_code)] // not called yet`; no other writer of `ssh_stat`/`pg_stat` |
| A background task reconnects every node, then sleeps 1000 s | **shipped** - `node_api.rs` `worker` (`sleep_sec = 1000`, `Duration::from_secs`) |
| Health route: body ids, URL from the server, 2 s connect, 3 s whole, version then `yt_info('e')`, `('t')` | **shipped** - `health.rs` `node_health`, `yt_info.rs` `probe_node` |
| Answer fields; `report` null when `yt_info('e')` does not answer; a down node is 200 `pg_ok: false` | **shipped** - `NodeHealthView` docs; **tested** - S6 `a1`, `a2`; S13 `b1` |
| Report contents as listed | **shipped** - `HealthReport` fields |
| Each node probed on its own URL | **shipped** - `node_health` (`node_url_in` per node) |
| Ladder Ok < Info < Unknown < Warn < Crit; state mapping; `(mon off)` Unknown; attention = max | **shipped** - `yt_info.rs` `HealthLevel`, `state_level`, `level`, `monitor_off`, `attention`; unit tests in `yt_info.rs` and `health.rs` (not in a read run); the live probe that feeds it **tested** - S13 `b1` (the report present; no level asserted) - corrected 2026-12-06 from "live grading tested" |
| Unknown between Info and Warn is a deliberate order | **shipped** - the type's doc comments ("not reported") and declaration order; the rationale sentence is **derived** |
| Ladder and parsing are `ytctl`'s, copied | **shipped** - `yt_info.rs` module doc |
| Sample: `xact_commit`+`xact_rollback`, sessions by state, own session out, counter not rate, failed node keeps place with nulls and error | **shipped** - `sampler.rs`, `cluster.rs` docs |
| Activity: per node counts and oldest transaction; twenty longest, idle out; literals masked `'?'`, cut to 200 | **shipped** - `cluster.rs` (`ActivityView`, `mask_statement`, "at most 20") |
| Each node read at once, held to 5 s | **shipped** - `sampler.rs` (`timeout(5 s)`), `cluster.rs` ("read at once") |
| Sample and activity on stub and live nodes | **tested** - S6 `b1_a_sample_reads_every_node_in_its_place`, `b2_activity_reads_every_nodes_sessions`; S13 `b2` |
| POST only; reader of the cluster; 403/404/400/417; more than 64 nodes 400 | **shipped** - `api/mod.rs`; **tested** - S6 `c1_post_only`, `c2_a_login_is_needed`, `c3_an_unknown_cluster_or_node_is_404`, `c4_a_cluster_the_user_may_not_read_is_403`, `c5_a_body_that_is_not_the_shape_is_refused`; the 64-node cap by a unit test only |
| MonitorView: for `clusters/:cid/monitor` (absent), 5 s, one in flight, paused hidden, 15 min in memory, a chart per measure, activity 10 s, >60 s first, failed node keeps points | **in the tree** - `MonitorView.vue` header and code |
| MonitorView plots the counter raw; English literal titles | **derived** - `MEASURES` and `charts` in `MonitorView.vue` |
| No routed page shows levels, term, alerts, ring | **derived** - routed views' templates |
| A node that cannot answer has no report and is not graded | **derived** - `node_health` (`report: None` on error) |
| No timing of probes or sampler load | **open** - absence |

## Notes for the editor

- Scope: the outline is written about `ytctl`'s terminal dashboard and
  `ytserv`'s monitor. Dropped as `ytctl`/`ytserv` internals: sections 4 (the
  TUI's eight columns), 5's TUI half, 6 (the eleven metrics, slope, eta -
  `ytserv`), 7 (lag, blocked rows - `ytserv` rows), 8 (the reconciliation
  panel - `ytctl` only), 9 (two alert lists - `ytserv`; `yui` reads only
  `health.alert.*`), 10 (`rank` - `ytserv`), 11 (the TUI's sampler ring and
  steps), 13 (alert delivery - `yt-cluster` design). Kept from `yui`'s side:
  sections 1-3 (the reads, each node by itself, the ladder - all copied into
  `yui`), 12 (the web API, now with the unrouted Monitor view).
- Outline corrections: "the Vue app calls only `/c/cfg`, `/c/stat`, `/c/tree`
  and has no monitoring view at all" - a Monitor view now exists in the tree,
  unrouted; `vue-plan.md`'s "phase 5 not started" is stale for the same
  reason. The outline's `/api/v1` facts (POST, ids in body, 64, masking)
  check out against the code.
- New from the code: the runtime card's statistics are never fed; the
  reconnect pass sleeps 1000 s; MonitorView would chart the raw counter.
- Open items: no measurement; the 64-node cap tested by unit test only.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/04-the-monitoring-api/` - the three routes, their answers, the sampler's SQL | **Verified** example; **tested** - lab run, `target/suites/s6.log` (9 passed) and `s13.log` (7 passed); SQL from `src/api/sampler.rs` at `f1f521f` |
| `ex/p5/04-a-report-graded/` - a report's rows and its levels | **Illustrative** example; **shipped** - `src/api/yt_info.rs` and its unit test `a_node_reports_its_state_and_health`, no run read |
| Figure 5.04.1 `img/p5-04-runtime-card.svg` | **shipped** - layout and strings from `web/src/views/ClusterView.vue` and `web/src/locales/en.json` at `f1f521f`, no screenshot; **tested** - S13 `c1`, S9 `a2`; the two warn notes **derived**, as the chapter |
| Figure 5.04.2 `img/p5-04-five-levels.svg` | **shipped** - `src/api/yt_info.rs` (`HealthLevel`, `level`, `state_level`, `attention`); the live probe **tested** - S13 `b1` |

Open (steps 3 and 4):

- S13 `b1` asserts that each live node's `report` is an object, not which
  levels it carries; no run grades a live node's report into a level that
  this book read. The chapter's "the live grading of three nodes is
  **tested** by S13 `b1`" says more than the test asserts. Corrected in the
  chapter (section *Five levels, and where Unknown sits*) and in the row
  above.

| Claim (corrected 2026-12-06, step 3) | Status |
|---|---|
| The live probe of three nodes that feeds the grading returns each node's report | **tested** - S13 `b1` (`report` is an object, `pg_ok`, PostgreSQL 18); the grading itself **shipped** (unit test, no run read) |
