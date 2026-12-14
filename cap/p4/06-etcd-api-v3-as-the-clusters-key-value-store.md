---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "06"
order: 406
title: "etcd API v3 as the cluster's key-value store"
permalink: /cap/4/06-etcd-api-v3-as-the-clusters-key-value-store/
---

# 06. etcd API v3 as the cluster's key-value store

> Chapter 01 published the key-value store's contract: memory only, a
> broadcast rather than consensus, no revisions. This chapter is the surface
> that contract sits behind. The cluster does not offer a key-value API of its
> own design; it serves etcd's v3 API, from etcd's own protocol files, and a
> check fails the build on any byte that differs. The reader should finish able
> to point a stock etcd client at a node, say which calls do what etcd does,
> which answer and do nothing, which refuse, and which etcd habits break here
> without an error to say so.

## The surface answers on the node's own port, and only where it is switched on

Inside YT Cluster the etcd services are not a listener of their own. `ytserv`
embeds `etcds` and adds its services to the node's own gRPC server with
`add_all_services`, on the node's port, 7421 by default. There is no 2379 and
no HTTP/JSON gateway: a client has to speak gRPC, and `curl` cannot stand in
for one. A node mounts the services only where the node-level setting
`serve_etcd` is on, and it defaults to off, so a node exposes a writable key
space only where an operator asked for one. **Shipped**.

Standalone, the `etcds` binary binds `listen_client_urls`, `localhost:2379`
unless told otherwise, and peers talk to each other over that same port.

The first call worth making is Maintenance `status`. It is a reachability
probe open to any caller, it names the leader, and its version field says what
answered: on the nightly's cluster it reads `rust etcds/0.25.2 registry/2`.
`status` is also how one node probes another, every 20 seconds.

The node also answers on the loopback at the same port, which is where a local
consumer reads what is served to local callers only; Part 3 chapter 05 has
that listener and the secret mirror behind it.

## The interface is not ours to change: etcd's protos, byte for byte, weekly

"A standard interface" is a mechanical claim here, and the mechanism is a
script. `.github/proto-compare.sh` takes the newest `v3.x.y` release tag of
etcd-io/etcd, fetches that release's protocol files and nothing else, and
diffs each file under `proto/etcd/` against it byte for byte; any difference,
or a file missing from that release, fails the run. The workflow `proto.yml`
runs it on every push and pull request and weekly, because a release on
etcd's side pushes nothing to this repository.

The same script holds a hard lock: no `.proto` file anywhere but `proto/etcd/`
and the third-party imports, and no generated package in `src/etcdpb/` other
than etcd's own six (`authpb`, `mvccpb`, `etcdserverpb`, `v3electionpb`,
`v3lockpb` and the module file). `etcds` cannot grow a gRPC service of its own
without failing its own CI. The generated Rust is committed and regenerated
only on request (`ETCDS_GEN_PROTO=1`), so an ordinary build runs no `protoc`.

In the run on the 0.25.2 commit, 2026-12-02, the script compared against etcd
v3.7.4 and printed `same` for all six files: `auth.proto`, `rpc.proto`,
`kv.proto`, `version.proto`, `v3election.proto` and `v3lock.proto`.
**Tested**.

What the gate settles is the wire. A client generated from etcd's files finds
every service and every message it expects. What each call then does is the
rest of this chapter, and it is not always what etcd does.

## Proven from outside, with a client that knows nothing about this server

A crate's tests that start a node in-process and call it prove the
implementation. They cannot prove what a stranger's tooling sees. Two public
harnesses do that, and neither uses any code of `etcds` on the client side.

**On a YT cluster.** `topology/93_etcd.sh` in `yt-cluster-lite/tests` stages
`yxetcd` into a seven-node docker cluster. `yxetcd` is a small example program
in the `etcds` repository built against the third-party Rust `etcd-client`
crate; its header puts the reasoning plainly - if it needed anything from the
crate under test, the claim would still be unproven. The script asserts that
`status` answers on a node with `serve_etcd` on; that put, get, prefix range
and delete round-trip; that a missing key comes back as absent (exit 3), not as
a blank value or an error; that a key written on one node is read on another;
that a watch prints a put made while it waits, rather than on a poll; and that
a node frozen for one put receives the next ones. In nightly run
`20261204-080407`, suite `topology-3`, against `etcds` 0.25.2: 14 passed, 0
failed. **Tested**.

