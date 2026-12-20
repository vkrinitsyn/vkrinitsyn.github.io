---
published: false
---

# Part 3 - what it comes to

*Not book content.* What the part comes to, measured against the section 3
floor of 500 K characters of prose, with each chapter outlined independently
from its own sources before the totals were added up. The per-chapter
reasoning is in `CC_outline.md` beside each chapter.

The chapters project **508 K characters across 19 chapters**, averaging 27 K.
Against the 500 K floor the audit's verdict is **short**, and the arithmetic
is below: a projection is not a realisation, and Part 1 realised about 0.71 of
what it planned.

The 19 projections sum to 508,000 characters (mean 26,737), which clears the
500 K floor by 8,000 characters - a 1.6% margin, i.e. one chapter landing 8 K
short of its own estimate wipes it out. Two corrections push it under. First,
de-duplication: I count roughly twenty section pairs that are the same
material under near-identical titles (two of them word-for-word across
chapters), and assigning each to one owner removes ~1.8 K per losing section,
about 36 K, leaving ~472 K. Second, calibration: Part 1 realised 693,663
characters over 30 chapters, a 22,376-character average against a 30-35 K
plan, and at that realised rate 19 chapters give 425 K, not 508 K - and Part
3's chapters are structurally thinner than Part 1's, because ten of the
nineteen audits report "no measurement of any kind" where every Part 1 chapter
carried a priced section. The arithmetic that matters is not 508 against 500,
it is 19 against the 23 chapters the floor needs at this book's demonstrated
per-chapter length.

## Chapters their sources cannot fill

- 3.18 Audit, and being audit-ready - lowest projection in the part (20 K) and
  the weakest base. Both named sources fail it: labac/README.md never mentions
  yt_audit, and pillar 24 is contradicted by the project's own
  an internal note. There is no audit of a row-access decision anywhere, no
  public check asserting a yt_audit row was written, no retention or purge
  story, no tamper evidence, no read-back example, no access model for the
  table, signon's label-and-grant audit is not shipped, and approvals delete
  their state. The chapter is a catalogue of four artefacts with no unified
  record and a list of absences. Merge with 3.16.
