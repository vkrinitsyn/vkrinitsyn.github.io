---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "07"
order: 407
title: "Queues with order and delivery guarantee"
permalink: /cap/4/07-queues-with-order-and-delivery-guarantee/
---

# 07. Queues with order and delivery guarantee

> Chapter 06 left `/q/` closed: a put there is a message, not a key. This
> chapter opens it. A queue in YT Cluster is three etcd calls with nothing to
> declare, one dispatcher per queue holding the messages in memory, delivery
> to one consumer at a time, oldest first, and an acknowledgement that is a
> delete. The guarantee is at least once, and the chapter says exactly where
> the "at least" comes from: a closed stream hands its messages back, a slow
> one keeps them, and only a node silent past a timeout can make a message
> run twice. The reader should finish able to produce and consume on a queue
> from any etcd client, say which node holds a message and how many network
> hops it takes, put the acknowledgement in the right place relative to a
> commit, and name what the queue does not keep.

## Three calls, four hops, and nothing to declare

A queue is used with any etcd v3 client and three calls. The first put or
watch on a queue creates it; there is no definition, no CLI command and no
table row to write first.

| step | call | key |
|---|---|---|
| consume | watch one exact key, no range | `/q/{name}/c/{uuid}` |
| produce | put, the value is the message | `/q/{name}/p/{key}` |
| receive | a PUT event on that watch | a delivery key carrying the message's index |
| acknowledge | delete | the key the event carried |

`/q/` and `/queue/` are two spellings of one namespace, with `c`/`consumer`
and `p`/`producer` to match: `/q/jobs` and `/queue/jobs` are the same queue.
The crate's documentation asks for one spelling per queue everywhere, because
the queue's registry key is spelled the way its first user spelled it.
`{name}` and `{key}` are each one path segment; anything after a further `/`
in the producer key is dropped.

A message's path through the cluster is producer, producer's node,
dispatcher, consumer's node, client - five places and four hops, any of which
may be the same node. The rest of this chapter is about which of those hops
cross the network and what each one promises.

The crate's integration test
`the_short_spelling_receives_messages_not_its_own_registration` runs the
documentation's own example against an in-process server: a watch on
`/q/jobs/c/<uuid>`, a put on `/q/jobs/p/job-1`, the message arriving under
`/q/jobs/<idx>/job-1`, the delete, and nothing after it. It passed in the
crate's public CI run 47381468400 of 2026-12-04. **Tested**.

## The dispatcher is claimed, not elected by consensus

Each queue has one dispatcher, and the dispatcher holds the queue's messages.
Which node it is, is written in an ordinary replicated key, `/q/{name}`, with
the node's id as its value. Nothing votes on it. A node that needs a
dispatcher reads the key; if the node it names is online and is an endpoint of
the queue, the node adopts it; otherwise the node writes its own id and reads
the key back to confirm. Last writer wins, and the crate's design note states
why that is enough: a wrong winner costs an extra hop for the loser's traffic
until the registry converges, never a lost or a duplicated message, because
who owns a message is decided by the dispatcher, not by the registry.

Two claim rules decide who writes:

| claim | rule |
|---|---|
| consumer | the node hosts a consumer: it claims at once, and takes the queue over from a dispatcher that hosts none |
| producer | the node has a producer: it claims only a queue no one has claimed |

A node that is neither forwards a put to the dispatcher and keeps nothing.
When the registry gives no answer at all, the put is broadcast and the node
hosting the consumer delivers it; that path is the fallback and logs itself
as such. Inside the crate the routing state is one of three answers - this
node dispatches, a named node dispatches, unknown - and the third is the only
one that broadcasts.

The crate's tests that a consumer registers itself and claims the dispatcher,
that a dispatcher that is not online is elected again, that an unreachable
dispatcher is replaced, that a remote producer forwards to the dispatcher and
keeps nothing, and that a registry key is stored rather than queued, all
passed in run 47381468400. **Tested**, in-process and across in-process peers.

Chapter 06 described what a put means on a split: each side counts only the
peers it reaches. The dispatcher record is such a put. Read from the claim
rule, a split with a consumer on each side gives each side a dispatcher of its
own, holding the messages put on that side. **Derived**; no source and no
test describes a queue across a split.

