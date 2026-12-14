---
published: false
---

# 3.01 A threat model for a multi-writer cluster - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 23 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Every node writes, so every node holds the key material**
   The structural premise of the part: a single-primary deployment
   concentrates write authority and key material on one box, while here module
   X rows (sealed secrets) replicate to every node, the master key MK_n lives
   in the memory of every approved node, and each node keeps a P-256 private
   key on its own disk - so the blast radius of one host is the cluster's, by
   design rather than by accident. Backed by yt-cluster/ytserv/skv-secrets.md
   §§Threat model/Assets and Key hierarchy, and yt-cluster/secrets.md §YT
   Cluster (the 'kept in' and 'in a database' columns).

2. **Two threat models in one part: the box and the person**
   Settles that Part 3 carries two distinct adversaries with two different
   enforcement points, and says which chapters serve which: key material
   against boxes and the network, enforced by the ytserv leader and the join
   gate (ch. 02-05, 15); row and column access against an authenticated
   person, enforced in ytproxy by design (ch. 06-14). Backed by
   yt-cluster/ytserv/skv-secrets.md §Threat model/Adversaries (box-shaped rows
   only) and yt-cluster/arch1_22.md §6 'Security modes, persons and the schema
   map' plus yt-cluster/secrets.md §Review against security best practice
   ('ytproxy is the enforcement point by design').

3. **The one rule the rest of the part is checked against**
   The reader's decision procedure, three branches: a value needed back is
   encrypted with its key held outside the database; a value only checked is
   hashed - argon2id for anything a person chose or one of few values, plain
   sha256 only for 32 random bytes; the name of a secret is not a secret. And
   the definition that gives it teeth - 'a database' means every PostgreSQL
   and SQLite table, the cluster WAL and etcd's KV. Verbatim the owner's rule
   in yt-cluster/secrets.md §The rule.

4. **The assets, and what losing each one costs**
   Four assets with where each lives and what its loss opens: secret values
   (sealed X rows on every node, the cluster WAL, the etcd mirror) cost the
   downstream systems they open; MK versions (memory of approved nodes, wraps
   in X rows) cost every value of that version; the node private key costs
   that node's identity and every MK version wrapped for it; the app key costs
   module K material and the power to arm approvals. Directly from the Assets
   table of yt-cluster/ytserv/skv-secrets.md §Threat model.

5. **Seven roots, and every one of them is in an operator's hands**
   Settles that no chain in this system terminates in a service - every one
   terminates out of band in something a human holds - and that there are
   seven such roots, not one: the YT app key, the yui key file, the optional
   YT recovery key, signon's environment, etcds' startup unit, the lite node's
   ca.key, ytproxy's files. Each is named with what it opens, which is the
   inventory chapters 02 and 03 then walk link by link. From the Roots table
   of yt-cluster/secrets.md.

6. **The adversaries, and what each one cannot do**
   The chapter's centre: nine adversary classes, each with can / cannot, in
   the project's own words - passive network observer, active MITM, unapproved
   box with the package, retired node, non-superuser database role, writer of
   rppd function code, PostgreSQL superuser, root, thief of a database backup.
   The 'cannot' column is the actual claim of the design and it is stated as
   reasoning read from the code, not as a tested result. From the Adversaries
   table of yt-cluster/ytserv/skv-secrets.md §Threat model, with the
   app-key-in-a-child-process case (Y5) cited as fixed in P0 per its §Built.

