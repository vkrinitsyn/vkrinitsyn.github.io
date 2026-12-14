---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "10"
order: 410
title: "The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents"
permalink: /cap/4/10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents/
---

# 10. The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents

> Chapters 07 and 09 left the cluster's queue where it is: in one node's
> memory, at least once, with nothing kept across a restart of its
> dispatcher. This chapter carries that queue, or a watched key prefix, out
> of the node to a system that does keep things - a JMS queue over AMQP 1.0,
> an MQTT 5 topic, a Kafka topic, or an HTTP(S) endpoint - and, as a fifth
> shape, lets JMS clients connect to the node itself with no broker between.
> CloudEvents is not a wire of its own; it is an envelope written into each
> of the four. The bridge is one source, one target and one consumer that
> acknowledges last, and on each wire "taken" means something different. The
> reader should finish able to say, for each wire, what counts as delivered,
> what is retried and what is set aside for good, how the broker's
> certificate and login are checked, what the node refuses to let out, and
> which of this has been run against a real broker and which has only been
> read.

## A bridge is one source, one target, and a consumer that acknowledges last

`etcds` carries the bridge as a build feature, `bridge`, off by default and
published with the crate on crates.io. Its guide states the shape in one
sentence: the bridge consumes `/q/{queue}` like any etcd queue consumer,
sends each message on, and deletes its delivery key only after the other
side took it. Chapter 07 placed the acknowledgement after the work's commit;
here the work is a send, and the commit is the other side's answer.

The etcd side is exactly one of three settings, and the target is one URL:

| setting | the bridge is |
|---|---|
| `bridge_queue` | a consumer of one etcd queue, sending to `bridge_to` |
| `bridge_prefix` | a watcher of one key prefix, sending each change to `bridge_to` |
| `bridge_listen` | an AMQP 1.0 peer on `host:port`, serving JMS clients; no `bridge_to` |

None of the three means no bridge. More than one, or a setting the chosen
mode does not use - `bridge_address` with `bridge_listen`,
`bridge_listen_user` with a queue - is refused rather than ignored, and the
refusal comes before the node starts: exit code 14 with `ETCD-E104`, or
`ETCD-E105` from a binary built without the feature. Chapter 06 listed the
standalone binary's exit codes; three belong to the bridge. A bridge that
ends on its own has failed for good and stops the node (15). The signal
that stops the node stops the bridge, and what it had not acknowledged goes
back to etcd's line; a bridge not stopped within `bridge_send_timeout` plus
10 s exits 16.