## Order is the dispatcher's arrival order, oldest first, one consumer per message

"Ordered" has a precise and narrow meaning here. The dispatcher keeps its
messages in one in-memory line in the order it received them. Its dispatch
loop hands the oldest message no consumer holds to the first consumer that
accepts it; with several consumers there is no balancing between them, and
the next message goes to whichever accepts first. Delivery marks the message
as held by that consumer, and a held message is offered to no one else until
it is acknowledged or handed back. So each message has one owner at a time.

A message put before any consumer exists waits in the line and goes to the
first one that registers. A wake-up of the loop is only a wake-up: each one
walks everything undelivered, oldest first, rather than the message that
caused it. While the queue holds messages, the loop also looks again on its
own - 1 s after a wake-up, then with the wait doubling up to 30 s
(`REDISPATCH`, `REDISPATCH_MAX`) - so a consumer registered after the put, or a
peer online only later, still gets the message on a queue no one is writing
to.

Indexes are the dispatcher's. A dispatcher numbers its messages from the time
it started, in microseconds, so a dispatcher that restarts or moves starts
above anything an older one handed out. The integration test
`indexes_do_not_repeat_across_dispatchers` starts two servers in turn and sees
the second one's first index above the first one's and far above 1;
`messages_wait_for_a_consumer_and_arrive_oldest_first` and
`dispatch_walks_the_backlog_not_just_the_head` hold the rest. All passed in
run 47381468400. **Tested**.

What order is not, section 13 states.

## A consumer is a UUID and a stream, and the server writes it down

The `{uuid}` in the watch key is the consumer's identity. A watch key without
a valid UUID there takes the connection's id instead. The key must be watched
exactly: a range watch over `/q/` is an ordinary key watch and receives no
messages.

When a consumer watches, its node writes the registration
`/q/{name}/c/{uuid}`, a replicated key whose value names the node and the
stream:

```text
<node>;g=<generation>;s=<start>
```

Each connection of a client to a node is a stream with its own generation, and
generations grow with time, so a client that connected again or moved has the
newer one. `s=` is when the writing node's process started. `;draining` is
added for a stream that receives nothing new (section 8); `;closed` and
`;gone` mark tombstones (sections 9 and 10).

The registry is readable like any key, and the integration test
`the_registry_is_readable` reads both records back: the dispatcher record
naming the node, the registration carrying the same node, a generation and a
start. Passed in run 47381468400. **Tested**. It is also writable: a put there
overwrites the routing. The server writes the registry again whenever a peer
joins, so a stray write does not last, but nothing refuses it.

What keeps a registration from being taken for a message is the key's shape.
The dispatcher record has three segments and a registration five; a delivery
carries an index and a tail as well. The crate classifies by that structure,
not by a convention a client could break, and the unit tests
`the_registry_keys_are_not_queue_messages` and `queue_traffic_is_not_control`
hold it. A delete of a registry key is not reported to watchers as a DELETE
event (`queue_deletes_are_no_watch_events`). Both passed in run 47381468400.
**Tested**.

## Consumer affinity: the dispatcher belongs at an endpoint

The point of the registry is the route. Counted in peer calls per round trip
of a request/reply pair, on a cluster of N nodes:

| dispatcher placement | request leg | reply leg | round trip |
|---|---|---|---|
| no registry: broadcast | N-1 | N-1 | 2(N-1) |
| at neither end, a third party | 2 | 2 | 4 |
| at an endpoint | 1 | 1 | 2 |
| producer, dispatcher and consumer on one node | 0 | 0 | 0 |

On nine nodes the first row is 16 peer calls to move two messages between two
nodes, and every node stores a copy until it is acknowledged. The third row
is what the claim rules produce. A consumer's node claims the queue the moment
the consumer watches, so the dispatcher is at the consumer's end from the
first message, and every producer, on any node, reaches it in one hop. A
dispatcher at the producer's end would serve that one producer in one hop and
every other producer in two, which is why the consumer's claim takes the queue
over and the producer's does not. The fourth row is the single-node and
development case: nothing leaves the node.