**Against `etcds` alone.** The crate's own end-to-end script, `e2e/run.sh`,
starts three `etcds` processes as one cluster and drives them with etcd's own
`etcdctl`, downloaded from etcd's release (3.5.17), and with the `etcd-client`
crate. It checks a put read on the other nodes, a delete gone everywhere, a
prefix get, `endpoint status` naming one leader on every node, a watch on one
node printing a put made on another, a leased key present everywhere and gone
everywhere once the lease is revoked, a compare-and-swap and a lock across
nodes, a node killed and restarted that loads what was written while it was
down, and a lock still granted with the leader stopped. In the crate's public
CI, run 47381468400 of 2026-12-04, built with every feature: 24 passed, 0
failed, after the full test suite passed in the same job. **Tested**.

So two clients, a Rust library and etcd's own Go command-line tool, are run
against this surface by a public check. `python-etcd3` is the client `rppd`
hands a Python function (chapter 03), and a Go client library is named in the
crate's documentation; neither is exercised against the surface by any run
read for this chapter. "Any etcd client works" is **tested** for two and
**asserted** beyond them.

## The supported surface, service by service

The reference table the rest of the chapter is read against, from the crate's
documentation and its tests of each call.

| service | what answers | what does not |
|---|---|---|
| KV | put; range over one key, a range or a prefix, with `limit`, `count_only` and `keys_only`; delete of one key or a range; txn, nested txns included; `range_stream` as the same range in one chunk | revisions and versions, filters, pagination, linearizable read; `compact` answers and does nothing |
| Watch | create on one key or a range, cancel, progress; a put is a PUT event, a delete by key, range or txn a DELETE event | start revision, filters, fragments |
| Lease | grant (minimum TTL 5 s), revoke, keep-alive, time-to-live with its keys, the list of leases | - |
| Lock | lock, unlock | - |
| Maintenance | `status`, `alarm`, `hash`, `hash_kv`, `snapshot`, `downgrade` VALIDATE and CANCEL | `defragment` and `move_leader` answer and do nothing; `downgrade` ENABLE is refused |
| Cluster | `member_add` (how a peer joins), `member_list`, `member_promote` | `member_remove`, `member_update`: `unimplemented` |
| Auth | with build feature `auth` and `auth_db_url` only | otherwise every call `unimplemented` |
| Election | - | registered; every call `unimplemented` |

Namespaces need nothing from the server. etcd's namespace is the client's
(`KvClientPrefix`, `LeaseClientPrefix` in the Go client): each key is prefixed
on the way in and stripped on the way out, and the server only has to keep
ranges, deletes and txns correct under a prefix. The crate's tests run two
namespaces side by side and see each keep to its own keys. Sequences and
approvals have no service at all; they are keys and queues, sections 11 and 12.

The crate's test `every_call_of_every_service_is_answered` drives every call
of every service through clients generated from etcd's files and checks each
answer against this table; it, the namespace tests, the Lease and Lock tests
and the Maintenance tests passed in CI run 47381468400. **Tested**.

One more property belongs beside the table, because it decides what a put's
answer means. A put is applied on the node that took it and broadcast to every
peer, and it counts once a majority of the nodes holds it, this node included,
counted over the peers the node still writes to: three nodes need one peer,
two need both, a lone node needs none. A put that misses the majority is
already applied on the node that took it, and answers `aborted` with
`ETCD-E040`; a peer that timed out is set aside as Spare and is not counted
afterwards. **Tested** by the crate's unit tests in the same run. That is an
acknowledgement rule, not consensus: it orders nothing, chapter 01's last
write wins still decides between two writers, and on a split each side ends up
counting only the peers it can reach.

## There are no revisions, so there is no replay

