---
published: false
---

# 3.15 Key rotation, revocation, recovery - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 31 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Four things called rotation, and one that is not**
   Settles the vocabulary before any mechanism: the master key's version
   (`ytctl --skv-rotate`), a secret's value in place (`--rotate_key`), the
   cluster CA and node certificates (which ride the master key version), and
   the column-encryption key (job kind `colenc_rotate`) are four different
   operations with four different costs - and the app key is the link with no
   rotation at all. Backed by the operator-surface table of
   yt-cluster/ytserv/skv-secrets.md (§Operator surface, §Rotation, P7 in
   §Built) and, for the fourth, yt-cluster/secrets.md §Subproject: transparent
   DB column encryption.

2. **Rotation's two rules: no chain, and one transaction**
   MK_(n+1) is never encrypted under MK_n, so a node holding MK_n and every
   row of the config table still cannot derive the next version - it exists
   only inside wraps under node public keys and the recovery key; and step 3
   writes every `@wrap/<n+1>/<uuid>`, the recovery wrap, `@canary/<n+1>` and
   `@keyver = n+1` as one cluster transaction, so a node that applied the new
   version has already applied its own wrap and advancing the version strands
   nobody. skv-secrets.md §The rules, §Rotation steps 1-3, §Key hierarchy.

3. **Re-sealing, and the confirmation without which the old version does not
   die**
   The re-seal pass runs on the leader's tick in batches of `skv_reseal_batch`
   (default 50) envelopes per cluster transaction, with a new nonce and a new
   `term.seq` in the AAD; writes are leader-sequenced so a put during the pass
   is simply sealed under the new version; each batch is atomic and a new
   leader resumes the pass on tenure start, because any envelope older than
   `@keyver` means an unfinished pass. The owner's rule as built: nothing is
   re-sealed until every member the new version was wrapped for reported
   holding it (ping `skv_held`, and with `peer_tls` its certificate as
   `tls_ver`), and the old version is retired only once no envelope names it
   and `skv_rotate_overlap_sec` (default 300) has passed. skv-secrets.md
   §Rotation steps 4-5, P5 in §Built, §Config (module C).

4. **Measured: not one read failed across a rotation**
   The chapter's evidence, with its conditions: K12 of
   yt-cluster-lite/tests/topology/34_skv_store.sh loops readers on every node of a
   4-node fixture through a rotation and asserts zero failures of the counted
   total, a second `--skv-rotate` refused while one runs, the envelope
   re-sealed under v2, v1's canary and every wrap but the recovery one
   deleted, and every node dropping v1 on apply - with
   `skv_rotate_overlap_sec` pushed to 20 for the run, which is part of the
   figure; M8 of topology/35_skv_mtls.sh repeats it under load with `peer_tls`
   on (40 put-and-read rounds, none failed), both versions' certificates held
   at once during the overlap, v1's CA and certificates gone once every member
   confirmed v2.

5. **Rotating a value, not the key that seals it**
   `--rotate_key=<name>` (shipped 1.20.8, 2026-11-02): from the start the new
   value is the one handed out and both are accepted (`SECRET.check`,
   `SkvStore::check`); the old one goes `--discard_sec` after the new one is
   first seen in use on a member (reported in pings as `skv_used`, the time
   written into the secret so a leader change keeps it) and at the latest
   `--adopt_sec` after the start; one rotation at a time, a `--skv put`
   refused while it runs, `--force_new` only while the new value is unused;
   with no `--value` ytserv makes 32 random bytes as 43 URL-safe characters
   that ytctl prints once; the rotating state is itself one sealed format-2
   payload, refused until every member reports it can open format 2
   (`skv_rotate`); `yt_info('X')` says that it rotates and never a value.
   release-notes/1.20.8.md, skv-secrets.md §Rotating a secret's value,
   assertions K15 of topology/34_skv_store.sh.

