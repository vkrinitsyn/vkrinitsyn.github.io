---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "09"
order: 409
title: "Notification or stored message?"
permalink: /cap/4/09-notification-or-stored-message/
---

# 09. Notification or stored message?

> Chapters 06 and 07 described two surfaces on one etcd API: a key with a
> watch, and a queue. A client receives both the same way, as a PUT event on
> a watch, and that is why they get confused. They are two contracts. A
> notification says that something changed, to whoever listens at that
> moment, and nobody keeps it. A stored message is kept until one consumer
> acknowledges it, and it is kept in one node's memory. Beside both sits a
> third shape the cluster uses for its own alerts: a row. This chapter sets
> the three side by side, shows the places in the cluster where each one is
> used, names what goes wrong when a notice is used where a message was
> needed and the other way round, and ends with five questions that pick one.
> Nothing in it is measured; the cost of the wrong choice is published as
> mechanism. The reader should finish able to say, for any event their system
> emits, which contract it needs and what its absence would mean.

## One API, two jobs: a watch is not a queue

`etcds` states its two jobs in its own guide: a key-value store with watches,
replicated to every peer, and a queue under `/q/` and `/queue/`, one consumer
per message. The `rppd` README draws the same line from the user's side: the
queue is the etcd integration for messages, a plain watch the one for topic
notification.

On the wire the two look alike. A queue consumer is a watch on
`/q/{name}/c/{uuid}`, and the guide says outright that delivery is a watch
event. A key watcher is a watch on an ordinary key or prefix. Both receive
PUT events with a key and a value, and the client loop that reads them is the
same loop. What differs is what the server does when no one is reading:

- a **notification** is a watch event on an ordinary key. It tells the
  listeners present now that the key changed. If nobody listens, nothing
  happened as far as any reader will ever know;
- a **stored message** is a value put under `/q/{name}/p/`. It is kept by the
  queue's dispatcher until one consumer deletes it, and a put with no
  consumer yet waits for the first one.

Which of the two a put is, is decided by the key, not by the client's intent;
chapter 06 put it in one line and chapter 07 gave the shape rule. Throughout
this chapter a third surface stands beside them: a row in a table, which is
neither pushed nor kept in memory, and which the cluster's alert sink uses.

## A notification is an edge, and nobody keeps the edge

Chapter 06 showed why a watch starts from now: there are no revisions, so
there is nothing to resume from, and a client that watches again has missed
whatever changed meanwhile. Three more properties decide what a notification
is worth.

**A delete carries the key and no value.** A delete, by key, by range or
inside a txn, reaches a watcher as a DELETE event naming each key it took;
what the key held is gone with it. The crate's test
`test_watch_sees_deletes` asserts exactly that and passed in CI run
47381468400 of 2026-12-04. **Tested**.

**A slow reader is cut off, and the writer never waits.** A key watcher that
does not take a notification within 2 s (`NOTIFY_TIMEOUT`) has its watch
cancelled with a `canceled` frame and `ETCD-E085`; chapter 07 met the same
rule beside the queue's. A watcher whose stream nobody reads any more is
forgotten at the next change. In the unit test
`a_key_watcher_that_does_not_read_is_cancelled`, fourteen puts to a key whose
watcher reads nothing all complete, the watch is gone, and the reason arrives
with the code; `a_watcher_no_one_reads_is_forgotten_at_the_next_change`
covers the second rule. Both passed in run 47381468400. **Tested**.

**The cancel says that events were lost, not which.** The `canceled` frame
ends the watch. It names no key and no count, and there is no revision to
ask from, so the client's only recovery is to read the current values again.

So the server keeps nothing for a reader and lets no reader slow a writer.
That is the right trade for a change stream, and it is the whole contract:
an edge, delivered to whoever is there.

The happy path is proven from outside. `topology/93_etcd.sh` in
`yt-cluster-lite/tests` runs a watch with the third-party `etcd-client` crate and
asserts that a put made while the watch waits is streamed as it happens. In
nightly run `20261204-080407`, suite `topology-3`: "the watch streamed the
change as it happened (1 event(s))", 14 passed, 0 failed. **Tested**.

PostgreSQL's own notification has the same shape with the cost on the other
side. Its manual says `NOTIFY` reaches the sessions that have executed
`LISTEN` on the channel, is delivered when the sending transaction commits
and between transactions on the listener's side, carries a payload shorter
than 8000 bytes by default, and waits in a queue of 8 GB in a standard
installation - and that when this queue is full, transactions calling
`NOTIFY` fail at commit. A stalled listener there can fail the writer; a
stalled watcher here is cancelled instead. For data too large for a payload,
the manual's advice is to store it in a table and send the key. That advice
is this chapter's thesis in one line. **Asserted**, from the PostgreSQL
documentation; no run here exercises it.

