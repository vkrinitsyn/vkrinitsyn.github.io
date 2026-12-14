---
published: false
---

# 4.11 ClickHouse: queues, and the shadow cluster - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2; crates.io lists
0.25.2 with the `clickhouse` feature, checked 2026-12-04): `etcd/clickhouse.md`
in full, `etcd/src/clickhouse.rs` in full, `etcd/Cargo.toml` `[features]`.
Cluster side, public: `yt-cluster-lite/tests/topology/94_clickhouse.sh` in full,
`topology/env.sh` `wait_writable`, `pipeline/README.md` in full,
`vkrinitsyn.github.io/yt/pillars.md` pillar 17. Internal, for mechanism
only (`yt-cluster` at deb version 1.21.11): `ytserv/src/state/clickhouse.rs`
in full and `clickhouse_test.rs` lines 100-227, `ytserv/src/rmc.rs` (the
`clickhouse*` fields, defaults, `CH_CONFIG_NAMES_LIST`, the scope table lines
1330-1378, lines 2301-2303), `ytserv/src/state/mod.rs` lines 2820-2860 and
3340-3412, `ytserv/src/state/rppd_etcd.rs` lines 1-45,
`ytserv/src/state/url_secret.rs` lines 1-20 and 125-170,
`ytserv/src/state/features.rs` (grep), `ytserv/src/state/stat.rs` lines
60-95, `ytserv/src/ch_cluster.rs` in full, `ytserv/Cargo.toml` features and
bins, `ytctl/src/actions/clickhouse.rs` lines 1-330, `ytctl/src/consts.rs`
(grep), `clickhouse-cluster.md` in full, `llm/agent.md` lines 161-199 (grep),
`topology-long.md` lines 185-200, `combined-config.md` (grep).
`yt-cluster/secrets.md` and `resilience.md` F4 were not used: the current
behaviour they describe was read from code instead.

Runs read:

- `etcds` e2e run 47381468400, 2026-12-04, commit `9cffb8e`,
  `cargo test --all-features --no-fail-fast`
  (`gh run view 47381468400 -R vkrinitsyn/etcd --log`, lines 1576-1594):
  `clickhouse::tests::*` 9 and `clickhouse::queue_tests::*` 6, each `ok`.
- Nightly `20261204-175924`, `20261204-080407`, `20261204-050027`, suite
  `topology-py` (`yt-cluster-lite/tests/nightly/logs/<run>/topology-py.log`,
  lines 294-314, 294-314, 464-484): `94_clickhouse.sh` "11 passed, 0
  failed", PASS; "all 3 committed rows reached ClickHouse (4)" in each;
  ClickHouse 24.8.14.39.
- Nightly `20261204-050027`, suite `unit` (`.../unit.log`): ytserv
  `state::clickhouse::tests::*` 13 `ok` and `ch_live_insert_round_trip`
  ignored (lines 4081-4719); `ch_cluster::tests::*` 5 `ok` (1329-1357);
  `state::url_secret::tests::*` 4 `ok` (19265-19268);
  `state::features::tests::clickhouse_is_the_sink_or_a_served_etcds_queue`
  (9582); `yt_config::tests::a_value_update_without_its_id_is_a_config_change`
  (61843); ytctl `actions::clickhouse::*` 11 `ok` (641-652).
- Nightly `deps` suite: builds `etcd` with default features; the
  `clickhouse` feature is not default, so the `etcds` ClickHouse tests are
  not in it - the tested tag for them rests on run 47381468400 only.
- `pipeline/etcd_ch_queue_test.py`: no log; its 200 of 200 is the README's.

External, fetched 2026-12-04, ClickHouse's own docs: clickhouse.com/docs
interfaces/http, interfaces/formats/JSONEachRow,
best-practices/selecting-an-insert-strategy,
operations/configuration-files, engines/table-engines/special/distributed,
engines/table-engines/mergetree-family/replacingmergetree. The format
settings page (operations/settings/formats) returned no setting text; the
missing-column default is therefore the `etcds` guide's, asserted.

Where the outline disagreed with the source, or was changed:

- Outline 1: added that the on-commit sink exists only in `ytserv-all`
  (`ytserv/Cargo.toml` bins; `state/mod.rs` `cfg(all(rppd, clickhouse))`;
  `features.rs` comment "the on-commit sink (ytserv-all)").
- Outline 2: the 200 of 200 result is cited as asserted; "missing column
  takes its default" is not in the ClickHouse page read, asserted from the
  guide.
