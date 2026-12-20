---
published: false
---

# 4.08 Key to queue to Python, with no SQL on the way - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 14 sections; the sources are thin for a
chapter this size.

## The sections

1. **The claim in one line, and what would falsify it**
   Pillar 13 quoted as written in `vkrinitsyn.github.io/yt/pillars.md` - a
   message reaches the Python function with no SQL and no database on the way,
   "so none of their latency" - and the chapter's own frame: this is a claim
   about what is absent from the path, which is settled, plus a claim about
   time, which is not. Part 4 ch. 01 deferred the argument here "where it can
   be measured rather than asserted"
   (`cap/p4/01-the-glue-moved-into-the-database.md`), and this section says up
   front how much of that promise the sources keep.

2. **The path, call by call**
   The four calls that are the whole mechanism, from `etcd/queue.md`'s own
   table: watch `/q/{name}/c/{uuid}`, put `/q/{name}/p/{key}`, receive a PUT
   event on the delivery key `/q/{name}/c/{uuid}/{idx}/{key}`, delete it to
   acknowledge. Then the rppd end: a `rppd_function` row whose `schema_table`
   is a `/q/` path, the function given `KEY` and `VALUE` rather than
   `TRIG`/`TABLE` (`rppd/README.md` §etcd test example,
   `rppd/test_fn_etcd.py`, `rppd/test_etcd.py`), and rppd consuming it
   "through the same in-process watch API" - `new_watcher` (`etcd/agent.md`
   §In YT Cluster, §Embedding it). Nothing is declared: the first put or watch
   creates the queue.

3. **What is not on the path: no WAL, no fsync, no 2PC, no SQL parse**
   The structural half of the claim, and it is fully supported: keys live in a
   map in memory and messages in the dispatcher's memory, nothing is written
   to disk, and `data_dir`, `wal_dir`, `snapshot_count`, `heartbeat_interval`,
   `election_timeout` are accepted and ignored (`etcd/agent.md` §What it is).
   No planner, no parse, no commit. The latency that is absent is therefore
   identifiable by name rather than by a measurement - and so is the
   durability bought with it.

4. **The latency is counted in hops, and there are two of them or none**
   `etcd/queue-p2p-route.md` §Cost model: peer RPCs per round trip - 2(N-1)
   for the broadcast fallback, 4 with registries and a third-party dispatcher,
   2 with the dispatcher at an endpoint (as built), 0 co-located. The table is
   asserted by a unit test (`route::tests::the_cost_model_holds`) so a
   regression to the broadcast shows up as a number; that makes the hop count
   checked and the time it takes still unmeasured, and the section says which
   of the two it is.

5. **The dispatcher is an endpoint, and co-location is the ordinary case**
   Why the two-hop row is the normal one rather than the lucky one:
   `Claim::Consumer` claims on the first watch with no hysteresis and takes
   over from a dispatcher hosting none, `Claim::Producer` claims only an
   unclaimed queue, and the dispatcher follows a lone remote consumer after
   `PIN_STABLE` 30 s (`etcd/queue-p2p-route.md` §As built, §Phase 5;
   `etcd/agent.md` §Queues). In YT Cluster the zero-hop case is arranged
   deliberately: on the etcd-into-Postgres route every node registers an
   in-process consumer so the dispatcher hands a message to its own node's
   first (`etcd/agent.md` §In YT Cluster).

6. **The cost that is not paid, and that one is measured**
   The counterfactual, with real numbers from
   `yt-cluster-lite/tests/cluster-test3.md` §Where the time goes, carried with
   their R3 conditions (3 nodes, c=1, 0.75 ms RTT, local leader, `wal=half`
   inert): per write statement `cluster_save` 0.16 ms at `nodes=0` against
   3.26 ms at `nodes=half`, `cluster_prepare` 3.62, `cluster_complete` 2.10;
   per transaction 2.577 ms / 388.0 tps against 18.257 ms / 54.8 tps, with
   PostgreSQL's own synchronous baseline at 4.410 ms / 226.8 tps; and the
   three prices of one check-in - 2500 µs remote leader, 650 µs with the HPC
   lease, 120-270 µs local (Part 1 ch. 18). This is what "no SQL on the way"
   removes, stated as the removal of a measured quantity rather than as a
   measurement of the queue.

