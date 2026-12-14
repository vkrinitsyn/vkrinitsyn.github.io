---
published: false
---

# 3.03 Master key against node key - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **Three keys, and the question each one answers**
   Settles the vocabulary before any mechanism: app key, node key, master key
   laid out by scope / who makes it / how it reaches a node / revocable / what
   it protects - the D8 table in `yt-cluster/ytserv/skv-secrets.md` §"Module K
   and the marg app key", with the link-by-link hierarchy diagram from its
   §"Key hierarchy" (app key unlocks `node.key` at rest and keys the approval
   HMAC; node key opens the wrap; MK seals the envelope; values) and the roots
   row from `yt-cluster/secrets.md` §Roots. Chapter 02 owns the compromise
   costs; this section only fixes the three names.

2. **Why a master key at all, when every node already holds the app key**
   The chapter's first half of the contract, answered in three sentences the
   sources state outright: the app key cannot be taken back (it is in every
   box's `ytserv.env`, a retired box keeps it forever), the app key is
   optional (`topology.md`: no security means no app key at all, so MK holders
   are exactly the approved fingerprints with or without one), and the app key
   is the operator's authority because it arms approvals - so a leaked app key
   plus a stolen database backup opens nothing. `skv-secrets.md` §"Why an MK
   when every node already has the app key", plus decision H7 in its
   §"Hierarchy and the app key": the app key is a local instance key, the
   cluster key is the master key.

3. **The node key is an identity, not a key store**
   What the node key is for and why it is the shape it is: NIST P-256 through
   OpenSSL chosen because Protocol B wraps the master key for this same key by
   ECDH - Ed25519 cannot, RSA is bulky (`yt-cluster/ytserv/skv.md` §"The node
   key"; D1 in `skv-secrets.md` §"Open decisions", decided 2026-10-11);
   generated at first start, PKCS#8 0600, encrypted under the app key when
   ytserv has one and plain PKCS#8 only when it has none; the fingerprint
   `SHA256:<unpadded base64 of sha256(SPKI DER))>` an operator reproduces with
   two `openssl` commands (`skv-secrets.md` §"Crypto suite"); and the rule
   that a key file which does not open is **never** replaced, because that
   would mint a new identity behind the operator's back (`skv.md`).

4. **The master key exists in two places only: memory, and a wrap**
   The six rules the whole subsystem is built to keep, quoted from
   `skv-secrets.md` §"The rules" and §"Key versions": never on disk in
   plaintext, never in SQL, never in a log, never plaintext in the etcd vault;
   one authority (the ytserv leader sequences genesis, every write and every
   wrap as cluster transactions on the config table, etcds only mirrors); **no
   chain** - `MK_(n+1)` is never encrypted under `MK_n`, so a node holding
   `MK_n` and every config row still cannot derive the next; every read works
   through a rotation because envelopes name their version; fail at boot, not
   at first read, via the per-version canary row; and off unless configured
   (`skv_secrets = false` by default, nothing runs, no key generated).

5. **How a node gets it: a wrap in a replicated row**
   The second half of the contract, mechanism-first: the X row
   `@wrap/<n>/<uuid>`, format `v1 ‖ ver ‖ eph_pub ‖ ct ‖ tag` with `shared =
   ECDH(eph, pub_node)`, `k = HKDF-SHA256`, `AES-256-GCM` at nonce 0 (safe
   only because the ephemeral key is fresh per wrap), and the AAD carrying
   cluster uuid, node uuid, fingerprint and version - which is what lets the
   receiving node check the wrap against its own key before it trusts the MK
   it opened. Delivery is the config table, not the RPC response: an
   Unconfirmed joiner receives nothing until admitted, then catches up the
   rows like any other, and the grant's `reason` only says where the wrap is.
   `skv-secrets.md` §"Crypto suite" and §"Protocol B - handoff" steps 4-5.

6. **Wrap for the key we approved, not the key we found**
   The one design decision that makes the handoff worth anything: a wrap is
   made only for a public key whose fingerprint is in that node's K row, and
   that key comes from the leader's own record of the approved request (X
   `@pub/<uuid>`), never from the KV plane - because a key read from a
   plaintext, spoofable plane is the exposure being defended against (D3 in
   `skv-secrets.md` §"Where I had to choose"). With it: one key, one uuid (an
   entry whose fingerprint is already another uuid's K row is refused - an
   `fs_dir` copied between boxes); the wrap backlog `skv_wrap_backlog` as the
   re-derived `skv_share_master`, which serves genesis, approval and rotation
   alike; and a leader that holds no MK still records the approval and asks a
   holder to wrap (`skv_wrap` peer RPC - the holder wraps only for keys its
   own rows approve, so the answer gives nothing away) - §"Built" P4.

7. **Two doors, one approval: join and enroll**
   Why a cluster needs a second door at all and what it changes:
   `register(add)` is the runtime join (resume from pause, a Spare climbing)
   and `skv_enroll` is for a member that holds no MK - a cold-start roster
   node never challenged, a node that lost its key, a cluster that turned
   `skv_secrets` on after it formed. Both use the same leader `Registry`, the
   same J row and the same `ytctl --skv-approve`, and one approval of one uuid
   covers both; an enroll entry holds nobody out of the cluster and its
   consumption admits nothing, it only records the key. `skv-secrets.md` §"Two
   doors, one approval" and §"Built" P4 (D5). The approval act itself - who
   may sign it, and the MAC under `mk<ver>` or `local` - is chapter 04's; this
   section only establishes that a node without the master key is a full
   member without secrets.

8. **What a node keeps on disk, and what never leaves the database**
   The on-disk inventory and the reasoning behind its shortness: directory
   0700 owned by ytserv's user, `node.key` 0600 (sealed under the app key when
   there is one), `node.pub` 0644 for `--skv-fingerprint`, `run/` 0700 holding
   transient 0600 files for external consumers, `peers/` for TLS anchors, and
   every live MK in zeroized memory only. No MK and no wrap on disk outside
   the database, because the wrap rows are already durable in the config table
   and every extra copy is one more place to leak - with the consequence the
   sources draw explicitly: `pg_basebackup` copies the database and not
   `fs_dir`, so a clone arrives with ciphertext and no key. `skv-secrets.md`
   §"What a node holds"; the `node.key` row of `secrets.md` §"YT Cluster".