6. **Retirement is a deletion and a rotation in one command**
   Decision D13 chose the command over the trigger: `ytctl --skv-retire
   <uuid>` deletes `K <uuid>`, `@pub/<uuid>` and every `@wrap/*/<uuid>`, lists
   the key in `@crl/`, and rotates - one transaction - while a hand-edited K
   deletion only marks a rotation due in `yt_info('J')`. K13 of
   topology/34_skv_store.sh asserts each of those rows gone, the `@crl` row
   present, the remaining nodes on the next version, and a value put after the
   retirement unreadable on the retired node. skv-secrets.md §Paused, retired,
   re-admitted, D13, P5 in §Built.

7. **The honest converse: a retired node keeps what it already opened**
   The chapter's load-bearing concession, and the source states it itself: the
   retired node still opens every envelope it already has, of every version it
   held; rotating the master key protects values written later, and to protect
   the older ones the operator changes the values themselves - the database
   password, the API token. `--skv-retire` prints exactly that sentence, and
   K13 asserts the printed text ("can still open every envelope it already
   has"). Module K is the same shape and worse, since it sits under the app
   key rather than a rotatable version. skv-secrets.md §Paused, retired,
   re-admitted and §Module K and the marg app key; topology/34_skv_store.sh
   K13.

8. **Pause is not retirement, and re-approval is a fresh identity**
   A paused node keeps its master key and stays K-listed because a pause is
   maintenance; a rotation while it was paused wrote its new wrap anyway and
   it arrives with the config catch-up; on resume, decision D6
   (`skv_rejoin_by_proof`, default on) has it prove it holds the current
   version with its K-listed key and the leader arms the entry itself, with no
   operator. Re-approval after a retirement is a fresh enroll, a fresh
   approval and a fresh K row, and it gets wraps of the live versions only -
   K13 also asserts that the node's `@crl` row goes with the new approval.
   skv-secrets.md §Paused, retired, re-admitted, D6; topology/34_skv_store.sh
   K13.

9. **Certificates are where revocation actually bites**
   Because old ciphertext cannot be taken back, revocation has to act on the
   seat rather than the key: decision D16 gives a cluster CA per master key
   version with its key sealed under that version (`@ca/<v>/cert`,
   `@ca/<v>/key`), one certificate per approved node (`@cert/<v>/<uuid>`, CN =
   uuid), `@crl/` refused at every chain depth, a dial that offers its newest
   certificate and falls back to the older one during a rotation, and `@tls`
   written by the leader once every member reported a certificate - after
   which plaintext peer RPCs are refused but the doors a certificate-less node
   needs stay open. Across a link, a lower cluster's CA rotation is
   countersigned again by continuity, `@cachain/<v>` is a row of its own so a
   node that misses it still speaks TLS inside its cluster, and an upper
   cluster retires its old version only once every approved lower presents a
   CA countersigned by the new one. skv-secrets.md D16 and P7/P7-links in
   §Built; topology/35_skv_mtls.sh M8; hier/80_skv_link_tls.sh.

10. **The recovery key: the one key the cluster never sees**
    Decision D12 - an optional offline recovery key: every version is also
    wrapped for its public half (`@wrap/<n>/recovery`), the private half never
    touches the cluster, ytctl warns at genesis when none was given, and a
    retired version's recovery wrap may be kept so an old backup still opens.
    `ytctl --skv-recover --recovery-key <file>` on the leader opens that wrap,
    holds the version, and the wrap backlog re-wraps for every K-listed node
    after each re-enrolls; without a recovery key the only path is
    `--skv-genesis --discard` and putting every value again. K14 of
    topology/34_skv_store.sh runs it end to end: a genesis with a recovery
    key, every `node.key` deleted, no node holding the master key, recovery on
    the leader, the others enrolled and approved, and the value sealed before
    the loss read on every node. skv-secrets.md D12, §Key versions, §Failure
    and recovery, §Operator surface, §Fixture B.

11. **What each failure costs, and why it fails at boot**
    The failure table read as a contract: a leader without the master key
    refuses puts, rotation and wraps with a reason while reads continue on
    holders and approvals are still recorded; a minority side does no puts, no
    rotation and no approvals but keeps reading; a leader that dies
    mid-genesis committed or did not, and mid-rotation resumes; a missing wrap
    row names itself in the read error and the backlog rewrites it; a wrong
    `node.key` or a wrong app key is caught by the canary at startup, naming
    the version - "fail at boot, not at first read" - and the node then runs
    as a member without secrets rather than failing later. skv-secrets.md §The
    rules, §Restart, §Failure and recovery.

12. **A key whose rotation rewrites the data**
    The column-encryption key is the one rotation that touches rows: a labac
    group's JSON names the encrypt secret, the previous secret and a version
    column, and the `colenc_rotate` job opens with the previous secret and
    seals with the new - a cluster job (a row of the synced `yt_job`,
    requested on any node, approved by the leader after it checks the
    requester's level, one active job per table, resumed after a restart or a
    leader change) whose batches ytserv sends as SQL through the node's
    ytproxy in the requester's session, so one code path does the crypto, and
    a column mid-job is read by each row's version. Level 1 rotates and never
    gets a plain value back; encryptions are counted per key version and the
    key rotated well before 2^32 (R14). Compromise is a new key, a rotation
    job, revoked sessions and the audit read (R12); erasure is the key and
    every wrap deleted in one transaction when the group declared no recovery
    copy. secrets.md §Main config, §Apply, revert and rotation, R3, R7, R12,
    R14; a `colenc_rotate` job row in topology/34d_colenc.sh.

13. **The app key is the link that does not rotate**
    The design says it in its own rationale for having a master key at all:
    the app key cannot be taken back - it is in every box's `ytserv.env`,
    every module-K value is sealed under it, and a retired box keeps it
    forever, so the comparison table marks it "revocable: no (re-key
    everything by hand)". Decision D8 chose coexistence now with K material
    moving under the master key later, and that later is not built; the
    published workaround is to change the values themselves - a new LLM
    certificate, a new ClickHouse password - when a node leaves.
    skv-secrets.md §Why an MK when every node already has the app key, §Module
    K and the marg app key, D8; the open status of the app key's own
    derivation is recorded against P5 in secrets.md §Implementation plan.

