---
published: false
---

# 4.11 ClickHouse: queues, and the shadow cluster - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Three paths into ClickHouse, and none of them is a driver**
   Settles the chapter's organizing fact: three different mechanisms write the
   same ClickHouse table - ytserv's own sink (`on_commit_clickhouse`, Rust
   over hyper), the etcd server's `ch:` queue, and `CH` in a Python function -
   and all three put the same thing on the wire, `INSERT INTO <db>.<table>
   FORMAT JSONEachRow` over ClickHouse's HTTP interface. Sources:
   `yt-cluster-lite/tests/topology/94_clickhouse.sh` header table (`who writes` /
   `needs`), `yt-cluster/ytserv/src/state/clickhouse.rs` module doc (hyper
   used directly because tonic already compiles it in; `serve_clickhouse`
   gates it as `serve_rppd` gates `on_commit_python`), `etcd/clickhouse.md`
   §In short, `rppd/README.md` §ClickHouse client `CH`.

2. **A producer with an etcd client is the whole pipeline, and the queue's
   name is the target table**
   Settles the no-glue claim and the naming rule: a put to
   `/q/ch:events/p/<key>` is the entire path - no consumer, no watcher, no
   PostgreSQL - and the name after the prefix is the target, `ch:` or
   `clickhouse:`, with `ch:analytics.events` naming its own database, the
   table part trimmed and backtick-quoted (an embedded backtick doubled), and
   `ch:` alone remaining an ordinary queue; the value is one JSON object whose
   fields are columns, a missing column takes its default and an unknown field
   is skipped or refused per `input_format_skip_unknown_fields`. Sources:
   `etcd/clickhouse.md` §§In short, The queue name is the target;
   `yt-cluster-lite/tests/pipeline/README.md` §Direct route (200 of 200 produced
   messages landed, both spellings).

3. **The node that inserts is the first producer's, until it goes away**
   Settles who actually owns a `ch:` queue: with no consumer to pull the
   dispatcher anywhere, the dispatcher is the node of the first producer that
   found the queue unclaimed, recorded in `/q/{name}`, and it moves only when
   that node disappears - on the next put elsewhere - so `clickhouse_url` must
   be set on every node that may dispatch, not only the one that does today.
   Sources: `etcd/clickhouse.md` §§Which node inserts, Configuration (both
   settings read at every insert, a reconfigure takes effect at the next
   batch, an empty `clickhouse_url` on a reconfigure keeps the previous
   endpoint).

4. **The `ch:` queue holds everything, including the message that will never
   insert**
   Publishes the queue path's contract in full, against the reader's Kafka
   habits: oldest first within a batch; at least once while the dispatcher
   lives (a lost answer after the 30 s timeout re-sends, and a put made while
   the dispatcher was unreachable is broadcast so every configured node
   inserts it); memory only; no retry timer, so a failed batch waits for the
   next put; one unparseable row refuses the whole request and every later
   batch carries it again; an empty value is never sent and never removed; and
   no size limit at all - a long outage becomes one large request. Source:
   `etcd/clickhouse.md` §Delivery: what to rely on.

5. **The sink drops rather than grows: `clickhouse_queue` is a ceiling, not a
   target**
   Settles the thesis's bounded-queue claim where it is actually true - the
   ytserv sink, not the etcd queue: rows are handed over with `try_send` so
   the on-commit path never waits, at most `clickhouse_queue` rows (default
   10,000) are held, and past that the oldest row of the table a new row is
   for - else of the fullest table - is evicted and counted, because dropping
   analytics rows is the stated right trade against stalling the loop that
   also drives elections. Sources: `yt-cluster/ytserv/src/state/clickhouse.rs`
   (`Held::push`, `send_to_clickhouse`, `CH_DROPPED_FULL`, `yt_info('E')`'s
   `clickhouse` line), defaults in `yt-cluster/ytserv/src/rmc.rs` (1000 / 200
   ms / 10,000, Cluster scope), and `yt-cluster/resilience.md` F4 for the
   version where the drop was silent and nothing counted it.