The unit test `the_cost_model_holds` asserts the table as numbers - including
16 against 2 on nine nodes - so a change that brings the broadcast back fails
a test. It and `a_consumer_claim_outranks_a_producer_claim` passed in run
47381468400. **Tested** as arithmetic over the routing function; the counts
are peer calls, not time, and nothing in the sources measures them.

A consumer that moves leaves the dispatcher behind, a third party again. The
dispatcher follows a lone consumer: with exactly one consumer, on another
node, online and in place for 30 s (`PIN_STABLE`), and nothing outstanding or
waiting, the dispatcher record moves to that node. The 30 s is there so a
consumer reconnecting between two nodes does not churn a key every node
reads; "nothing outstanding" is there because the acknowledgement deletes by
index on the dispatcher, and moving it would strand what it holds. With two
consumers on two nodes the dispatcher stays where it is - there is no single
right place, and affinity is an optimisation, never a constraint on where a
consumer may live. `the_dispatcher_follows_a_lone_stable_consumer` and
`a_local_lone_consumer_pins_nothing` passed in run 47381468400. **Tested**.

An embedder can also declare a request/reply pair (`queue_link`), so the reply
queue's dispatcher is placed on the requester's node; section 12 has the
pattern. The declaration is **tested** by `queue_link_records_the_reply_queue`
in the same run.

## The acknowledgement is a delete, and it belongs after the commit

To acknowledge, a consumer deletes the key the event carried. The delivery key
is `/q/{name}/{idx}/{key}`, or `/q/{name}/c/{uuid}/{idx}/{key}` when another
node's dispatcher handed the message over, and the client should treat it as
opaque. The delete removes the one message whose index and key it names -
both, so a late delete from before a dispatcher restarted cannot remove a
newer message that happens to share the index. Acknowledgements may arrive in
any order and each removes only its own message.
`an_ack_removes_exactly_its_message`, `acknowledge_needs_index_and_key` and
`acknowledge_removes_only_its_own_message` passed in run 47381468400.
**Tested**.

The dispatcher holds the only copy of a message. A producer's node forwards
and forgets, a consumer's node hands the message on and keeps nothing, and
the acknowledgement deletes it on the dispatcher. There is nothing to read it
back from. That decides where the delete goes in a consumer:

- **After the work's transaction commits, never before.** A consumer that
  deletes on receipt and then fails has lost the message.
- **Not on a rollback.** Keep the message and try again; the queue will not
  hand it out a second time while the stream that holds it is open.
- **A message that can never succeed** goes to a dead-letter queue of the
  consumer's own first, and is acknowledged only then. The crate's
  documentation is plain that a failed message is never acknowledged without
  one.

The cluster's own consumer is the worked case. `ytserv` can upsert a queue's
JSON messages into a table with no Python on the way: a configuration row per
route names the queue and the target table. Every node registers an in-process
consumer, so the dispatcher hands a message to its own node's consumer first.
Each value is upserted in one transaction whose COMMIT is a cluster commit,
and the message is acknowledged when that commits. A rollback that may pass -
the database away, a cluster inconsistency such as `40001` - is not
acknowledged; the node retries it, 1 s doubling to 60 s. **Shipped**.

That consumer breaks its own rule in one case. A value PostgreSQL refuses as it
is - not JSON, or an SQLSTATE of class 22 or 23 - is rolled back, logged,
counted as rejected, and acknowledged. Routing such values to a dead-letter
queue, with nothing that failed acknowledged by default, is **design**. The
public scenario `topology/93b_etcd_upsert.sh` drives this route through a
non-leader node with a third-party etcd client: a queue message lands in its
table on every node, an array lands, a value that is not JSON is counted
rejected and the message after it lands. In nightly run `20261204-080407`,
suite `topology-3`: 32 passed, 0 failed. **Tested**.

`rppd`, the other consumer inside the cluster, follows the same order with a
dead-letter queue set and diverges without one: chapter 05 showed that with
`max_attempts` set and `dlq` NULL, the last failure is logged and the message
acknowledged.

## A forwarded message's acknowledgement deletes nothing

