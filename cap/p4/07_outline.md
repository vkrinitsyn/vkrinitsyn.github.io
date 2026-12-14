---
published: false
---

# 4.07 Queues with order and delivery guarantee - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 32 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **Three calls, four hops, and nothing to declare**
   The whole client surface is watch, put, delete with no setup - the first
   put or watch creates the queue - and the message's path is producer ->
   producer's node -> dispatcher -> consumer's node -> client, all of which
   may be one node; `/q/` and `/queue/` are two spellings of one namespace and
   `{key}` is a single segment. Backed by `etcd/queue.md` §§Using a queue (the
   four-row call table and the Rust example), Shortly (the pipeline), and the
   `Queue` doc comment in `etcd/src/queue.rs`.

2. **The dispatcher is claimed, not elected by consensus**
   One dispatcher per queue holds its messages; `/q/{name}` is an ordinary
   replicated key taken by last-writer-wins and confirmed by a read-back, a
   consumer's node claims and takes over from a node hosting none, a
   producer's node claims only an unclaimed queue, and the cluster-wide
   broadcast remains only as the fallback when the registry read fails -
   `etcd/queue-p2p-route.md` §§Where it stands, As built: the dispatcher is an
   ENDPOINT (the `Claim::Consumer` / `Claim::Producer` rules,
   `Dispatch::Local|Remote|Unknown`) and `etcd/agent.md` §Queues, with
   `route::tests::a_consumer_claim_outranks_a_producer_claim` as the test.

3. **Order is the dispatcher's arrival order, oldest first, one consumer per
   message**
   What "ordered" means here precisely: the oldest undelivered message goes to
   the first consumer that accepts it, with no balancing between consumers,
   ownership held by `handled_by == None` -> `Some(cid)`; a message put before
   any consumer exists waits; and indexes start from the dispatcher's start
   time in microseconds (`first_idx`), so they never repeat across
   dispatchers. From `etcd/queue.md` §Using a queue (the rules list),
   `etcd/queue-p2p-route.md` §The shape in question (`next_undelivered`),
   `etcd/agent.md` §Queues, and
   `etcd/tests/queue.rs::indexes_do_not_repeat_across_dispatchers`.

4. **A consumer is a UUID and a stream, and the server writes it down**
   The consumer's identity and the registry that routes to it:
   `/q/{name}/c/{uuid}` holds `<node>;g=<generation>;s=<start>` written by the
   server, a watch must name the exact key because a range watch receives no
   messages, the registry is readable like any key and a put there overwrites
   the routing, and `route::is_control` separates a registration from a
   delivery structurally rather than by convention. From `etcd/agent.md`
   §Queues (`route::Registration`), `etcd/queue.md` §§Using a queue, Create a
   consumer, `etcd/queue-p2p-route.md` §As built (the prerequisite bug where
   registry keys were enqueued as messages), and
   `etcd/tests/queue.rs::the_registry_is_readable`.

5. **Consumer affinity: the dispatcher belongs at an endpoint**
   The chapter's routing payoff, with its cost table in peer RPCs per round
   trip - 2(N-1) broadcast, 4 with a third-party dispatcher, 2 with the
   dispatcher at an endpoint, 0 co-located - the claim rules that reach row
   three on the first watch rather than after a hysteresis, `pin_to_consumer`
   moving a dispatcher to a lone consumer's node after `PIN_STABLE` (30 s)
   with nothing outstanding, and two consumers on two nodes deliberately
   leaving it in place. From `etcd/queue-p2p-route.md` §§Cost model, Plan
   (Phases 1-3, 5), As built, with the table asserted by
   `route::tests::the_cost_model_holds` and `etcd/agent.md` §Queues for the 30
   s pin.

