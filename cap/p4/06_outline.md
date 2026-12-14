---
published: false
---

# 4.06 etcd API v3 as the cluster's key-value store - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 28 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The surface answers on the node's own port, and only where it is switched
   on**
   Settles where the API actually is: the etcd services join ytserv's own gRPC
   server (`add_all_services`) on the node's port, 7421 by default - no 2379,
   no HTTP/JSON gateway, so a client must speak gRPC and `curl` cannot stand
   in for one; `serve_etcd` is a node-level configuration row, off by default,
   and Maintenance `status` is the reachability probe open to any caller.
   Sources: `etcd/agent.md` §In YT Cluster ("One port"), §Supported API
   (Maintenance), `etcd/agent.md` §Embedding it (`serve`, `add_all_services`);
   `yt-cluster-lite/tests/topology/93_etcd.sh` (header "it has to be a gRPC
   client", check 1, §6 on the default); `yt-cluster/combined-config.md` (the
   node-level `serve_etcd` row); `yt-cluster/tpl2.md` §7 for the logged defect
   where `serve_etcd=false` still ran the etcd peer retry.

2. **The interface is not ours to change: etcd's protos, byte for byte,
   weekly**
   Settles the mechanical meaning of "standard interface":
   `.github/proto-compare.sh`, run by `.github/workflows/proto.yml` on every
   push and weekly, pulls etcd-io/etcd's newest release and diffs
   `proto/etcd/` against it file by file, failing the run on any difference -
   plus a hard lock that fails on any proto file outside `proto/etcd/`
   (third-party imports aside) and any generated package in `src/etcdpb/` but
   etcd's. The API is etcd v3.7.3's. Sources: `etcd/.github/proto-compare.sh`,
   `etcd/.github/workflows/proto.yml`, `etcd/release-notes/0.24.0.md`,
   `etcd/agent.md` §Changing the crate (`ETCDS_GEN_PROTO=1`, committed
   generated code), §Supported API (the Sequences row's statement that etcds
   serves etcd's v3 API only).

3. **Proven from outside, with a client that knows nothing about this server**
   Settles the status of the compatibility claim as **tested**, and names the
   test's own reasoning: the crate's in-process tests cover the implementation
   and cannot cover what a stranger's tooling sees, so
   `etcd/examples/yxetcd.rs` is built against the third-party `etcd-client`
   crate and uses nothing of `etcds`; the e2e script stages that binary into
   the containers and asserts status, put/get/range/delete, absence as exit 3
   rather than a blank, a key written on one node read from another, a watch
   event arriving as it happens rather than on a poll, and a node late for one
   put getting the next. Sources: `yt-cluster-lite/tests/topology/93_etcd.sh`
   (whole file), `etcd/examples/yxetcd.rs`, `etcd/tests/` (`services.rs`,
   `namespace.rs`, `lease_lock.rs`, `sys.rs`, `client.rs`, `testing.rs`),
   `etcd/agent.md` §Changing the crate (Tests).

4. **The supported surface, service by service**
   The reference table the rest of the chapter is read against: KV (put, range
   over one key or a prefix with limit and count only, delete, txn,
   `range_stream` as the range in one chunk), Watch (create, cancel,
   progress), Lease, Lock, Maintenance, Cluster (`member_add`, the rest
   minimal), Auth (feature-gated), Election (registered, `unimplemented`),
   Namespace as the client's own prefixing (`KvClientPrefix`,
   `LeaseClientPrefix`) that the server only has to keep ranges, deletes and
   txns consistent under, and Sequences with no service of their own. Sources:
   `etcd/README.md` §Supported APIs, `etcd/agent.md` §Supported API, asserted
   call by call in `etcd/tests/services.rs` and `etcd/tests/namespace.rs`.

