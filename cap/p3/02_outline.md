---
published: false
---

# 3.02 The chain of protection - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **There is no single root: seven of them, each held somewhere different**
   The chapter's own named source refutes the word "chain":
   `yt-cluster/secrets.md` §Roots is a seven-row table - the YT app key (a
   32-byte key file, or SHA3-256 of `SECRET`), `yui`'s key file, the optional
   YT recovery key, signon's environment, etcds' environment (from the command
   line until P6, `secrets.md` W3/§Implementation plan), the lite node's
   `ca.key`, and ytproxy's own files. What the structure actually is, is a
   forest of independent roots, each held by the operator in a different
   place, and only one of them reaches the master key. Settles what an
   operator is actually holding before any mechanism is described.

2. **The four links inside the cluster, in order**
   The chapter's spine, from `ytserv/skv-secrets.md` §Key hierarchy: app key
   (32 B, out of band) unlocks `node.key` at rest and keys the approval HMAC;
   the per-node P-256 keypair in `<fs_dir>/skv/node.key`, its `SHA256(SPKI
   DER)` fingerprint pinned by a module `K` row, opens `@wrap/<n>/<uuid>`;
   `MK_n`, 32 random bytes, one per cluster, version `n` = the `@keyver` X
   row; and the envelope that seals a value. Plus the recovery key's own wrap,
   `@wrap/<n>/recovery`. Status: shipped, merged 2026-10-13, `cargo test skv`
   57 unit tests.

3. **A wrap is not an envelope, and the AAD says where each one belongs**
   Two formats, two jobs, from `ytserv/skv-secrets.md` §Crypto suite: a wrap
   is `v1 ‖ ver ‖ eph_pub ‖ ct ‖ tag`, ECDH P-256 to one node's public key
   with HKDF-SHA256 and a per-wrap key, nonce zero; an envelope is `v1 ‖ ver ‖
   nonce:12 ‖ ct ‖ tag`, AES-256-GCM under `MK_ver` with a random nonce. The
   envelope's AAD is the cluster uuid, the secret's name, the version and
   `term.seq`, so a row copied to another name, another cluster or another
   position fails to open; the wrap's binds cluster, node uuid, fingerprint
   and version. Verified in part by
   `yt-cluster-lite/tests/topology/34_skv_store.sh` K6: the plaintext is in no
   config row on any node.

4. **No chain: `MK_(n+1)` is never sealed under `MK_n`**
   `ytserv/skv-secrets.md` §The rules, the fourth rule verbatim in substance:
   a node holding `MK_n` and every row of the config table still cannot derive
   `MK_(n+1)`. This is the rule that makes retiring a node mean anything at
   all, and it is what distinguishes this design from the key-encrypting-key
   ladders the name "chain" suggests. Also §Key versions: an envelope names
   its version, a node keeps every version still referenced and only those,
   and a version is retired in one cluster transaction once nothing names it.
   The procedure belongs to ch. 15; the invariant belongs here.

5. **Why a master key at all, when every node already has the app key**
   The three reasons from `ytserv/skv-secrets.md` §Why an MK when every node
   already has the app key: the app key cannot be taken back - it is in every
   box's `ytserv.env` and a retired box keeps it forever, while an MK version
   is retired in band and the next one is not wrapped for that box; the app
   key is optional (`topology.md`: no security, no app key), while MK holders
   are exactly the approved fingerprints; and keeping values under a separate,
   rotatable key means a leaked app key plus a stolen database backup opens
   nothing. Narrowed further by H7 (§Hierarchy and the app key, 2026-10-13):
   the app key is a local instance key, the cluster key is the master key.

6. **Module `K` is a second store, and the app key cannot be taken back**
   `secrets.md` finding A3 and `ytserv/skv-secrets.md` §Module K and the marg
   app key, whose five-row comparison (scope, made by, how it reaches a node,
   revocable, what it protects) is the chapter's clearest table. Module `K`
   holds `llm_key`, `llm_cert`, `llm_ca` and `clickhouse` under the app key,
   beside module `X` under the master key. A retired node opens every K row
   for good and no rotation ends that; the stated workaround is to change the
   values themselves. Moving K material under the MK (`llm_key = skv:llm_key`)
   is marked "later, not v1" - design, not built.