## A stored message waits - in one node's memory

Chapter 07 owns the queue's contract and this section does not repeat it.
Three of its facts are the difference from the edge.

- **A message with no reader waits.** A put before any consumer exists is
  held and goes to the first one that registers. Where a notification with no
  listener is nothing at all, a message with no consumer is a backlog.
- **A slow reader loses its place, not the data.** A consumer that does not
  take a message within 5 s, or 2 s on another node, is drained with
  `ETCD-E052`, and the message goes to the next consumer or waits. The key
  watcher of the previous section is cancelled on almost the same timer; the
  outcome for the data is the opposite.
- **The keeping is one node's RAM.** The dispatcher holds the only copy, a
  restart of its node loses what it held, and nothing caps the depth or a
  message's size. The guide's known gaps put it in one line: no messages
  survive a restart of their dispatcher's node.

So the queue keeps what the watch drops, and the price is a place to keep it:
one process's memory, with no disk under it and no bound on it. **Shipped**;
the waiting and the draining are **tested** in the run chapter 07 read.

## The acknowledgement is the consumer's commit, not its receipt

A watch has no acknowledgement. There is nothing to delete and nothing to
hand back, because nothing was kept. The acknowledgement exists only on the
side that stores, and chapter 07 placed it: a delete of the delivered key,
after the work's transaction commits, never on a rollback, and after a dead
letter for a message that can never succeed.

The contrast is the point of this section. A watcher that crashes halfway
through handling an event has lost that event, whatever it did. A consumer
that crashes before its delete has lost nothing: the stream closes and the
message goes to the next consumer. The second guarantee costs the consumer
idempotence, because the next consumer may find the work half done.

`rppd` keeps the order on a real cluster. In `topology/92b_rppd_breaker.sh`,
nightly run `20261204-175924`, suite `topology-py`, every message put before
and while a function's breaker was open - ten of them - was processed once the
downstream recovered, and a poison message reached the dead-letter queue with
its three attempts, its key and its last error; 22 passed, 0 failed. Chapter
05 took the breaker apart. **Tested**.

## The two contracts, side by side

The table to keep, narrower than chapter 01's: what one event is under each
shape.

| | key watch | queue message | alert row |
|---|---|---|---|
| says | this key changed, now | this work is to be done, once, by someone | this happened, on this node |
| kept by | nobody | the dispatcher's memory | a table in the node's database |
| no reader | the event is gone | waits for the first consumer | the row waits for a `select` |
| slow reader | cancelled at 2 s, `ETCD-E085`; what it missed is gone | drained at 5 s or 2 s, `ETCD-E052`; the message goes on or waits | none: reading is a query |
| restart | nothing kept, nothing lost; a watch starts from now | the dispatcher's node loses every message it held | the row survives |
| order | as the node receives the puts; last write wins | the dispatcher's arrival order | by time; newest open first in `yt_info('E')` |
| duplicated | no source describes it | at least once: a node silent past the down timeout | a repeat is held back for 5 minutes |
| who pays for a backlog | the reader, by being cut off | the dispatcher's RAM, uncapped | the database, one row per problem |
| what absence means | nothing | nothing | nothing: a node that is down files no row |

The first two columns are **shipped** and read from `etcd/queue.md` and
`etcd/agent.md`; the third is **shipped** for the sink, which Part 3 chapter
17 described. The last row is the one that surprises: none of the three lets
a reader conclude anything from an event that did not arrive.

## A notice where a message was needed: the missed edge

YT Cluster itself uses both contracts, and in three places the sources say
plainly where an edge goes missing.

**One route, two modes.** `ytserv` can upsert etcd traffic into a table: a
configuration row `feed.<event>` names either a queue or a key prefix, and the
target table. With a queue, every node registers a consumer, a value is
acknowledged when its cluster commit lands, and a failure that may pass is
retried, 1 s doubling to 60 s. With a prefix, only the leader watches; it
applies the puts in the order they came, does not apply a delete, and may
miss the puts made while the leadership changes. While the database is away,
a prefix's puts wait in the node's memory up to 100,000, and past that each
new one is dropped and counted; a queue's messages are not dropped, because
the queue holds them back. One file, one configuration format, and the key in
the row decides whether a write may vanish. **Shipped**; the queue mode is
**tested** by `topology/93b_etcd_upsert.sh` (chapter 07), the prefix mode's
losses by nothing.