- Outline 3: added the YT Cluster hand-off (URL only with
  `serve_clickhouse`, password from the store) and the derived consequence
  that turning `serve_clickhouse` off does not stop the queue until restart.
- Outline 5: the source differs - there are two bounds, the mpsc channel
  (drops the NEW row on `try_send` failure) and `Held` (evicts the oldest);
  together up to 2x `clickhouse_queue`. `resilience.md` F4 history dropped.
- Outline 6: the outline (and the module's own comment on
  `CH_POST_TIMEOUT`) says a timed-out insert's rows are lost; the code
  returns `PostErr::again` and holds them, and
  `post_gives_up_on_a_clickhouse_that_never_answers` asserts `e.retry`. The
  chapter follows the code and notes the comment. "Nothing held across a
  config reload": the sink is built once in `StateMachine::new`
  (`state/mod.rs` comment "until a restart"), so no reload replaces it; the
  chapter says settings take effect at restart.
- Outline 7: added the nightly's four rows for three committed (the
  `wait_writable` probe's insert reached ClickHouse, its delete did not) as
  derived evidence of insert-only. `s3.md` not used.
- Outline 8: "at most ~5 times a second" qualified - true only for a table
  filling fewer than 1000 rows per 200 ms, and per target table. The
  rejected relay-folding proposal (internal deliberation) not reproduced;
  ClickHouse's async inserts cited from its docs instead. Added: the sink is
  built once at start.
- Outline 9: "since 2026-09-29 (ytserv 0.19, deb 0.16)" and the lab
  incident with `--` dropped (history); the `--` case kept as current
  refusal behaviour. Added the other refusal cases from `render`. Macros
  reload is asserted (ClickHouse docs name users and clusters only).
- Outline 10: retitled "What a synced `yt_config` requires"; each defect
  restated as the current requirement and how it is kept; "fixed in ytserv
  0.19.4" and the lab-node anecdote dropped (history, internal).
- Outline 11: `ytctl --clickhouse` also writes a `zookeeper.xml` node list
  (ensemble side left to the operator) and restarts ClickHouse when it
  rewrote it - added. Lab host names not named.
- Outline 12: retitled "Two secrets, and neither is a setting"; the history
  of the plain-text password (dates, finding IDs) dropped. The outline's
  "a retired node opens every `K` row for good" dropped: a security
  weakness, not published (R4). Added: the sink's `https://` support.
- Outline 13: `combined-config.md` §Tests not cited; the unit runs are
  named instead. `clickhouse_connect` PyPI-only kept.
- Outline 14: added the 500-vs-4xx gap (ClickHouse HTTP docs say errors
  return 500) and the HTTP 200 caveat.