5. **There are no revisions, so there is no replay**
   Settles the single biggest semantic gap between this surface and etcd's,
   and what it forbids: a watch starts from now, with no start revision, no
   filters, no fragments and no ranges; KV has no version, no pagination and
   no linearizable read; `compact` answers and does nothing - so there is no
   resume-from-revision, no mvcc compare on a key's version and no history to
   replay. Every watch frame still carries the response header with revision
   0, because etcd's Go client reads it unchecked and etcdctl crashed on a
   frame with none. Sources: `etcd/agent.md` §Supported API (KV and Watch
   rows, the `[watch-header]` and `[watch-gone]` notes), §What it is ("There
   are no revisions").

6. **Calls that answer and do nothing, and why that is the honest shape**
   Settles the book's rule that status is stated rather than implied, on a
   surface where several calls exist to keep clients working: `defragment` and
   `move_leader` answer and do nothing, `compact` likewise; `downgrade`
   answers this node's version for VALIDATE and CANCEL and refuses ENABLE,
   there being nothing on disk to downgrade; `snapshot`, `hash` and `hash_kv`
   are of a memory store and `hash_kv` has no revision to report; alarms are
   real but kept on the node that raised them. Sources: `etcd/agent.md`
   §Supported API (Maintenance row), §Known gaps (alarms are each node's own),
   `etcd/release-notes/0.25.0.md` (alarms as a 0.25 addition),
   `etcd/tests/services.rs` (`what_the_official_api_added`, and its
   `unimplemented` helper).

7. **Cluster, election and storage: the three it will not do, and who does
   them**
   Settles the explicit refusals and their reason: the README's "Won't do"
   list is Cluster, Election and Storage, because this cluster relies on YT
   Cluster's RAFT and PostgreSQL for all three; `Election` is registered in
   the server and answers `unimplemented`; keys live in a map in memory and
   `data_dir`, `wal_dir`, `snapshot_count`, `heartbeat_interval` and
   `election_timeout` are accepted and ignored, which is a different thing
   from being honoured. A starting node loads the keys of the first peer that
   answers; a cluster that stops entirely starts empty. Sources:
   `etcd/README.md` §Won't do, `etcd/agent.md` §What it is, §Supported API
   (Election row), §Running it standalone ("Every other field is etcd's,
   accepted for compatibility and unused").

8. **Two prefixes under which a key is not a key**
   Settles the one carve-out in an otherwise ordinary key space, so a reader
   does not meet it as a surprise in chapter 07: `/q/` and `/queue/` are queue
   traffic rather than stored keys, `route::is_control` tells a registry key
   from traffic by its shape alone (three segments, or five with
   `c`/`consumer`), a delete there is not reported as a DELETE event because
   the registry is the server's, and inside the crate a registry write goes
   through `put_control`/`put_kv` and never `kv_put`. Sources: `etcd/agent.md`
   §Keys (the key table), §Supported API (Watch row's exception), §Changing
   the crate ("Registry writes go through `put_control` / `put_kv`"); the
   queue's own contract is chapter 07 from `etcd/queue.md`.

9. **A key's reach is configuration, not convention**
   Settles a policy layer etcd itself does not have: `local_prefix` and
   `local_prefix_except` keep prefixes on their node, `local_only_prefix` and
   its exceptions serve prefixes to a loopback caller only, `readonly_prefix`
   leaves a prefix writable in-process and refused through the API, and
   `zone`, `zone_prefix` and `peer_zones` scope replication to a zone. The
   worked case is the cluster's secret mirror, where `/secret/` is
   `local_prefix`, `local_only_prefix` and `readonly_prefix` at once; a bridge
   naming a prefix the node serves to no remote caller is refused at start,
   exit code 14, because the bridge would carry it out of the node. Sources:
   `etcd/agent.md` §Running it standalone (settings table), §In YT Cluster
   ("The secret mirror"), §Embedding it (`readonly_prefix` is writable
   in-process), `etcd/release-notes/0.21.1.md` ("A policy for key prefixes").

10. **One node decides leases and locks, and records it before it answers**
    Settles the part of the surface that is not last-write-wins, against
    chapter 01's four contracts: the leader is the embedder's (`set_leader`,
    YT's Boss) or else the lowest node id among this node and the peers it
    writes to; a call on another node is forwarded with `x-etcds-fwd` and a
    non-leader answers `unavailable` (ETCD-E165/E166) for the client to ask
    again; grants and revokes replicate to every peer before answering, a lock
    is queued per name with etcd's own `name/<lease hex>` layout and
    `lock_ttl` 60 s; and every such decision is a system record written before
    the answer, counted once a majority holds it (E205) with a takeover
    running under a ballot that fences a superseded leader (E213). An
    embedder's `CoordStore` or `set_sys_keep` is what makes any of it survive
    a full stop. Sources: `etcd/agent.md` §Leader, leases and locks, §System
    records and sequences, §Embedding it, `etcd/release-notes/0.25.0.md`,
    `yt-cluster/arch1_22.md` §1 with its `[done]` markers (records kept in
    each node's `yt_config`, module `Q`; leases and lock holders end with
    PostgreSQL), `etcd/tests/lease_lock.rs`, `etcd/tests/sys.rs`.

11. **Cluster sequences without a new service: a queue pair carries them**
    The chapter's thesis reduced to one mechanism, and the strongest evidence
    for it: cluster-wide numbers that never repeat are asked for by an
    ordinary put on `/q/etcds-seq/p/<id>` carrying a documented JSON request
    and answered on the asker's own reply queue - not by a proto service of
    etcds' own, which the proto lock forbids. Cache 1 gives one number at a
    time in cluster order, cache N uniqueness with order within a node; a
    restart or leader switch loses a block's unused numbers, so gaps but never
    a repeat; no answer within 5 s is `unavailable` (E211); a definition is an
    embedder's or a peer's only, and the request queues accept nothing else.
    Sources: `etcd/agent.md` §System records and sequences ("Sequences, by a
    queue pair", "Any etcd client", "The sequences' own queues are no
    client's"), `etcd/README.md` §Supported APIs (Sequences),
    `etcd/release-notes/0.25.0.md`, `yt-cluster/arch1_22.md` ("Sequences for
    etcd clients: the queue request/reply pair, not a gRPC service of etcds'
    own", and the SQL face `yt_nextval`/`yt_create_sequence`).

12. **Authentication is signon's, and this cluster has not turned it on**
    Settles both the mapping and its status. Shipped in etcds 0.25 behind
    feature `auth` with `auth_db_url`: an etcd user is a signon account named
    by its address, `Authenticate` is signon's sign-in and its token a signon
    session, roles and key-range permissions are signon's, `root` manages it,
    and every KV, txn, watch, lease and lock call is checked with a 5 s
    per-node cache of the token's account; `UserAdd`, `UserDelete` and
    `UserChangePassword` answer `failed_precondition` (E186) because accounts
    are made in signon, and `auth_db_url` without `peer_token` is refused at
    start (E173). **Not adopted** by ytserv or rppd - the adoption note names
    what it needs first. Sources: `etcd/agent.md` §Auth, §Auth - not adopted
    yet, §Known gaps (the 5 s window), `etcd/release-notes/0.25.0.md`; the
    LABAC story itself is Part 3.

13. **Every error carries a code; only its text has a language**
    Settles the client-side contract for failures, which a reader writing
    against this surface needs before the first `unavailable`: messages, log
    lines, gRPC status texts and `--help` exist in six languages (fr, de, zh
    and ja unreviewed), chosen process-wide by `etcds::set_lang`, the logger's
    `lang` value or `LANG` - never per call - so a remote client receives the
    server's language and must match on the `ETCD-Ennn` code rather than the
    text. Refusals at start have their own exit codes: 11 for a config file
    that does not parse, 14 for settings that make no bridge, 15 and 16 for a
    bridge that fails or will not stop; a secret given on the command line is
    warned of (E227) because it is in every local user's process list.
    Sources: `etcd/agent.md` §Language, §Running it standalone (`peer_token`,
    exit codes), `etcd/README.md` §Features, `etcd/release-notes/0.21.1.md`.

14. **Where the argument fails**
    Concedes, from the sources' own gap lists: "any etcd client works" is
    tested for exactly one client, and the sources record etcdctl crashing on
    a headerless watch frame, so the pillar-12 claim is partly asserted;
    nothing about this surface is measured - no latency, no throughput, no key
    or memory ceiling, and `max_request_bytes` and `max_txn_ops` are stored,
    not enforced; a full cluster stop starts empty; without `peer_token` a
    client that sets the peer header can pass for a peer, and without an
    embedder's leader nothing fences two leaders across a split; a peer
    demoted to Spare stays Spare until `member_promote` and what it missed
    stays missed; alarms are each node's own. Sources: `etcd/agent.md` §Known
    gaps, §What it is, §Running it standalone, `etcd/problems.md` ("None
    open", and the Spare promotion as not etcd's to fix),
    `yt-cluster-lite/tests/topology/93_etcd.sh` §5.

15. **What follows**
    Hands off the carve-outs this chapter deliberately left closed: chapter 07
    takes `/q/` as its own subject (`etcd/queue.md`,
    `etcd/queue-p2p-route.md`), 08 measures the key-to-Python path, 09
    separates a notification from a stored message, 10 the bridge to five
    wires (`etcd/bridge.md`), 11 the ClickHouse queue (`etcd/clickhouse.md`);
    auth, approvals and labac return in Part 3 (`etcd/approval.md`,
    `etcd/agent.md` §Approvals). Sources: the files named, and `cap/PLAN.md`
    §4 Part 4.

## What no source provides

- No measurement of any kind for this surface. No put/get/watch latency, no
  throughput, no fan-out limit, and no stated bound on how long a key takes to
  reach another node - 93_etcd.sh sleeps 5 s before the cross-node read and
  polls every 3 s precisely because no source states one. The `tracer` feature
  exposes KV counters and timings (release-notes/0.21.1.md) but no recorded
  run exists anywhere in the sources.
- No capacity or back-pressure story. `max_request_bytes` (1.5 MiB) and
  `max_txn_ops` (128) are documented as "stored, not enforced", and no source
  says how many keys or how much memory a node's store can hold, what happens
  when it fills, or what a client sees then.
- No compatibility evidence beyond one client. python-etcd3, a Go client and
  etcdctl are named as working; only the Rust `etcd-client` crate is actually
  run (yxetcd). etcd's own integration or robustness suites are not run
  anywhere in the sources, and there is no version-skew statement for a client
  generated against older etcd protos than v3.7.3.
- The prefix policy (`local_prefix`, `local_only_prefix`, `readonly_prefix`,
  zones) is documented only in agent.md's settings table and one release-note
  line. No end-to-end test of it is named, and no source gives a worked policy
  for a real key layout - the `/secret/` case is stated, not demonstrated.
- No single place lists which etcd request fields are silently ignored per
  call. The prose gives them in parentheses ("wo: filter, range, version,
  pagination, linearizable read"); the chapter has to assemble the
  field-by-field table itself from agent.md §Supported API plus
  tests/services.rs.
- `serve_etcd`'s default (false) is asserted only in a test's comment in
  93_etcd.sh; combined-config.md lists the row without a default, so the fact
  is carried by a comment rather than by product documentation.
- Nothing describes what an operator does after a full-cluster restart leaves
  the store empty - who rewrites the discovery and configuration keys, and in
  what order. Chapter 01 names the problem; no source names a procedure.

## In the contract, in no source read

- The plan row names `etcd/README.md` as this chapter's source, and the README
  (7.1 K) supports only its Supported APIs list, the Won't-do list and the
  features summary. Everything else this chapter settles - the prefix policy,
  the system records, majority and ballot, the language and error-code rule,
  the known gaps, the one-port shape - is `etcd/agent.md`'s. The row should be
  corrected to: `etcd/agent.md` §§Supported API, Keys, Running it standalone,
  Leader/leases/locks, System records and sequences, Auth, Language, Known
  gaps; `etcd/README.md`; `etcd/release-notes/*`;
  `etcd/.github/proto-compare.sh`; `yt-cluster-lite/tests/topology/93_etcd.sh`;
  `yt-cluster/arch1_22.md`.
- Pillar 12's "any language with an etcd client is already a client" is
  asserted, not demonstrated. One Rust client is tested from outside; the
  chapter can say the protos are etcd's byte for byte and that one stranger's
  client works, which is weaker than the pillar.
- "A standard interface instead of a bespoke one" cannot be written as drop-in
  etcd compatibility. No source claims or tests that etcds can replace an etcd
  deployment, and the semantics differ in ways a client notices (no revisions,
  no storage, broadcast replication) - the compatibility is of the wire and
  the client libraries, not of the guarantees.
- The thesis's "what will not be" is only partly supported. The sources refuse
  exactly three things by name - Cluster, Election, Storage - with a reason.
  The missing KV and Watch features (revisions, filters, fragments,
  linearizable read, pagination) are documented as absent, and no source says
  they will never be added, so the chapter must report them as not built
  rather than as refused.
- No source supports any cost or benefit figure for the standard-interface
  choice: no comparison against a bespoke API, no integration time saved, no
  count of client libraries thereby inherited. The argument in this chapter is
  mechanical (the proto gate, one outside client) and must stay mechanical.

## On the sources

Read in full or in the relevant part, all under : `etcd/README.md` (7,110 b -
Features, Supported APIs with the per-service \"wo:\" omissions, Won't do, the
end-to-end-tests note), `etcd/agent.md` (49,401 b - What it is, Supported API,
Keys, Running it standalone with the full settings table, Leader/leases/locks,
System records and sequences, Auth, Approvals, Embedding it, Language, Queues,
ClickHouse queues, In YT Cluster, the adopted/not-adopted notes, Known gaps,
Changing the crate), `etcd/problems.md`, `etcd/version.md`,
`etcd/release-notes/0.21.1.md`, `0.22.1.md`, `0.23.0.md`, `0.24.0.md`,
`0.25.0.md`, `0.25.1.md`, `etcd/.github/proto-compare.sh` and
`.github/workflows/proto.yml`, the test inventory `etcd/tests/` with the
headers of `services.rs` and `namespace.rs`, `etcd/tests/README.md`, and
`yt-cluster-lite/tests/topology/93_etcd.sh` (9,843 b, read whole). Also
`yt-cluster/arch1_22.md` §1 (cluster lock and sequence, `[done]` markers),
`yt-cluster/combined-config.md` (the node-level `serve_etcd` row),
`yt-cluster/tpl2.md` §7 (the `serve_etcd=false` peer-retry defect),
`vkrinitsyn.github.io/yt/pillars.md` (11, 12, 14, 30). House style absorbed
from `cap/p4/01-the-glue-moved-into-the-database.md` (written) and
`cap/p1/16-consistency-as-configuration.md` (29,938 b, 13 H2 sections);
Russian section titles follow `cap/ru/p1/16-consistency-as-configuration.md`
("Где довод не работает", "Что дальше"). The abridged site copies were NOT
used: `vkrinitsyn.github.io/etcd/README.md` is 610 b. Deliberately left to
their own chapters: `etcd/queue.md`, `etcd/queue-p2p-route.md`,
`etcd/bridge.md`, `etcd/clickhouse.md`, `etcd/approval.md` - this chapter
touches `/q/` only to say those keys are not keys, and touches the sequence
queues because the sequences are the thesis's best case. Status words this
chapter will carry: the proto gate and the KV/Watch/Lease/Lock/Maintenance
surface are **shipped** and **tested** (crate tests plus 93_etcd.sh); leases,
locks, sequences, auth, approvals and alarms shipped in etcds 0.25.0
(2026-11-22); leases/locks/sequences are **adopted** by ytserv per
arch1_22.md; `auth` and `approvals` are **not adopted**; `Election`, `Cluster`
beyond `member_add`, and storage are **won't do**; every latency or capacity
statement would be **not measured** and is therefore absent from the skeleton.
One caution for the writer: agent.md's own header says its statements were
checked against the source for version 0.21.4 while the crate is now 0.25.1
and the release notes carry the 0.25 additions, so where the two disagree the
release notes and tests are the later evidence.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Интерфейс отвечает на собственном порту узла - и только там, где он включён
2. Интерфейс не наш, чтобы его менять: proto-файлы etcd, байт в байт, каждую
   неделю
3. Проверено снаружи - клиентом, который ничего не знает об этом сервере
4. Поддерживаемый интерфейс, служба за службой
5. Ревизий нет - значит, нет и перепроигрывания
6. Вызовы, которые отвечают и ничего не делают, и почему так честнее
7. Кластер, выборы и хранение: три вещи, которых не будет, и кто их делает
8. Два префикса, под которыми ключ - не ключ
9. Доступность ключа - это конфигурация, а не договорённость
10. Аренды и блокировки решает один узел - и записывает решение прежде, чем
    ответить
11. Кластерные последовательности без новой службы: их переносит пара очередей
12. Аутентификация - это signon, и в этом кластере она пока не включена
13. У каждой ошибки есть код; язык есть только у текста
14. Где довод не работает
15. Что дальше