**The schema map is a state, and a notice suits it.** With `schema_map` on,
each node puts every participating table's structure into the plain key space
every 30 s, and a key is put only when its value changed. A watcher sees
differences and never history - and that is correct, because the map's
reader wants the current structure, which a read of the key returns at any
time. **Shipped**.

**A peer brought back has missed what it missed.** A peer that failed a write
is set aside, and `ytserv` promotes it again once it answers; the source says
that what the peer missed stays missed, because a put is not sent twice.
`93_etcd.sh` freezes a node for one put and asserts that the next puts reach
it - "a node late for one put gets the next: put 2 after it, on n2" in run
`20261204-080407`. It does not look for the put the node missed. **Tested**
for the next puts; the loss is **shipped** as documented.

The rule under the three cases: a notification is the right contract when
the reader can recover by reading the current state, and the wrong one when
each event is a unit of work. The map passes; the prefix feed, where each put
is a row to write, fails it, and the sources say so.

## A message where a notice was enough: the queue nobody reaps

The cost in the other direction is quieter, because nothing is lost. Things
are kept that nobody will read.

A queue holds what it was given until a consumer takes it, and chapter 07
showed that nothing inside YT Cluster tears an idle queue down: the crate's
reaper exists and neither `ytserv` nor `rppd` calls it. A queue that was the
wrong choice for an event nobody consumes is therefore memory that grows with
every put until the dispatcher's node restarts, and then is lost all at once.
Chapter 07's forwarded-message gap is the same cost reached by another road:
a message acknowledged and applied that stays in the dispatcher's memory, on
the route above in its common case.

The cluster has two producers of this kind. `ytserv` can put an S3 ticket per
blob on a queue, and the guide says that one nobody reads stays in memory.
And beside a schema roll's end, `sge`'s check outcome goes on
`sge_notify_queue` as well; with no consumer and no bridge on that queue,
each outcome stays on its dispatcher's node. **Shipped** for the first, which
the guide states; **derived** for the second, from the queue's contract.

Durability that nobody needed is a leak nobody planned for, and here it is a
leak without a gauge: chapter 07 noted that no source exposes a queue's depth.

## Absence is not evidence: the S3 ticket

The S3 ticket is the smallest case that holds the whole argument. With the
row `tickets` = `on` in module `B`, `ytserv` puts a JSON ticket on
`/q/s3:<db.schema.table>/p/`, on the node that uploaded the blob: one when the
blob is received, one when it is complete, the second with its checksum or the
error. The guide's sentence about it is exact: a plain queue, memory only and
at least once, as every queue here, so a missing ticket proves nothing.

The source adds one more reason. A ticket that cannot be put is a warning in
the node's log and nothing else; the upload does not wait on it and does not
fail because of it. So the queue is the right shape for a consumer that wants
to react to an upload, and the wrong place to ask whether a blob is in the
store. That question belongs to a record a reader can query, never to a
stream whose silence has three explanations. **Shipped**; the conclusion is
**derived**.

This is the one rule both contracts share, and the reason a record exists
beside each of them.

## Alerts: the row is the floor, `notified` is the join

The cluster's alert sink, which Part 3 chapter 17 took apart, is the third
column of the table above, chosen on purpose. Its source states the choice:
a table, not `NOTIFY` and not the etcd queue, because a row survives a
restart, can be read by any monitoring that already reads PostgreSQL, needs
no dependency, and works with `etcds` and `rppd` switched off. **Shipped**.

The delivery design on top of it is where notice and record meet. Sending is
to go through a queue in memory first, because the database may be the very
thing that is unhealthy and a message cannot depend on reading its row back.
A column on the alert table, `notified`, marks what was sent, so a restart
sends what was not; rows already present when the column is added count as
sent, so an upgrade sends no flood. The contract is at least once, on the
stated ground that a repeat is better than a loss. All of it is **design**:
the design document's first line says nothing in it is built.

Read against this chapter, that design is a join of two contracts. The
in-memory queue is the fast and losable path. The row is the durable copy.
The `notified` column is what ties a message to its record, so a lost message
is detected by a query rather than by its absence.

The floor is tested on a live cluster. `topology/85_alert.sh` splits a row's
value three against three, makes recon find no majority, and checks the
alert it files: a row on the node, critical, naming the table, unresolved and
shown open by `yt_info('E')`. In nightly run `20261204-050027`, suite
`topology-1`: 16 passed, 0 failed. **Tested**.

