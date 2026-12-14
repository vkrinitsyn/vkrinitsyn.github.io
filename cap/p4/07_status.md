---
published: false
---

# 4.07 Queues with order and delivery guarantee - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2; crates.io lists
0.25.2, per ch. 06 status). Runs read: `etcds` CI `e2e` run 47381468400,
2026-12-04 (`gh run view 47381468400 -R vkrinitsyn/etcd --log`: `cargo test
--all-features`, every queue, route and `tests/queue.rs` test named below
`ok`, then `e2e/run.sh` with C1 "9 passed" and "24 passed, 0 failed");
nightly `20261204-080407`, suite `topology-3`
(`yt-cluster-lite/tests/nightly/logs/20261204-080407/topology-3.log`,
93b_etcd_upsert.sh, 32 passed, 0 failed). Where the outline disagrees with
the source, the source was followed: `tests/queue.rs` has 6 tests (not 8),
`src/route.rs` 16 (not 11 or 17), and a reaper exists (`reap_idle_queues`,
`QUEUE_IDLE`), uncalled by the crate, ytserv and rppd.

| Claim | Status |
|---|---|
| A queue is used with three calls - watch, put, delete - and the first put or watch creates it; nothing to declare | **tested** - `etcd/queue.md` §Using a queue; `etcd/tests/queue.rs` `the_short_spelling_receives_messages_not_its_own_registration`, run 47381468400 |
| `/q/` and `/queue/` are one namespace (`c`/`consumer`, `p`/`producer`); the registry key keeps the first user's spelling | **shipped** - `etcd/queue.md` §Using a queue; `QueueNameKey` consts in `etcd/src/queue.rs`; `tests/queue.rs` `test_queue` uses the long spelling, run 47381468400 |
| `{name}` and `{key}` are one segment; anything after a further `/` is dropped | **shipped** - `etcd/queue.md` §Using a queue; `etcd/queue-p2p-route.md` §Correlation, and the one-segment limit |
| Path: producer, producer's node, dispatcher, consumer's node, client; any may be one node | **shipped** - `etcd/queue.md` §Shortly |
| The doc example (watch, put, delivery under `/q/jobs/<idx>/job-1`, delete, nothing after) passes | **tested** - `tests/queue.rs` `the_short_spelling_receives_messages_not_its_own_registration`, run 47381468400 |
| One dispatcher per queue holds its messages; `/q/{name}` holds its node id, a replicated key, last writer wins, confirmed by read-back | **shipped** - `etcd/agent.md` §Queues; `etcd/queue-p2p-route.md` §As built (Phase 1 row, `Queue::elect`) |
| A wrong winner costs an extra hop, never a lost or duplicated message; ownership is `handled_by` | **asserted** - `etcd/queue-p2p-route.md` §As built ("`elect` claims for this node") |
| Consumer claim: claims at once, takes over from a dispatcher hosting none; producer claim: only an unclaimed queue | **tested** - `etcd/queue-p2p-route.md` §As built (claim table); `route::tests::a_consumer_claim_outranks_a_producer_claim`, `queue::node_tests::a_consumer_registers_itself_and_claims_the_dispatcher`, run 47381468400 |
| Other nodes forward a put to the dispatcher and keep nothing | **tested** - `etcd/agent.md` §Queues; `Queue::put` in `etcd/src/queue.rs`; `queue::routing_tests::a_remote_producer_forwards_to_the_dispatcher_and_keeps_nothing`, run 47381468400 |
| With no registry answer a put is broadcast and the consumer's node delivers; logged as the fallback | **shipped** - `etcd/agent.md` §Queues; `Queue::put` (`Dispatch::Unknown`, `queue.no_dispatcher`, `queue.dispatcher_unreachable`) |
| Routing state is Local / Remote / Unknown; only Unknown broadcasts | **tested** - `etcd/queue-p2p-route.md` §Where it stands (As built note); `route::tests::local_and_unknown_are_no_longer_the_same_answer`, run 47381468400 |
| A non-online dispatcher is elected again; an unreachable one replaced; a registry key stored, not queued | **tested** - `queue::node_tests::a_dispatcher_that_is_not_online_is_re_elected`, `queue::routing_tests::an_unreachable_dispatcher_is_replaced`, `queue::node_tests::a_registry_key_is_stored_not_enqueued`, run 47381468400 |
| On a split with a consumer each side, each side gets a dispatcher holding that side's puts | **derived** - from the claim rule (`etcd/queue-p2p-route.md` §What must not regress: a record naming a non-Online peer is re-elected) and ch. 06's split behaviour; no source or test |
| Messages kept in arrival order; oldest unheld message to the first consumer that accepts; no balancing | **tested** - `etcd/queue.md` §Using a queue; `next_undelivered` in `etcd/src/queue.rs`; `queue::node_tests::messages_wait_for_a_consumer_and_arrive_oldest_first`, run 47381468400 |
| Delivery marks the message held (`handled_by`); a held message goes to no one else until acked or handed back | **shipped** - `etcd/queue-p2p-route.md` §The shape in question; `etcd/agent.md` §Queues |
| A message put before any consumer waits and goes to the first that registers | **tested** - `etcd/queue.md` §Using a queue; `messages_wait_for_a_consumer_and_arrive_oldest_first`, `tests/queue.rs` `a_cancelled_consumer_takes_no_more_messages`, run 47381468400 |
| Each wake-up drains everything undelivered, oldest first | **tested** - `etcd/agent.md` §Queues; `queue::test::dispatch_walks_the_backlog_not_just_the_head`, run 47381468400 |
| Re-look 1 s after a wake-up, doubling to 30 s (`REDISPATCH`, `REDISPATCH_MAX`) | **shipped** - `etcd/src/queue.rs` constants; `etcd/agent.md` §Queues |
| Indexes start from the dispatcher's start time in microseconds; never repeat across dispatchers | **tested** - `first_idx` in `etcd/src/queue.rs`; `tests/queue.rs` `indexes_do_not_repeat_across_dispatchers`, `queue::node_tests::a_new_dispatcher_starts_its_indexes_from_now`, run 47381468400 |
| A watch key without a valid UUID takes the connection's id | **tested** - `etcd/queue.md` §Using a queue; `queue::node_tests::a_consumer_key_without_a_uuid_uses_the_connection_id`, run 47381468400 |
| A range watch over `/q/` receives no messages | **shipped** - `etcd/queue.md` §Using a queue; `tests/queue.rs` `queue_deletes_are_no_watch_events` watches `/q/` as a range but asserts only on deletes |
| Registration `/q/{name}/c/{uuid}` = `<node>;g=<generation>;s=<start>`, `;draining`, `;closed`, `;gone` | **tested** - `etcd/agent.md` §Queues; `etcd/queue.md` §Using a queue; `tests/queue.rs` `the_registry_is_readable`, `route::tests::a_registration_names_its_host_stream_and_state`, run 47381468400 |
| Each connection is a stream with its own generation; generations grow with time | **shipped** - `etcd/agent.md` §Queues ("A registration names a stream") |
| The registry is readable; a put there overwrites the routing; rewritten when a peer joins | **shipped** - `etcd/queue.md` §Using a queue ("The server writes the registry"); readable **tested** by `the_registry_is_readable`, run 47381468400 |
| Registry vs traffic decided by key shape (three / five segments; a delivery has idx and tail) | **tested** - `etcd/queue-p2p-route.md` §As built, §Transport (catalog); `route::tests::the_registry_keys_are_not_queue_messages`, `queue_traffic_is_not_control`, `queue::node_tests::queue_keys_are_classified_by_shape`, run 47381468400 |
| A registry delete is no DELETE event to watchers | **tested** - `tests/queue.rs` `queue_deletes_are_no_watch_events`, run 47381468400 |
| Cost table: 2(N-1) / 4 / 2 / 0 peer calls per round trip; 16 against 2 on nine nodes | **tested** - `etcd/queue-p2p-route.md` §Cost model; `route::tests::the_cost_model_holds`, run 47381468400 (arithmetic over `leg_cost`, not a measurement) |
| Broadcast fallback: every node stores a copy until acked | **asserted** - `etcd/queue-p2p-route.md` §Cost model |
| A consumer's node claims on the first watch, so every producer reaches it in one hop; a producer-side dispatcher costs a second producer two | **tested** - `etcd/queue-p2p-route.md` §As built; `the_cost_model_holds` (asserts `leg_cost(n, c, Some(a), b) == 2`), run 47381468400 |
| Co-located: nothing leaves the node | **shipped** - `etcd/queue-p2p-route.md` §Phase 5, §As built; `Queue::put` (`Dispatch::Local`) |
| Dispatcher follows a lone consumer on another node, online, in place 30 s (`PIN_STABLE`), nothing outstanding or waiting | **tested** - `etcd/agent.md` §Queues; `pin_to_consumer` in `etcd/src/queue.rs`; `queue::routing_tests::the_dispatcher_follows_a_lone_stable_consumer`, `a_local_lone_consumer_pins_nothing`, run 47381468400 |
| Two consumers on two nodes leave the dispatcher in place | **shipped** - `etcd/queue-p2p-route.md` §As built; `pin_to_consumer` (`_ =>` arm) |
| `queue_link` places the reply queue's dispatcher on the requester's node | **tested** (the record) - `etcd/agent.md` §Embedding it; `queue::node_tests::queue_link_records_the_reply_queue`, run 47381468400; the placement itself **shipped** |
| Acknowledge = delete of the delivery key `/q/{name}/{idx}/{key}` or `/q/{name}/c/{uuid}/{idx}/{key}`; opaque | **shipped** - `etcd/queue.md` §Using a queue |
| The delete removes the one message matching index and key; out-of-order acks remove only their own | **tested** - `acknowledges`, `Queue::delete` in `etcd/src/queue.rs`; `queue::node_tests::an_ack_removes_exactly_its_message`, `queue::test::acknowledge_needs_index_and_key`, `acknowledge_removes_only_its_own_message`, run 47381468400 |
| The dispatcher holds the only copy; consumer's node keeps nothing | **shipped** - `etcd/queue-p2p-route.md` §Where it lands in the dispatch loop (the invariant); `Queue::put` (delivery branch, `deliver_local`) |
| Acknowledge after commit, not on rollback; a never-succeeding message to a DLQ first, never acked without one | **design** (a rule for consumers) - `etcd/queue.md` §Using a queue ("Acknowledge on commit, not on failure") |
| ytserv's upsert route: every node registers an in-process consumer; upsert in a cluster-committed transaction, acked on commit; retry 1 s doubling to 60 s | **shipped** - `etcd/agent.md` §In YT Cluster (etcd into Postgres) |
| A value refused as it is (not JSON, class 22/23) is rolled back, logged, counted rejected and acknowledged | **shipped** - `etcd/agent.md` §In YT Cluster ("Today one case breaks the rule"); the rejection and the next message landing **tested** by `93b_etcd_upsert.sh` U4, nightly `20261204-080407` suite `topology-3`; the acknowledgement itself not shown by the log |
| Failures to a dead-letter queue, nothing failed acked by default | **design** - `etcd/agent.md` §In YT Cluster ("Planned, not built yet") |
| 93b through a non-leader node with a third-party client: message lands on every node, array lands, not-JSON rejected and the next lands; 32/0 | **tested** - `yt-cluster-lite/tests/nightly/logs/20261204-080407/topology-3.log` (`== etcd upsert`, leader=n2 producer=n1, "32 passed, 0 failed") |
| rppd with `max_attempts` and `dlq` NULL acknowledges the last failure | **shipped** - per ch. 05 status (rppd dispatcher); cited, not re-read |
| A forwarded message reaches a consumer on the dispatcher's node under `/q/{name}/p/{key}`; the delete removes nothing; not redelivered, stays in memory; a remote consumer is unaffected | **shipped** - `etcd/agent.md` §Known gaps; `etcd/queue.md` §Using a queue; `Queue::put` (`from_peer` branch of `key`), `Queue::delete` (`request.idx` None) |
| That is the common case for the upsert route | **asserted** - `etcd/agent.md` §In YT Cluster ("The forwarded-message gap below is the common case here") |
| If that stream closes while the dispatcher's node runs, the forwarded message would be handed out again | **derived** - `QueueMsg.stream`, `release_stream`, `Queue::delete` in `etcd/src/queue.rs`; no doc, no test |
| Such a queue is never empty, so never reaped | **derived** - `is_reapable` (first guard); `etcd/agent.md` §Known gaps says "never reapable" |
| 5 s for a local consumer (`DISPATCH_TIMEOUT`), 2 s on the remote host (`REMOTE_DISPATCH_TIMEOUT`) | **shipped** - `etcd/src/queue.rs` constants; `etcd/agent.md` §Queues |
| A stalled consumer: `;draining`, nothing new, `canceled` with ETCD-E052, told once; the message goes on or waits | **tested** - `etcd/queue.md` §Using a queue; `queue::node_tests::a_stalled_consumer_is_dropped_after_the_dispatch_timeout`, `a_slow_consumer_is_told_once`, `queue::routing_tests::a_remote_consumer_that_stalls_is_drained_on_its_node`, run 47381468400 |
| A stalled or cancelled stream keeps what it holds until it closes; watching again on that stream receives again | **tested** - `etcd/agent.md` §Queues; `a_stalled_consumer_keeps_what_it_was_handed`, `a_cancelled_consumer_keeps_its_message_until_its_stream_closes`, `a_watch_made_again_on_a_draining_stream_receives_again`, `tests/queue.rs` `a_cancelled_consumer_takes_no_more_messages`, run 47381468400 |
| A key watcher not taking a notification in 2 s is cancelled (ETCD-E085); writes do not wait | **tested** - `etcd/agent.md` §Queues (`NOTIFY_TIMEOUT`); `queue::node_tests::a_key_watcher_that_does_not_read_is_cancelled`, run 47381468400 |
| What a closed stream held goes back (`release_stream`), read or unread; a reconnecting client is a new stream | **tested** - `etcd/queue.md`, `etcd/agent.md` §Queues; `queue::node_tests::a_message_handed_to_a_consumer_that_goes_is_handed_to_the_next`, run 47381468400 |
| `;closed` tombstone: taken only from the node it names, removes that stream or older, never newer; a registration after its tombstone not stored | **tested** - `etcd/agent.md` §Queues; `a_tombstone_hands_back_what_its_stream_was_handed`, `an_older_stream_closing_leaves_a_newer_registration`, `a_registration_behind_its_tombstone_is_not_stored`, `route::tests::a_tombstone_removes_its_stream_and_older_ones_only`, run 47381468400 |
| A stream older than its node's start is dead and released; a restarted node withdraws what it no longer hosts | **tested** - `etcd/agent.md` §Queues (`Registration::outlives`), `etcd/queue.md`; `a_registration_from_a_restarted_node_releases_its_older_streams`, `queue::routing_tests::a_restarted_node_withdraws_what_it_held_before`, `route::tests::a_stream_from_before_its_node_restarted_is_dead`, run 47381468400 |
| `release_gone`: a held message for a stream neither receiving nor draining, or no longer placed on its node, goes back | **tested** - `etcd/agent.md` §Queues; `a_message_held_for_a_consumer_known_nowhere_goes_back`, `a_message_handed_to_a_withdrawn_remote_consumer_goes_back`, run 47381468400 |
| Marked before sent, unmarked only on refusal; a delivery with no answer stays marked for its stream | **tested** - `etcd/agent.md` §Queues; `queue::routing_tests::a_delivery_with_no_answer_is_held_for_its_stream`, `a_tombstone_during_the_delivery_releases_it`, `a_node_that_refuses_a_delivery_leaves_the_message_queued`, run 47381468400 |
| Standalone keepalive HTTP/2 and TCP 30 s; an embedder sets its own; ytserv sets HTTP/2 keepalive | **shipped** - `etcd/src/cluster.rs` `KEEPALIVE`; `etcd/agent.md` §Queues; `yt-cluster/ytserv/src/state/iputil.rs` (internal, `http2_keepalive_interval`) |
| Three-process e2e carries one queue message across nodes; the delete ends it | **tested** - `etcd/tests/e2e_cluster.rs` `a_queue_message_reaches_a_consumer_on_another_node` via `e2e/run.sh` C1 ("9 passed"), run 47381468400 |
| No test kills a process holding a message and watches it move | **derived** - from the test list above and `e2e/run.sh` header (F1 kills a node for keys only) |
| Peers probed with `status` every 20 s; `queue_down_timeout` 300 s, 0 never; past it a `;gone` tombstone withdraws the stream, any node takes it, its messages go on | **tested** - `etcd/agent.md` §Queues, §Running it standalone (setting table); `etcd/src/cli.rs`; `a_consumer_on_a_node_down_past_the_timeout_is_withdrawn_on_its_behalf` (timeout set to 60), `a_tombstone_on_behalf_of_a_down_node_is_taken_from_any_node`, run 47381468400 |
| At least once: a node only cut off may run it too | **shipped** - `etcd/agent.md` §Queues, §Known gaps (first entry); `etcd/queue.md` §Using a queue |
| Nothing routed to a node that does not answer now | **shipped** - `etcd/agent.md` §Queues |
| A node the named node answers does not take its `;gone`; a peer back is a join both ways, re-registering a withdrawn consumer | **tested** - `etcd/agent.md` §Queues (`probe_peers`); `queue::routing_tests::a_tombstone_on_behalf_of_a_node_that_answers_is_not_taken`, `a_peer_back_from_down_registers_its_consumers_again`, run 47381468400 |
| No run partitions a real node for 300 s | **derived** - from the runs read |
| Spare peer gets no registry writes; promoted, it gets each node's part whole | **tested** - `etcd/queue.md`, `etcd/agent.md` §Queues; `a_peer_promoted_from_spare_gets_the_registry_again`, `a_peer_promoted_late_misses_nothing_of_this_node_s`, run 47381468400 |
| Rolling upgrade: bare `<node>` form until the last node upgrades; a closed stream's messages go back once its client has no stream left on that node | **tested** - `etcd/agent.md` §Queues; `etcd/queue.md`; `queue::node_tests::an_older_member_gets_the_registry_in_its_form`, `a_stream_closed_in_the_older_form_is_remembered`, run 47381468400 |
| Messages live in the dispatcher's memory; a restart of its node loses them | **shipped** - `etcd/agent.md` §Known gaps; `etcd/queue.md` §Using a queue ("Memory only") |
| No replay: no offset or revision to read again | **shipped** - `etcd/agent.md` §What it is (no revisions); ch. 06 |
| Value is a `Vec<u8>` in an unbounded `VecDeque`; no tonic size limits configured; no depth cap | **shipped** - `etcd/queue-p2p-route.md` §The request envelope ("There is nothing to enforce against yet"); `QueueMsg` in `etcd/src/queue.rs` |
| Message-byte and queue-depth caps | **not built** - `etcd/queue-p2p-route.md` §Build order (prerequisite) |
| `reap_idle_queues`: drops a queue with no message, no consumer here or in the registry, idle 10 min (`QUEUE_IDLE`), with its dispatcher record | **tested** - `is_reapable`, `reap_idle_queues`, `forget_registry` in `etcd/src/queue.rs`; `queue::node_tests::only_an_idle_empty_unwatched_queue_is_reaped`, run 47381468400 |
| Nothing in the crate calls it; neither ytserv nor rppd does, so inside YT Cluster a queue stays until restart | **shipped** - `etcd/agent.md` §Embedding it; grep of `yt-cluster/ytserv` and `rppd` sources for `reap_idle_queues`: none (internal / public) |
| Request/reply from two queues; tail carries correlation id; structured data in the value | **shipped** - `etcd/queue-p2p-route.md` §The shape in question, §Correlation, and the one-segment limit |
| One reply queue per client, not per request; a shared one hands replies to whoever accepts first | **derived** - `etcd/queue-p2p-route.md` §Correlation, §Open (Consumer filters), with the reaper finding above |
| Consumer filters | **not built** - `etcd/queue-p2p-route.md` §Open |
| With `queue_link` the round trip is two peer calls | **shipped** - `etcd/queue-p2p-route.md` §Plan Phase 3, §Cost model |
| Sequences use this pattern | **tested** - per ch. 06 status (`etcds-seq`); cited |
| Between nodes every message is one unary call; no node opens a stream to a peer; the `Deliver` stream | **design** - `etcd/queue-p2p-route.md` §Where it stands (Phase 4 not built), §The middle leg is not a stream, §Decisions |
| No cancel signal; an abandoned request holds its consumer until the stream closes | **not built** - `etcd/queue-p2p-route.md` §Cancellation; the hold **derived** from `handled_by` cleared only by ack or `release_stream` |
| TTL envelope, capability matching at ingress, ingress limits | **design** - `etcd/queue-p2p-route.md` §The request envelope |
| Reject distinct from stall | **design** - `etcd/queue-p2p-route.md` §Accept, reject, and running twice |
| Design: an expired deadline fails, not redelivered; built: redelivery on stream close or down timeout only | **design** / **shipped** - `etcd/queue-p2p-route.md` §At-most-once (and its settled parenthetical); `etcd/agent.md` §Queues |
| A producer's put answers once the message is in the dispatcher's memory (one forward call when remote) | **derived** - `Queue::put` in `etcd/src/queue.rs` (forward awaited via `unicast` / `unicast_outcome` in `etcd/src/cluster.rs`; the dispatcher pushes before answering) |
| A producer not connected to the dispatcher can lose a message if the dispatcher dies before indexing; the endpoint rule makes this path common; no source says it is closed | **asserted** - `etcd/queue.md` §Create a queue (IMPORTANT); `etcd/queue-p2p-route.md` §Phase 1 (Watch for) |
| No claim that order survives the forward hop, across producers, a move or a split | **derived** - absence across the sources read |
| Ordering across a stream fallback and a consumer moving under an open stream are open | **design** - `etcd/queue-p2p-route.md` §Open |
| Nightly drives one queue route across seven nodes | **tested** - `93b_etcd_upsert.sh` (U8 lists n1-n7), run `20261204-080407` |
| No latency, wait bound or registry traffic measured; tombstones kept 10 min | **derived** - absence; `QUEUE_IDLE` in `etcd/src/queue.rs`, `etcd/agent.md` §Queues (republish) |
| Queue depth and holdings exposed nowhere named | **derived** - absence in `etcd/agent.md` §In YT Cluster (`yt_info('E')` lists etcd_upsert, bridge, etcd_peers, labac only) |
| No exactly once | **shipped** - `etcd/agent.md` §Known gaps; ch. 01 |
| Approval gate built behind feature `approvals`; ytserv does not enable it | **shipped** - `etcd/agent.md` §Approvals, §Approvals - not adopted yet; Part 3 ch. 16 |
