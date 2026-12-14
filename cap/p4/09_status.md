---
published: false
---

# 4.09 Notification or stored message? - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2), `rppd/README.md`
(0.2.23), `yt-cluster/alerts.md`, `ytserv/src/state/{alert,etcd_upsert,s3,
etcd_peers,labac_sync}.rs`. Runs read: `etcds` CI run 47381468400,
2026-12-04 (`gh run view 47381468400 -R vkrinitsyn/etcd --log`, grepped for
the test names below, each `ok`); nightly `20261204-080407` suite `topology-3`
(`yt-cluster-lite/tests/nightly/logs/20261204-080407/topology-3.log`, 93_etcd.sh
lines 259-282, 14 passed, 0 failed); nightly `20261204-175924` suite
`topology-py` (`.../20261204-175924/topology-py.log`, 92b_rppd_breaker.sh,
22 passed, 0 failed); nightly `20261204-050027` suite `topology-1`
(`.../20261204-050027/topology-1.log` lines 529-556, 85_alert.sh, 16 passed,
0 failed). External: PostgreSQL manual, `NOTIFY` reference page (current
version), fetched 2026-12-04.

Where the outline disagreed with the source, the source was followed:
`alerts.md` §What exists lists five alert sources, `alert.rs` has six
(`Split` too) - the chapter names none; the outline's "[approve] Nothing
bounds how many messages wait" is about approval-gated messages, so the
no-cap claim cites ch. 07 (the queue design note) instead; `rppd` does not
use PostgreSQL `NOTIFY` (its trigger sends over gRPC, ch. 02), so the
outline's "same trigger-notify path" line was replaced by the gRPC
comparison; `92b` B5 asserts the dead letter, attempts, key, error and log
row, not the acknowledgement order, so the chapter claims only what it
asserts; `etcd_upsert.rs` adds the prefix mode's 100,000-put backlog drop
(`MAX_BACKLOG`), not in the outline.

