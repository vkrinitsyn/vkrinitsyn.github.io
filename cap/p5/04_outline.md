---
published: false
---

# 5.04 The dashboard - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Everything on the dashboard comes from three statements**
   The whole screen is parsed from `SELECT yt_info::text FROM yt_info('e')`,
   the same for `('t')`, and one `pg_stat_database`/`pg_stat_activity` sample
   - there is no private channel and no agent. Backed by
   `yt-cluster/ytctl/src/tui/db.rs` (`probe_node`, `node_report`,
   `fetch_recon_status`), the identical pair in
   `ytcluster_ui/src/api/yt_info.rs`, and `SAMPLE_SQL` / `ACTIVITY_SQL` in
   `ytcluster_ui/src/api/sampler.rs` (copied from
   `yt-cluster/ytctl/src/tui/monitor_sampler.rs`).

2. **Every node speaks for itself, not through the node you are connected to**
   Each node is probed on its own URL, so the table shows each node's own word
   rather than the leader's view of it; a node that answers SQL but not
   `yt_info` reads "no report" (no extension, or ytserv down) and is not
   counted unreachable; 3 s per node overall, 2 s to connect, so one dead node
   cannot hold the screen. Backed by `ytctl/src/tui/db.rs` `probe_node` and
   `ytcluster_ui/src/api/yt_info.rs` `probe_node`/`pool_within`, with the row
   colours in `ytctl/src/tui/ui/monitoring.rs` `node_style`.

3. **One colour per node: the worse of two ladders**
   `attention()` is `max(monitor class, cluster-state class)` over a
   five-value ladder whose declared order puts **Unknown between Info and
   Warn** - not reported is worse than "on its way" and better than a warning,
   and that ordering is the one design decision the five-second read rests on.
   Backed by `ytctl/src/tui/db.rs` (`HealthLevel`, `level()`, `state_level()`,
   `attention()`) and `ytcluster_ui/src/api/yt_info.rs` (same types,
   `level_name` in `src/api/mod.rs`).

4. **The node table: eight columns, and a term per node**
   Node, Host, PG, SSH, State, Term, Health, Connect; the host is the address
   the node itself reports (`addr`), the node count is in the panel title so a
   row the terminal height cuts is noticed, and Term is per node - the screen
   shows terms disagreeing rather than one cluster term. Backed by
   `ytctl/src/tui/ui/monitoring.rs` `render`, the
   `state`/`term`/`self`/`leader`/`addr` rows in
   `yt-cluster/ytserv/src/state/stat.rs`, and `is_leader()` (`self == leader`)
   plus the Conflict/Collision/Unconfirmed → Warn mapping in
   `ytctl/src/tui/db.rs`.

5. **"ok" from a monitor that is off means nothing**
   The `health` row carries a `(mon on|off)` tail; `monitor_off()` turns the
   whole report to Unknown rather than Ok, and the trends panel refuses to
   draw a ring the monitor is no longer filling, because ytserv keeps the last
   ring it wrote. Backed by `ytserv/src/state/stat.rs` (the `health` row's
   `(mon ...)` suffix, `health_monitor` gate), `ytctl/src/tui/db.rs`
   `monitor_off()`/`level()`, and the `.filter(|h| !h.monitor_off())` in
   `ytctl/src/tui/ui/monitoring.rs` `render_trends`.

6. **Eleven metrics, their slope, and the time to the threshold**
   The monitor samples OS, PostgreSQL and cluster signals every
   `health_tick_sec` (15), keeps a 60-sample ring (15 min at the default
   tick), fits a least-squares slope, projects `eta = (warn - current) /
   slope`, and raises a **pre-warn** while the level is still OK if the eta
   falls inside `health_lookahead_sec` (1800); the eleven series and the alert
   strip on screen are exactly the eleven the row carries. Backed by
   `yt-cluster/health.md` §§1, 4, 4.1, `ytserv/src/state/health.rs`
   (`HISTORY_MAX = 60`, `evaluate`, `history_row`'s eleven-series array,
   `ring_restarts`), and `TRENDS`/`trend_row`/`alert_strip` in
   `ytctl/src/tui/ui/monitoring.rs`.

