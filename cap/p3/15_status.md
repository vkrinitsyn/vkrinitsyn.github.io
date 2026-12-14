---
published: false
---

# 3.15 Key rotation, revocation, recovery - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Run records used: `yt-cluster/ytserv/skv-secrets.md` §Phases, "Built", Tests
line - `34_skv_store.sh` 63/0 and `35_skv_mtls.sh` 32/0 on a 4-node fixture,
2026-10-13. K15 (added with `--rotate_key`, 2026-11-01), `36_skv_rppd.sh`
R5-R10, `35_skv_mtls.sh` M10 and `hier/80_skv_link_tls.sh` postdate it. No
later run of the store's own script or the mutual-TLS script was read. Read
at steps 3 and 4: the nightly run `20261204-080407` (`hier.log`:
`15_store.sh` 30/0, `80_skv_link_tls.sh` 15/0, `hier` 111/0;
`topology-3.log`: `34d_colenc.sh` 9/0, `topology` 473/0) and the run
`20261204-050027` (`lxc.log`: `ytctl --help` printed at the push step,
`lxc` 99/0).

| Claim | Status |
|---|---|
| Four rotations: master key version, a secret's value, the CA and certificates (riding the version), a column's key | **shipped** - `skv-secrets.md` §Rotation, §Rotating a secret's value, §Built P7 row ("made at genesis/rotation"); `yt-cluster/release-notes/1.21.7.md` §Transparent column encryption |
| Master key rotation: the rotate command (`--skv-rotate`) on the leader, or `ytctl --skv-retire` | **shipped** - `skv-secrets.md` §Rotation (first line), §Operator surface, ytctl table; `yt-cluster-lite/tests/release-notes/1.19.0.md` §New: secrets and TLS |
| A value's rotation is the tool's command naming one secret (`--rotate_key`) | **shipped** - `release-notes/1.20.8.md` §New |
| The column key's rotation is a cluster job requested through `ytproxy` | **shipped** - `yt-cluster/release-notes/1.21.7.md`; `ytproxy/README.md` §Column encryption, "Jobs" |
| None implies another: an MK rotation keeps values, a value rotation keeps the MK, a column rotation touches neither | **derived** - from §Rotation (re-seal keeps the plaintext) and §Rotating a secret's value; column key a store secret per `secrets.md` §Main config |
| The app key: out of band, no copy in the cluster, no store command changes it | **derived** - `skv-secrets.md` §Key hierarchy, §Hierarchy and the app key, §Operator surface ytctl table read for absence |
| Every rotation is a command; nothing scheduled; per-secret TTL out of scope | **shipped** - `skv-secrets.md` §Scope ("Out: ... secret TTL and per-secret rotation (deferred)"); §Operator surface |
| No chain: MK n+1 never sealed under MK n; only values, canary and (peer_tls) CA key under a version | **shipped** - `skv-secrets.md` §The rules, "No chain"; §Rotation, "No chain"; §Built P7 (CA key sealed under its version) |
| Rotate refuses unless the leader holds the current MK and none runs; two requests publish one version | **shipped** - `skv-secrets.md` §Rotation step 1 |
| A second rotation refused while one runs | **tested** - `topology/34_skv_store.sh` K12 ("rotation is in progress") |
| Listed: approved nodes whose kept key hashes to the approval; one without a usable key named, rotation proceeds, node enrolls later | **shipped** - `skv-secrets.md` §Rotation step 2 |
| New version 32 bytes from the OS generator; one transaction: wraps, recovery wrap, canary, version number | **shipped** - `skv-secrets.md` §Rotation step 3; generator as §Protocol A step 3 |
| A node that applied the new version applied its wrap; advancing strands nobody | **shipped** - `skv-secrets.md` §Rotation step 3 |
| A minority cannot commit; a leader dying mid-publication leaves all or none | **shipped** - `skv-secrets.md` §Failure and recovery, "leader dies mid-genesis / mid-rotation" ("step 3 atomic"); §Protocol A, Split brain |
| With `peer_tls`, the new version's CA and certificates are made with the rotation | **shipped** - `skv-secrets.md` §Built P7 row |
| The CA of v2 comes with the rotation | **tested** - `topology/35_skv_mtls.sh` M8 ("the CA of v2 came with it") |
| Nothing re-sealed until every member wrapped for reported holding the version (and with `peer_tls` its certificate) | **shipped** - `skv-secrets.md` §Built P5 row (ping `skv_held`, `tls_ver`) |
| Re-seal in batches of 50 by default, per cluster transaction, new nonce and new `term.seq` | **shipped** - `skv-secrets.md` §Rotation step 4; §Config (`skv_reseal_batch` default 50) |
| A rotating secret's payload stays a payload under re-seal | **shipped** - `skv-secrets.md` §Rotating a secret's value, "The state is one encrypted payload" |
| A put during the pass is sealed under the new version and skipped | **shipped** - `skv-secrets.md` §Rotation step 4 |
| A kill loses nothing; a new leader resumes on tenure start | **shipped** - `skv-secrets.md` §Rotation, "A kill mid-pass loses nothing" |
| Old version retired once no envelope names it and the overlap (300 s default) passed since publication; wraps and canary deleted in one transaction, recovery wrap kept, nodes drop it on apply | **shipped** - `skv-secrets.md` §Rotation step 5, §Key versions, §Built P5 row; default in `release-notes/1.19.0.md` |
| Reads work throughout; a reader meeting a wrap not yet opened refreshes once | **shipped** - `skv-secrets.md` §The rules ("Every read works through a rotation"), §Rotation, §Built P5 row |
| The key view of `yt_info` shows the pass as re-sealed out of total | **shipped** - `skv-secrets.md` §Operator surface, `yt_info` J ("re-sealing 120/400") |
| K12: reader in the background, 45 rounds over every node; v2 published; v2 held everywhere; envelope re-sealed under v2; v1 canary and its node wraps gone; every node on v2 alone; no counted read failed | **tested** - `34_skv_store.sh` K12 (lines under "K12 rotate"); run record above. The end state only, not the order (as `02_status.md`); the prose's "every wrap of it but the recovery one" corrected at step 3 to "every wrap of it made for a node" |
| K12 sets the overlap to 20 s | **tested** - `34_skv_store.sh` K12, `cfg_push skv_rotate_overlap_sec C 20` |
| M8: 40 rounds of a put and a read on every node during a rotation with `peer_tls` required; v1 CA and certificates gone by the end; every node on v2 alone; no failure | **tested** - `35_skv_mtls.sh` M8; run record above. Corrected at step 3: M8 polls until the v1 CA row is gone and checks the end state; that it waited for every member's confirmation is its label, not an assertion - the order is **shipped** |
| M8 looks for both versions' certificates on every node and only notes it when missed | **derived** - `35_skv_mtls.sh` M8 (`seen_both`, a NOTE rather than `bad`) |
| Four-node fixture | **shipped** (fact about the record) - `skv-secrets.md` §Built, Tests line |
| Both scripts not yet in the nightly | **shipped** (fact about the suite) - `yt-cluster-lite/tests/topology/README.md` rows for `34_skv_store.sh` and `35_skv_mtls.sh` |
| No script times a pass | **derived** from absence - K12 and M8 count failures; `skv_wait` loops bound the test only |
| Value rotation mechanism as in chapter 05 | **shipped** - `release-notes/1.20.8.md`; `skv-secrets.md` §Rotating a secret's value (chapter 05's rows) |
| A split or a combine carries a rotating secret whole; the other leader takes the rotation on | **shipped** - `skv-secrets.md` §Rotating a secret's value, "A split or a combine"; no public test aimed at it |
| K15 and the function-secret script's use-driven discard have no run cited | **shipped** - `34_skv_store.sh` K15, `36_skv_rppd.sh` R5-R10; added after the recorded run (see above) |
| `ytctl --skv-retire` retires a node or a `ytproxy` store member | **shipped** - `skv-secrets.md` §Operator surface; `yt-cluster/release-notes/1.21.7.md` §ytproxy a member of the secret store |
| One transaction: approval record, kept key, wraps and certificates deleted, key listed as revoked, then the rotation | **shipped** - `skv-secrets.md` §Built P5 row; §Paused, retired, re-admitted |
| A hand-edited deletion of the approval record rotates nothing and shows a rotation due in the key view | **shipped** - `skv-secrets.md` §Operator surface, `yt_info` J ("due: K row of <uuid8> removed") |
| The retiring command is the moment to rotate; an automatic rotation on a hand-edited row would surprise | **asserted** - `skv-secrets.md` decision on what triggers a rotation when a node leaves, its reasoning (reworded, no decision cited) |
| K13: retired and v3 published; record, kept key and wraps gone; key in the revocation list; others hold v3, the retired node not; a later value not read there | **tested** - `34_skv_store.sh` K13; run record above |
| Certificate deletion not asserted by K13 | **derived** - `34_skv_store.sh` K13 checks K, `@pub`, `@wrap`, `@crl` only |
| The converse: the retired node opens every envelope it has, of every version it held; protecting old values means changing them | **asserted** - `skv-secrets.md` §Paused, retired, re-admitted, "The honest converse" |
| The command prints the converse | **tested** - `34_skv_store.sh` K13 ("can still open every envelope it already has") |
| Retire, then rotate each value it could read with a value's rotation | **derived** - from §Paused, retired, re-admitted and §Rotating a secret's value; no runbook in any source |
| A pause keeps versions and record; a rotation while paused wrote its wrap; on resume re-armed by proof, no operator | **shipped** - `skv-secrets.md` §Paused, retired, re-admitted; no public script (as chapter 03) |
| Re-approval: fresh enroll, approval, record; wraps of live versions only | **shipped** - `skv-secrets.md` §Paused, retired, re-admitted |
| Approved again, the node holds v3 and its revocation entry is gone | **tested** - `34_skv_store.sh` K13 |
| Pause for maintenance, retire when a box leaves custody | **derived** - this book's reading of §Paused, retired, re-admitted ("a pause is maintenance") |
| Retirement deletes the certificates; a revoked key is refused at the handshake | **shipped** - `skv-secrets.md` §Built P5 and P7 rows ("`@crl/` refused"); `release-notes/1.19.0.md` ("with revocation lists") |
| The old CA and its certificates deleted once the old version retires | **tested** - `35_skv_mtls.sh` M8 (the end state) |
| With TLS required only the join request, enrollment and anonymous ping answer without a certificate | **shipped** - `skv-secrets.md` §Built P7 row (as chapter 04) |
| A retired key gets nothing through those doors until approved again; the node takes no part in peer traffic | **derived** - from the deleted record and revocation (§Built P5) and the required-TLS refusal (§Built P7) |
| A lower CA key no longer live is revoked on the upper, checked at every chain depth; upper retires its old version only once every lower presents a CA countersigned by the new one; the countersigned CA is a row of its own | **shipped** - `skv-secrets.md` §Built "P7 links" row |
| A lower rotation countersigned by continuity and its old CA key revoked on the upper; the upper's rotation retiring its old version with both lowers still countersigned | **tested** - `hier/80_skv_link_tls.sh` H8, H9; nightly run `20261204-080407`, suite `hier`, 15/0 (`ex/p3/02-linked-clusters/`). Upgraded at step 3 from **shipped** "no run cited". The end state only: that the upper waited for the lowers is H9's label, not an assertion; the fixture has one level of links, so "every depth of a chain" stays **shipped** |
| Recovery key optional; public half given at genesis; written with the recovery wrap of v1 in genesis's transaction | **shipped** - `skv-secrets.md` §Protocol A step 4, §Operator surface (`--recovery-pub`); `release-notes/1.19.0.md` ("with a recovery public key") |
| A recovery wrap of each new version in each rotation's transaction | **shipped** - `skv-secrets.md` §Rotation step 3 |
| The recovery wrap of a retired version may stay, for an old backup | **asserted** - `skv-secrets.md` §Key versions |
| The recovery wrap is kept when v1 retires | **shipped** - `skv-secrets.md` §Rotation step 5. Corrected at step 3 from tested: K12's store came from K3's genesis with no recovery key, so there is no recovery wrap to keep; the script only leaves `@wrap/1/recovery` out of its count (as `02_status.md`) |
| The private half is not stored in the cluster; read from a file given to the recover command | **shipped** - `skv-secrets.md` §Key hierarchy (offline), §Operator surface (`--skv-recover --recovery-key <file>`) |
| Recovery on the leader opens the current version's recovery wrap and holds it; others enroll, are approved, the backlog wraps | **shipped** - `skv-secrets.md` §Failure and recovery, "lost MK" |
| Without a recovery key: genesis with discard, deleting every store row in one transaction after a typed confirmation; every value put again | **shipped** - `skv-secrets.md` §Protocol A table and §Failure and recovery |
| K14 end to end: genesis with a recovery key, value put, every `node.key` deleted and all restarted, no holder, recovery on the leader, the others approved, the value read everywhere | **tested** - `34_skv_store.sh` K14; run record above |
| Nothing opens an old backup with a kept recovery wrap | **derived** from absence - no assertion in `34_skv_store.sh` or `skv-secrets.md` §Tests restores a backup |
| The fixture makes the recovery key pair beside the test | **shipped** (fact about the fixture) - `34_skv_store.sh` K14 (`openssl ecparam` in the leader's container); `skv-secrets.md` §Fixture B |
| Recovery key custody gap | **derived** - as chapter 02 (`02_status.md`) |
| Failure rows: leader without MK; minority side; leader dies mid-rotation, pass resumes; a missing wrap named and rewritten by the backlog | **shipped** - `skv-secrets.md` §Failure and recovery; §Restart (missing wrap) |
| A rotation never hands a sound node an envelope it cannot open | **derived** - from §Rotation step 3, §Built P5 (confirmation before re-seal), step 5 |
| Wrong `node.key` or app key fails the canary at start, naming the version; member without secrets | **shipped** - `skv-secrets.md` §Restart table (as chapter 02) |
| The leader without a key | **tested** - `34_skv_store.sh` K11 (as chapter 03) |
| A group's JSON names the current secret and, during a rotation, the previous one | **shipped** in `ytproxy` - `ytproxy/README.md` §Column encryption; `secrets.md` §Main config. The groups table is `signon` 1.2.0's, **shipped** (as chapter 13) |
| A column envelope names its key in clear; a row under either key reads; the version column holds the name; the proxy sets it on writes | **shipped** - as chapter 13 (`13_status.md` envelope and version-column rows); `secrets.md` §Main config, version column "to use during a rotation" |
| The rotate job opens with the previous key and seals with the new one, inside the proxy | **shipped** - `yt-cluster/ytserv/src/state/colenc_job.rs` module header; `secrets.md` §Apply, revert and rotation |
| Rotate needs level 1, which gets no plain value | **shipped** in `ytproxy` - `ytproxy/README.md` "Who"; `colenc_job.rs` (rotate 1); the level is `signon` 1.2.0's, **shipped** |
| Encryptions counted per key; warning past 2^31, no sealing near 2^32 | **shipped** - `ytproxy/README.md` §Column encryption, "Keys" |
| An MK rotation re-seals the column key's envelope and leaves the column's rows | **derived** - the column key is a store secret (§Main config) and the MK re-seal rewrites store envelopes only (`skv-secrets.md` §Rotation step 4) |
| Job and approval in YT Cluster 1.21.7; batches and use count in `ytproxy` 0.3.x | **shipped** - `yt-cluster/release-notes/1.21.7.md`; `ytproxy/README.md` |
| The one public check on a rotate job: the leader refuses a row no approved proxy signed | **tested** - `yt-cluster-lite/tests/topology/34d_colenc.sh` C5 (a `colenc_rotate` row); nightly run `20261204-080407`, `topology-3.log`, the script 9/0 (`ex/p3/13-the-audit-and-the-approval/`). Upgraded at step 3 from shipped |
| No public script reads a column across the two keys | **derived** from absence - `34d_colenc.sh` header leaves the crypto to `ytproxy`'s unit tests |
| The app key seals `node.key` and authenticates `ytctl`; nothing crosses nodes under it | **shipped** - `skv-secrets.md` §Hierarchy and the app key, the app key's row and the list of what it changes (as chapter 02) |
| Another app key: `node.key` does not open; member without secrets; the way back is a deleted `node.key`, enroll, approve | **shipped** - `skv-secrets.md` §Failure and recovery, "app key lost or changed on one node" (its module-K clause not used) |
| Change a node's app key as: retire the old fingerprint, new key pair, enroll, approve | **derived** - from the failure table and §Two doors, one approval; no procedure in any source |
| A master key version retires in-band; the app key stays with the box | **asserted** - `skv-secrets.md` §Why an MK when every node already has the app key, first bullet (its module-K clause not used) |
| No timing for any rotation; defaults with no sizing; no store size | **derived** from absence - `skv-secrets.md` §Config, §Tests; the scripts |
| No cadence for any rotation beyond the column key's bound | **derived** from absence in the sources read |
| The tool's help describes the rotate, retire and recover commands and a value's rotation as the chapter does | **shipped** (the tool's own words) - `logs/20261204-050027/lxc.log`, the push step's `ytctl --help`, `lxc` 99/0 (`ex/p3/15-the-tools-own-words/`); the step asserts the help runs, not the behaviour |
| Chapters 16-19 forward references | **derived** - the part's chapter list in `cap/p3/00_outline.md` and `15_outline.md` §15 |