etcd is a multi-version store. Every change gets a cluster-wide revision, a key
carries the revision it was created and last modified at and a version
counting its changes, and most of etcd's higher-level behaviour - watch from a
point, compaction, optimistic transactions - is built on those numbers.

`etcds` keeps none of them. Keys live in a map, and every stored version and
revision is 0. What follows from that:

- **A watch starts from now.** There is no start revision to resume from, so a
  client that disconnects and watches again has missed whatever changed in
  between, and nothing tells it so. A reader who needs every change needs a
  queue (chapter 07) or a table.
- **`compact` answers and does nothing,** because there is no history to
  compact. `hash_kv` reports a hash of the store as it is, with revision 0.
- **A txn's comparisons on version and revision see 0.** The crate's test
  `txn_compares_every_target` asserts it: on a key that exists,
  `version = 0` is true and `version > 0` is false, and `create_revision < 1`
  is true. etcd's usual "create only if absent" idiom - a txn guarded by
  `create_revision == 0` - therefore succeeds whether or not the key exists,
  and silently overwrites. A comparison on the value works, a missing key
  comparing as empty, so "put if absent" here is a comparison of the value
  against empty, which cannot tell an absent key from an empty one.
  **Tested** behaviour; the idiom's failure is **derived** from it.
- **Revision-ordered client recipes do not work.** etcd's client-side mutex
  (`etcdctl lock`, the Go client's `concurrency` package) and its election
  recipe order waiters by revision. They are no clients of `etcds`; the Lock
  service is, and the crate's own end-to-end script says so where it tests
  locks.

Every watch frame still carries a response header - cluster, member, term,
revision 0 - because etcd's Go client reads that header without checking it is
there. The crate's test `every_watch_frame_carries_a_header` holds it.
**Tested**.

None of these is described anywhere as refused for good. Revisions, filters,
fragments, pagination and linearizable reads are **not built**; the sources
say what is absent and not that it never will be.

## Calls that answer and do nothing, and why that is the honest shape

Several etcd calls exist to manage a disk: defragment the backend, move
leadership, downgrade the storage format. `etcds` has no disk. It could refuse
those calls, and every operator's script and dashboard that issues them would
break on a server where they mean nothing. It answers them instead, and the
documentation and this chapter say what each answer is worth.

| call | what it does here |
|---|---|
| `compact` | answers, does nothing |
| `defragment` | answers, does nothing |
| `move_leader` | answers, does nothing |
| `downgrade` VALIDATE, CANCEL | answers this node's version |
| `downgrade` ENABLE | refused (`failed_precondition`): nothing on disk to downgrade |
| `hash` | a hash of the keys that replicate and that this caller may read |
| `hash_kv` | the same, with revision 0 |
| `snapshot` | the keys in memory, as this caller may read them |
| `alarm` GET, ACTIVATE, DEACTIVATE | real alarms, kept on the node that raised them; `status` lists them |

The hashes leave out keys a node keeps to itself, because those differ from
node to node by design, and keys this caller may not read. Two nodes with the
same replicated keys therefore hash alike, whatever each keeps locally. The
crate's tests cover the no-ops, the hashes following the store, a snapshot
carrying every key, and the alarm and downgrade answers. **Tested**.

An alarm raised on one node is that node's alone. etcd raises an alarm such as
`NOSPACE` cluster-wide; here a client that asks a different node does not see
it. That is a stated gap, not a bug in waiting, and section 14 carries it.

## Cluster, election and storage: the three it will not do, and who does them

The README's "Won't do" list has three entries, with one reason for all three:
this cluster relies on YT Cluster's Raft and on PostgreSQL for them.

- **Cluster.** Membership is the embedder's decision. `etcds` takes a peer in
  by `member_add`, lists peers (a Spare one shows as a learner) and promotes
  one on request; removing or updating a member answers `unimplemented`.
- **Election.** The service is registered, so a client finds it, and every
  call answers `unimplemented`. An application that wants a leader takes a
  lock through the Lock service.
- **Storage.** Keys live in a map in memory. `data_dir`, `wal_dir`,
  `snapshot_count`, `heartbeat_interval` and `election_timeout` are accepted
  and ignored, and every other etcd setting the binary does not use is
  accepted for compatibility. Accepted is not honoured: a configuration file
  copied from an etcd deployment starts cleanly and means nothing of what it
  says about durability.

Chapter 01 owns what memory only costs and is not repeated here: a starting
node loads the keys of the first peer that answers, and a cluster that stops
entirely starts with an empty key space. **Shipped**; the restart of one node
is **tested** by the end-to-end script above. The one exception is section
10's system records, which an embedder can keep.

## Two prefixes under which a key is not a key

The key space is ordinary everywhere but under `/q/` and `/queue/`. There, a
put on `/q/<name>/p/<key>` (or `/queue/<name>/producer/<key>`) is a message for
queue `<name>`, never stored as a key; `/q/<name>` and the consumer keys under
`/q/<name>/c/` are the queue's registry, written by the server; and a delivered
message's key exists to be deleted, which acknowledges it.

The server tells a registry key from traffic by its shape alone: three
segments, or five with `c` or `consumer`, is registry, and anything else under
`/q/` is traffic. A delete there is not reported to watchers as a DELETE event,
because the registry belongs to the server rather than to the client that
watches it. Inside the crate a registry write goes through its own path and
never through the in-process `kv_put`, which is the path that decides whether a
key is a message.

What a queue promises is chapter 07's subject. This chapter needs one sentence
of it: a client that writes under `/q/` is producing a message, whatever it
meant.

## A key's reach is configuration, not convention

etcd replicates every key to every member. `etcds` adds a policy layer etcd
does not have, set per node:

| setting | what it does |
|---|---|
| `local_prefix`, `local_prefix_except` | keys under the prefix are never broadcast; the exceptions are branches that do travel |
| `local_only_prefix`, `local_only_prefix_except` | keys under the prefix are answered only to a caller on the loopback; the exceptions are served to anyone |
| `readonly_prefix` | no API call may write under the prefix; only the embedder writes it, in-process |
| `zone`, `zone_prefix`, `peer_zones` | this node's zone, prefixes replicated only within a zone, and each peer's zone as `host:port=zone` |

Both "local" rules are properties of the key, not of the caller, and the
crate's source says why: a header claiming a call came from a peer is
something any client can set, so a rule phrased as "peers only" would be
enforced by the caller. An exception is a carve-out from a local subtree, so a
mistyped branch name stays local rather than leaking. A peer missing from
`peer_zones` counts as unzoned, which excludes it from every zoned prefix.

The crate's unit tests of the policy - the two rules independent, a new branch
failing safe, a remote range over a local-only subtree refused, a remote read,
write, delete or txn on a local-only key refused, a txn writing under a
read-only prefix refused, a zone-scoped key reaching only its zone - passed in
CI run 47381468400. **Tested** in `etcds`.

YT Cluster uses all three rules at once for one prefix: with the secret store
on, `/secret/` is local, local-only and read-only, which is Part 3 chapter 05's
mirror and has its own test there. The bridge of chapter 10 is held to the same
policy: a bridge whose prefix holds a key the node serves to no remote caller
is refused at start with exit code 14, because the bridge would carry it out of
the node. **Shipped**.

## One node decides leases and locks, and records it before it answers

Leases and locks cannot be last-write-wins; two nodes granting the same lock
would be two holders. So for those calls one node decides, while the KV stays a
broadcast.

**The leader** is the one an embedder names - inside YT Cluster, the cluster's
own leader, the Boss, named every 5 seconds - or else the lowest node id among
this node and the peers it writes to. A Lease or Lock call taken by another node
is sent on to the leader. A node that is not the leader answers
`unavailable` (`ETCD-E165`), as does one that holds no peer for its leader
(`E166`), and the client asks again. A connection to the leader that fails sets
that peer aside, and the next call goes to the next leader.

**Leases** are granted, kept alive and expired on the leader, on one clock. A
grant and a revoke are replicated to every peer before the call answers, so a
put with the lease works at once on any node; a put with a lease no node
granted is refused (`E167`); a revoked or expired lease's keys are deleted by
the ordinary delete. A new leader gives each lease a full TTL as it takes over,
as etcd's does.

**Locks** are queued per name on the leader, first come first served. The
holder's key is etcd's layout, `name/<lease hex>`, and a lock asked without a
lease gets one of `lock_ttl`, 60 seconds by default. `Unlock` or the lease
ending frees it.

**What the leader decides is a system record, written before the answer**: a
lease, a lock's holder, a sequence's next number. A record counts once a
majority of the nodes holds it, or the call fails (`E205`); nothing is handed
out unrecorded. A node taking over reads the newest version of each record from
a majority, under a ballot of its own, and every node that answers refuses
records of a lower ballot from then on - so a leader superseded while a write
was on its way cannot answer for it (`E213`). System records are outside the KV:
no client's range, watch or snapshot sees them.

Records are kept in memory unless the embedder keeps them. YT Cluster keeps
them in each node's own configuration rows, so a restart of every `ytserv`
with PostgreSQL up finds its sequences, leases and locks again, a held lock
still held. This is the one part of the etcd surface that survives a full stop
inside YT Cluster; the keys do not.

The crate's tests cover a follower's calls reaching the leader, a new leader
taking leases and lock holders over, two leaders named at once handing out
nothing, and kept records bringing a sequence back after a full stop; all
passed in CI run 47381468400. Inside the cluster, `topology/29l_cluster_lock.sh`
drives the SQL face of the same machinery - cluster-wide advisory locks and
sequences, a restart of every `ytserv`, PostgreSQL stopped under a held lock,
the leader stopped - and passed 24 of 24 in nightly run `20261204-050027`,
suite `topology-4`. **Tested**.

## Cluster sequences without a new service: a queue pair carries them

Numbers that never repeat across the cluster are the clearest test of the
proto lock. The natural shape is a `Sequence` service; the lock forbids it. So
a sequence is asked for with etcd's own calls.

A client puts a JSON request on the queue `etcds-seq`, as a put on
`/q/etcds-seq/p/<id>`, and watches its reply queue as a consumer. The request
and the answer, as the crate documents them (`count` 0 asks for the cache
size):

```text
put  /q/etcds-seq/p/<id>
     {"op":"next","name":"<seq>","count":<n>,
      "reply":"etcds-seq-<its name>","req":"<id>"}
watch the reply queue etcds-seq-<its name>
     {"req":"<id>","ok":true,"block":{"first":..,"count":..}}
```

A refusal is `"ok":false` with a code and a message. The leader's consumer of
the request queue starts on demand, so a node no one asks for numbers keeps no
such queue. No answer within 5 seconds is `unavailable` (`E211`): ask again.

The guarantee depends on the sequence's cache. With cache 1 every number comes
from the leader, in order across the cluster. With cache N a node takes a block
of N and hands it out locally: unique across the cluster, in order within a
node. A restart or a change of leader loses a block's unused numbers - a gap,
never a repeat. A client may only ask: a definition is an embedder's or a
peer's, a put of one on the definitions queue is refused, and the sequences'
own queues accept no consumer, no answer and no delete from a client.

The crate's tests take numbers through this queue pair with `etcd-client`,
check that two nodes never hand out one number twice, and check that a client
can neither define a sequence nor reach the sequences' queues as a peer; all
passed in CI run 47381468400. **Tested**. Inside YT Cluster the same machinery
backs `yt_nextval` and `yt_create_sequence` in SQL, which is what
`29l_cluster_lock.sh` drives. **Tested**.

## Authentication is signon's, and this cluster has not turned it on

etcd's Auth API is served when `etcds` is built with feature `auth` and given
`auth_db_url`: an etcd user is a `signon` account named by its address,
`Authenticate` is `signon`'s sign-in and its token a `signon` session, roles
and key-range permissions are `signon`'s, and the role `root` manages it. Every
KV, txn, watch, lease and lock call is then checked. Accounts are made in
`signon`, so `UserAdd`, `UserDelete` and `UserChangePassword` answer
`failed_precondition` (`E186`), and `auth_db_url` without a `peer_token` is
refused at start (`E173`). A token's account and permissions are cached for 5
seconds per node, so a revoked role or session works on for up to that long.
The crate's auth tests, run against a scratch `signon` database in CI run
47381468400, passed. **Tested** in `etcds` standalone.

`ytserv` builds `etcds` without `auth`, so inside YT Cluster the Auth service
answers `unimplemented` and any caller that reaches a node's port reaches every
key the prefix policy serves it. The crate's account of its use in YT names
what adoption needs: one `peer_token` for the cluster from its secret store,
`signon`'s tables in the cluster's database, and `ytserv`'s own membership
calls sent as a peer's. Inside YT Cluster, etcd auth is **design**. How a
range grant decides is Part 3 chapter 10, and the approval gate that needs
this feature is Part 3 chapter 16.

## Every error carries a code; only its text has a language

`etcds` speaks six languages - English, Russian, French, German, Chinese and
Japanese, the last four not reviewed - in its errors, its log lines, the text
of its gRPC statuses and its `--help`. The language is the process's, never a
call's: the first of `etcds::set_lang`, the `lang` value of the logger an
embedder hands it, `LANG`, then English. Inside YT Cluster the node sets it
once from the cluster's language setting, else the database's, else the
system locale, for every component's messages alike.

So a remote client receives the server's language, and two nodes of a mixed
estate can answer the same refusal in different words. Every error starts with
its code, `ETCD-Ennn`, the same in every language: a client matches on the
code and never on the text. The crate's i18n tests fail on a message missing
in any language, a placeholder that differs, or a code used twice, and passed
in CI run 47381468400. **Tested**.

The standalone binary refuses bad starts with exit codes:

| code | meaning |
|---|---|
| 11 | the configuration file does not parse |
| 12 | the node could not serve |
| 13 | the node could not start, for example too few of its listed peers answering |
| 14 | bridge settings that make no bridge, or a bridge that would carry out a key the node serves to no remote caller |
| 15 | a bridge that failed for good, which stops the node |
| 16 | a bridge not stopped in time after the signal |

A secret given on the command line - the peer token, a bridge password, a
password inside `bridge_to` or `auth_db_url` - is warned of at start
(`E227`), because the process list shows it to every local user; the same
values are read from the environment or the configuration file instead.
**Shipped**.

## Where the argument fails

**The compatibility is of the wire, not of the guarantees.** Nothing claims
`etcds` can replace an etcd deployment, and a client notices the difference: no
revisions, no storage, broadcast replication, a lone node accepting writes on
its side of a split. A program written against etcd's semantics - watch from a
revision, guard a txn on `create_revision`, take a lock with `concurrency` - is
a program that runs here and is wrong.

**Two clients are tested, not every client.** The protocol files are etcd's
byte for byte, and `etcd-client` and `etcdctl` 3.5.17 pass public checks. That
`etcdctl` is from an older etcd line than the v3.7.4 files is the only version
skew any run covers; no source states a position on clients generated from
older protocol files, and `python-etcd3` and a Go client library are not run
against the surface. The part's claim that any language with an
etcd client is already a client is **asserted** beyond those two.

**Nothing about this surface is measured.** No latency, no throughput, no
bound on how long a key takes to reach another node - `93_etcd.sh` waits 5
seconds before its cross-node read for exactly that reason - and no ceiling on
keys or memory. `max_request_bytes` (1.5 MiB) and `max_txn_ops` (128) are
stored, not enforced.

**A full stop empties the key space.** Section 10's records survive inside YT
Cluster; the keys do not, and no source describes the procedure that rebuilds
discovery and configuration keys afterwards.

**A peer set aside stays aside until the embedder promotes it.** A peer that
fails a write is held Spare and gets no writes; `etcds` leaves promoting it to
the embedder, and inside YT Cluster `ytserv` checks every 5 seconds and promotes
a peer whose node answers. Promoted, it is sent the queue registry whole; the
ordinary puts it missed meanwhile stay missed until they are written again.
`93_etcd.sh` freezes a node for one put and sees it receive the next.

**Standalone, the leader is not fenced.** Without an embedder's leader nothing
fences two leaders across a split, each side granting leases and locks; inside
YT Cluster the Boss is the leader and the takeover ballot fences a superseded
one. Peers prove themselves to each other with `peer_token`, and the crate's
documentation is explicit that it is to be set on any network a client shares
with the nodes.

**Alarms are each node's own,** not raised cluster-wide.

## What follows

This chapter left `/q/` closed on purpose. Chapter 07 opens it: queue,
producer, consumer, ordered delivery and the acknowledgement, from the crate's
queue documentation. Chapter 08 is the path from a key to a Python function
with no SQL on the way, chapter 09 separates a notification from a stored
message - an etcd watch being the first kind - and chapter 10 is the bridge
from a queue or a key prefix to five wires. Chapter 11 is the ClickHouse
queue. Auth, the key-range grants and the approval gate stay where Part 3 put
them.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `etcds` repository, version 0.25.2,
commit `9cffb8e`; crates.io lists 0.25.2):