There is a stated gap in exactly the path the previous section's consumer uses
most. A producer on a node that is not the dispatcher's sends the dispatcher
its own key, `/q/{name}/p/{key}`. The dispatcher keeps that key as the message's
key, and a consumer on the dispatcher's own node receives it unchanged. That
key has no index, so the consumer's delete is accepted and removes nothing.
The message is not handed out again while that consumer's stream stays open,
but it stays in the dispatcher's memory, held for that stream. A consumer on
another node is not affected: its delivery key is rebuilt with the index.

With every node consuming, as the upsert route does, a message put through any
node but the dispatcher's is applied and acknowledged and still stays in the
dispatcher's memory. The crate's documentation names this as the common case
for that route. **Shipped**, as a known gap.

Two consequences follow from the code rather than from the documentation. The
message is held for the stream it went to, and what a closed stream held goes
back to the line (section 9), so if that stream closes while the dispatcher's
node keeps running, the message would be handed out again - an already-applied
message delivered a second time. And a queue holding such a message is never
empty, so it is never reaped (section 11). **Derived** from `Queue::put` and
the acknowledgement path; no test covers either.

## A slow consumer is drained, not declared dead

Two timeouts govern a consumer that does not keep up, and neither of them
moves a message.

A consumer on the dispatcher's node gets 5 s (`DISPATCH_TIMEOUT`) to accept one
message. A consumer on another node gets 2 s (`REMOTE_DISPATCH_TIMEOUT`) from
its own host, well inside the dispatcher's wait for that call. A consumer that
misses either is dropped from receiving: its registration gets `;draining`,
nothing new goes to it, and it receives a `canceled` frame with the reason,
`ETCD-E052`. It is told once, however often the stall is seen. The message it
did not take goes to the next consumer or waits.

What it already holds stays with it. A stream that stalls or cancels its
watch keeps what it was handed until the stream closes, and a client that
watches again on that same stream, under the same id, receives again and keeps
what it held. The crate's design note gives the reason in two lines: a slow
consumer is not a gone one, and a job run twice costs twice.

A plain key watcher - one outside `/q/` - gets the same treatment at 2 s
(`ETCD-E085`): its watch is cancelled and it must watch again. Writes never
wait on it.

`a_stalled_consumer_is_dropped_after_the_dispatch_timeout`,
`a_stalled_consumer_keeps_what_it_was_handed`,
`a_cancelled_consumer_keeps_its_message_until_its_stream_closes`,
`a_watch_made_again_on_a_draining_stream_receives_again`,
`a_remote_consumer_that_stalls_is_drained_on_its_node`,
`a_slow_consumer_is_told_once` and
`a_key_watcher_that_does_not_read_is_cancelled` passed in run 47381468400, as
did the integration test `a_cancelled_consumer_takes_no_more_messages`.
**Tested**.

## Redelivery follows a closed stream, never a timeout

Redelivery has one trigger in normal operation: the stream a message went to
closes. Then what that stream was handed, read or unread, goes back to the
line (`release_stream`) and the next consumer gets it. A client that connects
again, to this node or another, is a new stream; what the old one held goes
back, whatever the client registered since.

On the node hosting the stream this happens at once. Every other dispatcher
learns it from a tombstone, `<node>;g=<generation>;closed`, written to the
registration key and never stored. The tombstone rules exist so that two
writes crossing in the network cannot undo each other:

- a tombstone is taken only from the node it names;
- it removes that stream's registration or an older one, never a newer;
- that node's registration of that stream arriving after its tombstone is not
  stored.

A node that restarted cannot close its old streams; it no longer has them. The
start time in each registration covers that: a stream of a node with an older
generation than that node's current start is from before a restart, dead, and
what it held goes back. A restarted node also withdraws, at start and from
each peer it connects to later, the registrations it no longer hosts.

The dispatch loop checks on its own as well (`release_gone`): a message held
for a stream on this node that is neither receiving nor draining goes back,
and one held for a stream on another node goes back once the registry no
longer places that client there.

Delivery is marked before the message is sent, and the mark is taken back only
on a refusal. A delivery to another node that gets no answer may have been
carried out, so it stays marked for its stream; it is never handed out again on
a guess. A closed stream is the proof, and connections are probed so that a
dead client's stream does close: the standalone server sets HTTP/2 and TCP
keepalive at 30 s, and an embedder that mounts the services on its own server,
as `ytserv` does, sets keepalive there.