7. **Half a round trip is wire, the other half is gRPC and the scheduler**
   The only direct statement about the queue path's own cost, and it is
   coarse: "roughly half of a round trip is wire and half is gRPC/HTTP2 and
   async scheduling, with protobuf serialization a rounding error"
   (`etcd/queue-p2p-route.md` §Phase 4). With it, the two facts that bound a
   hot pair: `peer_request` takes `node.kv_client.lock()`, so concurrent
   messages to the same peer serialize on that mutex, and the persistent peer
   stream that would remove the per-call preamble is Phase 4 - designed in
   that file and **not built**.

8. **The queue publishes timeouts, not percentiles**
   What the subsystem actually guarantees about time, and it is a drop
   threshold rather than a target: `DISPATCH_TIMEOUT` 5 s for a local
   consumer, `REMOTE_DISPATCH_TIMEOUT` 2 s for one on another node,
   `NOTIFY_TIMEOUT` 2 s for a key watcher, each ending in a `canceled` frame
   with its reason - ETCD-E052 for a consumer, ETCD-E085 for a watcher - and a
   re-watch to receive again (`etcd/queue.md`, `etcd/agent.md` §Queues). A
   slow consumer is dropped, never a slow one retried: the contract bounds the
   dispatcher's patience, not the message's age.

9. **The worst case is a missed wake-up, and it is thirty seconds**
   `REDISPATCH` from `etcd/agent.md` §Queues: a wake-up is only a wake-up,
   never matched to a message, and while a queue holds messages the loop looks
   again on its own 1 s after a wake and up to 30 s apart after that. That is
   the published upper bound on this path's latency, and it is three orders of
   magnitude above the hop model. The history behind it is in
   `yt-cluster-lite/tests/pipeline/README.md`: the dispatcher once dropped every
   wake but the first (`if x.idx > 0 && r != x.idx { continue }`, front-push
   against back-read), so the second producer put stalled the queue for good -
   fixed, and the reason the loop no longer trusts a notification.

10. **The instruments exist; no number has been published**
    An audit of what the system can already measure and what has been run.
    Shipped per-call instruments, all in `rppd/README.md`:
    `rppd_function_log.took_ms` per call, the breaker's `breaker_slow_ms`, and
    the traffic shaper steering by `target_ms` with its `throttled` notice
    carrying `took_ms_p50` - a learned target of twice the 10th percentile of
    the last 100 calls when `target_ms` is 0, and `max_parallel` 0 meaning no
    shaping at all out of the box. Against that: `yt-cluster-lite/tests/BENCH.md`
    opens "A ToDo, not a result. None of §1's matrix has been run", and no
    document in `yt-cluster-lite/tests/` times a key-to-queue-to-Python delivery.
    The chapter states that plainly instead of deriving a figure.

11. **What the pipeline test proves is losslessness, not latency**
    `yt-cluster-lite/tests/pipeline/README.md` (2026-09-15, ytserv 0.14.0, 3-node
    lab) counted at every hop: 20 inserted, 13 queue puts, 13 dispatched, 13
    acknowledged, 13 executed, 13 ClickHouse rows - "every message that enters
    the queue now comes out the far end" - and 200 of 200 on the no-Python
    `/q/ch:<table>/` route. The shortfall is upstream and on the SQL path, not
    the queue's: only 13 of 20 committed rows fired `on_commit_python` at all,
    still open, visible only under concurrent clients. The section reads that
    as evidence for the chapter's structural claim and against treating it as
    the latency result it is not.

12. **The moment the function touches `DB`, Part 1's price returns**
    Pillar 13's own second sentence - "when the function needs to save or
    load, the `DB` binding is right there" - priced. `DB` is a PostgreSQL
    connection, so `DB.commit()` inside the function is a cluster commit at
    that table's level and costs what §6 measured; the queue saved the trip
    in, not the trip out. Two operational edges from the sources: a read-only
    function must still end its transaction or psycopg2 leaves the backend
    `idle in transaction` holding ACCESS SHARE and blocking DDL
    (`yt-cluster-lite/tests/pipeline/README.md`, trap 3), and `SECRET` deliberately
    reaches neither a table nor etcd (`rppd/README.md` §Secrets).