9. **A restart needs nothing from the network**
   The restart matrix as an operator's decision table, from `skv-secrets.md`
   §Restart: read `node.key` (opening it with the app key when encrypted),
   open every `@wrap/<v>/<self>` from the **local** config table, check each
   canary, hold the MKs - no peer, no leader, no quorum. Then the four failure
   rows and the exact thing each one says: a canary that does not open is a
   startup error naming the version and the node runs as a member without
   secrets; an encrypted `node.key` with no app key says so at startup; a
   missing `node.key` means a new keypair whose fingerprint is not the K row,
   so enroll and be approved again; a K row with the `@keyver` wrap missing
   holds older versions only and fails newer reads by name ("X row
   @wrap/4/<uuid> is missing here") until the leader's backlog rewrites it.
   Cross-checked by `yt-cluster-lite/tests/topology/34_skv_store.sh` K10 (the
   leader restarted holds v1 again, by the canary, at boot).

10. **Paused keeps its key; retired loses the next one, not the last one**
    The third part of the contract, and the chapter's sharpest sentence, taken
    verbatim in substance from `skv-secrets.md` §"Paused, retired,
    re-admitted": a pause is maintenance - the node keeps its MK, stays
    K-listed, is re-admitted by proof with no operator (D6), and a rotation
    that happened while it was paused wrote its new wrap anyway; `ytctl
    --skv-retire <uuid>` deletes `K <uuid>`, `@pub/<uuid>` and
    `@wrap/*/<uuid>`, lists the key in `@crl/` and rotates (one transaction,
    §"Built" P5), so the new version is wrapped for nobody it excluded - and
    then **the honest converse**, which the command itself prints: the retired
    node still opens every envelope it already has, of every version it held.
    Rotation protects values written later; to protect the old ones, change
    the values. Asserted end to end in `topology/34_skv_store.sh` K13,
    including "the honest converse is printed" and re-approval getting v3
    only.

11. **What retirement cannot take back: the app key and module K**
    The gap the retirement story leaves, stated as a finding rather than
    smoothed over: A3 in `yt-cluster/secrets.md` §Findings - module K is a
    second store under the app key beside the X store under the master key
    (the LLM key, certificate and CA, the ClickHouse password and its cluster
    secret); the app key cannot be taken back, so a retired node opens every K
    row for good and no rotation ends that, and the only workaround is to
    change the values themselves when a node leaves. With the planned
    narrowing the sources already describe: a C row naming a K row may later
    name a secret instead (`llm_key = skv:llm_key`), after which the app key's
    job shrinks to approvals and `node.key` - `skv-secrets.md` §"Module K and
    the marg app key", marked explicitly **later, not v1**.

12. **Status: built, tested, and not in the nightly**
    R4 for the whole chapter, from `skv-secrets.md` §"Built" and its header:
    P0-P7 and link TLS built on branch `skv`, merged into the main trees
    2026-10-13, all sixteen decisions D1-D16 taken by the owner on 2026-10-11;
    57 unit tests (`cargo test skv`); e2e
    `yt-cluster-lite/tests/topology/34_skv_store.sh`, `35_skv_mtls.sh`,
    `36_skv_rppd.sh` green on a 4-node fixture 2026-10-13 at 63/0, 32/0 and
    8/0, and `hier/80_skv_link_tls.sh` at 30/0. Against that: no SKV suite is
    in the nightly (checked - `yt-cluster-lite/tests/nightly/` names none of these
    scripts), the proposed `yt-cluster-lite/tests/skv/` fixture B `yxskv` was never
    created and the scripts live in `topology/` instead, and D3's `--batch
    --bootstrap --skv` is **not built**, so nodes are approved one by one.

13. **Where the argument fails**
    Four concessions the sources themselves supply. W1 (`secrets.md`): the app
    key is `SHA3-256(SECRET)` with no salt and no slow KDF, so a short
    `SECRET` is guessed offline from any K row - the master key's independence
    is only as good as the root that seals `node.key`. W4: with no app key the
    node key sits plain on disk, by design (no security, no app key). The H7
    claim that no app key crosses nodes sits beside `skv-secrets.md` §"Today
    in the tree", which says the app key is "the same on every node, because K
    rows replicate and must open everywhere" - and beside the admission that
    the topology fixture still shares one `YX_SECRET` (a standing TODO), so
    only `hier/80` exercises per-node app keys. And `skv_secrets` defaults to
    `false`: for a flat cluster none of this runs (H1), which means the
    chapter's whole mechanism is optional for most of the installs Part 1
    described.

14. **What follows**
    Hands off the three things deliberately not settled here: chapter 04 takes
    the approval act, the cluster CA and mutual TLS (the certificate per
    approved node, `@ca/<v>` and `@cert/<v>/<uuid>`, made from the node key);
    chapter 05 takes the `/secret/` mirror in etcds and why nothing there is
    ever authoritative; chapter 15 takes rotation, revocation and recovery in
    full - the re-seal pass, the two-versions-live rule and `--skv-recover`.
    Named from `skv-secrets.md` §§Rotation, "Failure and recovery", "Built"
    P7, and forward to chapter 13: the per-user and per-group key in
    `secrets.md` §"Upcoming: a user's or a group's private secret" is this
    chapter's wrap shape reused one level down, and is a requirement, not a
    build.

## What no source provides

- No measured number anywhere for the handoff. `topology/34_skv_store.sh`
  waits in `seq 1 15` loops with `sleep 2`, which is a timeout, not a
  measurement - so the book cannot say how long it takes from `--skv-approve`
  to `mk v1 held`, nor give any wrap/unwrap or re-seal rate. Part 1's habit of
  pricing every mechanism has nothing to price here.
- No operational history. Nothing in the sources records a real retirement, a
  real lost-key recovery or a real split-brain canary failure in an operated
  cluster; every claim about consequences is design plus one e2e assertion.
  There are also no public hierarchy installs at all (H2: "No public installs
  yet - a clean rebuild, no migration").
- No third-party cryptographic review. The nonce-0-per-fresh-ephemeral-key
  choice, the AAD construction and the `HKDF` salt/info split are argued only
  in `skv-secrets.md` §"Crypto suite", which is itself labelled a proposal
  pending D1. No external analysis, no test vectors published outside the unit
  tests.
- The two authoritative docs disagree on where the node key lives:
  `skv-secrets.md` §"What a node holds" says `<fs_dir>/skv/node.key`, while
  `skv.md` §"The node key" and `secrets.md` §"YT Cluster" both say
  `<fs_dir>/<uuid>/node.key`. Nothing dates one over the other, so the chapter
  must either pick the built path and say which doc is stale, or ask the
  author.
- No figure source. The hierarchy is ASCII and the Protocol B handoff is an
  ASCII ladder; both would have to be redrawn for the book, and there is no
  existing diagram of the wrap format or the restart decision table to work
  from.
- Nothing states what happens between "structurally rejected" and "canary
  fails" - a wrap row that is well-formed, opens under the right key, but
  whose AAD names another fingerprint is covered by the unit tests, while a
  corrupted-but-valid-length envelope on one node only is not described as an
  operator-visible state anywhere.

## In the contract, in no source read

- The plan row's named sources are not the chapter's ground truth.
  `secrets.md` carries the three-key summary table and findings A3/W1/W4, but
  says of the mechanism itself only "the master key's chain from
  ytserv/skv-secrets.md"; pillar 23 is one sentence. The chapter cannot be
  written from the row as written - it needs
  `yt-cluster/ytserv/skv-secrets.md` (97 K) and `yt-cluster/ytserv/skv.md` (18
  K), which the row does not name. Recommend the row's source list be
  corrected rather than the chapter widened.
- "What a retired node loses" is not supported as a loss of access to data it
  already held. Every source says the opposite and says it deliberately: the
  retired node still opens every envelope of every version it held, and `ytctl
  --skv-retire` prints exactly that. The chapter delivers the contract by
  inverting it - what retirement takes is the *next* version - and no source
  supports any stronger claim.
- The app key cannot be described as per-node without contradicting a source.
  H7 (2026-10-13) decided it is "a local instance key only", but
  `skv-secrets.md` §"Today in the tree" still says it is "the same on every
  node, because K rows replicate and must open everywhere", `secrets.md` A3
  (2026-11-26, later) treats it as cluster-wide, and the topology fixture
  still shares one `SECRET`. The chapter can state the decision and the
  surviving coupling; it cannot state that the app key is per node in
  practice.
- Pillar 23's "rotated online, revoked with a retired node and recoverable
  with a key you keep" is supported but belongs to chapter 15. For this
  chapter the rotation and recovery mechanisms can only be named, not
  delivered - projecting them here would take the chapter past its contract
  and duplicate 15.
- Nothing supports a claim that the operator ever needs to handle the master
  key. D2 settled that genesis is one deliberate operator act on the leader
  and rejected (c) "ytctl makes the MK offline and installs it" precisely
  because that "makes the MK an out-of-band secret like the app key, which is
  what it exists not to be" - so any phrasing where an operator holds or
  transports the MK is unsupported, recovery key aside.

## On the sources

Read in full or in the relevant part: cap/PLAN.md §4 Part 3 (the row for 03
and the part's verbatim outline and status warning), cap/p3/00-part.md,
cap/p3/03-master-key-against-node-key.md and 03_status.md (both stubs), the
neighbouring stubs 02, 04 and 15 to fix the boundaries, yt-cluster/secrets.md
(64 K - §§The rule, Roots, YT Cluster, yui, etcds, signon, Findings
V1-V6/A1-A8/W1-W8, Possible fixes F1-F5, "Upcoming: a user's or a group's
private secret"), yt-cluster/ytserv/skv-secrets.md (97 K - header/status,
"Where this comes from", "Where I had to choose", Scope, The rules, Today in
the tree, Threat model assets, Key hierarchy, "Why an MK...", Key versions,
Crypto suite, Protocol A, Protocol B, What a node holds, Restart, "Paused,
retired, re-admitted", "Module K and the marg app key", "Failure and
recovery", Operator surface, "Found on the way", Tests, Phases, Built,
"Hierarchy and the app key" H1-H13, Open decisions D1-D3),
yt-cluster/ytserv/skv.md (18 K - "The node key", Approval, "Module K: the
approved keys", "Phase 1 vs Phase 2", "Known gaps"),
yt-cluster-lite/tests/topology/34_skv_store.sh (header K1-K15 plus the K1-K3
assertion code), vkrinitsyn.github.io/yt/pillars.md pillar 23. Style models
read: cap/p1/16-consistency-as-configuration.md (and its Russian mirror, which
fixes «Где довод не работает» and «Что дальше») and
cap/p4/01-the-glue-moved-into-the-database.md (15.8 K, 10 content H2s - the
"publish each subsystem's real contract" shape this chapter follows). Checked,
not assumed: `yt-cluster-lite/tests/skv/` does not exist (the proposed fixture B
home; the scripts are in `topology/`), and `yt-cluster-lite/tests/nightly/*.sh`
references no skv script, which confirms the design doc's own "not in the
nightly, as no SKV suite is". Two sources named in the plan row for other
chapters were not needed here. One unresolved conflict between sources is
listed under gaps (the `node.key` path).

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три ключа и вопрос, на который отвечает каждый
2. Зачем мастер-ключ, если на каждом узле уже есть ключ приложения
3. Ключ узла - это удостоверение, а не хранилище ключей
4. Мастер-ключ существует только в двух местах: в памяти и в обёртке
5. Как узел его получает: обёртка в реплицируемой строке
6. Обёртываем для ключа, который утвердили, а не для того, который нашли
7. Две двери, одно утверждение: join и enroll
8. Что узел держит на диске и что никогда не покидает базу
9. Перезапуску не нужна сеть
10. Приостановленный узел сохраняет ключ; выведенный теряет следующий, а не
    прошлый
11. Чего вывод узла не отменяет: ключ приложения и модуль K
12. Статус: построено, протестировано и не в ночной сборке
13. Где довод не работает
14. Что дальше