`a_message_handed_to_a_consumer_that_goes_is_handed_to_the_next`,
`a_tombstone_hands_back_what_its_stream_was_handed`,
`an_older_stream_closing_leaves_a_newer_registration`,
`a_registration_behind_its_tombstone_is_not_stored`,
`a_registration_from_a_restarted_node_releases_its_older_streams`,
`a_delivery_with_no_answer_is_held_for_its_stream`,
`a_tombstone_during_the_delivery_releases_it` and
`a_message_handed_to_a_consumer_on_a_node_that_drops_it_is_handed_again`
passed in run 47381468400, the last three across in-process peers.
**Tested**. The crate's three-process end-to-end check carries one queue
message from one node to a consumer on another and sees the delete end it
(check C1 of `e2e/run.sh`, same run, 24 passed). No test kills a process
holding a message and watches it move.

So a message can reach a second consumer after the first did part of the work.
The rule that follows is the consumer's: acknowledge after the work, and make
the work safe to find half done.

## Where at least once comes from: a node silent past the timeout

A closed stream is proof. A node that stops answering is not: it may be dead,
or only cut off from the dispatcher, with its consumer still working. The
queue waits before treating the two alike.

Each node asks every peer its `status` every 20 s and notes, from any call,
whether the peer answered. While a consumer's node is silent, what it was
handed waits for `queue_down_timeout`, 300 s by default, 0 meaning never. A
node back within that time keeps its messages. Past it, the dispatch loop
withdraws the consumer's stream on its behalf with a tombstone marked `;gone`,
which any node takes, and hands what it held to the next consumer. Nothing new
is routed meanwhile to a node that does not answer.

This is the one place the contract degrades to at least once. A node that was
only cut off may finish the work it held while another consumer runs it too.
Work behind a queue must be safe to run twice for exactly this case.

Two refinements keep a partition from looking like a death. A node that the
named node does answer does not take its `;gone` - it was cut off from the
writer, not from that node. And a peer that answers again after it was down is
a join both ways: each writes its registry and asks the other to write its
own, so a consumer withdrawn as gone meanwhile is registered again.

`a_consumer_on_a_node_down_past_the_timeout_is_withdrawn_on_its_behalf`,
`a_tombstone_on_behalf_of_a_down_node_is_taken_from_any_node`,
`a_tombstone_on_behalf_of_a_node_that_answers_is_not_taken` and
`a_peer_back_from_down_registers_its_consumers_again` passed in run
47381468400, with the timeout shortened to 60 s inside the test. **Tested**
in-process. No run partitions a real node for 300 s.

The registry has its own path back from a gap. A peer held Spare after a
failed write (chapter 06) gets no writes, the registry included, so it does not
dispatch on what it missed; promoted, it is sent each node's current part of
the registry whole. During a rolling upgrade the nodes write registrations in
the older bare `<node>` form until the last node is upgraded, and what a closed
stream held goes back only once its client has no stream left on that node.
`a_peer_promoted_from_spare_gets_the_registry_again` and
`an_older_member_gets_the_registry_in_its_form` passed in run 47381468400.
**Tested**.

## What the queue does not keep: memory only, no replay, no caps

**Messages live in the dispatcher's memory.** A restart of the dispatcher's
node loses every message it held, delivered or not. Chapter 01 published this
in the contracts table; this chapter adds where the copy is: one node, the
dispatcher, and nowhere else. **Shipped**.

**There is no replay.** An acknowledged message is gone, and there is no
offset or revision to read from again. A consumer that needs history needs a
table, or the bridge of chapter 10 to a log that keeps one. **Shipped**.

**There are no caps.** A message's value is a byte vector in an unbounded
in-memory line. The crate configures no gRPC message size limit and no queue
depth limit, so a queue whose consumer is gone grows for as long as producers
write to it, and a size declared by a producer is a promise nothing enforces.
**Shipped**, as stated by the crate's design note; bounds on message bytes and
queue depth are **not built**, and the note names them as the prerequisite for
any request envelope that refers to a limit.