7. **The app key's own root: a key file, or the hash of a typed word**
   Where the chain's top link comes from, and the one weak point the project
   has left open on purpose. `secrets.md` W1: the app key is
   `SHA3-256(SECRET)` with no salt and no slow KDF, the fix being a key file
   of 32 random bytes; and `secrets.md` §Implementation plan, P5 **done**,
   records W1 as explicitly left open - "the app key's derivation from
   `SECRET` changes every K row and node key - its migration a decision of its
   own". A second derivation now exists beside it: `release-notes/1.21.7.md`
   has a store member outside the roster proving possession through
   PBKDF2-HMAC-SHA256 of `SECRET` or the key file at 600,000 rounds, with the
   advice that a `SECRET` be random and 32 characters or more.

8. **The master key is wrapped for `ytproxy` as it is for a node**
   Who the holders are, which is the chain's real boundary. `secrets.md` §R2
   in detail: ytproxy had no store access, which is why the labac key went
   into the databases in plaintext; as of P3b (done 2026-11-26, reworked
   2026-11-27 to an etcd client only) it holds a P-256 keypair sealed under a
   key derived from the cluster's secret, enrolls through etcd on
   `/skv/enroll/<uuid>/req` and `/ans`, gets `@wrap/<n>/<ytproxy uuid>` like
   any approved node, and is retired by `ytctl --skv-retire` like one.
   `release-notes/1.21.7.md` §ytproxy a member of the secret store; shipped in
   yt-cluster 1.21.7 and ytproxy 0.3.0.

9. **What the loss of each link costs**
   The thesis's second half, link by link, from `ytserv/skv-secrets.md`
   §Threat model §Assets (the "if lost" column: secret values cost the
   downstream systems they open; an MK version costs every value of that
   version; a node private key costs that node's identity and every MK version
   wrapped for it; the app key costs K material and the power to arm
   approvals) and the two §Adversaries rows that price a loss rather than an
   attack - a retired node reads every version up to the last it held from its
   own database and nothing sealed after the rotation that excluded it, and a
   thief of a database backup gets ciphertext because `fs_dir` and the app key
   are not in a backup. Cross-checked against §Failure and recovery for the
   recoverable cases. Status: derived from code reading, never exercised; the
   source says so of itself.

10. **What the chain does not protect against, stated**
    `ytserv/skv-secrets.md` §Threat model, "Out of scope, stated", which is
    unusually frank and belongs in the book as written: ytserv runs as the
    `postgres` OS user under the unit's `User=postgres`, so nothing in the
    design keeps a node's secrets from its own PostgreSQL superuser or from
    root. What it does keep them from is enumerated and finite - other OS
    users, ordinary database roles, the network, unapproved and retired nodes,
    and stolen backups. The positive claim is only worth as much as this list.

11. **Fail at boot, not at first read: the canary**
    The operational property that makes a broken chain visible.
    `ytserv/skv-secrets.md` §The rules ("fail at boot, not at first read") and
    §Crypto suite: each version has an X row `@canary/<n>`, an envelope of the
    fixed text `yt-cluster-skv-canary` under `MK_n` with the canary's own name
    as AAD, so a node holding the wrong key says so at startup rather than at
    the first `get`. Tested: `yt-cluster-lite/tests/topology/34_skv_store.sh` K10 -
    the leader restarted holds v1 again, by the canary, at boot; and K1/K3,
    where a node without the key says truthfully that it does not hold it and
    why.

12. **Off unless configured, mandatory for a hierarchy**
    The last rule of `ytserv/skv-secrets.md` §The rules: with `skv_secrets =
    false` nothing here runs, no key is generated, no row is written -
    "byte-for-byte today". Then H1 and H2 (§Hierarchy and the app key):
    optional for flat clusters, az and shard, which all pass without it
    (topology 597/0, hier 66/0); mandatory from 2026-10-17 for any upper,
    lower or neighbour relation, a link sign-in being refused on the receiving
    leader without `skv_secrets` and `peer_tls` on in both clusters.
    `ytserv/features.md` §`link` and §`s3` carry the same gate as a shipped
    feature condition.

