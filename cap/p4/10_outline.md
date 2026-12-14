---
published: false
---

# 4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 35 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **A bridge is one source, one target, and a consumer that acknowledges
   last**
   Settles the shape before any protocol: the bridge is an ordinary etcd queue
   consumer that sends each message on and deletes its delivery key only after
   the other side took it; exactly one of `bridge_queue`, `bridge_prefix`,
   `bridge_listen`, none means no bridge, a setting the chosen mode does not
   use is refused rather than ignored, and the refusals happen before the node
   starts - exit code 14 (ETCD-E104, E105 without the feature), 15 when a
   bridge fails for good and stops the node, 16 when it does not stop in
   `bridge_send_timeout` + 10 s; from `etcd/bridge.md` opening, its settings
   table and the paragraph under it, with the `bridge_*` row of
   `etcd/agent.md` §Running it standalone for the binary-versus-embedder
   split.

2. **What counts as taken, on each of the four wires**
   Publishes the per-wire definition of the acknowledgement - AMQP `accepted`,
   MQTT PUBACK, Kafka's offset with `acks=all`, HTTP 2xx, and on the listener
   the JMS client's own acknowledge - and the at-least-once rule that follows,
   including the three delete retries, the resend 1 s doubling to 60 s, and
   the one `message_id` that is the same on every resend of a delivery and new
   when etcd hands the message out again; `etcd/bridge.md` §Delivery.

3. **Refused for good, retried, or dead-lettered**
   Settles the failure classification as four published tables rather than a
   policy: the AMQP rejection conditions, MQTT PUBACK reasons, Kafka error
   codes and HTTP statuses that mean the message will never do, against
   everything else that is retried on purpose - 401, 403, 404 among them, so
   nothing is dropped because a token expired - and the rule that without
   `bridge_dead_letter` even a malformed message is retried forever and holds
   the line behind it, the dead-letter queue being itself a memory-only etcd
   queue; `etcd/bridge.md` §Delivery and §HTTP and HTTPS, with the memory-only
   property from `etcd/queue.md`.

4. **In order, one at a time - and etcd, not the bridge, holds what is
   unacknowledged**
   Settles where the ordering guarantee comes from and what it costs: messages
   go out in etcd's order, the next waits for the one before, `bridge_buffer`
   is 64 deliveries, an endpoint or broker that is down holds its queue, and
   the hold is the watch stream - a new stream gets the messages from etcd
   again and what the old one held is dropped rather than sent, while a bridge
   that cannot take more is dropped as a slow consumer (ETCD-E052) and watches
   again; `etcd/bridge.md` §Delivery, with the stream-release and
   slow-consumer mechanics in `etcd/agent.md` §Queues and `etcd/queue.md`.

5. **A watched prefix is not a queue: nothing is acknowledged, nothing is
   replayed**
   Settles the second source's weaker contract: with `bridge_prefix` the keys
   stay, nothing is acknowledged, a change while the bridge is down or while
   etcd dropped its watch as slow (2 s, ETCD-E085) is simply missed, a put
   carries the value and a delete carries none - an empty AMQP body, an empty
   MQTT payload, and on Kafka a tombstone so a compacted topic keeps each
   key's last value - and keys under `/q/` are refused as a prefix;
   `etcd/bridge.md` §A key prefix, with ETCD-E085 from `etcd/agent.md`
   §Queues.