**A queue is not torn down by itself.** The crate has a reaper,
`reap_idle_queues`, which drops a queue that holds no message, delivered or
not, has no consumer here or anywhere in the registry, and has been idle for 10
minutes (`QUEUE_IDLE`), together with its dispatcher record. The unit test
`only_an_idle_empty_unwatched_queue_is_reaped` checks each of those guards and
passed in run 47381468400. **Tested** in `etcds`. Nothing in the crate calls it:
an embedder that creates queues is to call it on a timer, and neither `ytserv`
nor `rppd` does. Inside YT Cluster a queue, once created, stays in memory and
its dispatcher record stays in the registry until the node restarts.
**Shipped**.

## Request and reply, and the transport that is not built

One composite pattern is built: a request/reply pair from two queues.

```text
A watches   /q/rpc-reply-A/c/<A>      the reply queue, A its only consumer
A puts      /q/rpc/p/<corr>           the request; the tail is the id
B receives  /q/rpc/<idx>/<corr>       B reads the id from the tail
B puts      /q/rpc-reply-A/p/<corr>   the reply
```

The producer key's tail survives the move to the delivery key, so one segment
of routing travels free; a correlation id fits there, a reply path does not,
so the reply address and anything structured go in the value. One reply queue
per client, not per request: queues are not torn down inside YT Cluster
(section 11), so a reply queue per request would leave one queue in memory per
request for the node's lifetime. A shared reply queue does not work either,
because with no consumer filter it hands each reply to whichever consumer
accepts first. With the pair declared by `queue_link`, the reply queue's
dispatcher sits on the requester's node and the round trip costs two peer
calls. All of this is **shipped**; filters are **not built**.

Chapter 06's cluster sequences are this pattern in use: a request on
`etcds-seq`, the answer on the client's own reply queue.

Everything that would turn the pair into a transport for a requested process -
work that is run rather than looked up, with a stream of output and a
deadline - is not built:

- **Between nodes, every message is one unary call.** A persistent peer
  stream, a `Deliver` RPC that the dispatcher opens to the consumer's node, is
  **design**. No node opens a stream to a peer.
- **There is no cancel.** A consumer can be told nothing once it holds a
  message; an abandoned request holds its consumer until that consumer's stream
  closes. **Not built**.
- **No envelope.** A JSON request envelope with a time to live decremented at
  every hop, capability matching on the producer's node from the consumer's
  registration, and limits enforced before the message is queued are
  **design**, and the limits wait on the caps of section 11.
- **No refusal distinct from a stall.** The dispatch loop knows accept, stall
  and drop. A consumer that refuses a message as wrong for it, with the message
  offered at once to a different consumer, is **design**.

What the design keeps from the built queue is the redelivery rule. In the
design, a request whose deadline expires fails to its requester and is not
redelivered, because a slow worker is not a dead one; in the built queue,
which has no deadlines, a message goes out again when its stream closes or
its node is silent past the down timeout. Neither redelivers because a
consumer is slow.

## Where the argument fails

**A producer's put is not durable.** The put answers once the message is in
the dispatcher's memory, forwarded there in one call when the dispatcher is
another node. A dispatcher that dies before a consumer acknowledges loses the
message, and the crate's documentation flags the window between a dispatcher
accepting a forwarded message and indexing it as one where a message can be
lost. The endpoint rule makes forwarding the common path: with a consumer on
one node, every producer elsewhere forwards. No source says that window is
closed. A produced message is safe once acknowledged by its consumer, not once
put.

**Order is one dispatcher's receive order, and nothing more.** No source
claims a producer's order survives the forward hop, that two producers on two
nodes are ordered against each other, or that the messages still waiting keep
their relative order across a dispatcher move or a split. Indexes never repeat;
that is a property of acknowledgements, not of order. The design note also
leaves open how ordering would survive a fallback from a peer stream to unary
calls, and what an open stream does when a consumer moves under it; neither
exists until the stream does.

**The failure paths are tested in-process.** The crate's tests that pass in
public CI run its rules across peers inside one process, and its end-to-end
script carries one message across three processes on the happy path; the
cluster's nightly drives one queue route across seven nodes, happy path plus a
rejected value. Nothing kills a dispatcher mid-flight, partitions a consumer's
node for 300 s, or crosses tombstones over a real network.

