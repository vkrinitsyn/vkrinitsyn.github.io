---
published: false
---

# 3.04 Admission, mutual TLS and the cluster's own CA - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 30 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The gate is a configuration row, and it ships off**
   `skv = false` and `skv_approve_ttl_sec = 600` are module-C rows; only a
   runtime join is challenged (a resume from Pause, a Spare climbing through
   `register()`), cold-start roster peers are never asked and the asker's own
   `RegisterRequest.cold_start` is not trusted for an exemption; one build
   must be across the cluster before it goes on, because an older build
   records the unknown state code 7 as `Good` and counts an unconfirmed node
   in its party - `ytserv/skv.md` §§Decisions, The contract/Config,
   `ytserv/skv-secrets.md` §Config (module C).

2. **Unconfirmed: visible to everyone, counted by no one**
   `PeerState::Unconfirmed` (`PingStateCode = 7`) is outside the quorum -
   `up() = false`, no history pull (`no_history_go`), no election candidacy,
   refuses to vote, not promoted by learning a leader from a ping - and the
   leader records a pending uuid as Unconfirmed at all three recording sites
   whatever the node reports, while the serving side refuses it `history`,
   `data`, `recon`, `transfer` and `relay_fetch` - `ytserv/skv.md` §§The
   joiner, The leader, The leader's view.

3. **The node keypair is the identity, and nothing replaces it quietly**
   P-256 through OpenSSL (chosen because the master key is wrapped to the same
   key by ECDH, which Ed25519 cannot do), generated at first start at
   `<fs_dir>/<uuid>/node.key` mode 0600, PKCS#8 encrypted under the app key
   when there is one and sealed in place when one appears; a key file that
   does not open is never replaced - that would mint a new identity behind the
   operator's back - and a purged `fs_dir` means a new fingerprint to approve:
   `ytserv/skv.md` §The node key, `ytserv/skv-secrets.md` §Crypto suite,
   D1/D7.

4. **The approval is a signed row, written as SQL on the leader**
   `select yt_approve('<uuid>')` (or `ytctl --skv-approve`) writes
   `ok:<kid>:<challenge>:<expires>:<mac>:<fingerprint>` into the J row; the
   MAC is HMAC-SHA256 over a length-prefixed transcript under `mk<ver>` (HKDF
   of the master key version, so the next leader can verify) or under `local`
   (which does not outlive that leader); the `yt_join_gate` trigger hands the
   value to the leader through `yt_info('J=:')`, and the leader's in-memory
   arming - not the row - is the decision: `ytserv/skv.md` §§Phase 2/Approval,
   The J row, and `topology/98_skv_join.sh` §§5, 7, 9.

5. **Who may approve is who may write the configuration table**
   Until 1.21.7 any database role could approve a join, because
   `yt_info(text)` was open to PUBLIC, and any local OS user could through the
   0777 socket; since 1.21.7 `J!:` and `J=:` (like `e:` and `Y+:`) refuse a
   role without UPDATE on `yt_config`, and ytserv's socket serves its own OS
   user and root only by peer credentials (YT-E1935) - `yt-cluster/secrets.md`
   findings A1 and A2, `release-notes/1.21.7.md` §Who may change the cluster,
   asserted by `topology/34b_doors.sh` D1-D3.