7. **Lag is a missed-subterm count; a blocked row is a refusal**
   The chart labelled "Lag (missed)" is `wal_gap`, the cluster-WAL analogue
   built from `data_version.*.missed`; `recon.outdated` names tables this node
   is behind on; a blocked row is not a metric but a cluster-wide refusal with
   SQLSTATE `55000`, asserted end to end from a deliberate split vote. Backed
   by `health.md` §1 (the WAL group and its analogue), the
   `data_version.*.missed`, `recon.outdated`, `recon.blocked.*` and
   `divergent` rows in `ytserv/src/state/stat.rs`, and
   `yt-cluster-lite/tests/topology/85_alert.sh` (55000 read from the error's own
   field, not from its text).

8. **The reconciliation panel says absent, off or running - and speaks for one
   node**
   Three states are kept apart on purpose: absent means a ytserv that predates
   the feature and the panel stays quiet, "off" means `recon_poll_ms = 0`, and
   running shows the rollup; `needs_attention()` fires only on a non-zero
   `divergent` or any blocked row. The asymmetry worth stating: this panel is
   one node's `yt_info('e')` on the connected pool, while the table above it
   is every node's. Backed by `ytctl/src/tui/ui/monitoring.rs` `render_recon`,
   `ReconStatus::is_off`/`needs_attention` in `ytctl/src/tui/db.rs`, and the
   single-pool `fetch_recon_status` call in `ytctl/src/tui/app.rs`.

9. **There are two alert lists, and the dashboard reads the shorter one**
   The screen reads `health.alert.*` - the monitor's live verdict, recomputed
   each tick - while the filed record is `yt_alert`, surfaced as the `alerts`
   summary and `alert.*` rows, with class 2/3, six sources, 5-minute
   de-duplication and a `resolved` column; no ytctl or yui screen parses
   `alerts` or `alert.*` at all. Backed by the alert block in
   `ytserv/src/state/stat.rs`, `ytserv/src/state/alert.rs` (`Class`, `Source`
   - including `Split`, `REPEAT_AFTER`, `alert_list`), the match arms of
   `NodeHealth::from_rows` in `ytctl/src/tui/db.rs` (`health.alert.` only),
   and `alerts.md` "What exists".

10. **`rank` is computed, published, and read by nothing**
    Part A made `rank` a live composite - it was a frozen `rank = 2` that made
    the election veto always false - and ytserv publishes `health.rank` as a
    `yt_info('E')` row saying `on|preview load <n> rank <m> (party_order
    on|off)`; neither ytctl's `NodeHealth` nor yui's copy has a match arm for
    it, so the thesis's first item is a number with no display. Backed by
    `health.md` §§2, 3 (the three facts, the two gates default 0),
    `ytserv/src/state/stat.rs` (the `health.rank` push), and the field lists
    in `ytctl/src/tui/db.rs` and `ytcluster_ui/src/api/yt_info.rs`.

11. **The sampler is the dashboard's own, and it runs on every screen**
    Transactions per second is a counter step between two reads, not a gauge:
    the first read only sets the counter, a counter that went backwards
    (restart, stats reset) sets it again with no point, and a line appears
    only from a node's second read; the interval steps 0/5/15/30/60 s, the
    ring holds 240 points (an hour at 15 s), and sampling continues whatever
    screen is open, while the health probes refresh only on Monitoring, every
    five ticks of one second. Backed by `ytctl/src/tui/monitor_sampler.rs`
    (`SAMPLE_STEPS`, `RING`, `DEFAULT_SAMPLE_SEC`, `Series::push`), the
    `AppEvent::Tick` arm in `ytctl/src/tui/app.rs`, and
    `EventHandler::new(1000)` in `ytctl/src/tui/mod.rs`.