14. **Where the argument fails**
    Concedes, in the sources' own terms: rotation protects only what is
    written after it, so a compromised reader loses nothing it already opened;
    the app key has no rotation and the chain's bottom link is therefore
    permanent; the old version cannot be retired until every member confirms
    the new one, and no source says what an operator does when a member stays
    down; there is no timing for a re-seal pass and no basis given for
    `skv_reseal_batch = 50` or `skv_rotate_overlap_sec = 300`; the
    value-rotation assertions (K15) and the rewritten cross-cluster link
    rotation (hier/80_skv_link_tls.sh) postdate the last run record found, and
    the column key's rotation job is enqueued by a test but its key change is
    not asserted anywhere; automatic or scheduled per-secret rotation is
    explicitly out of scope in skv-secrets.md §Scope.

15. **What follows**
    Points forward inside Part 3: chapter 16 turns the operator's single
    approving act - the one `--skv-retire` and `--skv-approve` depend on, and
    which skv-secrets.md R19 leaves as one operator's - into a modelled flow
    with a reviewer and a record; chapter 17 is the alert side of the
    rotations above (an envelope that does not open, skv away); chapter 18 is
    the `yt_audit` record that R9 asks of every key release and rotation;
    chapter 19 is the end-to-end check. Sources: secrets.md R9, R10, R19; the
    part's chapter list in cap/PLAN.md §4 Part 3.

## What no source provides

- No timing anywhere for a rotation: nothing measures how long a re-seal pass
  takes for a given number of envelopes, and K12/M8 count failures rather than
  latency, so R3 cannot be satisfied with a figure for what a rotation costs a
  running cluster.