## The message is a summary of the row, and that is the design

The design lets the message do what a stored message never may: say less than
the event. A message carries the class, the source, the subject, the node and
a count; the row's key and detail, which can hold row values, stay in the row
unless a channel turns detail on. Two hundred alerts in a minute are to be one
digest. Each channel gets its own rate limit, and what is over it joins the
next digest rather than being dropped. Part 3 chapter 17 listed the rules;
all are **design**.

The reason that is safe is the row. A digest drops nothing because each
instance it summarises is a row that can still be read; a redacted message
hides nothing because the detail is where the operator already looks. The
message is a notification about the table, and it is allowed to be lossy in
form because the table is not.

Apply the same two moves to a stored message and both are data loss. A queue
consumer that folds two hundred messages into one has acknowledged one
hundred and ninety-nine pieces of work it did not do, and one that strips a
field from a message has destroyed the only copy. The rule that follows is
**derived**: coalesce and redact notices freely, and never messages, unless a
record behind the message keeps what the summary leaves out.

## Why neither `NOTIFY` nor the queue is the alert transport

The design names both and sets both aside as the base: one is ephemeral and
the other optional, and either can be added on top.

Ephemeral is the edge of this chapter's second section, and the PostgreSQL
manual adds the other half: a full notification queue fails the sending
transaction at commit. An alert path that can fail a commit, or that delivers
to nobody when nobody listens, breaks the sink's first rule, that filing
never fails its caller.

Optional is literal. The etcd surface is a build feature of `ytserv`, on by
default, and the code that puts an S3 ticket compiles to nothing without it.
The design keeps its own core and its channels - a webhook, Slack, Teams,
Telegram, email - in the regular `ytserv`, makes publishing to an etcd queue a
further step on top, and keeps AMQP, MQTT and Kafka through the bridge, a
Python function and Apprise in `ytserv-all` alone, because a node that cannot
run Python must still be able to say it is failing. **Design**.

`rppd`'s trigger is the opposite answer to the same problem. Chapter 02
showed that it sends each event over gRPC inside the writing transaction and
fails the statement when the master cannot be reached: a notification made
reliable by making the writer pay for it. That is a sound choice for a
function that must see every row, and the wrong one for an alert, whose
first rule is that it never stops the thing it reports on. **Shipped** for the
trigger; the comparison is **derived**.

A transport that a build feature can switch off, or that can fail its sender,
cannot be anyone's floor.

## Who watches the watcher: the only contract that survives the cluster

Every push is a notification from a sender that exists. When the sender is
gone, its silence and its health look the same, and no amount of retrying on
the receiving side tells them apart.

The design answers by failure. A node down is filed by the leader from its
ping loop, under a new source; the leader down by the next leader once
elected; a node's database down is still logged and still sent from memory.
The whole cluster down, or its network cut, cannot be seen from inside at
all, so an outside monitor looks in: it takes the nodes from the cluster's
built-in DNS and calls `yt_info` on each over PostgreSQL, which proves that
SQL works as well as the node, and no answer from any node is the alert.
Nothing goes out of the cluster - no heartbeat, no address, no secret on the
path. It needs the built-in DNS on, which it is not by default, the DNS port
and PostgreSQL reachable from the monitor, and a role that may call
`yt_info`. Part 3 chapter 17 gave the full case list; all of it is
**design**.

The consequence for this chapter is the sharpest one in it. A push of any
kind - a watch event, a queue message, an alert on a channel - is a
notification of a sender. Only a pull from outside can notice that the pushes
stopped. No source read describes what `yt_info` answers while a node's
`ytserv` or its database is down, so the monitor's own edge cases are not
settled in any document.

## Which one do you want: five questions

The questions are this book's synthesis from the contracts above, not a rule
any source states. **Derived**.

1. **Does its absence mean anything?** If a reader must conclude something
   from an event that did not arrive, neither a watch nor a queue will do:
   the answer is a row a reader can query, and at most a notice about it. The
   S3 ticket is the case.
2. **Must it outlive a restart?** A watch keeps nothing, and a queue keeps
   its messages only while the dispatcher's node runs. Anything that must
   survive a full stop is a row in a table, or a message carried by the
   bridge of chapter 10 to a log that keeps it.
3. **Is exactly one consumer the right number?** A queue gives each message
   to one consumer, with no balancing between several. If every interested
   reader should see the event, it is a notification; if one should act on
   it, it is a message.
4. **May it be coalesced?** If two hundred of it may become one, it is a
   notice, and the instances belong in a record. If each one is work, it is a
   message, and folding is loss.
