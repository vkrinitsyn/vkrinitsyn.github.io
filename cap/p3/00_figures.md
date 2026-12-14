---
published: false
---

# Part 3, step 4: the figure plan

*Not book content.* One entry per figure, written with the examples pass of
2026-12-04. The house form is Part 1's: a `<figure>` holding an
`<img src="/cap/img/p3-NN-slug.svg">` with alt text and a numbered `<figcaption>`,
and the drawing itself 720 wide with a title, a desc and the dark-mode palette of
`img/p1-05-three-groups.svg`. Every status mark inside a drawing is the
chapter's own tag for that claim, from its status table.

## 3.01

### Figure 3.01.1 - `img/p3-01-two-adversaries.svg`

- **alt:** two panels: the box and the wire, stopped at the leader and the join
  gate; the authenticated person, stopped at the proxy
- **caption:** The two adversaries of Part 3 and where each is stopped: a box or
  a wire at the `ytserv` leader and the join gate, with a written can-and-cannot
  table behind it; an authenticated person at `ytproxy` by design, with
  row-level security as the alternative, and no written threat model at all.
- **shows:** Two panels side by side. Left, the box and the wire: who it is (a
  host that should not hold the key, a node that held it once, a copy of the
  data that left the building, the network), a highlighted "stopped at" block
  naming the `ytserv` leader and the join gate with one line each, the
  chapters (02 to 05, 15, and this chapter's tables), and its status: a written
  model, asserted. Right, the authenticated person: who it is, `ytproxy` by
  design in the highlighted block, row-level security in a dashed block as the
  alternative chapter 11 weighs, chapters 06 to 14, and its status in the warn
  colour and in words: no written model, the split derived from the plan's
  chapter mapping. A band under both: out of scope, a node's own PostgreSQL
  superuser and root. Placed at the end of *Two threat models in one part*.
- **rests on:** The two enforcement points - asserted, the store's design and
  the leader's role for the box side, the security review and the architecture
  document for the person side. The chapter-to-adversary mapping - derived from
  the plan. No capability list for the person - derived from absence. The
  out-of-scope pair - asserted, the store's design.

### Figure 3.01.2 - `img/p3-01-seven-roots.svg`

- **alt:** seven roots held out of band, and the store's chain from the app key
  to the node key to the master key to the values
- **caption:** Seven roots, each a file or an environment in an operator's
  hands, and the one chain the secret store adds: the app key protects a node's
  private key, the private key opens that node's wrap of the master key, an
  approval is what lets the wrap be made, the recovery key adds one more, and
  the master key seals the values.
- **shows:** Left, the seven roots as numbered rows, each with what it opens in
  one line, in the chapter's order and words; roots 1 and 3 highlighted because
  they feed the chain. Right, the chain as three boxes top to bottom: a node's
  private key (`node.key`, P-256, under `fs_dir`, mode 0600, encrypted with the
  app key when there is one); the master key, every live version (plaintext
  only in approved nodes' memory, one wrap per approved node on disk, version
  n+1 never under n); the secret values (sealed, AES-256-GCM, rows on every
  node, in the cluster WAL and each node's etcd mirror). Arrows: root 1 into the
  private key; "opens its own wrap"; root 3 into the master key, "one more
  wrap"; a dashed operator box, "an approval: an operator compares a
  fingerprint", into the master key; "seals" into the values. A band: the
  store's chain needs only root 1 plus an approval (derived); the seven are read
  from the code, not exercised as a whole; the store shipped in 1.19.0, off by
  default; whoever reads all seven holds everything. Placed at the end of
  *Seven roots, and every one of them is in an operator's hands*.
- **rests on:** The roots and what each opens - shipped behaviour read from the
  code, the project's own secrets inventory. The key hierarchy, the wraps, no
  chain between versions, the cipher and where the sealed rows live - shipped,
  the store's design and the 1.19.0 release notes. The chain needing only the
  first root plus an approval - derived. Approval as the gate on a wrap -
  shipped, the leader's approval path.

### Figure 3.01.3 - `img/p3-01-admission.svg`

- **alt:** a joining node, the leader and the operator: a pending entry, a
  fingerprint compared out of band, a signed approval, a wrap
- **caption:** Admission as one comparison: the joiner offers a key, the leader
  holds it pending under a fingerprint, the operator compares that fingerprint
  with the one the box prints for itself, and the leader arms only an approval
  it signed - with what the comparison buys, tested and shipped, beside what it
  does not.
- **shows:** A sequence over three lanes - the joining box, the leader, the
  operator - in eight steps: the offer of a public key; the pending entry
  (single-use challenge, expiry, `SHA256:` fingerprint; the node held out, sent
  no history); the operator reading the fingerprint on the leader; the box
  printing its own through the command-line tool, dashed as out of band; the
  comparison, the only highlighted step; the approval, `yt_approve('<uuid>')`
  or the tool's approve command; the leader's signature, the trigger handing it
  back, armed or refused; admitted, the master key wrapped only for the
  approved fingerprint. "Shipped in 1.19.0, the gate off by default" at the
  head. Under it, two panels. What the comparison buys, each with its mark: key
  substitution TESTED, a forged approval TESTED, a stale approval "TESTED: THE
  CHALLENGE - THE SWEEP UNTIMED" in the warn colour, a wrap for an unapproved
  key SHIPPED - NO PUBLIC TEST. What it does not buy: an uncompared approval is
  trust on first use; one operator's approval is enough; the data plane
  plaintext until `peer_tls` is required. Placed at the end of *Admission is
  the boundary, and an approval is one comparison*, after its signpost.
- **rests on:** The pending entry, the comparison, the SQL and the tool's
  approval, the signed and armed approval - shipped, the leader's admission
  design and the 1.19.0 release notes. The marks - the public join test, cases
  1 to 12, passed in the nightly run `20261204-080407`, suite `topology-3`
  (tested); the sweep of an expired entry is in the chapter's tested list, but
  the script writes a fresh pending row for it and says the TTL is not timed,
  so the figure marks it narrower (derived from the script's text, see
  `ex/p3/01-admission/`). The wrap rule - shipped, no public assertion. The
  three non-purchases - asserted (trust on first use), shipped (the privilege),
  asserted (the single approver).

### Figure 3.01.4 - `img/p3-01-the-aim.svg`

- **alt:** three columns: one row or one key per protection; existing
  frameworks used and extended; one rewrite for every statement
- **caption:** The aim the part is held to: each protection one configuration
  row or one schema key and off until set; existing frameworks used and
  extended rather than replaced; and one rewrite in `ytproxy` for every
  statement a person sends, with the language model's guardrail still design.
- **shows:** A banner with the aim in the author's words, marked asserted.
  Three numbered columns. One row or one key, each off until set: `skv` the
  join gate (04), `peer_tls` the transport (04), `skv_secrets` the store (05), a
  schema key for a table's department and levels (12), a schema key for an
  encrypted column (13); marked derived. Existing frameworks, used and
  extended: OAuth2, OIDC, SAML (06 to 08); OPA answering for LABAC (09);
  PostgreSQL's own row-level security (11, 12); the etcd key-value API (05);
  X.509 over mutual TLS (04); marked derived. The rewrite: what a person
  sends, an application's statement or an ad-hoc one from `psql` or any
  client, and a statement a language model writes in a dashed box marked
  DESIGN, goes into a highlighted `ytproxy` box, "rewrites it before any node sees it, with
  the same predicate added", and on to the nodes; marked SHIPPED for the rewrite
  (11, 14) and DESIGN for the guardrail (14). Placed at the end of *The aim the
  rest of the part is held to*.
- **rests on:** The aim - asserted, the author's statement of Part 3's main
  idea. One row or key per protection, off until set - derived from chapters
  04, 05, 12 and 13. The frameworks - derived from chapters 04 to 12. The
  rewrite of an ad-hoc statement - shipped, chapters 11 and 14. The guardrail -
  design.

## 3.02

### Figure 3.02.1 - `img/p3-02-forest.svg`

- **alt:** two roots reaching the master key and what it seals, beside five
  roots that reach no master key
- **caption:** A forest more than a chain: the app key reaches the master key
  through the node's private key and its wrap, the recovery key through one
  more wrap of each version, and the master key seals the values, the named
  passwords, a function's secrets and each version's CA key; the five roots
  beside them reach no master key and protect their own values.
- **shows:** Left, the two roots that reach, highlighted: the app key (a key
  file or a passphrase, a node's own, out of band) with an arrow "opens
  `node.key`, which opens the node's wrap"; the recovery key (optional, kept
  offline, its private half never in the cluster) with an arrow "one more wrap
  of each version". Both into the master key, every live version (made on the
  leader, held as wraps, one per approved node), which "seals" four leaves:
  values an operator puts; bridge or S3 passwords a setting names; a function's
  secrets via `SECRET.get`; each version's CA private key. Right, behind a
  dotted divider and with no arrow, the five other roots with what each
  protects, and "each protects its own values; the master key none". A band:
  the sorting DERIVED; the five held by file mode and the host's
  administration, `signon`'s chapter 06's and `ytproxy`'s chapter 14's; the
  store SHIPPED IN 1.19.0, OFF BY DEFAULT, behind `skv_secrets`. Placed at the
  end of *There is no single root*. It differs from Figure 3.01.2, which draws
  the chain itself: this one sorts the roots by what they reach.
- **rests on:** The sorting - derived, this book's reading of the project's
  secrets inventory. The recovery wrap and its private half outside the
  cluster - shipped, the store's design and the 1.19.0 release notes. What the
  master key seals - shipped, the inventory, the 1.19.0 release notes
  (`SECRET.get`) and the design's CA key sealed under its version.

### Figure 3.02.2 - `img/p3-02-links.svg`

- **alt:** four links from the app key to the node key to a master key version
  to the envelope, beside what a wrap and an envelope bind
- **caption:** The four links inside a cluster, each opening only the one
  below, and the two sealed formats: a wrap bound to one node's uuid and
  fingerprint, an envelope bound to its cluster, name, version and position -
  the bindings unit-tested in the closed tree, the absence of plaintext tested
  end to end.
- **shows:** Left, four numbered boxes top to bottom, each in the words of the
  chapter's comparison table: the app key (32 bytes from a key file or a
  passphrase, in memory; given to one node out of band; not taken back
  in-band); the node key (P-256, made at first start, 0600 under `fs_dir`; its
  SHA-256 fingerprint is what is approved); a master key version, highlighted
  (32 random bytes made on the leader at genesis or rotation; reaches a node
  only as a wrap; taken back by a rotation); the envelope (AES-256-GCM under
  the version it names, random nonce, the version in clear, a replicated row).
  Arrows "seals it at rest", "opens the wraps addressed to it", "seals the
  values". Right, a dashed "one way only" note marked DERIVED; the wrap, "for
  whom" (fresh P-256 key, ECDH, HKDF-SHA256, AES-256-GCM; AAD cluster, node
  uuid, fingerprint, version; opens only for the node it names, with the key it
  was approved for), tied to link 3; the envelope, "as what, and where" (AAD
  cluster, name, version, position; opens only as the value it was written
  as), tied to link 4. A band: SHIPPED IN 1.19.0 behind `skv_secrets`; the
  binding cases closed unit tests, NO PUBLIC CHECK; no plaintext in any row
  TESTED, K6, NOT IN THE NIGHTLY. Placed at the end of *A wrap is not an
  envelope*, where the bindings are argued.
- **rests on:** The links and the table - shipped, the store's design and the
  1.19.0 release notes. The one-way property - derived. The crypto suite and
  both AADs - shipped, the design's crypto suite. The binding cases - unit
  tests outside the public tree. K6 - tested, `topology/34_skv_store.sh`, not
  in the nightly.

### Figure 3.02.3 - `img/p3-02-versions.svg`

- **alt:** a timeline in which version n and version n+1 overlap, with the five
  steps of a rotation and the rule that n+1 is never sealed under n
- **caption:** A rotation with two versions side by side: n+1 wrapped for every
  approved node, the re-seal once every member holds it, n retired after the
  overlap, its recovery wrap possibly kept - the refusal, the reads and the end
  state tested, the order shipped - and no chain, n+1 never sealed under n.
- **shows:** Two bars, version n and version n+1, overlapping, with five
  numbered event lines. Under them, the steps with a mark each: 1 n+1 made and
  wrapped for every approved node and nobody retired, SHIPPED; a second
  rotation refused meanwhile, TESTED, K12; 2 every member reports holding n+1,
  only then the re-seal, SHIPPED - THE ORDER; 3 re-seal in batches, reads never
  fail, TESTED, K12; 4 no envelope names n and the overlap (300 s by default)
  has passed, SHIPPED; 5 n retired, wraps and canary deleted in one
  transaction, every node drops it, TESTED, K12: THE END STATE; its recovery
  wrap may be kept, SHIPPED - NO PUBLIC CHECK. A warn-coloured box: no chain,
  n+1 appears only in wraps under node keys and the recovery wrap, and under a
  version only its values, canary and CA key - SHIPPED - THE DESIGN'S RULE. A
  band: K12 is not in the nightly; a lower cluster rotating and retiring its v1
  is, in the `hier` suite. Placed at the end of *No chain*, after its signpost.
- **rests on:** The steps, the overlap and its default - shipped, the design's
  key versions and the 1.19.0 release notes. The marks - K12 of
  `topology/34_skv_store.sh`, read from its text (tested where it asserts; the
  order and the recovery wrap shipped, see `ex/p3/02-versions-overlap/`). The
  no-chain rule - shipped, the design. The `hier` rotation - H8 of
  `hier/80_skv_link_tls.sh`, run `20261204-080407`.

### Figure 3.02.4 - `img/p3-02-boot-canary.svg`

- **alt:** a restart in four steps from the node's own disk, beside what the
  node says when each link does not open
- **caption:** The canary at boot: a node opens its key, its own wraps and each
  version's canary from its own disk, holds what passes and says which;
  beside it, what it says when a link does not open - a failed canary, a key it
  cannot open or has lost, a missing wrap - with the one case a script tests
  and the one still in design.
- **shows:** Left, four numbered steps with arrows: read `node.key` (opened with
  the app key when encrypted); open its own wraps (from its own copy of the
  table); open each version's canary (a fixed text sealed under that version);
  hold the versions that pass, highlighted (and say which, in `yt_info`).
  "Nothing is asked of the network", and TESTED: the canary ok after genesis
  (K3), the leader restarted holding v1 (K10). Right, five cases from the
  chapter's restart table: a canary does not open, warn-coloured, SHIPPED - A
  REPLACED KEY: DESIGN, IN NO SCRIPT; `node.key` encrypted and no app key,
  SHIPPED; `node.key` missing, SHIPPED; the current version's wrap missing,
  SHIPPED; no wrap at all for this node's key, highlighted, TESTED (K1, K3). A
  band: two version-1 keys would fail each other's canary, ASSERTED; the
  script not in the nightly; SHIPPED IN 1.19.0, OFF BY DEFAULT. Placed at the
  end of *Fail at boot, not at first read*, after its signpost.
- **rests on:** The restart and its cases - shipped, the design's restart
  section, reworded. The marks - K1, K3 and K10 of `topology/34_skv_store.sh`,
  read from its text; the replaced key - design, the design's test plan. The
  split-brain case - asserted, the design's reasoning.

## 3.03

### Figure 3.03.1 - `img/p3-03-two-keys.svg`

- **alt:** the app key, the node key and the master key version as three
  questions, beside the four reasons the cluster's key is not the app key
- **caption:** Why two keys: the app key answers for the operator on one box
  and cannot be taken back, the node key names the box, and the master key
  version names the cluster's current holders - withdrawn in-band, held only by
  approval, apart from the app key and the backup, the one cluster-wide key,
  made on the leader by the operator's genesis.
- **shows:** Top, three columns, one per key, each headed by its question in
  the chapter's words. The app key, "is this the operator, on this box?":
  reaches a box out of band, opens that node's own `node.key`, authenticates
  `ytctl` to its daemon, answers nothing between nodes, not taken back in-band;
  a fact the host keeps. The node key, "which box is this?": made by the node
  at first start, P-256; its fingerprint approved, recorded, wrapped for and,
  with `peer_tls`, certified; taken back by retiring the node. The master key
  version, highlighted, "is this box a current holder?": made on the leader,
  reaches a node only as a wrap, opens every value sealed under it, a returning
  node proves with it, taken back in-band by rotation. Under them, four
  numbered boxes, the design's premises: revocation; membership as an approval,
  not a file (the store needing an app key marked SHIPPED); separation, a
  leaked app key and a stolen backup opening nothing; and one key for the
  cluster, highlighted as the reason with the most weight - each ASSERTED. A
  wide box: made once on the leader by `ytctl --skv-genesis`, from the
  operating system's generator, the operator never handling the bytes; not by
  a leader on seeing the store on, not offline on every box (ASSERTED); TESTED
  (K2 to K4). A band: the three questions DERIVED; K2 to K4 not in the
  nightly; SHIPPED IN 1.19.0, OFF BY DEFAULT. Placed at the end of *Why a
  master key at all*, where the premises are argued.
- **rests on:** The three questions - derived, this book's reading of the
  design's comparison of the keys, reworded for the current build. The roles of
  each key - shipped, the store's design and the 1.19.0 release notes. The four
  premises and the choice of who makes the key - asserted, the design's
  reasoning. Genesis on the leader, once - tested, `topology/34_skv_store.sh`
  K2 to K4, read from its text, not in the nightly.

### Figure 3.03.2 - `img/p3-03-handoff.svg`

- **alt:** a node, the leader and the operator in five steps, from an offered
  public key to a version held, with the master key travelling only in a
  replicated row
- **caption:** How a node comes to hold the master key: it offers its key, the
  leader holds it pending, the operator compares and approves, the node proves
  possession and the leader wraps for the key it recorded, and the wrap arrives
  in a replicated row that the node opens and checks against its canary -
  nothing in the reply.
- **shows:** Three lanes - the node, the leader, the operator - and the five
  numbered steps: 1 the node offers its public key, at the join gate or by
  enrolling; 2 the leader holds it pending and refuses for now (single-use
  challenge, expiry, fingerprint); 3 the operator, highlighted, compares the
  fingerprint the leader shows with the one the node prints, and approves with
  `yt_approve` or the tool's approve command, "the one person's step"; 4 the
  node asks again with a signature over the challenge and both identities, and
  the leader consumes the entry only if approved, the key the approved one, the
  signature valid and no other node with that fingerprint, then records the
  fingerprint and keeps the public key in one transaction; a dashed arrow back,
  "the reply: no key material"; the leader, highlighted, wraps every live
  version for the key in its own record, never for a key a peer published,
  marked THE RULE: SHIPPED - NO TEST AIMED AT A REFUSAL. A full-width row: the
  wrap as a row of the configuration table, replicated with quorum, durability,
  repair and leader-only writes. 5 the node, highlighted, checks the
  authenticated data against itself, opens the version's canary, and holds the
  key, marked THE CHECK: SHIPPED, CLOSED UNIT TESTS. Beside step 5, what the
  public scripts show: TESTED, K11 - NOT IN THE NIGHTLY (every other node
  enrolls, is approved, holds v1 and reads; a keyless leader wrapped for by a
  holder); TESTED IN THE NIGHTLY - THE HIER SUITE, S1; no script makes the
  comparison. SHIPPED IN 1.19.0, OFF BY DEFAULT. Placed at the end of *How a
  node gets it*, after its signpost. It differs from Figure 3.01.3, which draws
  admission and what the comparison buys: this one follows the master key from
  the approval to a held version.
- **rests on:** The five steps, the consumption checks, the one transaction,
  the reply without key material and the delivery by the configuration table -
  shipped, the store's design and the 1.19.0 release notes. The wrap only for
  the leader's record - shipped, no public assertion. The node's check -
  shipped, unit tests outside the public tree. K11 - tested,
  `topology/34_skv_store.sh`, read from its text (see `ex/p3/02-lost-links/`).
  S1 - tested, `hier/15_store.sh`, run `20261204-080407`, suite `hier` (see
  `ex/p3/03-enrolled-in-the-nightly/`).

### Figure 3.03.3 - `img/p3-03-restart.svg`

- **alt:** what a node holds locally in two halves, and the two things a
  restart settles: the versions from its own disk, and membership by the proof
  of an approved key
- **caption:** A restart by proof: the node holds its versions again from its
  own two halves, the key under `fs_dir` and the wraps in its database, with no
  peer and no quorum; and with the join gate on, an approved member asks to
  follow and is re-admitted by the proof of its key, with no operator.
- **shows:** Left, what a node holds: under `fs_dir`, a directory of its own
  (0700, `ytserv`'s OS user; `node.key`, PKCS#8, 0600, under the app key if
  given; the public key as PEM; a note of the key the leader approved); in its
  database, its wraps; in memory only, highlighted, every live version. Under
  them: no wrap and no master key anywhere else on disk, the two halves copied
  by different tools, a physical copy of the database taking the wraps and not
  `fs_dir`; SHIPPED. Arrows from both halves to the right. Right, what a
  restart settles: the versions, from its own two halves, one node or all at
  once, no peer, leader or quorum, SHIPPED, and TESTED, K10 (the leader
  restarted holds v1 by its canary), K10 NOT IN THE NIGHTLY; membership,
  highlighted, by proof with the gate on - stays a spare, asks to follow,
  re-admitted by possession and the leader's record, no operator - TESTED IN
  THE NIGHTLY: THE JOIN TEST, SECTION 11, and the proof under the current
  version SHIPPED - NO PUBLIC TEST: THAT FIXTURE MAKES NO MASTER KEY; a
  never-approved member comes back by itself, SHIPPED. A band: the restart door
  harmless for secrets, ASSERTED; the directory under `fs_dir` not named, the
  design documents differ. Placed at the end of *A restart needs nothing from
  the network*, after its signpost.
