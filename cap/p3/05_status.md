---
published: false
---

# 3.05 SecretKV on the etcd KV - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The truth is config-table rows (module X), written only by the leader as cluster transactions, replicated by the cluster's commit; etcd holds a per-node mirror each node writes from its own rows; nothing in etcd is authoritative | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The rules ("One authority"), §Where the data lives; `release-notes/1.19.0.md` ("secrets kept as encrypted X rows") |
| etcds: any node writes, a put applied locally then sent to every peer, last write received wins, memory only, a stopped cluster starts empty, a starting node loads the first answering peer's keys | **shipped** - `etcd/agent.md` §What it is (public) |
| A key put on one node reads on another; a node late for one put gets the next (an ordinary etcd client, the store off) | **tested** - `yt-cluster-lite/tests/topology/93_etcd.sh` assertions 3 and 5, in `topology/run_a.sh` `PART_3`; `logs/20261204-080407/topology-3.log`, 14 passed, 0 failed |
| The config table: single writer, quorum commit, durability across a full restart, repair of a diverged copy, never sent across a link | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Where the data lives (why the config table); `release-notes/1.19.0.md` (automatic recovery against the majority); never relayed per §Today in the tree, `state/relay.rs` row (not named in prose) |
| A broadcast store cannot make two requests publish one version; the store adds no protocol of its own | **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Where I had to choose, second row (decision letter withheld) |
| A memory-only store loses everything in a restart of the whole cluster | **derived** - from `etcd/agent.md` §What it is ("a cluster that stops entirely starts empty") |
| Chapter 03 gave the reason in one sentence | **derived** - `cap/p3/03-master-key-against-node-key.md` §How a node gets it |
| The store is the catalog's; a users database may not hold a store row: refused on the origin, written-not-applied on arrival, counted ignored at load; approval rows are the catalog's too | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Scope (scope-refusal function not named) |
| Rows told apart by name; every store row but a secret starts with `@`; a secret's name may not; names `[A-Za-z0-9_.:/-]{1,200}` | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Where the data lives, table, first row |
| Row kinds: a secret's envelope; the current version committed with its wraps; a canary per version; a kept public key per approved node from the approved request; a wrap per version per holder; recovery wrap and recovery public key; the genesis record (leader, term, time) for the split-brain check | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Where the data lives, table; §Rotation step 3 (version and wraps in one transaction) |
| With `peer_tls`, the CA certificate and sealed key per version, a certificate per node and revoked keys are store rows | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Built, P5 (key listed as revoked) and P7 (CA rows, certificate rows) |
| Every row but the genesis record is mirrored, secrets under one branch, store rows under another; approval records are in another module and not mirrored | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Where the data lives (mirrored-key column: `-` for the genesis row and the K row) |
| Genesis writes version, canary, genesis record, the leader's wrap and approval record; every node holds the same rows | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K3; not in the nightly per `topology/README.md` |
| The leader mirrors one key per row but the genesis record | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K9 ("every row but @genesis") |
| Envelope: format byte, key version as four bytes, 12-byte random nonce, ciphertext, tag; base64 in the row; AES-256-GCM under the named version | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Crypto suite, envelope row; §Where the data lives (value base64) |
| The version is in clear so a node picks the key and a rotation finds what to re-seal | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Key versions; as chapter 02 |
| AAD: domain label, cluster uuid, name, version, term and sequence | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Crypto suite, envelope row |
| The opener rebuilds the AAD from the envelope's place, so a moved envelope fails its tag | **derived** - AEAD construction; the AAD is not in the envelope format |
| Four substitutions refused: another name, cluster, version, position | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Crypto suite, envelope row; §Tests, Unit (envelope: wrong name, cluster, version or position fails); unit tests in the closed tree |
| An old value restored over a newer one does not open | **derived** - from the position in the AAD (§Crypto suite: "another position fails to open") |
| A truncated envelope and an unknown format version are rejected structurally, before decryption | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Tests, Unit; closed tree |
| Format 2 holds a rotation's payload sealed whole under its own domain label; finishing writes format 1 back; the master key's re-seal keeps a payload a payload | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value ("The state is one encrypted payload") |
| A master key rotation re-seals with a new nonce and new position | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Rotation step 4 |
| Readability on a node is a wrap its own key opens; a wrap only for an approved key, bytes from the leader's record | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The rules; as chapter 03 (`03_status.md`) |
| Every node's mirror holds the same ciphertext a backup holds | **derived** - §Encryption at rest rows for the config table and the etcds vault, against chapter 01's backup row |
| A member without a wrap says it does not hold the version and why | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K3 |
| A read on a follower without the key is refused while the leader reads | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K5 |
| The mirror is an interface to ciphertext; the proxy is its one consumer that opens envelopes | **derived** - from `yt-cluster/ytserv/skv-secrets.md` §Who may read (every listed consumer opens in ytserv) and `ytproxy/README.md` `[skv]`; no source names another mirror reader |
| `/secret/` is local, local-only and read-only at once; ytserv alone writes it through embedder calls | **shipped** - `etcd/agent.md` §In YT Cluster, "The secret mirror"; `yt-cluster/ytserv/skv-secrets.md` §The policy ytserv gives etcds and §Built, P0 (readonly prefix) |
| Remote callers cannot range, watch, snapshot or hash it; clients cannot write it | **shipped** - `release-notes/1.19.0.md` §Bundled (etcds 0.21) |
| Nothing under `/secret/` crosses the KV plane; the mirror adds nothing to peer traffic | **derived** - from the local rule; `yt-cluster/ytserv/skv-secrets.md` §The policy ytserv gives etcds ("nothing under /secret/ ever needs to cross the KV plane") |
| etcds keeps keys in memory, so the mirror is empty after a restart and rewritten from the rows | **shipped** - `etcd/agent.md` §What it is; `yt-cluster/ytserv/skv-secrets.md` §Failure and recovery, "all nodes restarted" |
| A damaged or empty mirror: consumers see nothing, values untouched, refreshed on the next config pass | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Failure and recovery, last row |
| A key not written is logged and written again at the next tick | **shipped** - `yt-cluster/release-notes/1.21.10.md` §Fixed (stated as current behaviour; the defect history not reproduced) |
| A full restart needs nothing from the network | **shipped** - as chapter 02 (`02_status.md`) |
| A node serving etcd listens on the loopback too, at the same port | **shipped** - `yt-cluster/release-notes/1.21.10.md` §Changed |
| A remote get refused; a remote range returns no `/secret/` key | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K9 |
| In the fixture "local" is in-process and the mirror is counted from ytserv's side | **asserted** - `yt-cluster-lite/tests/topology/34_skv_store.sh` header, K9 note |
| Watch, snapshot, hash and client-write refusals have no public script aimed at them | **shipped** - `release-notes/1.19.0.md`; unit regressions per `yt-cluster/ytserv/skv-secrets.md` §Tests, Unit (etcds), closed tree |
| At-rest table: config table, cluster WAL, mirror hold envelopes, wraps, public keys, canaries, names; names plain | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Encryption at rest |
| A backup or physical copy holds the rows, plaintext names only | **shipped** - as chapter 01 (`01_status.md`); `yt-cluster/ytserv/skv-secrets.md` §Where the data lives |
| `node.key` sealed under the app key when there is one | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Encryption at rest; as chapter 02 |
| Plaintext in ytserv memory: master key versions, a value in use | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Encryption at rest, last row |
| The operator's get writes one value to a 0600 file, or prints when asked | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Who may read and §Operator surface, ytctl table |
| A name should say nothing a reader of the table should not learn | **derived** - from the rule's third branch (`yt-cluster/secrets.md` §The rule) |
| Zeroed buffer; non-dumpable with an app key | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Crypto suite, memory row, §Built P0/P1; `release-notes/1.19.0.md` §Changed |
| No plaintext in any config row on any node; the follower's row is ciphertext | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K6 |
| The function path leaves the value in no table: not the sink, not the function log, not the config table | **tested** - `yt-cluster-lite/tests/topology/36_skv_rppd.sh` R4; not in the nightly per `topology/README.md` |
| The broker password in no config row and no node's log, plain or URL-encoded | **tested** - `yt-cluster-lite/tests/topology/36b_skv_bridge.sh` B5; run by hand on ytserv-all (script header); no run cited; not listed in `topology/README.md` |
| A byte-level search of the cluster WAL and an etcd snapshot | **design** - `yt-cluster/ytserv/skv-secrets.md` §Tests, fixture B `01_genesis.sh` (a proposed script); as chapter 01 |
| A loopback connection carries no caller identity | **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Who may read ("loopback is not identity", quoting etcd `prefix.rs`) |
| etcds can check users and roles against signon's accounts; the cluster does not turn it on | **shipped** (etcds feature) / **not built** (adoption) - `etcd/agent.md` §Auth and §Auth - not adopted yet |
| No generic plaintext read through etcd; authorization by path | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Who may read; §Built, "Not built yet" (decrypt-on-read view, etcd Auth API) |
| The paths: ytserv in process; a function via `SECRET.get`; the operator via the socket, MACed, 0600 or print; the proxy from the mirror; SQL returns nothing | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Who may read table; `ytproxy/README.md` `[skv]` |
| In-process consumers include the bridge password, the ClickHouse password, the object store keys | **shipped** - `yt-cluster/secrets.md` §YT Cluster table (store-secret rows); `yt-cluster/release-notes/1.21.7.md` (ClickHouse password secret); `release-notes/1.20.11.md` (S3 access keys) |
| The socket answers ytserv's OS user and root | **shipped** - as chapter 01 (`01_status.md`) |
| The 0600 file stands in for an access list; its limit is the superuser's user | **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Who may read ("The 0600 file boundary") |
| A decrypt-on-read view under `/secret/` and etcd users and roles to give it a caller | **design**, **not built** - `yt-cluster/ytserv/skv-secrets.md` §Built, "Not built yet" |
| Path versions: in-process 1.19.0, the function path rppd 0.2.16, the proxy 1.21.7 | **shipped** - `release-notes/1.19.0.md`; `rppd/release-notes/0.2.16.md`; `yt-cluster/release-notes/1.21.7.md` |
| `SECRET` in scope beside the database and etcd clients; get, bytes, check, names | **shipped** - `rppd/README.md` §Secrets `SECRET`; `yt-cluster/ytserv/skv-secrets.md` §Who may read; `rppd/release-notes/0.2.16.md`, `0.2.17.md` |
| `SECRET` exists only for a function whose row lists names, opens only those; another name raises a permission error; the list holds names only | **shipped** - `rppd/README.md` §Secrets `SECRET` |
| Opened in the node's memory with the master key through an in-process opener; into that interpreter only | **shipped** - `rppd/README.md` §Secrets; `yt-cluster/ytserv/skv-secrets.md` §Built, P6 |
| A function gets a URL setting without its password and names the secret in its list | **shipped** - `yt-cluster/release-notes/1.21.7.md` §No password in a setting |
| Whoever may write the function table decides; it replicates, so its GRANTs are the boundary | **asserted** - `rppd/README.md` §Secrets `SECRET` (the project's own statement) |
| Code and list in one row, so changing either is reading the listed secrets | **derived** - `yt-cluster/ytserv/skv-secrets.md` §Who may read ("code and secret_names") |
| A function's etcd client would find ciphertext; a plaintext view would give every local process the same reads | **derived** / **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Who may read, last paragraph (the bind-address detail cut) |
| A function reads the listed name, is refused another, leaves the value in no table | **tested** - `yt-cluster-lite/tests/topology/36_skv_rppd.sh` R2-R4; not in the nightly |
| The proxy's membership: own P-256 key sealed with the cluster's secret, `yt_approve`, a wrap of every version, retirement | **shipped** - as chapter 02 (`02_status.md`); `ytproxy/README.md` `[skv]` |
| Enrollment through keys outside `/secret/` in the shared KV: request with public key and MAC, leader's challenge beside it, the proxy's proof | **shipped** - `ytproxy/README.md` `[skv]`; `yt-cluster/release-notes/1.21.7.md` §ytproxy a member; key paths not named in prose |
| A request under a node's uuid refused; one without the MAC deleted unanswered | **shipped** - `yt-cluster/release-notes/1.21.7.md` (error codes withheld) |
| The MAC key stretched, PBKDF2-HMAC-SHA256, 600,000 rounds, because the enroll is readable in etcd; the leader derives it the same way | **shipped** - `yt-cluster/release-notes/1.21.7.md`; `ytproxy/release-notes/0.3.0.md` |
| The proxy reads wrap and envelopes from the mirror on its node, opens them itself; nothing opened travels; calls nothing of ytserv, shares no code | **shipped** - `ytproxy/README.md` `[skv]`; `ytproxy/release-notes/0.3.0.md` |
| The proxy runs on the node's host, reading the loopback port of a node that serves etcd | **shipped** - `ytproxy/release-notes/0.3.1.md`; `yt-cluster/release-notes/1.21.10.md` §Changed |
| The proxy opens what its configuration lists; trusted as a node it could open every one | **shipped** - `ytproxy/README.md` `[skv]` (`secrets` list); as chapter 02 for the second half |
| No public test is aimed at the proxy's enrollment | **derived** from absence in `yt-cluster-lite/tests/topology` (as chapter 02) |
| The bridge's two passwords are named by settings holding store secret names; opened in process when the bridge's configuration is built; etcds cannot open the envelope; replicated rows hold names only | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge in ytserv-all; `etcd/agent.md` §In YT Cluster, "The bridge"; `release-notes/1.20.8.md` |
| ClickHouse password and object store keys follow the same rule | **shipped** - `yt-cluster/release-notes/1.21.7.md`; `release-notes/1.20.11.md` |
| A password in the broker, ClickHouse, DataFusion or meter-report URL, userinfo or parameter, refused at use with an alert, alone or beside the name | **shipped** - `yt-cluster/release-notes/1.21.7.md` §No password in a setting; `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge ("alone or with"); error code withheld |
| A secret named while the store is off is refused | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge in ytserv-all |
| A bridge prefix under `/secret/` refused while the store is on, checked before start and at every change sent, because the bridge reads in process and would send wraps and public keys | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge; `etcd/agent.md` §In YT Cluster, "The bridge"; `release-notes/1.20.8.md` |
| Turning the store on rebuilds a running bridge; a bridge of the whole key space is stopped | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge in ytserv-all |
| A put or rotation of the secret rebuilds the bridge | **shipped** - `release-notes/1.20.8.md`; `etcd/agent.md` §The bridge |
| During a rotation the outgoing login takes the new value and counts as use; the listener checks against the old until the end | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The etcds bridge ("A change of the secret builds the bridge again") |
| Bridge and its secrets 1.20.8; URL refusal 1.21.7 | **shipped** - the two release notes |
| Login with the secret, password in no row or log, wrong value refused with no message lost, `/secret/` prefix refused, changed value taken up | **tested** - `yt-cluster-lite/tests/topology/36b_skv_bridge.sh` B3-B8; run by hand, no run cited |
| Value rotation is distinct from master key rotation (chapter 15's) | **derived** - `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value, first paragraph |
| Both accepted from the start; get hands out the new; check accepts both; check, do not compare with get | **shipped** - `release-notes/1.20.8.md`; `rppd/README.md` §Secrets; `rppd/release-notes/0.2.17.md` |
| A use is a value taken in process or a presented value matched; the operator's get is not; members report in pings; the leader writes the time into the secret, so a leader change keeps it | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value, Discard; `release-notes/1.20.8.md` |
| Discard 60 s after first use by default; hard discard 3600 s after start | **shipped** - `release-notes/1.20.8.md` |
| One rotation at a time; a put refused; the new value replaceable only while unused; the leader waits two ping rounds | **shipped** - `release-notes/1.20.8.md` §Changed; `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value |
| Given no value, 32 random bytes as 43 URL-safe base64 characters, printed once or a 0600 file; a missing name created | **shipped** - `release-notes/1.20.8.md`; `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value |
| State sealed whole as format 2 (old, new, start, first use, timers); one row; non-UTF-8 values not rotated | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value |
| A member that cannot open format 2 says so in pings; refused until every member can; one not heard since the leader started counts as not | **shipped** - `release-notes/1.20.8.md` §Changed; `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value ("Every member must open it"; the unpublished-version history not reproduced) |
| Value rotation 1.20.8, check call rppd 0.2.17 | **shipped** - those release notes |
| Operator side of rotation: created with a 43-char value printed once, new value on the leader and one follower, view says rotating without a value, second rotation and put refused, replaced before use, hard discard, no value in any row | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K15 (it reads the new value on the leader and one follower, not on every node) |
| Use-driven side with a function as consumer | **tested** - `yt-cluster-lite/tests/topology/36_skv_rppd.sh` R5-R10 |
| A member's use reported through pings is a unit test in the closed tree | **shipped** - `yt-cluster-lite/tests/topology/36_skv_rppd.sh` header (unit-tested in ytserv) |
| The store's view: per secret key version, writer, size, rotation state; by name; a line counting keys under `/secret/`; never value nor ciphertext | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §`yt_info`, X; §Rotating a secret's value ("Where it stands"); K9 for the mirror line |
| The key view: versions held or none and why, current version, canary, node key fingerprint and sealed or plain, leader's wrap coverage, rotation progress, backlog | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §`yt_info`, J |
| Put from stdin without echo or a file, never argv; get 0600 unless print; list, remove; status prints both views | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Operator surface, ytctl table |
| A value on the rotation command's line sits in shell history and the process list; the file form does not | **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Rotating a secret's value ("No --value") |
| Every changing or value-returning call over a unix-socket-only service, MACed under the app key | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Built, P0; `34_skv_store.sh` header |
| ytctl and ytserv from the same release for store admin calls | **shipped** - `release-notes/1.19.0.md` §Upgrade |
| SQL returns no value, so none lands in client logs, statement log or statistics views | **asserted** - `yt-cluster/ytserv/skv-secrets.md` §Who may read (SQL row) and the SQL-access decision's reasoning (letter withheld) |
| Name and version, never value; removal everywhere | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K7 |
| The command-line tool run without the app key refuses a put before it sends anything | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K8 (it asserts the tool's refusal "before anything is sent", not the service's) |
| The service refuses a call without the app key's MAC | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Built, P0; no public case sends one |
| The canary `ok`; the mirror's count | **tested** - `yt-cluster-lite/tests/topology/34_skv_store.sh` K3, K9 |
| `skv_secrets` defaults to `false`; off, no key generated and no row written | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §The rules, §Config; `release-notes/1.19.0.md` |
| Requires the join gate on and a synced config table; refuses to turn on without the sync trigger | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Config and §Where the data lives, "Prerequisite" |
| No app key, no master key | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Built, P1-P3; as chapter 02 |
| Turning on makes no key; genesis is the operator's act; a cluster that turned the store on later enrolls through the second door | **shipped** - as chapter 03 (`03_status.md`) |
| Optional for flat, zones and shards; mandatory for a link, both clusters with `skv_secrets` and `peer_tls` | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Hierarchy and the app key (decision ids withheld); `release-notes/1.19.0.md` §Changed; as chapters 02 and 04 |
| No separate process, quorum or lifecycle | **derived** - the store runs inside ytserv on the config table (`yt-cluster/ytserv/skv-secrets.md` §Where the data lives) |
| No ACL over the namespace (etcd users and roles designed, not built); no secret TTL; no per-secret policy; no dynamic secrets | **not built** - `yt-cluster/ytserv/skv-secrets.md` §Scope, Out (secret TTL, per-secret rotation, ACL) and §Built, "Not built yet"; dynamic secrets **derived** from absence |
| No remote read; an etcd client on the node gets ciphertext, elsewhere nothing | **derived** - from the local-only rule and the at-rest table |
| The floor is the node's superuser and root | **asserted** - as chapter 01 (`yt-cluster/ytserv/skv-secrets.md` §Threat model, Out of scope) |
| Names plaintext everywhere, the wire too without `peer_tls` | **shipped** - `yt-cluster/ytserv/skv-secrets.md` §Encryption at rest; §What a plaintext peer transport leaves open (metadata) |
| The function list's writers are the table's GRANTs | **asserted** - `rppd/README.md` §Secrets |
| Bindings are closed unit tests; store and function scripts not in the nightly; bridge script by hand; no proxy enrollment test | **derived** - `topology/README.md`; `36b_skv_bridge.sh` header; `yt-cluster/ytserv/skv-secrets.md` §Built, Tests |
| No measurement of an open, the mirror's rewrite, a rotation or a rebuild; the rewrite documented as "the next tick" | **derived** from absence - `yt-cluster/ytserv/skv-secrets.md` §Failure and recovery; `yt-cluster/release-notes/1.21.10.md` |
| Chapter 13's column keys are store secrets opened by the proxy | **shipped** - `ytproxy/README.md` §Column encryption ("the keys are store secrets ytproxy opens as a member") |
| What follows: 06, 09-10, 13, 15 | **derived** - `cap/PLAN.md` §4 Part 3 chapter list |