5. **Who pays for the backlog?** A watch makes a slow reader pay by cutting
   it off; a queue makes the dispatcher's node pay in memory with no cap; a
   table makes the database pay in rows. Pick the one whose payer can afford
   it.

Mapped back: a key watch answers "every reader, now, and a read of the
current state recovers what was missed"; a queue message answers "one
reader, eventually, safe to run twice, and small enough to hold in one
node's memory"; a row answers everything that must be true tomorrow.

## Where the argument fails

**The best worked example is a document.** Every delivery claim about
alerts is **design**: the in-memory queue, the `notified` column, the digest,
the rate limits, the sender with no leader and the outside monitor. Only the
floor is tested, by `85_alert.sh`.

**Nothing is priced.** No source gives a watch-event latency, a
notice-to-channel time, a loss rate or a queue depth, so "the cost of
confusing them" is published as mechanism. Every number in this chapter is a
constant read from the code: 2 s, 5 s, 5 minutes, 100,000.

**The floor is node-local.** The alert table is not replicated, a peer's
alerts are not visible on another node, and a node that is down files no row
of its own today. A floor that sits on the node that failed is a floor with
the same failure domain.

**The watch path's losses are tested in-process only.** The cancel of a slow
watcher and the forgetting of an unread one are unit tests in `etcds`' CI. No
nightly check loses a prefix put during a change of leader, applies a delete
the feed route ignores, or looks for the put a frozen node missed.

**`NOTIFY` is taken from its manual.** Its limits are PostgreSQL's documented
behaviour, and no run here exercises them.

**The durable log is not in this part.** Neither contract here keeps a
message across a full stop. Chapter 10's bridge carries a queue or a prefix
to a broker that may; it is a bridge to a log you already run, not a
replacement for one.

## What follows

Chapter 10 carries these two contracts onto five wires, where each broker has
its own idea of delivery. Chapter 11 is the queue whose consumer is
ClickHouse, a stored message with no consumer to acknowledge it. Chapter 05
already showed the notice-and-record pair inside the runtime: a transition
message on `notify_q` beside the `rppd_function_state` row that a restart
reads back. Chapters 16 and 17 are the case where two writers' changes merge
in the record itself and need no message at all.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `etcds` repository, version 0.25.2,
commit `9cffb8e`):

- `etcd/agent.md` - What it is, Supported API (Watch), Keys, Queues, In YT
  Cluster (S3 tickets, sge's checks, etcd into Postgres, a peer brought back,
  the schema map), Known gaps.
- `etcd/queue.md` - Using a queue (the rules a client can rely on).
- `etcd/src/srv/watch.rs` (`NOTIFY_TIMEOUT`); tests
  `queue::node_tests::a_key_watcher_that_does_not_read_is_cancelled`,
  `srv::watch::tests::a_watcher_no_one_reads_is_forgotten_at_the_next_change`,
  `tests/client.rs` `test_watch_sees_deletes`; CI run 47381468400 of
  2026-12-04 (`gh run view 47381468400 -R vkrinitsyn/etcd --log`).
- `rppd/README.md` - Top features, Overall architecture, Circuit breaker.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/93_etcd.sh` - checks 4 and 5; nightly run `20261204-080407`,
  suite `topology-3`, 14 passed, 0 failed.
- `topology/92b_rppd_breaker.sh` - B4 and B5; nightly run `20261204-175924`,
  suite `topology-py`, 22 passed, 0 failed.
- `topology/85_alert.sh` - nightly run `20261204-050027`, suite `topology-1`,
  16 passed, 0 failed.

Internal, read for mechanism and not reproduced: the cluster's alert sink and
its design for alert delivery; `ytserv`'s etcd-into-Postgres route, its S3
tickets, its peer promotion and its schema map.

Earlier chapters this one refers to: chapter 01 (the four contracts), 02
(`rppd`'s trigger), 05 (the breaker, `notify_q`), 06 (no revisions), 07 (the
queue's contract and its tests), Part 3 chapter 17 (notifications).

External: PostgreSQL documentation, SQL command reference, `NOTIFY` (current
version) - delivery on commit and between transactions, the payload limit,
the queue's size and a full queue failing the sender at commit.

<!-- nav -->
*[&larr; 4.08 Key to queue to Python, with no SQL on the way](08-key-to-queue-to-python-with-no-sql-on-the-way.md) &middot; [up: Part 4](00-part.md) &middot; [4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents &rarr;](10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents.md)*
<!-- /nav -->