- **rests on:** The on-disk inventory - shipped, the store's design and the
  node key's design; directory name withheld. The local restart - shipped, the
  design's restart section; K10 - tested, `topology/34_skv_store.sh`, read from
  its text. The re-admission by proof - tested, the public join test, case 11,
  run `20261204-080407`, suite `topology-3` (see
  `ex/p3/03-readmitted-by-proof/`). The master-key proof - shipped; the join
  test runs no genesis. The never-approved member - shipped. The harmless
  door - asserted.

### Figure 3.03.4 - `img/p3-03-retired.svg`

- **alt:** a pause and a retirement side by side against the versions v1 to
  v3: the paused node keeps every version, the retired one keeps what it held
  and loses the next
- **caption:** Paused against retired: a paused node keeps its versions and is
  wrapped for a rotation anyway; a retired node keeps the versions it held and
  every envelope it has, and loses the next version, re-admission by proof and
  its certificates - until a fresh approval wraps it for the live versions only.
- **shows:** Top, a grid of v1, v2 and v3, the next rotation, behind a dashed
  divider, for two nodes: paused holds all three, v3 "held on resume: its wrap
  written anyway"; retired holds v1 and v2, "held, and kept", and v3 in the warn
  colour, "never wrapped for it", made by its retirement's own rotation. Below,
  three panels. Paused, maintenance: keeps its versions and record, re-armed by
  proof on resume with no operator; SHIPPED - NO PUBLIC SCRIPT AIMED AT A
  PAUSE. Retired, highlighted: `ytctl --skv-retire <uuid>` on the leader, one
  transaction deleting the record, kept key, wraps and certificates, the key
  revoked, a rotation, TESTED, K13; it keeps every version it held and every
  envelope, the converse printed, TESTED, K13; it loses the next version
  (TESTED, K13), re-admission by proof (DERIVED) and, with `peer_tls`, its seat
  on the transport (SHIPPED). Retired, coming back as a new member: fresh
  enrollment, approval and record, live versions only, the revocation entry
  removed, TESTED, K13. A wide box: what retirement cannot reach, the app key -
  a retired box keeps it, and through it no wrap written after the retirement,
  DERIVED. A band: K13 not in the nightly; SHIPPED IN 1.19.0, OFF BY DEFAULT.
  Placed at the end of *Paused keeps its key; retired loses the next one*.
- **rests on:** The pause - shipped, the design's paused, retired and
  re-admitted section, no public script. The retirement, its converse, the next
  version lost and the return - tested, K13 of `topology/34_skv_store.sh`, read
  from its text (see `ex/p3/01-retired-node/`); "live versions only" from the
  design. Re-admission lost - derived. The transport - shipped, chapter 15's.
  The app key - derived, from the no-chain rule and the retirement
  transaction.

## 3.04

### Figure 3.04.1 - `img/p3-04-unconfirmed.svg`

- **alt:** who the join gate asks - a runtime joiner only - and a node held
  Unconfirmed: visible to everyone, counted by no one, sent nothing
- **caption:** The gate and the Unconfirmed state: with the gate on, only a
  runtime joiner is asked - a member resuming from a pause, a spare asking to
  follow - and a cold start and the restart doors are not; a node held
  Unconfirmed pings and is listed, and is in nothing that counts or that
  carries rows.
- **shows:** Left, who the gate asks. The gate as one cluster setting, `skv`,
  a replicated configuration row, false by default, with it off a join
  unchallenged: TESTED IN THE NIGHTLY: OFF AND ON. Asked, highlighted: a
  member resuming from a pause, a spare asking to become a follower, a roster
  node that missed the cold start and climbs back from spare; TESTED IN THE
  NIGHTLY: REFUSED, HELD. Not asked: the cluster's own cold start, with no
  exemption for a joiner that claims to be part of one; an approved key
  restarting, re-admitted by proof; a key never approved, back by itself from
  pings; SHIPPED, the restart door TESTED. An arrow from the runtime join to
  the right. Right, Unconfirmed: visible (pings, `yt_info`, a pending entry;
  recorded Unconfirmed by the leader whatever it reports; on its own side
  Unconfirmed before it asks, asking again every ten seconds), SHIPPED;
  counted by no one (outside the quorum, no election, refuses to vote, not
  promoted by a ping; left out wherever a paused node is - the apply set, the
  commit count, the deputies, the name service, the server-function roster,
  the repair votes), SHIPPED; sent nothing (history, data, repair, transfer,
  relayed fetch refused), SHIPPED; highlighted, neither follower nor spare,
  because a spare receives replication, TESTED IN THE NIGHTLY. A band: one
  build across the cluster before the gate, ASSERTED; SHIPPED IN 1.19.0, OFF
  BY DEFAULT. Placed at the end of *Unconfirmed: visible to everyone, counted
  by no one*. It differs from Figure 3.01.3, which draws the admission
  sequence and what the comparison buys: this one draws who is asked and what
  a held node is kept out of.
- **rests on:** The setting, its default and who is challenged - shipped, the
  leader's admission design. The gate off and on, the refusal and the held
  node reaching neither follower nor spare - tested, the public join test,
  sections 1 and 2, run `20261204-080407`, suite `topology-3` (see
  `ex/p3/01-admission/`). The exclusion list and the serving-side refusals -
  shipped, the design. The restart door - tested, section 11 (see
  `ex/p3/03-readmitted-by-proof/`). The never-approved key - shipped. The
  one-build rule - asserted, the operator's rule.

### Figure 3.04.2 - `img/p3-04-signed-row.svg`

- **alt:** yt_approve on the leader in two steps - the leader's signature,
  then the row written and handed back by the trigger to be checked and
  armed - beside what a change of leader keeps
- **caption:** The approval as a signed row: the leader signs the entry it
  holds, the row is written, and the trigger has the leader check and arm it -
  the arming is the decision and the row the record; across a change of
  leader the entry keeps its challenge, and only an approval signed under the
  master key stays armed.
- **shows:** Left, three numbered steps under the operator's act
  (`select yt_approve('<uuid>')` on the leader, or the tool's approve command,
  which shows uuid, fingerprint and expiry, asks, and is refused on a
  follower). 1, highlighted: the leader signs - HMAC-SHA256 over a
  length-prefixed transcript, `domain label | key id | challenge | expiry |
  uuid | fingerprint`; the key id a master key version by HKDF, or the
  leader's process key; the key never leaving `ytserv`'s memory. 2: the row
  written and handed back - the trigger refuses a non-local connection, hands
  the value to the leader, refuses unless checked and armed; under a divider,
  the refusal reasons, "changing nothing"; TESTED IN THE NIGHTLY: A BAD MAC, A
  FOLLOWER, and OTHERS: SHIPPED. 3, highlighted: consumed at the next ask
  within ten seconds, the row gone, the age check, the fingerprint recorded;
  TESTED IN THE NIGHTLY: ADMITTED WITHIN 120 S. Right, a change of leader:
  with a synced table the rows adopted on the next leader's first sweep; a
  pending entry keeps its challenge and expiry, TESTED IN THE NIGHTLY; an
  approval under the master key stays armed, highlighted, SHIPPED - NO PUBLIC
  TEST; an approval under a process key back to pending, approved again,
  admitted, TESTED IN THE NIGHTLY; without a synced table the rows go with the
  leader, SHIPPED. A band: the arming is the decision and the row the record,
  a hand-written row admitting nothing, TESTED IN THE NIGHTLY; whoever may
  write `yt_config` on the leader may approve, TESTED IN THE NIGHTLY; SHIPPED
  IN 1.19.0, OFF BY DEFAULT. Placed at the end of *The approval is a signed
  row, written as SQL on the leader*, after its signpost.
- **rests on:** The two steps, the transcript, the key id, the trigger and the
  refusal reasons - shipped, the leader's admission design and the 1.19.0
  release notes. The bad MAC, the follower, the SQL approval, the record and
  the change of leader with a process-key approval - tested, the public join
  test, sections 9 and 12, run `20261204-080407`, suite `topology-3` (see
  `ex/p3/04-signed-approval/`). A master-key approval surviving the change -
  shipped; that fixture runs no genesis. The hand-written row - tested,
  section 7. The privilege - tested, the public privilege test, same run (see
  `ex/p3/01-doors/`).

### Figure 3.04.3 - `img/p3-04-ca-per-version.svg`

- **alt:** a CA per master key version, its key sealed under that version,
  and a certificate per approved node per version made from the leader's
  record of the approved key, with no request from the node
- **caption:** The cluster's CA: one per master key version, its key sealed
  under that version, and a certificate per approved node per version, made
  from the public key in the leader's record rather than from a request - so
  a certificate can only name a key an operator approved.
- **shows:** Left, the approved-key record (uuid mapped to `SHA256:` and the
  fingerprint, the public key beside it with the store on, written by the
  leader alone), TESTED IN THE NIGHTLY. Right, two columns, v1 made at genesis
  and v2 at a rotation, highlighted; each "seals its key" into its CA (a
  self-signed P-256 certificate naming the cluster and the version, its
  private key an envelope under that version beside the store's values),
  which "signs" a certificate per node of that version, highlighted (public
  key the approved key from the record, no request; common name and DNS name
  the uuid; signing key usage; client and server use), SHIPPED, READ FROM THE
  BUILD. A line from the record into both certificates, "issued for the key
  the operator approved". Below, a rotation: both CAs trusted while it lasts,
  every node holding a certificate of each, the first CA and its certificates
  retired once every member confirms the new one; TESTED ONCE - THE PUBLIC
  MUTUAL-TLS SCRIPT, NOT IN THE NIGHTLY. Two boxes: when they are made
  (genesis, rotation, the backlog once `peer_tls` is on), TESTED ONCE: THE CA
  OF V1, ONE PER NODE and TESTED IN THE NIGHTLY: EVERY HIER NODE HOLDS ITS V1;
  what `peer_tls` stands on (`skv`, `skv_secrets`, a synced table, an app key
  per node, all off or absent by default), SHIPPED. A band: a retired node's
  certificates deleted and its key revoked, chapter 15's; SHIPPED IN 1.19.0,
  OFF BY DEFAULT. No validity period is drawn. Placed at the end of *The CA
  is a cluster secret, one per master key version*, after its signpost.
- **rests on:** The CA per version, its sealed key and the certificate per
  approved node - shipped, the store's design, built section. What a
  certificate carries and its issue from the record without a request -
  shipped, read from the build; its shape shown on throwaway keys in
  `ex/p3/04-certificate-shape/` (simulated). The CA of v1, one certificate
  per node and the rotation - tested once, the public mutual-TLS script M1,
  M2, M8, not in the nightly (see `ex/p3/04-mutual-tls-script/`). Every hier
  node holding its v1 certificate - tested, `hier/15_store.sh` S2, run
  `20261204-080407`, suite `hier` (see `ex/p3/02-app-key-per-node/`). The
  record - tested, the public join test, sections 8b and 9. The
  prerequisites - shipped, the store's configuration.

### Figure 3.04.4 - `img/p3-04-countersign.svg`

- **alt:** a lower cluster and an upper cluster: the lower offers its CA, the
  upper's operator approves it by fingerprint, the upper countersigns it, and
  the lower keeps the countersigned CA beside its own
- **caption:** Across a link the approval is the same act one level up: the
  lower's CA waits on the upper's leader, the operator approves it by
  fingerprint, the upper countersigns it and sends its roots, and the lower
  takes only what chains to the root it pinned, keeping its own self-signed
  CA beside the countersigned one.
- **shows:** Two lanes, the lower cluster and the upper. At the top, the set-up
  with the tool's link commands from both ends (the upper's root and the
  lower's line printed, the root pinned, the approval printed), TESTED IN THE
  NIGHTLY. 1: the lower offers its self-signed CA with a proof of its key, its
  sign-in refused until approved, TESTED IN THE NIGHTLY; an arrow to the
  upper's pending entry named by the lower zone's uuid, TESTED IN THE NIGHTLY.
  2, highlighted: the upper's operator approves with the same SQL or approve
  command given the lower CA's fingerprint, another key refused, the record
  naming the zone's CA; TESTED IN THE NIGHTLY. 3: the upper countersigns the
  lower's CA under its current version and sends its live roots, each
  cross-signed by the one before; TESTED IN THE NIGHTLY: COUNTERSIGNED, THE
  ROOT HELD ON EVERY LOWER NODE. An arrow back to the lower, highlighted: it
  takes only what chains to its pinned root, nothing without a pin, keeps the
  countersigned CA as a row of its own beside its self-signed CA; SHIPPED.
  Below: rotations keep the chain (a lower's new CA countersigned by
  continuity, its old key revoked on the upper, the upper's old version
  retired only once every lower is countersigned by the new one), TESTED IN
  THE NIGHTLY; neighbours under one upper need no approval, TESTED IN THE
  NIGHTLY, with no common upper SHIPPED; each sign-in proves the CA's key once
  over the last handed challenge, SHIPPED. A band: a link refused unless
  `skv_secrets` and `peer_tls` are on in both, no master key crossing it;
  SHIPPED IN 1.19.0. Placed at the end of *Across a link the upper
  countersigns the lower's CA*. It differs from chapter 02's figures, which
  draw the key chain inside one cluster: this one draws the trust carried
  between two.
- **rests on:** The mechanics - shipped, the store's design (links, the
  hierarchy) and the 1.19.0 release notes. The set-up, the refused sign-in,
  the pending CA, the refused and the given approvals, the countersignature
  and pinned root, the neighbours under one upper - tested,
  `hier/15_store.sh` S3 to S5; the rotations - tested,
  `hier/80_skv_link_tls.sh` H8 and H9; run `20261204-080407`, suite `hier`,
  30 and 15 checks (see `ex/p3/02-linked-clusters/`). The chain check against
  the pin, the separate row, the single-use challenge and neighbours with no
  common upper - shipped, no assertion in that fixture.

## 3.05

### Figure 3.05.1 - `img/p3-05-mirror.svg`

- **alt:** the store as rows of the configuration table, written by the
  leader alone and committed to every node, and each node's etcd holding a
  local, read-only mirror of those rows under /secret/ beside the ordinary
  broadcast keys
- **caption:** SecretKV names a mirror: the leader alone writes a store row,
  a quorum commit carries it to every node's `yt_config`, and each node writes
  its own mirror under `/secret/` from its own rows - local, local only, read
  only - while ordinary etcd keys are broadcast; below, what the KV adds and
  what a vault would.
- **shows:** Left, the store: the leader writes a store row, alone, as a
  cluster transaction, a quorum commit carrying it to every node, never sent
  across a link, SHIPPED IN 1.19.0; an arrow down to `yt_config` on every
  node, the same rows - envelopes, wraps, public keys, canaries, names; no
  plaintext value; surviving a restart of every node; a diverged copy
  repaired; the one authority - SHIPPED, NO VALUE IN ANY ROW: TESTED, NOT IN
  THE NIGHTLY; below it, who reads which - every consumer but the proxy gets
  plaintext from `ytserv`, the proxy alone reading `/secret/`, DERIVED.
  Right, `etcds` on every node: ordinary keys a shared broadcast store (any
  node puts, sent to every peer, last write received wins, memory only),
  SHIPPED, A PUT READ ON A PEER: TESTED IN THE NIGHTLY; an arrow from the
  table to `/secret/`, this node's mirror, highlighted - written from its own
  rows, every row but the genesis record, local, local only, read only; A
  REMOTE GET AND RANGE REFUSED: TESTED, NOT IN THE NIGHTLY; WATCH, SNAPSHOT,
  HASH, A CLIENT WRITE: SHIPPED; a lost or empty mirror loses nothing,
  written again from the rows, SHIPPED. A band: no separate vault to deploy,
  no second process, quorum or lifecycle, DERIVED; not a vault's features -
  no access list over the namespace, etcd users and roles DESIGN, NOT BUILT;
  no value that expires by itself, no policy per secret, no dynamic secrets,
  no remote read. Placed at the end of *"SecretKV" names a mirror; the store
  is a config table*, after its signpost.
- **rests on:** The single writer, the commit, the durability, the repair,
  the catalog rule and the mirror's three rules - shipped, the store's design
  and the 1.19.0 release notes. The broadcast store - shipped, `etcds`' own
  documentation; a put read on a peer and a late node's next put - tested,
  the nightly's etcd script, run `20261204-080407`, suite `topology-3` (see
  `ex/p3/05-etcd-kv-surface/`). No value in any row and the remote get and
  range - tested, the store's script K6 and K9, not in the nightly (see
  `ex/p3/01-backup-is-ciphertext/`). The rewrite of a lost mirror - shipped,
  1.21.10. The one consumer of the mirror - derived. No separate process -
  derived; the access list - not built; dynamic secrets - derived from
  absence.

### Figure 3.05.2 - `img/p3-05-envelope.svg`

- **alt:** the envelope's bytes - format, key version, nonce, ciphertext,
  tag - above the authenticated data the opener rebuilds from the envelope's
  place, and the four substitutions that data refuses
- **caption:** The envelope and its binding: a format byte and the key
  version in clear, a random nonce, the ciphertext and the tag; the
  authenticated data - label, cluster, name, version, term and sequence - is
  not stored but rebuilt from where the envelope is found, so another name,
  cluster, version or position fails the tag, and a truncated envelope or an
  unknown format never reaches the cipher.
- **shows:** Top, a byte strip, SHIPPED: format (1 byte) and key version (4
  bytes) in the accent colour and marked in clear, with the reason - a node
  picks the key, a rotation finds what to re-seal; nonce (12 random bytes);
  ciphertext (AES-256-GCM under the version named); GCM tag (16 bytes).
  Middle, highlighted, the authenticated data, not stored, rebuilt from where
  the envelope is found: domain label, cluster uuid, secret's name, key
  version, term and sequence; DERIVED. An arrow down to four boxes, refused
  by the tag: another name, another cluster, another version (the clear field
  edited sends the opener to the other key, and it fails there), another
  position highlighted (an old value written back over a newer one); SHIPPED -
  EACH A UNIT TEST IN THE CLOSED TREE; THE PUBLIC CHECK IS END TO END AND
  COARSER. Beside them, before any decryption: a truncated envelope, an
  unknown format byte, SHIPPED. A band: a master key rotation re-seals with a
  new nonce at the new position; the second format holds a value's rotation
  as one payload sealed whole, and finishing writes the first format back,
  SHIPPED. Placed at the end of *The envelope, and the four substitutions its
  AAD refuses*, after its signpost. It differs from chapter 02's comparison
  of the two sealed formats: this one draws the binding.
- **rests on:** The layout, the cipher, the contents of the authenticated
  data, the four refusals and the two structural ones, the second format and
  the re-seal - shipped, the store's design, unit tests in the closed tree.
  The rebuild from the place - derived from the format. The four refusals
  shown working on a model - simulated, `ex/p3/05-envelope-binding/`.

### Figure 3.05.3 - `img/p3-05-places.svg`

- **alt:** where each copy of a secret is: the configuration table, the
  cluster WAL, the etcd mirror and a backup holding ciphertext and plain
  names, node.key sealed under the app key, and plaintext only in ytserv's
  memory and the operator's 0600 file
- **caption:** Where each copy is, and in what form: every place the rows
  are - the table, the cluster WAL, the mirror, a backup - holds ciphertext
  and plain names; `node.key` is sealed under the app key; plaintext is in
  `ytserv`'s memory and in a file the operator asks for, and the public checks
  search the rows, the function's tables and the bridge's logs for it.
