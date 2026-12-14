---
published: false
---

# 3.02 The chain of protection - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The seven roots sit side by side rather than in one chain; sorted by what they reach | **derived** - this book's sorting of `yt-cluster/secrets.md` §Roots (the "what it opens" column) |
| The app key reaches the master key: it opens the node key at rest, the node key opens the node's wraps, the wraps hold the master key | **shipped** - `secrets.md` §YT Cluster, the store secrets' chain column; `yt-cluster/ytserv/skv-secrets.md` §Key hierarchy |
| The recovery key reaches the master key through one more wrap per version; its private half never touches the cluster | **shipped** - `skv-secrets.md` §Key hierarchy and decision D12 (the private half "never touches the cluster"); `yt-cluster-lite/tests/release-notes/1.19.0.md` (genesis with a recovery public key) |
| The web UI's key file, `signon`'s environment, `etcds`' environment and configuration file, the lite node's CA key file and `ytproxy`'s own files reach no master key | **derived** - `secrets.md` §Roots, read against §§yui, etcds, signon and the YT Cluster rows for the lite node and `ytproxy`; none names the master key in its chain |
| The store holds values an operator puts, bridge and S3 secrets named by a setting, the secrets a server function reads through `SECRET.get`, and each version's CA key | **shipped** - `secrets.md` §YT Cluster (store secrets, S3 keys, bridge passwords); `release-notes/1.19.0.md` (`SECRET.get`); `skv-secrets.md` §Built, P7 row (CA key sealed under its version) |
| The app key: 32 bytes from a key file or derived from a passphrase, held in `ytserv`'s memory; in the chain it seals the node key | **shipped** - `secrets.md` §Roots; `skv-secrets.md` §What a node holds (`node.key` encrypted with the app key) |
| A store call without a MAC under the app key is refused | **shipped** - `skv-secrets.md` §What a node holds and H7. Corrected from tested: `yt-cluster-lite/tests/topology/34_skv_store.sh` K8 runs `ytctl` with the app key unset and asserts the tool refuses a put "before anything is sent" - the client's side; the daemon's refusal is reached by no public script |
| The node key: P-256, made by the node at first start, `node.key` under `fs_dir`, 0600, PKCS#8 encrypted under the app key; the public half in every join request; fingerprint SHA-256 over SPKI | **shipped** - `yt-cluster/ytserv/skv.md` §The node key; `skv-secrets.md` §What a node holds and §Crypto suite, fingerprint row |
| The leader writes the approved fingerprint as a record no other node may write | **shipped** - `skv.md` §Module K: the approved keys ("Leader-only"); module letter withheld per the disclosure rule |
| The node key opens its wraps and stands behind the `peer_tls` certificate | **shipped** - `skv-secrets.md` §Crypto suite, node key row; §Built, P7 row |
| One key, one identity: a fingerprint already approved for another node is refused | **shipped** - `skv-secrets.md` §Protocol B, "One key, one uuid", and §Built, P4 row; the design's `02_handoff.sh` case is not written, so no public assertion |
| The master key version: 32 random bytes from the OS generator, made once per cluster by the operator on the leader, again at each rotation | **shipped** - `skv-secrets.md` §Protocol A steps 3-4 and decision D2; `release-notes/1.19.0.md` (`ytctl --skv-genesis`); genesis on the leader **tested** by `34_skv_store.sh` K2-K4 |
| A wrap and the version number are written in one cluster transaction, so a node that sees the version has its wrap | **shipped** - `skv-secrets.md` §Rotation step 3 |
| A leader without the master key records approvals; a holder writes the missing wraps, wrapping only for a key its own rows approve | **tested** - `34_skv_store.sh` K11 (leadership moved to a node holding no key, which enrolls with itself and is wrapped for by a holder); the holder's rule is `skv-secrets.md` §Built, P4 row |
| The envelope: AES-256-GCM under one version, kept as a replicated configuration row | **shipped** - `skv-secrets.md` §Crypto suite, envelope row; `release-notes/1.19.0.md` |
| The three-key comparison: made by, reaches a node, scope, taken back, protects | **asserted** - `skv-secrets.md` §Module K and the marg app key, the comparison table, reworded for the current build: the app key's scope from "cluster-wide" to the node it is given to, and its approvals row removed, per §Hierarchy and the app key H7 and `skv.md` §Approval |
| Each link opens only the one below; no row holds the app key in any form | **derived** - from §Key hierarchy; `secrets.md` §YT Cluster, the app key row ("in a database: never") |
| The structure is shipped in 1.19.0 behind `skv_secrets`; its crypto core has unit tests in the closed tree | **shipped** - `release-notes/1.19.0.md`; `skv-secrets.md` §Built ("cargo test skv", 57) |
| The wrap: a fresh P-256 key per wrap, ECDH to the node's key, HKDF-SHA256 salted with the fresh public key and the node's SPKI, AES-256-GCM with a fixed nonce safe because the key is single-use; AAD names cluster, node uuid, fingerprint and version | **shipped** - `skv-secrets.md` §Crypto suite, wrap row (the section's "proposal, pending D1" heading is stale: D1 decided, P1 built) |
| A node checks the wrap's AAD against itself and opens the version's canary before trusting the master key; a relabelled wrap does not open | **shipped** - `skv-secrets.md` §Protocol B step 5 and §Tests, Unit (wrap); unit tests in the closed tree |
| The envelope: random nonce; AAD names cluster, name, version and position; the version in clear | **shipped** - `skv-secrets.md` §Crypto suite, envelope row; §Key versions ("An envelope names its version") |
| The binding cases are unit tests in the closed tree | **shipped** - `skv-secrets.md` §Tests, Unit (envelope, wrap) |
| No plaintext in any configuration row on any node; the row on a follower is ciphertext | **tested** - `34_skv_store.sh` K6; not in the nightly yet |
| No chain: a new version appears only in wraps under node keys and the recovery wrap; under a version only values, its canary and its CA key are sealed | **shipped** - `skv-secrets.md` §The rules ("No chain") and §Rotation ("No chain"), extended by §Built P7 for the CA key |
| Retirement takes a node off the next version's wrap list and nothing else leads it there | **derived** - from the no-chain rule and §Paused, retired, re-admitted |
| A node keeps every version still referenced and only those; re-seal waits until every member wrapped for reports holding the new version; the old retired once no envelope names it and an overlap (300 s default) passed, in one transaction | **shipped** - `skv-secrets.md` §Key versions and §Built, P5 row; `release-notes/1.19.0.md` (the overlap, 300) |
| The recovery wrap of a retired version may be kept | **shipped** - `skv-secrets.md` §Key versions |
| A second rotation refused while one runs; readers never fail; every node holds the new version; the one value re-sealed; old version retired, its canary and node wraps gone, every node dropping it | **tested** - `34_skv_store.sh` K12; not in the nightly yet |
| The retirement waits for every node's confirmation and the overlap; the recovery wrap of the retired version kept | **shipped** - `skv-secrets.md` §Key versions. Corrected from tested: K12 checks the end state, not the order, and its genesis (K3) made no recovery wrap - the script only excludes `@wrap/1/recovery` from its count |
| The three premises for a master key beside the app key | **asserted** - `skv-secrets.md` §Why an MK when every node already has the app key; the optional app key from `yt-cluster/topology.md` as quoted there |
| No app key, no master key | **shipped** - `skv-secrets.md` §Built, P1-P3 row; `34_skv_store.sh` header |
| The app key was first the cluster's shared secret used across nodes in three places, then made a node's own; the cluster's key is the master key | **asserted** - `skv-secrets.md` §Hierarchy and the app key, its preamble and decision H7; decision date withheld |
| The join proof is possession plus the approved fingerprint, and a returning node adds a master-key proof; the app key is no longer part of it | **shipped** - `release-notes/1.19.0.md` §Changed; `skv-secrets.md` §Hierarchy and the app key, "What H7 changes", join proof |
| The approval is signed under a key derived from the master key | **shipped** - `skv.md` §Approval step 1 (already in chapter 01) |
| A joining node takes a certificate bundle only when its CA matches the CA fingerprint pinned at install or chains to it | **shipped** - `skv-secrets.md` decision H12 (built); `release-notes/1.19.0.md` (`--ca-root` pins the cluster CA); its e2e `35_skv_mtls.sh` M10 is written and has not run |
| A link's answer is the countersignature checked against the root pinned at setup | **shipped** - `skv-secrets.md` H8 and "What H7 changes", link answer; `release-notes/1.19.0.md` (the lower pins the upper's root) |
| What stays under the app key: `node.key`, the daemon's check of the operator's calls, a small set of configured key material | **shipped** - `skv-secrets.md` H7 and §Module K and the marg app key; `release-notes/1.21.7.md` (a key row written only sealed under the app key) |
| A key file holds 32 random bytes; a passphrase in the environment is the other source; neither is sent by the cluster | **shipped** - `secrets.md` §Roots; `skv-secrets.md` §Key hierarchy ("out of band") |
| `ytserv` removes the passphrase from every child's environment and is non-dumpable with an app key | **shipped** - `release-notes/1.19.0.md` §Changed; `skv-secrets.md` §Built, P0 row |
| A plain `node.key` found once an app key is given is sealed in place; a key file that does not open is never replaced, logged and reported, and the node runs without a key; a wiped `fs_dir` means a new key and a new approval | **shipped** - `skv.md` §The node key |
| A passphrase should be random and 32 characters or more, or a key file used | **shipped** (published advice) - `yt-cluster/release-notes/1.21.7.md` §ytproxy a member of the secret store |
| The stretched derivation for a check another process makes: PBKDF2-HMAC-SHA256, 600,000 rounds | **shipped** - `release-notes/1.21.7.md` (yt-cluster); `ytproxy/release-notes/0.3.0.md` |
| Since yt-cluster 1.21.7 and `ytproxy` 0.3.0 the master key is wrapped for every approved `ytproxy` | **shipped** - `release-notes/1.21.7.md` (yt-cluster); `ytproxy/release-notes/0.3.0.md`; `secrets.md` §R2 in detail and §Implementation plan, P3b done |
| The proxy needs store secrets of its own, chapter 13's column keys among them | **shipped** - `secrets.md` §R2 in detail and §Implementation plan P7 (column encryption keys sealed under the master key) |
| The proxy's key pair, P-256, in a key file of its own format sealed with the cluster's secret | **shipped** - `ytproxy/release-notes/0.3.0.md`; `release-notes/1.21.7.md` (yt-cluster) |
| Enrollment through etcd: request and answer there; a node's own uuid refused; a request not showing the cluster's secret deleted unanswered | **shipped** - `release-notes/1.21.7.md` (yt-cluster). Key paths and error codes withheld per the disclosure rule |
| Approved with `yt_approve` as a node; wrapped for every version; retired with `ytctl --skv-retire` | **shipped** - `ytproxy/release-notes/0.3.0.md`; `release-notes/1.21.7.md` (yt-cluster) |
| The proxy reads its wrap and envelopes from the `/secret/` mirror on its node and opens them itself; it calls nothing on a node | **shipped** - `release-notes/1.21.7.md` (yt-cluster: "nothing is called on a node"); `ytproxy/release-notes/0.3.0.md` |
| A proxy trusted as a node opens every store secret | **asserted** - `secrets.md` §R2 in detail, "What follows from it" |
| The proxy's enrollment is the one path where a value derived from the operator's secret is checked by another process, so the leader and the proxy share that secret | **derived** - from `release-notes/1.21.7.md` ("a key the leader derives the same way") read against `skv-secrets.md` H7; no public test aimed at the membership |
| "Cost" is a consequence; no source quantifies any loss | **derived** from absence in the sources read |
| The loss table: app key lost on one node, `node.key` lost, every key lost, a missing wrap, the leader without the key, a damaged mirror, every node restarted | **shipped** - `skv-secrets.md` §Failure and recovery, reworded; not exercised as a whole |
| A master key version is lost only when every holder's key is | **derived** - §The rules (never on disk in plaintext) and §What a node holds (no master key or wrap on disk outside the database) |
| Every node loses its key and recovers through the recovery key | **tested** - `34_skv_store.sh` K14; not in the nightly yet |
| A node holding no wrap says it does not hold the version, and why | **tested** - `34_skv_store.sh` K1, K3 |
| `ytserv` runs as the `postgres` OS user; the chain ends on a running node in the app key in the daemon's environment and the master key in its memory | **asserted** - `skv-secrets.md` §Threat model, "Out of scope, stated", and the superuser row of the Adversaries table |
| The master key is never on disk, in SQL, in a log or in the etcd mirror in plaintext | **shipped** - `skv-secrets.md` §The rules, first rule |
| `node.key` 0600 in a directory of the daemon's user; the socket answers its own OS user and root only | **shipped** - `skv-secrets.md` §What a node holds; `skv.md` §Approval ("Who may approve"); `release-notes/1.21.7.md` (yt-cluster) |
| The host measures keep other OS users out, not the daemon's own user | **asserted** - `skv-secrets.md` §Threat model, "Out of scope, stated" |
| Each version has a canary: an envelope of a fixed text under that version, named for it | **shipped** - `skv-secrets.md` §Crypto suite, canary row; §The rules ("Fail at boot") |
| A restart needs nothing from the network: `node.key`, own wraps, canaries; the restart cases table | **shipped** - `skv-secrets.md` §Restart, reworded (row and file names withheld) |
| Two version-1 keys after a split-brain genesis would fail each other's canary, loudly | **asserted** - `skv-secrets.md` §Protocol A, "Split brain" |
| The canary `ok` after genesis | **tested** - `34_skv_store.sh` K3 |
| The leader restarted holds version 1 again, by the canary, at boot | **tested** - `34_skv_store.sh` K10 |
| A replaced `node.key` fails at boot with the canary's message | **design** - `skv-secrets.md` §Tests, the proposed `01_genesis.sh`; no script carries it |
| With `skv_secrets` off none of the links exists | **shipped** - `skv-secrets.md` §The rules ("Off unless configured"); `release-notes/1.19.0.md` |
| One master key per cluster, linked or not; no master key crosses a link | **shipped** - `skv-secrets.md` decision D14 and §Built ("each cluster keeps its own") |
| The upper's CA countersigns the lower's after approval; the lower pins the upper's root; admission by the approved CA plus a one-use challenge; a lower rotation re-signed by continuity; neighbours cross-approve | **shipped** - `release-notes/1.19.0.md` §New: secrets and TLS, "Linked clusters over TLS"; `skv-secrets.md` §Built, P7 links row |
| A link is refused unless `skv_secrets` and `peer_tls` are on in both clusters | **shipped** - `release-notes/1.19.0.md` §Changed; `skv-secrets.md` H2 |
| A split gets its own store (genesis, values re-sealed, the parent approving its CA); a combine carries values into the target, whose value wins | **shipped** - `release-notes/1.19.0.md` §New: secrets and TLS; `skv-secrets.md` H9-H11 |
| Flat clusters, zones and shards: the store optional, their suites pass without it | **asserted** - `skv-secrets.md` §Hierarchy and the app key, the preamble and H1 |
| The upper cluster as the store of a lower cluster's sealed rows | **not built** - `skv-secrets.md` §Built, "Not built yet" (D4's linked-cluster storage) |
| Each cluster its own genesis; links set up and approved with `ytctl`; a lower and the upper rotate, countersigned by continuity; a plaintext peer call across a link refused | **tested** - `hier/15_store.sh` S1-S6 (30/0) and `hier/80_skv_link_tls.sh` H7-H9 (15/0), nightly run `20261204-080407`, suite `hier` 111/0, as read for 3.19 (`19_status.md`). Replaces the earlier "not cited as run" row |
| Two lowers under one upper need no approval of each other, the upper's countersignature vouching | **tested** - `hier/15_store.sh` S5, same run |
| A link refused without `skv_secrets` and `peer_tls`; split and combine | **shipped** - no case in the `hier` scripts tries them |
| Five roots protect their own values by file mode and the host's administration | **asserted** - `secrets.md` §Roots, "held by" column (as chapter 01) |
| The crypto bindings, canary and proof transcript are tested only by unit tests in the closed tree | **derived** - `skv-secrets.md` §Tests, Unit; no public script asserts a binding failure |
| The recovery key's generation, format and custody are stated nowhere | **derived** from absence - `secrets.md` §Roots ("the operator, offline") and `skv-secrets.md` D12 say no more |
| No source times a wrap, a genesis, the boot canary or a re-seal pass | **derived** from absence - no benchmark in `yt-cluster-lite/tests` runs with `skv_secrets` on |
| Whether an installation gives every node the same app key | **derived** - open: H7 makes it a node's own, `release-notes/1.21.7.md` has the proxy and the leader share "the cluster's secret", and `skv-secrets.md` notes the topology fixture still shares one. Queued for the author |
| `combined-config.md` carries no row for `skv_secrets` or `peer_tls` | **derived** - as chapter 01's row, an R7 gap, queued |