- No basis given for the two knobs the chapter must quote: `skv_reseal_batch =
  50` and `skv_rotate_overlap_sec = 300` are defaults with no derivation, no
  sensitivity and no store-size figure to price them against (no source says
  how many secrets or envelopes a real store holds).
- Nothing says what an operator does when a member stays down during a
  rotation. The built rule blocks the old version's retirement until every
  member reports `skv_held`, and neither skv-secrets.md nor the e2e covers an
  indefinite hold; the planned `03_rotate.sh` case 's4 down across a rotation'
  is in the design's test list but not in the shipped
  topology/34_skv_store.sh.
- No rotation cadence or runbook: no source states how often an operator
  should rotate the master key, a secret value or a certificate, and there is
  no compliance mapping for a period (only R14's 2^32-encryption bound for
  column keys).
- Recovery-key custody has no procedure. The mechanism and an e2e exist, but
  nothing covers generating, storing, splitting or replacing the recovery
  private key; the fixture's 'generate it on the docker host and copy in the
  public half' is a test convenience, not an operator procedure, and no
  command rotates the recovery key itself.
- Recovery is never tested against an actual old backup. K14 recovers a live
  cluster whose node keys were deleted; nothing restores a `pg_basebackup`
  taken under a retired version and opens it with the kept recovery wrap,
  which is the case §Key versions says the retained recovery wrap exists for.
- The column key's rotation has no assertion of a key change:
  topology/34d_colenc.sh enqueues a `colenc_rotate` job row, and no test reads
  a column back across the previous and new secret or exercises the version
  column mid-job.
- No run record found for the newest assertions. The last green recorded in
  skv-secrets.md is 34_skv_store.sh 63/0, 35_skv_mtls.sh 32/0, 36_skv_rppd.sh
  8/0 on 2026-10-13, which predates K15 (added with the 1.20.8 value rotation,
  2026-11-01); hier/80_skv_link_tls.sh is marked rewritten 2026-10-16 and 'not
  run yet'. The chapter can call the master key rotation, retirement and
  recovery tested, but must call the value rotation and the cross-cluster
  rotation written-and-unrun.
- No operator-facing view of a rotation's progress beyond `yt_info('J')`
  strings ('re-sealing 120/400', 'rotation due', 'backlog <n>') - no history,
  no record of past rotations, and nothing that says when the last one
  happened.

## In the contract, in no source read

- "Rotation online" as a property of the chain. The sources support it for the
  master key version (tested, no read failed) and for a secret's value
  (shipped, asserted), and they explicitly deny it for the app key, which
  cannot be taken back and whose own derivation migration is recorded as an
  undecided question against P5. The chapter must scope the claim to the
  master key and to values, not to the chain.
- "The recovery key the operator keeps" as a custody story. The mechanism is
  supported; how the operator keeps it is not covered by any source, and no
  command rotates or replaces the recovery key.
- Pillar 23's sentence itself ("rotated online, revoked with a retired node
  and recoverable with a key you keep") is an assertion on a marketing page,
  not evidence. Each of its three clauses is true only with a qualifier the
  pillar omits, and the evidence is skv-secrets.md plus the two e2e scripts;
  the chapter should cite those and treat pillar 23 as the claim under test.
- Any claim that revocation removes a retired node's access to data. The
  sources state the exact converse, and `--skv-retire` prints it. Revocation
  reaches the node's seat (K row, wraps, `@crl/`, certificates), never its
  copies.
- Any claim that key rotation is automatic or scheduled. skv-secrets.md §Scope
  lists secret TTL and per-secret rotation as deferred and out of scope; every
  rotation in the sources is an operator command, and D13 deliberately
  rejected an automatic rotation on a K-row deletion.
- A quantified cost or duration for any rotation. No source gives one, so no
  number can appear under R3.
- The app key's derivation weakness as published content. The fact that it
  cannot be revoked is in skv-secrets.md's own design rationale and is usable;
  the derivation detail sits in secrets.md's unfixed weak-link list, which R4
  restricts to mechanisms, so the chapter can say the migration is an open
  decision and must not publish the weakness or its exploitation.