**Nothing is measured.** The cost table counts peer calls. No source gives a
dispatch-to-consumer latency, a bound on how long a message may wait for a
consumer, or the traffic of the registry itself, which every consumer's stream
adds to and every peer join rewrites, with tombstones kept for 10 minutes.

**An operator cannot see a queue.** The registry is readable, so the
dispatcher and the consumers of a queue are visible. Its depth, and what the
dispatcher holds for which stream, are not exposed anywhere the sources name.

**At least once is the ceiling.** Exactly once is claimed nowhere, and a
consumer that cannot be made idempotent has no mode of this queue that suits
it.

## What follows

Chapter 08 is the path from a key to a Python function with no SQL on the
way, and the latency this chapter does not price. Chapter 09 separates a
notification from a stored message - this queue stores, in memory. Chapter 10
carries a queue's messages to Kafka, AMQP, MQTT, HTTP and CloudEvents, where a
durable log can keep what this one does not. Chapter 11 is the queue named
`ch:<table>`, which has no consumer at all and writes into ClickHouse. A queue
can also require approvals before a message moves; that gate is built in
`etcds` behind a build feature that `ytserv` does not enable, and Part 3
chapter 16 takes it apart.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `etcds` repository, version 0.25.2,
commit `9cffb8e`; crates.io lists 0.25.2):

- `etcd/queue.md` - Using a queue (the call table, the example, the rules a
  client can rely on), Shortly (the pipeline), In detail (the producer-loss
  note).
- `etcd/queue-p2p-route.md` - The shape in question, Where it stands, Cost
  model, Plan (Phases 1-5), As built: the dispatcher is an ENDPOINT, Transport
  for a requested process (the middle leg, the request envelope, accept and
  reject, at-most-once, correlation, cancellation), What must not regress,
  Open.
- `etcd/agent.md` - Running it standalone (`queue_down_timeout`), Embedding it
  (`queue_link`, `reap_idle_queues`), Queues, In YT Cluster (etcd into
  Postgres, rppd), Approvals - not adopted yet, Known gaps.
- `etcd/src/queue.rs` - the constants `DISPATCH_TIMEOUT`,
  `REMOTE_DISPATCH_TIMEOUT`, `REDISPATCH`, `REDISPATCH_MAX`, `PIN_STABLE`,
  `QUEUE_IDLE`; `first_idx`, `acknowledges`, `next_undelivered`, `Queue::put`,
  `Queue::delete`, `is_reapable`, `reap_idle_queues`, `pin_to_consumer`;
  `etcd/src/route.rs`; `etcd/src/cluster.rs` (`KEEPALIVE`,
  `unicast_outcome`).
- `etcd/tests/queue.rs` (six tests, one in-process server), the unit tests in
  `etcd/src/queue.rs` (`test`, `node_tests`, `routing_tests`) and
  `etcd/src/route.rs` (16 tests); `etcd/tests/e2e_cluster.rs`
  `a_queue_message_reaches_a_consumer_on_another_node`, `etcd/e2e/run.sh`
  check C1. All in CI run 47381468400 of 2026-12-04 (`gh run view 47381468400
  -R vkrinitsyn/etcd --log`): `cargo test --all-features`, then the
  end-to-end script, 24 passed, 0 failed.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/93b_etcd_upsert.sh` - header and checks U1-U9; nightly run
  `20261204-080407`, suite `topology-3`, 32 passed, 0 failed.

Internal, read for mechanism and not reproduced: `ytserv`'s gRPC server
keepalive and its use of the `etcds` embedding calls (no call of
`reap_idle_queues`); `rppd`'s use of the same calls.

Earlier chapters this one refers to: chapter 01 (the four contracts), chapter
05 (retry and dead letter in `rppd`), chapter 06 (the `/q/` prefixes, the
write majority, Spare peers, the sequence queue pair), Part 3 chapter 16
(approvals).

External: none.

<!-- nav -->
*[&larr; 4.06 etcd API v3 as the cluster's key-value store](06-etcd-api-v3-as-the-clusters-key-value-store.md) &middot; [up: Part 4](00-part.md) &middot; [4.08 Key to queue to Python, with no SQL on the way &rarr;](08-key-to-queue-to-python-with-no-sql-on-the-way.md)*
<!-- /nav -->