6. **What the node refuses to let out**
   Settles the policy gate as the bridge's one security-relevant refusal: a
   prefix or queue the node serves to no remote caller is refused, asked
   exactly as a remote caller's watch of it would be asked, in both queue
   spellings, checked at start by the binary and against `Config::policy` or
   the node itself in-process - at the start and at every change sent, so a
   reconfigure that makes the prefix local stops a running bridge - while over
   gRPC with no policy nothing is known and nothing refused; `etcd/bridge.md`
   §A key prefix, the `bridge_*` row of `etcd/agent.md`, and the `/secret/`
   case in `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge in ytserv-all.

7. **The JMS mapping, and the listener that needs no broker**
   Settles what a JVM application actually receives: the OASIS
   amqp-bindmap-jms mapping row by row (TextMessage against BytesMessage under
   `bridge_body auto`, `JMSMessageID` per delivery, `JMSXGroupID` only with
   `bridge_group_by_key`, which is off because Artemis keeps an unbounded
   group-buckets map, and the `etcd_*` application properties), then the
   listener mode where the bridge is the AMQP peer, each consumer link is an
   etcd consumer of its own, the acknowledge follows the JMS session's mode, a
   dropped client's messages go back to the line, producers are refused and
   there is no TLS; `etcd/bridge.md` §AMQP 1.0 / JMS and §The listener.

8. **MQTT and Kafka each give up something the queue had**
   Settles the two broker targets by what they subtract: MQTT publishes QoS 1,
   not retained, to `{address}/{key}` with the key percent-escaped to one
   topic level, and is not a queue - a PUBACK of no matching subscribers is
   taken and the message is gone unless a persistent session was subscribed
   first; Kafka is one record per message with `acks=all`, the key partitioned
   by murmur2 so a Java producer and the bridge agree, the topic must already
   exist, metadata is re-read every 5 minutes, there is no SASL on purpose and
   a user in the URL is refused, and compression, batching, mTLS and the
   idempotent producer are not built - a throttled produce under a client
   quota being one more duplicate inside the same at-least-once rule;
   `etcd/bridge.md` §MQTT 5, §Kafka and §Built, and not.

9. **HTTP is the webhook target, and its rules are about secrets**
   Settles the fourth wire: one POST per message, the value as the body with
   no template, `Content-Type` from `bridge_body`, headers written with dashes
   because nginx drops an underscore, one connection kept alive with the
   answer's body read to 64 KiB and 1 s then dropped so a slow body never
   resends a taken message, no redirect followed because the POST carries a
   login, a login over plain `http://` refused except to loopback, an `@`
   after the host refused, and the URL logged only as `https://host/...`
   because its path can be the secret; `etcd/bridge.md` §HTTP and HTTPS, with
   the HTTP target's arrival dated in
   `yt-cluster-lite/tests/release-notes/1.20.10.md`.

10. **TLS trust is the `?ca=` file, and there is no mTLS**
    Settles the thesis's TLS-and-logins half: `amqps://`, `mqtts://`,
    `kafkas://` and `https://` check the certificate and the name against the
    public roots or, with `?ca=`, against that file's CAs only - webpki's
    roots on AMQP and Kafka, the system store on MQTT - `amqps://` is TLS from
    its first byte per AMQP 1.0 core 5.2.1, the login is the URL's
    percent-decoded `user:password@` as SASL PLAIN or MQTT CONNECT while Kafka
    takes none, a CA file may hold two certificates for a rotation, and a
    client certificate and TLS on the listener are not built; `etcd/bridge.md`
    §TLS and logins, §The listener, with the rotation note in
    `etcd/release-notes/0.23.0.md`.

11. **CloudEvents is an envelope, not a fifth wire**
    Settles the item the chapter title lists last: `bridge_cloudevents` writes
    CloudEvents 1.0 binary content mode into each of the four protocol
    bindings - `cloudEvents_` application properties on AMQP, user properties
    on MQTT, `ce_` headers on Kafka, `ce-` headers on HTTP - with the
    attribute table, `source` becoming the prefix and `type` taking
    `.put`/`.delete` in prefix mode, the `etcd*` extensions replacing the
    `etcd_*` properties on MQTT and Kafka but not on AMQP, and structured mode
    and protobuf not built; written by hand with no SDK; `etcd/bridge.md`
    §CloudEvents and §Built, and not.