- 3.16 Approvals as a flow - 22 K projected against twelve etcd unit tests.
  BPMN exists in no repository in any form; the feature is not built into
  ytserv so a reader can do nothing with it; the state is deleted so there is
  no record; there is no inbox, no sign-off screen, no notification template
  and no end-to-end suite; and the chapter's own skeleton has two sections
  ("What has to land before the cluster can use any of it", "A gate is not a
  process: the five things it lacks") that are absence rather than mechanism.
  Merge into 3.18.
- 3.07 Authentication for machines - 21 K, and one of its three ways is not in
  the path it is credited with: signon's by_pg_password is a built facility
  that ytproxy does not call. One grant, no scopes, no audience, no
  introspection, no revocation endpoint, no discovery, no refresh; no operator
  command creates a service account; the labac README states plainly that no
  service account is exercised; no audit row; no measurement. Merge into 3.06.
- 3.01 A threat model for a multi-writer cluster - 23 K projected, but its own
  audit disowns the thesis: the sources model key material, not writes, and no
  document models an adversary on the multi-writer path. No penetration test,
  no DoS analysis, no blast radius, no severity scale it may print, no insider
  model (dual control was refused), and no method - no STRIDE, no attack tree,
  no trust-boundary diagram. This is not a thin chapter to merge away but a
  chapter with no sources at all: it has to be authored, or the part opens on
  reasoning with nothing underneath it.
- 3.06 Identity: signon - 24 K on a crate the audit describes as
  cluster-agnostic by design. No measurement of any kind (the first Part 3
  chapter with no price list where every Part 1 chapter had one), no public
  test artifact (the 41-check script is not in the repository, flow_tests.rs
  skips without a scratch Postgres, nothing in yt-cluster-lite/tests touches an
  account), argon2 parameters unrecorded, session lifetimes unjustified
  constants, and no statement of how its tables behave inside a YT cluster.
  Absorb 3.07 into it so one chapter carries people and machines.
- 3.02 The chain of protection - 26 K whose central fact is contradicted
  between its own two sources: whether a cluster runs one app key or one per
  node (an internal note H7 against its own "Today in the tree", with the
  fixtures matching neither). Its payoff section, "what a compromise of each
  costs", cannot be delivered as a cost by any source, and its "one chain"
  framing contradicts an internal note, which lists roots reaching no master key at
  all. Overlaps 3.03 on four sections. Merge the two.
- 3.17 Notifications - 26 K carrying three statuses, no pillar to hang on, and
  a plan row that pairs two things no source connects: nothing in the tree
  depends on signon, and ytserv has no reqwest. No measurement, no test of
  delivery (85_alert.sh tests filing; the stub receivers are future work), no
  settings reference (alert.* is absent from an internal note and the names
  are decided at build time), yt_alert's DDL reconstructed from an INSERT, one
  of the five channels with unchecked limits, no threat model for the outbound
  path, no level on the table, and no account of anyone operating it. It can
  stand alone only if it absorbs the account-mail material 3.06 cannot fit.

## Sections two chapters both claim

- "Why a master key at all, when every node already holds the app key" is a
  section in BOTH 3.02 and 3.03, word for word. Owner: 3.03.
- The app key's non-revocability runs three times: 3.02 "Module K is a second
  store, and the app key cannot be taken back", 3.03 "What retirement cannot
  take back: the app key and module K", 3.15 "The app key is the link that
  does not rotate". Owner: 3.15 (it is a rotation fact); 3.02 and 3.03 cite it
  in one sentence.
- A retired node keeps what it already read: 3.01 "A retired node keeps what
  it has already read", 3.03 "Paused keeps its key; retired loses the next
  one, not the last one", 3.15 "The honest converse: a retired node keeps what
  it already opened" plus 3.15's "Pause is not retirement". Owner: 3.15.
- The key hierarchy itself: 3.02 is the hierarchy chapter and 3.03 opens with
  "Three keys, and the question each one answers" and "The master key exists
  in two places only". 3.02 and 3.03 are not two chapters' worth of distinct
  material - they are one chapter told twice from different ends.
- Admission and the one-comparison approval: 3.01 "Admission is the boundary,
  and an approval is one comparison", 3.03 "Two doors, one approval: join and
  enroll" + "Wrap for the key we approved, not the key we found", 3.04 "The
  approval is a signed row" + "Two more doors, and the record that arms them".
  Owner: 3.04.
- Possession is not identity / a proof proves a key not a channel: 3.01
  "Possession is not identity: what mutual TLS closed, and what it left" and
  3.04 "A proof proves a key, not a channel". Owner: 3.04.
- Certificates and what revocation actually reaches: 3.04 "The CA is a cluster
  secret, one per master key version" + "the expiry nobody samples", and 3.15
  "Certificates are where revocation actually bites". Owner: 3.15 for
  revocation, 3.04 for issuance - currently both tell both halves.
- "Off unless configured, mandatory for a hierarchy" is a section in BOTH 3.02
  and 3.05, near word for word, and 3.04 opens with the same fact ("The gate
  is a configuration row, and it ships off"). One owner - 3.05 - and a
  cross-reference elsewhere.
- The boot canary: 3.02 "Fail at boot, not at first read: the canary" and 3.15
  "What each failure costs, and why it fails at boot". Owner: 3.02.
- Envelope construction and what its AAD refuses appears four times: 3.02 "A
  wrap is not an envelope, and the AAD says where each one belongs", 3.05 "The
  envelope, and the four substitutions its AAD refuses", 3.13 "The envelope
  binds a value to its column, its key and its row", 3.14 "The envelope's AAD,
  and what the CHECK cannot prove". Two owners at most: 3.05 for the store
  envelope, 3.13 for the column envelope. 3.02 and 3.14 should cite, not
  construct.
- Rotating a value rather than the key that seals it: 3.05 "Rotating a value
  while both of them are accepted" and 3.15 "Rotating a value, not the key
  that seals it". Owner: 3.15.
- "A hidden parent denies" is a section title in 3.11, 3.12 AND 3.19 - three
  chapters, one sentence of mechanism. Owner: 3.12 (it is a declaration
  consequence); 3.19 keeps it only as an asserted test case.
- Both enforcement modes return the same rows: 3.11 "A hidden parent denies in
  both modes, and both return the same rows" and 3.19 "Both modes give the
  same rows, and the one place they answer differently". Owner: 3.19, which
  has the fixture; 3.11 states the design intent in a line.
- The mode is a deploy-time choice: 3.11 "Enforcement is a deploy-time choice,
  not a property of LABAC" and 3.12 "The mode belongs to the deploy, not to
  the table". Owner: 3.11.
- The level/ceiling semantics are taught three times: 3.09 "The action scale
  is cumulative; the ceiling caps it" + "A level asked for is never above your
  own", 3.10 "A ceiling caps actions, not levels" + "A level asked lives in
  the session", 3.19 "The level a session works at, and the ceiling it cannot
  raise" + "Department, action and level decide". Owner: 3.09 for the rule,
  3.10 for where the asked level is carried, 3.19 for the assertion only.
- Groups change at the provider and the old token dies: 3.10 "Groups change at
  the provider: five people, two modes, the old token refused" and 3.19
  "Groups change at the provider, and the token from before dies" - the same
  fixture run, described twice. Owner: 3.19; 3.10 keeps "Three consumers,
  three staleness windows", which is its own.
- The one labac fixture is narrated by four chapters: 3.09 "Six people, four
  tables: the model as a fixture", 3.10 (the fixture's README path diagram),
  3.11 (the lsr/rls end-to-end), 3.19 "Six containers and one path" + "The
  fixture is the specification". 3.19 owns the fixture; the others cite its
  ids.
- `enc` as a second level beside `sal`: 3.12 "Levels are named paths beside
  dml" + "Declared encryption and label columns: built, not released" and 3.13
  "`enc` is a second level, beside `sal`". Owner: 3.12 declares it, 3.13 uses
  it.
- 3.13 and 3.14 overlap more than any other pair: "What the database and the
  cluster give up on an encrypted column" (3.13) against "What the column can
  no longer do - in the database, and in the cluster" (3.14); "Refusal is the
  default answer" (3.13) against "Failing closed is a list of refusals, and
  the list is the design" (3.14). The refusal list is the single largest block
  in each. One owner.
- "Place three: ytproxy rewrites the parse tree, never the text" (3.11) and
  "The rewrite happens on the parse tree, never on the text" (3.14) are the
  same sentence. Owner: 3.14.
- Where a plaintext value can appear in PostgreSQL: 3.11 "Seven places a value
  shows in PostgreSQL" and 3.14 "Why the plain value may exist only in the
  proxy". Owner: 3.14.
- Column-key lifecycle as a cluster job: 3.13 "Apply, revert and rotate are
  cluster jobs, not a migration script" and 3.15 "A key whose rotation
  rewrites the data". Owner: 3.13 for apply/revert, 3.15 for rotate -
  currently both carry all three.
- The audit row as a third text of a refusal: 3.13 and 3.14 "A refusal is
  three texts: the client's, the log's and the audit's", against 3.18
  "yt_audit: one table, eight columns" + "Who writes a row: ytproxy on the
  path". Owner: 3.18.
- The yt_alert contract: 3.17 (the whole chapter) and 3.18 "Three tables,
  three contracts: audit, job, alert". Owner: 3.17; 3.18 names it in the
  contrast table only.
- An approval leaves no durable record: 3.16 "The state is deleted, so there
  is nothing left to audit" and 3.18's same finding. Owner: 3.18 if the two
  chapters merge, otherwise 3.16.
- MFA/TOTP is deliberately not built: 3.06 "What this design deliberately
  avoids", 3.08 (its audit says the chapter must state it), 3.17
  (channel-delivered second-factor codes not built). Owner: 3.06, cited once
  each elsewhere.
- DESIGN.md §4's security invariants (uniform 401, cookie attributes,
  CF-Connecting-IP, the signon_browser cookie, the origin guard) are claimed
  by 3.06 "The origin guard, and a browser mark that is not a boundary" and by
  3.08's thesis. 3.08's own audit concedes §4 belongs to 3.06. Owner: 3.06.
- argon2 verification: 3.06 "argon2id at the crate's defaults" and 3.07 "The
  PostgreSQL password is argon2, and a wrong name costs a wrong password's
  time". The constant-work-on-a-wrong-name trick is one mechanism. Owner:
  3.06.
- The subject and its version: 3.07 "A machine's subject: its groups, one
  role, version 1 forever" and 3.10 "The subject is the result; the version is
  its identity" + "The token carries an account, a version and the levels
  asked". Owner: 3.10.
- Source-available-under-either-license and the dependency licence gate: 3.18
  "Audit-ready in the other sense: the code, under either license" and 3.19 "a
  crate without a license stops the run". Owner: 3.19.
- "Built and tested but not in the nightly" is a named section in 3.03, 3.04,
  3.05, 3.13, 3.14, 3.16 and 3.19 - seven chapters restating the same coverage
  fact. 3.19 owns the nightly's contents; the others tag their own claims and
  move on.

## In the author's outline, carried by nobody

- The author's bullet "SSO integration for AA" is not covered as integration.
  3.08 documents signon's flows, and its own audit states that nothing in the
  sources configures OAuth2 or SAML against ytserv or ytproxy, that the broker
  is another product's and undeployed, and that no source connects OAUTH_*
  credentials to SecretKV. No chapter tells a cluster operator how to wire an
  identity provider in - which is what the bullet asks for.
- The author's bullet "mapping roles to ABAC" has no chapter that performs the
  mapping. 3.10's audit is explicit: no source maps a signon role onto an ABAC
  group, label or level; the two vocabularies touch in exactly two places. The
  bullet's literal subject is unwritten, and the plan row's title promises it.
- "redact on the way out" in the plan's thesis for 3.14, and "filtering input
  and output" in the author's bullet, have no output-side mechanism. 3.14's
  audit: there is no masking, no partial value, no per-level projection - only
  opening an envelope or leaving it closed. Half the bullet is uncovered.
- The part annotation advertises "three places enforcement can live: in Rust,
  in SQL beside row-level security, or as a rewrite in the proxy." 3.11's
  audit finds no shipped path that enforces row access in Rust, and no
  application outside ytproxy filtering its own rows. The first of the three
  advertised places is not covered by any source, in any chapter.
- The annotation's "an audit record meant to be read" - the reading half. 3.18
  has no sample query, no report shape, no statement of what a reviewer under
  PCI DSS 10 or GDPR art. 30 selects, and no access model (yt_audit is not a
  labac resource). Nothing covers reading it.
- The annotation's "what the loss of each costs" is never delivered as a cost.
  3.02, 3.03 and 3.15 each report that no source quantifies anything in time,
  operator hours or blast radius. No chapter prices a loss, and no chapter
  admits the word is being used loosely.
- Availability has no security treatment anywhere in the part. 3.01 found
  denial of service in a single clause with no analysis. In a book whose frame
  is C, A and P, the A side of the part's own threat model is uncovered by all
  19 chapters.
- A compromised approved node has no consequence set in any chapter. 3.01
  found it named and dropped; no chapter says what such a node can do to rows,
  the roster, a cluster transaction or a term.
- Part 1's data-integrity surfaces - the recon majority vote, infinite DML,
  the arbiter - are examined for failure in Part 1 and for adversaries
  nowhere. No Part 3 chapter claims them.
- ytproxy is never introduced. It appears zero times in cap/p1/ and cap/p4/,
  yt/pillars.md names it nowhere, and it is the enforcement point for 3.11,
  3.13 and 3.14 and the identity path for 3.10 and 3.19. No chapter owns
  introducing the component; three chapters assume it exists.
- Standards background has no owner. 3.07, 3.08, 3.09, 3.10, 3.12, 3.13, 3.14,
  3.16 and 3.18 each report that the needed standard (RFC 6749/7636/9207, OIDC
  Core and Discovery, SAML 2.0 Core, XML-DSig, DPoP, NIST SP
  800-38D/57/88/162, SP 800-53 AC-5/AC-6, Bell-LaPadula, OWASP ASVS V4) must
  be imported from outside the repositories, and no plan row names a standard
  as a source. Nine chapters are each expected to import it separately.
- Appendix B, which R7 makes the single source of truth for configuration, has
  nothing for this part. skv, skv_secrets, peer_tls, skv_ca_root,
  skv_rotate_overlap_sec, skv_reseal_batch, skv_approve_ttl_sec and every
  alert.* row are absent from an internal note (3.01, 3.02, 3.04, 3.17 all
  report it). The defaults the chapters turn on cannot be cited.
- Appendix A has no Russian terminology for this part's coined vocabulary -
  envelope, pack, fail closed, label, decrypt, refuse, apply, revert, rotate,
  compact (3.14 and 3.18 both flag it). app/ does not exist in the tree.
- Certificate lifetime, renewal cadence and notAfter policy: no source, no
  chapter. 3.04 cannot say what happens to a cluster whose certificates expire
  while peer_tls is required.
- Clock skew has no owner. Challenge expiry and certificate validity both
  depend on node clocks and no chapter states a tolerance or what a partition
  does to either.
- Bring-up at scale: D3's batch bootstrap is not built, nodes are approved one
  at a time, and no chapter gives the operator cost for a ten-node cluster.
- Operator procedure is uncovered across the whole key story: custody of the
  seven roots, generating and storing the recovery key, rotation cadence, what
  to do when a member stays down mid-rotation, and migration between lsr and
  rls on a live deployment. 3.02, 3.04, 3.11 and 3.15 each report the gap; no
  chapter is assigned the runbook.
- An external review of any kind - security audit, penetration test,
  certification, SAML interoperability run, cryptographic review of the
  nonce/AAD/HKDF construction - exists nowhere (3.01, 3.03, 3.08, 3.19).
  Pillar 24's "open to audit at any time" has no completed review behind it in
  any chapter.
- No vulnerability-disclosure policy for YT Cluster, yt-cluster-lite or
  signon; sge/SECURITY.md is sge's only (3.19). Nothing covers how a reporter
  reaches the project.
- No artifact provenance: no signing of the deb or the image, no SLSA
  attestation, no reproducible-build claim, no rotation story for the apt
  signing key, and no SBOM for ytserv, ytctl, ytproxy, signon or rppd - the
  three Part 3 components a reader most wants a bill of materials for (3.19).
- Multi-tenancy is assumed and never stated. Putting root and the postgres
  superuser out of scope only holds on a single-tenant node, and no source or
  chapter says so (3.01).
- signon's account-mail surface - the updates list, double opt-in, mail_log,
  welcome and follow-up mail, two providers, the six-language error-code table
  - is claimed by no chapter. 3.06 flags it and 3.17 covers an internal note and
  signon::notify, not account mail.
- SCIM provisioning and deprovisioning has no owner: 3.08's audit recommends
  it stay out, 3.10 has no worked SCIM example, and no row names it.
- Revocation of a single token, and sender-constrained tokens (DPoP, token
  binding) for a bearer that doubles as a database password: 3.10 reports no
  source and the plan lists DPoP as Part 3 background. No chapter covers
  either.
- The author's bullet "BPM: flow with approval steps" is only half in this
  part - the plan sends BPMN modelling to Part 5 ch. 11, whose source row
  points back at 3.16, and 3.16 has no BPMN artefact of any kind. Neither part
  currently holds the bullet.
- The author wrote "defining security levels - sg extension". 3.12's audit
  finds the declaration lives in schema_guard, that sge contributes only the
  mode flag, that security= is PostgreSQL-only with no cross-vendor statement,
  and that no source says what a mixed schema means mid-roll for a table
  gaining or losing a policy. The extension framing and the rolling case are
  both uncovered.

## What to do about it

Part 3 is short, and the fix is structural rather than verbal - do not let
nineteen chapters each carry 2 K of restatement to close an 8 K gap. Step one,
merge the four pairs whose sources are one subject told twice: 3.02 into 3.03
as one chapter on the chain, the master key and the node key (~38 K, and it
resolves four duplicated sections); 3.07 into 3.06 as "Identity: people and
machines" (~38 K); 3.16 into 3.18 as "Approvals, and the record that is not
kept" (~35 K, honest because both chapters' finding is the same deleted
state); and hold 3.13/3.14 as two chapters but recut them on the seam the
sources actually make - 3.13 owns declaration, key handling, the envelope and
the cluster jobs, 3.14 owns the wire protocol (Parse, Bind, RowDescription,
the YTP1 pack) and the refusal list, with the refusal list appearing once.
That is 16 chapters and roughly 450 K after de-duplication. Step two, split
the three chapters whose audits say "abundant" and whose sources are two
subjects each: 3.04 into the admission gate and then the CA and the transport
(its own audit shows separate source sets and ten distinct gaps); 3.11 into
the decision function and then the two deploy modes compared; 3.15 into
master-key rotation and then revocation, retirement and recovery. Back to 19,
each on sources that can carry it. Step three, add the three chapters the part
owes a reader and no row currently holds, all of them content rather than
filler: one introducing ytproxy and the enforcement edge, since ytproxy
appears zero times in p1/ and p4/ and five chapters assume it; one on the
access-control literature that 3.09 and 3.12 cannot source (Bell-LaPadula
no-write-down, NIST SP 800-162, RBAC, OWASP ASVS V4, SP 800-53 AC-5/AC-6) and
which lets those chapters argue the level model instead of only describing it;
one on the identity standards that 3.07, 3.08 and 3.10 cannot source (RFC 6749
§4.4, 7636, 9207, OIDC Core and Discovery, SAML 2.0 Core, XML-DSig, DPoP, and
the attacks the code's one-line comments name - nOAuth, signature wrapping,
HMAC confusion, login CSRF). Twenty-two chapters at Part 1's realised 22.4 K
average is 493 K; at these chapters' own projections it is comfortably past
the floor. Step four, three things to settle before writing rather than hedge
around in prose: commission the measurement runs that would give eight
currently number-free chapters a figure (peer_tls on against off; the lsr
rewrite against rls over the existing labac fixture; a sealed read and write
plus a re-seal pass), resolve the three source contradictions (app key
cluster-wide or per-node, node.key's path, signon-in-YT's status), and get the
author's ruling on R4's line for this part, since 3.02, 3.05 and 3.13 are each
blocked on it. If the standards chapters and the measurement runs are both
refused, then accept a shorter part - 430 to 460 K - and amend PLAN.md §3 to
say Part 3 runs short because its subsystems are unmeasured, which is a
truthful reason and better than nineteen chapters of padding.