12. **The web dashboard: the API is mounted, the screens are not drawn**
    Three POST routes under `/api/v1` carry a cluster id and a node id in the
    body and resolve the PostgreSQL URL on the server - which is what closed
    the warning that the routes took URLs with passwords in a query string -
    with the node named `host:port`, statement literals masked to `'?'` and
    cut to 200 characters, and 64 nodes per request refused rather than
    truncated; the Vue app calls only `/c/cfg`, `/c/stat`, `/c/tree` and has
    no monitoring view at all. Backed by `ytcluster_ui/src/api/mod.rs` (route
    table, `MAX_NODES`, `node_label`), `src/api/cluster.rs`
    (`mask_statement`), `vue-plan.md` F7 and phase 5 "Not started", and
    `ytcluster_ui/web/src/api.ts` plus the `web/src/views/` listing.

13. **Alert delivery is designed, not built**
    Nothing leaves the node today: `yt_alert` is node-local, unreplicated,
    invisible to peers, and a node being down files no alert at all. The
    design decides the leader sends with a per-node fallback, keeps the queue
    in memory because the database may be the unhealthy thing, routes by class
    and source, digests storms, and answers "who watches the watcher" with an
    outside monitor that takes the nodes from the built-in DNS and calls
    `yt_info` over Postgres - no outbound heartbeat, URL or secret. Backed by
    `yt-cluster/alerts.md` throughout (its own first line: nothing here is
    built).

14. **Where the argument fails**
    Concedes: the election veto's inequality looks inverted and is unvalidated
    (`health.md` §3, Q1); a peer's health class is not on the wire, so each
    node monitors only itself and the leader learns nothing at ping cadence
    (`health.md` §4, "No wire/proto change"); severity is encoded as colour
    alone (`level_style`); the rings and the filed job list are memory only
    and gone on restart (`monitor_sampler.rs`, `stat.rs` recon jobs comment);
    the render is tested against synthetic `yt_info` rows, never against a
    degrading live cluster (`monitoring_cov_test.rs`); and the dashboard
    cannot report the one case that matters most - the whole cluster gone
    (`alerts.md`, decision 5).

15. **What follows**
    Chapter 05 takes the other half of the operator's screen - configuration
    as rows, edited through a typed view over one cell - and chapter 06 the
    minimum an operator must set, including the `health_*` and
    `monitor_sample_sec` rows this chapter only reads. Chapter 14 returns to
    the Vue roadmap this chapter leaves at "mounted, not drawn". Backed by
    `cap/PLAN.md` §4 Part 5 and `cap/p5/00-part.md`.

## What no source provides

- No measurement of any kind. There is no number for how long a refresh of an
  N-node cluster takes, what the sampler costs the sampled node, or how long a
  pre-warn's eta is right in practice. Every timing in the chapter is a
  configured constant read out of the source, not an observed one - so the
  chapter cannot price the dashboard the way Part 1 priced a commit level.
- No end-to-end test of the dashboard against a degrading cluster.
  `monitoring_cov_test.rs` and the tests inside `monitoring.rs` render
  synthetic `yt_info` rows into a `TestBackend`; `topology/85_alert.sh` proves
  the alert and the 55000 refusal on a live six-node cluster but never opens
  the TUI. Nothing joins the two halves.
- No source states a design target for the dashboard at all - no 'five
  seconds', no operator study, no list of what must be above the fold. The
  ordering decisions are recoverable from the code (worst-first, one colour
  per node, Unknown between Info and Warn) but their rationale is not written
  down anywhere.