13. **Where the argument fails**
    The concessions, each named: the chapter delivers a structural argument
    plus a measured avoided cost, not a measured end-to-end latency, and the
    plan's word "measured" is met only in that second sense; the hop model is
    a unit-test assertion about RPC counts, not about time; there is no p50 or
    p99 for a delivery anywhere; the lab is a 2013 i5-4670 at 0.75 ms RTT on 1
    Gb/s, which R3 says is not a good network and which the capacity index
    does not normalise; the one-core origin starved a runtime worker badly
    enough to need `block_in_place` (`pipeline/README.md`), so a figure from
    this rig would describe the rig; no Redis or Kafka latency was measured
    here, so the comparison a reader wants is not in the book; and the
    guarantees given up for this speed are Part 4 ch. 01's four-contract
    table, cited rather than restated.

14. **What follows**
    Chapter 09 splits the two contracts this path can carry - a notification
    and a stored message - which is the question this chapter's timings make
    urgent; chapter 10 is the bridge for the durable log this path is not;
    chapter 11 is the `ch:` queue whose 200/200 appears here; the adaptive
    limits that bound this path under load were chapter 05.

## What no source provides

- No end-to-end latency measurement of the key-to-queue-to-Python path exists
  in any source. Nothing in `yt-cluster-lite/tests/` times a put-to-invocation
  delivery; `BENCH.md` states in its first line that none of its matrix has
  been run. The chapter's central number does not exist.
- No percentile distribution of anything on this path - no p50, p95 or p99 for
  dispatch, for delivery or for a function call. The only latency-shaped
  published figures are timeouts (5 s, 2 s, 2 s), a redispatch interval (1 s
  to 30 s) and a sample `took_ms_p50` of 2400 inside an illustrative JSON
  notice.
- No measurement of the in-process watch path against the gRPC one, although
  the zero-hop claim rests on it. `new_watcher` is documented as the same
  protocol in-process; what that saves in microseconds is nowhere.
- The "roughly half wire, half gRPC/HTTP2 and async scheduling" split is
  presented as measured in `queue-p2p-route.md` but carries no figures, no rig
  and no method, so it can only be quoted as the author's measurement, not
  reproduced.
- No comparison against the services this path replaces. A reader's real
  question - is this faster than Redis pub/sub or a Kafka topic on the same
  hardware - has no answer here, and R5 forbids a competitor benchmark that
  was not run here.
- No figure for the cost of the rppd executor itself: context pool
  acquisition, the Python interpreter's own per-call overhead, and the
  `rppd_function_log` row written per call (its existence is documented, its
  cost is not), all of which sit between the delivery event and the function
  body.
- A measurable gap that would close most of the above cheaply: one run of
  `pipeline/` with `took_ms` read from `rppd_function_log` against the
  producer's own clock, on the 3-node lab, at c=1 and under concurrency. It
  needs a rig session, not new code.

## In the contract, in no source read

- The plan row's thesis word - "the latency argument, **measured**" - is not
  supported for the path itself. What the sources measure is the cost the path
  avoids (`cluster-test3.md`) and the hop count it pays (a unit test asserting
  RPC counts). Recommend the contract be corrected in PLAN.md the way chapter
  01's was on 2026-11-30, to something like "the latency argument: what is
  removed, measured; what remains, counted in hops and not yet timed" - or
  that the measurement be run before the chapter is written.
- Part 4 chapter 01 already promises in published prose that the argument "is
  deferred to chapter 08 where it can be measured rather than asserted". As
  the sources stand, chapter 08 cannot keep that sentence, so either the
  measurement is taken or that line in
  `p4/01-the-glue-moved-into-the-database.md` is corrected together with the
  plan row.
- Pillar 13's "so none of their latency" is a quantitative claim in its own
  words and is supported only as a structural one: nothing on the hot path
  parses SQL, writes WAL or fsyncs. The clause cannot be turned into a figure
  from these sources.
