---
published: false
---

# 4.09 Notification or stored message? - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 25 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **One API, two jobs: a watch is not a queue**
   Fixes the vocabulary before anything is argued: `etcd/agent.md` §What it is
   names exactly two jobs on one etcd v3 API - a replicated key-value store
   with watches, and a queue under `/q/` and `/queue/` - and §Keys plus
   `route::is_control` show the server deciding by key shape which of the two
   a put is (three segments, or five with `c`/`consumer`, is registry;
   everything else under `/q/` is traffic, "never stored as a key").
   `rppd/README.md` §Top features names them apart in its own first line: a
   Rust implementation "for message queue" and a vanilla one "for topic
   notify". So: notification = a watch event on an ordinary key; stored
   message = a value under `/q/`.

2. **A notification is an edge, and nobody keeps the edge**
   `etcd/agent.md` §Supported API, Watch row: no start revision, no filters,
   no fragments; a watch starts from now; `compact` answers and does nothing;
   a DELETE event carries the key and no value. §What it is adds
   last-write-wins and "there are no revisions". `etcd/queue.md` ("A key
   watcher must keep reading") and agent.md §Queues' last bullet give the
   backpressure rule: a watcher that does not take a notification within 2 s
   is cancelled with a `canceled` frame (`NOTIFY_TIMEOUT`, ETCD-E085), told
   once however often the stall is seen, and "writes never wait on it".
   Settled: no replay, no backpressure, so a missed event is unrecoverable by
   construction. The happy path is checked from outside with a third-party
   client - `yt-cluster-lite/tests/topology/93_etcd.sh`, assertions 4 and 5 (a
   change streams as it happens; a node late for one put gets the next ones).

3. **A stored message waits - in one node's memory**
   `etcd/queue.md`: a message put before any consumer exists is held and goes
   to the first one that registers; handed out oldest first, one consumer per
   message, no balancing; `{key}` is one segment and anything after a further
   `/` is dropped; memory only. `etcd/agent.md` §Queues: one dispatcher per
   queue holds its messages, elected through the `/q/{name}` record by last
   writer wins then a confirming read, with indexes starting at its own start
   time (`first_idx`). §Known gaps: "No messages survive a restart of their
   dispatcher's node." Settled: the queue keeps what the watch drops, and pays
   with one node's RAM and no durability.

4. **The acknowledgement is the consumer's commit, not its receipt**
   `etcd/queue.md`: delete the delivered key when the work's transaction has
   committed (in YT Cluster, the cluster commit); on a rollback do not
   acknowledge, since etcd will not hand the message out again; a message that
   can never succeed goes to a dead-letter queue first and is acknowledged
   only after; a message can reach a second consumer after the first did part
   of the work, so "acknowledge after the work, and make the work safe to find
   unfinished". `etcd/agent.md` §In YT Cluster (`etcd_upsert`, module `F` rows
   `feed.<event>`) is the worked case - the ack follows the cluster commit, a
   retry runs 1 s doubling to 60 s - together with the one documented break of
   the rule: a value Postgres refuses as it is (SQLSTATE class 22 or 23) is
   rolled back, logged, counted rejected *and* acknowledged. Tested:
   `topology/92b_rppd_breaker.sh` B4 (every message put before and while the
   breaker was open is processed, none dropped) and B5 (a poison message
   reaches `dlq` with its key and last error, and only then is acknowledged).

5. **The two contracts, side by side**
   The table to keep, on the model of ch 4.01's four-contract table but
   narrower: columns key watch / queue message / `yt_alert` row plus channel;
   rows what it is for, durability, ordering, how it is lost, how it is
   duplicated, backpressure, who pays for the backlog, and what absence means.
   Every cell from `etcd/queue.md`, `etcd/agent.md` §§Supported API, Queues,
   Known gaps, and `yt-cluster/alerts.md` §§Principles, Channel limits - no
   cell derived.

6. **A notice where a message was needed: the missed edge**
   The cost in one direction, from three places `etcd/agent.md` §In YT Cluster
   states outright: the `feed.<event>` prefix route - "the leader watches it
   and applies the puts in their order; a delete is not applied, and puts
   during a change of leader may be missed"; the schema map (`labac_sync.rs`)
   - "a key is put only when its value changed", so a watcher sees differences
   and never history; and the peer brought back by `state/etcd_peers.rs` -
   "What the peer missed stays missed." Settled: the watch path has three
   documented places where an event is simply gone, and none of them produces
   an error for the reader.

