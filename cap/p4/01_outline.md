---
published: false
---

# 4.01 The glue moved into the database - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **The six, and what each one is there for**
   Settles the inventory the rest of the part is measured against: a function
   runtime, a cache/KV, a queue, a secret store, an analytics engine, a
   service registry, and the real cost of each as a second place where a thing
   can be true. Backed by `vkrinitsyn.github.io/yt/pillars.md` pillars 10-14,
   16, 17 (the five replacements named by the product itself) and Part 1 ch.
   09-10 for the cost argument; the six-service framing itself is the
   chapter's own assertion and says so.

2. **The sentence this chapter exists to refuse**
   Settles that Part 1's consensus arbitrates writes to tables only, and that
   the KV and queue surface running in the same process uses none of it - so
   "the queue is inside the cluster, therefore the queue is consistent" is
   false at the last step. Backed by `etcd/agent.md` §What it is, verbatim:
   "Replication is a broadcast, not consensus", last write received wins, no
   revisions, a watch starts from now, `compact` answers and does nothing.

3. **What actually moved inside: two programs**
   Settles what the subsystems are, not what they replace: `rppd` is a
   PostgreSQL extension plus a service whose trigger notifies on
   insert/update/delete and runs a Python function with `DB`, `TOPIC`,
   `TABLE`, `TRIG` and up to three trigger columns, configured as rows in
   tables its own extension creates (`rppd/README.md` §§Top features, Overall
   architecture, Usage, Python samples); `etcds` is an etcd v3 API server on
   tonic doing two jobs - a replicated KV with watches, and queues under `/q/`
   and `/queue/` - run standalone or embedded, with both ytserv and rppd
   embedding it (`etcd/agent.md` §§What it is, Embedding it, In YT Cluster:
   ytserv mounts the etcd services on its own gRPC port 7421, no 2379 and no
   HTTP gateway).

4. **The API is etcd's own, and part of it answers without doing anything**
   Settles pillar 12's "any language with an etcd client is already a client"
   as a checkable claim rather than a promise, and settles the holes in it in
   the same breath: `.github/proto-compare.sh` fails on any difference from
   etcd's own proto files and on any proto of etcds' own, while `compact`,
   `defragment` and `move_leader` answer and do nothing, `Election` answers
   `unimplemented`, `downgrade` refuses ENABLE because there is nothing on
   disk, and `max_txn_ops`/`max_request_bytes` are stored and not enforced.
   Source: `etcd/agent.md` §Supported API, §Changing the crate; pillar 12.

5. **The key-value store is memory only, and five settings are read and
   discarded**
   Settles durability for the KV and the queue: keys in a map in memory,
   messages in the dispatcher's memory, nothing on disk, and `data_dir`,
   `wal_dir`, `snapshot_count`, `heartbeat_interval`, `election_timeout`
   accepted and ignored - a configuration honoured silently and one read and
   discarded look identical from outside. A starting node loads the keys of
   the first peer that answers (`announce_and_sync`); a cluster that stops
   entirely starts empty; with `cluster` empty a node invents its own uuid, no
   peer accepts it, and it says so at error level. Source: `etcd/agent.md`
   §What it is, §Running it standalone.