- `etcd/README.md` - Features, Supported APIs, Won't do, End-to-end tests.
- `etcd/agent.md` - What it is, Supported API, Keys, Running it standalone,
  Leader leases and locks, System records and sequences, Auth, Embedding it,
  Language, Queues (the Spare promotion), In YT Cluster (one port, the secret
  mirror, a peer brought back), Leader leases locks and sequences - adopted,
  Auth - not adopted yet, Known gaps, Changing the crate.
- `etcd/problems.md` - none open; the Spare promotion as the embedder's.
- `etcd/release-notes/0.24.0.md`, `0.25.0.md`, `0.25.1.md`, `0.25.2.md`.
- `etcd/.github/proto-compare.sh`, `etcd/.github/workflows/proto.yml`; run
  46927785499 of 2026-12-02 (`gh run view 46927785499 -R vkrinitsyn/etcd
  --log`), compared with etcd v3.7.4, six files the same.
- `etcd/e2e/run.sh`, `etcd/.github/workflows/e2e.yml`,
  `etcd/tests/e2e_cluster.rs`; run 47381468400 of 2026-12-04, 24 passed, 0
  failed, with `cargo test --all-features` in the same job.
- `etcd/tests/services.rs`, `namespace.rs`, `client.rs`, `lease_lock.rs`,
  `sys.rs`, `auth.rs`; `etcd/src/prefix.rs`, `peer.rs` (the write majority),
  `kv.rs` (txn compares), `srv/parking.rs` (Election and Cluster),
  `srv/maintenance.rs`, `main.rs` (exit codes); `etcd/examples/yxetcd.rs`.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/93_etcd.sh` - header and checks 1-6; nightly run
  `20261204-080407`, suite `topology-3`, 14 passed, 0 failed.
- `topology/29l_cluster_lock.sh` - header, L1-L4 and S1-S5; nightly run
  `20261204-050027`, suite `topology-4`, 24 passed, 0 failed.
- `nightly/results.yaml` - both runs built `etcds` at `9cffb8e`.

Internal, read for mechanism and not reproduced: `ytserv`'s mounting of the
etcd services, the `serve_etcd` default, its build features for `etcds` and
its language setting; the YT Cluster configuration reference's node-level
rows.

Earlier chapters this one refers to: chapter 01 (the four contracts, memory
only, the broadcast), chapter 03 (`ETCD`, `/secret/`), Part 3 chapters 05
(the secret mirror), 10 (key-range grants) and 16 (approvals).

External: none.

<!-- nav -->
*[&larr; 4.05 Cadence, circuit breaker, traffic shaper](05-cadence-circuit-breaker-traffic-shaper.md) &middot; [up: Part 4](00-part.md) &middot; [4.07 Queues with order and delivery guarantee &rarr;](07-queues-with-order-and-delivery-guarantee.md)*
<!-- /nav -->
