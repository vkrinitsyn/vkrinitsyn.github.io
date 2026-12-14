---
published: false
---

# 4.08 Key to queue to Python, with no SQL on the way - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2) and `rppd` commit
`6f4e781` (`rppd` 0.2.23). Runs read: `etcds` CI `e2e` run 47381468400,
2026-12-04 (`gh run view 47381468400 -R vkrinitsyn/etcd --log`: `cargo test
--all-features`, `route::tests::the_cost_model_holds ... ok`, lib tests 273
passed, 0 failed); nightly `20261204-175924`, suite `topology-py`
(`yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`: 92d D1-D4
10 passed, 0 failed; 91_otel O1-O6 13 passed; suite 347 passed, 0 failed).
Recorded results in `pipeline/README.md`, `cluster-test1.md` and
`cluster-test3.md` are documents, not logs: tagged **asserted**.

Where the outline disagrees with the source, the source was followed:
`peer_request` (`etcd/src/peer.rs`) clones the client and releases both locks
before the call, so concurrent messages to one peer do not serialize on
`kv_client` (the outline and `queue-p2p-route.md` §Phase 4 say they do); a
wake-up is never dropped (every wake walks the backlog), so section 9 is about
a message no walk could place, not a missed wake-up; `cluster_complete` at
`nodes=half` is 4.10 ms, not 2.10; a queue call is handed `TRIG` = 4 and
`TABLE` as well as `KEY`/`VALUE`; and `rppd`'s receive path runs up to three
statements (`cadence_seen`, the `rppd_function_log` insert and update), which
the outline does not list.