6. **Replication is a broadcast, and it is scoped by prefix and zone**
   Settles that "replicated to every peer" is the default and not the rule:
   `local_prefix`/`local_prefix_except`, `local_only_prefix` (loopback callers
   only), `readonly_prefix` (only the embedder writes, in-process), and
   `zone`/`zone_prefix`/`peer_zones` decide which keys leave a node at all -
   and `/secret/` is `local_prefix`, `local_only_prefix` and `readonly_prefix`
   at once with `skv_secrets` on, which is how the fourth of the six (pillar
   14's secret store) actually moved inside. Source: `etcd/agent.md` §Running
   it standalone (the settings table) and §In YT Cluster ("The secret
   mirror"); pillar 14 for the claim the prefix policy implements.

7. **Delivery is at least once, and these are the shapes that make it so**
   Settles the queue's delivery contract and the three distinct mechanisms
   behind the phrase: a consumer's node down for less than
   `queue_down_timeout` (300 s) keeps what it was handed and after it the
   messages may run twice; a leader lost between an approval's release and its
   record's delete leaves the message waiting with its count complete, so the
   next approval releases it again; and a forwarded message keeps its producer
   key, which has no index, so a consumer on the dispatcher's own node
   acknowledges nothing and that queue is never reapable. Settles also what is
   *not* at-least-once theatre: a stalled consumer is marked draining and
   keeps what it holds, never dropped on a timeout, "a job is not run twice".
   Source: `etcd/agent.md` §Known gaps, §Queues; `etcd/queue.md` §Using a
   queue.

8. **Leases, locks and sequences are the one part the cluster lends its leader
   to**
   Settles the exception to everything above, and corrects the flat "nothing
   survives a restart": leases, locks and sequences are decided by one leader,
   kept as system records, and in the cluster that leader is YT's Boss -
   `set_leader(<Boss uuid>)` on each 5 s tick and as an election is won, never
   before this node's kept records are read back, a superseded etcds leader
   fenced by the takeover's ballot - with the records in each node's own
   `yt_config` module `Q`, counted once a majority holds them, so a restart of
   every ytserv finds the sequences, leases and locks again and a lock stays
   held. Standalone, with no embedder's leader, a split has one leader each
   side and both lists stand after it heals. Source: `etcd/agent.md` §Leader,
   leases and locks, §System records and sequences, §In YT Cluster "Leader,
   leases, locks and sequences - adopted" (arch1_22.md part 2), §Known gaps
   [coord].

9. **In the runtime, mastership is a row, not an election**
   Settles rppd's own weakest point, in its own words - "No cluster leader
   election, but whoever be able to safe and undoubted updated self as master
   on configuration table" - with the consequence the source states: only the
   master runs scheduled jobs, the other nodes keep their schedules moving, so
   a new master does not fire the jobs it missed; a handover therefore has a
   window in which a scheduled job does not run at all rather than running
   twice. Settles too the caveat every reader meets in the first hour:
   selecting the row by id inside an `INSERT` trigger can find nothing at the
   transaction's isolation level, and the documented workaround is a
   one-second sleep in the function - owed a better answer by ch. 02. Source:
   `rppd/README.md` §Overall architecture, §Usage note.

10. **The five contracts, side by side**
    The table the whole part is read against, one column each for tables (Part
    1), the key-value store, the queue, leases/locks/sequences and Python
    functions, by row: what arbitrates, durability, survives a full cluster
    stop, ordering, delivery, what happens on a split, how it is configured.
    Derived - every cell traces to a section above or to Part 1 ch. 12, 16, 29
    - and says so; the analytics engine has no column here because ch. 11 and
    12 own its contract, which is itself part of the chapter's honesty.

11. **What the cluster already runs through it, and the two features it does
    not build**
    Settles that the collapse is used rather than offered, and states the
    status of each use: etcd into Postgres (module `F`, rows `feed.<event>`)
    where a value is upserted in a transaction whose COMMIT is a cluster
    commit and the message is acknowledged when that commits - with the one
    documented break of the rule, a value PostgreSQL refuses as it is
    (SQLSTATE class 22 or 23) being rolled back, counted rejected and
    acknowledged, and the dead-letter behaviour that is planned and not built;
    S3 tickets on a plain queue, memory only, so a missing ticket proves
    nothing; sge's roll outcomes on `sge_notify_queue`; the 30-second schema
    map in the plain KV; rppd consuming through the same in-process watch. And
    what is in the code but off: ytserv builds neither `approvals` nor `auth`,
    and adopting auth needs one `peer_token` from the cluster's secret store
    and signon's tables in the cluster's database first. Exercised by
    `topology/93_etcd.sh`, `93b_etcd_upsert.sh`, `36b_skv_bridge.sh`,
    `92_rppd.sh` and `pipeline/` in `yt-cluster-lite/tests`, nightly. Source:
    `etcd/agent.md` §In YT Cluster, §Approvals - not adopted yet, §Auth - not
    adopted yet; `rppd/README.md` §End-to-end tests.

12. **What collapsing the stack actually buys**
    Settles the payoff in three claims the sources support: fewer lifecycles
    rather than fewer features (Part 1 ch. 11's estate argument extended - one
    daemon per node absorbing the next five services, Rust binaries with no
    JVM, pillar 30); one operating language, settings and jobs as rows and
    status as a `select`, extended from `yt_config` to rppd's own tables
    (pillar 22, Part 1 ch. 29, `rppd/README.md` §Overall architecture); and
    one standard interface instead of a bespoke one, which is the reason the
    collapse is tolerable at all. The latency claim - a message reaching a
    Python function with no SQL and no database on the way, pillar 13 - is
    named and deferred to ch. 08, where it can be measured.

13. **Where the argument fails**
    Concedes, each against a source: there is no durable replayable log and no
    offset to rewind to, so Kafka is still the answer for that workload and
    ch. 10's bridge is an interface to it, not a replacement; nothing here is
    exactly-once; the KV is a cache and a discovery surface, never a source of
    truth; one node's restart is cheap and a coordinated full stop returns an
    empty store with no documented procedure for rebuilding it - **not
    built**, in any source read for this chapter; a diverged KV after a heal
    has no repair path of the kind Part 1 ch. 23 gives rows; and the sixth
    service did not move at all - discovery became expectations about DNS (ch.
    19), which is still a dependency on DNS.

14. **What follows**
    Maps the part against the contract table just published: ch. 02-05 the
    runtime (functions, the `DB`/`CH`/`SECRET`/DataFusion bindings,
    `test(level)`, cadence/circuit breaker/traffic shaper), ch. 06-11 the data
    plane (the etcd API, ordered and routed queues, the measured latency
    claim, notification against stored message, the bridge, ClickHouse), ch.
    12-19 placement and shape, ch. 20-21 the model as glue and its measured
    quality - each inheriting this chapter's rule: say what the subsystem
    promises before saying what it replaces.

## What no source provides

- No measurement anywhere for anything this chapter claims: no convergence
  window for the broadcast, no bound on the rppd master-handover window (the
  status file already tags it derived and unbounded), no figure for how long
  `announce_and_sync` takes on a node starting against a large store. The
  chapter is a contract chapter and can publish no price.

## In the contract, in no source read

- The plan's phrase "publishes each subsystem's contract the way Part 1
  published each setting's price": no source read gives a price - a latency, a
  throughput, a cost - for the key-value store, a queue hop or a function
  call. Part 1's settings chapters could quote `cluster-test3.md`; this
  chapter has no equivalent run, and the only latency claim in the part
  (pillar 13) is deferred to ch. 08 and is not measured in any source read
  here. The chapter can publish contracts, not prices, and should say so.

## On the sources

"Sources read in full or in the named sections: `etcd/agent.md` (49.4 K -
§§What it is, Supported API, Keys, Running it standalone, Leader leases and
locks, System records and sequences, Queues, In YT Cluster incl. the three
adoption subsections, Known gaps, Changing the crate); `rppd/README.md` (20.6
K - §§Top features, Overall architecture, Usage, What a function requires of
the schema, Tracing, Schema, TODO, End-to-end tests); `etcd/queue.md` §Using a
queue; `vkrinitsyn.github.io/yt/pillars.md` (all 30). Orientation:
`cap/PLAN.md` §§2, 3, \"Where the source material is\", 4 Part 4;
`cap/p4/00-part.md`; `cap/p1/16-consistency-as-configuration.md` and its
Russian counterpart for section-title register. The abridged on-site copies
were avoided as the plan instructs.\\n\\nThree things the already-written
chapter at `cap/p4/01-the-glue-moved-into-the-database.md` (15.8 K, 9 content
H2s) does not yet carry, and this skeleton adds, all from `etcd/agent.md`: (1)
§In YT Cluster \"Leader, leases, locks and sequences - adopted\" says ytserv
now supplies the leader as YT's Boss, fences a superseded etcds leader by the
takeover's ballot, and keeps leases, locks and sequences as `yt_config` module
`Q` records counted at a majority, so they survive a restart of every ytserv -
which both contradicts the chapter's flat \"nothing survives a restart\" and
settles the row `01_status.md` currently tags **derived** (\"that Part 1's
cluster supplies that leader\"). The PLAN.md row for ch. 01 was written
against the older state and understates what shipped here; it is worth
correcting in the same pass. (2) The prefix and zone policy (`local_prefix`,
`local_only_prefix`, `readonly_prefix`, `zone_prefix`, `peer_zones`), and
`/secret/` being three of them at once - the only source read that explains
how pillar 14's secret store moved inside, which the chapter lists among the
six and never explains. (3) §In YT Cluster's real users of the queue -
etcd_upsert's \"acknowledgement follows the cluster transaction\" rule with
its one documented break and its planned-not-built dead-letter design, the S3
tickets, `sge_notify_queue`, the schema map - plus `approvals` and `auth`
being features the cluster does not build. These carry R2 status that no other
chapter of Part 4 owns.\\n\\nMissing or not what the plan implies: pillar 27
cites \"`agent.md` as the platform on one page\", but there is no
`yt-cluster/agent.md` - only `etcd/agent.md`, `rppd/README.md` and
`yt-cluster/llm/agent.md`, each per subsystem. The pillar can be cited as a
claim about the project's documentation practice, not as a platform-wide file
this chapter read. `yt-cluster/arch1_22.md` (37 K) exists and is referenced by
agent.md's adoption section; it was not read for this outline and would be the
place to verify the ballot-fencing claim before it is stated as
**shipped**.\\n\\nSizing: 14 content H2s at Part 1's density (ch. 16 ran 13
content H2s in 30 K) projects ~29 K, i.e. the existing 15.8 K plus roughly 13
K for the six added or widened sections. That lands inside the plan's 30-35 K
target without padding, and the sources would support more than the chapter
should hold - the queue's stream, generation and tombstone machinery in
`agent.md` §Queues and the 34.8 K `queue-p2p-route.md` belong to ch. 07, not
here."

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Шесть сервисов рядом с базой и зачем нужен каждый
2. Фраза, ради отказа от которой написана эта глава
3. Что действительно переехало внутрь: две программы
4. API взят у etcd целиком, и часть его отвечает, ничего не делая
5. Хранилище ключей живёт только в памяти, а пять настроек читаются и
   отбрасываются
6. Репликация - широковещание, и она ограничена префиксом и зоной
7. Доставка - не менее одного раза, и вот откуда это берётся
8. Аренды, блокировки и последовательности - единственное, чему кластер отдаёт
   своего лидера
9. В среде исполнения главенство - строка в таблице, а не выборы
10. Пять контрактов рядом
11. Что кластер уже проводит через это и две возможности, которые он не
    собирает
12. Что на самом деле даёт сворачивание стека
13. Где довод не работает
14. Что дальше