- Outline 15: Part 3 ch. 13 hand-off dropped (column encryption is not
  this chapter's to open); 20/21 via the read-only user kept.

| Claim | Status |
|---|---|
| Three paths write ClickHouse: on-commit sink (ytserv), `ch:` queue (etcds), `CH` (rppd) | **shipped** - `94_clickhouse.sh` header table; `etcd/clickhouse.md` opening; `ytserv/src/state/clickhouse.rs` module doc |
| Sink and queue both POST `/?query=INSERT INTO <db>.<table> FORMAT JSONEachRow`, Host, Basic from userinfo | **tested** - `etcd/src/clickhouse.rs` `an_insert_posts_the_rows_as_json_each_row`, run 47381468400; ytserv `request_target_is_origin_form`, `batched_body_is_newline_delimited_objects`, nightly 20261204-050027 `unit` |
| ClickHouse: query in URL, data in POST body; port 8123 HTTP, 8443 HTTPS | **asserted** - clickhouse.com/docs/interfaces/http |
| Both use hyper directly because tonic already compiles it in | **shipped** - module docs of `etcd/src/clickhouse.rs`, `ytserv/src/state/clickhouse.rs`; `etcd/clickhouse.md` |
| The on-commit sink is in `ytserv-all` only; regular `ytserv` has the `ch:` queue | **shipped** - `ytserv/Cargo.toml` bins/features; `state/mod.rs` lines 3355-3378; `state/features.rs` line 257 |
| `on_commit_clickhouse` with no sink configured logs a warning, sends nothing | **shipped** - `ytserv/src/state/rppd_etcd.rs` `send_to` |
| A producer with an etcd client is the whole pipeline; no consumer, watcher, database; nothing acknowledges | **tested** - `etcd/clickhouse.md` opening, In short; `queue_tests::a_put_on_a_ch_queue_lands_in_its_table_and_leaves_the_queue`, run 47381468400 |
| Name forms `ch:`/`clickhouse:`, `db.table` wins, trimmed, backticks doubled, `ch:` alone ordinary, empty db = `default` | **tested** - `clickhouse.md` §The queue name is the target; `queue_name_selects_a_clickhouse_table`, `target_uses_the_configured_db_unless_the_name_carries_one`, `a_refused_batch_is_kept_and_retried_on_the_next_put`, run 47381468400 |
| Unknown fields skipped when `input_format_skip_unknown_fields` = 1 | **asserted** - clickhouse.com/docs/interfaces/formats/JSONEachRow |
| A missing column takes its default | **asserted** - `etcd/clickhouse.md` §The queue name is the target (not in the ClickHouse page read) |
| `clickhouse` feature off by default in etcds; on in ytserv's default build | **shipped** - `etcd/Cargo.toml`; `ytserv/Cargo.toml` `default`, `clickhouse = ["etcd/clickhouse"]` |
| etcds 0.25.2 published on crates.io with the feature | **shipped** - crates.io API, checked 2026-12-04 |
| `ch:` dispatcher = first producer's node; moves only when it goes away | **shipped** - `clickhouse.md` §Which node inserts |
| Settings read at every insert; set on every node that may dispatch | **shipped** - `clickhouse.md` §Configuration |
| Empty URL on reconfigure keeps the previous endpoint | **tested** - `clickhouse.md` §Configuration; `a_reconfigure_sets_the_endpoint_and_an_empty_one_keeps_it`, run 47381468400 |
| No URL: messages stay queued, warning per wake-up | **tested** - `clickhouse.md` §Configuration; `without_a_url_the_messages_wait`, run 47381468400 |
| YT Cluster hands etcds the URL only with `serve_clickhouse`, password from the store; needs etcd served | **shipped** - `state/mod.rs` lines 2823-2857; `state/url_secret.rs` `clickhouse_url`; `features.rs` line 257 |
| `serve_clickhouse` off keeps the `ch:` queue inserting until restart | **derived** - empty URL from `clickhouse_url_open` + `clickhouse.md` §Configuration |
| A batch is everything held, sent on each wake-up; 2xx removes; failure removes nothing; reason from body; fresh connection, no keep-alive | **tested** - `clickhouse.md` §How a batch goes out; `a_refused_batch_reports_status_and_reason`, run 47381468400 |
| 30 s limit on the queue's request after connecting | **shipped** - `etcd/src/clickhouse.rs` `CH_TIMEOUT` (wraps `send_request`) |
| Order oldest first; at least once; broadcast copies inserted by every configured node; memory only; no retry timer; one bad row blocks; no size limit | **shipped** - `clickhouse.md` §Delivery |
| Refused batch kept, resent oldest first with the next put | **tested** - `a_refused_batch_is_kept_and_retried_on_the_next_put`, run 47381468400 |
| Empty value never sent, never removed | **tested** - `an_empty_value_is_neither_sent_nor_dropped`, run 47381468400 |
| `input_format_allow_errors_num/ratio`; message id + `ReplacingMergeTree` | **shipped** - `clickhouse.md` §Delivery (advice) |
| ReplacingMergeTree dedups only in merges, at unknown time, no guarantee | **asserted** - clickhouse.com/docs ReplacingMergeTree |
| Sink hand-off is `try_send` on the loop that drives elections; dropping preferred to stalling | **shipped** - `ytserv/src/state/clickhouse.rs` `send_to_clickhouse` |
| Sink errors never fail a committed transaction | **shipped** - `send_to_clickhouse` doc |
| `clickhouse_queue` default 10,000 | **shipped** - `ytserv/src/rmc.rs` defaults |
| Channel full drops the new row; held full evicts the table's oldest, else the fullest table's | **tested** - `clickhouse.rs` `send_to_clickhouse`, `Held::push`; `held_rows_keep_their_order_and_their_cap`, nightly 20261204-050027 `unit` |
| Hand-off does not block the caller | **tested** - `batcher_groups_by_target_and_flushes_on_deadline`, nightly 20261204-050027 `unit` |
| Up to 2x `clickhouse_queue` rows in memory | **derived** - channel capacity and `Held` cap both `queue` in `ChBatcher::start` |
| `yt_info('E')` row `clickhouse` with the five counters | **shipped** - `clickhouse.rs` `info_value`; `state/stat.rs` line 85 |
| Retryable: connect/TLS/handshake failure, timeout, 5xx, 408, 429; 1 s doubling to 60 s; rows held in order | **tested** - `retryable`, `Retry`, `post_once`; `a_client_error_is_not_retried`, `a_failed_insert_is_tried_again_and_its_rows_arrive_in_order`, nightly 20261204-050027 `unit` |
| Other 4xx (400, 401, 403, 404, 413) not retried, counted lost | **tested** - `a_client_error_is_not_retried`, same run |
| Failure while the sink stops: lost | **shipped** - `ChBatcher::start` `e.retry && !closed` |
| Warning on first failure, debug on repeats, info on recovery | **shipped** - `Retry::failed`, `Retry::ok` |
| One insert 30 s connect-to-reply; a timeout is retried, not lost | **tested** - `CH_POST_TIMEOUT`, `post`; `post_gives_up_on_a_clickhouse_that_never_answers` (asserts `e.retry`), nightly 20261204-050027 `unit` |
| The constant's comment says timed-out rows are lost | **shipped** - `clickhouse.rs` doc on `CH_POST_TIMEOUT` (inconsistent with code) |
| Held rows lost when ytserv stops | **shipped** - `clickhouse.rs` module doc |
| DELETE and TRUNCATE not sent; UPDATE lands as a new row; removal is the table's TTL | **shipped** - `clickhouse.rs` module doc, `send_to_clickhouse` |
| JSON keys = PG column names, whole row from both entities, JSON not SQL values | **tested** - `row_json`, `to_json`; `values_are_json_not_sql`, nightly 20261204-050027 `unit` |
| Target `<clickhouse_db>.<table>`, empty = PG schema; database-scoped override, empty = schema | **tested** - `ChSink::target`; `rmc.rs` scope `("clickhouse_db", Database)`; `empty_db_mirrors_the_postgres_schema`, nightly 20261204-050027 `unit` |
| The sink issues no DDL; a missing/mismatched table is a 4xx | **shipped** - `94_clickhouse.sh` §The sink does not create the table; `retryable` |
| 94 counts 4 rows for 3 committed: the probe's insert reached ClickHouse, its delete did not | **derived** - `94_clickhouse.sh` step 3-4, `env.sh` `wait_writable`; topology-py logs of 20261204-175924, -080407, -050027 |
| Batch defaults 1000 rows / 200 ms, all three knobs Cluster scope | **shipped** - `rmc.rs` defaults, scope table line 1375 |
| One POST per target table, fresh connection; reason: connect + handshake per row | **shipped** - `ChBatcher::start` doc and loop |
| Sink built once at node start; its settings take effect at restart | **shipped** - `state/mod.rs` lines 3355-3378 in `StateMachine::new` ("until a restart"); `94_clickhouse.sh` step 3 restarts |
| The knobs appear in no prose document | **asserted** - outline's search of `yt-cluster/*.md`; not re-searched |
| Part per insert; batches >= 1,000, ideally 10,000-100,000; too many parts; async inserts | **asserted** - clickhouse.com/docs best-practices/selecting-an-insert-strategy |
| Fan-in: ~5 flushes/s per node for a quiet table, 1000 nodes ~5000 inserts/s | **derived** - `topology-long.md` §ClickHouse arithmetic, qualified by `ChBatcher::start` |
| No measurement of sink throughput, latency or part count | **asserted** - absence across sources read |
| ClickHouse clusters only in server config, `<remote_servers>` | **asserted** - clickhouse.com/docs Distributed |
| `clickhouse_cluster` C row verbatim, secret in K `clickhouse.cluster_secret`, file default path, 0640, config.d link, `yt_info('E')` outcomes | **tested** - `clickhouse-cluster.md` §What is where; `ch_cluster.rs`; `rmc.rs` defaults; `the_file_is_written_when_it_changes`, nightly 20261204-050027 `unit` |
| Applied at start and on change of the row, the file setting or the K row | **shipped** - `ch_cluster.rs` `apply` doc; `clickhouse-cluster.md` |
| Refusal cases (root, no remote_servers, no cluster, no secret, not well-formed incl. `--`); last good file stays | **tested** - `ch_cluster.rs` `render`, `apply`; `a_broken_row_is_refused`, nightly 20261204-050027 `unit` |
| Secret filled, inline secret kept; macros from first matching shard by address or host name; own macros respected | **tested** - `the_secret_is_filled_and_the_macros_are_this_nodes`, `a_node_in_no_shard_gets_no_macros_and_the_xml_s_own_are_kept`, same run |
| Written only on change, temp file + rename, text kept byte for byte | **tested** - `the_file_is_written_when_it_changes`, `the_secret_is_filled...`, same run |
| Distributed secret: inter-server per-cluster, validated on shards, none = no auth | **asserted** - clickhouse.com/docs Distributed |
| ClickHouse reloads users and clusters without restart; config.d merged | **asserted** - clickhouse.com/docs configuration-files |
| ClickHouse reloads macros too | **asserted** - `clickhouse-cluster.md`, `ch_cluster.rs` doc only |
| keeper/zookeeper/listen stay per-node files | **shipped** - `clickhouse-cluster.md` §What a node does with the row |
| Edit on the leader; follower refuses with the quoted message | **shipped** - `clickhouse-cluster.md` §Editing it |
| yt_config synced by trigger + A row, `ytctl --config-trigger`, off by default | **tested** - `clickhouse-cluster.md` §yt_config synced; `actions::config_trigger::tests::*`, nightly 20261204-050027 `unit` (installs only) |
| Runtime rows local via `session_replication_role = replica`; recon filter; UPDATE completed with name/module; apply takes effect; multi-row arrives whole; same ids + sequence ranges | **shipped** - `clickhouse-cluster.md` §yt_config synced |
| UPDATE without id is a config change | **tested** - `yt_config::tests::a_value_update_without_its_id_is_a_config_change`, nightly 20261204-050027 `unit` |
| A mirrored table has no per-node rows | **shipped** - `clickhouse-cluster.md` §yt_config synced |
| Pillar 17: one command sets up ClickHouse as a shadow cluster | **asserted** - `yt/pillars.md` pillar 17 (a claim; see the next rows) |
| `ytctl --clickhouse`: signed arch-pinned repo, `CLICKHOUSE_SKIP_USER_SETUP`, service started, zookeeper node list, link + empty drop-in, no reinstall, files kept unless forced, not purged | **tested** - `ytctl/src/actions/clickhouse.rs`; `actions::clickhouse::*` 11 tests, nightly 20261204-050027 `unit` (as code; no host install read) |
| Lab: cluster `yt`, 3 shards, embedded Keeper, `_local` MergeTree + Distributed by hash of sorting key, writers keep names, read-only user, fan-out | **asserted** - `llm/agent.md` §ClickHouse on the lab |
| No source shows one command producing a sharded replicated ClickHouse | **derived** - `ytctl` action vs `clickhouse-cluster.md` per-node files |
| K row `clickhouse`: JSON encrypted with the app key, also holds llm2's read-only user | **shipped** - `clickhouse-cluster.md`; `llm/agent.md` K table |
| Password in `clickhouse_url` refused where used, logged, alert once; `clickhouse_password_secret` filled in memory | **tested** - `state/url_secret.rs`; `url_secret::tests::*` 4 tests, nightly 20261204-050027 `unit` |
| rppd gets the URL without a password | **shipped** - `url_secret.rs` doc; `rmc.rs` lines 2301-2303 |
| etcds: host and port only, plain HTTP, userinfo -> Basic | **tested** - `clickhouse.md` §Configuration; `url_forms_and_basic_auth`, run 47381468400 |
| Sink accepts `https://`: TLS, system CA, host checked, 8443 default | **tested** - `ChSink::new`, `tls_connect`; `an_https_url_is_tls`, nightly 20261204-050027 `unit` (URL parsing; no TLS connection run) |
| 94 is a smoke test, 3 rows + `CH` | **tested** - `94_clickhouse.sh` header; topology-py runs above, 11/0 |
| 200 of 200 through a `ch:` queue | **asserted** - `pipeline/README.md` §Direct route |
| `clickhouse_connect` PyPI-only; installed by pip3 in the test; `CH` optional | **shipped** - `94_clickhouse.sh` header and step 5 |
| Nightly `deps` does not run the etcds ClickHouse tests | **derived** - `deps` builds default features; `etcd/Cargo.toml` `default = []` |
| ClickHouse HTTP errors return 500 with the reason in the body; 200 does not guarantee success | **asserted** - clickhouse.com/docs/interfaces/http |
| A malformed row as a 500 would be retried by the sink until evicted | **derived** - `retryable` + ClickHouse HTTP docs; no run read shows the actual status |
| A retried sink insert whose answer was lost lands twice | **derived** - timeout is `PostErr::again` |
| No reconciliation, staleness bound or schema-drift story | **asserted** - absence across sources read |