6. **What an approval protects against, and the one thing it cannot**
   The approval binds key substitution on the way in (the fingerprint in the J
   row is the attacker's, and the out-of-band comparison against `ytctl
   --skv-fingerprint` fails), a forged `ok` (the arming is the decision), a
   stale challenge (single-use, expiring) and a wrap for an unapproved key (no
   wrap exists without a K row) - and it does not protect against an operator
   who approves without comparing, which is trust on first use and should be
   named as such: `ytserv/skv-secrets.md` §What an approval protects against.

7. **Two more doors, and the record that arms them**
   `K <uuid> = SHA256:<fp>` is the leader-only record written on a consumed
   approval, and it is what re-admission reads: an approved key restarting
   into a live term comes back by proof with no operator
   (`skv_rearm_by_proof`, the member keeping `skv.approved` beside its key),
   while `skv_enroll` is a second door whose entry holds nobody out, and a key
   never approved still self-promotes from the ping path - `ytserv/skv.md`
   §§Approval/the restart door, Module K, Known gaps; `ytserv/skv-secrets.md`
   P4, D5, D6.

8. **A proof proves a key, not a channel**
   The relay, re-derived in three steps: M forwards J's untouched request and
   the operator approves J's real fingerprint, so M learns nothing of the
   master key but holds a member's seat on its own connection until a ping
   corrects the address; and on a plaintext transport every replicated row,
   every secret name and every challenge is readable, with `x-peer` spoofable
   - `ytserv/skv-secrets.md` §§The relay (§6.6, re-derived), What a plaintext
   peer transport leaves open, and the stated limitation in
   `topology/98_skv_join.sh`'s header.

9. **The CA is a cluster secret, one per master key version**
   D16 chose a cluster CA over pinning each node's key: `@ca/<v>/cert` with
   `@ca/<v>/key` sealed under master key version v in module X, one
   certificate per approved node at `@cert/<v>/<uuid>` with CN = the uuid,
   minted at genesis, at rotation, or by the leader's backlog once `peer_tls`
   is on - so whichever node leads can open the CA key to sign, and the CA
   rotates with the master key: `ytserv/skv-secrets.md` P7 and D16, asserted
   by `topology/35_skv_mtls.sh` M2.

10. **One port, both protocols - and the three calls that stay plaintext**
    The listener sorts a TLS hello (0x16) from plaintext on the one peer port
    that ytserv gRPC, embedded etcd and rppd share; TLS 1.3, both ends
    verified against this cluster's live CAs only, `@crl/` refused, the
    dialled uuid checked, the dial naming SNI `v<n>.<uuid>.yt-cluster` and
    falling back during a rotation; the leader writes `@tls` once every member
    reported a certificate, after which plaintext peer RPCs are refused
    (YT-E1550) except `register`, `skv_enroll` and an anonymous `ping` -
    `ytserv/skv-secrets.md` P7, `ytserv/locales/en.yml` YT-E1549/E1550,
    `topology/35_skv_mtls.sh` M3-M5.

11. **Across a link the upper countersigns the lower's CA; a lite node is
    admitted by its CA alone**
    A relation is refused unless `skv`, `skv_secrets` and `peer_tls` are on in
    both clusters (H2); the lower offers its CA with a proof of its key, the
    upper holds a J row named by the lower az's uuid until `ytctl
    --skv-approve <az uuid>` there (K `ca:<az>`), and the countersigned CA
    arrives as `@cachain/<v>` while the self-signed one is never replaced; the
    lower takes only what chains to the root pinned at setup (Z
    `<upper>.root`, H8), neighbours cross-approve (H3), and a lite node names
    no az and is admitted by its CA alone, approved once by fingerprint and
    TLS from then on - `ytserv/skv-secrets.md` P7 links, H2-H4, H6, H8, H12;
    `yt-lite.md` §Its CA.

12. **What the operator reads, and the expiry nobody samples**
    `yt_info('J')` prints the gate, each pending entry with its expiry and
    fingerprint and whether it is armed, and this node's key and how it is
    kept; `yt_info('X')` prints each live version's CA key - the root a lower
    cluster pins - and `ytctl --skv-fingerprint`, `--skv-approve
    --fingerprint`, `--skv-status` and `--batch --ca-root` are the operator's
    commands; what is missing from that surface is expiry: `health.md`'s only
    certificate signal, TLS cert days-to-expiry under `health_cert_warn_days`,
    sits in the static-suitability phase and is not among the flags the
    shipped monitor samples - `ytserv/skv-secrets.md` §Operator surface,
    `ytserv/skv.md` §`yt_info('J')`, `health.md` §§1 (G11), 4 (shipped config
    list), 4.4.

13. **What was run: a gate in the suite, a transport in one lab**
    `98_skv_join.sh` and `34b_doors.sh` are in the topology suite's sequence
    (`run_a.sh` PART_3), and the join script opens with a negative control on
    the reasoning that a gate which does not gate looks identical to one that
    does, every node in that fixture being an unchallenged cold-start peer;
    `35_skv_mtls.sh` is not in the sequence - it ran green 32/0 on a four-node
    store fixture on 2026-10-13, its M10 was written on 2026-10-16 and never
    run, and no SKV suite is in the nightly: `topology/run_a.sh`,
    `topology/98_skv_join.sh` header, `topology/35_skv_mtls.sh` M1-M10,
    `ytserv/skv-secrets.md` §§Built/Tests and H12.

14. **Where the argument fails**
    Four concessions, all from the sources: ytserv still takes a caller's uuid
    from the call rather than from its certificate (`skv/tls.rs` `tls_peer` is
    asked only whether one exists), so a node whose CA this cluster
    countersigned can name a member's uuid in an `rg.Grpc` call - open, with a
    workaround and a named fix (`TODO.md`); the RFC 9266 exporter binding that
    would defeat the relay inside the proof transcript is listed Not built,
    and the fixture that would assert it is only proposed
    (`ytserv/skv-secrets.md` §Built, §Tests Fixture B); required mode keeps
    three plaintext doors and the certificate bundle behind them is MACed
    under the app key, so a leaked app key on the leader's box is not closed
    by TLS (§What `peer_tls` closes); and pillar 23's unconditional sentence
    holds only with `peer_tls` on, which needs `skv`, `skv_secrets`, a synced
    configuration table and an app key on every node - all four off by default
    (`yt/pillars.md` 23 against `ytserv/skv-secrets.md` §Config).

15. **What follows**
    Admission ends where the store begins: the K row this chapter earned is
    what chapter 05 wraps the master key for, and the CA key sealed under a
    version is what chapter 15's rotation and `--skv-retire` carry -
    certificates deleted, the key listed in `@crl/`, then a rotation in one
    transaction - `ytserv/skv-secrets.md` P5, P7, D13; `ytserv/skv.md` §Module
    K.

## What no source provides

- No price for turning it on. Nothing anywhere measures `peer_tls`: no
  handshake cost, no throughput or latency delta, no CPU figure.
  `35_skv_mtls.sh` M8 asserts only that 40 puts and 160 reads did not fail
  during a rotation under load, with no timing. A reader deciding whether to
  require TLS has the mechanism and no number.
- No certificate lifetime. No source states a node certificate's validity
  period, renewal cadence or `notAfter` policy; the only lifecycle named is
  master-key rotation and retirement. So the chapter cannot answer what
  happens to a cluster whose certificates expire while `peer_tls` is required
  and no rotation is due.
- No issuance mechanics to the byte. `skv-secrets.md` says `peer_tls` is
  "designed here as the last phase, not specified to the byte": whether the
  leader mints from the public key in the K row or from a CSR, which
  extensions and key usages the certificate carries, and what the SAN holds
  besides the SNI name, are not written down anywhere read.
- No external-PKI story. D16 (c), files from an organisation's own PKI, was
  rejected without analysis, and no source says what a shop with an existing
  internal CA does instead. This is the first question such a reader asks.
- No bootstrap at scale. D3's `--batch --bootstrap --skv` is explicitly Not
  built, so nodes are approved one at a time, and no source gives the
  operator's cost per node, a time for a ten-node bring-up, or a batch path.
- No audit record of an approval. The J row is deleted when consumed and the K
  row holds a fingerprint with no who or when; nothing in the sources records
  who approved which node at what time, which is what chapter 18 will be asked
  for.
- No clock story. Challenge expiry (`skv_approve_ttl_sec`) and certificate
  validity both depend on node clocks, and no source states a skew tolerance
  or what a partition does to either.
- No figure exists. The gate's state machine (ask, refuse, J row, arm,
  consume, grant) and the three-protocol port would each need drawing from
  scratch at step 4; no diagram is in any source.
- No approval through an interface. `ytctl` and SQL are the only approval
  paths in the sources; whether yui or `ytcluster_ui` can approve a node is
  not stated, and the approval-flow material (`etcd/approval.md`, chapter 16)
  was not read for this chapter.

## In the contract, in no source read

- The plan row's sources do not carry this chapter. `health.md` contains no
  admission, no CA and no mutual TLS: its whole contribution is one line in a
  borrowed check catalogue (G11 Security: TLS cert days-to-expiry) and the
  `health_cert_warn_days` knob in the static-suitability phase, which the
  shipped monitor does not sample. Pillar 23 is one sentence. The chapter's
  ground truth is `ytserv/skv.md` and `ytserv/skv-secrets.md` P7, neither
  named in the row; the row should be corrected rather than the chapter
  written to it.
- Pillar 23's "nodes talk over mutual TLS with certificates from the cluster's
  own CA" is stated unconditionally and is not true of a default install:
  `peer_tls`, `skv` and `skv_secrets` all default false, `skv_secrets`
  additionally requires a synced configuration table, and a cluster with no
  app key has no store to seal the CA key under. The chapter can state the
  mechanism and must refuse the pillar's mood.
- Pillar 23's second half - "rotated online, revoked with a retired node and
  recoverable with a key you keep" - is chapter 15's subject (P5,
  `--skv-retire`, `--skv-recover`, D12/D13). This chapter can only touch it
  forward; it is not this chapter's contract and the sources for it sit in
  sections this chapter does not otherwise use.
- The thesis's "an operator approves a node before it joins" holds for runtime
  joins only. Cold-start roster peers are never challenged (the gate simply
  never asks them), a key already approved is re-admitted by proof with no
  operator, and a key never approved still self-promotes from the ping path on
  restart. The sources are explicit about all three; the thesis as written is
  wider than the code.

## On the sources

Read in full or in the relevant part: yt-cluster/ytserv/skv.md (18.2 K, the
whole admission story - the one closest source and the plan does not name it);
yt-cluster/ytserv/skv-secrets.md (97.6 K; read §§Threat model, What an
approval protects against, What a plaintext peer transport leaves open, The
relay, What `peer_tls` closes, Key hierarchy, Crypto suite, Failure and
recovery, Operator surface, Config, Found on the way, Tests, Phases, Built,
Hierarchy and the app key H2-H13, D15/D16); yt-cluster/secrets.md (64 K; §§The
rule, Roots, YT Cluster, findings A1-A8, W1-W8); yt-cluster/health.md (17.3 K,
in full); vkrinitsyn.github.io/yt/pillars.md (pillar 23, and 26/29 for
context); yt-cluster/release-notes/1.21.7.md; yt-cluster/TODO.md (the link-TLS
warning block at lines 95-130); yt-cluster/yt-lite.md (§Its CA, §No az);
yt-cluster/ytserv/locales/en.yml (smcfg-peer_tls, YT-E1549, YT-E1550 - the
knob is shipped and localised); yt-cluster-lite/tests/topology/35_skv_mtls.sh (245
lines, in full), 98_skv_join.sh (header and section list), 34b_doors.sh (in
full), run_a.sh (the suite sequence). Skimmed: yt-cluster/combined-config.md
(module X/K/J scope), arch1_22.md (nothing on admission or mTLS). House style
taken from cap/p1/16-consistency-as-configuration.md and
cap/p1/13-roster-membership-rank.md; the Part 4 model is
cap/p4/01-the-glue-moved-into-the-database.md, and the Russian section
conventions ("Где довод не работает", "Что дальше") from cap/ru/p1/13 and /16.
THREE THINGS THE AUTHOR HAS TO SETTLE. (1) The two docs disagree on the join
proof: ytserv/skv.md's "Phase 1 vs Phase 2" table says `RegisterRequest.proof`
is "reserved, never read" and Protocols A/B "not built", while
ytserv/skv-secrets.md's Built table (P4, 2026-10-12/13) says proof of
possession is carried in that field and checked (`skv_proof_holds`), and
skv.md's own restart-door paragraph relies on `skv_rearm_by_proof`. One row is
stale; the chapter cannot state the proof's status until it is said which. (2)
Part 1 chapter 13 already has a section "Unconfirmed, and the operator's part"
covering the J row, the Unconfirmed state, the operator's decision and the
Jepsen finding 11 rationale; this chapter must go under it (challenge,
fingerprint, MAC, kid, the trigger, the doors) and not restate it, which is
where the overlap trim in the size projection comes from. (3) Test status
splits in a way the chapter must state rather than blur: the admission gate
(98_skv_join.sh) and the approval doors (34b_doors.sh) are in the topology
suite's regular sequence, while the mutual-TLS script (35_skv_mtls.sh) is not
in any sequence - 32/0 once on a four-node store fixture on 2026-10-13, M10
written three days later and never run, and hier/80_skv_link_tls.sh 30/0 but
rewritten 2026-10-16 and recorded as not run since. So admission is tested and
the transport is tested-once; neither is in the nightly.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Шлюз - это строка конфигурации, и поставляется он выключенным
2. Неподтверждённый: его видят все, не считает никто
3. Ключевая пара узла - это и есть личность, и втихую её ничто не заменит
4. Одобрение - подписанная строка, которую пишут SQL-запросом на лидере
5. Одобряет тот, кому разрешено писать в таблицу конфигурации
6. От чего защищает одобрение и от чего защитить не может
7. Ещё две двери и запись, которая их открывает
8. Доказательство подтверждает ключ, а не канал
9. CA кластера - это секрет кластера, по одному на версию мастер-ключа
10. Один порт, оба протокола - и три вызова, которые остаются открытыми
11. Через связь: верхний кластер подписывает CA нижнего, а lite-узел входит по
    одному своему CA
12. Что читает оператор - и срок годности сертификата, который никто не
    измеряет
13. Что прогнано: шлюз - в наборе тестов, транспорт - в одной лаборатории
14. Где довод не работает
15. Что дальше