13. **Where the argument fails**
    Real concessions, each from a source: the four-link chain is one of at
    least five roots and the other four reach no master key (`secrets.md`
    §Roots); module `K` is an unrevocable second store and the fix is marked
    later, not v1 (A3); W1 is open by decision, so a cluster already running
    on a typed `SECRET` has no migration (§Implementation plan, P5); the
    cost-of-loss table is read from code and never tested (§Threat model, and
    `secrets.md`'s own "read from the code, not tested"); nothing anywhere is
    measured, so this chapter prices nothing; and `skv_secrets`, `skv`,
    `peer_tls` are absent from `combined-config.md`, which R7 makes the single
    source of truth for configuration.

14. **What follows**
    Hands off the three questions this chapter deliberately only names: ch. 03
    takes the master key against the node key - why there are two, how a node
    gets one, and what a retired node loses; ch. 04 takes admission, the
    operator's approval and the cluster's own CA, which is how a fingerprint
    gets into a `K` row at all; ch. 05 takes the etcds `/secret/` mirror,
    which is where a consumer reads an envelope rather than where one lives.
    Rotation, revocation and the recovery key's procedure are ch. 15.

## What no source provides

- Nothing in any source measures anything this chapter describes: no timing
  for a wrap, a genesis, a boot canary check, or the cost of running with
  `skv_secrets` on against off. The chapter can state mechanism and
  consequence but cannot price a single link, and it contributes no row to
  Appendix D.
- No figure exists. The key hierarchy is an ASCII block in
  `ytserv/skv-secrets.md` §Key hierarchy and has to be redrawn for step 4;
  `cap/img/` has nothing for it. This is the one chapter of the part where a
  single diagram does most of the work, so the figure is load-bearing rather
  than decorative.
- The configuration keys the chapter rests on - `skv`, `skv_secrets`,
  `peer_tls`, `skv_rotate_overlap_sec`, `skv_ca_root` - are absent from
  `combined-config.md`, which R7 names as the single source of truth for
  configuration. Only `ytserv/features.md` names `skv_secrets`, and as a
  feature-gate condition rather than with a type and a default. No source
  states the default in writing (the design text implies `false`); Appendix B
  has nothing to cite.
- The cost-of-loss story is derived, not tested. `ytserv/skv-secrets.md`
  §Threat model is a reading of the code, and `secrets.md` says of its own
  A-findings "read from the code, not tested". No test demonstrates what a
  retired node can still read, or that a backup thief gets only ciphertext, so
  the chapter's central table is reasoning about the mechanism and must be
  labelled as such.
- No migration exists for the app key's derivation. `secrets.md`
  §Implementation plan records P5 **done** with W1 left open because changing
  the derivation rewrites every K row and every node key, "its migration a
  decision of its own". The chapter can tell a new operator to use a 32-byte
  key file and can tell an existing one nothing.
- R4's disclosure boundary is unconfirmed (`PLAN.md` §9, open question 1), and
  this is the chapter most exposed to it: "what a compromise of each costs" is
  one sentence away from an attack path, and the material naturally wants
  module letters (`X`, `K`, `J`), row names (`@wrap/<n>/<uuid>`, `@keyver`,
  `@canary/<n>`) and file paths. The plan's working assumption - mechanism
  plus public identifiers - needs the author's word before this chapter is
  written, not after.
- No source gives an operator procedure for the roots. `secrets.md` §Roots
  gives a path and a file mode; nothing says on what medium each of the seven
  roots should be held, how the recovery key is generated or formatted, or how
  two of them are kept apart. The chapter can describe custody as the code
  implements it and not as a practice.
- pillar 23 is a single marketing sentence and carries no mechanism. As a
  source it is only useful as the claim the chapter has to earn; every
  mechanical fact in the chapter comes from `secrets.md` and
  `ytserv/skv-secrets.md` instead.

## In the contract, in no source read

- "Application key" as a cluster-wide link in one chain. The two internal docs
  disagree and neither resolves it. `secrets.md` §Roots and
  `ytserv/skv-secrets.md` §Today in the tree make the app key cluster-wide and
  identical on every node ("the same on every node, because K rows replicate
  and must open everywhere"), while H7 in §Hierarchy and the app key (decided
  2026-10-13) makes it "a local instance key only... nothing crosses nodes or
  clusters under the app key". The fixtures match neither consistently: the
  hier fixture gives every node its own `YX_HIER_SECRET-<node>` while the
  topology fixture still shares `YX_SECRET`, which the source flags as waiting
  on the owner. The chapter cannot state whether a cluster today runs one app
  key or one per node.
- "What a compromise of each costs" read as a cost. No source quantifies
  anything in time, money, operator hours or blast radius. What the sources
  give is a consequence - which values become readable, what must be changed
  by hand, what survives a rotation - and the chapter should be written to
  that. If the plan means cost literally, the plan entry is wrong and should
  be corrected to "what the loss of each exposes" rather than quietly widened.
- The four named links as the whole picture. The thesis orders roots, master
  key, node key and application key as one chain, but `secrets.md` §Roots -
  the chapter's own named source - lists roots that reach no master key at
  all: signon's environment, etcds' environment, ytproxy's own files, the lite
  node's `ca.key`, and `yui.key`, which finding A4 calls "a root beside the
  store" and leaves open after P5. Presenting one chain would contradict the
  source the plan points at.
- The recovery key's shape. `secrets.md` §Roots has "the YT recovery key
  (optional)" and `ytserv/skv-secrets.md` has D12, the `@wrap/<n>/recovery`
  row and `ytctl --skv-recover --recovery-key <file>`. No source says how the
  key is generated, what the file contains, or where an operator is told to
  keep it. The chapter can name the wrap and must leave the key itself to ch.
  15, which has the same gap.
- Any claim that the chain is complete for the subsystems Part 3 goes on to
  cover. signon's secrets sit under its own environment and its own hashes
  (`secrets.md` §signon), not under the master key; ytproxy still keeps
  backend passwords and TLS keys in plain files under its own mode (A7, open,
  low). The chapter cannot say that every secret in the product hangs off the
  master key, because its named source says the opposite in two tables.

## On the sources

Read in full or in the relevant part: `yt-cluster/secrets.md` (64.2 K, §§The
rule, Roots, YT Cluster, yui, etcds, signon, Findings, Possible fixes incl.
F1, Review against security best practice, R2 in detail, Repos to modify,
Implementation plan P1-P7, Release notes 2026-11-28);
`yt-cluster/ytserv/skv-secrets.md` (97.6 K, §§Where this comes from, Scope,
The rules, Today in the tree, Threat model, Key hierarchy, Crypto suite,
Module K and the marg app key, Failure and recovery, Operator surface, Built,
Hierarchy and the app key H1-H13, Open decisions D1-D2);
`yt-cluster/ytserv/skv.md` headings; `vkrinitsyn.github.io/yt/pillars.md`
(pillar 23 and 14); `yt-cluster/ytserv/features.md` (the `link` and `s3`
gates); `yt-cluster/release-notes/1.21.7.md` (grep);
`yt-cluster-lite/tests/topology/34_skv_store.sh` header and asserted list K1-K12;
file listing of `yt-cluster-lite/tests/topology/` confirming `34_skv_store.sh`,
`34b_doors.sh`, `34c_session_lock.sh`, `35_skv_mtls.sh`, `36_skv_rppd.sh`,
`98_skv_join.sh`. House style from `cap/p1/16-consistency-as-configuration.md`
(29.9 K, 13 prose H2s) and its Russian mirror `cap/ru/p1/16-...` (Russian
closers reused verbatim: «Где довод не работает», «Что дальше»);
`cap/p4/01-the-glue-moved-into-the-database.md` (15.8 K, 10 prose H2s);
`cap/p3/00-part.md`; the existing stub `cap/p3/02-the-chain-of-protection.md`
and `02_status.md`.  Source location notes. The chapter's named sources are
`secrets.md` §§Roots, YT Cluster and pillar 23. Those alone are roughly 6 K of
tables plus one marketing sentence - thin for a 22 K chapter. The depth comes
from `ytserv/skv-secrets.md`, which `secrets.md` names in its own header as
where the master key's chain is read from, and which PLAN.md does not list for
this row. I have treated it as in scope because the named source points at it;
if the author wants the plan row to stay literal, the chapter drops to about
12 K. PLAN.md's "Where the source material is" table does not cover Part 3, so
there is no abridged-copy trap here; `secrets.md` exists only in
`yt-cluster/`.  R4 constraints applied. Both primary files are in the
**internal** tier (`yt-cluster/**`): the chapter describes shipped behaviour
and does not reproduce decision logs, owner attributions or dated
deliberations verbatim - which rules out most of `skv-secrets.md`'s D1-D16 and
H1-H13 volume and the whole of `secrets.md`'s review and planning tail as
quotable text, though they are usable as understanding. `secrets.md` §Findings
is **mechanisms only**: section 9 ("What the loss of each link costs") is
built from §Threat model's Assets and the two consequence rows of Adversaries,
not from the V/W/A findings table, and no unpatched weakness or attack path is
published. The one open weakness the chapter does state - W1, the app key from
`SHA3-256(SECRET)` - is stated as a shipped derivation with the documented
alternative (a 32-byte key file), not as an exploit, and its openness is on
the record in §Implementation plan P5. Nothing in `signon/priv.key` or any
key, certificate or credential was read.  Two status hazards a writer of this
chapter will hit. First, `secrets.md`'s header says "Analysis only: nothing is
built from it (owner, 2026-11-26)", and its own §Implementation plan later
records P1-P7 all **done** on the same date, with release notes for six repos
on 2026-11-28 and yt-cluster 1.21.7 published. The later dated lines are the
live ones. Second, `ytserv/skv-secrets.md` §Today in the tree is a pre-build
snapshot that says the node keypair is `None` everywhere and "there is no
signing anywhere in the tree", contradicted by the same file's header
("Status: **built** ... merged into the main trees 2026-10-13") and its §Built
table. A reader quoting §Today in the tree would publish the opposite of the
truth; §Built is the section to take.  Status mix for the chapter as outlined:
the chain itself - app key, node key, master key, wrap, envelope, canary,
genesis, enroll - is **shipped and tested** (merged 2026-10-13; `cargo test
skv` 57 unit tests; e2e `34_skv_store.sh` 63/0, `35_skv_mtls.sh` 32/0,
`36_skv_rppd.sh` 8/0 on a 4-node fixture 2026-10-13). ytproxy as a store
member is **shipped** (P3b, reworked 2026-11-27 as an etcd client only;
yt-cluster 1.21.7, ytproxy 0.3.0). The cost-of-loss table is **derived**.
Module `K` moving under the master key is **design** ("later, not v1"). The
app key's migration off `SHA3-256(SECRET)` is **not built**, open by decision.
Nothing in the chapter is **measured**.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Единого корня нет: их семь, и каждый держат по-своему
2. Четыре звена внутри кластера, по порядку
3. Обёртка и конверт - не одно и то же, а AAD говорит, где чьё место
4. Никакой цепочки: MK_(n+1) никогда не шифруется под MK_n
5. Зачем мастер-ключ, если ключ приложения уже есть на каждом узле
6. Модуль K - это второе хранилище, а ключ приложения отозвать нельзя
7. Собственный корень ключа приложения: файл ключа или хеш набранного слова
8. Мастер-ключ обёрнут для ytproxy так же, как для узла
9. Чего стоит потеря каждого звена
10. От чего цепочка не защищает - прямо
11. Падать при старте, а не при первом чтении: канарейка
12. Выключено, пока не настроено, и обязательно для иерархии
13. Где довод не работает
14. Что дальше