- No source supports a claim that this path is low-latency in absolute terms,
  nor any ordering of it against an external queue. Both must stay out of the
  chapter.

## On the sources

Read, all from the authoritative locations named in PLAN.md §\"Where the
source material is\", not the abridged site copies: `cap/PLAN.md` §4 Part 4
(the 08 row and the part's verbatim outline);
`vkrinitsyn.github.io/yt/pillars.md` (pillar 13, two sentences - the entire
named source on that side); `etcd/queue.md` (9,994 bytes, the plan's other
named source: the client contract, the four calls, the timeouts,
at-least-once, memory-only, and the §\"In detail\" hop-by-hop pipeline with
its \"0-1 network synch calls, no locks\" and \"no network call if no response
required OR same node\" annotations - no timing figure anywhere in it);
`etcd/queue-p2p-route.md` (34,838 bytes, §Cost model, §Where it stands, §As
built, §Phase 4, §Phase 5, §What must not regress - this is where the
chapter's quantitative spine actually is, and the plan row does not name it);
`etcd/agent.md` (49,401 bytes, §What it is, §Supported API, §Keys, §Embedding
it, §Queues, §In YT Cluster, §Known gaps); `rppd/README.md` (20,624 bytes -
the real one: §etcd test example with the `/q/test` `schema_table` row,
§Secrets, §Circuit breaker, §Traffic shaper, §Tracing, §End-to-end tests) plus
`rppd/test_fn_etcd.py`, `rppd/test_etcd.py`, `rppd/problems.md` (R1, the
cancelled-watch re-watch, fixed in 0.2.17 - none open), `rppd/TODO.md`;
`etcd/problems.md` (none open); `yt-cluster-lite/tests/pipeline/README.md` (the
on-commit chain, the stage-by-stage lossless counts, the direct `ch:` route
200/200, the three fixed bugs, the open `on_commit_python` shortfall, the
three traps); `yt-cluster-lite/tests/cluster-test3.md` (§Results, §Where the time
goes - the per-stage microsecond accounting and the three check-in prices);
`yt-cluster-lite/tests/BENCH.md` (the negative evidence: nothing in its matrix has
been run). Style and continuity: `cap/p1/16-consistency-as-configuration.md`,
`cap/p1/14-the-write-path-statement-by-statement.md` and `cap/p1/18-...hpc.md`
section lists; `cap/p4/00-part.md`;
`cap/p4/01-the-glue-moved-into-the-database.md` in full, which both supplies
the four-contract table this chapter must cite rather than restate (R7) and
contains the promise this chapter cannot fully keep. Russian closers taken
from the existing mirrored edition (`cap/ru/p1/16-...md`): «Где довод не
работает», «Что дальше». Every source the plan row names exists; the plan row
simply names two of the eight files the chapter needs, and
`etcd/queue-p2p-route.md`, `yt-cluster-lite/tests/pipeline/README.md`,
`yt-cluster-lite/tests/cluster-test3.md`, `yt-cluster-lite/tests/BENCH.md` and
`rppd/README.md` should be added to it. Nothing was read from internal code
internals for this chapter, so R4's internal-source constraint does not bite
here; all five main sources are in the public-or-quotable column.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Утверждение в одну строку - и что его опровергло бы
2. Путь, вызов за вызовом
3. Чего на этом пути нет: ни WAL, ни fsync, ни 2PC, ни разбора SQL
4. Задержка здесь считается переходами, и их два или ноль
5. Диспетчер - это конечная точка, и совмещение на узле - обычный случай
6. Цена, которую не платят, - и она измерена
7. Половина обхода - провод, вторая половина - gRPC и планировщик
8. Очередь публикует таймауты, а не перцентили
9. Худший случай - пропущенное пробуждение, и это тридцать секунд
10. Приборы есть, но ни одно число не опубликовано
11. Конвейерный тест доказывает отсутствие потерь, а не задержку
12. Как только функция обращается к `DB`, цена части первой возвращается
13. Где довод не работает
14. Что дальше
