---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "04"
order: 504
title: "The dashboard"
permalink: /cap/5/04-the-dashboard/
---

# 04. The dashboard

> A dashboard has one job: let an operator see, in the time it takes to look,
> which node needs them. In `yui` that job is split in two. A JSON API reads
> each node's own report and its sessions and grades them, and a page shows a
> cluster's nodes as connected or not. The grading is done and tested; the
> page that would show it is in the tree and not on a route. This chapter
> describes both halves as they are - what the cluster page shows, what the
> three monitoring routes return and how a node's report becomes one of five
> levels - and says plainly which numbers no screen draws yet. The reader
> should finish able to call the monitoring API, read its answer, and know
> what the browser does and does not tell them.

## Two halves: a page and an API

What `yui` has of a dashboard:

| part | state | what it reads |
|---|---|---|
| the cluster page's **Runtime state** tab | routed, shown | `yui`'s own connections to each node, and the extension's version |
| `POST /api/v1/node/health` | mounted | one node's `yt_info('e')` and `yt_info('t')`, graded |
| `POST /api/v1/cluster/sample` | mounted | every node's transaction counter and sessions by state |
| `POST /api/v1/cluster/activity` | mounted | every node's sessions, and the longest statements over all of them |
| a Monitor view over sample and activity | in the tree, no route | - |

The routed page and the API do not meet: no routed page calls `/api/v1`. The
grading below reaches an operator today only through the API. **Shipped**
for the page and the routes; **derived** from `web/src/router.ts` and
`web/src/api.ts` that nothing routed calls them.

## What the cluster page shows

The cluster page has two tabs. **Node data** is the nodes as configured - name,
id, host, SSH port and its pinned host-key fingerprint, the `ytserv` port, the
PostgreSQL URL - with every secret replaced by `*****` before it leaves the
server. **Runtime state** is one card per node:

- the PostgreSQL client: connected, or the error of the last attempt;
- the extension's version and its trigger's, from `yt_info('t')`, or the error
  `yt_info()` gave;
- for every node but the one `yui` runs beside, the SSH client: connected or
  its error;
- a mark on the node `yui` runs beside;
- a line of statistics: average, median and count.

The cards are built from three reads - `/c/stat/{cid}` for the configured
nodes, `/c/cfg/{cid}` for the clients' state, `/c/tree/{cid}` for the versions
- and the second has no node id, so its entries are matched to the nodes by
position. Without the third, the cards still show, without versions.
**Tested**: S13 `c1_the_runtime_tab_shows_the_three_nodes` on three live
nodes, and S9 `a2` against the stub.

Two things on that card read better than they are. The statistics line is
meant to carry a node's load, read over SSH and over SQL, and both readers are
switched off in the code - one inside a comment, the other marked not called -
so every card shows a count of zero, always. **Derived** from
`src/ytc/node.rs` (`ssh_stat_call`, `pg_stat_call`). And "connected" is the
state of `yui`'s pool, not a probe: a background task walks every node and
reconnects what needs it, then sleeps for 1000 seconds, so a node that went
away since the last pass can still read as connected. **Derived** from
`node_api.rs` `worker`.

The page shows no health, no state in the cluster, no term and no alert. Those
are in the API.

<figure>
<img src="/cap/img/p5-04-runtime-card.svg" alt="a wireframe of the Runtime state tab with two node cards - PostgreSQL client, versions, SSH client, a statistics line - beside the three reads that fill it and two warn notes on the statistics line and on connected">
<figcaption><b>Figure 5.04.1.</b>
The Runtime state tab as `ClusterView.vue` lays it out at `f1f521f`, with
the English strings of the application and placeholder values; the three
reads that fill it; and what its statistics line and its "connected" carry.
A wireframe derived from the code, not a screenshot.
</figcaption>
</figure>

## One node's report, read from the node itself

`POST /api/v1/node/health` takes `{"cid": ..., "node": ...}`. The server finds
the node's PostgreSQL URL in its own configuration - the browser never sends
or sees one - and probes it: connect within 2 s, the whole probe within 3 s,
so one dead node cannot hold a page. It reads the server's version, then
`yt_info('e')` and `yt_info('t')`, and answers:

