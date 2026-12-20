---
published: false
---

# 3.04 Admission, mutual TLS and the cluster's own CA - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The gate is the cluster setting `skv`, default `false`; with it off joins are unchanged | **shipped** - an internal note contract, Config; internal code smcfg-skv |
| A pending challenge lives 600 seconds by default (setting `skv_approve_ttl_sec`, named in words in prose) | **shipped** - an internal note contract, Config; `en.yml` smcfg-skv_approve_ttl_sec |
| Only runtime joins are challenged: a resume from pause, a spare asking to become a follower | **shipped** - an internal note, "Who is challenged" |
| Cold-start roster peers are never asked; the asker's own cold-start flag is not trusted | **shipped** - an internal note, "Who is not" |
| A roster node that misses the cold start and climbs from spare is challenged | **shipped** - an internal note gaps |
| Run one build across the cluster before turning the gate on; an older build counts an unconfirmed node as healthy | **asserted** - an internal note contract, Config (the operator's rule) |
| Gate off: a paused node resumes unchallenged, no pending row; gate on: a runtime join is refused and says why | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` sections 1 and 2; nightly run `20261204-080407`, suite `topology-3`, as recorded in `01_status.md` |
| With the gate on a resuming node goes to Unconfirmed before it asks; a refusal keeps it there; it asks every 10 s | **shipped** - an internal note joiner |
| Unconfirmed: outside the quorum, no history pull, no candidacy, refuses to vote, not promoted by a ping | **shipped** - an internal note joiner |
| The leader records a pending uuid as Unconfirmed at every recording site whatever it reports | **shipped** - an internal note leader, "The leader's view" |
| Unconfirmed excluded wherever Paused is: apply set, commit count, deputies, name service, server-function roster, repair votes | **shipped** - an internal note leader's view |
| The serving side refuses an unconfirmed caller history, data, repair, transfer and relayed fetch | **shipped** - an internal note leader's view |
| The held node reaches neither follower nor spare, because a spare receives replication | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` section 2 |
| Part 1 chapter 13 introduced the Unconfirmed state | **derived** - `cap/p1/13-roster-membership-rank.md` §Unconfirmed, and the operator's part |
| The public half of the node key travels in every join request; the pending entry names `SHA256:` and the fingerprint | **shipped** - an internal note node key |
| The pending entry names the offered key | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` sections 3b and 9 ("the row names SHA256:..., not '-'") |
| A joiner of an older build offers no key: a dash, flagged by the tool; an approval admits a uuid and records no key; it cannot be wrapped for | **shipped** - an internal note gaps; `yt-cluster-lite/tests/topology/98_skv_join.sh` section 3b ("it cannot receive the master key") |
| A wiped `fs_dir` is a new key and fingerprint; nothing of the old approval applies | **derived** - an internal note node key (a purge means a new fingerprint) and §Approval (re-admission checks the recorded key) |
| A node back with a new key while TLS is required is approved again before it gets a certificate | **shipped** - an internal note; `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M10 (written, not run) |
| `yt_approve` does two steps: the leader signs, the row is written | **shipped** - an internal note; `release-notes/1.19.0.md` |
| The signature is HMAC-SHA256 over a length-prefixed transcript of a domain label, key id, challenge, expiry, uuid and fingerprint; the key never leaves memory | **shipped** - an internal note 1 |
| Key id under the master key: HKDF of the version, verifiable by the next leader; without one, the leader's process key, not outliving that leader | **shipped** - an internal note 1 |
| The trigger refuses a non-local connection, hands the value to the leader, refuses the write unless armed; the leader's refusal reasons; a refusal changes nothing | **shipped** - an internal note step 2 and §`yt_info('J:<uuid>')`; trigger name withheld |
| The next ask within 10 s is consumed; the age check decides; the fingerprint is recorded; a grant ends the approval | **shipped** - an internal note leader, step 3 |
| The approve command shows uuid, fingerprint and expiry and asks, then runs the same SQL | **shipped** - an internal note |
| The approve command refuses to sign when the trigger is missing | **shipped** - `release-notes/1.19.0.md` §Changed |
| The arming is the decision and the row is the record; nothing reads the row to admit | **shipped** - an internal note |
| With a synced table the rows replicate in one cluster transaction; a new leader adopts them: pending keeps its challenge, a master-key approval stays armed, a process-key approval returns to pending | **shipped** - an internal note J row and §Approval, "A leader change"; `release-notes/1.19.0.md`. The process-key half **tested** - `98_skv_join.sh` section 12 (the next leader holds the entry with its challenge and expiry, not armed; approved again; admitted, challenge unchanged); nightly run `20261204-080407`. The master-key half has no public test: that fixture runs no genesis |
| Without a synced table the rows stay on the leader and go when it stops leading | **shipped** - an internal note J row |
| The challenge is 32 random bytes, stable across retries until expiry; the sweep removes an expired entry within seconds | **shipped** - an internal note leader step 2 and §The J row (sweep every 5 s) |
| A rotating challenge would change faster than an operator could type | **asserted** - `yt-cluster-lite/tests/topology/98_skv_join.sh` section 4 comment |
| 32-byte challenge, stable across retries, unarmed approval refused, follower cannot store an approval, hand-written approval admits nothing, approve refused on a follower, a one-bit-changed signature refused, SQL approval admits within 120 s, row gone, fingerprint recorded; across a leader change the entry kept with its challenge, the process-key approval not armed and given again | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` sections 3 to 9 and 12; in the nightly as above. Corrected at step 3: the prose had "the sweep" (section 8 writes a pending row and says it does not time the sweep - **shipped**) and "an approval made on one leader honoured by the next" (section 12, on a fixture with no master key, asserts the approval is not armed under the next leader and is given again) |
| Who may approve is who may write the configuration table on the leader over a local connection | **shipped** - an internal note, "Who may approve" |
| The sign and arm calls, and the leadership and repair calls, check `UPDATE` on `yt_config` | **tested** - `yt-cluster-lite/tests/topology/34b_doors.sh` D1 to D3; nightly as recorded in `01_status.md` |
| `ytserv`'s socket answers its own OS user and root only | **shipped** - an internal note; unit test in the closed tree per `34b_doors.sh` header |
| One approval is enough; dual control was considered and not adopted | **asserted** - as chapter 01 (`01_status.md`); not restated with its source here |
| Where each of the four protections is enforced: fingerprint in the entry and the signature, arming, single-use expiring challenge, the leader's record | **shipped** - an internal note an approval protects against (reworded for the SQL approval per an internal note) and §The rules |
| An approval without comparing is trust on first use, the design's own words | **asserted** - an internal note an approval protects against |
| The tool's fingerprint command prints uuid and fingerprint on the joining box | **shipped** - an internal note surface, ytctl table |
| The approve command given the expected fingerprint refuses when the entry names another key | **shipped** - an internal note surface (built 2026-10-16); `release-notes/1.19.0.md` ("checks the key"). The refusal **tested** on the cross-cluster path - `yt-cluster-lite/tests/hier/15_store.sh` S4 ("an approval of east naming west's key is refused"); nightly run `20261204-080407`, suite `hier`, 30/0. The lite path's test, no run cited |
| What carries the fingerprint out of band is outside the design | **derived** from absence in an internal note and an internal note |
| The approved-key record: uuid to `SHA256:` fingerprint, a cluster transaction, replicated when synced, leader-only by insert, update or delete | **shipped** - an internal note K |
| With the store on the request's public key is kept beside the record | **shipped** - an internal note |
| The record carries the fingerprint the pending row showed; a follower cannot rewrite it | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` sections 8b and 9 |
| Restart door: an approved member restarting into a live term stays a spare and is re-admitted by proof (possession, record, master-key proof with the store); no operator | **shipped** - an internal note, "The restart door"; `release-notes/1.19.0.md` |
| Every grant with the gate on names the admitted key; the member keeps it beside its key | **shipped** - an internal note, "The restart door" |
| Re-admission by proof is a setting, on by default | **shipped** - an internal note; `en.yml` smcfg-skv_rejoin_by_proof |
| The restart door works without an operator | **tested** - `yt-cluster-lite/tests/topology/98_skv_join.sh` section 11; in the nightly |
| Enrollment shares the registry and the approval; one approval covers both doors | **shipped** - an internal note doors, one approval (as chapter 03) |
| A never-approved member comes back by itself from the ping path; with `peer_tls` its certificate proves it | **shipped** - an internal note gaps, "The restart door, for unapproved keys" |
| A certificate is issued only for an approved key | **shipped** - an internal note ("a certificate per approved node") |
| The proof: ECDSA by the node key over a transcript naming challenge, uuid, fingerprint, leader and cluster; a re-admission adds an HMAC under a key derived from the master key | **shipped** - an internal note suite, proof row; §Hierarchy and the app key, "What H7 changes". Note: an internal note 1 vs Phase 2 says the proof field is never read - stale against §Built P4 and the restart door |
| The app key plays no part in the proof | **shipped** - `release-notes/1.19.0.md` §Changed |
| A proof shows possession, not the connection | **asserted** - an internal note relay (steps not reproduced); `yt-cluster-lite/tests/topology/98_skv_join.sh` header, "Known limitation" |
| Mutual TLS closes that because the session needs the private key | **asserted** - an internal note `peer_tls` closes |
| The TLS exporter in the proof transcript | **not built** - an internal note, "Not built yet" |
| A CA per master key version, self-signed P-256 naming cluster and version, its key an envelope under that version | **shipped** - an internal note; internal code `make_ca` |
| A certificate per approved node per version, issued for the approved public key from the leader's record, no request; CN and DNS name the uuid; signing key usage; client and server use | **shipped** - internal code `issue` (closed code); an internal note for CN = uuid |
| Certificates made at genesis, rotation, or by the backlog once `peer_tls` is on | **shipped** - an internal note |
| `peer_tls` needs `skv`, `skv_secrets`, a synced configuration table and an app key; all off or absent by default | **shipped** - an internal note (skv_secrets requires skv and a synced table), §Built P1-P3 (no app key, no master key), P7 (CA key under the master key) |
| TLS off until asked; CA of v1, key sealed under v1, one certificate per node, each takes its own; rotation brings CA v2, both run, v1 CA and certificates retired | **tested** - `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M1, M2, M8; not in the nightly per `topology/README.md`; recorded 32/0 on 2026-10-13 in an internal note |
| The hier suite turns `peer_tls` on in its three clusters; every node holds its certificate of version 1 | **tested** - `yt-cluster-lite/tests/hier/15_store.sh` S2; nightly run `20261204-080407`, suite `hier`, `logs/20261204-080407/hier.log` (30/0) |
| gRPC, embedded etcd and the server-function runtime share one peer port; the listener tells a TLS hello from plaintext | **shipped** - an internal note `peer_tls` closes and §Built, P7 |
| TLS 1.3; live CAs only; revoked keys refused; the dialled uuid checked | **shipped** - an internal note; `release-notes/1.19.0.md` |
| A dial names version and uuid, offers the newest certificate, falls back to the older, last tries each version naming none | **shipped** - an internal note; `release-notes/1.20.12.md` §Fixed |
| Before required, members speak TLS as soon as each has a certificate; the port takes both | **shipped** - `yt-cluster-lite/tests/topology/35_skv_mtls.sh` header |
| Required once every member reported a certificate; plaintext refused with an error naming the path; join, enrollment and anonymous ping stay open | **shipped** - an internal note; `en.yml` YT-E1550; **tested** `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M3, M5 |
| All or nothing across the cluster; off drops the requirement and the certificates | **shipped** - `en.yml` smcfg-peer_tls; **tested** `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M9 |
| A bundle is taken only when its CA matches the pinned fingerprint or chains to it; with no pin it is not taken | **shipped** - an internal note H12; `en.yml` smcfg-skv_ca_root. Its e2e `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M10 is written and has not run |
| Certificate on the wire names the uuid and the CA of v1; certless client refused; writes over TLS; cold start with TLS required; rotation under load without failure | **tested** - `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M4, M6, M7, M8 |
| In the nightly every hier cluster reaches required TLS, links included; a plaintext peer call across a link is refused | **tested** - `yt-cluster-lite/tests/hier/15_store.sh` S6, `hier/80_skv_link_tls.sh` H7; nightly run `20261204-080407`, suite `hier` (30/0 and 15/0) |
| A link refused unless `skv_secrets` and `peer_tls` are on in both | **shipped** - as chapters 01 and 02; an internal note H2 |
| The lower offers its CA with a proof; the upper holds a pending entry named by the lower zone's uuid; the same approval, given the CA fingerprint; another key refused; the record names the zone's CA | **shipped** - an internal note links; H6; `release-notes/1.19.0.md`. **Tested** in the nightly: the upper leader holds both lower CAs for approval, a lower's sign-in refused until approved, an approval naming the other lower's key refused, both approved, the upper recording `K ca:<az>` - `yt-cluster-lite/tests/hier/15_store.sh` S3 to S5; nightly run `20261204-080407`, suite `hier`. The proof of the CA's key is not a separate assertion |
| The upper answers with the countersigned CA and its live roots, each cross-signed by the previous; the lower takes only what chains to its pinned root | **shipped** - an internal note links; H8. **Tested** in the nightly: each lower's CA countersigned and the upper's root held on every node, the root pinned (`Z top.root`) - `hier/15_store.sh` S3, S5; nightly run `20261204-080407`, suite `hier`. That a lower refuses what does not chain to its pin has no assertion |
| The countersigned CA is a row of its own and never replaces the self-signed one | **shipped** - an internal note links |
| Each sign-in proves its key over the last handed challenge, once | **shipped** - an internal note H4 |
| Lower rotation countersigned by continuity; old lower key revoked on the upper; upper retires its old version only once every lower is re-signed | **tested** - `yt-cluster-lite/tests/hier/80_skv_link_tls.sh` H8, H9; nightly run `20261204-080407`, suite `hier`, 15/0. Mechanism **shipped** - an internal note links; `release-notes/1.19.0.md` |
| Neighbours cross-approve; a neighbour chaining to a shared upper root needs no approval | **shipped** - an internal note H3. The shared-upper case **tested** - `hier/15_store.sh` S5 (no approval request for the neighbour; each signs in to it); nightly run `20261204-080407`, suite `hier`. Neighbours with no common upper are not in the fixture |
| The link commands turn on the gate, store and transport, run genesis, print the other side's approval | **shipped** - an internal note H6. The printed root and approval lines **tested** - `hier/15_store.sh` S3, S5; nightly run `20261204-080407`, suite `hier` (that fixture turns the store and the transport on before the link commands) |
| Lite node: no zone, no roster; CA made at first start; root pinned in settings; CA offered with a proof at each sign-in; approved once by fingerprint; TLS 1.3; restart needs no approval; signs in each minute, admitted five minutes at a time | **shipped** - an internal note ("No az", "Its CA") and §2; public `yt-cluster-lite/tests/hier/85_lite.sh` L2-L5, L8, no run cited |
| The hier suite's setup and link scripts run in the nightly and passed in run `20261204-080407`, 30 and 15 checks, on nodes with app keys of their own; the lite script is outside the hier sequence, no run cited | **tested** - `logs/20261204-080407/hier.log` (`15_store.sh` 30/0, `80_skv_link_tls.sh` 15/0, `hier: 111 passed, 0 failed`), as recorded in `19_status.md`; `hier/run_all.sh` for the sequence. Corrected at step 3: the row was **derived** "no run cited" from the design's own record |
| The gate's view: on/off and count, node fingerprint and key-file state, one row per pending entry, the joiner's last challenge | **shipped** - an internal note §`yt_info('J:<uuid>')` and `yt_info('J')` |
| A one-uuid check answers ok only on the leader for a pending, unexpired, armed entry, else a reason | **shipped** - an internal note §`yt_info('J:<uuid>')` |
| The store's view prints each live version's CA fingerprint, the root to pin | **shipped** - an internal note surface, `yt_info` X, H8 |
| The status command prints both views | **shipped** - an internal note surface, ytctl table |
| The join and privilege tests are in the topology suite's third part and passed in the nightly of 2026-12-04 | **tested** - `topology/run_a.sh` PART_3; run `20261204-080407`, suite `topology-3`, as recorded in `01_status.md` (not re-read here) |
| The join test's negative control and its reasoning | **asserted** - `yt-cluster-lite/tests/topology/98_skv_join.sh` header, "The failure this exists to catch" |
| The mutual-TLS script ran green once, 32/0, on a four-node store fixture on 2026-10-13; M10 written later, not run; the script is not in any sequence | **derived** - an internal note; `yt-cluster-lite/tests/topology/35_skv_mtls.sh` header; `topology/run_a.sh`; `topology/README.md` |
| Cryptographic unit tests are in the closed tree | **shipped** - an internal note; §Built, Tests |
| The contract is wider than the code: cold start, restart by proof, unapproved keys from the ping path | **derived** - from an internal note gaps |
| The pillar's sentence holds only with `peer_tls` on | **derived** - `yt/pillars.md` 23 against an internal note |
| No price for `peer_tls`: no handshake, throughput, latency or CPU figure; M8 times nothing | **derived** from absence - `yt-cluster-lite/tests/topology/35_skv_mtls.sh` M8; no benchmark in `yt-cluster-lite/tests` with it on |
| The design leaves the transport unspecified at the byte level | **asserted** - an internal note |
| No source says what a shop with its own PKI does | **derived** from absence |
| Approval one node at a time; the install step that records fingerprints is not built | **not built** - an internal note, "Not built yet" (as chapter 03) |
| Chapter 15: retirement deletes certificates and lists the key as revoked with the rotation in one transaction | **shipped** - an internal note (as chapter 03; detail is chapter 15's) |