7. **A message where a notice was enough: the queue nobody reaps**
   The cost in the other direction, from `etcd/agent.md` §Known gaps: a
   forwarded message cannot be acknowledged on the dispatcher's node - a
   producer on another node sends its own key `/q/{name}/p/{key}`, which has
   no index, so the consumer's delete removes nothing, the message is not
   delivered twice, "but it stays in memory and the queue is never reapable";
   and `[approve]` "Nothing bounds how many messages wait, nor their size."
   §In YT Cluster adds the operational form of it for S3 tickets: "one nobody
   reads stays in memory". `etcd/queue.md` names the same gap from the
   client's side. Settled: durability you did not need is a leak you did not
   plan for.

8. **Absence is not evidence: the S3 ticket**
   Short and sharp, from `etcd/agent.md` §In YT Cluster, S3 tickets: with
   `tickets` = `on` in module `B`, ytserv puts a JSON ticket per blob on
   `/q/s3:<db.schema.table>/p/` on the uploading node, `received` then
   `complete` - "A plain queue: memory only and at least once, as every queue
   here, so a missing ticket proves nothing." Settled: the one rule both
   contracts share. Neither path lets a reader conclude anything from a
   message that did not arrive, which is the whole reason a record exists
   beside it.

9. **Alerts: the row is the floor, `notified` is the join**
   `yt-cluster/alerts.md`, status in the sentence - its own first line is
   "Design of 2026-11-05 ... Nothing here is built." §What exists:
   `StateMachine::alert()` is the one sink, logs first and persists second,
   holds a repeat back for 5 minutes (`REPEAT_AFTER`), never fails the caller;
   `yt_alert` is node-local and not replicated (class 2 or 3, source, subject,
   detail, pk, `resolved`), newest open ones in `yt_info('E')`; sources recon,
   health, config, meter, apply; nothing leaves the node. §Principles 1-3: the
   row stays the floor and a channel down loses nothing; delivery never blocks
   and never fails `alert()`; the queue is in memory first because the
   database may be the very thing that is unhealthy, and `yt_alert.notified`
   lets a restart send what was not sent - at least once, "a repeat beats a
   loss" - with old rows counting as sent so an upgrade sends no flood
   (`ytpgc/yt_cluster--1.21.sql`). The floor itself is tested:
   `yt-cluster-lite/tests/topology/85_alert.sh` files a critical from a split-vote
   row.