| field | meaning |
|---|---|
| `node` | `host:port` from the URL; never the user, password or database |
| `pg_ok`, `pg_version`, `error` | did PostgreSQL answer, and if not, why |
| `report` | the node's own report; `null` when PostgreSQL answers and `yt_info('e')` does not - no extension, or `ytserv` down |

A node that does not answer is still a 200, with `pg_ok: false`: its being
down is the answer, not an error of the route. **Tested**: S6
`a2_the_health_of_a_node_that_does_not_answer` and `a1`, and S13
`b1_every_nodes_health_with_its_report` on three live nodes.

*Example: `ex/p5/04-the-monitoring-api/`.*

The report carries what the node says of itself: its id and its leader's,
whether it is the leader, its state with how long it has been in it, its term,
a joining node's fill, `ytserv`'s build and uptime, the health monitor's line
and its alerts one per line, the last sample of its metrics, what makes it
less suitable to lead, the monitor's ring of samples, its features, and the
address its peers reach it at. Each node is probed on its own URL, so each
speaks for itself: the leader's view of a follower is not what is shown.

## Five levels, and where Unknown sits

The route grades the report three ways, on one ladder whose order is the
design decision of the whole screen:

```
Ok  <  Info  <  Unknown  <  Warn  <  Crit
```

- **`state_level`** - the node's state in the cluster. `Leader` and `Good` are
  Ok; `Spare`, `GoodCandidate` and `Paused` are Info, on their way; `Off`,
  `Conflict`, `Collision` and `Unconfirmed` are Warn; anything else is
  Unknown.
- **`level`** - the health monitor's class, the first word of its line: `ok`,
  `info`, `warn` or `crit`. A line that ends `(mon off)` is Unknown whatever
  its first word, because a monitor that is off says `ok` having sampled
  nothing.
- **`attention`** - the worse of the two: what the operator needs to look at.

Unknown sits between Info and Warn on purpose: a node that does not report is
worse than one that is joining and better than one that is failing. The order
is the declaration order of the type, so `max` is the whole rule. **Shipped**;
the grading's own unit tests are in the tree, and the live probe that feeds
it - each of three nodes answering with its report - is **tested** by S13
`b1`, which checks that the report is there, not which level it grades to.

The ladder and the parsing are `ytctl`'s, copied into `src/api/yt_info.rs`
so that the terminal console and `yui` grade a node the same way.

*Example: `ex/p5/04-a-report-graded/`.*

<figure>
<img src="/cap/img/p5-04-five-levels.svg" alt="the five levels as a rising ladder, Ok, Info, Unknown, Warn, Crit, with the node states placed above it, the health monitor's words below it, and attention as the larger of the two">
<figcaption><b>Figure 5.04.2.</b>
The ladder with both readings placed on it: the node's states above, the
health monitor's first word below, and `attention` beside it with three
cases from the grading's unit test.
</figcaption>
</figure>

## Samples and activity, every node at once

The other two routes take `{"cid": ...}` and read every node of the cluster at
once, each read held to 5 s.

`cluster/sample` is one read per node: the server's `xact_commit` plus
`xact_rollback` from `pg_stat_database`, and its client sessions counted by
state - active, idle, idle in transaction, waiting, total - leaving out the
reading session itself. The transaction figure is a counter: a rate is the
difference between two samples over the time between them, and that
arithmetic is the caller's. A node that fails keeps its place in the answer,
with null counts and its error.

`cluster/activity` is the live view: each node's sessions by state with its
oldest open transaction, and the twenty longest-running statements across all
nodes, idle sessions left out. Each statement is shown with every quoted
literal replaced by `'?'` and cut to 200 characters, so a value in a query
does not leave the node through the page. **Tested**: S6
`b1_a_sample_reads_every_node_in_its_place`, `b2`, and S13
`b2_the_sample_and_the_activity_of_live_nodes`.

*Example: `ex/p5/04-the-monitoring-api/`.*

## Access, and what the API will not take

All three routes are POST with a JSON body, so a cluster's or a node's id
travels in the body and no PostgreSQL URL or password is ever part of a URI.
Each needs a signed-in user who may read the cluster: Root, or an Admin, Oper
or User listing it. A Guest and an unlisted user get 403; an unknown cluster
or node 404; a body that is not the shape 400; no configuration loaded 417. A
cluster of more than 64 nodes is refused with 400, not truncated - a
truncated dashboard would show a healthy subset. **Tested**: S6 `c1` to `c5`.