- **shows:** Left, everywhere the rows are, four boxes: the configuration
  table (every node), the cluster WAL in `fs_dir` (the same rows, as
  committed), the etcd mirror `/secret/` (the same rows but the genesis
  record), a backup or physical copy (the table's rows); under them, what
  each holds - envelopes, wraps, public keys, canaries, names in plain,
  SHIPPED; NO VALUE IN ANY ROW OF ANY NODE: TESTED, NOT IN THE NIGHTLY; the
  raw bytes of the WAL and an etcd snapshot searched, DESIGN - STILL
  UNWRITTEN. Then `node.key` under `fs_dir`, sealed under the app key when
  there is one, SHIPPED. Right, the plaintext, highlighted: `ytserv`'s memory
  (the live master key versions, a value while it is used, a zeroed buffer,
  not dumpable with an app key, the price of every node serving a secret),
  SHIPPED; a file the operator asks for, one value, mode 0600, SHIPPED.
  Below, searched for and not found: a value a server function read, in no
  table, TESTED, NOT IN THE NIGHTLY; the bridge's password in no row and no
  log, plain or URL-encoded, TESTED: A SCRIPT RUN BY HAND, NO RUN CITED. A
  band: the names are the one plaintext the rows carry, on the wire too while
  the peer transport is plaintext, so a name should say nothing a reader of
  the table should not learn, DERIVED; every other copy needs a wrap the
  node's own key opens; A FOLLOWER WITHOUT THE WRAP SAYS SO, AND A READ THERE
  IS REFUSED: TESTED, NOT IN THE NIGHTLY. Placed at the end of *Where the
  plaintext is, place by place*.
- **rests on:** The at-rest table, `node.key`, memory and the 0600 file -
  shipped, the store's design. No value in any row - tested, K6; the
  follower without the wrap - tested, K3 and K5 (see
  `ex/p3/01-backup-is-ciphertext/`, `ex/p3/02-lost-links/`); the function
  path - tested, the function-secret script R4 (see
  `ex/p3/01-function-secrets/`); the bridge - tested, the bridge script B5,
  run by hand (see `ex/p3/05-bridge-password/`); none in the nightly. The
  byte search - design, chapter 01's. The advice on names - derived.

### Figure 3.05.4 - `img/p3-05-paths.svg`

- **alt:** the four paths that hand out a plaintext value - ytserv in
  process, a server function by its list, the operator over the socket, the
  proxy from the mirror - and who each admits, beside SQL and etcd clients
  that get nothing and the plaintext view that is not built
- **caption:** Authorization is the path: a loopback connection names no
  caller, so a value reaches plaintext only through `ytserv` in process, a
  server function's `SECRET.get` for a listed name, the operator's get over
  the socket, or the proxy opening the mirror with its own wrap; SQL returns
  nothing, an etcd client gets ciphertext or nothing, and a plaintext view is
  design.
- **shows:** A top bar: a loopback connection names no caller, so the path
  decides, ASSERTED. Left, four highlighted paths with whom each admits:
  `ytserv` itself, opened in process by name (a bridge's password, a database
  password, the object store's keys), `ytserv`'s own code, SHIPPED IN 1.19.0;
  a server function, `SECRET.get` for a name in its list, into that
  interpreter only, whoever may write the function table, SHIPPED IN RPPD
  0.2.16, THE LIST CHECK: TESTED, NOT IN THE NIGHTLY; the operator, the tool's
  get over the unix socket, MACed under the app key, a 0600 file or printed,
  whoever reaches the socket - `ytserv`'s OS user, root - and holds the app
  key, SHIPPED; the proxy, its own wrap and the envelopes from `/secret/` on
  the loopback of its host, opened in its own code, an approved member for
  the secrets it lists, SHIPPED IN 1.21.7, NO PUBLIC TEST AIMED AT ITS
  ENROLLMENT. Right, what hands out nothing: SQL, SHIPPED; an etcd client on
  the node, ciphertext and no key, DERIVED; an etcd client elsewhere, a
  remote get and range refused, TESTED, NOT IN THE NIGHTLY; in the warning
  colour, a plaintext view for local callers with the etcd users and roles to
  check, DESIGN - NOT BUILT. A band: the floor is the node's superuser - the
  socket and the 0600 file keep other OS users out, not `ytserv`'s user or
  root; until the view exists the four paths are the whole list, ASSERTED.
  Placed at the end of *Authorization is the path a value takes, because
  loopback is not identity*.
- **rests on:** Loopback is not identity - asserted, the store's design. The
  paths and their versions - shipped, the design, the 1.19.0 and 1.21.7
  release notes and `rppd` 0.2.16. The list check - tested, the
  function-secret script R2 and R3, not in the nightly (see
  `ex/p3/01-function-secrets/`). The remote refusals - tested, K9 (see
  `ex/p3/01-backup-is-ciphertext/`). The etcd client on the node - derived.
  The view and the users and roles - design, not built. The floor - asserted,
  as chapter 01.

## 3.06

### Figure 3.06.1 - `img/p3-06-place.svg`

- **alt:** signon as a crate inside a site's back office with the site's own
  database, the services that enforce what it decides on one side, and the
  cluster's secret store of the box half on the other, offering the host's
  data key
- **caption:** `signon`'s place: a crate a site's back office mounts, with
  its tables in the site's own database; it says who the caller is and the
  services of chapters 09 to 11 enforce; the box half's secret store is named
  as the source of the host's data key, in release 1.2.0; an etcd server
  depends on `signon`, and its use inside YT is design.
- **shows:** Top, authentication is signon's and authorization the services',
  ASSERTED. Middle, a site's back office with the crate highlighted inside it:
  a crate, not a service - its schema applied at startup, its state from the
  environment, its router under a path of its own; registration,
  verification, password sign-in, sessions, reset, OAuth2 and OIDC, SAML 2.0,
  service accounts; SHIPPED IN 1.1.0, ON THE PUBLIC REGISTRY. Below it the
  site's own database - accounts, sessions, roles, events; nothing shared
  between sites but the code; SHIPPED. Left, the box half: the cluster's
  secret store, named by the crate's documentation as the host's store for
  YT, ASSERTED; a dashed arrow from the host's data key (32 bytes or more,
  keys a mailed code, derives the PKCE verifier), SHIPPED IN 1.2.0,
  PUBLISHED. Right, the services of chapters 09 to 11: `ytproxy` rewrites a
  statement, a row-level policy compares with signon's SQL half, an etcd
  server checks key ranges; what crosses is who the caller is, the account
  and roles read again on every request, SHIPPED. A band: an etcd server
  depends on signon, never the reverse, ASSERTED; in `etcds`' auth feature an
  etcd user is a signon account and its token a session, SHIPPED IN ETCDS; in
  YT, signon's tables in the cluster's database, synced, DESIGN - THE CLUSTER
  DOES NOT TURN IT ON; the LLM guardrail, DESIGN - BUILT LATER. Placed at the
  end of *`signon` is a crate, and it solves half the problem*.
- **rests on:** The crate's shape and what it brings - shipped, the crate's
  README and the 1.1.0 release notes. The division of labour and the dependency
  direction - asserted, the crate's README. The data key - shipped, `signon`
  1.2.0 on crates.io (2026-11-29) and its release notes; the secret store as its
  source in YT - asserted, the crate's documentation. The `etcds` side -
  shipped, `etcd/agent.md`; adoption in YT - design.

### Figure 3.06.2 - `img/p3-06-one-answer.svg`

- **alt:** the requests that could tell an address with an account from one
  without, and the single answer each gets: 201, 200, one 401, the same time,
  503 to everyone, and the one answer that says why
- **caption:** What a rejected caller learns: registration and the two mail
  requests answer alike whatever the address, every credential failure is one
  `401` with one code, a missing account still costs an argon2 verification,
  a failing relay refuses everyone, and only a new password is told why.
- **shows:** Rows of request and answer, each marked. Register an address,
  taken or not: 201, the same body, SHIPPED. Resend verification or ask for a
  reset: 200 always, SHIPPED. Sign in and fail any check - no account, a wrong
  password, unverified, suspended, a bad token: one 401, one body, one code,
  the code the same in six languages, SHIPPED; THE CODE PER LANGUAGE: TESTED,
  CRATE UNIT TEST IN THE NIGHTLY. How long a refusal takes: with no account
  argon2 still runs against a real hash computed once per process and never
  matched, SHIPPED; SHOWN ON A MODEL WITH THE SAME ARGON2 CRATE: SIMULATED. Any
  of the three mail endpoints with the relay's health check failing: 503 to
  every caller, decided before any lookup, SHIPPED. Highlighted, choosing a
  new password, the one answer that says why: too short, too long or the
  address, SHIPPED; THE POLICY: TESTED, CRATE UNIT TEST IN THE NIGHTLY. A
  second registration from one browser: 409 on the cookie alone, set on every
  registration answer, SHIPPED. A band: a rejected caller learns nothing about
  whether an address has an account, ASSERTED - NO PUBLIC CHECK. Placed at
  the end of *One answer for every rejection*, after its signpost.
- **rests on:** The answers and the decoy - shipped, the crate's design and
  README. One code per language - tested, `i18n` unit tests, `deps` run
  `20261204-050027` (see `ex/p3/06-one-code-six-languages/`). The policy -
  tested, `password::tests::policy`, the same run (see
  `ex/p3/06-password-policy/`). The decoy evening out the time - simulated,
  `ex/p3/06-timing-decoy/`. The browser mark - shipped. The absence of a leak
  - asserted.

### Figure 3.06.3 - `img/p3-06-session.svg`

- **alt:** a session from the route it came in by, through the cookie the
  browser holds and the row that keeps only its hash, the account read again
  on every request, to the six ways a session ends
- **caption:** A session's life: the browser holds 32 random bytes and the
  table their SHA-256, a handle and the route in; every request finds the row
  by the hash and reads the account and its roles again; signing out, ending
  one or the others, a password change, a reset, a connection's sessions and
  a sweep end it.
- **shows:** Three steps left to right. A route in - a password, a
  verification link, a reset, a provider, a customer connection, a caller
  that is not a browser (a token, no cookie) - recorded on the session,
  SHIPPED. What is minted: the browser's cookie, 32 random bytes, HttpOnly,
  SameSite=Lax, Secure, root path, SHIPPED; highlighted, the sessions table's
  row - the cookie's SHA-256, never the cookie, a separate uuid handle, the
  route in, the client's address and user agent, SHIPPED. Every request: the
  row found by the hash, no comparison in code; the account and its roles
  read again, so a suspension, a revoked role or a sign-out of every device
  takes effect on the next request; without a browser, the identity check
  and last seen written at most once a minute, SHIPPED. Below, how it ends,
  six boxes: signing out deletes the row; the person ends one (scoped to the
  caller in the SQL) or the others; a password change ends every other; a
  reset ends all, highlighted; every session one connection minted, one
  statement; an optional task sweeps expired rows. ALL SHIPPED - NO PUBLIC
  CHECK EXERCISES A SESSION. A band: a signed token carrying verification and
  roles would stay valid until it expired, AVOIDED - NOT BUILT; a reader of
  the table gets hashes and no cookie that works, SHIPPED. Placed at the end
  of *Sessions are rows, and the cookie is not one of them*.
- **rests on:** Every mechanism - shipped, the crate's README, design and
  schema descriptions. The signed token as a shape avoided - the crate's
  design. No public check - derived, chapter 19 and the public suite's
  scripts.

### Figure 3.06.4 - `img/p3-06-tables.svg`

- **alt:** signon's tables one per row, each with the secret material it
  keeps and its form written beside it - argon2id, SHA-256, keyed, in the
  clear or none - with the accounts row highlighted
- **caption:** What each table keeps, and in what form: the password as
  argon2id, every token and cookie as SHA-256, a mailed code keyed under the
  host's data key in release 1.2.0, the unsubscribe token in the
  clear, and the tables that hold no secret at all.
- **shows:** A grid, one table per row, its form in words in a coloured
  label. Accounts, highlighted: the password ARGON2ID (empty for an account
  that signs in only through a provider), the address PLAIN (unique,
  lowercased, trimmed, may be empty), the verification token SHA-256, a mailed
  code KEYED, SHIPPED - 1.2.0, the unsubscribe token IN THE CLEAR, and the
  sign-up and last sign-in address and time. Linked identities NONE; password
  resets SHA-256; sessions SHA-256 with the client's address and user agent;
  roles and grants NONE, read on every request; authentication events NONE,
  append only; OAuth states SHA-256, the PKCE verifier kept nowhere with a
  data key, SHIPPED - 1.2.0; pending sign-ins SHA-256, a mailed code KEYED,
  swept after an hour, THE CODE: SHIPPED - 1.2.0; browser marks SHA-256; list
  subscribers SHA-256 and the unsubscribe token IN THE CLEAR; the send log
  NONE. FROM THE SCHEMA'S DESCRIPTIONS: SHIPPED, THE KEYED CODES IN 1.2.0. A
  band: every secret handed out by mail or cookie is 32 random bytes stored as
  its SHA-256, chapter 01's rule; the unsubscribe token is the exception,
  because old mail must keep working, and it grants only turning that mail
  off. Placed at the end of *What the schema keeps, and the one secret kept in
  the clear*.
- **rests on:** The forms - shipped, the schema's column descriptions; the keyed
  code and the derived verifier - shipped, `signon` 1.2.0 on crates.io and its
  release notes, with their unit tests passing in the tree (see
  `ex/p3/06-keyed-code/`). The address's form - tested,
  `routes::tests::email_normalisation` (see `ex/p3/06-password-policy/`). The
  match to chapter 01's rule and the unsubscribe exception - derived and
  asserted, as in the chapter.

## 3.07

### Figure 3.07.1 - `img/p3-07-row.svg`

- **alt:** one service account as one row, with three ways in - a client
  secret and an API key kept as SHA-256, a PostgreSQL password kept as
  argon2 - all leading to one role and one set of groups, and a switch that
  closes them together
- **caption:** One row, three ways in: a client secret and an API key the
  crate makes and keeps as SHA-256, a password an administrator chooses and
  the crate keeps as argon2, each empty until set and each way switched on by
  itself; all three lead to one role and one set of groups, and the switch
  closes them together.
- **shows:** Left, the three ways: OAuth2 client credentials, a client secret
  the crate makes from 32 random bytes and shows once, KEPT AS SHA-256; an API
  key, a fixed prefix and 32 random bytes, made by the crate and shown once,
  KEPT AS SHA-256; a PostgreSQL password chosen by an administrator, with a
  minimum length of its own, KEPT AS ARGON2; each way off until the host turns
  it on, each by itself. Middle, highlighted, the one row: a unique name that
  is the OAuth2 client id, a colon refused; one PostgreSQL role; the groups
  LABAC sees it in, as a JSON array; three secret columns, each empty until
  set; a switch on by default; the time it was made and the time of its last
  rotation or switch; apart from the accounts of people; SHIPPED IN 1.1.0.
  Right, one role and one set of groups whichever way the program came in by,
  SHIPPED; switched off, every lookup asks for an enabled row, so all three
  ways close at once and the account leaves the proxy's list, SHIPPED. A line:
  ALL SHIPPED IN SIGNON 1.1.0, BEHIND A FEATURE THAT IS OFF BY DEFAULT - NO
  PUBLIC CHECK USES A SERVICE ACCOUNT. A band: an account is made switched on
  and with no credential, and nothing can sign in as it until a secret is set,
  SHIPPED. Placed at the end of *Three ways in, one row, and no way in until
  one is set*.
- **rests on:** The row, its columns and their forms - shipped, the crate's
  service-account schema and README. The ways off until turned on, each
  separately - shipped, the crate's configuration. One role and groups
  whichever way - derived, as in the status table. No public check - the
  public suite's README, and the nightly's `deps` run `20261204-050027`, which
  does not build the feature.

### Figure 3.07.2 - `img/p3-07-proxy.svg`

- **alt:** how each credential reaches a PostgreSQL role: a client secret and
  an API key through signon's checks to the row's role and groups in a host,
  and a PostgreSQL password through ytproxy's own verifiers to the account of
  that user name, read from signon on a timer
- **caption:** Two paths to a role: in a host, a token's current check and an
  API key's lookup both end at the row; on YT's path the proxy proves the
  password with its own verifiers, takes the user name as the account, and has
  its groups and ids from a timed read of the enabled list, while `signon`'s
  argon2 check goes uncalled.
- **shows:** Top lane, in a program that embeds signon: a client secret, as
  form fields or HTTP Basic, to the token endpoint (RFC 6749 4.4, a signed
  token), to the current check (the signature, then the row: on, not rotated
  since); an API key, the whole key on every use, looked up by its hash among
  enabled rows with no comparison in code; both into a highlighted box, the
  row's role and groups, read now and not taken from the token. SHIPPED IN
  SIGNON 1.1.0 - WHAT THE ROLE THEN OPENS IS THE HOST'S. Bottom lane, on YT's
  path through ytproxy: a PostgreSQL password, the program signing in to the
  proxy as a database user; highlighted, the proxy's own verifiers,
  SCRAM-SHA-256 it makes or a SCRAM verifier or md5 hash from a PgBouncer user
  list, TESTED - PROXY UNIT TESTS; the user name is the account, the signon service account of
  that name, SHIPPED IN YTPROXY; PostgreSQL, the statement held to what it may
  reach or, in the RLS mode, its connection entered for the account. Below,
  feeding the account box, the read on a timer from signon's database: every
  enabled account with the access lists, reachable ids and groups kept by name,
  a change with the next read, every id dropped when signon goes unread too
  long. Dashed, signon's own argon2 check of the password: a facility for an
  embedder that the proxy does not call, SHIPPED - NOT ON YT'S PATH. A band: the
  proxy proves who the program is and signon's row says what it may reach; the
  one call into the service-account side is the enabled list, SHIPPED IN
  YTPROXY; the column-encryption jobs sign in as an account of their own,
  SHIPPED - SIGNON 1.2.0. Placed at the end of *In the proxy, a machine
  is its database user name*, after its signpost.
- **rests on:** The token endpoint, the current check and the API key lookup
  - shipped, the crate's service-account source and README. The proxy's login
  against its own verifiers - tested, `ytproxy`'s `auth` and `pgbouncer` unit
  tests, `deps` run `20261204-050027` (see `ex/p3/07-proxy-login/`). The user
  name as the account, the timed read, the dropped ids and the RLS mode -
  shipped, `ytproxy/README.md` and its LABAC reader. The argon2 check not
  called - derived, a search of the proxy's source. The jobs' account -
  shipped, `signon` 1.2.0 on crates.io and its release notes.

### Figure 3.07.3 - `img/p3-07-person-program.svg`

- **alt:** a person and a program signing in as itself compared row by row -
  what proves it, what it holds, what is read on every use, its LABAC subject
  and what ends it - with a daemon that relays a person placed in the
  person's column
- **caption:** A person and a program side by side: a password or a provider
  against the program's own secret, a session against a token or a key looked
  up each time, a subject from mapping rules with a moving version against one
  built from the row at version 1, and a daemon that relays a person on the
  person's side.
- **shows:** A grid of five rows, the person (chapter 06) on the left, the
  program as itself (this chapter) highlighted on the right. What proves it: an
  address and a password kept as argon2id, or a provider; its own secret, a
  client secret, an API key or a PostgreSQL password. What it holds: a session
  row and its cookie, or without a browser a session token with no cookie; a
  signed token, or the API key itself looked up on every use. Read on every
  use: the account and its roles; its row, switched on and not rotated or
  switched since the token was issued. Its LABAC subject: mapping rules at
  sign-in, groups, labels, roles, a version every change moves and the
  embedder told through a hook; straight from the row, its groups, its one
  role, no labels, version 1 always, a change seen only by reading the row
  again. What ends it: signing out, a password change, a reset, a suspension;
  a rotation of any of its secrets, or the switch. SHIPPED IN 1.1.0 under the
  person; SHIPPED IN 1.1.0, BEHIND A FEATURE OFF BY DEFAULT under the program.
  Below, the other machine surface: a daemon that relays a person, an etcd
  server's Auth API, a person's address and password in and a session token
  out, with an arrow into the person's column; it proves a person's
  credentials and holds no service account, SHIPPED. A band: the two paths
  meet in nothing but the crate. Placed at the end of *The other machine
  surface: a daemon that authenticates people*.
- **rests on:** The person's column - shipped, chapter 06 and its status
  table. The program's column - shipped, the crate's service-account source
  and README; the subject at version 1 - shipped, as in the status table. The
  relay - shipped, the crate's README on sign-in without a browser, owned by
  chapter 06.

## 3.08

### Figure 3.08.1 - `img/p3-08-three-shapes.svg`

- **alt:** the three shapes of sign-in through a provider in one crate - the
  site's own process with seven social providers, protocol libraries a
  separate SSO service drives for a customer's identity provider over OIDC or
  SAML, and the broker that redeems the service's one-time tickets - with what
  each site receives and what it does with an address nobody vouched for
- **caption:** Three shapes, one question - who runs the protocol: the site's
  own process for seven social providers; a separate SSO service, on the
  crate's OIDC and SAML libraries, for a customer's identity provider; and on
  a federated site the broker, which runs no protocol and only redeems the
  service's one-time tickets.
- **shows:** WHO RUNS THE PROTOCOL, three columns. IN PROCESS - THE DEFAULT:
  the site's own process; seven social providers, GitHub, LinkedIn, Google,
  Apple, Amazon, Facebook and Microsoft; credentials from the environment or a
  live registry, a provider with none has no button; receives each provider's
  callback, Apple's as a cross-site form post; an address nobody vouched for
  gets a mailed code, then the account; SHIPPED. PROTOCOL LIBRARIES, NO
  ROUTES, highlighted: a separate SSO service drives the crate's OIDC relying
  party and its SAML 2.0 service provider on top of it, for a customer's own
  identity provider over OIDC or SAML; customer connections live in the
  service, so one service holds every SSO secret; the SAML verifier's use for
  a connection waits on an external review; SHIPPED IN THE CRATE, THE SERVICE
  ITSELF: ASSERTED. An arrow from it to THE BROKER - A FEDERATED SITE: buttons,
  discovery and enforcement come from the service; no provider protocol, no
  post from an identity provider, no mailed code; receives a one-time ticket,
  redeemed with the site's key and the cookie that names the starting browser;
  an address nobody vouched for gets an account with no address; SHIPPED. A
  band: federation is for several sites of one product, single sign-on between
  two products is not a goal; no YT source runs an SSO service, a broker or a
  ticket, and nothing here is measured. Placed at the end of *Three
  deployments in one crate, picked by a feature flag*.
- **rests on:** The three shapes and what each receives - shipped, the
  crate's README on SSO, its features and the broker's module documentation,
  as in the status table. The SSO service and its customer connections -
  asserted; the service was not read. The review gate - asserted, the crate's
  SAML module and README. No YT deployment, nothing measured - derived, as in
  the status table.

### Figure 3.08.2 - `img/p3-08-one-rule.svg`

- **alt:** how a provider's identity is resolved to an account in a fixed
  order - an existing link, then a connect request, then a vouched address
  only - and the two answers for an address nobody vouched for: a mailed code
  in process, an account with no address on a federated site
- **caption:** The order is the argument: an existing link, then a connect by
  whoever was signed in at the start, then only a vouched address. An address
  nobody vouched for gets a mailed code in process and an account with no
  address on a federated site, and never enters an existing account unproven.
- **shows:** A PROVIDER'S IDENTITY: THE PROVIDER AND ITS SUBJECT ID, NEVER THE
  ADDRESS. Three steps down the left, each with its outcome on the right. 1, an
  existing link wins: signs in to that account, whatever address the provider
  reports now. Not linked: 2, a connect request, someone signed in when the
  flow started, both ends proved in one browser: joins that account whatever
  address it reports; federated, a social identity only, a customer
  connection's identity never joins whoever is signed in, and a connect is no
  way around a domain's enforcement. No one signed in: 3, the address, a
  vouched one only: joins the account at that address or makes one with no
  password, an unconfirmed one becomes confirmed; a vouching provider that did
  not vouch for it is refused. A PROVIDER THAT NEVER VOUCHES - AMAZON,
  FACEBOOK, MICROSOFT, with THE SET: TESTED: in process, a mailed code, the
  identity joins an existing account only after it, wrong codes capped;
  federated, an account with no address, the reported one kept on the identity
  row only, for display; a typed address from a customer connection may create
  an account at that address and never enter one, 409 if one exists. A
  highlighted band: the one rule, an address nobody vouched for never enters
  an existing account. A line: THE ORDER AND BOTH ANSWERS SHIPPED - THE FLOW
  SUITE'S TESTS OF THEM NOT RUN IN ANY RUN READ. Placed at the end of *Two
  answers to an address nobody vouches for: a mailed code, or an account with
  no email*.
- **rests on:** The order - shipped, the crate's account resolution and its
  documentation. The broker's asymmetry, the code step, the account with no
  address, the typed address - shipped, the crate's routes and broker; their
  flow tests were not in a run read (`ex/p3/08-flow-suite/`). The set of three
  that never vouch - tested, the crate's unit test in the nightly's `deps` run
  `20261204-050027` (`ex/p3/08-provider-table/`).

### Figure 3.08.3 - `img/p3-08-checks.svg`

- **alt:** what each of four handlers checks before a provider's word reaches
  the account rules - a social provider's callback, a customer's OIDC
  connection, a SAML response and a broker's ticket - each check marked
  shipped, tested or asserted
- **caption:** Four doors, each with its own checks before a provider's word
  reaches the account rules: a state spent once and a PKCE pair at a social
  callback; a pinned issuer and the `id_token` verifier for a customer's OIDC;
  a configured certificate and a structural read for SAML; the site's key and
  the browser's cookie for a broker's ticket.
- **shows:** Four panels. A social provider's callback, IN PROCESS: the state,
  one row under its SHA-256 spent by the read that finds it, a replay, an old
  state or another provider's refused, SHIPPED; PKCE S256 where the provider
  takes it, Apple a nonce and a form post instead, TESTED; three providers
  never vouch and their address is no proof, TESTED. A customer's OIDC
  connection, IN THE SSO SERVICE: the issuer byte for byte as named, endpoints
  https or http only to loopback, SHIPPED; always PKCE and a nonce, userinfo's
  sub equal to the token's, SHIPPED; the `id_token`'s key from the JWKS by
  `kid`, asymmetric only, `iss`, `aud`, `exp`, `sub`, `azp` and the nonce,
  TESTED; an address only inside a verified domain, ASSERTED; the same verifier
  serves Apple. A SAML response, IN THE SSO SERVICE: a configured certificate,
  `KeyInfo` ignored; one `Assertion` read by structure, a `DOCTYPE`, an
  encrypted assertion, SHA-1 or another transform refused; success,
  destination, issuer, a bearer confirmation for this request, the audience,
  an expiry; comments cannot split a signed value; SHIPPED, USE WAITS ON AN
  EXTERNAL REVIEW. A broker's ticket, ON A FEDERATED SITE: redeemed with the
  site's key and the starting browser's cookie, another site's or browser's,
  spent or expired, one 401, SHIPPED; a domain that must use its connection,
  403 decided from the domain alone, SHIPPED; the return path, one slash,
  site-relative, TESTED. Arrows from all four into a highlighted band: only
  then the account rules of Figure 3.08.2. A line: TESTED means the nightly's
  run of the crate's unit tests, SHIPPED means in the crate with its tests not
  in a run read. Placed at the end of *The broker: a ticket only the starting
  browser can spend, on the site it was minted for*.
- **rests on:** TESTED marks - the nightly's `deps` run `20261204-050027`,
  the crate's `oauth`, `jwt`, `sso` and return-path unit tests
  (`ex/p3/08-provider-table/`, `ex/p3/08-id-token-verifier/`). SHIPPED marks -
  the crate's source as in the status table; the state, SAML, relying-party
  and broker tests were not in a run read (`ex/p3/08-flow-suite/`,
  `ex/p3/08-saml-and-oidc-tests/`). ASSERTED - the SSO service's domain proof,
  not read.

## 3.09

### Figure 3.09.1 - `img/p3-09-which-and-how-far.svg`

- **alt:** the same rows drawn three times, by department across and by level
  up - the attribute half marking a whole department's column, the level half
  marking every row at or below the person's level, and the two ANDed into
  what the person reads
- **caption:** One person in sales at level 2: the attribute half admits the
  whole sales column, the level half every row at level 2 or below in any
  department, and the person reads only where both admit the row.
- **shows:** ONE PERSON: IN SALES, HOLDING THE SECURITY ACCESS LEVEL 2. Three
  grids of the same rows, departments sales, eng and HR across, levels 4, 3,
  2, 1 and empty up the side, reached cells marked with a dot as well as a
  colour. Attribute: which rows - entries give the person's groups the sales
  department for the action; the whole sales column; a list of the ids
  reached. Level: how far up - the row's level at most the person's 2, an
  empty one 0; the rows at 2, 1 and empty in every department; one
  comparison, no list. Both, ANDed, highlighted - a row is reached only where
  both halves admit it; sales at 2, 1 and empty; what the person reads. A
  band: either half may refuse, and a table may declare a level alone, with no
  department at all. Two lines: SHIPPED, the model in signon 1.1.0 behind a
  feature off by default, its crate tests not in a run read; TESTED, the AND
  in the policies Schema Guard generates, the nightly's run of its tests.
  Placed at the end of *An attribute says which rows; a level says how far
  up*, after its signpost.
- **rests on:** The two halves and the AND - shipped, `signon`'s README and
  the design note on levels, as in the status table. The AND in the generated
  policies, the empty level read as 0 and the level alone - tested, Schema
  Guard's `levels_in_the_policies_and_the_registry` in the nightly's `deps`
  run `20261204-050027` (`ex/p3/09-levels-in-the-policies/`). The person is
  the drawing's own; the same cut is the simulated model's section 6
  (`ex/p3/09-effective-level/`).

### Figure 3.09.2 - `img/p3-09-two-scales.svg`

- **alt:** the action scale from select at 1 to DDL at 6, an entry of 6 cut
  to 4 by a ceiling, beside a named level that the same ceiling leaves alone,
  with the approval actions from view to override read on the same six
  numbers
- **caption:** Two scales and one ceiling: the ceiling cuts what entries give
  on the action scale - an administrator's 6 becomes 4 - and leaves a named
  level where the rules put it. The approval actions read the same six
  numbers, cumulative and capped the same way.
- **shows:** TWO SCALES, ONE CEILING - AND THE CEILING BELONGS TO ONLY ONE OF
  THEM. Left, the action scale, what a person may do, from entries, a level
  doing its action and every one below: 1 select, 2 insert, 3 update, 4 soft
  delete, 5 delete, 6 DDL; an entry of 6, administrator of a schema; a
  ceiling line above 4, 5 and 6 struck and dashed: ceiling 4 cuts it, a level
  4, the lowest ceiling among the person's matched rules; an entry of 3:
  select, insert, update, no delete; an action with no level anywhere is
  refused, not defaulted. Right, a named level, how high a row, from rules and
  a per-person row: 0 to 5, 5 given by a rule; the same rule's ceiling of 1
  leaves it at 5; 0, no row of a table declaring it; a row at or below it is
  reached. Below, THE SAME SIX NUMBERS READ AS DECISIONS: 1 view, 2 comment, 3
  recommend, 4 approve, 5 veto, 6 override; no name on both scales, no action
  takes an approval back, a kind may set its own levels for either. A line:
  SHIPPED IN SIGNON 1.1.0, the crate's tests of the scales and the ceiling not
  in a run read. Placed at the end of *The action scale is cumulative; the
  ceiling caps it and no named level*, after its signpost.
- **rests on:** The scales, the ceiling and the approval actions - shipped,
  `signon`'s LABAC source and README, as in the status table; the crate's
  tests of them were not in a run read (`ex/p3/09-the-crates-labac-tests/`).
  The ceiling cutting one scale and not the other is also the simulated
  model's section 3 (`ex/p3/09-effective-level/`).

### Figure 3.09.3 - `img/p3-09-evaluator.svg`

- **alt:** the evaluator's five steps - the candidates, which match, the
  highest after each label cap, 0 denies, the ceiling - ending in one number
  and its reason, with two worked cases and the three answers built on the
  number
- **caption:** The evaluator reads in a fixed order and ends in one number and
  its reason: an entry of 5 matched through a label held at 3 gives 3, an
  administrator's 6 under a ceiling of 4 gives 4. Whether an action is
  allowed, the ids a subject may act on and the SQL condition over them are
  all built on that number.
- **shows:** A SUBJECT, A KIND, ONE RESOURCE: THE LEVEL, IN A FIXED ORDER.
  Five steps down the left: 1, the candidates - entries on every resource of
  the kind, on the resource, and shared entries of its parents walking up; a
  private resource stops the walk; the walk is bounded. 2, which match - the
  subject's group or every subject; a one-person entry only while that person
  is in its group; a label condition, a key or a key and value, shared down
  and judged by the child's label. 3, the highest wins after each entry's
  label cap; a label at 0 caps nothing. 4, a level of 0 denies. 5, the ceiling
  cuts what is left. Into a highlighted box: one number and its reason - which
  entry, on which resource, through which label, capped or not. Right, TWO
  CASES FROM THE CRATE'S TEST: 5 becomes 3 through a label; 6 becomes 4 under
  the ceiling. BUILT ON THE ONE NUMBER: allowed when above 0 and at least the
  action's level; the ids of a kind the subject may act on; a SQL condition
  over those ids, for ytproxy. A line: SHIPPED IN SIGNON 1.1.0, the crate's
  test of the evaluator not in a run read. Placed at the end of *The evaluator
  takes the highest matching entry, then caps it*, after its signpost.
- **rests on:** The order, the match rules, the reason and the answers built
  on it - shipped, `signon`'s LABAC source, as in the status table. The two
  cases are the crate's evaluator test, not in a run read
  (`ex/p3/09-the-crates-labac-tests/`); the same two cuts are the simulated
  model's section 1 (`ex/p3/09-effective-level/`). The walk's bound is drawn
  without its number.

### Figure 3.09.4 - `img/p3-09-list-or-comparison.svg`

- **alt:** the two conditions a table with a department and a level gets -
  the row's department in a list of ids the evaluator works out, unless the
  subject acts on every department, AND the person's level at least 1 with the
  row's level at most it - and the entry on the star stepping the first aside
  while the second stays
- **caption:** The attribute half is a list, as long as a person's reach and
  recomputed when it changes; the level half is one comparison, the same text
  at every level. An entry on `*` makes the first true without its list, and
  the second still holds.
- **shows:** THE TWO CONDITIONS ON A TABLE THAT DECLARES A DEPARTMENT AND A
  LEVEL. Left, which rows: a list - the subject acts on every one of the kind,
  OR the row's department is in the list of ids; the ids are worked out by
  walking the resources signon holds and asking the evaluator about each; an
  entry on an id it does not hold reaches nothing; as long as the person's
  reach, grows with every department, recomputed when an entry, a resource or
  the subject changes; an entry on `*` makes the first clause true, no list.
  AND. Right, highlighted, how far up: one comparison - the person's level at
  least 1, AND the row's level, empty read as 0, at most it; one number per
  person, one column per row; no row registered anywhere; covers rows nobody
  has seen yet; the same text at any level; level 0 or none reaches no row.
  Below, AN ENTRY ON * - A REVIEWER OF EVERY DEPARTMENT, BELOW THE TOP SECRET
  ROWS: one entry on `*` at 1, select, the department steps aside; the
  comparison stays, no row above the reviewer's own clearance. A line: a level
  alone gets the comparison only, a level in another table sits inside the
  existence check of the join. Two lines: TESTED, the policies' text, Schema
  Guard's tests in the nightly's run `20261204-050027`; the argument is about
  shape, nothing here is measured. Placed at the end of *What a level buys
  over plain ABAC: one comparison instead of a list of ids*, after its
  signpost.
- **rests on:** The policies' two conditions, the first clause for every
  resource, the level alone and the join - tested, Schema Guard's
  `levels_in_the_policies_and_the_registry` in the nightly's `deps` run
  `20261204-050027` (`ex/p3/09-levels-in-the-policies/`). The list built from
  the resources there are - shipped, `signon`'s source; recomputed - derived.
  The reviewer of every department - shipped, `signon`'s README, as in the
  status table. Nothing measured - derived.

## 3.10

### Figure 3.10.1 - `img/p3-10-two-mappings.svg`

- **alt:** two columns kept apart - an account's roles, a grant on a key
  range, the decision on a range and an etcd server's Auth API on one side; a
  provider's claims, the mapping rules, the subject and its version and the
  proxy and row-level security on the other - with no bridge between them and
  the two places they touch
- **caption:** The two mappings, side by side: a role onto a key range,
  decided on every request for an etcd server, and a provider's claims onto a
  subject, decided at sign-in for everything that reads rows. No rule reads a
  role and none gives one; the two touch where a role is deleted and in
  `etcds`' approvals.
- **shows:** TWO MAPPINGS, KEPT APART. Left, the role half, for an etcd
  server, decided on every request: an account's roles, read from the
  database on every request; a grant of a role on a key space, a key and a
  range end, 1 read, 2 write, 3 both, highlighted; the decision whether the
  role's grants together cover a range; an etcd server's Auth API, marked
  DESIGN IN YT, the Auth API not adopted; the database down, a TOML file
  answers as written. Right, the subject half, for rows, decided at each
  sign-in and SCIM change: what the provider says, OIDC groups, SAML
  attributes, SCIM changes; the mapping rules in id order, highlighted; the
  subject and its version; ytproxy's rewrite and row-level security through a
  token of an account and a version; the database down, no subject, so no
  token. A crossed gap between the two highlighted boxes, and a band: no
  bridge - no rule reads the roles an account holds, and no rule's output is
  a role. WHERE THE TWO VOCABULARIES TOUCH: deleting a role takes its
  key-range grants, even in a build without the feature; `etcds`' approvals
  read both a subject and the roles, chapter 16's, design in YT. A line:
  SHIPPED IN SIGNON 1.1.0, both halves, their crate tests not in a run read;
  the absence of a bridge DERIVED. Placed at the end of *Two mappings, not
  one: a role onto a key range, a claim onto a subject*; the section has no
  signpost.
- **rests on:** The two halves, their tables, features and consumers, and the
  delete taking the grants - shipped, `signon`'s README and schema files, as
  in the status table. The file and the refusal without the database - the
  README, and derived for the subject half. The etcd consumer in YT and the
  approvals - design, `etcd/agent.md`. No bridge - derived from the rules'
  columns. The crate's tests not in a run read - the nightly's `deps` run
  `20261204-050027` (`ex/p3/10-the-crates-mapping-tests/`).

### Figure 3.10.2 - `img/p3-10-adjacent-grants.svg`

- **alt:** three cases on one axis of keys - two read grants side by side
  covering a range across both, a gap between two grants refusing the range
  that spans it, and a write grant failing to close a gap in a read - over the
  sort and sweep that decides them
- **caption:** Coverage by the grants together, not containment in one:
  `a..c` and `c..e` cover `b..d` though neither does alone; a gap no later
  grant can close refuses the range across it; a grant of the other
  permission closes nothing. The decision is one sort and sweep.
- **shows:** ADJACENT GRANTS COVER TOGETHER. Three rows on one axis of keys a
  to f, each with the grants above the axis and the range asked bracketed on
  it: read a..c and read c..e, asked read b..d - yes, together, neither alone;
  read a..c and read d..f, asked read b..e - no, the gap c..d dashed, no later
  grant can close it; read a..c and write c..e, asked read a..e - no, a write
  grant does not close a gap in a read. THE DECISION IS ONE PURE FUNCTION:
  SORT AND SWEEP, five steps - only the grants giving the permission asked;
  each an interval, sorted by start; the covered stretch from the asked key,
  growing with every grant at or before its end; the first grant past it a
  gap, no; a grant to every key from a key on answers at once, a bounded one
  never covers an unbounded range. The convention, etcd's: an empty end the
  key alone, a zero byte every key on, any other end not included, the
  prefix /app/ up to /app0. Two lines: SHIPPED IN SIGNON 1.1.0, the crate's
  tests of the rule not in a run read, the same cases simulated in a model;
  TESTED IN THE NIGHTLY, etcds reads the convention the same way and lists
  every range a transaction touches. Placed at the end of *Adjacent grants
  cover together: the decision on a range*, after its signpost.
- **rests on:** The rule, the sweep and the cases - shipped, `signon`'s
  key-range source and its tests, not in a run read
  (`ex/p3/10-the-crates-mapping-tests/`); the same cases are the simulated
  model's section 1 (`ex/p3/10-two-mappings/`). The convention as `etcds`
  reads it and the list of a transaction's ranges - tested, `etcds`'
  `kv::range_tests` and
  `guard::tests::a_txn_reads_its_compares_and_ranges_and_writes_its_puts_and_deletes`
  in the nightly's `deps` run `20261204-050027` (`ex/p3/10-etcds-ranges/`).
  The keys a to f are the drawing's own.

### Figure 3.10.3 - `img/p3-10-one-rule.svg`

- **alt:** one rule in three columns - what it matches, a worked case turning
  the claim /clearance/3 into the named level 3, and the five things it may
  give - over the subject every rule makes together, its version and the
  refusal when no rule fires
- **caption:** A rule matches one claim by name, prefix, regular expression
  or id, and gives up to five things: a group, a label with its level, a
  ceiling, a PostgreSQL role, a named level. Every rule against every claim
  makes the subject, whose version moves only when the access does.
- **shows:** ONE RULE: IT READS ONE CLAIM, AND GIVES UP TO FIVE THINGS. Left,
  what it matches: a source, SAML, OIDC, SCIM or any; a claim name, groups
  for membership; a match kind held to four values by a check constraint -
  by name, by prefix with the rest captured, by regex over the whole value
  with groups captured, by id, the provider's group id from SCIM; applied in
  id order, every matched rule counts. Middle, highlighted, one worked case:
  the claim groups = /clearance/3, the rule by regex with the digits
  captured, $1 = 3, giving a named level sal = $1, so sal 3. Right, what it
  gives, each optional: an ABAC group, a capture may be written in; a label
  with a level that caps what an entry matched through it gives; a ceiling on
  the action scale, not on levels; the PostgreSQL group role ytproxy logs in
  to a node as; a named level, a number of 0 or more or a capture; checked
  when added. Below, EVERY RULE AGAINST EVERY CLAIM, AT EACH SIGN-IN AND SCIM
  CHANGE: THE SUBJECT - groups and labels as sets, PostgreSQL roles in rule
  order once each, the lowest ceiling, the highest named level, the rules
  fired by id. Highlighted: the version moves when the access moved and for
  nothing else; a role less or a lower ceiling is the next. A band: no rule
  fired, no subject, refused a token. A line: SHIPPED IN SIGNON 1.1.0, the
  crate's tests of the rules not in a run read, the same mapping simulated in
  a model. Placed at the end of *A mapping rule reads one claim and gives up
  to five things*, after its signpost.
- **rests on:** The match kinds, the outputs, the check when added and the
  subject's parts - shipped, `signon`'s LABAC schema and source, as in the
  status table; the crate's tests not in a run read
  (`ex/p3/10-the-crates-mapping-tests/`). The worked case is the public
  fixture's clearance rule, `yt-cluster-lite/tests/labac/signon.json`. The version
  and no subject without a rule - shipped, and the simulated model's section
  2 (`ex/p3/10-two-mappings/`).

### Figure 3.10.4 - `img/p3-10-stale-by-version.svg`

- **alt:** what a token carries - an account, a version, the times, the
  levels asked - and what it does not, beside the enforcing side reading the
  stored subject, over five steps of a group change at the provider ending in
  the old token refused
- **caption:** The token is a pointer: an account, a version and the levels
  asked, good only while its version is the stored subject's. A group moved
  at the provider reaches `signon` at the next sign-in; the version moves,
  and once the proxy re-reads, the token from before is refused.
- **shows:** THE TOKEN IS A POINTER: AN ACCOUNT, A VERSION, THE LEVELS
  ASKED, AND NOTHING TO TRUST ON ITS OWN. Left, highlighted, what a token carries:
  the account's id as the subject, the subject's version as `ver`, the issue
  time and the expiry, the levels asked as `lv`, only when asked; a band, not
  in it: groups, labels, roles, or the ids a person may reach. Right, what the
  enforcing side does: reads the stored subject itself; a token good only
  while its version is the stored one; an older subject or none answers
  nothing; so the version is the revocation - no list of issued tokens, no
  token id, every token of a person stale at once, none retired alone.
  Below, A GROUP CHANGE AT THE PROVIDER, AS THE PUBLIC FIXTURE CHECKS IT FOR
  ALICE, five steps: she signs in, T1 for clearance 2; at the provider she
  moves to clearance 3, signon is not told, T1 the old access; her next
  sign-in, the rules remap her, the version moves, T2 the new access,
  highlighted; the proxy re-reads signon's tables, 2 s in the fixture, waited
  5; T1 refused as of an older subject, nothing read. Lines: both modes, dave
  and carol the same way; a change lands sooner by a shorter re-read, the
  token stale by version. Two lines: SHIPPED IN SIGNON 1.1.0, the token and
  its version check, the crate's tests not in a run read; ASSERTED, the five
  steps are what the fixture's script checks with no run recorded, the same
  sequence simulated in a model. Placed at the end of *Groups change at the
  provider: three changes, two modes, the old token refused*, after its
  signpost.
- **rests on:** The token's claims, the version check and no token id -
  shipped and derived, `signon`'s LABAC source and README, as in the status
  table; the crate's tests not in a run read
  (`ex/p3/10-the-crates-mapping-tests/`). The five steps, both modes, dave
  and carol - asserted, `yt-cluster-lite/tests/labac/60_regroup.sh` with no run
  recorded (`ex/p3/10-the-regroup/`); the fixture's 2 s and 5 s - shipped in
  its files. The same sequence with its own names is the simulated model's
  section 3 (`ex/p3/10-two-mappings/`).

## 3.11

### Figure 3.11.1 - `img/p3-11-three-places.svg`

- **alt:** signon's evaluator above three columns - the application,
  row-level security, the rewrite - each with who calls the evaluator, who
  enforces, what is deployed and what a login that does not come through it
  sees, over a band saying both SQL-side places compare a row with what
  signon said
- **caption:** One decision, three places. The application asks per question
  and filters no row; under row-level security the proxy enters the claims
  and PostgreSQL's policies filter; under the rewrite the proxy writes the ids
  into the statement. What a login that does not come through the place sees
  is a property of where the place sits.
- **shows:** ONE DECISION, THREE PLACES - THEY DIFFER IN WHO CALLS THE
  EVALUATOR AND WHO ENFORCES. Top, highlighted, `signon`'s evaluator, one
  Rust function over the subject, and its three answers: may this subject do
  this action on this resource, yes or no with the reason; the ids of a kind
  it may act on; a SQL condition over them. SHIPPED IN SIGNON 1.1.0, its
  crate tests not in a run read. Three columns, each with who calls it, who
  enforces, what is deployed and a box for a login that does not come through
  it. The application: the program, once per question; each call site, and a
  site that forgets to ask is refused by nothing; the crate inside the
  program; a login another way sees what its grants allow. SHIPPED for
  objects, not rows; no row filter shown, DERIVED. Row-level security: the
  proxy at every checkout, entering the claims with the lock; PostgreSQL's
  forced policies on the table, whatever reads it; the SQL part, a policy per
  action, a role per group, the lock; a login not through the proxy has
  nothing entered, no id matches and a forced policy denies, DERIVED. TESTED:
  the policies' text, the lock, the proxy's entry. The rewrite: the proxy on
  a refresh, the ids written into each statement; `ytproxy`, the database
  holding no policy; the registry, the schema map, the proxy's section; a
  login not through the proxy reads what its grants allow, DERIVED. TESTED:
  the rewrite in the proxy's unit tests. A band: both SQL-side places compare
  a row with what `signon` said; a deploy runs one of them for every table. A
  line: THE SAME ROWS IN BOTH SQL-SIDE MODES: ASSERTED, the public fixture
  having no recorded run. Placed at the end of *The decision is one Rust
  function; the three places differ in who calls it*, after its signpost.
- **rests on:** The evaluator and its answers - shipped, `signon`'s README,
  its crate tests not in a run read (chapter 09). The application place and
  no row filter shown - shipped and derived, as in the status table. The
  policies' text, the SQL part with no key and the deploy's mode - tested,
  Schema Guard's `security::tests` in the nightly's `deps` run
  `20261204-050027` (`ex/p3/11-the-policies-text/`). The lock - tested,
  `34c_session_lock.sh` in the run `20261204-080407`
  (`ex/p3/11-the-session-lock/`). The proxy's entry and its rewrite - tested,
  `ytproxy`'s `server::tests`, `security::tests` and `rewrite::tests` in the
  `deps` run (`ex/p3/11-the-proxys-entry/`, `ex/p3/11-the-proxys-rewrite/`).
  The direct-login boxes - derived, the chapter's choosing table. The same
  rows - asserted, `yt-cluster-lite/tests/labac/50_queries.sh` with no run
  recorded (`ex/p3/11-both-modes/`).

### Figure 3.11.2 - `img/p3-11-session-lock.svg`

- **alt:** four stages of one pooled connection - a checkout as the proxy's
  login, the entering call with a person's role and claims returning a
  one-time code, the entered session with what holds and what is refused,
  and the leave with the code - each with the integration suite's cases
- **caption:** The session lock, from checkout to leave: the proxy's own
  login is entered for one person's role and claims, the statements that
  would reset them are refused until the proxy leaves with its one-time code,
  and a wrong code ends the session.
- **shows:** THE SESSION LOCK - ONE POOLED CONNECTION, ENTERED FOR ONE PERSON
  AND LEFT WITH ITS CODE. Four stages down the page, each with its cases. 1,
  a checkout: the proxy's own login, no person's role, no claims; unentered,
  nobody writes the claims and a policy finds no id; TESTED L6, L10. 2,
  enter, highlighted: one call from the proxy's login, granted the entering
  function, revoked from `PUBLIC`, outside a transaction block, taking the
  person's role and claims and returning a one-time code to the proxy alone;
  TESTED L1, a code of 64 hex digits, L7, L9. 3, entered, highlighted: what
  holds - the role the person's, as `SET ROLE` sets it; the policies read the
  claims, ids per attribute and action, every-resource flags, levels; the
  claims written by the entering call only; a role changed any other way
  ends the session and nothing runs after it; TESTED L1, L2, L4, L8. A box,
  refused while entered: `SET ROLE`, `RESET ROLE`, `RESET ALL`, `DISCARD` and
  a write of the claims, each TESTED L2; `SET SESSION AUTHORIZATION`,
  SHIPPED, in the release notes and not the script. 4, leave with the code:
  the proxy's login again with no claims, reset for the next person; a wrong
  code ends the session; TESTED L3, L5. Three lines: TESTED IN THE NIGHTLY,
  the session-lock script, 20 passed, 0 failed, run `20261204-080407`;
  SHIPPED IN YT CLUSTER 1.21.7, the proxy's entry in `ytproxy` 0.3.0 carried
  by 0.3.1; `signon`'s side, what makes the claims, SHIPPED IN SIGNON 1.2.0.
  Placed at the end of *Why the switch is locked, and what the
  lock refuses*, after its signpost.
- **rests on:** Every case - tested,
  `yt-cluster-lite/tests/topology/34c_session_lock.sh` 20/0 in `logs/20261204-080407/topology-3.log`
  (`ex/p3/11-the-session-lock/`); how a role is changed in L4 and L8 is not
  drawn. The grant revoked from `PUBLIC` and `SET SESSION AUTHORIZATION` -
  shipped, `yt-cluster/release-notes/1.21.7.md` and `ytproxy/README.md`. The
  releases and `signon` 1.2.0 - shipped, as in the status table.

### Figure 3.11.3 - `img/p3-11-mirror-limits.svg`

- **alt:** the rewrite and row-level security side by side, row by row -
  what each reads, a view over a covered table, a path back to its own table,
  roles, a refusal inside a transaction, a login that does not come through
  the proxy - each limit of one taken by the other
- **caption:** Mirror images. The rewrite cannot see a view the statement
  does not name, and takes a tree; row-level security filters the view, and
  refuses the tree. A login that does not come through the proxy reads its
  grants under the rewrite, and nothing under forced policies with no claims
  entered.
- **shows:** MIRROR IMAGES - WHAT EACH SQL-SIDE PLACE CANNOT DO IS WHAT THE
  OTHER TAKES. Two highlighted column heads, the rewrite in front of the
  database and row-level security on the table, and six rows. What it reads:
  the statement it is sent and nothing it does not name; every read of the
  table however reached. A view or a function over a covered table: not
  seen, cover the view, keep grants off or use row-level security, SHIPPED,
  the known gap; filtered, the policy on the table, SHIPPED. A path back to
  its own table: taken, a tree's path conditioned once, TESTED; refused at
  deploy, the policy would read its own table, the loop found TESTED, the
  refusal SHIPPED. Roles: one role per transaction, the first granted what
  the first statement touches, TESTED; the same, and the database enforces
  with it, a real role for every group, TESTED, the proxy's entry. A refusal
  inside a transaction: the proxy's own, the session ends; the database's
  error, the session goes on; both ASSERTED, the fixture, and SHIPPED, the
  release notes. A login not through the proxy: no policy, it reads what its
  grants allow; nothing entered, no id matches, a forced policy denies; both
  DERIVED. Warm boxes mark what a place cannot do, cool ones what it takes;
  the words say it too. A band: one mode per deploy, for every table - a
  cluster may run both places, never both on one table. Placed at the end of
  *What rls cannot do: a path back to its own table, and a role for every
  group*, after its signpost.
- **rests on:** The view and its three answers - shipped, `ytproxy`'s README
  and 0.2.0 release notes. The tree - tested, Schema Guard's
  `a_tree_path_and_the_first_steps_schema` and
  `policies_recurse_through_another_table`, `ytproxy`'s
  `a_tree_path_multi_statements_and_a_broken_path` and
  `a_hidden_parent_denies`, in the `deps` run `20261204-050027`; the refusal
  at deploy shipped. Roles - tested, `ytproxy`'s
  `the_role_is_the_first_granted_what_the_tables_need` and
  `a_person_runs_as_the_role_its_tables_need` (`ex/p3/11-the-proxys-entry/`).
  The refusal in a transaction - asserted, the fixture with no run recorded
  (`ex/p3/11-both-modes/`), and shipped, `ytproxy/release-notes/0.2.0.md`.
  The direct login - derived, as in the status table; the same contrast is
  the simulated model's section 5 (`ex/p3/11-three-places/`).

## 3.12

### Figure 3.12.1 - `img/p3-12-named-paths.svg`

- **alt:** a documents table's security key as the schema file says it,
  beside the two tables its paths walk - the dml path from the document's
  project column by one hop on the project's key to the project's
  department, the entity, and a review level in the document's own column -
  over three boxes: the alias said once, a path that names columns only,
  join keys read from the catalog
- **caption:** Named paths. The dml path follows the document's project to
  the department, the entity whose table says the alias; every other name is
  a level, here the document's own review column. The path names columns and
  nothing else; the condition and the join keys are the deploy's.
- **shows:** A ROW'S VALUES, AS PATHS - DML AND EVERY OTHER NAME A LEVEL.
  Left, the chapter's documents declaration in monospace: `schemaPath` as a
  map, `dml` the two steps to `public.projects.dept`, `review` the row's
  `review_level`; under it, a map is `dml` and levels, the list the short
  form of `dml` alone, a table may declare levels and no `dml`. Right, two
  table boxes: docs with `id`, `project_id` marked DML STEP 1 and
  `review_level` marked LEVEL REVIEW, taking the alias and repeating nothing;
  projects with `id` marked ONE-COLUMN KEY and `dept`, highlighted, THE
  ENTITY, the defining table saying `alias: dept` once; an arrow from
  `project_id` to `id`. Two legend lines, the dml hop and the review column,
  and a line that a level's path may hop too. Three boxes: the alias said
  once by the defining table and taken whatever the order; a path names
  columns only, the condition generated, an `EXISTS` over the hops; join keys
  read from the catalog when the policies are made, nothing stored. Two
  lines: SHIPPED IN SCHEMA GUARD 2.5.0; TESTED in the crate and against a
  real PostgreSQL server. Placed at the end of *Levels are named paths beside
  `dml`*, after its signpost.
- **rests on:** The declaration's shape, the path, the entity, the alias and
  the levels - tested, Schema Guard's `security::tests`
  `a_schema_yaml_builds_the_proper_paths`, `levels_are_read_and_checked` and
  `a_declaration_is_read_and_checked` in the nightly's `deps` run
  `20261204-050027` (`ex/p3/12-the-declaration-read/`), and
  `rows_by_the_users_level` and `rows_follow_a_path_and_the_alias_is_a_name`
  in Schema Guard's `ci` run `46926610278` (`ex/p3/12-against-a-real-server/`).
  Join keys from the catalog, nothing stored - shipped, the README; the
  registry holding the path as written is tested
  (`a_path_of_joins_and_the_alias_a_name`, chapter 11's example). The YAML
  is the chapter's own block, from the public README.

### Figure 3.12.2 - `img/p3-12-mode-of-the-deploy.svg`

- **alt:** one schema file whose tables say where their values are and
  carry no mode, an arrow to the deploy's mode as sge's two option words or
  one row of yt_config with anything else off, and three outcomes - off, the
  rewrite mode registering with no policy, row-level security enabled and
  forced with a policy per action - over a band on data rows
- **caption:** The mode belongs to the deploy. A table says where its values
  are and nothing of how they are enforced; the deploy's mode decides for
  every table at once: nothing, a registration for the proxy's rewrite, or
  forced policies. A word that is no mode is off.
- **shows:** THE MODE BELONGS TO THE DEPLOY - THE TABLE SAYS WHERE, THE
  DEPLOY SAYS WHAT IS MADE. Left, one schema file: where its values are
  (`schemaPath`, `dml` and levels), the attribute's name (`alias`), the
  soft-delete column; a warm box, no key for a mode, one written on a table
  refused by name, never ignored. Middle, highlighted, the deploy's mode,
  one for every table: through `sge`, `security=lsr` and `security=rls`
  among its migration options in any case; on a YT cluster one row of
  `yt_config`; anything else off, said in the log. Right, three outcomes:
  off, the default, nothing installed, registered or changed; the rewrite
  mode, registered for `ytproxy` with no policy and earlier policies taken
  off; row-level security, registered, enabled and forced with a policy per
  action. A band: data rows go in with the forcing lifted, also when this
  deploy takes it off, after the rows. Two lines: TESTED, the modes and the
  data rows on a real server, `sge`'s words and deploy in its own test;
  ONE FILE INTO THE PUBLIC FIXTURE'S TWO DATABASES: ASSERTED. Placed at the
  end of *The mode belongs to the deploy, not to the table*, after its
  signpost.
- **rests on:** The modes and the data rows - tested,
  `the_deploys_options_decide` and `data_rows_when_rls_is_taken_off` in
  Schema Guard's `ci` run `46926610278` (`ex/p3/12-against-a-real-server/`).
  The mode key refused by name - tested, `a_declaration_is_read_and_checked`
  in the `deps` run (`ex/p3/12-the-declaration-read/`). `sge`'s words and
  its deploy - tested, `migration_options_security` and
  `a_schema_files_security_is_deployed` in `sge`'s `e2e` run `47284153669`
  (`ex/p3/12-sges-deploy/`). The `yt_config` row and the log line - shipped,
  `sge/README.md`. The fixture's two databases - asserted,
  `yt-cluster-lite/tests/labac/30_setup.sh` with no run recorded.

### Figure 3.12.3 - `img/p3-12-before-any-ddl.svg`

- **alt:** three gates left to right before the DDL - reading the file with
  its refusals, linking the file with the checked rewrite variant's four
  checks and the alias check under either mode, and the checks at deploy for
  a level's type and a path back to its own table - each with what tested
  it, ending at the DDL a passing deploy makes
- **caption:** What a deploy checks. The file is read, then linked, then
  checked at deploy; a schema that cannot be enforced as written stops at the
  gate that finds it, with an error that names what is wrong, and most
  refusals come before any statement runs.
- **shows:** WHAT A DEPLOY CHECKS - A SCHEMA THAT CANNOT BE ENFORCED AS
  WRITTEN DOES NOT DEPLOY. Gate 1, reading the file, refused: a step that is
  not a string, a path with no step, a map with no name, a level's name not
  plain, `alias` or `softDelete` on levels alone, a mode key on the table and
  a level outside `schemaPath` by name, a first step in another schema;
  TESTED IN THE CRATE. Gate 2, linking the file: the checked rewrite
  variant's four checks, TESTED IN THE CRATE; under either mode an alias
  against its entity's, by the file or the registry, TESTED IN THE CRATE AND
  AGAINST A REAL SERVER. Gate 3, at deploy: a level's last column not a
  whole number, said by level, table and column before any SQL; under
  row-level security a path back to its own table, a tree or two tables,
  deployable under the rewrite, a level's path the same; TESTED ON A REAL
  SERVER for two tables and a level's type, the tree found in the crate.
  Highlighted, the DDL a passing deploy makes: the tables, the SQL part once
  with its version stamp, the registry rows, the policies, made again only
  when the declaration changed. A band: refused, a schema does not deploy and
  the error names what is wrong; every name and step plain because each goes
  into DDL. A line: SHIPPED IN SCHEMA GUARD 2.5.0; through `sge` the rewrite
  mode leaves the file's checks out. Placed at the end of *What the deploy
  refuses outright*, after its signpost.
- **rests on:** Gate 1 - tested, `a_declaration_is_read_and_checked`,
  `levels_are_read_and_checked`, `a_step_that_is_no_string_is_refused`,
  `a_tree_path_and_the_first_steps_schema` in the `deps` run
  `20261204-050027` (`ex/p3/12-the-declaration-read/`). Gate 2 - tested,
  `the_files_checks`, `a_levels_path_in_the_files_checks_and_recursion` in
  the same run; `an_alias_against_its_entitys_in_one_file` and
  `an_alias_is_the_entitys_across_files` in Schema Guard's `ci` run
  `46926610278` (`ex/p3/12-against-a-real-server/`). Gate 3 - tested,
  `two_tables_reading_each_other` and `rows_by_the_users_level` in the `ci`
  run; the tree in `a_tree_path_and_the_first_steps_schema` and
  `policies_recurse_through_another_table`. The DDL and its order - shipped,
  the README; policies not made again - tested, `rows_by_the_users_level`.
  `sge`'s rewrite mode without the checks - tested,
  `migration_options_security` (`ex/p3/12-sges-deploy/`).

### Figure 3.12.4 - `img/p3-12-the-registry.svg`

- **alt:** the schema file deployed into a database holding the SQL part
  with its version stamp and a registry row per declared table, read back by
  three consumers - the loader writing the declaration as it was read, later
  deploys taking aliases and older registries from it, and the proxy through
  the schema map in etcd
- **caption:** The registry. One statement of where a row's values are,
  written in the schema file, kept in the database beside the schema, read
  back by the loader and by later deploys, and republished to the proxy.
- **shows:** THE REGISTRY - THE DECLARATION KEPT BESIDE THE SCHEMA, AND WHO
  READS IT BACK. Top, the schema file, each table's key written once by
  hand, and an arrow to the database from the first deploy that makes
  anything, highlighted, with two cells: the SQL part installed once with
  its version stamp, the functions the policies call; the registry, a row
  per declared table with its path as written, its alias, its entity and its
  levels as name to path. Three readers below. 1, the loader: declarations
  taken from the registry, written as read - the list for `dml` alone, the
  map with levels, the mode never written - and a snapshot, `sge`'s too,
  carrying them; TESTED IN THE CRATE, `sge`'s snapshot SHIPPED. 2, later
  deploys: the alias across files, a new alias carried, an older registry
  read as it is, policies made again only on a change; TESTED ON A REAL
  SERVER. 3, the proxy: `ytserv`'s schema map in etcd with each table's
  structure, primary key, grants and `security`, `ytproxy` reading the
  covered tables and join keys; SHIPPED IN YTPROXY 0.2.0; the fixture's
  check of the map ASSERTED. A band: one statement of where a row's values
  are, written, kept, read back, republished. A line: SHIPPED IN SCHEMA
  GUARD 2.5.0 AND SGE 2.5.0. Placed at the end of *The registry is the
  contract the rest of the cluster reads*, after its signpost.
- **rests on:** The SQL part's version stamp - tested,
  `a_changed_mark_and_rls_off` in the `deps` run (chapter 11's example). The
  registry row and the loader - tested, `a_registry_row_reads_back`,
  `a_declaration_is_written_as_it_is_read`,
  `a_registry_row_before_the_endpoint_and_odd_names` in the `deps` run
  `20261204-050027` (`ex/p3/12-the-registry-read-back/`). Later deploys -
  tested, `an_alias_is_the_entitys_across_files`,
  `a_registry_of_an_older_version`, `rows_by_the_users_level` in Schema
  Guard's `ci` run `46926610278` (`ex/p3/12-against-a-real-server/`).
  `sge`'s snapshot - shipped, `sge/release-notes/2.5.0.md`. The schema map -
  shipped, `ytproxy/release-notes/0.2.0.md` and the fixture's README; its
  check asserted, `yt-cluster-lite/tests/labac/30_setup.sh` with no run recorded.

## 3.13

### Figure 3.13.1 - `img/p3-13-a-secrets-name.svg`

- **alt:** a group's row in signon's table of groups that encrypt, naming
  each column by its full name and the store secret that keys it, read by
  ytproxy on the node's host, which opens the key itself as an approved
  member of the store and holds it in the clear only in memory, beside the
  store sealing the key under the master key and the database holding the
  column as bytea with an envelope check, over a band: a backup, a node's
  role and a reader of the cluster WAL hold envelopes and a name, and no key
- **caption:** The declaration names a secret. The group's JSON says which
  store secret keys a column; the proxy opens that secret itself, as a
  member of the store, and the key is clear only in its memory, so what the
  database and its copies hold is envelopes and a name.
- **shows:** THE DECLARATION NAMES A SECRET, NEVER A KEY - THE KEY IS CLEAR
  ONLY IN THE PROXY. Left, a group that encrypts: one row per group in
  signon's table, its name, a flag that it encrypts, a JSON document; a
  highlighted inset, per column by its full name
  `database.schema.table.column`, the secret as a store secret's name, and
  if set the type, the previous secret, a source, a version column or in
  place, recovery; SHIPPED - SIGNON 1.2.0. An arrow to ytproxy on the node's
  host, highlighted: a member of the store, its own key pair approved by an
  operator as a node is, the master key wrapped for it; it opens the key
  itself from etcd's `/secret/` mirror, answered on the host only; the key
  clear only there, per client session to its next idle point, then zeroed,
  swap and core dumps off by the service unit; its uses counted
  cluster-wide, a warning past 2^31, no sealing near 2^32. Right, the store,
  chapter 05's, the key a secret sealed under the master key, an arrow into
  the proxy; the database, the column as Schema Guard makes it - bytea, a
  CHECK that it holds an envelope, a version column, the DDL naming no
  reader - TESTED IN THE CRATE, an arrow from the proxy. A warm band: a
  database backup, a node's PostgreSQL role, a reader of the cluster WAL
  hold envelopes and a name, and no key; nothing opened travels. Three
  lines: TESTED, the column's storage in Schema Guard's crate, the nightly
  run of 2026-12-04; SHIPPED, the proxy's store membership, the key's
  lifetime and its use count, `ytproxy` 0.3.x; SHIPPED, the table of groups,
  `signon` 1.2.0. Placed at the end of *The declaration
  holds a secret's name, never a key*, after its signpost.
- **rests on:** The group's table and fields - shipped, `signon` 1.2.0 on
  crates.io, `signon/README.md` §"Groups that encrypt columns" and
  `signon/release-notes/1.2.0.md`. The store membership, the loopback
  mirror, the key's lifetime and the use count - shipped,
  `ytproxy/README.md` §Column encryption, `ytproxy/release-notes/0.3.0.md`
  and `0.3.1.md`. The column's storage - tested,
  `security::tests::an_encrypted_column_and_the_label_admin` in the `deps`
  run `20261204-050027` (`ex/p3/13-the-column-in-the-schema/`). The band -
  derived from the key's location and chapter 01's adversary table.

### Figure 3.13.2 - `img/p3-13-two-gates.svg`

- **alt:** one person with two named levels held apart, the security access
  level deciding the rows and the encryption level deciding what may be
  done with the column, through two gates - a group whose JSON names the
  column, and the encryption level reaching a read at 2 or a write at 3 -
  beside the cumulative scale from 0 to 6, over a band: cleared without the
  encryption level is refused, the encryption level without clearance
  reaches no row
- **caption:** Two gates. A statement on an encrypted column needs a group
  that names the column and an encryption level that reaches what it does;
  the clearance decides the rows, separately, so either alone opens nothing.
- **shows:** THE RIGHT TO DECRYPT IS A SECOND NAMED LEVEL - A GROUP AND A
  LEVEL, BOTH NEEDED. Left, one person, two named levels of chapter 09
  apart: the security access level, the clearance, which rows; highlighted,
  the encryption level, what may be done with an encrypted column; both set
  by signon's mapping rules or a level set for one person, which stands
  over the rules; the session's working level used, a lowered level lower
  here too; SHIPPED - SIGNON 1.2.0. Middle, GATE 1, a group that names the
  column, the person a member, at every level of the scale; GATE 2, the
  encryption level reaching what the statement does, a read 2, a write 3; a
  warm box, either fails: refused, the refusal naming the column, the
  groups that open it and the level needed. Right, the scale, cumulative,
  each level doing every one below: 0 nothing; 1 rotate, never handed a
  plain value; 2 decrypt, a read; 3 decrypt and encrypt, a write (2 and 3
  highlighted); 4 request the apply job; 5 request the revert job, a
  declassification, audited; 6 admin, alone updating a row's labels, warm.
  A band: cleared for every row of a department with no encryption level, a
  statement reading the column is refused; the encryption level and no
  clearance, no row reached. Two lines: SHIPPED, the check and the scale in
  `ytproxy` 0.3.x, its unit test not in a run read; TESTED, level 6's label
  columns as a PostgreSQL grant in Schema Guard's crate. Placed at the end
  of *The right to decrypt is a second named level, beside the clearance*,
  after its signpost.
- **rests on:** The two gates, the scale, read 2 and write 3, the working
  level - shipped, `ytproxy/src/colenc/access.rs`, `src/server/colenc.rs`
  `colenc_check`, `ytproxy/README.md` "Who"; the unit test
  `levels_are_cumulative_and_a_group_is_needed` not compiled in any run read
  (`ex/p3/13-the-proxys-own-tests/`). The level's setting - shipped,
  `signon` 1.2.0 on crates.io, `signon/release-notes/1.2.0.md`. Level 6's
  grant - tested,
  `security::tests::an_encrypted_column_and_the_label_admin` in the `deps`
  run `20261204-050027` (`ex/p3/13-the-column-in-the-schema/`). The band -
  the chapter's own two cases, derived from the two gates.

### Figure 3.13.3 - `img/p3-13-the-envelope.svg`

- **alt:** an envelope as a strip of bytes - a header, the key name's
  length, the key's name in clear, a 12-byte nonce, the ciphertext, a
  16-byte tag - over the data its tag is made over and it does not carry: a
  domain label, the column's full name, the key's name and the row's
  primary key as PostgreSQL prints it; four values that do not open -
  copied to another row, to another column, with the key renamed, with a
  byte changed - and a band on what a random nonce costs the database
- **caption:** The envelope. The key's name travels in clear; the column,
  the key and the row are bound through the tag and carried by no byte, so
  a value opens only where it was written. A fresh nonce for every seal is
  also why the database can no longer compare the column.
- **shows:** THE ENVELOPE BINDS A VALUE TO ITS COLUMN, ITS KEY AND ITS ROW.
  A strip, what the column holds: a header that marks an envelope, the name
  length, the key's name in clear (highlighted), the nonce of 12 bytes, the
  ciphertext, the tag of 16 bytes; under it, AES-256-GCM, the store's
  cipher, a fresh random nonce for every seal, the name saying which key
  opens it, current or previous. A second strip, what the tag is made over,
  carried by no byte of the envelope: a fixed domain label, the column's
  full name, the key's name, the row's primary key as PostgreSQL prints it
  (the last three highlighted); each part framed by its length, a composite
  key joined by a zero byte, and the row's key taken first when an INSERT
  leaves it to the table. Four warm boxes that do not open: copied to
  another row, copied to another column, its key renamed, any byte changed.
  A band: a fresh random nonce, two seals of one value differ, so no
  compare, sort, group, LIKE, index or JSON operator, and no deterministic
  mode built. Three lines: SHIPPED, the envelope and its binding in
  `ytproxy` 0.3.x, its unit tests not in a run read; ASSERTED, what the
  column gives up, by the design and following from the cipher; the same
  construction as chapter 05's store envelope. Placed at the end of *The
  envelope binds a value to its column, its key and its row*, after its
  signpost.
- **rests on:** The layout, the AAD and the four refusals - shipped,
  `ytproxy/src/colenc/envelope.rs` module header, `seal` and `aad`; the unit
  tests `a_value_opens_at_its_place_only`, `each_seal_takes_a_fresh_nonce`
  and `a_key_left_to_the_table_is_taken_first` not compiled in any run read
  (`ex/p3/13-the-proxys-own-tests/`). The losses - asserted,
  `yt-cluster/secrets.md` (read for mechanism), derived from a random-nonce
  AEAD; no deterministic mode - shipped as an absence. The store's
  envelope - chapter 05, simulated in `ex/p3/05-envelope-binding/`.

### Figure 3.13.4 - `img/p3-13-an-apply.svg`

- **alt:** four steps of an apply - a person asks through the proxy, which
  checks the group and the level and signs the job's row; the leader
  approves only a verifying signature and a level that reaches the kind's;
  batches run back through the proxy as the job's login with the requester
  read again; the table compacted on every node - over where the plain
  values were: the dead tuples removed by the compaction, the WAL, the
  backups and the cluster WAL reached only by retention
- **caption:** An apply. The job is requested through the proxy, approved by
  the leader, run back through the proxy and ended by a compaction on every
  node; what it cannot reach, the WAL, the backups and the cluster WAL,
  decides when the column may be called encrypted.
- **shows:** AN APPLY - A CLUSTER JOB ON EVERY NODE, THEN THE OLDER
  PLAINTEXT'S RETENTION. Four steps with arrows. STEP 1, a person asks:
  through the proxy, a SELECT of a function it answers itself, naming kind
  and column; the group and the level checked, 4 apply, 5 revert, 1 rotate;
  the job's row written, signed with the proxy's store key. STEP 2,
  highlighted, the leader approves: only if the signature verifies with the
  key the operator approved for that proxy and the requester's level
  reaches the kind's; older than an hour refused; one active job per table;
  TESTED: ITS THREE REFUSALS. STEP 3, batches via the proxy: as the job's
  own login, its password a store secret; each batch a person's code path;
  the requester read again at every batch, audit rows naming the requester.
  STEP 4, compaction on every node: pg_repack where installed, VACUUM FULL
  otherwise, said as it starts, the table locked; each node records it in
  the audit table; done when every live node has said so, one that cannot
  named. Below, where the plain values were: highlighted, removed by the
  compaction, the dead tuples on every node, each replica included; warm,
  not reached by the job, PostgreSQL's WAL already written, every backup,
  the cluster WAL, gone only by the operator's retention. A band, the job's
  report: encrypted only once the WAL, the backups and the cluster WAL older
  than the apply are gone; converted today, plain to a stolen backup of
  yesterday. Four lines: TESTED, the leader's three refusals and the
  append-only audit table, the nightly run of 2026-12-04; SHIPPED, the
  jobs, their approval and the compaction in YT Cluster 1.21.7, the request
  and the batches in `ytproxy` 0.3.x; NO PUBLIC CHECK RUNS AN APPLY, ITS
  BATCHES OR ITS COMPACTION; SHIPPED, the job's login as a signon service
  account, `signon` 1.2.0. Placed at the end of *A column is not encrypted
  until the older plaintext is gone*, after its signpost.
- **rests on:** The request - shipped, `ytproxy/src/colenc/job.rs` module
  header and `Kind::need`, `ytproxy/README.md` "Jobs". The approval -
  shipped, `yt-cluster/release-notes/1.21.7.md`; its refusals and the audit
  table tested, `yt-cluster-lite/tests/topology/34d_colenc.sh` C1-C5, 9/0 in the
  `topology-3` run `20261204-080407`
  (`ex/p3/13-the-audit-and-the-approval/`). The hour - shipped,
  `ytproxy/README.md`. The batches, the re-read, the compaction and its
  confirmation, the report - shipped, `yt-cluster/release-notes/1.21.7.md`,
  `ytproxy/README.md` "Jobs", the leader's side in `ytserv` (read for
  mechanism). No public check of an apply - derived, `34d_colenc.sh`'s
  header. The service account - shipped, `signon` 1.2.0 on crates.io,
  `signon/release-notes/1.2.0.md`.

## 3.14

### Figure 3.14.1 - `img/p3-14-two-directions.svg`

- **alt:** a client, ytproxy and a node; on the way in the proxy parses the
  statement into a tree and prints it again, renaming functions, adding the
  row conditions and sealing a value of an encrypted column, and refuses a
  statement in a refused category before any node; on the way out it
  forwards the result unread except for a statement naming an encrypted
  column, whose description it gives the client's type and whose packed
  values it opens; the node stores, replicates and logs only envelopes and
  holds no key
- **caption:** Two directions. The way in is a rewrite of the parse tree;
  the way out is forwarded unread but for one case, an encrypted column's
  packs, so the plain value and its key exist only in the proxy.
- **shows:** THE PLAIN VALUE EXISTS ONLY IN THE PROXY - IN, REWRITTEN; OUT,
  FORWARDED BUT FOR ONE CASE. Left, the client: any statement, by a simple
  query or a Parse; sends plain values in the type it writes; receives the
  plain value of an encrypted column it may open, a column it may not open
  refused before. Middle, ytproxy, the only component on the path, the key
  only there. Highlighted, THE WAY IN - A REWRITE OF THE PARSE TREE, parsed
  by sqlparser and printed again, never edited as text: function renames
  (sequences, advisory locks), TESTED; row conditions, chapter 11, TESTED;
  a value sealed into an envelope, SHIPPED; a warm row, a statement in a
  refused category refused before any node. Below, THE WAY OUT - FORWARDED
  UNREAD, BUT FOR ONE CASE: a row the condition excluded never left the
  node, so row access needs no output path; highlighted, a statement naming
  an encrypted column, its columns given the client's type and each value
  packed for this statement opened, SHIPPED; no masking, no partial value,
  no per-level projection. Right, the node and every node it replicates to:
  receives the statement as rewritten; stores and replicates envelopes,
  holds no key; its logs, statistics and the cluster WAL see only
  envelopes; an error carries only the envelope; returns an encrypted value
  in a pack the asking statement alone can open. A band: sealed before the
  first byte reaches a node, opened after the last byte leaves one. Three
  lines: TESTED, the renames and the row conditions in the proxy's unit
  tests, the nightly run of 2026-12-04; SHIPPED, the sealing and the
  opening, `ytproxy` 0.3.x, their unit tests not in a run read; ASSERTED,
  the placement, by the design. Placed at the end of *The way in is
  rewritten; the way out is forwarded, but for one case*.
- **rests on:** The tree and the renames by a query and a Parse - shipped,
  `ytproxy/README.md` §Rewriting the SQL; tested,
  `server::tests::statements_reach_the_node_rewritten` in the `deps` run
  `20261204-050027` (`ex/p3/14-the-pool-and-the-admin-rows/`). The row
  conditions - tested, `rewrite::tests` in the same run
  (`ex/p3/11-the-proxys-rewrite/`). The sealing, the description and the
  packs - shipped, `ytproxy/src/colenc/plan.rs` and `wire.rs` module
  headers, the unit tests not compiled in any run read
  (`ex/p3/13-the-proxys-own-tests/`). No masking - shipped as an absence.
  The node's side - derived from the node never receiving a plain value.
  The placement - asserted, `yt-cluster/secrets.md` (read for mechanism).

### Figure 3.14.2 - `img/p3-14-refusal-categories.svg`

- **alt:** a statement has three outcomes - rewritten, passed because it
  reads nothing covered, or refused before any node with the
  insufficient-privilege error - beside two lists of refusal categories:
  five for row access under the enforcement setting and five for an
  encrypted column whatever the setting, over a band: the proxy does not
  prove a statement safe, it rewrites the shapes it knows and the list is
  the security property
- **caption:** Failing closed. A statement on a covered table or an
  encrypted column is rewritten, or refused for a category the rewrite
  cannot make safe; the categories, not a proof of each statement, are the
  security property.
- **shows:** FAILING CLOSED IS A LIST OF REFUSAL CATEGORIES - AND THE LIST
  IS THE DESIGN. Top, a statement reaching ytproxy and three outcomes:
  rewritten, highlighted, a shape the rewrite knows, conditioned or sealed;
  passes, it reads nothing covered or no table; refused before any node,
  warm, a category it cannot make safe, the insufficient-privilege error.
  Left, ROW ACCESS - UNDER THE ENFORCEMENT SETTING, TESTED: 1 could hide a
  read (DO; CREATE of a function, procedure, view, rule, trigger); 2 cannot
  be read and names a covered table, unless its first word reads no table;
  3 reads a covered table in a form not conditioned (TABLE t, an INSERT
  from a query, a COPY of the table); 4 writes past the conditions (an
  upsert, a row moved on its path, a value not its to write); 5 nobody to
  filter for (no subject, or ids dropped); without the setting these go on
  as written with whatever conditions could be added. Right, AN ENCRYPTED
  COLUMN - WHATEVER THE SETTING, SHIPPED: 1 would compute on ciphertext; 2
  moves values it cannot see one by one; 3 would break a value's binding; 4
  would change what its own names mean; 5 names a column the map refused.
  A band: the proxy does not prove an arbitrary statement safe; it rewrites
  the shapes it knows. Two lines: TESTED, the row-access refusals but the
  procedure, the rule and the ids dropped, the nightly run of 2026-12-04;
  SHIPPED, the encrypted column's refusals, `ytproxy` 0.3.x, their unit
  tests not in a run read. Placed at the end of *Failing closed is a list
  of refusals, and the list is the design*, after its signpost.
- **rests on:** The row-access categories - shipped, `ytproxy/README.md`
  §The lsr rewrite; tested, `rewrite::tests` in the `deps` run
  `20261204-050027`, all but the procedure and the rule
  (`ex/p3/11-the-proxys-rewrite/`); the ids dropped - shipped,
  `ytproxy/src/rewrite_labac.rs`, behind the `labac` feature. The encrypted
  column's categories - shipped, `ytproxy/src/colenc/plan.rs` module
  header, the unit tests not compiled in any run read
  (`ex/p3/13-the-proxys-own-tests/`). The categories as categories -
  simulated in `ex/p3/14-a-tree-not-a-text/`. The band - asserted,
  `plan.rs` module header ("fail closed").

### Figure 3.14.3 - `img/p3-14-three-texts.svg`

- **alt:** one refusal told three ways - the client gets the
  insufficient-privilege error with a reason it can act on, the log gets
  who, which column, which rows and why, the audit gets who, which column
  and which rows and never a value, with the alert table for a refusal and
  a value that will not open - over what a refusal must not tell: a token
  taken as a password under one login name only, an unknown user asked as
  a known one is, and the admin rows without names and addresses
- **caption:** Three texts. The client is told what it can act on, the log
  why, and the audit who and where but never a value; and nothing in a
  refusal or a login tells which names are users.
- **shows:** A REFUSAL IS THREE TEXTS - EACH READER IS TOLD SOMETHING
  DIFFERENT. Left, warm, one refusal: a statement in a refused category,
  or a pack of the session's that will not open, which also ends the
  session; a line to three columns. THE CLIENT: the insufficient-privilege
  error before any node, with a reason it can act on - for an encrypted
  column the column, the groups that open it and the level it needed; for
  a level or a token, send it alone, as a simple query, between
  transactions; a token that does not hold, the authorisation failure. THE
  LOG: the record, who, which column, which rows and why; a column the map
  refused said once, when the map is built. THE AUDIT, highlighted: who,
  which column, which rows, never a value; each decrypt, encrypt, label
  update, job request and refusal to the append-only, synced audit table
  of the statement's database; a refusal and a value that does not open to
  the alert table as well. Below, WHAT A REFUSAL MUST NOT TELL, each
  TESTED: a token a password only under one configured login name, under
  another a wrong password; an unknown user asked the question a known one
  is asked; the admin rows without the names and the clients' addresses
  unless a setting asks. Two lines: SHIPPED, the three texts, the audit and
  the alert, `ytproxy` 0.3.x, read back in chapter 18, the alerts in 17;
  TESTED, the token and login answers and the admin rows, the nightly run
  of 2026-12-04. Placed at the end of *A refusal is three texts: the
  client's, the log's and the audit's*, after its signpost.
- **rests on:** The client's text - shipped, `ytproxy/src/server/colenc.rs`
  refusal helper, `src/colenc/access.rs` `Who::may` (its test not in a run
  read), `src/server/session.rs` refusal message. The log and the audit -
  shipped, `ytproxy/README.md` §Column encryption "Audit". A token that
  does not hold and a token under another name - tested,
  `server::tests::a_token_is_a_persons_password_over_tls` in the `deps` run
  `20261204-050027` (`ex/p3/10-the-proxys-levels/`). An unknown user asked
  alike - tested,
  `server::tests::an_unknown_user_is_asked_the_md5_question_when_every_user_is_md5`
  (`ex/p3/14-a-role-the-session-keeps/`). The admin rows - tested,
  `server::show::tests::redaction_drops_the_names_and_the_client_addresses_only`
  (`ex/p3/14-the-pool-and-the-admin-rows/`).

### Figure 3.14.4 - `img/p3-14-any-statement.svg`

- **alt:** a person in psql, a report tool, an application's prepared
  statement and, dashed and marked design, a language model writing over
  ClickHouse and DataFusion, all going into the same rewrite of the parse
  tree - the same rule, the same LABAC predicate for the asking subject,
  the same refusal list - and getting back only what the subject may read,
  over a band: a model is one more client of the rewrite, not a new trust
  boundary
- **caption:** Any statement. The rewrite does not ask who typed a
  statement, so an ad-hoc query, a tool's and an application's go through
  one rule; a model's statement is designed to be one more of them, and
  that path is not built.
- **shows:** ANY STATEMENT, WHOEVER WROTE IT, GOES THROUGH THE SAME
  REWRITE. Left, four writers: a person in psql, an ad-hoc query; a report
  tool, a query it builds; an application, its prepared statement; dashed
  and warm, a language model, a statement over the cluster's tables on the
  ClickHouse and DataFusion paths, DESIGN. Middle, highlighted, the proxy's
  rewrite of the parse tree, which does not ask who typed the statement:
  the same rule on the same tree; the same LABAC predicate for the subject;
  the same list of refusal categories; no known set of queries assumed; a
  dashed inset, DESIGN - FOR THE MODEL, its statement run as the subject
  who asked and its tables limited to the ones the subject reaches. Right,
  what comes back: the rows the subject may reach, or a refusal before any
  node; the same answer whoever wrote the statement. A band: a model is one
  more client of the rewrite, not a new trust boundary. Three lines:
  TESTED, the row conditions and their refusals, the nightly run of
  2026-12-04; SHIPPED, the rewrite of any statement, `ytproxy` 0.2.0 for
  rows and 0.3.x for the encrypted column; DESIGN, the model's statement
  run as the asking subject, signon's architecture, not built. Placed at
  the end of *A statement a language model writes is filtered like a
  person's*.
- **rests on:** One rule for any statement - derived, this chapter's
  sections on the parse tree and the refusal list; the rewrite - shipped,
  `ytproxy/README.md`; tested, `rewrite::tests` in the `deps` run
  `20261204-050027` (`ex/p3/11-the-proxys-rewrite/`). The model's path -
  design, `signon/README.md` architecture point 4 and
  `yt-cluster/arch1_22.md` point 4; no example.

## 3.15

### Figure 3.15.1 - `img/p3-15-four-rotations.svg`

- **alt:** a table of four operations called rotation - the master key
  version, a secret's value, the CA and certificates riding the version, a
  column's key - with what each changes, who asks, what it rewrites and
  what is no longer trusted when it is run, and below them, dashed, the app
  key, which no command of the store changes and which nothing in the
  cluster is rewritten for, over a band: none implies another
- **caption:** Four rotations and the app key. Each rotation answers a
  different loss of trust - a box, a value, a column's key - and none
  implies another; the app key has no rotation, because the cluster holds
  nothing of it to rotate.
- **shows:** FOUR THINGS CALLED ROTATION - EACH PROTECTS SOMETHING
  DIFFERENT - AND ONE THAT IS NOT. Five columns: operation, what changes,
  who asks, what it rewrites, no longer trusted. Highlighted, the master key
  version: the key every value is sealed under; the operator on the leader,
  or the retiring command; every envelope, every wrap, the canary; a box;
  SHIPPED 1.19.0. A secret's value: the value itself, a password, an API
  token; the operator naming one secret on the leader; that secret's row; a
  value; SHIPPED 1.20.8. The CA and certificates: the transport's
  identities; nobody, they ride the master key version; a CA and a
  certificate per node, per version; a box, with the version; SHIPPED
  1.19.0. A column's key: the store secret that seals one encrypted column;
  a person through ytproxy, as a cluster job; every value in the column, the
  only rotation that touches rows; a column's key; SHIPPED YT CLUSTER 1.21.7
  AND YTPROXY 0.3.x. Dashed and warm, the app key: seals a node's
  `node.key`, authenticates ytctl to it; no command of the store, given out
  of band; nothing in the cluster; a box: retire it; NO ROTATION. A band:
  none implies another - a master key rotation leaves a leaked database
  password valid, a value's rotation leaves a box that held the master key
  able to open the new value. Three lines: SHIPPED, the master key and the
  CA 1.19.0, a value 1.20.8, the column job YT Cluster 1.21.7 and `ytproxy`
  0.3.x; SHIPPED, the groups' JSON that names a column's keys, `signon`
  1.2.0; every rotation an operator's or a person's command, none on a
  schedule. Placed at the end of *Four things called rotation, and one that
  is not*, after its signpost.
- **rests on:** The four rotations - shipped, the store design's sections
  on rotation and on a value's rotation (read for mechanism),
  `release-notes/1.19.0.md`, `release-notes/1.20.8.md`,
  `yt-cluster/release-notes/1.21.7.md`, `ytproxy/README.md` Column
  encryption; the tool's own words in the `lxc` run `20261204-050027`
  (`ex/p3/15-the-tools-own-words/`). None implies another - derived, as
  the chapter's status table. The app key - derived from the key hierarchy
  and the operator surface read for absence. The groups - shipped, `signon`
  1.2.0, as chapter 13.

### Figure 3.15.2 - `img/p3-15-retire-or-pause.svg`

- **alt:** the retiring command on the leader as one transaction that
  deletes the node's approval record, kept public key, wraps and
  certificates, lists its key as revoked and rotates the master key, beside
  a pause that keeps the versions and the record, writes the paused node's
  wrap in a rotation and re-arms it on resume with no operator; below, what
  the retired node keeps - every envelope it has and every value it already
  read - and loses - every later value and its seat on the transport - then
  each value rotated, and a retired node coming back as a fresh identity
- **caption:** Retire or pause. Retirement deletes the node's seat and
  rotates in one transaction, protecting what is written next; what the
  node already read stays read, so each value that matters is rotated after
  it. A pause keeps everything and revokes nothing.
- **shows:** RETIREMENT IS A DELETION AND A ROTATION IN ONE COMMAND - A
  PAUSE IS NEITHER. Top left, highlighted, `ytctl --skv-retire <uuid>` on
  the leader, one cluster transaction, three cells: DELETES the approval
  record, the kept public key, every wrap addressed to it, its certificates
  (SHIPPED, NOT ASSERTED BY K13); LISTS AS REVOKED its key, a TLS handshake
  refusing a revoked key; ROTATES a new master key version wrapped for every
  other approved node and the recovery key, with `peer_tls` a new CA, the
  old CA and its certificates going when the old version retires; TESTED -
  K13, ON THE DESIGN'S RECORD, NOT IN THE NIGHTLY. Top right, A PAUSE -
  MAINTENANCE: keeps its versions and its approval record; a rotation while
  it is paused writes its wrap anyway; on resume it proves it holds the
  current version and the leader re-arms it, no operator; revokes nothing,
  costs nothing to undo; SHIPPED - NO PUBLIC SCRIPT AIMS AT IT. Below, THE
  RETIRED NODE: warm, KEEPS every envelope it already has, of every version
  it held, and every value it already read, the command printing that
  protecting the older values means changing them, ASSERTED, THE SENTENCE
  TESTED - K13; highlighted, LOSES every value written after the retirement
  and, with `peer_tls` required, its seat - a data call refused, the join
  request, enrollment and an anonymous ping giving nothing until an
  approval - TESTED - K13: NO LATER VERSION, THE KEY REVOKED. THEN, change
  each value that matters with a value's rotation, the old one still working
  meanwhile, DERIVED - NO RUNBOOK; A RETIRED NODE THAT COMES BACK, a fresh
  enrollment, approval and record, wraps of the live versions only, the
  revocation gone, TESTED - K13. A band: pause a box going away for a disk
  swap; retire a box leaving the operator's custody, and rotate its values
  after it. Two lines: TESTED, K13 of the store's public script on the
  design's run record, not in the nightly; SHIPPED 1.19.0, the
  certificates' deletion and the pause, with no public assertion. Placed at
  the end of *Pause is not retirement, and re-approval is a fresh
  identity*, after its signpost.
- **rests on:** The transaction - shipped, the store design's build table
  and its section on paused, retired and re-admitted nodes (read for
  mechanism); tested, `topology/34_skv_store.sh` K13 on the design's run
  record, not in the nightly (`ex/p3/01-retired-node/`); the tool's words
  in the `lxc` run `20261204-050027` (`ex/p3/15-the-tools-own-words/`). The
  certificates' deletion - shipped, not asserted by K13. The seat - shipped,
  the transport's three doors as chapter 04; derived for a retired key. The
  pause - shipped, no public script. Retire, then rotate the values -
  derived. The whole sequence - simulated in
  `ex/p3/15-what-retirement-reaches/`.

### Figure 3.15.3 - `img/p3-15-recovery-key.svg`

- **alt:** a key pair made outside the cluster by the operator, its public
  half given to genesis and its private half kept by the operator with no
  stated custody; the cluster's rows holding, per master key version, the
  node wraps and a recovery wrap, a retired version's recovery wrap kept for
  an old backup; when every node.key is lost, the recover command on the
  leader opens the current version's recovery wrap and the other nodes
  enroll and are approved; without a recovery key, genesis with its discard
  option and every value put again
- **caption:** The recovery key. Every version gets one more wrap, for a key
  whose private half never enters the cluster; K14 shows it bringing back a
  cluster whose every key was deleted, and nothing yet shows it opening an
  old backup.
- **shows:** THE RECOVERY KEY - ONE MORE WRAP OF EVERY VERSION, OPENED BY A
  KEY THE CLUSTER NEVER SEES. Left, warm, OUTSIDE THE CLUSTER, the
  operator: a key pair made outside the cluster; the private half stored
  nowhere in the cluster, the operator's to keep; the public half given to
  genesis; custody, no stated procedure, chapter 02's gap. An arrow to the
  middle, THE CLUSTER'S ROWS, PER VERSION: v1 by `ytctl --skv-genesis` in
  one transaction, its node wraps and canary deleted when v1 retires, its
  RECOVERY WRAP highlighted; v2 by a rotation in one transaction, node
  wraps, canary and its RECOVERY WRAP; a retired version's recovery wrap may
  stay, so an old backup made under it can still be opened by the key's
  holder, SHIPPED - NO PUBLIC CHECK OF A KEPT WRAP. An arrow to the right,
  highlighted, EVERY `node.key` LOST AT ONCE: the recover command on the
  leader, given the private half's file, opens the current version's
  recovery wrap and the leader holds it; the others enroll with new keys,
  the operator approves each; TESTED - K14, NOT IN THE NIGHTLY. Below it,
  WITHOUT A RECOVERY KEY: `ytctl --skv-genesis` with its discard option,
  every row of the store deleted, every value put again. A band: K14
  recovers a live cluster whose keys were deleted and reads the value sealed
  before the loss on every node; no test opens an old backup with a kept
  recovery wrap. A box, WHAT THE CLUSTER HOLDS OF THE RECOVERY KEY: its
  public half and one wrap of each version made since genesis, never the
  private half, which is read from a file the operator gives the recover
  command. Three lines: TESTED, K14 of the store's public script on the
  design's run record, not in the nightly; SHIPPED 1.19.0, the public half
  at genesis, a recovery wrap per version, kept when its version retires;
  DERIVED, the custody gap - the fixture makes the key pair beside the
  test, a convenience, not a procedure. Placed at the end of *The recovery
  key: the one key the cluster never sees*, after its signpost.
- **rests on:** The public half at genesis, the wrap per version, the
  private half outside, recovery on the leader, genesis with the discard
  option - shipped, the store design's key hierarchy, rotation, failure and
  operator-surface sections (read for mechanism), `release-notes/1.19.0.md`;
  the tool's words in the `lxc` run `20261204-050027`
  (`ex/p3/15-the-tools-own-words/`). K14 - tested on the design's run
  record, not in the nightly (`ex/p3/01-backup-is-ciphertext/`). The kept
  wrap - shipped, corrected at step 3 from tested: K12's store has no
  recovery key. The custody gap - derived, as chapter 02.

## 3.16

### Figure 3.16.1 - `img/p3-16-held-message.svg`

- **alt:** a producer's put on the queue's producer key, as on any queue,
  held on the leader as a record of the waiting message with its votes
  beside the definition's record, the state key written after the record
  and deciding nothing, two approvals put on the state key, and the release
  in order - into the queue as the producer's put, the record deleted, the
  state deleted - to a consumer that does nothing new and is delivered the
  message at least once
- **caption:** A held message. The gate sits in front of the queue's
  dispatcher: the producer's put and the consumer's delete are what they
  are on any queue, and what changes is that the leader keeps the message
  until the count is complete.
- **shows:** A GATED QUEUE HOLDS THE MESSAGE - THE PRODUCER AND THE CONSUMER
  DO NOTHING NEW. Left, PRODUCER, as on any queue: put `/q/pay/p/k1` =
  `pay 100`, the same permission, write on its producer key. Below it,
  VOTES, ON THE STATE KEY: ann approve, 1 of 2; bob approve, 2 of 2; on any
  node, sent on. Middle, highlighted, THE LEADER - ONE NODE DECIDES: the
  record of the queue's definition, need 2, put by root on `/approval/pay`;
  the record of the waiting message, the producer's key and value and the
  votes so far, on a majority before the answer, taken over by a new leader
  so no vote is lost; dashed, the state `/approval/pay/k1`, an ordinary key
  written after the record, which shows the votes and decides nothing.
  Right, highlighted, THE RELEASE, IN ORDER, at the approval that completes
  it: 1. into the queue as the producer's own put, 2. the waiting record
  deleted, 3. the state key deleted; then CONSUMER - NOTHING NEW: one
  consumer, a delete acknowledges, at least once - its work safe to run
  twice, as for any queue. A band: a queue with no definition is
  untouched. Three lines: TESTED IN ETCDS 0.25.2, the crate's public CI
  with `approvals` - the hold, the votes, the release, the forwarding;
  SHIPPED, the records on a majority and a new leader's takeover, no test
  of the gate changing the leader; DESIGN INSIDE YT CLUSTER, `ytserv`
  builds `etcds` without the feature. Placed at the end of *A gated queue
  holds the message; the producer and the consumer do nothing new*, after
  its signpost.
- **rests on:** The hold, the keys, the release order, at least once -
  shipped, `etcd/approval.md` and `etcd/agent.md` §Approvals; tested,
  `etcds` CI run `46927785438`, job `test (--features approvals)`
  (`ex/p3/16-the-gates-own-tests/`). The takeover - shipped, `etcd/agent.md`
  §System records and the 0.25.0 release notes; no gate test changes the
  leader. Not in YT - design, `etcd/agent.md` §In YT Cluster.

### Figure 3.16.2 - `img/p3-16-six-levels.svg`

- **alt:** a staircase of the approval scale on one queue - no level, view,
  comment, recommend, approve, veto, override - each step with its vote's
  value and effect, approve allowing, veto stopping and override undoing a
  stop, with notes that a level gives every action below it, that LABAC and
  not a key-range grant decides, and that no vote disapproves
- **caption:** Six levels on one queue. Only 4 counts toward the release;
  stopping a request takes 5 and reversing a stop takes 6, and nothing at 4
  takes an approval back.
- **shows:** SIX LEVELS ON ONE QUEUE, FROM VIEW TO OVERRIDE - SIGNON'S
  SCALE, THE GATE'S EFFECTS. A staircase rising left to right. 0, dashed,
  no level: nothing, not even a comment. 1 view: no vote, reading the state
  is the key's read permission. 2 comment, `comment TEXT`: kept on the
  state with its author. 3 recommend: kept, counts for nothing. 4,
  highlighted, approve: counts once per account, the one that completes the
  count releases it. 5, warm, veto: blocks every approval and drops the
  ones collected, carries no reason. 6 override: lifts a veto, the count
  starts from none, the dropped approvals stay dropped. Under 4, 5 and 6:
  ALLOWS, STOPS, UNDOES A STOP. Top left: a level gives its action and every
  one below it; the level is `signon`'s LABAC on the queue as a resource of
  the definition's kind, key-range grants playing no part; warm, no vote
  disapproves - an approval is never taken back, at 4 a reviewer can only
  withhold it. A band: stopping a request takes a strictly higher level
  than allowing it, and reversing a stop a higher one again. Four lines:
  TESTED IN ETCDS, the integration test - no level refused even a comment,
  3, 4 and 5 each refused the action above; SHIPPED, the scale in `signon`
  1.1.0 and its effects in `etcds` 0.25.0, a kind's own levels and the
  ceiling not in the tests; DERIVED, stopping costs more than allowing;
  DESIGN INSIDE YT CLUSTER. Placed at the end of *Six levels, from view to
  override*, after its signpost.
- **rests on:** The scale and its effects - shipped, `etcd/approval.md` §Who
  may what, `signon/README.md` §LABAC (read for mechanism),
  `signon/release-notes/1.1.0.md`; tested, `etcds` CI run `46927785438`
  (`a_message_waits_for_its_approvals`, `ex/p3/16-the-gates-own-tests/`).
  Stopping costs more - derived from the scale, as the status table.

### Figure 3.16.3 - `img/p3-16-before-the-cluster.svg`

- **alt:** today ytserv embedding etcds for its leader, leases, locks and
  sequences without auth or approvals, then five design steps in order - a
  peer token from the secret store, signon's tables synced in the cluster's
  database, ytserv's own calls sent as a peer's, rppd taking the same
  settings, and then the gate with signon's LABAC tables and etcds built
  with approvals - each resting on an earlier chapter
- **caption:** What lands before the cluster uses the gate. Four security
  prerequisites come first, each an earlier chapter's mechanism; the gate
  is the last step, and none of the five is built.
- **shows:** WHAT HAS TO LAND BEFORE THE CLUSTER CAN USE THE GATE - FIVE
  STEPS, IN ORDER. Top, TODAY IN YT CLUSTER: `ytserv` embeds `etcds` 0.25
  for its leader, leases, locks and sequences, SHIPPED, and builds it
  without auth and without approvals - inside the cluster the gate is
  design. Five dashed boxes joined by arrows: 1 a peer token - a secret
  every node shares, on each call between nodes, taken from the secret
  store before any node turns auth on, CHAPTER 05; 2 `signon`'s tables in
  the cluster's database, synced like any table, a session known on every
  node, last seen written at most once a minute, CHAPTER 06; 3 `ytserv`'s
  own calls - its in-process membership calls to the embedded `etcds`, sent
  as a peer's with the token; 4 `rppd` - embeds `etcds` the same way in the
  full build and takes the same settings from `ytserv`; 5, highlighted,
  then the gate - `signon`'s LABAC tables in the cluster's database and
  `etcds` built with `approvals`, CHAPTERS 09, 10. Two lines: DESIGN, every
  step, none built, the order the crate's own account of its use in YT;
  TESTED STANDALONE, the gate itself in `etcds`' public CI, not inside the
  cluster. Placed at the end of *What has to land before the cluster can
  use any of it*.
- **rests on:** Today - shipped, `etcd/agent.md` §In YT Cluster "Leader,
  leases, locks and sequences - adopted". The five steps - design,
  `etcd/agent.md` §"Auth - not adopted yet" and §"Approvals - not adopted
  yet", `etcd/release-notes/0.25.0.md` (the peer token). The gate tested
  standalone - `etcds` CI run `46927785438`
  (`ex/p3/16-the-gates-own-tests/`).

### Figure 3.16.4 - `img/p3-16-gate-and-flow.svg`

- **alt:** a table of what a process has - steps in order, branches,
  deadlines and escalation, who may act at each step, how many must approve
  - against what the shipped gate has and where the no-code design puts
  each, with the executor in rppd and a BPMN subset mapped to steps, an
  element outside it refused by name
- **caption:** A gate is not a process. The gate has one count and one set
  of levels per queue; steps, branches and deadlines belong to a flow whose
  executor and BPMN mapping are design.
- **shows:** A GATE IS NOT A PROCESS - WHAT A FLOW ADDS, AND WHERE THE DESIGN
  PUTS IT. Three columns: A PROCESS HAS; highlighted, THE GATE - SHIPPED IN
  ETCDS; dashed and warm, THE DESIGN - NOTHING BUILT. Steps in order: one
  message, one count; each step a gate of its own on a queue named for the
  flow and the step, the order the executor's. Branches: none; a branch on
  the step's outcome, decided by the executor. Deadlines and escalation: a
  message waits until it is approved or withdrawn; a timer on the step, run
  as a scheduled function of `rppd`. Who may act at each step: the levels
  on one queue; the step's candidate groups written as LABAC entries at the
  approve level on that step's queue. How many must approve: `need`; the
  step's completion count written as `need`. A line: the executor that
  walks a flow's steps is designed to run in `rppd`, beside the functions
  that would consume the released messages. A dashed box, BPMN - AN
  EXCHANGE FORMAT, NOT AN ENGINE, A SUBSET MAPPED: user task to an approval
  or form step, service or script task to a script step, exclusive gateway
  to one branch, parallel gateway to all branches, sub-process to a
  sub-flow, timer to a wait; warm, an element outside the subset is refused
  by name, and nothing in any source executes, imports or exports BPMN. Two
  lines: SHIPPED, the gate - one count, one set of levels per queue, no
  memory of a step, no clock; DESIGN, the third column, the executor in
  `rppd` and the BPMN subset, Part 5's chapter 11 owning the modelling.
  Placed at the end of *A gate is not a process: what a flow adds*.
- **rests on:** The gate - shipped, `etcd/approval.md`. The third column,
  the executor and the BPMN subset - design, the no-code design in
  `ytcluster_ui` (read for mechanism), as the status table. No BPMN
  artefact - derived, absence in the sources read.

## 3.17

### Figure 3.17.1 - `img/p3-17-two-halves.svg`

- **alt:** three parts side by side - in ytserv the sink that files a row
  into the alert table on the node, tested, with yt_info's error view over
  it; on top of it the delivery design of route, group wait, a sender and
  five channels, none built; and beside both, not wired to either, signon's
  notifier with the same five channels and sixteen templates, tested in its
  own CI - with ytserv not depending on signon and ytproxy building it
  without notify
- **caption:** Three parts, not one path. The cluster files and shows; what
  would send its rows is a document; the library that does send lives
  beside the cluster and is not connected to it.
- **shows:** THREE PARTS, NOT ONE PATH - WHAT FILES, WHAT WOULD SEND, WHAT
  SENDS BESIDE. Bottom left, highlighted, THE SINK IN YTSERV - ON EVERY
  NODE, SHIPPED - TESTED: one function, log first, then a row; the alert
  table on the node, beside the configuration table; a row it cannot write
  is a log line, never the caller's error; `yt_info`'s error view reads it,
  and nothing sends it. Above it, dashed, DELIVERY - DESIGN, NOTHING BUILT:
  route by class and source; a group wait of about thirty seconds, a repeat
  after hours, one resolved message, a silence until a time; the leader
  sends, a node falls back; five channels on `ytserv`'s own HTTP client; a
  mark on the row once sent, at least once; an arrow up, laid on top, a
  channel down loses nothing. Right, highlighted, SIGNON'S NOTIFIER -
  BESIDE: a library with no routes and no table; the same five channels at
  once, one result per channel; sixteen more by template, fixed when the
  crate is built; the features `notify` and `notify-templates`; an address
  a secret, scrubbed; a bounded request that gives up fast; SHIPPED IN 1.0.0
  AND 1.0.1, TESTED IN ITS CI AT 1.2.0. Warm: not wired to the cluster -
  `ytserv` does not depend on `signon`, `ytproxy` builds it without
  `notify`. Three lines: TESTED, the sink in the nightly of 2026-12-04, the
  notifier in `signon`'s public CI; DESIGN, every channel, rule, route and
  sender on the cluster's side; DERIVED, the two halves separate, from the
  manifests. Placed at the end of *Three statuses in one chapter*, after its
  signpost.
- **rests on:** The sink - shipped, `ytserv`'s alert module (read for
  mechanism); tested, nightly run `20261204-050027`
  (`ex/p3/17-the-sink-in-the-nightly/`). Delivery - design, the cluster's
  alert-delivery design, as the status table. The notifier - shipped,
  `signon/release-notes/1.0.0.md`, `1.0.1.md`, `signon/README.md`; tested,
  `signon` CI `e2e` run `47385705078`
  (`ex/p3/17-the-notifiers-own-tests/`). Separate - derived, the manifests
  of `ytserv`, `ytproxy` and `signon`.

### Figure 3.17.2 - `img/p3-17-who-files.svg`

- **alt:** six sources inside ytserv - recon, health, config, meter, apply,
  split - and ytproxy as a second writer under a source of its own, each
  filing through one function into the alert table of its node, warning or
  critical, with yt_info's error view reading it; a node that is down writes
  nothing, and the node, S3, sge and rppd sources are design
- **caption:** Who writes an alert. Six subsystems of the node and one proxy
  beside it file rows; a node that is down files nothing of its own, and the
  sources that would cover it are design.
- **shows:** WHO WRITES AN ALERT - SIX SOURCES IN THE NODE, ONE PROXY BESIDE
  IT. Left, YTSERV ON ONE NODE - SIX SOURCES, six cells: recon - critical,
  highlighted, blocks a row, no majority; health, its warnings and
  criticals; config, a setting refused in use; meter, the ledger's broken
  chain; apply - critical, fails here in SQL, again; split - warning, two
  leaders in one term. An arrow to ONE FUNCTION: log first, then a row,
  never fails its caller; an arrow to THE ALERT TABLE: on this node, not
  replicated; class warning 2, critical 3, the health monitor's scale;
  source, subject, detail and the row's key; beside the configuration
  table; seen from three nodes, three rows. Below it, YT_INFO'S ERROR VIEW,
  the open alerts newest first. Below the sources, YTPROXY - A SECOND
  WRITER: a refused column-encryption statement, a value that does not
  open, critical, a source of its own, its arrow into the alert table of the
  statement's database. Dashed, DESIGN ADDS FOUR SOURCES: a node that is
  down, filed by the leader; the S3 store; the schema jobs `sge` runs;
  `rppd`'s timed functions. Warm: a node that is down writes no row of its
  own; each node sees only its own rows. Three lines: TESTED in the nightly
  of 2026-12-04, recon's blocked row filed at critical and the two classes;
  SHIPPED, the other five sources and `ytproxy`'s rows in 0.3.x; DESIGN, the
  node, S3, `sge` and `rppd` sources. Placed at the end of *What files, and
  what cannot: six sources and a node that is down*, after its signpost.
- **rests on:** The six sources, the function, the table and the view -
  shipped, `ytserv`'s alert module and `yt_info` (read for mechanism);
  tested, nightly run `20261204-050027`, the topology script and the sink's
  unit test of the classes (`ex/p3/17-the-sink-in-the-nightly/`).
  `ytproxy` - shipped, `ytproxy/README.md` §Column encryption. The four
  added sources and the node that is down - design, the cluster's
  alert-delivery design.

### Figure 3.17.3 - `img/p3-17-filed-once.svg`

- **alt:** a timeline of one alert key - the first occurrence filed as a row
  with a log line, repeats inside the window held back and counted, a clear
  that sets a resolved time and forgets the key, and the next occurrence
  filed at once - with yt_info's error view showing the open rows and the
  filed and held-back counters, and nothing sent
- **caption:** Filed once, held back, resolved. The window keeps the table
  readable and the counters keep a repeat visible; a clear keeps the row and
  re-arms the key. None of it sends anything.
- **shows:** FILING DEDUPLICATES AND RESOLVES - IT DOES NOT DELIVER. One
  key: the same source, subject and row key. A timeline: filed, a row and a
  log line; the window, five minutes, not a setting, as a band; repeats in
  it held back, counted; a clear - the open rows get a resolved time and
  stay, the key is forgotten; filed at once - the next occurrence waits for
  no window. Below, highlighted, YT_INFO - THE ERROR VIEW: the open alerts
  newest first, time, class, source, subject, row and detail; two counters,
  filed and held back as repeats; without them, none and the same alert
  many times look alike. Beside it, TWO MORE RULES: a check can ask first,
  whether a row is due, before its own log line; a first pass closes what it
  no longer sees, its own open rows, in one statement. A band: nothing here
  sends a message. Three lines: TESTED in the nightly of 2026-12-04, filed
  once then held back, rows and sources apart, a clear re-arms; TESTED in
  the same run, a blocked row filed, unresolved and open in `yt_info`;
  SHIPPED, the five minutes, the resolved time, asking first, the first
  pass. Placed at the end of *Filing deduplicates; it does not deliver*,
  after its signpost.
- **rests on:** The window, the clear, asking first, the first pass and the
  view - shipped, `ytserv`'s alert module and `yt_info` (read for
  mechanism). Tested - nightly run `20261204-050027`, the sink's unit tests
  and the topology script (`ex/p3/17-the-sink-in-the-nightly/`); the
  window's length and the resolved time are not checked by a test.