## Chapter by chapter

| ch | chapter | K | sections | sources |
|---|---|---:|---:|---|
| 01 | A threat model for a multi-writer cluster | 23 | 15 | sufficient |
| 02 | The chain of protection | 26 | 14 | sufficient |
| 03 | Master key against node key | 29 | 14 | abundant |
| 04 | Admission, mutual TLS and the cluster's own CA | 30 | 15 | abundant |
| 05 | SecretKV on the etcd KV | 31 | 15 | abundant |
| 06 | Identity: `signon` | 24 | 15 | sufficient |
| 07 | Authentication for machines | 21 | 15 | sufficient |
| 08 | SSO: OAuth2, SAML and the broker | 31 | 15 | abundant |
| 09 | LABAC defined | 28 | 15 | sufficient |
| 10 | Mapping roles to attributes | 27 | 15 | sufficient |
| 11 | RLS against LABAC | 30 | 15 | abundant |
| 12 | Declaring levels in the schema | 27 | 15 | abundant |
| 13 | Column encryption | 28 | 14 | abundant |
| 14 | Filtering input and output | 28 | 15 | abundant |
| 15 | Key rotation, revocation, recovery | 31 | 15 | abundant |
| 16 | Approvals as a flow | 22 | 15 | sufficient |
| 17 | Notifications | 26 | 15 | sufficient |
| 18 | Audit, and being audit-ready | 20 | 14 | sufficient |
| 19 | Verified | 26 | 15 | sufficient |