The remaining settings shape the send: `bridge_address` (the AMQP address,
MQTT topic prefix or Kafka topic, defaulting to the queue's name),
`bridge_consumer` (the consumer's UUID in the queue registry, random by
default), `bridge_body` (`auto`, `text`, `bytes`), `bridge_group_by_key`,
`bridge_cloudevents` and `bridge_ce_type`, `bridge_dead_letter`,
`bridge_buffer` (64) and `bridge_send_timeout` (30 s, both to connect and
for one message to be taken).

The binary reaches its own node over gRPC at its first client URL. A
program that embeds the node can instead hand the bridge the node itself
(`Config::node`); the bridge then watches and writes in-process, with no
connection to make and no client listener to dial. That is how YT Cluster
runs it, later in this chapter. The `bridge_*` settings are the binary's: an
embedder of the node gets no bridge from them and calls `bridge::run` or
`listener::listen` itself. **Shipped**; the refusals and the binary's start
and stop are **tested** (below).

## What counts as taken, on each of the four wires

The rule is the same everywhere - acknowledged after the other side took it
- and "took" is each protocol's own word:

| wire | taken when |
|---|---|
| AMQP 1.0 | the broker settles the delivery `accepted` |
| MQTT 5 | the broker answers the QoS 1 publish with a PUBACK |
| Kafka | the broker returns the record's offset for a produce with `acks=all` |
| HTTP(S) | the endpoint answers 2xx |
| the listener | the JMS client acknowledges, by its session's mode |

Each is the protocol's documented meaning, not the bridge's invention. The
AMQP 1.0 core specification calls `accepted` the outcome that "indicates
successful processing at the receiver". MQTT 5 calls QoS 1 at least once:
messages "are assured to arrive but duplicates can occur". Kafka's producer
reference says that with `acks=all` "the leader will wait for the full set
of in-sync replicas to acknowledge the record".

Anything short of that is not acknowledged: the other side down, the
connection lost, a refusal for now, or no answer within the send timeout.
The message is sent again, 1 s doubling to 60 s apart. A delete that fails
after the message was taken is tried three times; after that the message
comes back from etcd when the stream closes, and is sent again.

So the bridge is at least once by construction, and it says so. A message
taken whose delete did not reach etcd, or one sent on a timeout that the
other side did in fact take, arrives twice. Every send of one delivery
carries the same message id - `message-id` `ID:<uuid>` on AMQP, a
`message_id` property or header elsewhere - so a consumer can drop a resend
after a timeout. A message that etcd hands out again, after the bridge's
stream closed, gets a new id. The id deduplicates the bridge's own retries;
it does not deduplicate the queue's redelivery, and a receiver that must not
act twice keeps an id of its own in the body. **Shipped**; the resend with
the same id is **tested** on AMQP and HTTP.

## Refused for good, retried, or dead-lettered

Some answers mean the message itself will never do. The bridge publishes
which, per wire, as a table rather than a policy:

| wire | for good | retried |
|---|---|---|
| AMQP | rejected `decode-error`, `invalid-field`, `not-implemented`, `message-size-exceeded` | other rejections, `released`, `modified` |
| MQTT | PUBACK `topic name invalid`, `payload format invalid`; over the broker's maximum packet size | other PUBACK reasons, `quota exceeded` and `not authorized` among them |
| Kafka | `MESSAGE_TOO_LARGE`, `CORRUPT_MESSAGE`, `INVALID_RECORD`, `RECORD_LIST_TOO_LARGE` | other broker errors |
| HTTP | 400, 413, 415, 422, 431 | every other answer that is not 2xx: 401, 403, 404, 408, 429, 3xx, 5xx |

The AMQP column follows the specification's words. `decode-error` is "Data
could not be decoded", `message-size-exceeded` is "a larger message than is
supported on the link", while `released` says the message "was not (and
will not be) processed" and may go to another consumer - a statement about
this attempt, not about the message.

The HTTP column carries the choice that is easiest to get wrong. An expired
token (401, 403) or an endpoint in the middle of a deploy (404) is fixed on
the other side, after which the message lands, so those are retried and
hold the line. Nothing is dropped because a token ran out.

A message refused for good - and, with `bridge_body text`, a value that is
not UTF-8 - goes to the dead-letter queue, `/q/{dead-letter}/p/{key}`, and
is acknowledged after that put. Without `bridge_dead_letter` it is retried
like any other failure, forever, and holds every message behind it. The
dead-letter queue is itself an ordinary etcd queue, memory only like the
rest, and a dead-letter put that fails keeps the original message rather
than dropping it. **Shipped**; each row's handling and the kept message are
**tested** in-process.

## In order, one at a time - and etcd, not the bridge, holds what is unacknowledged

Messages go out in the order etcd delivered them, and the next waits for the
one before. That is chapter 07's order - the dispatcher's arrival order -
carried across, and it is why a bridge has one target URL and no batching: a
second message in flight could land before the first.

The cost is that a target that is down holds its queue, as a broker that is
down does. `bridge_buffer`, 64 deliveries by default, is how much the bridge
takes from etcd ahead of the other side. Past it, etcd sees a consumer that
does not take what it is handed and drains it as a slow consumer
(`ETCD-E052`), the rule chapter 07 described; the bridge watches again once
there is room.

The guide's sentence for this is that the etcd stream is the hold.
Unacknowledged messages stay with the bridge's watch stream. A new stream -
the old one failed, or the bridge restarted - gets them from etcd again, so
what the bridge still held from the old one is dropped, not sent. The bridge
keeps no copy of its own; the queue's dispatcher does. Every wait has a
deadline: the etcd connection is probed by HTTP/2 keepalive every 10 s, each
etcd call has 10 s, the AMQP connection a 60 s idle timeout, MQTT a 30 s keep
alive, and connecting, sending and closing have the send timeout.

It follows that the bridge inherits the queue's one durability gap. Chapter
07 showed that no message survives a restart of its dispatcher's node; a
message waiting there for a bridge whose target is down is lost with it.
**Shipped**; delivery in order across a broker down past the slow-consumer
limit, with every message delivered once and in order, is **tested**. The
loss on a dispatcher restart is **derived** from the two documents; no
source states it for the bridge.

## A watched prefix is not a queue: nothing is acknowledged, nothing is replayed

With `bridge_prefix /config/` the bridge watches the keys under the prefix
and sends each change, in order, to any of the four targets. This is chapter
09's notification carried out of the node, with chapter 09's contract.

- **The keys stay.** Nothing is acknowledged, because nothing was stored for
  the bridge.
- **Nothing is replayed.** A change while the bridge is down, or while etcd
  has dropped its watch as slow (2 s, `ETCD-E085`), is missed. A send that
  fails is retried while the bridge runs.
- **A put carries the value; a delete carries none.** On AMQP the delete is
  an empty `data` body, on MQTT an empty payload, on HTTP an empty body, and
  on Kafka a tombstone - the key with no value, in the key's partition.
  Kafka's design documentation says a record with a key and a null payload
  "will be treated as a delete from the log", and that compaction retains "at
  least the last known value for each message key". A compacted topic fed by
  a prefix bridge is therefore the prefix's latest state, as long as the
  bridge saw every change.
- **The properties name the change.** `etcd_key` is the key after the
  prefix, `etcd_delivery_key` the whole key, and `etcd_prefix` and
  `etcd_event` (`put`, `delete`) take the place of `etcd_queue`.

Keys under `/q/` are queue traffic and refused as a prefix. **Shipped**; a
prefix's puts and deletes sent in order with the keys left in place are
**tested** on AMQP and HTTP, in-process as well as over gRPC.

## What the node refuses to let out

The bridge reads as a local client of its node and writes to somebody else's
system. Chapter 06 showed that a node can keep a subtree local
(`local_only_prefix`) and serve it to no remote caller. A bridge over such a
subtree would carry it out anyway, so the bridge is held to the same policy.

The test is phrased from outside: a prefix is asked as a remote caller's
watch of it would be, and what the node would let that watch see, the bridge
may send. A queue is asked the same way, as a remote consumer's watch, in
both spellings (`/q/{name}/c/{uuid}` and `/queue/{name}/consumer/{uuid}`).
A prefix or queue that fails is refused - by the binary at start, from its
own settings, with exit code 14, and by the listener at each client link,
which is refused and closed.

In-process, the bridge checks against the node's own policy at the start and
at every change it sends, so a reconfigure that makes the prefix local stops
a running bridge. Over gRPC the bridge can know the policy only if the
embedder passes it (`Config::policy`); with none, nothing is known and
nothing refused. The case that matters is Part 3 chapter 05's: with the
secret store on, `/secret/` is local-only, and a bridge of it is refused.
**Shipped**; the refusals of a local prefix and a local queue, over gRPC and
in-process, a listener's link to a local queue, and the stop on a
reconfigure are **tested** in the crate.

## The JMS mapping, and the listener that needs no broker

A JVM application reads the bridge through a JMS provider, and the bridge
writes the AMQP message the way the OASIS AMQP JMS Mapping lays it out, so
Qpid JMS presents it as a native JMS message:

| etcd | AMQP | JMS |
|---|---|---|
| the value as text | `amqp-value` string, `x-opt-jms-msg-type` 5 | `TextMessage` |
| the value as bytes | a `data` section, `application/octet-stream`, type 3 | `BytesMessage` |
| one per delivery | `message-id` `ID:<uuid>` | `JMSMessageID` |
| the key, with `bridge_group_by_key` | `group-id` | `JMSXGroupID` |
| the bridge's clock | `creation-time` | `JMSTimestamp` |
| | `header.durable` | `JMSDeliveryMode` PERSISTENT |

`bridge_body auto` makes a UTF-8 value a `TextMessage` and anything else a
`BytesMessage`, so one queue can carry both and a listener on it takes
`Message`; `text` or `bytes` fixes the type for a listener that expects one.
Application properties `etcd_queue`, `etcd_key`, `etcd_index` (a long, when
the delivery key carries the dispatcher's index) and `etcd_delivery_key`
travel with each message, and the link's target asks for the `queue`
capability, so a broker that creates addresses on demand makes the address
anycast.

`bridge_group_by_key` is off by default for a reason stated in the guide: a
broker pins each group to one consumer, and ActiveMQ Artemis keeps a map of
every group it has seen, unlimited by default, which grows without end when
keys are unique.

With `bridge_listen` the bridge is the AMQP peer, and a JMS client connects
to it as to a broker - `amqp://host:5672` in Qpid JMS, SASL PLAIN with
`bridge_listen_user`, ANONYMOUS without. Each consumer link on queue `X` is
an etcd consumer of `/q/X` of its own, and the message shape is the one
above. A message is acknowledged in etcd when the JMS client acknowledged
it: in `AUTO_ACKNOWLEDGE` once `onMessage` returned, in `CLIENT_ACKNOWLEDGE`
at `acknowledge()`. A consumer that closes, or whose connection drops, ends
its etcd consumer, and what it held goes back to the line. Producers are
refused with `amqp:not-implemented`: a JMS application that wants to send
puts to etcd. There is no TLS on the listener. **Shipped**; accept as
acknowledge, a client leaving with or without a message, a producer refused,
release, reject, no credit and a wrong login are **tested** with an AMQP
client in-process; the listener has been read by Qpid JMS 2.7 only in a run
the guide records (**asserted**).

## MQTT and Kafka each give up something the queue had

Both are brokers, and each subtracts one property the etcd queue had.

**MQTT is not a queue.** Each message is published QoS 1, not retained, to
`{address}/{key}`. `%`, `+`, `#` and `/` in the key are written `%25`,
`%2B`, `%23`, `%2F`, so the key is one topic level and never a wildcard. The
payload is the value; a text value has payload format indicator 1 and
content type `text/plain; charset=utf-8`, anything else
`application/octet-stream`; user properties carry `etcd_queue`, `etcd_key`,
`etcd_index`, `etcd_delivery_key` and `message_id`.

What MQTT gives up is the waiting. The MQTT 5 specification lets a broker
answer PUBACK reason 0x10, "The message is accepted but there are no
subscribers". The bridge takes that as taken, because it is, and a message
nobody subscribed to is gone. The queue's backlog for an absent consumer
does not cross the bridge. A subscriber that must not miss messages connects
first with a persistent session - clean start off and a session expiry, for
which the specification has the server keep the session state after the
connection closes - or the broker is one that keeps messages per topic, as
Artemis does for its queues. **Shipped**; QoS 1 in order with the
acknowledgement, a PUBACK refused for good and for now, and a connection
refused are **tested** against a small MQTT 5 broker in the crate's tests.

**Kafka is a log, and the bridge produces into it plainly.** Each message is
one record on the topic `bridge_address`, produced with `acks=all` and no
compression. The record key is the message key, and the partition is the one
Kafka's default partitioner gives that key - murmur2 - so a Java producer and
the bridge put a key in the same partition and a key's messages stay in
order. Headers carry `content-type`, `etcd_queue`, `etcd_key`, `etcd_index`,
`etcd_delivery_key` and `message_id`; the timestamp is the bridge's clock.

The topic must exist: the bridge reads its partitions on connect and waits,
connecting again, while it is not found, and never asks the broker to create
it. It reads the partitions again every 5 minutes, which is Kafka's own
producer default for `metadata.max.age.ms`, and on every connect. A moved
leader or a vanished partition is retried by the client for two thirds of
the send timeout, then the bridge connects again.

What Kafka's path gives up is the producer features Kafka offers and the
client used does not. There is no login: no SASL, on purpose, and a user in
the URL is refused. Not built: a client certificate, compression, batching
and the idempotent producer. Kafka's reference describes idempotence as the
producer ensuring "exactly one copy of each message is written"; without it
a resend after a timeout can be a second record, with the same `message_id`.
Under a client quota, the client sends a throttled produce again - one more
duplicate inside the same rule. An offset cannot be set from the etcd side;
Kafka assigns it, and the etcd index travels as the `etcd_index` header.
Brokers are a name or IPv4; an IPv6 literal is refused. **Shipped**; the
murmur2 partition, the header set, the URL rules and the refusal classes are
**tested** as unit tests. Against a real Kafka, only a PLAINTEXT smoke test
and an SSL run are recorded (below).

## HTTP is the webhook target, and its rules are about secrets

`http://` and `https://` POST each message to the URL, one at a time, and a
2xx answer is taken. The value is the body as it is, with no template: the
producer writes what the endpoint wants, GitHub's `{"event_type": ...}` for a
dispatch, and a delete under a watched prefix has an empty body.
`Content-Type` under `bridge_body auto` is `application/json` for a JSON
object or array, `text/plain; charset=utf-8` for other text,
`application/octet-stream` for the rest.

The headers are the other targets' properties with dashes: `etcd-queue`,
`etcd-key`, `etcd-index`, `etcd-delivery-key`, `message-id` (and
`etcd-prefix`, `etcd-event` for a prefix), because nginx drops a header with
an underscore. A header value is percent-encoded but for printable ASCII
less `"` and `%`, so a key holding a CR or LF cannot make a header of its
own. `User-Agent` is `etcds/<version>`.

Most of the remaining rules exist because the URL and the POST can carry a
secret:

- **The login** is the URL's `user:password@`, percent-decoded: Basic auth,
  or a bearer token when the user is `bearer`. A login over plain `http://`
  is refused at start unless the host is this machine's loopback, and so is
  a token no header can hold, such as one with a trailing newline.
- **No redirect is followed**, because the POST and its login would go to
  whoever the answer names. A redirect is retried like any answer that took
  nothing, and logged.
- **The path and query are the endpoint's**, sent as they are, `?ca=` on
  `https://` aside. They can hold a secret, as a Slack hook's path does, so
  the log shows only `https://host/...`, and a user with no password is
  masked as well, since it may be the token. An `@` anywhere after the host
  is refused, because it reads as a password cut short; it is written `%40`.
- **The answer's body** is read to its end up to 64 KiB and 1 s, then the
  connection is dropped and the answer kept; it is neither stored nor
  logged, since it can echo a token. The wait stops short of the send
  timeout, so a slow body never makes a taken message go out again.

One connection is kept alive, and one the endpoint closed while idle is
made again before the send, with no wait. Not built: custom headers, an
HMAC signature of the body, `Retry-After` (the backoff is the bridge's, up
to 60 s), HTTP/2 and a client certificate. **Shipped**; YT Cluster's
1.20.10 release note bundles `etcds` 0.24.0 with this target and gives
`bridge_to` an `https://` URL. The order on one connection, each kind of
answer, a redirect, a stalled body, an endpoint away, Basic and bearer
logins with no secret in the log, and TLS with a private CA are **tested**
against a small HTTP server in the crate's tests.

## TLS trust is the `?ca=` file, and there is no mTLS

`amqps://`, `mqtts://`, `kafkas://` and `https://` connect over TLS and check
the certificate and its name - against the public roots, or, with
`?ca=<PEM file>`, against the CAs in that file and nothing else. The public
roots are webpki's on AMQP and Kafka (rustls) and the system's on MQTT
(native-tls); with `?ca=` the system store does not count, which the live
security run checks on a node whose system store does trust the broker. A CA
file may hold two certificates, which is how a broker's CA is rotated with
the bridge running.

`amqps://` is TLS from its first byte, on port 5671. The AMQP 1.0 security
specification, section 5.2.1, describes this alternative establishment: an
implementation "MAY run a pure TLS server, i.e., one that does not expect
the initial TLS-invoking handshake", under the service name `amqps` and
port 5671. The guide names Artemis, RabbitMQ and Azure Service Bus as
serving it; a broker that expects the AMQP TLS header first is not served.

The login is the URL's percent-decoded `user:password@` - `%40` for an `@`,
`%25` for a `%` - sent as SASL PLAIN on AMQP and as the CONNECT user and
password on MQTT. Kafka takes none. Refused at start: a CA file that does not
read or holds no certificate, `ca` on a plain `amqp://`, `mqtt://` or
`kafka://`, and any other URL option on AMQP and MQTT.

Not built anywhere: a client certificate (mTLS), and TLS on the listener.
A target that requires client certificates cannot be reached, and the
listener has no transport encryption at all, so it belongs on loopback or a
network the operator trusts; YT Cluster adds that a listener beyond
loopback must at least ask for a login. **Shipped**; the unit tests of the
URL and CA rules and the HTTP test with a private CA are **tested**; the
live run against real brokers over TLS is recorded and **asserted**.

## CloudEvents is an envelope, not a fifth wire

`bridge_cloudevents` makes each message a CloudEvent 1.0 in binary content
mode: the value stays the payload, and the attributes go into the
protocol's metadata.

| attribute | value |
|---|---|
| `specversion` | `1.0` |
| `id` | the message id's UUID |
| `source` | `/q/{queue}`, or the prefix |
| `type` | `bridge_ce_type`, default `etcd.queue.message`; a prefix's `etcd.kv.put` or `etcd.kv.delete` |
| `subject` | the message key |
| `time` | when the bridge sent it, RFC 3339 |
| `datacontenttype` | `text/plain; charset=utf-8` or `application/octet-stream` |
| `etcdqueue`, `etcdkey`, `etcddeliverykey`, `etcdindex` | extensions (`etcdprefix`, `etcdevent` for a prefix) |

Each attribute is written where that protocol's CloudEvents binding puts
it:

| wire | attributes | `datacontenttype` |
|---|---|---|
| AMQP | application properties `cloudEvents_{name}` | `content-type` |
| MQTT 5 | user properties `{name}` | content type |
| Kafka | headers `ce_{name}` | header `content-type` |
| HTTP | headers `ce-{name}` | header `Content-Type` |

The bindings fix these spellings. The AMQP binding allows `cloudEvents_` or
`cloudEvents:` and says the underscore "SHOULD be preferred" for JMS 2.0
clients and selectors, which cannot use a colon in a property name - which
is why the bridge writes the underscore. The MQTT binding uses the attribute
names unchanged as user properties and supports binary mode on MQTT 5 only.
The Kafka binding prefixes `ce_`, the HTTP binding `ce-`, and both map
`datacontenttype` to the content type rather than to a prefixed header.

On AMQP the `etcd_*` properties stay beside the CloudEvents ones; on MQTT and
Kafka the extensions replace them. The bridge writes the envelope by hand,
with no SDK. Not built: structured content mode, where the event travels as
a JSON document, and protobuf. The CloudEvents SDKs for Java, Python and
Spring Cloud Function are named in the guide as readers of these shapes;
none was run. **Shipped**; the attributes and the AMQP, MQTT and HTTP
bindings are **tested**, the Kafka binding is read back in the live test
whose run is recorded (**asserted**).

## In the cluster, the bridge is config rows and a secret's name

YT Cluster embeds `etcds` in `ytserv`, and the bridge is in `ytserv-all`, the
build that also carries `rppd`. The regular `ytserv` has no bridge; when
`bridge_*` rows are set it logs a warning that names the build to install,
and that warning is in the log of nightly run `20261204-050027`, suite
`unit`.

The 16 `bridge_*` settings are node-level configuration rows named as the
crate's, set for every node or for one node as `<name>@<uuid>`. Two things
differ from the binary.

- **The broker's password is not a setting.** `bridge_to_secret` and
  `bridge_listen_password_secret` name a secret of the cluster's store, and
  `ytserv` opens it in its own memory when it builds the bridge; `etcds`
  cannot open the store. The rows that replicate hold the name only. A
  password written into `bridge_to` is refused, and so is a secret named
  while the store is off. Part 3 chapter 05 took this pattern apart, with
  the different rotation rules for the outgoing login and the listener's,
  and this chapter does not repeat it.
- **An empty `bridge_consumer` is the node's own**, a UUID derived from the
  node and the same at every start, so a restart keeps its registration. A
  `bridge_consumer` given must be each node's own row, because one value for
  every node would make them one consumer.

The bridge runs in-process (`Config::node`), so it dials no etcd port, only
the broker, and the node's policy applies: a prefix under `/secret/` is
refused. There is one bridge per node, run by one task. It is built again
when a setting it reads changes or its secret's value does, and tried again
every 10 s while it does not start - a secret that cannot be read yet, the
broker away. A failure that stops a standalone `etcds` with exit code 15 is,
inside `ytserv`, a bridge waiting to be retried. A listener beyond a
loopback address needs a login. The send timeout is capped at an hour.

The state is a row: `yt_info('E')` `bridge` reads `off`, `running #N`,
`waiting: <why>` or `refused: <why>`, with the password masked, and
`yt_info('c')` masks passwords in URLs. `running #N` counts builds, not
concurrent bridges. **Shipped** in 1.20.8, whose public release note lists
all of this; the node's bridge manager - a password in `bridge_to` refused,
the login from the secret, a secret that does not open tried again, a
prefix under `/secret/` refused, an open listener kept on this host, one
bridge at a time, and the supervisor's restarts - is 20 unit tests that
passed in nightly run `20261204-050027`, suite `unit`. **Tested** in-process.

## What has been run against a real broker, and what has only been read

The evidence comes in three layers, and they are not the same strength.

**In-process, in public CI: tested.** The `etcds` e2e workflow builds with
every feature and ran on 2026-12-04, run 47381468400 at commit `9cffb8e`
(0.25.2). Every bridge suite passed: the binary with `bridge_*` flags and a
config file, stopped by SIGTERM and SIGINT, and its refusals in the
language asked for (7 tests); delivery against a minimal AMQP broker,
in-process and over gRPC (14); brokers and etcd going away, cut and
refusing (7); the HTTP target against a small server of its own (14); the
listener with an AMQP client (5, and 6 on its outcomes); MQTT against a
small broker of its own (5); and the unit tests of the mapping, the
CloudEvents attributes, the URLs and the refusal tables. The test brokers
are the crate's own, so this layer proves the bridge against its reading of
each protocol, not against a broker's. The cluster's nightly `deps` suite
builds `etcds` with its default features, which do not include the bridge,
so it adds nothing here.

**Against real brokers: recorded, not read.** `tests/bridge_live.rs` runs
against real brokers when given their addresses and reads back with clients
of its own; in run 47381468400 its four tests are ignored, as they are
without brokers. `live/security/run.sh` runs each bridge over TLS with a
login against brokers that serve only that, and reads back with Python
clients (paho-mqtt, Qpid Proton, confluent-kafka). Its must-work list is
each target with a CA made for the run and a password holding `@ % ?`, MQTT
with a CA file of two, and the listener with its login; its must-be-refused
list is another CA, the public roots alone, a wrong password with the
message held, a Python client without TLS, a wrong listener login, and a
prefix or queue the node keeps local. The guide records these as run
against ActiveMQ Artemis 2.42 (AMQP and MQTT 5), Eclipse Mosquitto 2.0 and
Apache Kafka 3.9 (PLAINTEXT, and SSL in the security run), with the listener
read by Qpid JMS 2.7. No log of these runs was read for this book:
**asserted**. Spring's JMS, MQTT and Kafka listeners and the CloudEvents
SDKs are named as readers of these shapes and have not been run.

**In the cluster: one script, by hand.** `topology/36b_skv_bridge.sh` in
`yt-cluster-lite/tests` sends one node's queue to a Mosquitto broker that
requires a login, its password a secret of the store. Its eight assertions
cover the store and the broker set up, the bridge running on that node only
with the password masked in its status, a message reaching a subscriber,
the password in no configuration row and no node's log, a wrong password
refused with the message held and delivered once the right secret is named,
a prefix under `/secret/` refused, and a changed secret taken up with no
setting changed. It runs on `ytserv-all` only, by hand, and is not in the
nightly; no run of it is cited here. **Shipped**. There is no cluster test
of the AMQP, Kafka or HTTP targets, and none of the path that sends a
schema roll's outcome to a CI.

## Where the argument fails

**The bridge is one way.** It carries etcd out, and nothing carries a broker
in. No source describes consuming from Kafka, MQTT or AMQP into an etcd
queue, and the listener refuses producers outright. A reader who wants
Kafka-to-cluster ingestion has no answer here.

**The log it reaches is somebody else's, and the queue feeding it is not a
log.** Chapter 01 called the bridge an interface to the durable log a team
already runs, not a replacement for it. The bridge earns the first half
only once a message has been taken. Before that the message sits in the
dispatcher's memory, and a restart of that node loses what was never sent.

**The dead-letter queue has no stated bound.** It is a memory-only etcd
queue, and no source gives a size limit, a reaping rule, or what happens
when nothing drains it.

**Ordering costs throughput, and nobody has priced it.** One message at a
time, one target URL, no batching, and no number for any of it: no
throughput, no per-message latency, no comparison between the four targets.
`yt-cluster-lite/tests` publishes no bridge figure, so every sentence about cost
in this chapter is qualitative.

**Five wires is four and a peer.** There is no single prefix fanned out to
several targets; each bridge is one source and one URL, and a node in the
cluster runs one. Exporting two queues from one node is something an
embedder can do by calling `bridge::run` twice, and no source states, bounds
or describes it.

**No mTLS, and no TLS on the listener.** A broker that demands a client
certificate is out of reach on every wire, and the listener is for trusted
networks or loopback.

**The real-broker evidence is recorded rather than read**, and the cluster
evidence is one MQTT script run by hand. The in-process suites are strong
about the bridge's own logic and say nothing about a particular broker's
behaviour under load or failure.

## What follows

Chapter 11 is the one export that is not a wire out but a sink inside: a
`ch:` queue whose messages go to ClickHouse with no consumer to acknowledge
them, and ClickHouse as a shadow cluster beside the data. Chapter 18 is
where the choice between exporting a message and storing the row is made as
placement.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `etcds` repository, version 0.25.2,
commit `9cffb8e`, published on crates.io with the `bridge` feature):

- `etcd/bridge.md` - the opening and settings table, TLS and logins,
  Delivery, A key prefix, AMQP 1.0 / JMS, The listener, MQTT 5, Kafka, HTTP
  and HTTPS, CloudEvents, Embedding, Tests, Built and not.
- `etcd/agent.md` - the `bridge_*` row of the settings table, In YT Cluster
  (the bridge, a rolled migration's end), Known gaps.
- `etcd/Cargo.toml` - the `bridge` feature, not in `default`.
- CI: e2e run 47381468400 of 2026-12-04, `cargo test --all-features`
  (`gh run view 47381468400 -R vkrinitsyn/etcd --log`) - `tests/bridge.rs`,
  `bridge_delivery.rs`, `bridge_failures.rs`, `bridge_http.rs`,
  `bridge_listener.rs`, `bridge_listener_outcomes.rs`, `bridge_mqtt.rs` and
  the `bridge::` unit tests passed; `bridge_live.rs` ignored.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `release-notes/1.20.8.md` - the bridge in `ytserv-all`, its settings, the
  passwords by secret name, the `yt_info('E')` states, the `/secret/`
  refusal, the regular `ytserv`'s warning.
- `release-notes/1.20.10.md` - `etcds` 0.24.0 bundled: the HTTP(S) target;
  a schema roll's outcome on `sge_notify_queue` for a bridge to forward.
- `topology/36b_skv_bridge.sh` - header, assertions B1 to B8; no run read.
- Nightly run `20261204-050027`, suite `unit` - `ytserv-all`'s own tests,
  20 of them the node's bridge manager, passed; the regular `ytserv`'s
  bridge warning in the log.

Internal, read for mechanism and not reproduced: `ytserv`'s bridge manager
in `ytserv-all`.

Earlier chapters this one refers to: chapter 01 (the durable log), 06 (the
exit codes, `local_only_prefix`), 07 (the queue's order, the slow consumer,
memory only), 09 (a watch is not a queue), Part 3 chapter 05 (the bridge's
password from the secret store).

External, each from its own public specification or documentation:

- OASIS AMQP 1.0 core specification - messaging 3.4 (the outcomes),
  transport 2.8.15 and 2.8.18 (error conditions), security 5.2.1 (the
  alternative TLS establishment, port 5671).
- OASIS MQTT 5.0 - QoS 1, the PUBACK reason 0x10, the retain flag, session
  state with a session expiry.
- Apache Kafka 3.9 documentation - producer configs (`acks`,
  `metadata.max.age.ms`, the default partitioner, `enable.idempotence`) and
  the design section on log compaction.
- CloudEvents specification - the AMQP, MQTT, Kafka and HTTP protocol
  bindings, binary and structured content modes.
- OASIS AMQP JMS Mapping (amqp-bindmap-jms), as named by `etcd/bridge.md`.

<!-- nav -->
*[&larr; 4.09 Notification or stored message?](09-notification-or-stored-message.md) &middot; [up: Part 4](00-part.md) &middot; [4.11 ClickHouse: queues, and the shadow cluster &rarr;](11-clickhouse-queues-and-the-shadow-cluster.md)*
<!-- /nav -->
