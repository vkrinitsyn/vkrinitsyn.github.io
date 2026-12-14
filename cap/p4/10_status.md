---
published: false
---

# 4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.


Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2; crates.io lists
0.25.2 of 2026-12-02 with the `bridge` feature, checked 2026-12-04):
`etcd/bridge.md` in full, `etcd/agent.md` (§Running it standalone `bridge_*`
row, §In YT Cluster, §Known gaps), `etcd/Cargo.toml` `[features]`,
`etcd/.github/workflows/ci.yml` and `e2e.yml`. Cluster side:
`yt-cluster-lite/tests/release-notes/1.20.8.md`, `1.20.10.md`, `1.21.7.md`
(nothing on the bridge), `topology/36b_skv_bridge.sh` lines 1-80; internal,
for mechanism only: `yt-cluster/ytserv/src/state/bridge.rs` lines 1-330.
`yt-cluster/ytserv/skv-secrets.md` was not opened (its name holds "secret");
the cluster's secret-name rule is cited from `etcd/agent.md`, the 1.20.8
note, `bridge.rs` and Part 3 chapter 05 instead.

Runs read:

- `etcds` e2e run 47381468400, 2026-12-04, scheduled, commit `9cffb8e`,
  `cargo test --all-features --no-fail-fast`
  (`gh run view 47381468400 -R vkrinitsyn/etcd --log`): `tests/bridge.rs`
  7 passed, `bridge_delivery.rs` 14, `bridge_failures.rs` 7,
  `bridge_http.rs` 14, `bridge_listener.rs` 5,
  `bridge_listener_outcomes.rs` 6, `bridge_mqtt.rs` 5, all 0 failed;
  `bridge_live.rs` 4 ignored; the `bridge::` lib unit tests (log lines
  1518-1671) each `ok`. Caveat: `bridge_http.rs`
  `over_tls_with_a_private_ca` returns early with "no openssl tool: not
  run" when `openssl` is missing; cargo captures a passing test's stderr, so
  the log cannot show which happened. The GitHub Ubuntu runner ships
  `openssl`; tagged tested on that ground.
- Nightly `20261204-050027`, suite `unit`
  (`yt-cluster-lite/tests/nightly/logs/20261204-050027/unit.log` lines
  62595-62640): "ytserv-all: its own 23 test(s)", 23 passed, 0 failed, 20 of
  them `state::bridge::tests::*`; line 19016: the regular `ytserv`'s
  "bridge_to is set, but this is the regular ytserv, with no bridge" warning.
- Nightly `deps` suite (`.../20261204-050027/deps.log` line 158 on):
  `cargo test --workspace --lib --bins` on `etcd`, default features, so no
  bridge code is tested there.
- `36b_skv_bridge.sh`: not found in the suite logs of `20261204-175924`,
  `20261204-080407` or `20261204-050027` (manual logs not searched); no run
  read.

External, fetched 2026-12-04: OASIS AMQP 1.0 core (messaging §3.4,
transport §2.8.15/§2.8.18, security §5.2.1); OASIS MQTT 5.0 (abstract on
QoS 1, PUBACK 0x10 text, retain flag, session state with expiry > 0);
Apache Kafka 3.9 producer configs and design §Log Compaction; CloudEvents
spec bindings for AMQP, MQTT, Kafka and HTTP (github.com/cloudevents/spec,
main). The OASIS amqp-bindmap-jms PDF was fetched but not readable as text;
the JMS mapping table is therefore cited as `bridge.md`'s, not checked
against the mapping document.

Where the outline disagreed with the source, or was changed:

- Outline 6 cites `yt-cluster/ytserv/skv-secrets.md` for the `/secret/`
  case; not opened (file name rule) - cited from `agent.md` §In YT Cluster
  and Part 3 ch. 05.
- Outline 9 dates the HTTP target "in `1.20.10.md`"; the chapter states it
  as 1.20.10's bundled `etcds` 0.24.0 without "since" phrasing (R: current
  behaviour only).
- Outline 10 cites `etcd/release-notes/0.23.0.md` for the CA file of two;
  the chapter cites `bridge.md` §Tests (the live MQTT run with a CA file of
  two) and does not date it.
- Outline 12: "refusal of a password written into `bridge_to` since 1.21.7"
  - `yt-cluster-lite/tests/release-notes/1.21.7.md` is tests-only and says
  nothing of it; the chapter states the refusal undated, from `bridge.rs`
  `plan` and its nightly unit test.