10. **The message is a summary of the row, and that is the design**
    `yt-cluster/alerts.md` §Principles 5-6, §Rules, §Channel limits: no
    customer data by default - a message carries class, source, subject, node
    and count unless a channel has `detail` on, while `pk` and `detail` stay
    in the row; 200 alerts in a minute are a digest, not 200 messages; group
    wait about 30 s, repeat in hours rather than `REPEAT_AFTER` ("which is for
    filing"), one message when `alert_clear` closes it, silence by source and
    subject; per-channel rate limits (Slack 1/s with 429 and `Retry-After`,
    Telegram 1/s per chat and 20/min in a group, Teams not checked, email the
    relay's own) with what is over the limit joining the next digest "and is
    not dropped". Also §Principle 4: a Slack or Teams webhook URL holds its
    signature, so it is a secret named by a setting, never a config row's
    value. Settled: coalescing and redacting a notice is correct; doing either
    to a stored message is data loss.

11. **Why neither `NOTIFY` nor the queue is the alert transport**
    `yt-cluster/alerts.md` §Libraries, "Not used, and why": "`NOTIFY`, or the
    etcd queue as the base: `alert.rs` already says why. One is ephemeral, the
    other optional. Either can be added on top." §Where it goes shows what
    optional means in the build - `yt_alert`, dispatch, webhook, Slack, Teams,
    Telegram are in the regular `ytserv`; publishing to an etcd queue is a
    later step; AMQP, MQTT and Kafka through the bridge, an rppd function and
    Apprise are `ytserv-all` only, because "A node that cannot run Python must
    still be able to say it is failing." The same trigger-notify path is what
    the runtime is built on (`rppd/README.md` §Overall architecture: a
    Postgres extension with a trigger to notify the backend service on insert,
    update or delete), so the section can state the rule plainly: a transport
    that a build feature can switch off cannot be anyone's floor.

12. **Who watches the watcher: the only contract that survives the cluster**
    `yt-cluster/alerts.md` §Who sends and §Who watches the watcher, with the
    owner's Decisions 1 and 5: the leader sends and a node that finds no
    leader sends for itself, marked so, because "the leader only" is silent
    when there is no leader, "the moment alerts matter most" (option C, a
    forward over a new `rg.proto` call, built in steps from A); a node down is
    filed by the leader from the ping loop under a new `Node` source; the
    leader down by the next leader once elected; and the whole cluster down or
    its network cut by an outside monitor, which takes the nodes from the
    built-in DNS (the alias's A records, the CNAME naming the leader) and
    calls `yt_info` on each over Postgres, "which proves SQL works as well" -
    no outbound heartbeat, URL or secret, needing `serve_dns` on (off by
    default), port 5353 and a role that may call `yt_info`. Settled, and it is
    the chapter's sharpest consequence: a push is a notification, so only a
    pull from outside can notice that the pushes stopped. The file's own open
    item is carried in the sentence: whether a monitor's role may call
    `yt_info`, and what `yt_info` answers while a node's ytserv or database is
    down, is still to check.

13. **Which one do you want: five questions**
    A decision procedure, each question answerable only from contracts already
    published in this chapter and marked **derived** - the five questions are
    the book's synthesis, not a rule any source states. Does the absence of it
    mean anything (the S3 ticket)? Must it outlive a restart (`etcd/queue.md`,
    memory only; `etcd/agent.md` §Known gaps)? Is exactly one consumer the
    right number (`queue.md`, one consumer per message, no balancing between
    them)? May it be coalesced (`alerts.md` §Principle 6, the digest)? Who
    pays for the backlog (`agent.md` §Known gaps, nothing bounds the waiting
    messages; `queue.md`, the 5 s consumer and 2 s watcher drops)? With the
    answers mapped back to the three surfaces of section 5.

14. **Where the argument fails**
    Concedes four real things. The chapter's best worked example is a design
    document - every delivery claim in `yt-cluster/alerts.md` is Design as of
    2026-11-05, and only the row floor is tested (`topology/85_alert.sh`).
    Neither contract has a measured number here, so "the cost of confusing
    them" is published as mechanism and not priced the way ch 1.16 priced its
    levels with three test runs; the latency argument is ch 4.08's. "The row
    is the floor" is weaker than it sounds: `yt_alert` is node-local and not
    replicated, a peer's alerts are invisible to other nodes, and a node being
    down files no alert at all today (`alerts.md` §What exists). And the
    durable-log answer is still not in this part - it is the bridge of ch 4.10
    to the log you already run, not a replacement for it (`etcd/agent.md`,
    `bridge.md`).

15. **What follows**
    Ch 4.10 carries these same two contracts onto five wires, where each
    broker has its own idea of delivery and TLS (`etcd/bridge.md`); 4.11 is
    the queue whose consumer is ClickHouse, with no batch size, no timer and
    no limit, where one refused row makes every later batch fail with it
    (`etcd/clickhouse.md`, agent.md §ClickHouse queues); 4.05 already met the
    notice-and-record pair in the runtime (`notify_q` beside
    `rppd_function_state`, read back on a restart - `rppd/README.md`); and
    4.16-4.17 are the case where the record merges instead of needing a
    message at all.

## What no source provides

- No measured numbers on either path - no watch-event latency, no
  notice-to-channel latency, no loss rate, no queue-depth figure. Every number
  in the sources is a design constant read from the code (2 s NOTIFY_TIMEOUT,
  5 s DISPATCH_TIMEOUT, 2 s REMOTE_DISPATCH_TIMEOUT, 30 s PIN_STABLE, 300 s
  queue_down_timeout, 5 min REPEAT_AFTER, 30 s group wait, 14400 s repeat), so
  R3's conditions table cannot be filled for this chapter at all.
- No incident. The sources give documented gaps and design decisions, never a
  production or test event where the wrong contract cost something, so the
  chapter cannot open defect-first in the manner of Where Rows Live - the
  nearest thing is 85_alert.sh's own header note that the sink was built and
  unit-tested while no live scenario exercised it.
- PostgreSQL LISTEN/NOTIFY's own limits (payload ceiling, the queue's size,
  loss on a disconnected listener) are nowhere in the source set: alerts.md
  calls it "ephemeral" in four words and stops. One paragraph of the
  PostgreSQL manual is needed, and it is outside the named sources.
- No check exercises the notification contract's failure modes: nothing in
  yt-cluster-lite/tests covers a slow key watcher cancelled with ETCD-E085, a
  prefix-watch put lost during a change of leader, or a delete event the feed
  route does not apply. 93_etcd.sh covers the happy stream and peer catch-up.
  Those claims are therefore Shipped (read from src 0.21.4) and not Tested.
- alerts.md gives no message text and no payload per channel - the settings
  table is "Example layout only" and the stub-receiver test
  (topology/85_alert.sh, extended) is planned - so the chapter cannot show
  what an alert message actually looks like on any wire.
- Nothing says what becomes of the record on the node that is itself the one
  down, or how long yt_alert rows are kept: the file states only that the row
  is node-local, not replicated, and that a peer's alerts are not visible
  elsewhere. No retention, no roll-up, no query across nodes.
- The queue's half of the chapter is thin on anything the reader can run:
  queue.md's one Rust example is chapter 06-07 material, and there is no
  example of the two contracts side by side in one program. Step 3 will have
  to write it from the client rules rather than lift it.

## In the contract, in no source read

- "The cost of confusing them" as a priced cost. No source prices either
  mistake - no run, no outage, no engineer-days. The chapter can publish the
  mechanism and the documented gap; it cannot do what ch 1.16 did with three
  test runs, and the plan's thesis should be read as cost-in-mechanism.
- A shipped notification delivery path. The chapter's headline worked example
  is Design: alerts.md's first line says nothing in it is built, so no
  sentence may present a channel, a digest, a route, a silence or the leader
  fallback as behaviour.
- Exactly-once, or de-duplication, on either path. Neither source offers it;
  at least once with an idempotent consumer is the whole contract.
- Replay, retention, offsets or catch-up for the watch path. There are no
  revisions, a watch starts from now and compact is a no-op, so "resume after
  a disconnect" has no implementation to describe - only the advice to go read
  the record.
- A durable queue. Nothing in the sources persists messages; the only durable
  option named anywhere is the embedder's system-record store for leases and
  lock holders (agent.md), which explicitly does not cover queue messages.
- Cross-cluster or hierarchical notification. alerts.md Decision 7 is "Each on
  its own: nothing crosses the link", and per-database routes are deferred by
  Decision 6, so a reader wanting either gets a stated deferral and nothing
  more.
- Any claim that the two contracts can be bridged transactionally. The only
  join the sources describe is the yt_alert.notified column plus an in-memory
  queue, which is at-least-once by construction - there is no outbox, no
  two-phase hand-off and no source that claims one.

## On the sources

Read in full: etcd/queue.md (9,994 B) and yt-cluster/alerts.md (11,960 B) -
the two sources PLAN.md §4 Part 4 row 09 names; both exist at the paths the
plan's \"Where the source material is\" table gives. Read as supporting
evidence from the same subsystem, because queue.md itself defers to it for the
gaps and because PLAN row 01 already cites it: etcd/agent.md §§What it is,
Supported API, Keys, Queues, ClickHouse queues, In YT Cluster, Known gaps (49
K, its header states every statement was checked against src/ at 0.21.4). Used
for two short passages only: rppd/README.md §Top features (the \"message
queue\" / \"topic notify\" line, and the trigger-notify architecture line) and
§§Circuit breaker, Traffic shaper (notify_q and dlq as a notice-and-record
pair; the 20.6 K real file, not the 4.2 K site copy). Live checks found and
read for status tags, not listed in the plan row:
yt-cluster-lite/tests/topology/93_etcd.sh (watch streams a change as it happens; a
node late for one put gets the next ones - asserted from outside with the
third-party etcd-client, via etcd/examples/yxetcd.rs), 92b_rppd_breaker.sh (B2
a transition notice reaches notify_q; B4 no event dropped while the breaker
was open; B5 a poison message lands in dlq and only then is acknowledged),
85_alert.sh (a split-vote row is blocked and filed to yt_alert). The etcd-skv/
duplicate of queue.md was not used, per the plan. yt-cluster/health.md was
checked only to confirm alerts.md answers its open item 3, \"Alert
transport\". Orientation: cap/p4/00-part.md,
cap/p4/01-the-glue-moved-into-the-database.md (15.8 K, written - its
four-contract table is what section 5 narrows),
cap/p1/16-consistency-as-configuration.md (29.9 K, 14 H2 sections) and the
Russian cap/ru/p1/16 for title register;
cap/p4/09-notification-or-stored-message.md and 09_status.md are still the
step-1 stubs (1,107 B / 520 B), and the Russian stub already titles the
chapter \"Уведомление или сохранённое сообщение?\", whose vocabulary these
section titles keep. Nothing named by the plan for this chapter was missing.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Один API, две работы: подписка - это не очередь
2. Уведомление - это событие в моменте, и его никто не хранит
3. Сохранённое сообщение ждёт - в памяти одного узла
4. Подтверждение - это коммит потребителя, а не факт получения
5. Два контракта рядом
6. Уведомление вместо сообщения: пропущенное событие
7. Сообщение вместо уведомления: очередь, которую никто не вычистит
8. Отсутствие - не доказательство: тикеты S3
9. Алерты: строка - это основа, `notified` - связка
10. Сообщение - это выжимка из строки, и так задумано
11. Почему ни `NOTIFY`, ни очередь не стали транспортом алертов
12. Кто следит за наблюдателем: контракт, переживающий кластер
13. Что вам нужно: пять вопросов
14. Где довод не работает
15. Что дальше