## On the sources

Read in full or in the relevant part: yt-cluster/ytserv/skv-secrets.md (97.6
K, 1,196 lines - the chapter's real spine: §The rules, §Key hierarchy, §Key
versions, §Crypto suite, Protocol A genesis, Protocol B
§Paused/retired/re-admitted and §Restart, §Rotation, §Rotating a secret's
value, §Module K and the marg app key, §Failure and recovery, §Operator
surface, §Config, §Tests, §Phases/§Built, decisions D6, D7, D8, D12, D13, D14,
D16); yt-cluster/secrets.md (64.2 K - §The rule, §Roots, §YT Cluster,
§Findings, F1, §Subproject: transparent DB column encryption with §Main config
and §Apply, revert and rotation, §Review against security best practice
R1-R19, §Implementation plan P1-P7); vkrinitsyn.github.io/yt/pillars.md
(pillar 23); yt-cluster-lite/tests/topology/34_skv_store.sh (393 lines, assertions
K12 rotate, K13 retire, K14 recovery, K15 value rotation);
topology/35_skv_mtls.sh (M8 rotation under load, M10 a joiner through a pinned
CA); topology/34d_colenc.sh (the `colenc_rotate` job row);
yt-cluster-lite/tests/release-notes/1.19.0.md and 1.20.8.md (the shipped-version
anchors); signon/README.md §Service accounts (read, then deliberately left out
of the skeleton). Skimmed for orientation: cap/p3/00-part.md,
cap/p3/15-key-rotation-revocation-recovery.md and 15_status.md (both still the
planned stub), cap/PLAN.md §2 editorial rules, §3 shape, §4 Part 3;
cap/p1/16-consistency-as-configuration.md and cap/ru/p1/16 (house shape, and
the standing Russian titles «Где довод не работает» and «Что дальше», which
this skeleton reuses); cap/p4/01-the-glue-moved-into-the-database.md (the
part's contract-publishing stance, and the convention of quoting a subsystem's
own doc in a blockquote before holding it to account). The plan's row names
only `secrets.md` and pillar 23; secrets.md's own header points at
ytserv/skv-secrets.md for the master key's chain, and that file - not
secrets.md - is where rotation, retirement and recovery are actually
specified, so the chapter's main source should be corrected in PLAN.md to name
it alongside the two e2e scripts. Nothing named in the plan was missing. Two
source-boundary notes under R4: both skv-secrets.md and secrets.md are
internal, so the skeleton describes mechanisms and shipped behaviour and does
not reproduce decision logs, owner attributions or dated deliberations; and
the app key's non-revocability is taken from skv-secrets.md's design rationale
and its app-key/node-key/MK comparison table rather than from secrets.md's
unfixed weak-link list, so the chapter states the limit without publishing the
weakness. The signon credential-revocation surface (`rotate_client_secret`,
`rotate_api_key`, `set_pg_password`, `set_enabled(false)` closing every way at
once, a token refused once its account was rotated or switched, sessions
revoked on a password change or reset) is real and read, but it belongs to
chapters 06 and 07 of this part; the skeleton leaves it there rather than
duplicating it, and the chapter should cross-reference instead.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Четыре разных ротации - и одна, которой не бывает
2. Два правила ротации: без цепочки и одной транзакцией
3. Перешифровка и подтверждение, без которого старая версия не умирает
4. Измерено: за ротацию не отказало ни одно чтение
5. Ротация значения, а не ключа, которым оно запечатано
6. Вывод узла - удаление и ротация одной командой
7. Честная оговорка: выведенный узел сохраняет то, что уже открыл
8. Пауза - не вывод, а повторный приём - новая личность
9. По-настоящему отзываются только сертификаты
10. Ключ восстановления: единственный ключ, которого кластер не видит
11. Чего стоит каждый отказ и почему он случается при старте
12. Ключ, ротация которого переписывает данные
13. Прикладной ключ - звено, которое не вращается
14. Где довод не работает
15. Что дальше