12. **In the cluster, the bridge is config rows and a secret's name**
    Settles how the same bridge is operated inside YT Cluster rather than from
    a command line: node-level `bridge_*` rows in the configuration, the
    broker's password never a setting but the name of a secret
    (`bridge_to_secret`, `bridge_listen_password_secret`) opened in ytserv's
    memory because etcds cannot open the store, a plain password in
    `bridge_to` refused, the bridge rebuilt when a setting or its secret's
    value changes and retried every 10 s while it does not start,
    `Config::node` so it dials no etcd port and only the broker, and its state
    a `yt_info('E')` `bridge` row reading `off`, `running #N`, `waiting:` or
    `refused:` with the password masked; `etcd/agent.md` §In YT Cluster,
    `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge in ytserv-all, and
    `yt-cluster-lite/tests/release-notes/1.20.8.md`.

13. **What has been run against a real broker, and what has only been read**
    States the evidence with R2 tags instead of implying coverage: the
    in-process suites per target (`bridge_delivery`, `bridge_failures`,
    `bridge_listener`, `bridge_listener_outcomes`, `bridge_http`,
    `bridge_mqtt`, `bridge.rs`), `bridge_live` against ActiveMQ Artemis 2.42,
    Mosquitto 2.0 and Kafka 3.9 (a PLAINTEXT smoke test only),
    `live/security/run.sh` with its must-work and must-be-refused lists read
    back by Python clients, Qpid JMS 2.7 as the only JVM client actually run -
    Spring's listeners and the CloudEvents SDKs are named as readers of these
    shapes and were never run - and in the cluster a single end-to-end test,
    MQTT only, by hand on ytserv-all:
    `yt-cluster-lite/tests/topology/36b_skv_bridge.sh` assertions B1 to B8;
    `etcd/bridge.md` §Tests and that script's header.

14. **Where the argument fails**
    Concedes the real limits: the bridge is one-way, so nothing ingests from
    Kafka, MQTT or AMQP into an etcd queue and the listener's producers are
    refused outright; the durable log it reaches is still somebody else's, and
    the queue feeding it is memory-only, so a dispatcher's node restart loses
    what was never sent; the dead-letter queue is memory-only with no stated
    bound; ordering means one message at a time per bridge with one target URL
    and no batching; there is no mTLS anywhere and no TLS on the listener; and
    not one number exists for any of it - `etcd/bridge.md` §Built, and not,
    §Delivery, `etcd/agent.md` §Known gaps, and the absence of any bridge
    figure in `yt-cluster-lite/tests/BENCH.md` and `cluster-test1..3.md`.

15. **What follows**
    Hands over: chapter 11 is the one target that is not a wire out but a sink
    inside - ClickHouse queues and the shadow cluster, where a `ch:` queue has
    no consumer at all - and chapter 18 is where the choice between exporting
    a message and storing the row is made as placement; `etcd/clickhouse.md`
    and the plan's rows for chapters 11 and 18.

## What no source provides

- No number exists for the bridge anywhere: no throughput, no per-message
  latency, no comparison between the four targets, and nothing on what strict
  one-at-a-time ordering costs. `yt-cluster-lite/tests/BENCH.md` and
  `cluster-test1..3.md` do not touch it, so under R3 the chapter may describe
  the ceiling and may not price it - every performance sentence has to be
  qualitative.
- No inbound path is documented. Nothing consumes from a broker into an etcd
  queue; `etcd/release-notes/0.22.1.md` says a queue or prefix is "carried to
  a broker and back", and the only thing behind "and back" is the AMQP
  listener serving consumers that read etcd - its producers are refused. A
  reader wanting Kafka-to-cluster ingestion has no answer in these sources.
- No bound on the dead-letter queue, and none on bridge memory. The DLQ is an
  ordinary memory-only etcd queue; no source states a size limit, a reaping
  rule, what happens when nothing drains it, or whether a poison storm can
  exhaust a node.
- Cluster-level end-to-end coverage is one target.
  `topology/36b_skv_bridge.sh` tests MQTT only, by hand, on ytserv-all, and is
  not in the nightly; there is no cluster test of the AMQP, Kafka or HTTP
  targets, and none of the sge-notify-queue-to-CI path that
  `yt-cluster-lite/tests/release-notes/1.20.10.md` advertises.
- No third-party application has been run but one. Spring `@JmsListener`,
  Spring Integration MQTT, Spring Kafka, `python-qpid-proton`, `paho-mqtt`,
  `confluent-kafka` and the CloudEvents SDKs are named as readers of these
  shapes; only Qpid JMS 2.7 and the project's own Python clients in
  `live/security/python/` were actually run, and Kafka's read-back in
  `bridge_live` is a PLAINTEXT smoke test.
- Nothing says how to export two queues from one node. Every source describes
  exactly one bridge per node process - one source, one target URL - and
  `running #N` counts rebuilds, not concurrent bridges. An embedder may call
  `bridge::run` more than once, but no source states that, bounds it, or gives
  an operating procedure.