## 3.18

### Figure 3.18.1 - `img/p3-18-eight-columns.svg`

- **alt:** the audit table's eight columns - an id, a time, who, through
  what, the action, the subject, the rows and a detail - each with what it
  holds, and beside them the value, in no column; a random uuid because rows
  are written on many nodes; registered so that pg_dump carries its rows;
  shipped in the extension's SQL version 1.21
- **caption:** One table, eight columns. Each answers who, what, when or
  through what; none answers what the value was.
- **shows:** ONE TABLE, EIGHT COLUMNS - AND NO VALUE IN ANY OF THEM. Left,
  highlighted, THE AUDIT TABLE - IN THE EXTENSION'S SCHEMA, beside the
  configuration table and the job table, eight cells: an id, a random uuid
  made by the database; a time, the time of the insert, by default the
  node's clock; who, `signon`'s account id or a job's requester; through
  what, the component that wrote the row; the action, one word - decrypt,
  encrypt, refuse, label, apply, revert, rotate, compact; the subject, the
  column by its full name of database, schema, table and column; the rows,
  a row's key, a count or a range; a detail, free text, a reason or a job's
  id. Right, dashed, THE VALUE - IN NO COLUMN: the subject is a name, the
  rows are keys or a count, the detail is the engine's own words; a row
  records that a person read a column of a row, never what it said. Below
  it, A RANDOM UUID, NOT A SEQUENCE: rows are written on many nodes and
  replicated to all of them, no shared sequence numbers them; EXTENSION
  CONFIGURATION DATA: `pg_dump` carries its rows, not an empty table. Two
  lines: SHIPPED, the extension's SQL version 1.21, in YT Cluster 1.21.7 and
  YT Cluster lite 1.21.7; DERIVED, a uuid because no shared sequence numbers
  rows written on many nodes. Placed at the end of *The audit table: one
  table, eight columns, and no value in any of them*, after its signpost.