- The per-metric warn/crit defaults are scattered. `health.md` gives `*_pct`
  80/92 and `*_cnt` 5/20 in prose, the live values are atomics mirrored from
  `yt_config` module `C` rows named in `rmc.rs` and `locales/en.yml`; no
  source collects them into one table with units, so the chapter cannot print
  the thresholds an operator is actually reading against. (Appendix B is the
  plan's place for this.)
- No figure source. This is the most visual chapter of the most visual part
  and there is no screenshot, no mockup, no wireframe in any repository - only
  ratatui layout constraints to reconstruct from.
- Nothing on multi-cluster or multi-node roll-up in the web UI, and nothing on
  what a non-root yui group may see on a dashboard (LABAC on the dashboard is
  chapter 12's, but the dashboard's own filtering is only `may_read` per
  cluster in `src/api/mod.rs`).
- History does not persist. The monitor's ring, the sampler's rings and
  `recon.job.*` are all memory only, so there is no source for 'what did this
  node look like yesterday' - and no design document proposing one.

## In the contract, in no source read

- "rank" as something an operator sees. The plan's thesis lists it first.
  `rank` is computed, gated behind `health_rank` (default 0) and published as
  the `health.rank` row - but no screen in ytctl or yui parses that row, so no
  dashboard displays rank today. The chapter keeps it as a named gap (section
  10) rather than describing a panel that does not exist.
- The "five seconds" framing itself. It is the book's own editorial claim
  (`cap/p5/00-part.md`), not a statement from any source. The chapter can
  defend the design choices that serve it, but must not attribute the target
  to the project.
- A single cluster-wide health verdict. The thesis implies an operator reads
  the cluster; the sources only support reading N nodes' self-reports side by
  side. There is no cluster health roll-up anywhere - `health.md` §4 says
  plainly that a peer's health class is not yet visible to the leader, and
  `alerts.md` decision 7 keeps linked clusters strictly separate.
- Alert delivery as a dashboard feature. The thesis's "alerts" is supported
  for display (`health.alert.*`) and for filing (`yt_alert`), but anything
  about an operator being notified away from the screen is Design only -
  `alerts.md` states on its first line that nothing in it is built.
- A web dashboard. Chapter 03 establishes the Vue app; this chapter's screens
  exist only in ytctl's terminal UI. The thesis does not say which surface,
  and the honest answer is that only one surface has a dashboard.

## On the sources

PLAN.md's row 04 names three sources; two of them carry the chapter and the
third barely touches it.  - `yt-cluster/health.md` (17.3 K) is the substantive
source: the pgEdge check catalogue it borrows, the three facts about the
frozen `rank`, Part A's composite pressure, Part B's sampler/ring/slope/eta
design, the rollout table, the open questions. Status in it is explicit and
mixed: Part A and Part B are both marked "SHIPPED (uncommitted)" as of
2026-09-10, proactive failover "built (2026-10-13)", and the `Ps.class` wire
flag and `prev_party` deprioritising "Not built". - `yt-cluster/alerts.md` (12
K) is entirely Design - "Nothing here is built" is its second line - but it is
the only source for the record-to-message story, the who-sends decision, and
the outside monitor. - `ytcluster_ui/TODO.txt` (6.8 K) contains **nothing
about the dashboard**. Its four entries are a RUSTSEC ignore, the Ext JS
removal, the no-code plan pointer, and the long `[apps]`/`[flows]` plans that
belong to chapters 07, 08 and 11. Row 04 should probably cite
`ytcluster_ui/vue-plan.md` and `ytcluster_ui/src/api/` instead; I have used
those, and `ytcluster_ui/README.md` for the "done: cluster level access,
runtime stat (nodes, but cluster)" line.  Sources the row does not name but
the chapter needs, all read: - `yt-cluster/ytctl/src/tui/ui/monitoring.rs`
(555 lines) - the dashboard as it actually exists, including three render
tests. - `yt-cluster/ytctl/src/tui/ui/monitoring_cov_test.rs`,
`ytctl/src/tui/db.rs` (`HealthLevel`, `NodeHealth`, `HealthHistory`,
`ReconStatus`, `probe_node`), `ytctl/src/tui/monitor_sampler.rs`,
`ytctl/src/tui/app.rs` (the Tick arm, `probe_node_status`),
`ytctl/src/tui/mod.rs`, `ytctl/src/tui/ui/status_bar.rs`,
`ytctl/src/tui/ui/node_info.rs`. - `yt-cluster/ytserv/src/state/stat.rs` (the
`yt_info('E')` rows: `state`, `term`, `self`, `leader`, `addr`, `recon*`,
`health*`, `alerts`/`alert.*`, `data_version.*`), `ytserv/src/state/health.rs`
(516 lines, 7 tests), `ytserv/src/state/alert.rs`. -
`yt-cluster/ytcluster-types/src/lib.rs` - `ConfigModule::DetailInfo = b'E'`,
which is the letter the dashboard's reads use. -
`ytcluster_ui/src/api/{mod,health,cluster,sampler,yt_info}.rs` (1,329 lines
with tests), `ytcluster_ui/web/src/api.ts`, `web/src/views/`. -
`yt-cluster-lite/tests/topology/85_alert.sh` (204 lines) - the one live test that
reaches this chapter's material.  Four corrections the chapter must carry
rather than repeat: 1. **`vue-plan.md` is stale on the API.** It records
`/api/v1` as declared-but-not-mounted, GET with PostgreSQL URLs in the query
string, and fault F7 open. The tree disagrees: `src/api/mod.rs` says "Mounted
by src/ytc/mod.rs `app`", all three routes are POST, and the body carries a
cluster id while the URL is resolved server-side. F7 is closed; the plan
document was not updated. Its line counts (545 total; `mod.rs` 140) are also
stale against 1,329. 2. **`health.md` §4.1 says the ring default is 40 samples
(10 min at 15 s); §4 says 60.** The code settles it: `HISTORY_MAX = 60`,
documented as 15 min of trend. Cite the constant, not §4.1. 3. **`alerts.md`
lists five sources (recon, health, config, meter, apply); `alert.rs` has six**
- `Source::Split`, split-brain, a term two leaders issued subterms of at once.
4. **`ytcluster_ui/README.md`'s top section is older than the rest of the
file**: its "basic data concept" cons ("no group access, no admin - user
access") are contradicted further down by the `--sso` group rules and by
`UserClusterGroup` in `src/api/mod.rs`. Not this chapter's subject, but do not
quote the cons as current.  Status tags this chapter will need: **shipped and
unit/render-tested** (the TUI dashboard, the health monitor, the `yt_info`
rows, the yui JSON API); **tested live** (the blocked row, its alert, and
SQLSTATE 55000, via `85_alert.sh`); **shipped, default off** (`health_rank`,
`health_party_order`, `health_proactive_failover`); **shipped, read by
nothing** (`health.rank`, the `alerts`/`alert.*` rows); **not built** (the web
dashboard screens, the `Ps.class` wire flag, every alert channel, history
persistence); **measured** - nothing.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Всё на панели приходит из трёх запросов
2. Каждый узел говорит за себя, а не через тот узел, к которому вы подключены
3. Один цвет на узел: худшее из состояния и здоровья
4. Таблица узлов: восемь колонок и свой терм у каждого
5. «ok» от выключенного монитора не значит ничего
6. Одиннадцать метрик, их наклон и время до порога
7. Отставание - это пропущенные субтермы, а заблокированная строка - это отказ
8. Панель сверки различает «нет», «выключено» и «работает» - и говорит об
   одном узле
9. Списков оповещений два, и панель читает короткий
10. Ранг считается, публикуется и никем не читается
11. Собственный сбор метрик идёт на любом экране, опрос здоровья - только на
    этом
12. Веб-панель: API смонтирован, экраны не нарисованы
13. Доставка оповещений спроектирована, но не построена
14. Где довод не работает
15. Что дальше