| Claim | Status |
|---|---|
| Pillar 13 text, quoted | **shipped** - `vkrinitsyn.github.io/yt/pillars.md` item 13 |
| Ch. 01 deferred the argument here "measured rather than asserted" | **shipped** - `cap/p4/01-the-glue-moved-into-the-database.md` lines 221-224 |
| A `rppd_function` row with a `/q/` `schema_table` makes `rppd` watch `/q/<name>/consumer/<uuid>` through in-process `new_watcher` | **shipped** - `rppd/rppd/src/rd_etcd.rs` `watch_merge`; `etcd/agent.md` §Embedding it, §In YT Cluster (rppd) |
| `new_watcher` is the gRPC Watch protocol served in-process on channels | **shipped** - `etcd/agent.md` §Embedding it |
| A node with `consume` off opens no watcher | **shipped** - `rppd/rppd/src/arg_config.rs` `consume`; `rd_etcd.rs` `watch_merge` |
| The PUT event becomes a key/value message on an in-memory channel; the message is matched, prepared, queued, run, acknowledged | **shipped** - `rd_etcd.rs` `consume`; `rd_rpc.rs` `message`; `rd_config.rs` `prepare`, `queueing`, executor; `rd_breaker.rs` `ack` |
| Queue call globals: `KEY` the delivered key, `VALUE` bytes, `TABLE` the queue path, `TRIG` 4 (`dual`, "from etcd message") | **shipped** - `rd_rpc.rs` (`KEY` column, `DbAction::Dual`); `py.rs` invoke; `rppd-common/protos/rppc.proto` `DbAction`; `rppd/test_fn_etcd.py` |
| With a database tag, queues are `/q/<tag>/<name>`; functions name `/q/<name>`; `KEY` keeps the delivered key | **shipped** - `rppd/rppd/src/arg_config.rs` `db_tag`, `qkey`, `unqkey`; `rd_rpc.rs` comment |
| Acknowledgement after the call, after the last retry or the dead-letter put | **shipped** - `rd_breaker.rs` module doc and `ack`; `rd_config.rs` comment "acknowledged once the event is done with" |
| Pipeline chain: on-commit `fn1` puts `/q/analytics/producer/<id>`, the queue fires `fn2`, which writes to ClickHouse | **shipped** - `yt-cluster-lite/tests/pipeline/README.md` (diagram), `fn1_src_to_queue.py`, `fn2_queue_to_clickhouse.py` |
| Store memory only, nothing on disk, storage settings ignored | **shipped** - `etcd/agent.md` §What it is (ch. 01 carries it) |
| A put is forwarded at most once to the dispatcher; no parse, WAL, fsync or commit on the queue path | **shipped** - `etcd/agent.md` §Queues; `etcd/queue.md` §In detail ("0-1 network synch calls, no locks") |
| `rppd` updates `rppd_cron.last_seen` at most every 5 s per queue, inline before queueing; changes a row only for a cadence-watched queue | **derived** - `rppd/rppd/src/cadence.rs` `cadence_seen`, `PERSIST_SEEN_SEC`, `SEEN_SQL`; called in `rd_rpc.rs` `message` |
| Where `rppd_cron` is synced, a changed row is a write to a synced table | **derived** - from `SEEN_SQL` and ch. 05 (`rppd/README.md` cadence sync requirement) |
| With `fn_logging` on, an insert into `rppd_function_log` before the call and an update with `took_ms` after; off, a UUID in memory | **derived** - `rd_config.rs` `prepare` (`rn.save` = `fn_logging`); `rd_fn.rs` `update`, `RpFnId::fromf` |
| Pipeline functions set `fn_logging` on; the nightly shaper check sets it off | **shipped** - `pipeline/02_register.sh` (quoted in ch. 02); `topology/92d_rppd_shaper.sh` `FN_SQL` |
| A cold context opens a database connection before the first line | **derived** - executor in `rd_config.rs` (`pop_context`, `new_context`); ch. 03 context lifetime |
| Route cost 2(N-1) / 4 / 2 / 0 peer calls per round trip | **tested** - `etcd/queue-p2p-route.md` §Cost model; `route::tests::the_cost_model_holds`, run 47381468400 |
| Nothing measures the time of a peer call for a queue message | **derived** - absence across `etcd` docs and tests, `yt-cluster-lite/tests` files read |
| Consumer claim at first watch, takes over from a dispatcher hosting none | **tested** - ch. 07 (`a_consumer_claim_outranks_a_producer_claim`, run 47381468400) |
| The dispatch loop offers a message to local consumers first, unicasts to another node only when none accepts | **shipped** - `etcd/agent.md` §Queues; `etcd/queue-p2p-route.md` §As built (Phase 2 row) |
| The embedded executor runs a call on the receiving node: node ranking compiled out with `lib-embedded`, which `ytserv` uses | **derived** - `rppd/rppd/src/rd_monitor.rs` `ClusterStat::apply` (`cfg(not(feature = "lib-embedded"))`), `pick_node`; `rd_config.rs` `queueing`; `ytserv` Cargo features (internal) |
| Acknowledgement is an in-process `delete_range` | **shipped** - `rd_etcd.rs` `aks` |
| `ETCD` in Python is an `etcd3` client on the node's host and port | **shipped** - `rppd/rppd/src/py.rs` (etcd3 `client(host, port)`); ch. 03 |
| While the dispatcher's `rppd` accepts, a queue's calls run on the dispatcher's node; it accepts while its channels have room | **derived** - dispatch order (`etcd/agent.md` §Queues) and `rd_etcd.rs` channels (100) and `kv_sender` (`max_queue_size`); no source or test |
| cluster-test3 conditions: 3 nodes, write-only c=1, RTT 0.75 ms, leader local, i5-4670 `peak_tflops = 0.2176`, `wal=half` inert | **asserted** - `yt-cluster-lite/tests/cluster-test3.md` §Thesis, §Findings 1; PLAN R3 rig |
| 4.410 / 2.577 / 18.257 ms per transaction | **asserted** - `cluster-test3.md` §Baseline, §Results (recorded 2026-09-14) |
| `cluster_save` 0.16 vs 3.26 ms; prepare 3.62, complete 4.10 at `nodes=half` | **asserted** - `cluster-test3.md` §Where the time goes |
| Check-in 2.5 / 0.65 / 0.12-0.27 ms | **asserted** - `cluster-test3.md` §Where the time goes (three ways of paying) |
| The queue provides none of what the cluster commit buys | **shipped** - ch. 01 contracts table; `etcd/agent.md` §What it is |
| Design note: half wire, half gRPC/HTTP2 and scheduling, protobuf a rounding error | **asserted** - `etcd/queue-p2p-route.md` §Phase 4 (no figures) |
| One cluster round trip: 0.76 wire, ~0.70 async stack, 0.0022 protobuf, 1.46 ms | **asserted** - `yt-cluster-lite/tests/cluster-test1.md` §Is the waste network, protobuf, or Rust async? (recorded 2026-09-13; Part 1 ch. 01 carries it) |
| A queue hop on the same lab plausibly costs about the same | **derived** - same transport class (tonic unary, `etcd/queue-p2p-route.md` §The middle leg is not a stream); unmeasured |
| `peer_request` clones the client, releases both locks before the call; concurrent messages are concurrent HTTP/2 streams; ordering from the index | **shipped** - `etcd/src/peer.rs` `peer_request` doc comment and `peer_request_outcome` |
| `PEER_RPC_TIMEOUT` 5 s | **shipped** - `etcd/src/peer.rs` |
| Persistent peer stream not built; no node opens a stream to a peer | **design** - `etcd/queue-p2p-route.md` §Where it stands, §Phase 4, §The middle leg is not a stream |
| `DISPATCH_TIMEOUT` 5 s, `REMOTE_DISPATCH_TIMEOUT` 2 s, `NOTIFY_TIMEOUT` 2 s, `queue_down_timeout` 300 s | **tested** - `etcd/src/queue.rs`, `etcd/src/srv/watch.rs`, `etcd/queue.md`; tests listed in ch. 07 status, run 47381468400 |
| `rppd` re-watches a cancelled watch on the same stream after a growing wait | **shipped** - `rd_etcd.rs` `consume` (`Again`, `next_watch_id`) |
| No bound, percentile or objective for a message's wait | **derived** - absence across `etcd/queue.md`, `agent.md`, `queue-p2p-route.md` |
| A wake walks the backlog; the loop looks again 1 s after a wake or delivery, doubling to 30 s | **shipped** - `etcd/src/queue.rs` `REDISPATCH`, `REDISPATCH_MAX`, look-again rule in the dispatch loop |
| A registration from another node or a peer back online does not wake the dispatcher; such a message waits up to 30 s | **shipped** - `etcd/src/queue.rs` `REDISPATCH` doc comment |
| Nothing records which case a message met | **derived** - no such counter or log named in the sources |
| Instruments: `took_ms`, `rppd.pp.duration`, `rppd.shaper.wait`, `took_ms_p50` | **shipped** - `rppd/rppd/src/metrics.rs` header table; `rd_fn.rs` `update`; `rppd/README.md` §Traffic shaper |
| `rppd.pp.duration` and `rppd.shaper.wait` exist only embedded, on the host's meter | **shipped** - `metrics.rs` module doc |
| The clock starts when the executor takes the call, context included, and excludes put, forward, dispatch, channel and topic queue | **derived** - `rd_config.rs` executor (`started = Instant::now()` before `pop_context`) |
| On-commit functions are spans in the commit's trace, checked nightly | **tested** - `topology/91_otel.sh` O5, O6, run `20261204-175924` |
| A queue-fired function starts with no parent trace: etcds' KeyValue carries no trace | **shipped** - `rd_etcd.rs` `consume` comment and empty `traceparent` |
| BENCH.md opens "A ToDo, not a result"; none of its matrix has been run | **shipped** - `yt-cluster-lite/tests/BENCH.md` line 3 |
| No document in `yt-cluster-lite/tests` times a put-to-call delivery | **derived** - absence across the files read (`BENCH.md`, `pipeline/`, `cluster-test1.md`, `cluster-test3.md`, `topology/92*.sh`) |
| D3: three messages to a 50 ms function ran by the first count, `0s` at whole-second resolution | **tested** - `topology/92d_rppd_shaper.sh` D3 (`run_code $F_F 0.05`, `until_ge`, `SECONDS`); log line 239, run `20261204-175924` |
| Pipeline counts 20 / 13 / 13 / 13 / 13 / 13, 2026-09-15, ytserv 0.14.0, 3-node lab, `-c 2 -j 2 -t 10` | **asserted** - `pipeline/README.md` §Results, §Verified lossless; no log read |
| `ch:` route 200 of 200 | **asserted** - `pipeline/README.md` §Direct route |
| 13 of 20 committed rows fired `on_commit_python`; open | **asserted** - `pipeline/README.md` §Still open (ch. 02) |
| `DB` is a `psycopg2` connection to the node's database | **shipped** - ch. 03; `py.rs` |
| A write to a synced table through `DB` is a cluster transaction priced as in section 6 | **derived** - from ch. 03 (`DB` as `ytserv`'s role) and `cluster-test3.md` |
| A function that commits then fails before the ack leaves its message held; a closed stream hands it on | **derived** - ack order (`rd_breaker.rs`) and `release_stream` (ch. 07) |
| A rig run of the pipeline with `took_ms` against the producer's clock would close the gap without new code | **derived** - from `took_ms` in `rppd_function_log` and `pipeline/` |
| Lab network 0.75 ms RTT on 1 Gb/s, four to eight times a healthy LAN | **shipped** - `cap/PLAN.md` R3 |
| No Redis or Kafka comparison was run here | **derived** - absence; R5 |

Rows by tag: **tested** 5, **shipped** 28, **asserted** 9, **derived** 16,
**design** 1, **not built** 0.