- **rests on:** The columns, the absent value and the dump registration -
  shipped, `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` (column names
  described in words); the release notes of YT Cluster 1.21.7 and YT
  Cluster lite 1.21.7. The uuid's reason - derived, from the job table's
  comment on its id. Modelled in `ex/p3/18-an-append-only-record-model/`.

### Figure 3.18.2 - `img/p3-18-append-only.svg`

- **alt:** four statements on the audit table passing the operator's grants
  - INSERT to the proxy's audit login, SELECT to readers, none from the
  extension - and two triggers calling one function that refuse an update,
  a delete and a truncate whatever the grant says, with ytctl making the
  table where it is missing and counting the two triggers; shipped in YT
  Cluster 1.21.7, the topology script listed with no run result read
- **caption:** Append-only is a trigger, not a grant. A grant decides who
  may try a statement; the triggers refuse an update, a delete and a
  truncate to anyone, and ytctl counts them.
- **shows:** APPEND-ONLY IS A TRIGGER, NOT A GRANT - AND YTCTL CHECKS IT IS
  THERE. Left, A STATEMENT: INSERT, UPDATE, DELETE, TRUNCATE. Middle,
  GRANTS - THE OPERATOR'S: the extension grants none at all; INSERT to the
  proxy's audit login; SELECT to the table's readers; a role later granted
  UPDATE, DELETE and TRUNCATE as well passes this box and is refused at the
  next, all three; a grant decides who may try, not what the table allows.
  Right, highlighted, TWO TRIGGERS, ONE FUNCTION - IN THE DATABASE: one per
  row, refuses an update and a delete; one per statement, refuses a
  truncate, which no row trigger sees; both call one function, which raises
  the insufficient-privilege error naming the operation. Warm arrows for
  the three refused statements; warm: refused whatever the grant says.
  Below left, an INSERT by a role granted it appends a row. Below right,
  highlighted, YTCTL: makes the table where the extension did not, same
  columns, function and two triggers, each statement making only what is
  missing; counts the two append-only triggers when it registers the table
  for replication, every run. A band: the property is independent of
  grants; a record its writer could edit is a log, not an audit. Two lines:
  SHIPPED IN YT CLUSTER 1.21.7, the two triggers and the function, `ytctl`'s
  table and its count; LISTED, NO RUN RESULT READ, the topology script - a
  probe role given all three, refused each, the row still there. Placed at
  the end of *Append-only is a trigger in the database, and ytctl checks it
  is there*, after its signpost.
