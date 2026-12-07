# 04-the-monitoring-api - three POST routes, what they ask a node, and what they answer

**Class: Verified** - the test lines below are suites S6 (a one-node stub
and a node that does not answer, 2026-12-06 23:52 UTC) and S13 (three live
`dbinvent/yt` 1.21.11 nodes on PostgreSQL 18, 23:58 UTC) in the lab run of
`yui`'s suites, read in `target/suites/s6.log` and `s13.log` under the
`yui` tree on lab3. The tree run was `8a808fd` with uncommitted changes,
committed as `263e232`; the published 0.4.1 (`f1f521f`) differs from it
only in a workflow file. The SQL is quoted from `src/api/sampler.rs` at
`f1f521f`. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s6 s13` on the lab's
docker host.

**Chapter:** 5.04, *The dashboard*
**Supports:** the sections *One node's report, read from the node itself*,
*Samples and activity, every node at once* and *Access, and what the API
will not take*.

## What it shows

The three requests, each a POST with a JSON body, so no id and no URL is
in a URI:

```
POST /api/v1/node/health        {"cid": "<cluster id>", "node": "<node id>"}
POST /api/v1/cluster/sample     {"cid": "<cluster id>"}
POST /api/v1/cluster/activity   {"cid": "<cluster id>"}
```

What the suites assert of the answers:

| route | answer |
|---|---|
| `node/health`, a live node (S13 `b1`) | `pg_ok: true`, `pg_version` containing `18`, `report` an object, and no `:postgres@` anywhere in the text |
| `node/health`, a node that does not answer (S6 `a2`) | status 200, `pg_ok: false`, a non-empty `error`, no password |
| `cluster/sample` (S6 `b1`, S13 `b2`) | `at` a number; `nodes` one entry per node of the cluster, each with its `index` in order; on live nodes `ok: true`, `xacts > 0`, `total > 0` |
| `cluster/activity` (S13 `b2`) | `nodes` one entry per node with `ok` and `total`; `longest` an array |

What `cluster/sample` sends to each node, once:

```sql
SELECT (SELECT coalesce(sum(xact_commit + xact_rollback), 0)::bigint FROM pg_stat_database),
       count(*) FILTER (WHERE state = 'active')::int,
       count(*) FILTER (WHERE state = 'idle')::int,
       count(*) FILTER (WHERE state LIKE 'idle in transaction%')::int,
       count(*) FILTER (WHERE state = 'active' AND wait_event IS NOT NULL)::int,
       count(*)::int
  FROM pg_stat_activity
 WHERE backend_type = 'client backend' AND pid <> pg_backend_pid()
```

and what `cluster/activity` sends:

```sql
SELECT pid, coalesce(usename::text, ''), coalesce(datname::text, ''), coalesce(state, ''),
       ..., coalesce(extract(epoch FROM now() - query_start)::bigint, 0),
       coalesce(extract(epoch FROM now() - xact_start)::bigint, 0),
       left(coalesce(query, ''), 2000)
  FROM pg_stat_activity
 WHERE backend_type = 'client backend' AND pid <> pg_backend_pid() LIMIT 2000
```

(one column cut where marked). The server, not the node, then counts the
sessions by state, takes the twenty longest statements over every node,
replaces each quoted literal with `'?'` and cuts the text to 200
characters.

## The run

```
running 9 tests
test a1_the_health_of_a_node_that_answers ... ok
test a2_the_health_of_a_node_that_does_not_answer ... ok
test b1_a_sample_reads_every_node_in_its_place ... ok
test b2_activity_reads_every_nodes_sessions ... ok
test c1_post_only ... ok
test c2_a_login_is_needed ... ok
test c3_an_unknown_cluster_or_node_is_404 ... ok
test c4_a_cluster_the_user_may_not_read_is_403 ... ok
test c5_a_body_that_is_not_the_shape_is_refused ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.05s
```

```
running 7 tests
test a1_init_finds_the_three_nodes ... ok
test a2_each_node_is_read_from_itself ... ok
test a3_the_tree_has_one_self_node_every_node_connected ... ok
test a4_every_nodes_config_and_info_read ... ok
test b1_every_nodes_health_with_its_report ... ok
test b2_the_sample_and_the_activity_of_live_nodes ... ok
test c1_the_runtime_tab_shows_the_three_nodes ... ok

test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.43s
```

S6 first, S13 second; S13's fixture line is cut.

## What to look for

- **Down is an answer.** A node that does not answer is a 200 with
  `pg_ok: false`, not an error of the route (S6 `a2`).
- **In its place.** The sample keeps every node at its index, so a failed
  node does not shift the others (S6 `b1`).
- **A counter, not a rate.** `xacts` is the server's running total; a rate
  is two samples apart, and the caller does that arithmetic.

## What it cannot show

- **The report's grades on a live node.** S13 `b1` checks that the report
  is there, not which levels it carries; the grading is the next example.
- **A screen.** No routed page calls these routes.
- **The 64-node limit.** No test makes a cluster that large.

## Source

`tests/api_v1_test.rs`, `tests/monitor_test.rs`, `tests/suites/s6.sh`,
`tests/suites/s13.sh`; `src/api/mod.rs`, `src/api/health.rs`,
`src/api/sampler.rs` (`SAMPLE_SQL`, `ACTIVITY_SQL`) - `yui`, MIT, at
`f1f521f`; the lab run's `target/suites/s6.log` and `s13.log`.