- No pillar covers the bridge. `vkrinitsyn.github.io/yt/pillars.md` has no
  mention of a bridge, Kafka, JMS, MQTT or CloudEvents, so unlike most Part 4
  chapters this one has no pillar to cite as the product-level claim and must
  stand on the subsystem docs alone.
- No operator-facing diagnosis story. `yt_info('E')` `bridge` gives four
  states and `yt_info('c')` masks passwords, but no source gives the log
  lines, the error-code list (ETCD-E110 on is referred to, never enumerated)
  or a worked example of finding out why a bridge reads `waiting:`.

## In the contract, in no source read

- "Five wires" is not what the sources contain. They give four outbound
  protocols - AMQP 1.0, MQTT 5, Kafka, HTTP(S) - plus one inbound-serving AMQP
  listener; CloudEvents is an envelope written into each of the four bindings,
  not a transport. The count reaches five only by counting the listener or
  CloudEvents as a wire, and the chapter has to say which rather than letting
  the title's five stand.
- "One prefix" has no fan-out mechanism behind it. There is no single prefix
  feeding several wires: the etcd side is exactly one of a queue, a key prefix
  or a listener, per bridge, to exactly one target URL. If the plan's phrase
  means one etcd-side source for any wire, that is supported; if it means one
  prefix broadcast to five destinations, no source describes it.
- The fate of a bridge's in-flight messages when the dispatcher's node (not
  the bridge) restarts is nowhere stated for the bridge path. It is derivable
  - `etcd/agent.md` §Known gaps says no messages survive a restart of their
  dispatcher's node, and `etcd/bridge.md` says the etcd stream is the hold -
  but the chapter must tag that sentence derived rather than quote a source
  for it.
- CloudEvents appears in no release note in either repository, although
  `etcd/bridge.md` documents it and the crate's tests cover it on HTTP, MQTT
  and Kafka. The chapter can call it built and tested from the crate's own
  evidence; it cannot call it released, and must not imply a published date it
  has.
- Whether the HTTP target is in a published etcds release is not stated by
  etcds itself: no `etcd/release-notes/*.md` mentions it, and only
  `yt-cluster-lite/tests/release-notes/1.20.10.md` dates it, as etcds 0.24.0
  bundled on 2026-11-04. The chapter's status sentence has to rest on the
  cluster's note, not the crate's.

## On the sources