- **rests on:** The triggers, the function and the grants - shipped,
  `yt_cluster--1.21.sql` (trigger names and error code described in words)
  and its comment above the table. `ytctl` - shipped,
  `ytctl/src/actions/server_config.rs` and `job_table.rs` (read for
  mechanism). The topology script - listed, no run result read,
  `yt-cluster-lite/tests/topology/34d_colenc.sh`, as the status table. Modelled
  in `ex/p3/18-an-append-only-record-model/`.

### Figure 3.18.3 - `img/p3-18-three-tables.svg`

- **alt:** a grid of the audit, job and alert tables - what a row is,
  whether it is replicated, whether a row changes, who is named and what
  the table is for - with the audit table read by the leader and the alert
  table node-local; shipped in the extension's SQL version 1.21, the
  comparison derived
- **caption:** Three tables, three contracts. Only the audit table is both
  on every node and never changed, and only it decides that a job is done.
- **shows:** THREE TABLES, THREE CONTRACTS - AUDIT, JOB, ALERT. Three
  columns, the audit table highlighted, five rows. What a row is: one
  action on an encrypted column; one job; one operational problem seen by
  one node. Replicated: yes; yes; warm, no - node-local. A row changes:
  never, refused by trigger; yes, its state moves; once, a resolved time is
  set. Who is named: the account or the requester; the requester's login
  and the approving leader's id; nobody, a source subsystem. What it is:
  someone did something, said on every node; the account of a job, a
  history line per move; an operator's to-do list, three nodes, three rows.
  Under the audit column, highlighted, read by the leader: an apply waits on
  its rows. A band: an alert says something needs attention on one node; an
  audit row says someone did something, on every node. Two lines: SHIPPED IN
  THE EXTENSION'S SQL VERSION 1.21, the three tables, IN YT CLUSTER 1.21.7,
  the leader's read-back; DERIVED, the comparison, from the three tables'
  definitions. Placed at the end of *Three tables, three contracts: audit,
  job, alert*, after its signpost.
