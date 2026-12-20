---
published: false
---

# 3.03 Master key against node key - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The three keys read as three questions: the operator on this box, which box, a current holder | **derived** - this book's framing of the comparison table in an internal note K and the marg app key, reworded for the current build per §Hierarchy and the app key H7 |
| The app key opens the node's own `node.key` and authenticates `ytctl` to its own daemon; since the store was built it answers nothing between nodes | **shipped** - an internal note H7 and "What H7 changes"; `release-notes/1.19.0.md` §Changed (the join proof without the app key) |
| The node key's fingerprint is what is approved, recorded, wrapped for and, with `peer_tls`, certified | **shipped** - an internal note B and §Built, P4 and P7 rows; an internal note K: the approved keys |
| A returning node proves membership with the master key | **shipped** - an internal note suite, proof row, and "What H7 changes" (D6 re-admission is possession plus the master-key proof); `release-notes/1.19.0.md` §Changed |
| The app key cannot be taken back in-band; a retired box keeps it; a master key version can be withdrawn and the next one not wrapped for that box | **asserted** - an internal note an MK when every node already has the app key, first bullet |
| A node with no security has no app key; master key holders are exactly the approved fingerprints | **asserted** - the same section, second bullet, quoting an internal note |
| The store refuses to run without an app key | **shipped** - an internal note-P3 row ("no app key, no master key"); `topology/34_skv_store.sh` header |
| A leaked app key plus a stolen database backup opens nothing, because the backup carries no `fs_dir` | **asserted** - an internal note an MK..., third bullet (its "arms approvals" clause dropped as stale per an internal note); §What a node holds for `pg_basebackup` |
| The master key is made on the leader by `ytctl --skv-genesis`, and the operator never handles its bytes | **shipped** - an internal note A; `release-notes/1.19.0.md` |
| Genesis refused on a follower naming the leader; made on the leader; a second genesis changes nothing | **tested** - `34_skv_store.sh` K2, K3, K4; not in the nightly yet per `topology/README.md` |
| The node key: NIST P-256 through OpenSSL, made at first start | **shipped** - an internal note node key |
| P-256 because the master key is wrapped for the same key by ECDH; Ed25519 would need an X25519 key beside it; RSA is bulky | **asserted** - an internal note node key; an internal note D1 options (b) and (c) |
| One key does ECDSA for proofs and the `peer_tls` certificate and ECDH for wraps | **shipped** - an internal note suite, node key row; §Built, P1 and P7 rows |
| `ytserv` uses OpenSSL's key types and no RSA crate | **shipped** - `release-notes/1.19.0.md` §Changed |
| No value is sealed under the node key; what is addressed to it is the wraps | **derived** - an internal note hierarchy (the node key opens only the wraps); the split carry of §Hierarchy and the app key H10 is not mentioned |
| The fingerprint is `SHA256:` plus unpadded base64 of SHA-256 over the DER SPKI | **shipped** - an internal note suite, fingerprint row; an internal note node key |
| The public half is kept as PEM beside the private key, readable, for `ytctl --skv-fingerprint` | **shipped** - an internal note a node holds (mode 0644); file name withheld |
| The `openssl` pipeline reproduces the fingerprint | **asserted** - an internal note suite, fingerprint row; no public script runs it |
| `node.key` sealed under the app key; a key file that does not open is never replaced | **shipped** - an internal note node key (already in chapter 02) |
| A live version exists in memory, in a zeroized buffer, and as wraps, one per approved node, plus the recovery wrap | **shipped** - an internal note rules (first rule), §Crypto suite, memory row, §Key hierarchy; §Built, P1 (`zeroize`) |
| One authority: the leader sequences genesis, wraps, value writes and rotations as cluster transactions; the etcd mirror is never authoritative | **shipped** - an internal note rules ("One authority") |
| Genesis writes the version, its canary, its record and the wraps for the leader and every approved node in one transaction; a minority cannot commit it; a leader dying mid-genesis leaves all or none | **shipped** - an internal note A steps 4-5, "Leader dies mid-genesis", "Split brain"; §Built, P1-P3 row |
| The 32 bytes come from the OS generator on the leader | **shipped** - an internal note A step 3 |
| The operator surface has no command that takes or prints a master key | **derived** - an internal note surface, ytctl table, read for absence |
| A leader that does not hold the cluster's version refuses genesis and says to approve it or move the leadership | **shipped** - an internal note A, "A cluster that already has secrets" |
| The handoff's five steps: offer, pending entry, operator's comparison and approval, proof and consumption, apply and check | **shipped** - an internal note B, Steps; an internal note for the SQL act (the outline's app-key MAC arming is stale) |
| Consumption requires the approval, the approved key, a verifying signature and no other node with that fingerprint | **shipped** - an internal note B, "Binding to the approved fingerprint" and "One key, one uuid"; §Built, P4 row |
| The approved fingerprint and the request's public key are recorded in one cluster transaction; a key-holding leader writes the wraps | **shipped** - an internal note row (the record and the kept key in one transaction) and §Protocol B, "The wrap backlog" |
| The node checks the wrap's authenticated data against itself and opens the canary before holding the key | **shipped** - an internal note B step 5; §Tests, Unit (wrap); unit tests in the closed tree, no public check |
| The reply carries no key material; an unconfirmed joiner receives nothing until admitted, then catches up the rows | **shipped** - an internal note B, "Delivery is the config table"; `release-notes/1.19.0.md` ("get the master key wrapped for them once approved") |
| The configuration table was chosen over a protocol on the etcd plane because it already has quorum, durability, repair and leader-only writes, and etcd has no consensus of its own | **asserted** - an internal note I had to choose (D4) and D4's reasoning |
| Every other node enrolls, is approved and holds version 1 and reads | **tested** - `34_skv_store.sh` K11; not in the nightly yet |
| The nightly runs the same road on three formed clusters: the store on, genesis on each leader, every other node approved, every node holding version 1 | **tested** - `hier/15_store.sh` S1 with `topology/skv_lib.sh` `skv_setup` / `approve_until_held`; run `20261204-080407`, suite `hier`, log `logs/20261204-080407/hier.log` read: three `OK S1` lines, eight `approved` lines, script 30/0. See `ex/p3/03-enrolled-in-the-nightly/` |
| A wrap only for a key whose fingerprint the leader recorded as approved, its bytes from the leader's record of the approved request | **shipped** - an internal note rules ("Wrap for the key we approved") and §Built, P4; no public assertion aimed at a refusal |
| One key, one uuid | **shipped** - an internal note B; already in chapter 02 |
| The backlog: one scan for every approved, kept key with no current wrap, serving genesis, approval and rotation | **shipped** - an internal note B, "The wrap backlog"; §Built, P1-P3 row |
| A leader without the key records approvals; a holder wraps only for a key its own records approve, so the request gives nothing away | **shipped** - an internal note row |
| The keyless leader enrolls with itself, a put on it is refused saying why, and once approved every node holds version 1 | **tested** - `34_skv_store.sh` K11 |
| The join gate challenges runtime joins only; cold-start roster nodes are never asked | **shipped** - an internal note |
| Enrollment is for a cold-start roster node, a node that lost its key, and a cluster that turned the store on after forming | **shipped** - an internal note doors, one approval; §Built, P4 row (D5) |
| A member without the key enrolls about every ten seconds until it holds one | **shipped** - `34_skv_store.sh` header ("every 10 s while it holds no key") |
| Enrollment shares the registry, the pending record (marked as an enrollment) and the approval; one approval covers both doors | **shipped** - an internal note doors, one approval |
| An enroll entry holds nobody out; its consumption admits nothing and records the key | **shipped** - an internal note row |
| A member without secrets says it does not hold the version and why | **tested** - `34_skv_store.sh` K1, K3 (already in chapter 02) |
| Each follower's enrollment is a pending record the operator reads, and a cluster write commits while every enrollment is pending | **tested** - `34_skv_store.sh` K11 |
| A key already recorded as approved arms its enrollment by its own proof | **shipped** - an internal note row |
| Recording the roster's fingerprints at install over SSH | **not built** - an internal note, "Not built yet" (D3's bootstrap step); nodes are approved one by one meanwhile |
| Enrollment shipped in 1.19.0 | **shipped** - `release-notes/1.19.0.md` §New: secrets and TLS |
| Enrollment in the nightly for a cluster that turned the store on after forming | **tested** - `hier/15_store.sh` S1, run `20261204-080407`, suite `hier`; that the approved entries are enrollments rather than joins is read from the fixture's order (the clusters formed by `10_up.sh`, the store turned on in `15_store.sh`), not asserted by a line |
| On disk: a directory of the node's own under `fs_dir`, 0700, owned by `ytserv`'s user; `node.key` PKCS#8 0600 sealed under the app key | **shipped** - an internal note a node holds; an internal note node key. Directory name withheld: the two documents disagree (`<fs_dir>/skv/` against `<fs_dir>/<uuid>/`) |
| A note of the approved key, from the leader's grant, kept beside the key | **shipped** - an internal note, "The restart door"; file name withheld |
| No master key and no wrap on disk outside the database | **shipped** - an internal note a node holds |
| `pg_basebackup` copies the database and not `fs_dir` | **asserted** - an internal note a node holds (as chapter 01) |
| A copied `fs_dir` holds a key sealed under an app key not in it | **asserted** - an internal note D7's reasoning ("a stolen `fs_dir` alone then opens nothing") |
| A copied `fs_dir` joining the same cluster is refused as a second uuid for one key | **shipped** - an internal note B, "One key, one uuid" |
| A restart, of one node or all, holds again from local disk and database with no network | **shipped** - an internal note, "all nodes restarted" |
| The leader restarted holds version 1 by the canary at boot | **tested** - `34_skv_store.sh` K10 |
| An approved member restarting into a live term asks to follow and is re-admitted by the proof of its approved key; no operator | **tested** - `98_skv_join.sh` section 11, in the nightly: run `20261204-080407`, suite `topology-3`, log read, both case-11 lines `OK` (script 41/0). See `ex/p3/03-readmitted-by-proof/`. Mechanism: an internal note, "The restart door"; `release-notes/1.19.0.md` |
| With the store on, the returning member also proves it holds the current master key version | **shipped** - an internal note "What H7 changes" (re-admission is possession plus the master-key proof). Corrected from **tested**: `98_skv_join.sh` runs no genesis (its header leaves the master key to another script), so section 11 checks the proof of the approved key only |
| Every grant with the gate on names the key it admitted; the member keeps it | **shipped** - an internal note, "The restart door" |
| A never-approved member comes back by itself | **shipped** - an internal note gaps, "The restart door, for unapproved keys" |
| The restart door is harmless for secrets: a node holds what its own key opens | **asserted** - an internal note paragraph |
| A paused node keeps its versions and record; on resume it is re-armed by proof with no operator; a rotation while paused wrote its wrap anyway | **shipped** - an internal note-admitted; §Built, P4 row (D6); no public script aimed at a pause |
| `ytctl --skv-retire` deletes the record, kept key, wraps and certificates, lists the key as revoked and rotates, in one transaction | **tested** - `34_skv_store.sh` K13; transaction shape from an internal note row |
| The retired node loses every later version | **tested** - K13 (no v3 held; a value put afterwards not read there) |
| The retired node loses re-admission by proof | **derived** - from the deleted record (an internal note-admission checks the recorded key) and the revocation entry (§Built, P5) |
| With `peer_tls` it loses its certificates and is refused as revoked | **shipped** - an internal note rows; detail is chapter 15's |
| It keeps every version it held and every envelope it has; the command prints the converse | **tested** - K13 ("the honest converse is printed"); statement from an internal note-admitted |
| Re-approved: fresh enrollment, approval and record, live versions only, the revocation entry removed | **tested** - K13 (approved again, holds v3; the revocation entry gone with the new approval); "live versions only" from an internal note-admitted |
| A retired box keeps its app key and no command of the store reaches it | **asserted** - an internal note an MK..., first bullet |
| On a retired box the app key opens its `node.key`, whose fingerprint is revoked, and through it no wrap written after the retirement | **derived** - from §The rules ("No chain") and the retirement transaction (§Built, P5) |
| `skv_secrets` is off by default and needs the join gate on and a synced configuration table | **shipped** - an internal note surface, Config table; `release-notes/1.19.0.md` |
| `34_skv_store.sh` is not yet in the nightly | **shipped** (as a fact about the suite) - `yt-cluster-lite/tests/topology/README.md` |
| An uncompared approval is trust on first use | **asserted** - an internal note an approval protects against (as chapter 01) |
| The design documents disagree on the key directory | **derived** - an internal note a node holds and §Module K and the marg app key against an internal note node key and §Approval and H7 |
| No source times a handoff or a wrap; the public script polls with a timeout | **derived** from absence - `34_skv_store.sh` waits in `skv_wait` and `seq` loops |
| No external review and no published test vectors for the wrap construction | **derived** from absence - an internal note suite and §Tests, Unit; no external analysis found in the sources read |
| No record of a real retirement or lost-key recovery outside the fixture | **derived** from absence in the sources read |
| A key per user or per group sealed under the master key is a recorded requirement | **not built** - an internal note: a user's or a group's private secret |
| Whether an installation gives every node its own app key | **derived** - open, as in `02_status.md`; the public `34_skv_store.sh` header gives every container one `SECRET`. Queued for the author |
| Which directory under `fs_dir` the build uses for the node's key | **derived** - open; the two design documents differ. Queued for the author |