7. **Out of scope, said plainly: root and the postgres user**
   The concession the chapter leads with rather than buries: ytserv runs as
   the postgres OS user (the unit's User=postgres), so nothing in this design
   keeps a node's secrets from its own PostgreSQL superuser or from root. What
   it does keep them from is enumerated in the same breath - other OS users,
   ordinary database roles, the network, unapproved nodes, retired nodes and
   stolen backups. Quoted from the 'Out of scope, stated' paragraph of
   yt-cluster/ytserv/skv-secrets.md §Threat model.

8. **A stolen backup is ciphertext, and grep is how that is checked**
   Settles why the backup thief is the one adversary with a cheap, mechanical
   test: fs_dir and the app key are not in a database backup, so a dump holds
   envelopes and names only - and the check is a raw-byte search of the config
   table, the cluster WAL files and an etcd snapshot for the plaintext, with
   yt_info('X') asserted to list a secret's name and version and never its
   value. Backed by yt-cluster-lite/tests/topology/34_skv_store.sh (assertions K6,
   K7) and the same assertion in the test plan of
   yt-cluster/ytserv/skv-secrets.md §Tests.

9. **A retired node keeps what it has already read**
   The asymmetry of revocation, stated as the design states it rather than as
   pillar 23 summarises it: --skv-retire deletes the node's wraps, K row and
   certificates, lists its key in @crl/ and rotates the master key in one
   transaction, so nothing sealed afterwards opens there - and the honest
   converse is that every value the node held is still readable on it. Plus
   the reason a master key exists at all beside the app key: the app key
   cannot be taken back, so module K material (LLM key and certificates, the
   ClickHouse password) is changed rather than revoked. From
   yt-cluster/ytserv/skv-secrets.md §§Why an MK when every node already has
   the app key, Built (P5), and yt-cluster/secrets.md finding A3's mechanism.

10. **Admission is the boundary, and an approval is one comparison**
    Settles what the operator's approval actually buys - it binds a
    fingerprint the leader can check to a comparison only a human can make -
    and lists the four things it defeats: key substitution in flight, a forged
    approval (the MAC is over challenge, uuid and fingerprint under the app
    key, so the arming is the decision), a stale approval (single-use,
    expiring challenge), and a wrap for a key no K row names. Then the three
    it does not: an operator who approves without comparing, which is trust on
    first use and is to be called that in the prompt; the holder of the app
    key who can also reach the leader's unix socket; and a plaintext data
    plane. From yt-cluster/ytserv/skv-secrets.md §What an approval protects
    against; exercised by yt-cluster-lite/tests/topology/98_skv_join.sh and
    34_skv_store.sh.

11. **Possession is not identity: what mutual TLS closed, and what it left**
    The one piece of real cryptographic reasoning in the chapter, stated as a
    property and not as a recipe: a proof over a challenge shows that someone
    holds a key, not that the someone is at the other end of this connection,
    and only channel binding closes the gap. peer_tls is built (P7, merged
    2026-10-13): one port sorting a TLS hello from plaintext, a cluster CA per
    master key version, a certificate per approved node pinned to its K row,
    strangers refused at the handshake and etcds' x-peer header made
    meaningful. Carried with its two honest qualifications - the TLS exporter
    in the proof transcript is listed Not built yet, and a closed transport
    still does not close an uncompared approval, a compromised node, or a
    leaked app key used on the leader's box. From
    yt-cluster/ytserv/skv-secrets.md §§The relay, What peer_tls closes, Built
    (P7), Not built yet; tested by yt-cluster-lite/tests/topology/35_skv_mtls.sh
    (M1-M8, including a cold start with TLS required and a rotation under
    load).

12. **Who may change the cluster from inside a node**
    The database-role adversary gets its own section because the answer is a
    privilege and not a password: the yt_info commands that change the cluster
    - signing a join's approval, arming it, moving the leadership, repairing a
    copy - require UPDATE on yt_config, while the read commands stay open; and
    ytserv's unix socket answers its own OS user and root only, by the peer's
    credentials. Backed by yt-cluster-lite/tests/topology/34b_doors.sh (D1-D3) with
    ytserv's usd_proxy_test.rs named for the socket check, and the privilege
    rule in yt-cluster/secrets.md §Findings as the control it now is.

13. **The default configuration has none of this**
    The status statement the whole part is read against, and the one a reader
    is most likely to get wrong: the chain is built and inert unless
    configured - with skv_secrets off nothing runs, no key is generated and no
    row is written; schema_guard's SecurityMode default is Off; and no
    security means no app key at all, in which case the node key sits plain on
    disk by design. So the threat model has two configurations, and the
    adversary tables describe only one of them. From the 'Off unless
    configured' rule in yt-cluster/ytserv/skv-secrets.md §The rules,
    SecurityMode { Off (the default), .. } in yt-cluster/arch1_22.md §6, and
    yt-cluster/topology.md line 53.

14. **Where the argument fails**
    Real concessions, each traceable: the model is read from the code and the
    design documents and has had no external audit or penetration test; the
    adversary rows are reasoned rather than exercised, and the project says so
    of the A-series in as many words ('read from the code, not tested'); there
    is no cost figure anywhere for running with skv_secrets or peer_tls on, so
    R3 has nothing to print for this part and the rest of the book's habit of
    pricing a setting cannot be kept here; the dedicated store test suite the
    design proposes (fixture B, yxskv) does not exist in yt-cluster-lite/tests, so
    the shipped coverage is what the topology fixture's 34*/35*/36* scripts
    assert; and a compromised approved node is named as not closed and then
    not analysed, which is the largest hole in a chapter about a cluster where
    every node writes.

15. **What follows**
    Hands the reader to the chapters that answer what this one only framed: 02
    walks the chain link by link, 03 says why two keys rather than one, 04 is
    admission and the cluster's own CA, 05 is where a secret actually lives,
    15 is rotation, revocation and recovery. Then the turn to the other
    adversary - 06 through 14 are about a person rather than a box, and 19 is
    the end-to-end check that both halves are wired together. Mapping taken
    from cap/PLAN.md §4 Part 3 and the part annotation in cap/p3/00-part.md.

## What no source provides

- No external security audit and no penetration test exists anywhere in the
  tree. Every 'cannot' in the adversary table is reasoning read from source,
  and the project itself labels its companion finding set 'read from the code,
  not tested'. A threat-model chapter would normally be able to cite one
  adversarial exercise; this one cannot.
- No cost of security is measured. There is no throughput or latency figure
  for skv_secrets = true or peer_tls = true anywhere - the three cluster-test
  runs price replication, not TLS or envelope opening - so the book's own R3
  habit of printing what a setting costs has nothing to print in this part.
- No public security-defect record. Part 1's strength is that it cites its own
  bug list (Jepsen, 51 findings, already public). The equivalent for security
  exists only in internal documents that R4 withholds, so this chapter cannot
  buy credibility the way Part 1's chapters do.
- The person-side threat model is not written as one. arch1_22.md section 6
  gives mechanisms, owner decisions and review outcomes, but no adversary list
  for an authenticated person - so section 2's split and section 15's forward
  promise rest on the plan's chapter mapping rather than on a document that
  models that adversary.
- The dedicated store test suite the design specifies (fixture B 'yxskv',
  scripts 01_genesis through 05_tls, proposed home yt-cluster-lite/tests/skv/) does
  not exist. Coverage lives inside the topology fixture as 34_skv_store.sh,
  34b_doors.sh, 34c_session_lock.sh, 34d_colenc.sh, 35_skv_mtls.sh,
  36_skv_rppd.sh, 36b_skv_bridge.sh and 98_skv_join.sh, so every 'tested' tag
  must cite those and not the design's test plan.
- Single tenancy is assumed and never stated. Putting the PostgreSQL superuser
  and root out of scope only makes sense on a node nobody else administers,
  and no source says that in those words - the reader has to be told the
  assumption the chapter is standing on.
- combined-config.md carries no skv_secrets row (it has skv, module X and
  --skv-approve), so the knob's default - the single most load-bearing status
  fact in the chapter - has no entry in the configuration reference that R7
  makes the one source of truth for configuration.
- Standards framing is absent for this chapter. The named standards in the
  sources (Bell-LaPadula, NIST SP 800-57/800-38D, ASVS, OWASP) attach to the
  column-encryption and LABAC reviews, i.e. chapters 11-14. A threat-model
  chapter would conventionally name its method (STRIDE, an attack tree, a
  trust-boundary diagram); nothing in the sources does, so either the author
  supplies the method or the chapter admits it uses the project's own ad-hoc
  shape.

## In the contract, in no source read

- The thesis says 'who the adversary is when every node accepts writes', but
  the sources' threat model is about key material and secrets, not about
  writes. No document models an adversary who abuses the multi-writer write
  path itself.
- A compromised approved node has no modelled consequence set. skv-secrets.md
  names it as something peer_tls does not close and stops there - nothing says
  what such a node can do to rows, to the roster, to a cluster transaction or
  to a term.
- Nothing treats the data-integrity surfaces Part 1 describes as security
  surfaces: the recon majority vote that repairs a copy, infinite DML writing
  rows a node does not hold, and the arbiter are never examined for an
  adversary, only for failure.
- Availability is not modelled. Denial of service appears in a single clause
  ('injection and replay of non-sealed traffic, and denial of service') with
  no analysis, so the A of the book's own CAP framing has no security
  treatment to report.
- Operator insider risk is declined rather than modelled: dual control for a
  node approval was considered and refused (one operator's approval stays),
  with no analysis of the single-operator case beyond that decision.
- No blast-radius quantification and no severity scale the book may use. The
  internal documents' severe / warning / low labels belong to a finding list
  that R4 withholds, so the chapter cannot rank its adversaries by anything it
  is allowed to print.
- Multi-tenant or hostile-co-tenant deployment is out of scope by implication
  and is nowhere stated or argued.

## On the sources

THE PLAN'S SOURCE ROW IS WRONG AND SHOULD BE CORRECTED. PLAN.md section 4 Part
3 gives chapter 01 the sources "written; secrets.md section The rule". The
actual ground truth is yt-cluster/ytserv/skv-secrets.md, which contains a
written threat model of its own - sections Threat model (Assets; Adversaries;
What an approval protects against; What a plaintext peer transport leaves
open; The relay; What peer_tls closes), The rules, Scope, Key hierarchy,
Built, Not built yet - and it is ~98 K. The chapter is therefore far less
"original writing" than the plan's volume table assumes for Part 3. Recommend
the row be corrected to "yt-cluster/ytserv/skv-secrets.md sections Threat
model, The rules, Scope, Built; secrets.md sections The rule, Roots;
arch1_22.md section 6; topology.md; pillars 23-24;
yt-cluster-lite/tests/topology/34*, 35_skv_mtls.sh, 98_skv_join.sh", in the same
spirit as the plan's own 2026-11-30 correction of the Part 4 chapter 01
contract.  R4 COMPLIANCE, DELIBERATE. Both secrets.md and skv-secrets.md are
internal, and secrets.md section Findings (V1-V6, A1-A8, W1-W8) and section
Review against security best practice (R1-R19) are mechanisms-only material
under R4. This skeleton names no unpatched weakness, no scanner finding and no
attack path: section 11 states the relay as a property (a proof shows
possession of a key, not ownership of the channel) and cites only the gap the
project itself publishes as "Not built yet" (the TLS exporter in the proof
transcript); section 12 states the privilege control as the control it is
rather than the hole it closed; section 9 uses A3's mechanism (module K sits
under a key that cannot be revoked) without the finding's framing. Not read,
deliberately: yt-cluster-lite/tests/security/trivy-yt-cluster.md and the two SBOMs
(the SBOMs belong to chapter 19 anyway), and no key, certificate or credential
file anywhere in the tree. One open question from PLAN.md R4 bears on this
chapter and is still unanswered: whether the security chapters may name
internal module and column identifiers. This skeleton assumes they may name
public and structural ones (module X, module K, yt_config, yt_info, node.key,
peer_tls, skv_secrets, labac) because the public test scripts in
yt-cluster-lite/tests already print them.  STATUS FACTS THE CHAPTER MUST CARRY
(R2). skv phases P0-P7 and link TLS are BUILT, merged into the main trees
2026-10-13; peer_tls is P7, built, with a cluster CA per master key version
and an upper cluster countersigning a lower one. NOT BUILT, per the document's
own list: D3's --batch --bootstrap --skv, D4's linked-cluster STORAGE, the TLS
exporter in the proof transcript, D9's decrypt-on-read view, D10's etcd Auth
API. DESIGN / REQUIREMENT ONLY: the per-user and per-group private secret ("a
requirement to come"), and transparent column encryption (its whole review is
"rules for its design, nothing to work around today"). OFF BY DEFAULT:
skv_secrets off means nothing runs and no key is generated; schema_guard's
SecurityMode default is Off; and topology.md line 53 says no security means no
app key at all, in which case node.key is plain on disk by design (not a
defect).  PUBLIC, QUOTABLE EVIDENCE (yt-cluster-lite/tests is PolyForm
Noncommercial; quote with attribution): topology/34_skv_store.sh (genesis,
put/get/rm, the app-key MAC on every changing call, K6 plaintext in no config
row on any node, K7 yt_info('X') never returns a value,
rotation/retirement/recovery), 34b_doors.sh (D1-D3, UPDATE on yt_config
required for the changing yt_info commands; the socket check is ytserv's
usd_proxy_test.rs because the image has no second OS login),
34c_session_lock.sh (L1-L10, the extension's session lock), 34d_colenc.sh,
35_skv_mtls.sh (M1-M8, mutual TLS, cold start with TLS required, rotation
under load), 36_skv_rppd.sh, 36b_skv_bridge.sh, 98_skv_join.sh. There is no
yt-cluster-lite/tests/skv/ directory.  CONSISTENCY WITH THE PUBLIC CLAIMS. Pillar
23 (vkrinitsyn.github.io/yt/pillars.md) is the sentence this chapter must not
contradict: "A node joins only once an operator approves it, and nodes talk
over mutual TLS with certificates from the cluster's own CA. The master key is
wrapped per approved node, rotated online, revoked with a retired node and
recoverable with a key you keep." Each clause is matched by P4, P5 and P7 as
built; the qualification the chapter has to add is the honest converse of
"revoked" (a retired node still reads what it held) and the fact that all of
it is gated on skv_secrets. Pillar 24 (source open to audit under either
license) is chapter 18's, not this one's.  HOUSE STYLE CHECKED AGAINST
cap/p1/16-consistency-as-configuration.md and
cap/p4/01-the-glue-moved-into-the-database.md. Part 4 chapter 01's device -
name the false sentence, quote the subsystem's own documentation against it,
then publish the real contract - is the right device here too: the sentence to
refuse is "every node is a vault, so a stolen node is a stolen cluster", and
the project's own out-of-scope paragraph is what answers it. Russian section
titles use the Part 1 fixed renderings «Где довод не работает» (19 of 30
chapters) and «Что дальше» (20 of 30), and avoid copular «есть» per R8.  SIZE.
23 K characters projected, below the ~30-35 K nominal and consistent with the
plan's own judgement that Part 3's sources are thin. Three tables (assets,
seven roots, nine adversaries) render to roughly 6 K on their own; the
approval, transport and default-configuration sections carry real prose; the
two closing sections concede things that are genuinely conceded in the
sources. It is not padded to 30 K because the material for this chapter does
not reach it, and the gaps above say what would be needed to.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Пишет каждый узел - значит, ключи лежат на каждом
2. Две модели угроз в одной части: машина и человек
3. Правило, по которому проверяется вся остальная часть
4. Что защищается, и чего стоит потеря каждого
5. Семь корней, и каждый - в руках оператора
6. Противники, и чего каждый из них не может
7. Вне модели, сказано прямо: root и пользователь postgres
8. Украденный бэкап - это шифртекст, и это проверяется grep'ом
9. Выведенный узел сохраняет то, что уже прочитал
10. Граница - это допуск, а одобрение - это одно сравнение
11. Владение ключом - не удостоверение личности: что закрыл mutual TLS, а что
    нет
12. Кто может менять кластер изнутри узла
13. В конфигурации по умолчанию ничего этого нет
14. Где довод не работает
15. Что дальше