6. **The acknowledgement is a delete, and it belongs after the commit**
   Acknowledging is deleting the key the event carried - treat it as opaque;
   it removes the one message its index and key name, and the dispatcher holds
   the only copy, so the rule is to acknowledge when the work's transaction
   has committed, never on a rollback, and a message that can never succeed
   goes to a dead-letter queue first. The worked case is the cluster's own:
   `etcd_upsert` acknowledges when the cluster commit commits and retries 1 s
   doubling to 60 s otherwise, since etcd will not hand the message out again.
   From `etcd/queue.md` §Using a queue ("Acknowledge on commit, not on
   failure"), `etcd/agent.md` §Queues (`acknowledges`, `first_idx`) and §In YT
   Cluster (module `F` `feed.<event>`).

7. **A forwarded message's acknowledgement deletes nothing**
   The named gap, stated as content: a producer on another node sends the
   dispatcher its own `/q/{name}/p/{key}`, which has no index, so a consumer
   on the dispatcher's own node deletes nothing - the message is not delivered
   twice, it stays in memory and that queue is never reapable - while a
   consumer on another node gets a rebuilt delivery key and is unaffected.
   `etcd/agent.md` §Known gaps (`Queue::put`, the `from_peer` branch) and §In
   YT Cluster, which records that this is the common case for the
   etcd-into-Postgres route; flagged in `etcd/queue.md` §Using a queue too.

8. **A slow consumer is drained, not declared dead**
   The timeouts and what each one does: 5 s `DISPATCH_TIMEOUT` for a local
   consumer to accept, 2 s `REMOTE_DISPATCH_TIMEOUT` on the host of a remote
   one, a `canceled` frame with ETCD-E052 and a `draining` registration that
   gets nothing new but keeps what it holds, the same 2 s and ETCD-E085 for a
   plain key watcher, and a wake-up that drains everything undelivered with a
   re-look 1 s later up to 30 s apart (`REDISPATCH`). From `etcd/queue.md`
   §Using a queue, `etcd/agent.md` §Queues, and the constants in
   `etcd/src/queue.rs`.

9. **Redelivery follows a closed stream, never a timeout**
   The delivery guarantee's actual mechanism: what a closed stream was handed
   goes back (`release_stream`), propagated by a `;closed` tombstone taken
   only from the node it names and never removing a newer registration, with
   generations deciding which stream is older and `Registration::outlives`
   deciding what a restart killed; a delivery is marked before it is sent and
   the mark taken back only on a refusal, never on a guess. The design
   argument behind "never on a timeout" - a slow worker is not a dead one, and
   duplicate execution is duplicate cost - is `etcd/queue-p2p-route.md`
   §At-most-once, and being honest about it, whose own parenthetical settles
   the built rule; mechanism from `etcd/agent.md` §Queues (`release_gone`, the
   crossed-tombstone rules) and `etcd/queue.md`.

10. **Where at least once comes from: a node silent past the timeout**
    The one place the contract degrades, with its numbers: each node asks
    every peer `status` every 20 s, and a consumer's node that has not
    answered for `queue_down_timeout` (300 s, 0 never) has its stream
    withdrawn on its behalf by a `;gone` tombstone and what it held handed on
    - at least once, because a node only cut off may run it too, so such work
    must be safe to run twice; a node back inside the time keeps its messages,
    and a peer that answers again is a join both ways that re-registers a
    consumer withdrawn meanwhile. From `etcd/agent.md` §Queues and §Known gaps
    (first entry), the setting table (`queue_down_timeout` = 300), and
    `etcd/queue.md` §Using a queue.

11. **What the queue does not keep: memory only, no replay, no caps**
    The limits stated before a reader meets them: messages live in the
    dispatcher's memory and none survives its node's restart; `QueueMsg.value`
    is a `Vec<u8>` in an unbounded in-memory `VecDeque`, tonic's
    `max_decoding_message_size` / `max_encoding_message_size` are never
    configured anywhere in the crate and no queue depth cap exists, so a
    declared size limit is "a promise the transport cannot keep"; and nothing
    removes a queue from `EtcdNode::queues` - no TTL, no reaper, not on the
    TODO list. From `etcd/queue-p2p-route.md` §§The request envelope (There is
    nothing to enforce against yet), Open (Queue teardown) and `etcd/agent.md`
    §Known gaps.

12. **Request and reply, and the transport that is not built**
    The one composite pattern the sources cover, with its status split: two
    linked queues make a request/reply pair, one reply queue per client (not
    per request, because nothing tears a queue down), correlation id in the
    surviving one-segment tail and everything structured in the value - all
    built; while the persistent peer `Deliver` stream is Phase 4, **not
    built** (no node has ever opened a stream to a peer - a grep for
    `WatchClient` returns nothing), there is no cancel signal at all, and
    capability matching, ingress limits and the versioned TTL envelope are
    design. From `etcd/queue-p2p-route.md` §§The shape in question, Transport
    for a requested process, Correlation and the one-segment limit,
    Cancellation, Build order.

13. **Where the argument fails**
    The real concessions: the producer's own delivery guarantee is the weak
    link - `etcd/queue.md`'s own IMPORTANT note says a producer not connected
    to the dispatcher can lose a message if that node dies before indexing and
    broadcasting, and `etcd/queue-p2p-route.md` §Phase 1 says the registry
    makes that path the common one and that the ack-before-index ordering
    "needs settling at the same time", which no source says was settled;
    ordering is the dispatcher's receive order and nothing claims a producer's
    order survives the forward hop or a dispatcher move; the failure paths are
    read from code and prose rather than demonstrated (single-node integration
    tests in `etcd/tests/queue.rs`, 11 pure routing tests in `src/route.rs`,
    and one happy-path end-to-end in
    `yt-cluster-lite/tests/topology/93b_etcd_upsert.sh`); and §Open in
    `queue-p2p-route.md` still owes ordering across a stream-to-unary fallback
    and what happens to an open stream when a consumer moves under it.

14. **What follows**
    The handover, each to the chapter that owns it: the latency claim this
    chapter deliberately does not price goes to 4.08 (the only latency
    statement in these sources - roughly half wire, half gRPC/HTTP2 and async
    scheduling, protobuf a rounding error - is `etcd/queue-p2p-route.md`
    §Phase 4 and names no run); notification against stored message to 4.09;
    the five wires a queue's messages can leave on to 4.10 (`etcd/bridge.md`);
    a `ch:{table}` queue that has no consumer at all to 4.11
    (`etcd/clickhouse.md`, `etcd/agent.md` §ClickHouse queues); and the
    approval gate a queue may carry, built behind the `approvals` feature but
    "not adopted yet" in the cluster, named here only as a boundary
    (`etcd/approval.md`, `etcd/agent.md` §Approvals - not adopted yet).

## What no source provides

- No measured numbers exist for the queue anywhere in the sources read. The
  cost model counts peer RPCs, not microseconds; the single latency sentence
  (half wire, half gRPC/HTTP2 and async scheduling, protobuf a rounding error)
  sits in `etcd/queue-p2p-route.md` §Phase 4 and names no run, no file and no
  figures. A chapter titled "delivery guarantee" would normally carry a
  dispatch-to-consumer figure; it cannot, and 4.08 inherits the debt.
- No adversarial or multi-node test of the failure paths.
  `etcd/tests/queue.rs` has 8 tests against one in-process server
  (`testing::start_server`), `src/route.rs`'s 11 routing tests are pure, and
  `yt-cluster-lite/tests/topology/93b_etcd_upsert.sh` drives a queue across three
  nodes on the happy path plus one rejected value. Nothing kills a dispatcher
  mid-flight, partitions a consumer's node or exercises the 300 s `;gone`
  path, so the tombstone-crossing and `release_stream` rules are documented
  and code-read, not demonstrated.
- No figure source for the route. The four placements (broadcast fallback,
  third-party dispatcher, dispatcher at an endpoint, co-located) exist only as
  a table; no source draws them, so the chapter's main illustration has to be
  built from the cost table rather than reproduced.
- No end-to-end wait bound for a message. `REDISPATCH` caps the re-look at 30
  s and `queue.md` says a message with no consumer simply waits, but no source
  states how long a produced message may sit before delivery, nor any way to
  observe the wait.
- No operator surface for queues. `yt_info('E')` counters exist for the
  etcd-into-Postgres route, the bridge and the etcd peers, but no source names
  a way to list queues, read a queue's depth, or see what a dispatcher
  currently holds and for which stream - so the chapter cannot tell an
  operator how to look at a queue, only how to use one.
- No cost or bound on the registry itself. A consumer stream is a replicated
  key, rewritten on every peer join, on promotion from Spare, and for
  tombstones up to 10 minutes old (`QUEUE_IDLE`). No source bounds the
  registry's size or its broadcast traffic for a cluster with many consumers,
  which is the obvious question once the registry is what makes the routing
  cheap.
- No statement of what a consumer may assume about order after a dispatcher
  moves. `first_idx` guarantees indexes do not repeat, and a late acknowledge
  names no newer message, but no source says whether the surviving line keeps
  its relative order across the move.

## In the contract, in no source read

- Any guarantee stronger than at-least-once. No source claims exactly-once.
  The at-most-once resolution argued in `etcd/queue-p2p-route.md`
  §At-most-once belongs to the requested-process design, and its own
  parenthetical settles the built behaviour as redelivery on stream close only
  - so the chapter's title word "guarantee" can be honoured as at-least-once
  with a never-on-timeout redelivery rule, and nothing more.
- A producer-side delivery guarantee. `etcd/queue.md` states the loss window
  (dispatcher dies after accepting, before indexing and broadcasting) and
  `queue-p2p-route.md` §Phase 1 states that the registry makes that path the
  common one and that ack-before-index needs settling with it. No source read
  says it was settled, so the chapter cannot claim a produced message is safe
  once put.
- "Ordered delivery" in any sense wider than one dispatcher's receive order.
  Nothing supports preservation of a producer's send order through the forward
  hop, order across several producers on several nodes, or order across a
  dispatcher move or restart.
- Queue definitions loaded from the database, and a CLI command to create a
  queue - both are TODO notes in `etcd/queue.md` §Create a queue. Likewise
  multiple producers as a sender stream
  (`/queue/{q_name}/producer@{node_id}`), which is a TODO there and Phase 4 in
  `queue-p2p-route.md`, and consumer filters, which are under §Open. The
  chapter can state these as **not built**, but it cannot deliver any of them
  as behaviour a reader relies on.
- Message-size and queue-depth enforcement. `queue-p2p-route.md` is explicit
  that there is nothing to enforce against yet, so the chapter must not
  present a size or depth limit as something a queue can be configured with.

## On the sources

Read from the sibling repos, not the site copies, as PLAN.md §\"Where the
source material is\" requires. Primary, both named by the plan's row 07:
`etcd/queue.md` (10.0 K, read whole - the three-call table, the client rules
list, the pipeline and the per-stage \"In detail\" walk, plus its own TODO
notes and the producer-loss IMPORTANT) and `etcd/queue-p2p-route.md` (34.8 K,
read whole - the cost model, Phases 1-5 with states, the \"dispatcher is an
ENDPOINT\" correction, the requested-process design, What must not regress,
Open). Supporting, inside the plan's `etcd/*.md` allowance: `etcd/agent.md`
(49.4 K) §§Queues (lines 289-406, the embedder's view: registry format,
`release_stream`, tombstones, probe and down timeout, rolling upgrade, Spare),
Known gaps (577-609) and In YT Cluster (416-521, the etcd-upsert
acknowledgement-on-cluster-commit rule, S3 tickets, `sge_notify_queue`);
`etcd/clickhouse.md` and `bridge.md` were only noted as boundaries, since 4.11
and 4.10 own them. Code and tests read for status tagging, not for prose:
`etcd/src/queue.rs` (the `Queue` doc comment and the constants
DISPATCH_TIMEOUT 5 s, REMOTE_DISPATCH_TIMEOUT 2 s, REDISPATCH 1 s /
REDISPATCH_MAX 30 s, PIN_STABLE 30 s, QUEUE_IDLE 600 s, `first_idx`),
`etcd/src/route.rs` (17 named unit tests including `the_cost_model_holds` and
`a_consumer_claim_outranks_a_producer_claim`), `etcd/tests/queue.rs` (8 tests,
single in-process server), and `yt-cluster-lite/tests/topology/93_etcd.sh` +
`93b_etcd_upsert.sh` for what is exercised end to end. `etcd/approval.md` (4.7
K) was read and is used only as a named boundary: it is not in the plan's
source table for this chapter, and `agent.md` records approvals as not adopted
by the cluster yet. `etcd-skv/`'s duplicate copies of queue.md and
queue-p2p-route.md were not used. House style taken from
`cap/p1/16-consistency-as-configuration.md` and the written
`cap/p4/01-the-glue-moved-into-the-database.md`, whose four-contract table
this chapter's queue column expands; the two closing section titles match the
Russian edition's existing «Где довод не работает» and «Что дальше»
(`cap/ru/p1/16-*.md`), and the Russian terms потребитель / производитель /
диспетчер / подтверждение follow the usage already in `cap/ru/p1`. The Part 4
chapter files 02-21 are still ~1.1 K stubs, so no sibling chapter text
constrained the split; boundaries were taken from the plan's rows: 4.06 owns
the KV API surface, 4.08 the measured latency, 4.09 notification against
stored message, 4.10 the bridge, 4.11 the `ch:` queue.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три вызова, четыре перехода и ничего не нужно объявлять
2. Диспетчера занимают заявкой, а не выбирают консенсусом
3. Порядок - это порядок прихода на диспетчер: сначала самое старое, одно
   сообщение одному потребителю
4. Потребитель - это UUID и поток, и записывает его сервер
5. Близость к потребителю: диспетчер должен стоять на конце маршрута
6. Подтверждение - это удаление, и оно идёт после фиксации
7. Подтверждение пересланного сообщения не удаляет ничего
8. Медленного потребителя отводят, а не объявляют мёртвым
9. Повторная доставка следует за закрытым потоком, а не за таймаутом
10. Откуда берётся «хотя бы один раз»: узел, молчавший дольше тайм-аута
11. Чего очередь не хранит: только память, ни перечитывания, ни лимитов
12. Запрос и ответ, и транспорт, которого ещё нет
13. Где довод не работает
14. Что дальше