| Claim | Status |
|---|---|
| `etcds` does two jobs on one API: KV with watches, queue under `/q/` and `/queue/` | **shipped** - `etcd/agent.md` §What it is |
| `rppd` names the queue for messages and plain etcd for topic notification | **shipped** - `rppd/README.md` §Top features (first bullet) |
| A queue consumer is a watch on `/q/{name}/c/{uuid}`; delivery is a watch event | **shipped** - `etcd/queue.md` §Using a queue; `etcd/agent.md` §Queues ("Delivery is a watch event") |
| The key decides whether a put is a message | **shipped** - `etcd/agent.md` §Keys, `route::is_control`; by reference to ch. 06/07 |
| A watch starts from now; no revisions | **tested** - by reference to ch. 06 (`etcd/agent.md` §What it is; ch. 06 status) |
| A delete reaches a watcher as a DELETE event with the key and no value, by key, range or txn | **tested** - `etcd/agent.md` §Supported API (Watch); `etcd/tests/client.rs` `test_watch_sees_deletes`, run 47381468400 |
| A key watcher not taking a notification within 2 s is cancelled, `canceled` frame, `ETCD-E085`; writes never wait | **tested** - `etcd/src/srv/watch.rs` `NOTIFY_TIMEOUT`; `etcd/queue.md` §Using a queue; `queue::node_tests::a_key_watcher_that_does_not_read_is_cancelled` (14 puts complete, watch gone, reason starts `ETCD-E085`), run 47381468400 |
| A watcher whose stream nobody reads is forgotten at the next change | **tested** - `srv::watch::tests::a_watcher_no_one_reads_is_forgotten_at_the_next_change`, run 47381468400; `etcd/agent.md` §Supported API [watch-gone] |
| The cancel names no key or count; recovery is reading current values | **derived** - from the `canceled` frame (cancel reason only) and the absence of revisions |
| 93_etcd check 4: a watch streams a put made while it waits | **tested** - `yt-cluster-lite/tests/topology/93_etcd.sh` check 4; run `20261204-080407`, `topology-3`, "the watch streamed the change as it happened (1 event(s))" |
| PostgreSQL `NOTIFY`: to sessions that executed `LISTEN`; delivered on sender commit and between listener transactions; payload < 8000 bytes default; queue 8 GB standard; full queue fails `NOTIFY` transactions at commit; advice to store in a table and send the key | **asserted** - PostgreSQL documentation, SQL command `NOTIFY` (current); not exercised by any run |
| A message put before any consumer waits for the first one | **tested** - by reference to ch. 07 (`messages_wait_for_a_consumer_and_arrive_oldest_first`, run 47381468400); `etcd/queue.md` §Using a queue |
| A slow consumer: 5 s local, 2 s remote, drained with `ETCD-E052`; message to the next consumer or waits | **tested** - by reference to ch. 07 (`a_stalled_consumer_is_dropped_after_the_dispatch_timeout`, `a_remote_consumer_that_stalls_is_drained_on_its_node`, run 47381468400); `etcd/queue.md` §Using a queue |
| The dispatcher holds the only copy; restart loses it; no depth or size cap | **shipped** - `etcd/agent.md` §Known gaps ("No messages survive a restart of their dispatcher's node"); caps by reference to ch. 07 (`etcd/queue-p2p-route.md` design note) |
| A watch has no acknowledgement | **derived** - from `etcd/agent.md` §Supported API: a delete of an ordinary key is a delete, not an acknowledgement |
| Acknowledge after commit, not on rollback, dead letter first | **shipped** - by reference to ch. 07; `etcd/queue.md` §Using a queue ("Acknowledge on commit, not on failure") |
| A consumer crashing before its delete loses nothing; the next may find work half done | **tested** - by reference to ch. 07 (`a_message_handed_to_a_consumer_that_goes_is_handed_to_the_next`, run 47381468400); `etcd/queue.md` §Using a queue |
| 92b B4: 10 messages (4 before, 6 while open) all processed after recovery | **tested** - `topology/92b_rppd_breaker.sh` B4; run `20261204-175924`, `topology-py`, 22 passed, 0 failed |
| 92b B5: poison message reached `dlq` with 3 attempts, key and last error | **tested** - 92b B5, same run |
| Table column "key watch" cells (kept by nobody, gone with no reader, 2 s cancel, nothing kept on restart, last write wins) | **shipped** - `etcd/agent.md` §What it is, §Supported API, §Queues (last bullet) |
| Table column "queue message" cells | **shipped** - `etcd/queue.md` §Using a queue; `etcd/agent.md` §Queues, §Known gaps |
| Table column "alert row": node table, survives restart, 5-minute repeat hold, newest open in `yt_info('E')`, a down node files nothing | **shipped** - `ytserv/src/state/alert.rs` (module doc, `REPEAT_AFTER`); `yt-cluster/alerts.md` §What exists; by reference to Part 3 ch. 17 |
| Watch duplication: no source describes it | **derived** - absence in the sources read |
| Feed route `feed.<event>`: queue or prefix; queue: every node consumes, ack on cluster commit, retry 1 s doubling to 60 s | **shipped** - `etcd/agent.md` §In YT Cluster (etcd into Postgres); `ytserv/src/state/etcd_upsert.rs` module doc, `RETRY_FIRST`, `RETRY_MAX`; queue mode **tested** by reference to ch. 07 (`93b_etcd_upsert.sh`, run `20261204-080407`) |
| Prefix mode: leader watches, puts in order, delete not applied, puts during a change of leader may be missed | **shipped** - `etcd/agent.md` §In YT Cluster; `etcd_upsert.rs` module doc and the event loop (`if !queue && e.r#type != 0 { continue }`); no run covers it |
| Prefix mode: puts waiting for the database capped at 100,000, then dropped and counted; a queue's not dropped | **shipped** - `etcd_upsert.rs` `MAX_BACKLOG`, `DROPPED` |
| Schema map: every 30 s, put only when changed; watcher sees differences | **shipped** - `etcd/agent.md` §In YT Cluster (schema map); `ytserv/src/state/labac_sync.rs` module doc |
| A peer brought back: what it missed stays missed, a put is not sent twice | **shipped** - `etcd/agent.md` §In YT Cluster; `ytserv/src/state/etcd_peers.rs` module doc |
| 93_etcd check 5: a node frozen for one put gets the next ones; the missed put is not checked | **tested** - `93_etcd.sh` check 5 (script lines 173-189); run `20261204-080407`, "a node late for one put gets the next: put 2 after it, on n2" |
| Notice right when current state recovers, wrong when each event is work | **derived** |
| No idle queue is reaped inside YT Cluster | **shipped** - by reference to ch. 07 (`reap_idle_queues` uncalled by ytserv and rppd) |
| Forwarded-message gap; common on the feed route | **shipped** - `etcd/agent.md` §Known gaps, §In YT Cluster; by reference to ch. 07 |
| An S3 ticket nobody reads stays in memory | **shipped** - `etcd/agent.md` §In YT Cluster (S3 tickets) |
| `sge`'s check outcome goes on `sge_notify_queue` as well | **shipped** - `etcd/agent.md` §In YT Cluster (sge's checks) |
| With no consumer, each `sge_notify_queue` outcome stays on its dispatcher's node | **derived** - from the queue contract |
| No source exposes a queue's depth | **shipped** - by reference to ch. 07 |
| S3 ticket: `tickets` = `on` in module `B`; JSON per blob on `/q/s3:<db.schema.table>/p/` on the uploading node; `received`, then `complete` with checksum or error; memory only, at least once, missing proves nothing | **shipped** - `etcd/agent.md` §In YT Cluster (S3 tickets); `ytserv/src/state/s3.rs` `s3_ticket` |
| A ticket that cannot be put is a warning only; the upload neither waits nor fails | **shipped** - `s3.rs` `s3_ticket` (`warn!` on a failed `kv_put`, no return value) |
| The queue is the wrong place to ask whether a blob is in the store | **derived** |
| Alert sink: a table, not `NOTIFY` or the etcd queue, with the stated reasons | **shipped** - `ytserv/src/state/alert.rs` module doc; Part 3 ch. 17 |
| In-memory send queue first; `notified` column; restart sends unsent; old rows count as sent; at least once | **design** - `yt-cluster/alerts.md` §Principles 3, §Modules (`yt_cluster--1.21.sql` row); first line "Nothing here is built" |
| `notified` as the join of the two contracts | **derived** |
| 85_alert: split vote 3 vs 3, critical row filed, names the table, unresolved, open in `yt_info('E')` | **tested** - `topology/85_alert.sh`; run `20261204-050027`, `topology-1`, 16 passed, 0 failed |
| Message carries class, source, subject, node, count; `pk`/`detail` only with `detail` on; 200 a minute one digest; per-channel limit, excess joins next digest | **design** - `yt-cluster/alerts.md` §Principles 5-6, §Channel limits |
| Coalescing safe because the row keeps every instance; folding a queue's messages is loss | **derived** |
| `NOTIFY` and the etcd queue set aside as the base: ephemeral, optional, either on top | **design** - `yt-cluster/alerts.md` §Libraries ("Not used, and why"); `alert.rs` module doc |
| etcd is a build feature of `ytserv`, on by default; the ticket code compiles to nothing without it | **shipped** - `etcd/agent.md` §In YT Cluster (embeds with default features); `alerts.md` §The S3 feature ("etcd, which is on by default in both"); `s3.rs` `#[cfg(feature = "etcd")]` |
| Core and channels in regular `ytserv`; etcd queue publishing a further step; bridge, Python, Apprise `ytserv-all` only; Python reason | **design** - `yt-cluster/alerts.md` §Where it goes |
| `rppd`'s trigger sends over gRPC in the writing transaction and fails the statement if the master is unreachable | **shipped** - by reference to ch. 02 (`rppd` 0.2.23) |
| The trigger-versus-alert comparison | **derived** |
| Node down filed by leader from ping loop (new source); leader down by next leader; database down still logged and sent; outside monitor via DNS and `yt_info` over PostgreSQL; nothing goes out; needs DNS on (off by default), ports, role | **design** - `yt-cluster/alerts.md` §Who watches the watcher; Part 3 ch. 17 |
| Only a pull from outside notices that pushes stopped | **derived** |
| What `yt_info` answers while ytserv or the database is down is described nowhere | **design** - `yt-cluster/alerts.md` (open item, not reproduced) |
| The five questions | **derived** |
| No measured number on either path | **derived** - absence in every source read |
| The alert table is node-local, not replicated; a peer's alerts invisible; a down node files no row | **shipped** - `yt-cluster/alerts.md` §What exists; `alert.rs` module doc |
| No nightly check exercises a prefix put lost at a leader change, an ignored delete, or the missed put | **derived** - `93_etcd.sh`, `93b_etcd_upsert.sh` read; nightly suite logs above |
| Chapter 10's bridge carries a queue or prefix to a broker | **shipped** - by reference to ch. 10's subject (`etcd/agent.md` §In YT Cluster, the bridge) |
| `notify_q` transition message beside `rppd_function_state`, read back on a restart | **shipped** - `rppd/README.md` §Circuit breaker; by reference to ch. 05 |