- **rests on:** The three tables - shipped, `yt_cluster--1.21.sql`, the
  comments and DDL of the audit, job and alert tables (column names
  described in words). The read-back - shipped, `ytserv`'s column-encryption
  job module (read for mechanism). The comparison - derived. Modelled in
  `ex/p3/18-three-tables-and-a-job-model/`.

### Figure 3.18.4 - `img/p3-18-reviewer-today.svg`

- **alt:** what a reviewer reads today with no agreement - the MIT
  extension, the MIT components around it, the dual-licensed test estate
  and the published disclosure policies - beside ytctl and ytserv,
  dual-licensed for use, whose review path is a design: a read-only copy
  per customer, an open comparison tool and a byte-for-byte rebuild
- **caption:** Audit-ready, by component. The public half is readable in
  full today; for the two server binaries, review is a design under
  agreement.
- **shows:** AUDIT-READY, BY COMPONENT - WHAT A REVIEWER READS TODAY, AND
  WHAT IS A PLAN. A line: pillar 24, the source of `ytctl`, `ytserv` and the
  extension open to audit under either licence - the code, not a promise.
  Left, highlighted, TODAY, WITH NO AGREEMENT - SHIPPED: the extension,
  `yt_cluster`, MIT, from public `yt-cluster-lite`, its DDL and the audit
  table's; the components around it, MIT and public - `ytproxy`, `signon`,
  `etcds`, `rppd`, `sge`, `diff-doc-rs`; the test estate,
  `yt-cluster-lite/tests`, dual-licensed as the package, its scripts public;
  coordinated disclosure and supported versions, published by
  `yt-cluster-lite` and `sge`. Right, YTCTL AND YTSERV - DUAL-LICENSED -
  SHIPPED: PolyForm Noncommercial 1.0.0 or a DBinvent commercial licence,
  evaluation free, no cap on nodes or features; warm, the licence grants
  use, not a public source tree. An arrow down to, dashed, THEIR REVIEW PATH
  - DESIGN, UNDER AGREEMENT: a private, read-only copy per customer, the
  public repositories pinned by commit, not copied; an open comparison
  tool, copy against copy; a rebuild that proves the copy byte for byte,
  depending on build work still to do. A band: source-available under
  agreement is not open source in the OSI's sense; open source is the
  stated goal. Two lines: SHIPPED, the licences from the licence files,
  disclosure and supported versions from `yt-cluster-lite` and `sge`;
  DESIGN, the copy per customer, the comparison tool and the rebuild, all
  three. Placed at the end of *What a reviewer gets today, and what is still
  a plan*.