6. **Retried, lost, dropped: the sink's three failures, and thirty seconds to
   insert**
   Settles what each failure costs: ClickHouse down, slow, a 5xx, 408 or 429
   holds the rows in order ahead of what came after them and waits 1 s
   doubling to 60 s; any other 4xx - a wrong row or a wrong table, where the
   same body would be refused again - is not retried and its rows are counted
   lost; nothing is held across a config reload or a stop, since this is
   memory only; and one insert gets 30 s from connect to reply, the fix for a
   hung ClickHouse stalling the batcher. Sources:
   `yt-cluster/ytserv/src/state/clickhouse.rs` (`retryable`, `Retry`,
   `CH_POST_TIMEOUT`, the `[ch-retry]` doc block), `yt-cluster/resilience.md`
   F4.

7. **Insert-only, and the table the sink will not create**
   Settles the shape of what arrives: a DELETE and a TRUNCATE are not sent at
   all - removing rows is the target table's own TTL, not the sink's job - an
   UPDATE lands as a new row, so `ReplacingMergeTree` is the reader's problem
   to choose; the JSON keys are the PostgreSQL column names; the target is
   `<clickhouse_db>.<table>` falling back to the PostgreSQL schema name when
   no database is configured, with a per-database override; and the sink
   issues no DDL, so a missing or mismatched table is a 4xx. Sources:
   `yt-cluster/ytserv/src/state/clickhouse.rs` module doc plus `target()` and
   `row_json()`, `yt-cluster-lite/tests/topology/94_clickhouse.sh` §The sink does
   not create the table, `yt-cluster/s3.md` (the same insert-only decision,
   stated as being as the ClickHouse sink's).

8. **Batching is the only performance knob, and the real limit is fan-in**
   Settles the cost model: rows flush when `clickhouse_batch_rows` (1000) have
   piled up or `clickhouse_batch_ms` (200) have passed, whichever comes first,
   one POST per target table however many rows it holds, one fresh connection
   per batch and no keep-alive, because a POST per row buys a TCP connect and
   an HTTP handshake each time; the derived scaling statement is fan-in rather
   than fan-out - at 200 ms a node flushes at most about five times a second,
   so a thousand nodes is roughly 5000 inserts/s and, more importantly, a
   thousand independent part streams for the merge tree. Sources:
   `yt-cluster/ytserv/src/state/clickhouse.rs` (`ChBatcher::start`),
   `yt-cluster/ytserv/src/rmc.rs` (defaults and scopes),
   `yt-cluster/topology-long.md` §ClickHouse (including the rejected proposal
   to fold flushes at a relay).

9. **The shadow cluster is a row: `cluster.xml` inside `yt_config`**
   Settles the chapter's second half: since 2026-09-29 (ytserv 0.19, deb 0.16)
   ClickHouse's `remote_servers` definition is module `C` row
   `clickhouse_cluster`, kept byte for byte, and each node parses it, fills
   every empty `<secret/>` from module `K` row `clickhouse`, adds its own
   `<macros>` from the first cluster whose `<host>` matches it, and writes
   `/etc/yt-cluster/clickhouse/yt-cluster.xml` through a temporary file and a
   rename only when the text changed - a broken edit is refused, logged and
   shown in `yt_info('E')` while the last good file stays, which is the
   behaviour one XML comment containing `--` paid for by stopping all three
   ClickHouse servers of the lab; the edit is leader-only, ClickHouse reloads
   `remote_servers` and `macros` itself, and keeper, zookeeper and listen stay
   per-node files. Source: `yt-cluster/clickhouse-cluster.md` §§What is where,
   What a node does with the row, Editing it.

10. **What it cost to make one configuration row arrive everywhere**
    Settles the price of the previous section's convenience, defect by defect:
    ytserv's runtime rows had to stay local under `session_replication_role =
    replica` or a follower's write was refused and the leader's backup
    position landed everywhere; recon had to skip them by filter; an `UPDATE`
    sent only its key and changed columns, so an edited row took effect
    nowhere until a restart; a row arriving by apply did not take effect; a
    transaction of several rows wedged a node from its third row on, which
    every synced table had and yt_config exposed (fixed in ytserv 0.19.4); the
    ids had to be made identical everywhere with a per-node sequence range;
    and a mirrored table has no per-node rows, which quietly made one lab
    node's rppd registration cluster-wide. Source:
    `yt-cluster/clickhouse-cluster.md` §yt_config synced: what it took.

11. **What the lab actually runs, and what "one click" covers**
    Settles the gap between the pillar and the deployment: pillar 17 claims
    one command sets ClickHouse up as a shadow cluster, and `ytctl
    --clickhouse` does install it and create the `config.d` link, while the
    lab's actual shadow is a three-shard cluster `yt`, one shard per node with
    an embedded Keeper ensemble on all three, each table a local `MergeTree`
    plus a `Distributed` table over them sharded by a hash of its sorting key
    - so the sink, the etcd queue and rppd keep writing the names they already
    had, and llm2 reads it back through a read-only user. Sources:
    `vkrinitsyn.github.io/yt/pillars.md` pillar 17,
    `yt-cluster/ytctl/src/actions/clickhouse.rs` (the install steps, and
    `CLICKHOUSE_SKIP_USER_SETUP` because the postinst prompt hangs apt),
    `yt-cluster/llm/agent.md` §ClickHouse on the lab.

12. **Two secrets, and one of them used to replicate in plain text**
    Settles the credential story both halves depend on: the inter-server
    cluster secret lives in module `K` row `clickhouse`, a JSON object
    encrypted with the app key and rendered into a 0640 file - with the honest
    converse that the app key cannot be taken back, so a retired node opens
    every `K` row for good - while the sink's own password sat in
    `clickhouse_url`'s userinfo as a replicated setting (V2) until 2026-11-26,
    when `clickhouse_password_secret` was made to name a store secret put into
    the URL in memory and a password in any URL setting became a refusal with
    an alert. Sources: `yt-cluster/secrets.md` rows V2, A3, A8 and fix F2;
    `yt-cluster/clickhouse-cluster.md` §What is where; `etcd/clickhouse.md`
    §Configuration (userinfo sends HTTP Basic and the connection is plain
    HTTP).

13. **What is tested here, and what the tests do not claim**
    States status rather than implying it: topology `94_clickhouse.sh` is
    declared a smoke test - ClickHouse answers from a node, three committed
    rows reach the table with their values intact, and a Python function
    writes through `CH` - the pipeline test puts 200 messages through the
    `ch:` queue and counts 200, the queue-side unit tests cover the name
    forms, target, URL forms and Basic auth header, and the combined-config
    work lists `clickhouse` among unit-only tests; the `clickhouse` cargo
    feature is off by default and `clickhouse_connect` is PyPI-only, so the
    deb cannot declare it. Sources:
    `yt-cluster-lite/tests/topology/94_clickhouse.sh`,
    `yt-cluster-lite/tests/topology/README.md`,
    `yt-cluster-lite/tests/pipeline/README.md`, `etcd/clickhouse.md` §Tests,
    `yt-cluster/combined-config.md` §Tests.

14. **Where the argument fails**
    Concedes the real things: the two paths have opposite overflow contracts -
    the sink drops the oldest rows silently by design, the `ch:` queue drops
    nothing and will instead carry one bad line forever - so "ClickHouse
    integration" is not one guarantee; neither path is durable, both being
    memory only; nothing reconciles a PostgreSQL table with its ClickHouse
    shadow, and no source offers a row-count check; the sink's knobs are
    documented only in code; and no measurement of sink throughput, latency or
    an actual queue-full event exists in any source read. Sources:
    `etcd/clickhouse.md` §Delivery against
    `yt-cluster/ytserv/src/state/clickhouse.rs`; `yt-cluster/resilience.md`
    F4; the absence noted in this chapter's gaps.

15. **What follows**
    Hands off: chapter 12 plans against the declared topology with DataFusion
    rather than inserting into it, chapter 18 decides where data should live
    between PostgreSQL, ClickHouse, Mongo and S3, and chapters 20 and 21 are
    the language model writing ClickHouse SQL against the catalog this
    chapter's shadow holds - with Part 3 ch. 13 owning the column encryption
    the `K` row story opens. Sources: `cap/PLAN.md` §4 Part 4 rows 12, 18, 20,
    21; `yt-cluster/llm/agent.md` §llm2.

## What no source provides

- No measured throughput or latency for the ytserv sink. Nothing says how many
  rows per second `on_commit_clickhouse` sustains, or what a batch costs end
  to end. The only quantity is derived arithmetic in
  `yt-cluster/topology-long.md` (at `clickhouse_batch_ms`=200 a node flushes
  at most ~5 times a second), and topology `94_clickhouse.sh` declares itself
  a smoke test with three rows.
- No source records `clickhouse_queue` actually filling. The drop path is read
  from `yt-cluster/ytserv/src/state/clickhouse.rs` and from `resilience.md`
  F4's description of the pre-fix behaviour; no test exercises eviction, so
  the chapter cannot say what a real overload looks like in `yt_info('E')`.
- Nothing quantifies the `ch:` queue's unbounded hold. `etcd/clickhouse.md`
  states "No size limit" and that a long outage becomes one large request, but
  no source gives a memory figure, a largest observed batch, or ClickHouse's
  own body limit at which that request starts failing.
- No comparison of the three write paths. Nothing measures the sink against
  the `ch:` queue against `CH` in Python for the same rows, so the chapter can
  publish three contracts but cannot give a choice rule on latency or cost.
- The sink has no prose documentation. `serve_clickhouse`,
  `clickhouse_batch_rows`, `clickhouse_batch_ms` and `clickhouse_queue` appear
  in no yt-cluster/*.md page; their names, defaults (1000 / 200 / 10,000) and
  scopes come from `ytserv/src/rmc.rs` and the doc comments in
  `ytserv/src/state/clickhouse.rs`, so the chapter's knob table cites code
  where every other chapter cites a document.
- Nothing on schema drift between the two sides. No source says what happens
  when a PostgreSQL column is added and the ClickHouse table is not changed,
  beyond the general 4xx-not-retried rule, and no source read puts ClickHouse
  under Schema Guard (Part 2), so the shadow has no migration story.
- No recorded run output for topology 94.
  `yt-cluster-lite/tests/topology/README.md` lists the script and the nightly
  suites, but no per-script result or nightly line for it was found, so the
  chapter can report what the test asserts and not when it last passed.
- The whole chapter is the write path. No source covers reading the shadow
  back consistently - no row-count reconciliation, no staleness window between
  a committed PostgreSQL row and its ClickHouse row - and the read side
  belongs to chapters 12, 20 and 21 instead.

## In the contract, in no source read

- "A bounded queue that drops rather than grows" is false of the chapter's
  queue half. `etcd/clickhouse.md` says the opposite twice: "No size limit.
  The batch is everything queued, however much", and with `clickhouse_url`
  empty a `ch:` queue "does not drop anything". The bound belongs to ytserv's
  sink (`clickhouse_queue`, default 10,000, oldest-row eviction) and is
  documented only in `ytserv/src/state/clickhouse.rs` and `ytserv/src/rmc.rs`
  - neither of the plan's two named sources. The chapter must split the claim;
  written as one sentence about ClickHouse it would be untrue.
- No source defines a shadow-cluster contract. The phrase comes from
  `vkrinitsyn.github.io/yt/pillars.md` pillar 17, not from
  `clickhouse-cluster.md`, and nothing states what the shadow is guaranteed to
  hold relative to the primary - no staleness bound, no completeness claim, no
  reconciliation. The mechanism is documented; the contract is not, so the
  chapter describes the first and declines the second.
- "ClickHouse in one click" is not supported for a multi-node shadow.
  `ytctl/src/actions/clickhouse.rs` installs the server and creates the
  `config.d` link, and `clickhouse_cluster` distributes `remote_servers`; but
  `clickhouse-cluster.md` explicitly keeps `keeper.xml`, `zookeeper.xml` and
  `listen.xml` as per-node files, and the lab's three-shard `Distributed`
  layout in `llm/agent.md` was assembled with exactly those drop-ins. No
  source shows one command producing a sharded, replicated cluster.
- No durability, exactly-once or cross-node ordering claim can be made for
  either path. Both are memory only; `etcd/clickhouse.md` gives at least once
  while the dispatcher lives and order only as the dispatcher received it, and
  the sink holds rows in a process-local structure that is discarded on a
  config reload or a stop.
- The plan also names `clickhouse-cluster.md` as covering queues; it does not.
  It is entirely about the `cluster.xml` row and the yt_config sync that
  carries it, so the queue and sink halves of the chapter rest on
  `etcd/clickhouse.md`, the sink's source, and the two tests.

## On the sources

Read in full: etcd/clickhouse.md (6.4K, the plan's primary source, all
sections), yt-cluster/clickhouse-cluster.md (4.8K, all sections),
yt-cluster-lite/tests/topology/94_clickhouse.sh (the ClickHouse smoke test,
including its long header comment, which is itself the clearest statement of
the two-mechanism split), yt-cluster-lite/tests/pipeline/README.md and
etcd_ch_queue_test.py (the 200-of-200 result and the `get_or_create_queue`
self-deadlock the direct route surfaced in etcds), etcd/queue.md (the queue
contract the `ch:` queue inherits), cap/p4/00-part.md and
p4/01-the-glue-moved-into-the-database.md (the part's job: publish each
subsystem's contract), cap/p1/16-consistency-as-configuration.md (house
style). Read in part: yt-cluster/resilience.md (F4 - the sink's untimed
`post()`, the queue filling and rows dropped silently, fixed 2026-10-13 with a
30 s limit), yt-cluster/topology-long.md §ClickHouse (ChBatcher fan-in
arithmetic, the rejected relay-folding proposal), yt-cluster/secrets.md (V2,
A3, A8, F2 - the ClickHouse password in a URL setting and the `K` row),
yt-cluster/combined-config.md (`clickhouse_db` as a database-scoped knob,
unit-only tests), yt-cluster/s3.md (insert-only stated as being as the
ClickHouse sink's), yt-cluster/llm/agent.md (the lab's three-shard Distributed
+ Keeper layout, the read-only user), rppd/README.md §ClickHouse client `CH`,
vkrinitsyn.github.io/yt/pillars.md pillar 17. Because neither named source
documents the sink, I also read the implementation as evidence:
yt-cluster/ytserv/src/state/clickhouse.rs (493 lines - module doc, `Held`,
`Retry`, `ChBatcher::start`, `send_to_clickhouse`, `target`, `row_json`, the
`yt_info('E')` line and the five counters), yt-cluster/ytserv/src/rmc.rs (the
three knob names, defaults 1000 / 200 ms / 10,000 and their Cluster scope) and
yt-cluster/ytctl/src/actions/clickhouse.rs (the install steps). The chapter
will have to tag those claims as read from code rather than from a document.
Not the sources, and not used: vkrinitsyn.github.io/etcd/README.md (610 bytes)
and etcd-skv/ (a second copy of the queue docs). No results file for topology
94 was found. One recursive grep for the phrase \"shadow cluster\" did not
finish on the network drive; the phrase was located directly in yt/pillars.md
pillar 17 and appears in none of the yt-cluster or etcd documents read.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три пути в ClickHouse, и ни один из них не драйвер
2. Продюсер с etcd-клиентом - это весь конвейер, а имя очереди - это целевая
   таблица
3. Вставляет тот узел, где оказался первый продюсер - пока он жив
4. Очередь `ch:` хранит всё, включая сообщение, которое никогда не вставится
5. Сток не растёт, а отбрасывает: `clickhouse_queue` - это потолок
6. Повторить, потерять, отбросить: словарь отказов стока и тридцать секунд на
   вставку
7. Только вставка: таблицу сток не создаёт, а удаление - забота ClickHouse
8. Батчинг - единственная настройка производительности, а предел - это fan-in
9. Теневой кластер - это строка: `cluster.xml` внутри `yt_config`
10. Чего стоило доставить одну строку конфигурации на все узлы
11. Что на самом деле запущено в лаборатории, и что значит «в один клик»
12. Два секрета, и один из них раньше разъезжался по кластеру в открытом виде
13. Что здесь проверено, и чего тесты не утверждают
14. Где аргумент не работает
15. Что дальше