Read in full: `etcd/bridge.md` (27.7 KB, dated 2026-11-03) - the primary and a
genuine contract document: it states per target what is built, what is not
built, what is refused at start and what counts as a permanent versus a
transient failure, which is why this chapter's adequacy is abundant rather
than sufficient. Also read: `etcd/queue.md` in full (the consumer contract the
bridge is a client of, including the acknowledge-on-commit rule, ETCD-E052 and
the forwarded-message gap); `etcd/agent.md` §§What it is, Supported API, Keys,
the settings table (its `bridge_*` row, `local_only_prefix`, `peer_token` and
the environment-variable rule for `bridge_listen_password`), Queues,
ClickHouse queues, In YT Cluster (the `state/bridge.rs` wiring,
`bridge_to_secret`, the rebuild on rotation, `yt_info('E')` `bridge`, and the
sge-worker message that a bridge may forward to a CI), Known gaps;
`etcd/version.md` (0.25.1, "not published yet": the bridge's password from the
environment, a secret on the command line warned of, ETCD-E227);
`etcd/release-notes/0.22.1.md` (bridges arrive 2026-10-29, the crate having
been etcd2jms until that day), `0.23.0.md` (credentials and certificates from
files, a CA file of two during a rotation), `0.24.0.md`, `0.25.0.md`,
`0.25.1.md`.  Cluster side: `yt-cluster-lite/tests/release-notes/1.20.8.md`
(published 2026-11-02: the bridge in ytserv-all, 16 node-level `bridge_*`
settings, passwords from the secret store by name, the four `yt_info('E')`
states, the `/secret/` refusal, the regular ytserv's warning, and the 0.23.0
bridge fixes including `amqps://` starting TLS and a local queue not being
bridged out) and `1.20.10.md` (published 2026-11-04: the HTTP/HTTPS target via
etcds 0.24.0, bridge messages in six languages, and the sge roll's outcome
going to `sge_notify_queue` for a bridge to forward). These two are public
(R4: `yt-cluster-lite/tests` is PolyForm Noncommercial, quotable with attribution)
and are the chapter's dating evidence.
`yt-cluster-lite/tests/topology/36b_skv_bridge.sh` read for its header's assertions
B1-B8 and its tail (the rebuild on a secret put, the password absent from
every config row and log, the `/secret/` prefix refused) - the only end-to-end
cluster test, MQTT only, explicitly "by hand" and skipped unless the nodes run
ytserv-all.  Internal, used for mechanism only per R4:
`yt-cluster/ytserv/skv-secrets.md` §"The etcds bridge in ytserv-all (built)" -
the secret-name-not-setting rule, the different rotation semantics of
`bridge_to_secret` (the value a client takes) against
`bridge_listen_password_secret` (the value clients have now), the refusal of a
password written into `bridge_to` since 1.21.7, the in-process `Config::node`
so no port 7421 is dialled, the listener needing a login beyond loopback, and
the one "Not built" item: the broker's CA comes from a PEM file, not from skv.
Nothing dated, owner-attributed or deliberative from that file will be
reproduced.  Checked and empty: `vkrinitsyn.github.io/yt/pillars.md` contains
no bridge, Kafka, JMS, MQTT or CloudEvents mention;
`yt-cluster-lite/tests/BENCH.md` mentions "bridge" only about Pushgateway;
`topology/` has exactly one file matching bridge. House style and section
shape taken from `cap/p1/16-consistency-as-configuration.md` (29.9 K, 13 H2
sections, closing with "Where the argument fails" and "What follows") and the
part's one written chapter, `cap/p4/01-the-glue-moved-into-the-database.md`,
which names this chapter in advance as "an interface to the durable log you
are already running, not a replacement for it" - a sentence this chapter must
earn, and the reason the one-way limitation belongs in "Where the argument
fails" rather than being left implicit. Russian section titles follow
`cap/ru/p1/16-consistency-as-configuration.md`: sentence case, no guillemets
in headings, " - " for the dash, and the standing renderings «Где довод не
работает» and «Что дальше».

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Мост - это один источник, одна цель и потребитель, который подтверждает
   последним
2. Что считается принятым на каждом из четырёх проводов
3. Отказано навсегда, повтор или очередь недоставленных
4. По порядку и по одному, а неподтверждённое держит etcd, а не мост
5. Наблюдаемый префикс - не очередь: ничего не подтверждается и ничего не
   повторяется
6. Что узел отказывается выпускать наружу
7. Отображение в JMS и слушатель, которому не нужен брокер
8. MQTT и Kafka отнимают у очереди каждый своё
9. HTTP - цель-вебхук, и его правила - про секреты
10. Доверие TLS - это файл `?ca=`, и mTLS нет
11. CloudEvents - конверт, а не пятый провод
12. В кластере мост - это строки конфигурации и имя секрета
13. Что прогнали против настоящего брокера, а что только прочитали
14. Где довод не работает
15. Что дальше