- **rests on:** The licences - shipped, `yt-cluster/ytctl/LICENSE`,
  `yt-cluster-lite/tests/LICENSE` and each component's MIT licence. Disclosure -
  shipped, `yt-cluster-lite/SECURITY.md`, `sge/SECURITY.md`. Pillar 24 -
  `yt/pillars.md`. The review path - design, `yt-cluster/osi_watermark.md`
  (marking mechanics and layout not reproduced).

## 3.19

### Figure 3.19.1 - `img/p3-19-four-estates.svg`

- **alt:** four estates side by side - the nightly's topology and hierarchy
  suites, tested on 2026-12-04 with topology-3 at 473 passed and none
  failed; the crates' unit tests, tested in the nightly's deps suite with
  default features; the store's own scripts outside the nightly, with a
  record of 2026-10-13 not re-read; and the leveled-access suite, run by
  hand with no run committed, so asserted - with the session lock and the
  two modes in two different runs
- **caption:** Four estates, four kinds of record. Two were read as runs on
  2026-12-04; one is carried from the chapters before this one; the leveled
  access path is what its scripts assert.
- **shows:** FOUR ESTATES OF EVIDENCE - WHAT EACH COVERS, AND THE RUN READ.
  Top left, highlighted, THE NIGHTLY - TOPOLOGY AND HIERARCHY - TESTED:
  `topology-3`, 473 passed, 0 failed; the run of 2026-12-04 08:04 UTC, build
  1.21.11; the join test 41, the privilege test 6, the session lock 20, the
  column-encryption job script 9; `topology-1`, 308 passed - the alert
  script 16; `hier`, 111 passed - the link TLS script 15; not published:
  other suites failed in those runs. Top right, highlighted, THE CRATES'
  UNIT TESTS - DEPS SUITE - TESTED: the run of 2026-12-04 05:00 UTC, forced;
  `signon` 87, `ytproxy` 483 and 1, `etcds` 198 and 1, Schema Guard's crate
  208, `sge` 150 and 10, all passed; default features, library and binary
  tests; integration tests and features left off not counted; the release
  notes state the fuller figures, `signon` 197, `ytproxy` 492, Schema Guard
  219. Bottom left, THE STORE'S OWN SCRIPTS - OUTSIDE THE NIGHTLY: genesis,
  wraps, rotation, retirement, recovery; mutual TLS, a function's secret,
  the broker bridge; green on a four-node fixture on 2026-10-13, as chapters
  02 to 05 and 15 report; NOT RE-READ HERE; NO LATER RUN READ. Bottom right,
  dashed, THE LEVELED-ACCESS SUITE - RUN BY HAND: the identity provider,
  `signon`'s rules, both of `ytproxy`'s modes; seven scripts, complete and
  public; not in the nightly's suite list, results or coverage file; NO RUN
  COMMITTED - ITS SCRIPTS ASSERT. Warm: two halves, two runs - the session
  lock passed in the nightly on a node, the two modes are asserted in the
  hand-run suite, and no single run drives a person from the provider
  through the lock to the rows. Three lines: TESTED only where a run's
  result was read, named with its date; CARRIED, the store's record of
  2026-10-13 from the chapters before this one; ASSERTED, the leveled-access
  suite, read from its scripts' text, no recorded run. Placed at the end of
  *What is verified here, and what the nightly does not run*, after its
  signpost.
- **rests on:** The nightly - tested, `nightly/results.yaml` and the logs of
  runs `20261204-080407` (`topology-3`, `hier`) and `20261204-050027`
  (`topology-1`, `deps`), as the status table; the per-script counts from
  those logs (`ex/p3/01-admission/`, `ex/p3/01-doors/`,
  `ex/p3/11-the-session-lock/`, `ex/p3/13-the-audit-and-the-approval/`,
  `ex/p3/17-the-sink-in-the-nightly/`, `ex/p3/02-linked-clusters/`). The
  release-note figures - shipped, `signon/release-notes/1.1.0.md`,
  `ytproxy/release-notes/0.2.0.md`, `schema_guard/release-notes/2.5.0.md`.
  The store's record - derived, carried from `15_status.md`. The
  leveled-access suite - asserted, its scripts; its absence from the
  nightly - derived, as the status table
  (`ex/p3/19-the-hand-run-environment/`). Two halves - derived, chapter 11.

### Figure 3.19.2 - `img/p3-19-six-containers.svg`

- **alt:** six containers along one path - a person signs in at FerrisKey,
  the host program turns the id_token into signon's token, and a session
  through ytproxy in the rewrite mode or in the row-level security mode
  reads PostgreSQL's two test databases, with etcd holding the schema map
  both proxies read - and no ytserv in it
- **caption:** Six containers and one path. The provider says the groups,
  the host program makes the subject and its token, and either proxy
  returns the rows that subject may reach. No cluster runs here.
- **shows:** SIX CONTAINERS AND ONE PATH - FROM A SIGN-IN TO THE ROWS A
  PERSON MAY REACH. Left to right: a person, a name and a password; 1
  FERRISKEY, highlighted: the OIDC provider, a tree of groups, six people,
  an `id_token` names a person's groups by path, TESTED WITH 0.10.0; 2 THE
  HOST PROGRAM: `signon` mounted in a site; verifies the `id_token`, finds
  or makes the account, runs `signon`'s rules over the groups - the
  subject, answers `signon`'s token; 3 YTPROXY - REWRITE, `security=lsr`,
  rewrites the statement over the first test database; 4 YTPROXY - ROW
  SECURITY, `security=rls`, enters the person for the policies, second
  database; 5 POSTGRESQL, four databases as four cells: the provider's,
  `signon`'s, test schema for lsr, test schema for rls. Below the proxies,
  6 ETCD, the schema map - covered tables and their join keys - with an
  arrow up to the proxies; beside it, each proxy enforcing and re-reading
  `signon` every two seconds. Left below, THE PATH, LEFT TO RIGHT, in five
  lines of the chapter's own sentence. Warm: no cluster in it - no `ytserv`
  runs, the schema map is put by a script, one PostgreSQL server holds
  every database; the keys are made for one run and go with it. Two lines:
  ASSERTED, the suite is complete, public and run by hand, no run of it
  committed; SHIPPED, the six containers, the host's four steps and the
  proxies' settings, from its files. Placed at the end of *Six containers
  and one path*, after its signpost.
- **rests on:** The containers - shipped, the suite's environment settings
  header and README table; FerrisKey 0.10.0 - asserted, the suite's README
  §Notes; the host's steps - shipped, the host program's module comment;
  each proxy enforcing, re-reading every two seconds - shipped, the setup
  script's generated configuration; keys per run - shipped, the setup
  script and README §Notes; no `ytserv`, the map put by a script - shipped,
  README §Notes (`ex/p3/19-the-hand-run-environment/`).

### Figure 3.19.3 - `img/p3-19-before-the-publish.svg`

- **alt:** a release left to right - every suite passes, the release build
  makes an SBOM per binary and stops at a crate with no license, a gate of
  three checks each run whatever the others found, and only then the
  publish - and below it the public workflows that watch YT Cluster lite,
  sge and the published image after a release, listed with no run of them
  read
- **caption:** Before the publish, and after it. The suites, the build and
  the gate must all pass; what watches a release afterwards is public
  workflows, listed here and not read as runs.
- **shows:** WHAT A RELEASE MUST PASS BEFORE IT IS PUBLISHED, AND WHAT IS
  WATCHED AFTER. Four boxes joined by arrows. 1 EVERY SUITE: the nightly's
  suites pass; one failed suite and nothing is published. 2 THE RELEASE
  BUILD, highlighted: an SBOM per binary, CycloneDX 1.5, made at the build,
  shipped in the package; each crate it links, version, package URL,
  license; warm, no license: the build stops. 3 THE GATE - THREE CHECKS,
  EACH RUN WHATEVER THE OTHERS FOUND: the crates of the tested source -
  Trivy over the lock file, red on a HIGH or CRITICAL finding that has a
  fix; `ytserv`'s own tree - `cargo audit`, each advisory graded by CVSS,
  `cargo check` with unsafe code forbidden; the image - built from this
  run's package, started, checked and scanned by the same rule; warm, a
  check that cannot run fails the gate. 4 PUBLISH: only after 1, 2 and 3
  pass. Below, dashed, AFTER A RELEASE - PUBLIC WORKFLOWS, LISTED, NO RUN
  OF THEM READ: YT Cluster lite and `sge`, `cargo audit` and `cargo geiger`
  on every push and pull request and weekly, Trivy on the same schedule by
  the same rule, the SBOM workflow on a dependency change; the published
  image, a daily Trivy workflow in the test repository keeping a CycloneDX
  SBOM of the image. Warm: YT Cluster's own source is private, its crates
  scanned in its own repository and by the gate. Three lines: TESTED, the
  gate passed before the publishes of 1.21.7, 1.21.8 and 1.21.9
  (2026-11-27, 11-29, 11-30); TESTED, the 1.21.11 package carries eight
  SBOMs, every component with a license, not published; the rule and the
  step results only, no result of a scan printed. Placed at the end of
  *What a release must pass before it is published, and what is watched
  after*, after its signpost.
- **rests on:** The order and the gate - shipped, `nightly/nightly.sh`
  header item 5, `nightly/security.sh` and `nightly/safety_badge.py`'s
  module comment; the SBOM rule - shipped, `nightly.sh` build step; the
  gate before three publishes - tested, `results.yaml` runs
  `20261127-180920`, `20261129-124450`, `20261130-040041`; the 1.21.11
  package's SBOMs - tested, run `20261204-080407`. The after-release
  workflows - shipped, listed with no run read, the `audit.yml`,
  `trivy.yml` and `sbom.yml` of `yt-cluster-lite` and `sge` and
  `yt-cluster-lite/tests/.github/workflows/trivy.yml`. No scan result - R4. The
  rules as a model: `ex/p3/19-a-gate-that-fails-closed/`.