## The Monitor view that is not on a route

`web/src/views/MonitorView.vue` is a page over the sample and activity routes,
written for the route `clusters/:cid/monitor`, which the router does not
have. It would sample every 5 s, one request in flight, paused while the tab
is hidden; keep fifteen minutes of samples in the page's memory; draw one line
chart per measure with a series per node; read activity every 10 s and list
each node's sessions with those over 60 s first and marked; and keep a failed
node's older points while showing its error. **In the tree, not built into
the product.**

Read as it is, it has two things to fix before it is routed. It draws the
transaction counter as it comes, so its "Transactions" chart is a rising line
rather than a rate. And its chart titles are English literals, outside the six
languages the rest of the application checks at build. **Derived** from the
file.

## Where the argument fails

**The grading has no screen.** The levels, the term, the alerts and the
monitor's ring are computed and returned, and no routed page shows them. An
operator who opens `yui` today sees connections and versions.

**The card's statistics are always zero.** The readers that would fill them
are disabled.

**"Connected" is old news.** It is the pool's state, refreshed by a task that
sleeps 1000 s between passes.

**Severity is a word.** The API returns `ok` to `crit`; how a page colours them
is not decided by any routed page.

**Each node grades itself.** A node's report is its own; a peer's view of it
is not read, and a node that cannot answer has no report at all - it is
`pg_ok: false`, which the ladder does not grade.

**Nothing is measured.** No source times a health probe, a sample of a
cluster, or the load the sampler puts on the nodes it reads.

## What follows

Chapter 05 is the other half of the cluster page: the configuration rows `yui`
reads and writes. Chapter 14 is where the Monitor view, and the routes still
without a screen, are listed with their state.

## Examples

One is **verified**: suites S6 and S13 as the lab run logged them, with
the SQL read from the published source. One is **illustrative**: the
grading's unit test, read with no output, because no run of it was read.
`ex/README.md` defines the classes.

- `ex/p5/04-the-monitoring-api/` - the three POST requests, what the suites
  assert of each answer on a stub, on a node that does not answer and on
  three live nodes, and the two statements the sampler sends to every node.
  It marks that no live grade is asserted and no screen calls the routes.
- `ex/p5/04-a-report-graded/` - a follower's report as the rows the node
  gives, the three levels read from it, and the other cases the test
  asserts: the leader, a node out of the cluster, one joining, a critical
  one, a monitor that is off and a node with no health line. It marks that
  the levels are the test's assertions, not a run's output.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `src/api/mod.rs` - the module doc, `PATHS`, `routes`, `MAX_NODES`,
  `check_node_count`, `node_label`, `level_name`, `ApiError`, the tests.
- `src/api/health.rs` - `NodeHealthView`, `HealthReport`, `History`,
  `node_health`.
- `src/api/yt_info.rs` - `HealthLevel`, `NodeHealth` (`monitor_off`,
  `level`, `state_level`, `attention`, `is_leader`, `history`),
  `HealthHistory`, `probe_node`, `pool_within`.
- `src/api/sampler.rs` and `src/api/cluster.rs` - the sample and activity
  reads, `mask_statement`, the 5 s limit, the twenty longest.
- `src/ytc/node.rs` - `NodeClient` (`ssh_stat`, `pg_stat`), `ssh_stat_call`
  (commented out), `pg_stat_call` (not called), `NodeTreeData`;
  `src/ytc/node_api.rs` - `worker`, `stat_nodes`, `tree_nodes`,
  `stat_cluster`; `src/ytc/config.rs` - `NodeConfig::screen`, `SCREENED`.
- `web/src/views/ClusterView.vue`, `web/src/types.ts`, `web/src/format.ts`,
  `web/src/router.ts`, `web/src/api.ts`; `web/src/views/MonitorView.vue`,
  `web/src/components/LineChart.vue`.
- `tests/SUITES.md` - S6, S9, S13; the lab run (`target/suites/s6.log`,
  `s9.log`, `s13.log`).

External: none.

<!-- nav -->
*[&larr; 5.03 The web UI, built in](03-the-web-ui-built-in.md) &middot; [up: Part 5](00-part.md) &middot; [5.05 Configuration as rows, edited safely &rarr;](05-configuration-as-rows-edited-safely.md)*
<!-- /nav -->