- Outline 13: "Qpid JMS 2.7 as the only JVM client actually run" kept; but
  `bridge.md` §Built, and not lists `python-qpid-proton` among consumers
  never run while §Tests says `live/security/python/` reads back with Qpid
  Proton - an inconsistency in the source; the chapter names Proton only
  as a live-security client.
- Outline 13 implies the in-process suites are "tested" without naming a
  run; the chapter names e2e run 47381468400.
- Added, not in the outline: `ytserv-all`'s 20 bridge unit tests in nightly
  `unit` (tested); the regular `ytserv`'s warning seen in that log; the
  cluster's send timeout capped at an hour (`SEND_TIMEOUT_MAX`); one bridge
  per node in the cluster (`manage`, "One bridge per node").
- Dropped from the outline: the crate's former name and its rename date,
  "since 0.23.0" notes and 1.20.8's "fixes" list (history); ETCD-E110+ as
  an unenumerated range.

| Claim | Status |
|---|---|
| The bridge is a build feature `bridge`, not in `default` | **shipped** - `etcd/Cargo.toml` `[features]` |
| `etcds` with the feature is published on crates.io (0.25.2) | **shipped** - crates.io API, checked 2026-12-04 |
| The bridge consumes `/q/{queue}` as any consumer, sends on, deletes the delivery key after the other side took it | **tested** - `bridge.md` opening; `bridge_delivery.rs` `accepted_messages_are_acknowledged_in_order`, run 47381468400 |
| Exactly one of `bridge_queue`, `bridge_prefix`, `bridge_listen`; none is no bridge | **tested** - `bridge.md` settings paragraph; `bridge.rs` `no_bridge_settings_no_bridge`, `bridge::node::tests::*`, run 47381468400 |
| A setting the mode does not use is refused, not ignored; refusal before the node starts, exit 14, E104/E105 | **tested** - `bridge.md` settings paragraph; `tests/bridge.rs` `what_it_refuses`, `a_refusal_in_the_language_asked_for`, run 47381468400 |
| A bridge failing for good stops the node, exit 15 (E106); not stopped in send timeout + 10 s, exit 16 (E107) | **shipped** - `bridge.md` settings paragraph; `agent.md` `bridge_*` row; no test read for 15/16 |
| The stop signal stops the bridge; what it had not acknowledged goes back to etcd's line | **tested** - `bridge.md`; `tests/bridge.rs` `a_queue_to_a_broker_stopped_by_sigterm`, `the_listener_stopped_by_sigint`; `bridge_delivery.rs` `in_process_a_kept_message_is_back_once_the_bridge_stops`, run 47381468400 |
| Setting defaults: `bridge_buffer` 64, `bridge_send_timeout` 30 s, `bridge_body auto`, address = queue name, random consumer | **shipped** - `bridge.md` settings table |
| The binary reaches its node over gRPC at its first client URL; an embedder may pass `Config::node` for in-process | **tested** - `bridge.md` opening, §Embedding; `in_process_*` tests in `bridge_delivery.rs`, run 47381468400 |
| The `bridge_*` settings are the binary's; an embedder calls `bridge::run` / `listener::listen` | **shipped** - `bridge.md` §Embedding; `agent.md` `bridge_*` row |
| Taken = AMQP `accepted`, MQTT PUBACK, Kafka offset with `acks=all`, HTTP 2xx, listener's JMS acknowledge | **shipped** - `bridge.md` §Delivery, §HTTP and HTTPS; per-wire tests below |
| AMQP `accepted` "indicates successful processing at the receiver" | **asserted** - AMQP 1.0 core messaging §3.4 (external spec) |
| MQTT QoS 1 is at least once, duplicates can occur | **asserted** - MQTT 5.0 abstract (external spec) |
| Kafka `acks=all`: leader waits for the full set of in-sync replicas | **asserted** - Kafka 3.9 producer configs (external doc) |
| A failed send is retried 1 s doubling to 60 s | **shipped** - `bridge.md` §Delivery |
| A failed delete is tried three times, then the message returns when the stream closes | **shipped** - `bridge.md` §Delivery |
| At least once: a taken message whose delete failed, or a timed-out send that was taken, arrives twice | **shipped** - `bridge.md` §Delivery |
| Every send of one delivery carries the same message id; a re-handed message gets a new one | **tested** - `bridge.md` §Delivery; `bridge_delivery.rs` `no_outcome_is_sent_again_with_the_same_id`, `bridge_http.rs` `no_answer_is_sent_again_with_the_same_id`, run 47381468400 |
| The id dedups the bridge's retries, not the queue's redelivery; a receiver keeps its own id | **derived** - from `bridge.md` §Delivery and §HTTP "Duplicates" |
| Per-wire for-good / retried table (AMQP, MQTT, Kafka, HTTP) | **tested** - `bridge.md` §Delivery table; `bridge::broker::amqp::tests::only_a_malformed_message_is_rejected_for_good`, `mqtt::tests::puback_reasons`, `kafka::tests::refused_for_good`, `http::tests::each_status`; `bridge_delivery.rs` `rejected_for_now_and_released_are_retried`, `bridge_failures.rs` `modified_is_sent_again`, run 47381468400 |
| AMQP error-condition texts (`decode-error`, `message-size-exceeded`) and `released` "was not (and will not be) processed" | **asserted** - AMQP 1.0 core transport §2.8.15, §2.8.18; messaging §3.4 (external spec) |
| HTTP 401, 403, 404 retried, so nothing is dropped because a token expired | **tested** - `bridge.md` §HTTP and HTTPS; `bridge_http.rs` `a_refusal_for_now_is_retried_never_dead_lettered`, run 47381468400 |
| Refused for good (or non-UTF-8 with `text`) goes to `/q/{dead-letter}/p/{key}`, then acknowledged | **tested** - `bridge.md` §Delivery; `bridge_delivery.rs` `rejected_goes_to_dead_letter_then_acknowledged`, `bridge_http.rs`/`bridge_mqtt.rs` `refused_for_good_goes_to_the_dead_letter_queue`, `bridge_listener_outcomes.rs` `a_value_that_cannot_be_text_is_dead_lettered`, run 47381468400 |
| Without `bridge_dead_letter` a malformed message is retried forever and holds the line | **tested** - `bridge.md` §Delivery; `bridge_delivery.rs` `rejected_without_dead_letter_is_kept`, `bridge_http.rs` `refused_with_no_dead_letter_queue_is_kept`, run 47381468400 |
| The dead-letter queue is an etcd queue, memory only | **shipped** - `bridge.md` §Delivery |
| A dead-letter put that fails keeps the message | **tested** - `bridge_failures.rs` `a_dead_letter_put_that_fails_keeps_the_message`, run 47381468400 |
| In etcd's order, one at a time; the next waits for the one before | **tested** - `bridge.md` §Delivery; `accepted_messages_are_acknowledged_in_order`, `posted_in_order_on_one_connection_and_acknowledged`, `published_in_order_and_acknowledged`, run 47381468400 |
| One target URL and no batching follow from the order | **derived** - from `bridge.md` §Delivery, §HTTP "One URL per bridge", §Built (no batching) |
| A target that is down holds its queue | **tested** - `bridge.md` §HTTP; `bridge_http.rs` `an_endpoint_away_holds_the_message`, `bridge_mqtt.rs` `a_connection_refused_holds_the_message`, run 47381468400 |
| Past the buffer, etcd drains the bridge as slow (E052) and it watches again | **tested** - `bridge.md` §Delivery; `bridge_delivery.rs` `broker_down_holds_then_delivers_in_order`, run 47381468400 |
| The etcd stream is the hold; a new stream gets them again, the old stream's held messages dropped | **tested** - `bridge.md` §Delivery; `bridge_failures.rs` `etcd_cut_mid_run_loses_nothing`, `bridge_delivery.rs` `in_process_a_restart_under_the_same_consumer_consumes`, run 47381468400 |
| Deadlines: HTTP/2 keepalive 10 s, etcd call 10 s, AMQP idle 60 s, MQTT keep alive 30 s, send timeout on connect/send/close | **shipped** - `bridge.md` §Delivery; `bridge_failures.rs` `a_silent_broker_times_out` (tested for the send timeout only) |
| No message survives a restart of its dispatcher's node | **shipped** - `agent.md` §Known gaps |
| A message waiting for a bridge is lost if its dispatcher's node restarts | **derived** - `agent.md` §Known gaps + `bridge.md` "the etcd stream is the hold" |
| Prefix mode: keys stay, nothing acknowledged, nothing replayed; missed while down or dropped as slow (2 s, E085) | **shipped** - `bridge.md` §A key prefix; keys left in place **tested** by `a_key_prefix_sends_puts_and_deletes_and_leaves_the_keys`, run 47381468400 |
| A put carries the value, a delete none: empty AMQP body, empty MQTT payload, empty HTTP body, Kafka tombstone | **tested** for AMQP and HTTP - `bridge_delivery.rs` `a_key_prefix_sends_puts_and_deletes_and_leaves_the_keys`, `bridge_http.rs` `a_key_prefix_sends_puts_and_deletes`, run 47381468400; MQTT **shipped** (`bridge.md`); Kafka tombstone **asserted** (`bridge_live.rs` `live_kafka_tombstones`, ignored in the run, recorded in `bridge.md` §Tests) |
| Kafka: a key with a null payload is a delete; compaction keeps the last value per key | **asserted** - Kafka 3.9 design §Log Compaction (external doc) |
| A compacted topic fed by a prefix bridge is the prefix's latest state if every change was seen | **derived** |
| Prefix properties `etcd_key` (after prefix), `etcd_delivery_key`, `etcd_prefix`, `etcd_event` | **tested** - `bridge.md` §A key prefix; `bridge::mapping::tests::a_key_change`, run 47381468400 |
| Keys under `/q/` are refused as a prefix | **shipped** - `bridge.md` §A key prefix |
| A prefix / queue the node serves to no remote caller is refused, asked as a remote watch, both queue spellings; binary exit 14; listener link refused | **tested** - `bridge.md` §A key prefix; `bridge::node::tests::a_prefix_the_node_keeps_local_is_refused`, `a_queue_the_node_keeps_local_is_refused`, `bridge::tests::run_refuses_a_queue_kept_local`, `bridge_listener.rs` `a_link_to_a_queue_kept_local_is_refused`, run 47381468400 |
| In-process: checked at start and at every change, a reconfigure to local stops the bridge | **tested** - `bridge.md` §A key prefix; `bridge::tests::an_in_process_bridge_stops_once_its_prefix_is_kept_local`, `bridge_delivery.rs` `a_prefix_the_node_keeps_local_is_refused_in_process`, run 47381468400 |
| Over gRPC with no `Config::policy`, nothing is known and nothing refused | **shipped** - `bridge.md` §A key prefix |
| JMS mapping table (TextMessage type 5, BytesMessage type 3, `ID:<uuid>`, `group-id`, `creation-time`, `durable`) | **tested** - `bridge.md` §AMQP 1.0 / JMS; `bridge::mapping::tests::text_value_is_a_text_message`, `binary_value_is_a_bytes_message`, `fixed_body_types_and_grouping`, `raw_key_kept_and_ids_unique`, run 47381468400; correspondence to the OASIS mapping **asserted** (PDF not read) |
| Qpid JMS presents these as native JMS messages | **asserted** - `bridge.md` §Tests ("the listener with Qpid JMS 2.7"); no run read |
| `bridge_body auto`: UTF-8 is TextMessage, else BytesMessage | **tested** - `bridge.md`; mapping unit tests above, run 47381468400 |
| `etcd_*` application properties; target `queue` capability | **shipped** - `bridge.md` §AMQP 1.0 / JMS |
| `bridge_group_by_key` off because Artemis keeps an unlimited group map | **asserted** - `bridge.md` §AMQP 1.0 / JMS (the Artemis default is the crate's statement; Artemis docs not read) |
| Listener: client links are etcd consumers; ack by session mode; closed client gives back; producers refused; SASL PLAIN or ANONYMOUS | **tested** - `bridge.md` §The listener; `bridge_listener.rs` all five, `bridge_listener_outcomes.rs` `a_client_that_acknowledges_in_a_batch`, `wrong_login_and_no_queue_are_refused`, `a_client_without_credit_is_waited_for`, `a_released_message_is_sent_again`, run 47381468400 |
| No TLS on the listener | **not built** - `bridge.md` §TLS and logins, §Built, and not |
| MQTT: QoS 1, not retained, `{address}/{key}`, key escaped to one level; payload format 1; content type; user properties | **tested** - `bridge.md` §MQTT 5; `bridge::broker::mqtt::tests::the_key_is_one_level`, `user_properties`, `bridge_mqtt.rs` `published_in_order_and_acknowledged`, run 47381468400 |
| MQTT PUBACK 0x10 "accepted but there are no subscribers" | **asserted** - MQTT 5.0 spec (external) |
| The bridge takes 0x10 as taken; an unsubscribed message is gone | **shipped** - `bridge.md` §MQTT 5 |
| A persistent session (clean start off, expiry) keeps session state after disconnect | **asserted** - MQTT 5.0 spec, Session Expiry Interval text (external) |
| Artemis keeps messages per topic for its queues | **asserted** - `bridge.md` §MQTT 5 (Artemis docs not read) |
| MQTT refused for good / for now / connection refused | **tested** - `bridge_mqtt.rs` `refused_for_good_goes_to_the_dead_letter_queue`, `refused_for_now_is_sent_again`, `a_connection_refused_holds_the_message`, run 47381468400 |
| Kafka: one record per message, `acks=all`, no compression, key = message key, murmur2 partition, headers, bridge's clock | **tested** - `bridge.md` §Kafka; `bridge::broker::kafka::tests::murmur2_as_kafka`, `record_headers`, run 47381468400; against a real Kafka **asserted** |
| Kafka default partitioner hashes the key | **asserted** - Kafka 3.9 producer configs (external) |
| Topic must exist; bridge waits, never creates; metadata re-read every 5 min and on connect; moved leader retried 2/3 send timeout | **shipped** - `bridge.md` §Kafka |
| `metadata.max.age.ms` default 300000 in Kafka | **asserted** - Kafka 3.9 producer configs (external) |
| No SASL on purpose; a user in the URL refused; IPv6 literal refused | **tested** - `bridge.md` §Kafka; `bridge::broker::kafka::tests::kafka_urls`, run 47381468400 |
| Not built for Kafka: mTLS, compression, batching, idempotent producer | **not built** - `bridge.md` §Built, and not |
| Idempotence = exactly one copy written | **asserted** - Kafka 3.9 producer configs (external) |
| A throttled produce under a client quota is sent again: a duplicate | **shipped** - `bridge.md` §Kafka, §Built, and not |
| No offset from the etcd side; index as `etcd_index` header | **shipped** - `bridge.md` §Built, and not |
| HTTP: one POST per message, 2xx taken, body as is, `Content-Type` by `auto` | **tested** - `bridge.md` §HTTP and HTTPS; `bridge::broker::http::tests::a_value_and_its_type`, `bridge_http.rs` `posted_in_order_on_one_connection_and_acknowledged`, run 47381468400 |
| Headers with dashes (nginx drops underscores); percent-encoding so a key cannot make a header; `User-Agent` | **tested** - `bridge.md`; `bridge::broker::http::tests::a_key_cannot_make_a_header`, run 47381468400 (nginx behaviour itself **asserted** from `bridge.md`) |
| Login Basic or bearer; plain `http://` login refused except loopback; a token no header can hold refused | **tested** - `bridge.md`; `http::tests::the_login_header`, `what_a_url_is_refused_for`, `bridge_http.rs` `a_login_and_a_cloudevent`, run 47381468400 |
| No redirect followed; retried and logged | **tested** - `bridge_http.rs` `a_redirect_is_not_followed`, run 47381468400 |
| Log shows only `https://host/...`; user without password masked; `@` after the host refused | **tested** - `http::tests::the_log_shows_no_secret`, `an_at_sign_after_the_host_is_refused_and_written_percent_40`, run 47381468400 |
| Answer body read to 64 KiB / 1 s, dropped, not logged; a slow body never resends a taken message | **tested** - `bridge.md`; `bridge_http.rs` `an_answer_is_taken_whatever_its_body_does`, `a_stalled_body_within_a_short_send_timeout_is_not_sent_again`, run 47381468400 |
| One kept-alive connection; a closed idle one remade with no wait | **tested** - `bridge_http.rs` `a_connection_the_endpoint_closed_costs_no_retry`, run 47381468400 |
| Not built for HTTP: custom headers, HMAC, `Retry-After`, HTTP/2, mTLS | **not built** - `bridge.md` §HTTP and HTTPS, §Built, and not |
| YT Cluster 1.20.10 bundles `etcds` 0.24.0 with the HTTP(S) target | **shipped** - `yt-cluster-lite/tests/release-notes/1.20.10.md` §Bundled |
| TLS checks certificate and name against public roots or only the `?ca=` file's CAs | **tested** - `bridge.md` §TLS and logins; `bridge::broker::kafka::tests::tls_trusts_the_given_ca_or_the_public_roots`, `bridge_http.rs` `over_tls_with_a_private_ca` (see caveat), run 47381468400; AMQP/MQTT over TLS against real brokers **asserted** (`live/security/run.sh`, recorded in `bridge.md`) |
| Roots: webpki on AMQP and Kafka, system store on MQTT; `?ca=` excludes the system store | **shipped** - `bridge.md` §TLS and logins, §Tests; the system-store exclusion is in `live/security` (**asserted**) |
| A CA file of two certificates works for a rotation | **asserted** - `bridge.md` §Tests (live security, MQTT); no run read |
| `amqps://` is TLS from its first byte, port 5671 | **tested** - `bridge.md`; `bridge::broker::amqp::tests::amqps_is_tls_from_the_first_byte`, run 47381468400 |
| AMQP 1.0 security §5.2.1: a pure TLS server, `amqps`, port 5671 | **asserted** - AMQP 1.0 core security §5.2.1 (external spec) |
| Artemis, RabbitMQ, Azure Service Bus serve TLS-first; a broker wanting the TLS header is not served | **asserted** - `bridge.md` §TLS and logins, §Embedding (vendor docs not read) |
| Login percent-decoded; SASL PLAIN on AMQP, CONNECT on MQTT, none on Kafka | **tested** - `bridge.md`; `bridge::broker::amqp::tests::an_amqp_login_is_decoded_and_out_of_the_url`, run 47381468400 |
| Refused at start: unreadable / empty CA file, `ca` on a plain scheme, other options on AMQP/MQTT | **tested** - `bridge::broker::tests::a_ca_on_amqps_and_mqtts_and_nothing_else`, `kinds_and_urls`, run 47381468400 |
| No mTLS anywhere; no TLS on the listener | **not built** - `bridge.md` §TLS and logins |
| YT Cluster: a listener beyond loopback needs a login | **tested** - `agent.md` §In YT Cluster; `release-notes/1.20.8.md`; nightly `20261204-050027` `unit` `state::bridge::tests::an_open_listener_stays_on_this_host` |
| CloudEvents 1.0 binary mode; attribute table; prefix `source` / `type` `.put`/`.delete` | **tested** - `bridge.md` §CloudEvents, §A key prefix; `bridge::cloudevents::tests::attributes_of_a_delivery`, run 47381468400 |
| Bindings: AMQP `cloudEvents_`, MQTT user properties, Kafka `ce_`, HTTP `ce-` | **tested** for AMQP, MQTT, HTTP - `bridge::mapping::tests::cloudevents_in_the_amqp_binding`, `bridge_mqtt.rs` `a_cloudevent_as_user_properties`, `http::tests::cloudevents_in_the_http_binding`, run 47381468400; Kafka `ce_` **asserted** (`bridge_live.rs`, ignored in the run, recorded in `bridge.md`) |
| AMQP binding allows `cloudEvents_` or `cloudEvents:`, underscore preferred for JMS 2.0 | **asserted** - CloudEvents AMQP protocol binding (external spec) |
| MQTT binding: names unchanged as user properties; binary mode MQTT 5 only | **asserted** - CloudEvents MQTT protocol binding (external spec) |
| Kafka `ce_`, HTTP `ce-`; `datacontenttype` to the content type | **asserted** - CloudEvents Kafka and HTTP bindings (external spec) |
| `etcd_*` stay on AMQP; extensions replace them on MQTT and Kafka | **shipped** - `bridge.md` §CloudEvents |
| Written by hand, no SDK; structured mode and protobuf not built | **not built** - `bridge.md` §Built, and not |
| CloudEvents SDKs and Spring listeners named as readers, never run | **asserted** - `bridge.md` §Built, and not, last paragraph |
| The bridge is in `ytserv-all`; the regular `ytserv` warns when `bridge_*` rows are set | **tested** - `release-notes/1.20.8.md`; warning at `nightly/logs/20261204-050027/unit.log` line 19016 |
| 16 node-level `bridge_*` settings, per node as `<name>@<uuid>` | **shipped** - `release-notes/1.20.8.md`; `bridge.rs` module comment; `36b_skv_bridge.sh` `bridge_set` |
| The broker's password is a secret's name (`bridge_to_secret`, `bridge_listen_password_secret`), opened in `ytserv`; rows hold the name | **tested** - `agent.md` §In YT Cluster; `release-notes/1.20.8.md`; nightly `unit` `the_login_is_the_secret_in_the_url`, `a_queue_bridge_logs_in_with_the_secret`, `a_listener_takes_its_password_from_the_secret` |
| A password in `bridge_to` refused; a secret named with the store off refused | **tested** - `bridge.rs` `plan`; nightly `unit` `a_password_in_bridge_to_is_refused` (store-off refusal **shipped**, no test name read for it) |
| Empty `bridge_consumer` is the node's own stable UUID; a given one must be per node | **tested** - `agent.md` §In YT Cluster; nightly `unit` `a_consumer_given_is_each_nodes_own` |
| In-process `Config::node`: dials no etcd port; node policy refuses `/secret/` | **tested** - `agent.md` §In YT Cluster; nightly `unit` `a_prefix_under_secret_is_refused` |
| One bridge per node, one task | **tested** - `bridge.rs` module comment; nightly `unit` `the_manager_keeps_one_bridge_at_a_time` |
| Rebuilt on a setting or secret value change; retried every 10 s while not starting | **tested** - `agent.md` §In YT Cluster; nightly `unit` `the_fingerprint_follows_the_secrets_in_use`, `a_secret_that_does_not_open_is_tried_again`, `the_supervisor_runs_restarts_and_waits` |
| A failure that stops standalone `etcds` (15) is a retried bridge inside `ytserv` | **derived** - `bridge.rs` `supervise` ("after `again` when it does not start yet or ended") against `bridge.md` exit 15 |
| Send timeout capped at an hour in the cluster | **tested** - `bridge.rs` `SEND_TIMEOUT_MAX`; nightly `unit` `the_send_timeout_is_bounded` |
| `yt_info('E')` `bridge`: `off`, `running #N`, `waiting:`, `refused:`, password masked; `yt_info('c')` masks URL passwords | **shipped** - `release-notes/1.20.8.md`; `36b_skv_bridge.sh` B3; nightly `unit` `a_stopped_bridge_leaves_no_status_behind`, `an_endpoint_has_no_address_in_its_status` cover parts (**tested** for those) |
| `running #N` counts builds, not concurrent bridges | **derived** - from one bridge per node (`manage`) and the rebuild rule |
| e2e workflow builds with every feature; every bridge suite passed in run 47381468400 | **tested** - `e2e.yml` (`--all-features`); run log |
| The crate's test brokers are its own, so in-process tests prove the bridge against its own reading of the protocols | **derived** - `bridge.md` §Tests ("a minimal AMQP broker", "a small MQTT 5 broker of its own") |
| The nightly `deps` suite builds default features, so it does not test the bridge | **tested** - `deps.log` line 158 (`cargo test --workspace --lib --bins`), `Cargo.toml` default = [] |
| `bridge_live.rs` reads back from real brokers; ignored in run 47381468400 | **shipped** - `bridge.md` §Tests; run log (4 ignored) |
| `live/security/run.sh` must-work and must-be-refused lists | **shipped** - `bridge.md` §Tests (script exists, `live/security/run.sh`); results **asserted** |
| Run against Artemis 2.42, Mosquitto 2.0, Kafka 3.9 (PLAINTEXT; SSL in security), listener with Qpid JMS 2.7 | **asserted** - `bridge.md` §Tests last paragraph; no log read |
| `36b_skv_bridge.sh` B1-B8: MQTT only, `ytserv-all` only, by hand, not in the nightly | **shipped** - `topology/36b_skv_bridge.sh` header and SKIP line; no run read |
| No cluster test of AMQP, Kafka, HTTP or the sge-roll-to-CI path | **shipped** (absence) - `topology/` holds one bridge file |
| A schema roll's outcome goes to `sge_notify_queue` for a bridge to forward | **shipped** - `release-notes/1.20.10.md`; `agent.md` §In YT Cluster |
| One way: nothing ingests from a broker into etcd; listener producers refused | **tested** for the producer refusal (`bridge_listener.rs` `a_producer_link_is_refused`, run 47381468400); absence of ingestion **shipped** (no source describes it) |
| The dead-letter queue has no stated bound | **shipped** (absence) - `bridge.md`, `agent.md` state none |
| No number exists for the bridge | **shipped** (absence) - no bridge figure in `yt-cluster-lite/tests` benchmark documents (outline's check of `BENCH.md`, `cluster-test1..3.md`; not re-read) |
| One bridge per process and URL; two queues need two `bridge::run` calls, undocumented | **derived** - `bridge.md` settings and §Embedding |
| Chapter 01: the bridge is an interface to a durable log, not a replacement; earned only once taken | **derived** |
