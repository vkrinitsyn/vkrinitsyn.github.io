---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "04"
order: 304
title: "Admission, mutual TLS and the cluster's own CA"
permalink: /cap/3/04-admission-mutual-tls-and-the-clusters-own-ca/
---

# 04. Admission, mutual TLS and the cluster's own CA

> Chapters 01 to 03 used admission as a premise: a node holds the master key
> only once an operator has approved its key. This chapter is the mechanism
> under that premise - the gate that holds a runtime joiner outside the quorum,
> the approval written as SQL on the leader and signed by it, and the doors
> through which an approved key comes back without a person - and the
> transport built on top of it: a certificate authority per master key version,
> certificates for approved keys only, mutual TLS on the one peer port, and the
> countersignature that carries the same trust across a link between clusters.
> All of it is shipped in 1.19.0 and off by default. The gate, the approval and
> the links between clusters have public tests that run in the nightly; the
> transport's own public script ran green once and is not in it. The reader
> should finish able to say which nodes an approval is asked of, what it proves,
> and what mutual TLS adds to it and leaves open.

## The gate is a configuration row, and it ships off

The join gate is one cluster setting, `skv`, and it is `false` by default. With
it off a node joins with no approval. A second setting gives a pending challenge
its lifetime, 600 seconds by default. Both are rows of the replicated
configuration, so whether a cluster gates its joins is a fact of the cluster,
not of whichever node is asked.

Turned on, the gate asks one kind of node only: one that joins at runtime. That
is a member resuming from a pause, or a spare asking the leader to become a
follower. A cluster's own cold start is never gated. It promotes the roster's
nodes in its ping loop and never takes the path the gate sits on, so nothing
has to exempt them; the gate simply never asks. A joiner that describes itself
as part of a cold start gets no exemption for saying so, because the asker sets
that flag itself. A roster node that misses the cold start and climbs back
from spare is challenged like any other runtime joiner.

One order matters when the gate is turned on: one build across the cluster
first. An older build reads the gate's new peer state as healthy and would count
an unconfirmed node in its party. The design states that as the operator's rule
rather than something the cluster checks.

The setting, its default and the challenged paths are **shipped** in 1.19.0.
The public join test opens with both halves of the switch: with the gate off, a
paused node resumes unchallenged and no pending row is written; with it on, a
runtime join is refused and says why. **Tested**, in the nightly.

## Unconfirmed: visible to everyone, counted by no one

Part 1's chapter 13 introduced the Unconfirmed state as the operator's part of
membership. This section is what the state does.

On the joiner's side the state comes before the question. With the gate on, a
member resuming from a pause goes to Unconfirmed rather than to spare before it
asks, because a spare pulls the history, and the history is what the gate
protects. A refusal keeps it there and hands it the challenge; it asks again
every ten seconds. While Unconfirmed it is outside the quorum, pulls no history,
stands in no election, refuses to vote, and is not promoted by learning a leader
from a ping.

On the leader's side the record does not depend on what the node says. A uuid
with a pending entry is recorded Unconfirmed whatever it reports, at every place
the leader records a peer's state: the node's own report, the answer to the
leader's ping, and an explicit change of state. Wherever a paused node is left
out, an unconfirmed one is too - the set a write is applied to, the count a
commit waits for, the deputies, the name service, the server-function roster
and the votes of a copy's repair. And the serving side refuses an unconfirmed
caller the history, the data, the repair, a transfer and a relayed fetch.

So the node is visible - it pings, it appears in `yt_info`, it has a pending
entry an operator can read - and it is in nothing that counts or that carries
rows. The public join test asserts the sharp edge of that: the held node
reaches neither follower nor spare, because a spare still receives the
replication stream, and admitting an unconfirmed node to spare would hand it
the data while looking like success. That assertion is **tested**; the rest of
the exclusion list is **shipped**, read from the design.

<figure>
<img src="/cap/img/p3-04-unconfirmed.svg" alt="who the join gate asks - a runtime joiner only - and a node held Unconfirmed: visible to everyone, counted by no one, sent nothing">
<figcaption><b>Figure 3.04.1.</b>
The gate and the Unconfirmed state: with the gate on, only a runtime joiner is
asked - a member resuming from a pause, a spare asking to follow - and a cold
start and the restart doors are not; a node held Unconfirmed pings and is
listed, and is in nothing that counts or that carries rows.
</figcaption>
</figure>

## The node keypair is the identity, and nothing replaces it quietly

Chapters 02 and 03 have the node key: a P-256 pair made at first start,
`node.key` under `fs_dir` sealed under the app key, a fingerprint an operator
can reproduce with OpenSSL alone, and a key file that does not open reported
and never replaced. What admission takes from it is narrower.

The public half travels in every join request, so the pending entry names a
key, `SHA256:` and the fingerprint, rather than a bare uuid. That is the point
of the entry. An approval over a uuid alone would approve whatever key arrived
with the uuid, and the request crosses a transport that, without `peer_tls`, is
plaintext. The public join test asserts that the pending entry names the offered
key. A joiner of an older build offers no key; its entry shows a dash, the
command-line tool flags it, and an approval then admits a uuid and records no
key, so such a node can never be wrapped for.

Two consequences of "the key is the identity" reach past chapter 03. A wiped
`fs_dir` is a new key and so a new fingerprint: the node is a joiner again, and
nothing of the old approval applies to it. And a node that comes back with a new
key while TLS is required has to be approved again before it can get a
certificate, which section 10 follows. The key's handling is **shipped**; the
pending entry naming the key is **tested**.

## The approval is a signed row, written as SQL on the leader

The approval is `select yt_approve('<uuid>')` on the leader, and that call does
two things in order.

1. **The leader signs.** It makes the approval of the entry it holds: an
   HMAC-SHA256 over a length-prefixed transcript of a domain label, a key id,
   the challenge, the expiry, the uuid and the fingerprint. The key never leaves
   `ytserv`'s memory. With a master key it is derived by HKDF from the current
   version, and the key id names that version, so any member holding it - the
   next leader among them - can verify the approval. Without a master key it is
   a key of the leader's own process, and the approval does not outlive that
   leader.
2. **The row is written.** The signed value goes into the pending row. A
   trigger on the configuration table refuses it from a non-local connection,
   hands it to the leader, and refuses the write unless the leader checked it
   against its live entry and armed that entry. The leader refuses when it is
   not the leader, when no join is pending, when the challenge expired, when the
   value names another fingerprint or another challenge, a key id it does not
   hold, a MAC that does not verify, or carries no signature at all. A refusal
   changes nothing.

The node's next ask, within ten seconds, is then consumed: the pending row goes,
the leader's age check decides - a grant, or first a catch-up as a spare - and
the leader records the approved fingerprint (section 7). A grant ends the
approval; the next runtime join of that node is challenged afresh, except
through the doors section 7 describes. The command-line tool's approve command
runs the same SQL on the leader's host after showing the uuid, the fingerprint
and the expiry and asking. It refuses to sign when the trigger is missing, and
it is refused on a follower.

The design's one-line rule is that the arming is the decision and the row is
the record. Nothing reads the row to admit anyone; the leader admits on its own
in-memory arming of its own entry. That is what lets the row replicate safely.
With a synced configuration table the pending and approved rows reach every
node in one cluster transaction, and a leader that takes over adopts them on its
first sweep of the term: a pending row keeps its challenge, an approval signed
under the master key stays armed, and one signed under the old leader's process
key goes back to pending and needs approving again. Without a synced table the
rows stay on the leader and go when it stops leading.

The challenge is 32 random bytes, stable across the joiner's retries until it
expires, and the sweep deletes an expired entry within a few seconds. The
stability matters more than it looks: a challenge that rotated on every
unanswered ask would change faster than an operator could type an approval.

All of it is **shipped** in 1.19.0, and the public join test covers most of it
in the nightly: a challenge of 32 bytes that survives the retries; an approval
nobody armed refused by the trigger; a follower unable to store an approval; a
hand-written approval with the trigger bypassed admitting nothing; the approve
command refused on a follower; the leader's own signature with one bit changed
refused as not verifying; the SQL approval admitting the node within 120
seconds, the row gone and the fingerprint recorded; and, across a change of
leader, the entry adopted by the next leader with its challenge unchanged, the
approval signed under the old leader's process key not armed there, and the
node admitted once it is approved again. **Tested**. That fixture makes no
master key, so an approval that stays armed across a change of leader is
**shipped**, with no public test aimed at it; and the test does not time the
sweep, which is **shipped** too.

*Example: `ex/p3/04-signed-approval/`.*

<figure>
<img src="/cap/img/p3-04-signed-row.svg" alt="yt_approve on the leader in two steps - the leader's signature, then the row written and handed back by the trigger to be checked and armed - beside what a change of leader keeps">
<figcaption><b>Figure 3.04.2.</b>
The approval as a signed row: the leader signs the entry it holds, the row is
written, and the trigger has the leader check and arm it - the arming is the
decision and the row the record; across a change of leader the entry keeps its
challenge, and only an approval signed under the master key stays armed.
</figcaption>
</figure>

## Who may approve is who may write the configuration table

Chapter 01 gave the answer and its public test; this section gives the reason.
An approval is a write of a configuration row on the leader over a local
connection, so whoever may make that write may approve: the same privilege that
changes the roster or any cluster setting. The two calls under `yt_approve` -
the leader's signature and the arming - check `UPDATE` on `yt_config`
themselves, as the calls that move the leadership and repair a copy do, and
`ytserv`'s unix socket answers only its own OS user and root.

The consequence is that approval is not a role of its own. Whoever administers
the cluster's configuration on the leader can admit a node, and one approval is
enough; chapter 01 has dual control as considered and not adopted. The
privilege check is **tested** by the public privilege test in the nightly, the
socket check **shipped** with no public probe.

## What an approval protects against, and the one thing it cannot

Chapter 01 listed what the comparison of fingerprints buys: protection against
a key substituted in flight, a forged approval, a stale approval and a wrap for
a key nobody approved. Each has a place where it is enforced, and the sections
above name them. The fingerprint is in the pending entry and inside the
leader's signature, so a substituted key shows up as a fingerprint that does
not match. The arming is the leader's, so a forged row admits nothing. The
challenge is single-use and expires. And the master key is wrapped only for the
key in the leader's own record of the approved request, which is chapter 03's.

The one thing it cannot protect against is an operator who approves without
comparing. That approval is trust on first use, and the design says so in
those words. The comparison has two ends. On the joining box the command-line
tool's fingerprint command prints the node's uuid and fingerprint, or OpenSSL
reproduces the fingerprint from the public key, as chapter 03 shows. On the
leader the approve command's prompt and the gate's view in `yt_info` show the
fingerprint the entry holds. For a script, the approve command can be given the
expected fingerprint and then refuses when the pending entry names another key.
That turns the comparison into a check a machine makes, once the fingerprint
has been carried from the box out of band. What carries it is outside the
design. **Shipped**; the refusal on a mismatched fingerprint is **tested** on
the cross-cluster path, in the nightly, which section 11 has.

## Two more doors, and the record that arms them

A consumed approval leaves one durable trace: the approved-key record, the
node's uuid mapped to `SHA256:` and its fingerprint. The leader writes it as a
cluster transaction - replicated with a synced configuration table, on the
leader alone without one - and only the leader may: a follower's write of such a
record is refused, by insert, by update or by delete. With the store on, the
request's public key is kept beside it, which is what chapter 03's wrap reads.
The public join test asserts that the record carries the fingerprint the
pending row showed and that a follower cannot rewrite it. **Tested**.

The record is what the two other doors read.

- **The restart door.** With the gate on, a member whose key was approved,
  restarting into a live term, does not promote itself. It stays a spare, asks
  to follow, and the leader re-admits it by proof: possession of the key, the
  record naming that key, and with the store on a proof under the current
  master key. No operator is involved. The member knows its key was approved
  because every grant with the gate on names the key it admitted, and the member
  keeps that note beside its key. A setting turns this off; it is on by default.
  Section 11 of the public join test asserts it, in the nightly. A pause and a
  resume go through the same proof, which chapter 03 has.
- **Enrollment.** A member holding no master key offers its key and is approved
  through the same registry and the same approval, without leaving the quorum.
  Chapter 03 has it; for admission it matters only that one approval of one uuid
  covers both doors.

A third path is outside the gate by construction. A member whose key was never
approved - a cold-start roster member, which nobody was asked about - still
comes back by itself from the ping path when it restarts into a live term. The
design states it. With `peer_tls` required that member needs a certificate to be
heard at all, and a certificate is issued only for an approved key. **Shipped**.

## A proof proves a key, not a channel

The proof a joiner offers is an ECDSA signature by its node key over a
transcript that names the challenge, the node's uuid, its fingerprint, the
leader's uuid and the cluster's uuid. A re-admission adds an HMAC over the same
transcript under a key derived from the current master key version. The app key
plays no part in it. **Shipped**.

Chapter 01 stated the limit: a proof over a challenge shows that someone holds
the key, not that the someone is at the other end of this connection. Mutual
TLS is what closes that, because the session itself then needs the node's
private key. The step that would bind each proof to its connection - carrying
the TLS exporter in the proof transcript - is in the design and **not built**.

## The CA is a cluster secret, one per master key version

The transport trusts a cluster CA: the leader issues each approved node a
certificate. A CA adds a key that needs custody, and it gets the custody the
store already gives: the CA's private key is sealed under the master key. So
whichever node leads can open it to sign, it rotates with the master key, and a
retired node's certificate is refused by a revocation entry that retirement
writes.

As built, each master key version has its own CA: a self-signed P-256
certificate naming the cluster and the version, and its private key kept as an
envelope sealed under that version, beside the store's values. Each approved
node gets a certificate per version, issued for the public key the operator
approved and taken from the leader's record - there is no certificate request
from the node - with the node's uuid as its common name and in its DNS name, a
signing key usage, and use as both client and server. The certificates are made
at genesis, at a rotation, or by the leader's backlog once `peer_tls` is on.

Because the CA's key is a store value, `peer_tls` stands on the store: it needs
`skv` on, `skv_secrets` on, a synced configuration table and an app key on each
node. All of those are off or absent by default.

The CA and the certificates are **shipped** in 1.19.0. The public mutual-TLS
script asserts that TLS is off until asked for; that with `peer_tls` on the
leader makes the CA of version 1 with its key sealed under that version and one
certificate per node; that every node takes its own; and that a rotation brings
the CA of version 2, runs both while it lasts and retires the first CA and its
certificates. **Tested**, once, as section 13 says. The nightly's hier suite
also turns `peer_tls` on in each of its three clusters and asserts that every
node holds its certificate of version 1. **Tested**, in the nightly.

*Examples: `ex/p3/04-certificate-shape/`, `ex/p3/04-mutual-tls-script/`.*

<figure>
<img src="/cap/img/p3-04-ca-per-version.svg" alt="a CA per master key version, its key sealed under that version, and a certificate per approved node per version made from the leader's record of the approved key, with no request from the node">
<figcaption><b>Figure 3.04.3.</b>
The cluster's CA: one per master key version, its key sealed under that
version, and a certificate per approved node per version, made from the public
key in the leader's record rather than from a request - so a certificate can
only name a key an operator approved.
</figcaption>
</figure>

## One port, both protocols - and the three calls that stay plaintext

`ytserv`'s gRPC, the embedded etcd and the server-function runtime share one
peer port, and TLS goes onto that port rather than beside it. The listener
reads the first byte of a connection and tells a TLS handshake from plaintext,
so a cluster can move to TLS without a second port or a flag day. The session
is TLS 1.3. Both ends are verified against this cluster's live CAs only, a
revoked key is refused, and the uuid a node dialled is checked against the
certificate that answered. A dial names the version and the peer's uuid in its
server name and offers its newest certificate, falls back to the older one
during a rotation, and as a last resort tries each version naming none, which
gets the far end's oldest live certificate - a fallback the 1.20.12 release
notes describe for linked clusters, which number their versions separately.

The move to TLS has two stages. While `peer_tls` is on and not yet required,
members speak TLS to each other as soon as each has a certificate, and the port
takes both. Once every member has reported a certificate, the leader marks TLS
required, and from then on a plaintext peer call is refused with an error that
names the path. Three calls stay open over plaintext, because a node without a
certificate needs them to get one: the join request, enrollment and an anonymous
ping. The setting is all or nothing across the cluster; turning it off drops the
requirement and the certificates, and the cluster writes over plaintext again.

A node that reaches a cluster through those doors - a member that lost its key,
say - is approved again, and its certificate arrives in the leader's answer as a
bundle of the cluster's CAs. The node takes the bundle only when its CA matches
the CA fingerprint the operator gave the node at install, or chains to it
through a rotation's cross-signature. With no pinned fingerprint the bundle is
not taken. Nothing in the bundle is vouched for by the app key; chapter 02 has
why.

Shipped in 1.19.0. The public mutual-TLS script covers the rest of the
section: every member reporting a certificate and TLS required on every node; a
peer answering a TLS hello with a certificate naming its uuid, issued by the CA
of version 1, and refusing a client without one; a plaintext data call refused
while the join request and the ping still answer; a value written over TLS
reaching and reading on every node; a cold start of the whole cluster with TLS
required, after which a leader is elected, every node is back on its
certificate and holds version 1, and no member was refused for speaking
plaintext; a rotation under load with no failed read or write; and `peer_tls`
off again. **Tested**, once. The case of a member that lost its key coming back
through the pinned CA while TLS is required is written into the script and has
not run. In the nightly, the hier suite's three clusters each reach required
TLS, links included, and a plaintext peer call across a link is refused.
**Tested**, in the nightly.

*Examples: `ex/p3/04-first-byte/`, `ex/p3/04-mutual-tls-script/`.*

## Across a link the upper countersigns the lower's CA

Chapter 02 has the outline: no master key crosses a link, trust in a CA does,
and a link is refused unless `skv_secrets` and `peer_tls` are on in both
clusters. The mechanics here are the admission of this chapter applied one level
up.

- **The approval is the same act.** A lower cluster's leader offers its CA with
  a proof of the CA's key. The upper's leader holds a pending entry named by the
  lower zone's uuid, and the operator there approves it with the same SQL or the
  same approve command, given the lower CA's fingerprint; an approval naming
  another key is refused. The approved-key record then names the zone's CA.
- **The answer is a countersignature.** The upper answers with the lower's CA
  countersigned by its current version and with its live roots, each newer root
  cross-signed by the one before it. The lower takes only what chains to the
  upper's root it pinned when the link was set up, and nothing without a pin.
- **The self-signed CA stays.** The countersigned CA is kept as a row of its
  own and never replaces the lower's self-signed one, so a node that misses the
  new row still holds its CA and its certificate and speaks TLS inside its own
  cluster.
- **Each sign-in proves itself once.** A lower is admitted when it presents the
  approved CA and proves its key over the challenge the upper's last answer
  handed it, one use each, so a sign-in copied off the wire is refused.
- **Rotations keep the chain.** A lower's new CA is countersigned again by
  continuity, the previous approved key signing the new one, and a lower CA key
  no longer live is revoked on the upper. An upper retires its old version only
  once every approved lower presents a CA countersigned by the new one.
- **Neighbours approve each other.** Two clusters with no common upper each
  approve the other's CA; a neighbour whose CA already chains to an upper root
  this cluster holds needs no approval, because the upper approved both.

The command-line tool's link commands set a relation up: they turn on the gate,
the store and the transport in that cluster, run genesis if it has not run, and
print the approval the other side's operator runs.

A lite node is the smallest case. It names no zone and is in no roster. Its CA
is made at its first start; the cluster's root goes into its settings; it offers
its CA at every sign-in with a proof over the cluster's last challenge; and the
operator approves it once, with the fingerprint the lite node logs at start.
From then on its calls are TLS 1.3, its countersigned CA and the roots are kept
beside its key, and a restart needs no new approval. It signs in every minute
and is admitted for five minutes at a time.

The link mechanics are **shipped** in 1.19.0 and stated in its release notes.
The hier suite's public setup script and its link script run in the nightly,
and both passed in run `20261204-080407`: each lower's sign-in refused until its
CA is approved, an approval naming the other lower's key refused, both lower CAs
approved and countersigned, the upper's root pinned on every lower node,
neighbours under that upper signing in to each other with no approval, every
cluster requiring TLS, a plaintext peer call across a link refused, a lower's
rotation countersigned by continuity with its old CA key revoked on the upper,
and the upper retiring its old version only once both lowers were countersigned
by the new one. **Tested**, in the nightly; chapter 02's examples show that run.
Two neighbours with no common upper, and the single use of a sign-in's
challenge, are not in that fixture: **shipped**. The lite node's admission is
**shipped**, recorded as applied in its design; the public lite script asserts
its approval, is outside the hier sequence, and this chapter cites no run of it.

<figure>
<img src="/cap/img/p3-04-countersign.svg" alt="a lower cluster and an upper cluster: the lower offers its CA, the upper's operator approves it by fingerprint, the upper countersigns it, and the lower keeps the countersigned CA beside its own">
<figcaption><b>Figure 3.04.4.</b>
Across a link the approval is the same act one level up: the lower's CA waits
on the upper's leader, the operator approves it by fingerprint, the upper
countersigns it and sends its roots, and the lower takes only what chains to
the root it pinned, keeping its own self-signed CA beside the countersigned
one.
</figcaption>
</figure>

## What the operator reads

The operator's surface for admission is small and mostly read-only.

- **The gate's view in `yt_info`**: the gate on or off and how many entries are
  pending; this node's fingerprint and how its key file is kept - sealed under
  the app key, plain for want of one, or why there is no key; one row per
  pending entry with the uuid, the expiry, the seconds left, the fingerprint and
  whether it is armed; and on a joiner, the challenge it was last handed.
- **A check of one uuid**, which answers yes only on the leader, for an entry
  that is pending, unexpired and armed, and otherwise names the reason: not the
  leader and which node is, no pending join, the challenge expired, or not
  armed, with the call that would arm it.
- **The store's view in `yt_info`**, which prints each live version's CA
  fingerprint - the root a lower cluster or a lite node pins, and the value an
  operator gives a new node at install.
- **The command-line tool's status command**, which prints both views, and its
  fingerprint and approve commands from section 6.

## What was run: the gate and the links in the nightly, a transport in one lab

The evidence splits along the chapter's own seam, and the split should be stated
rather than blurred.

The admission half is in the topology suite's regular sequence: the public join
test and the public privilege test both run in the third part of the topology
suite, and both passed in the nightly of 2026-12-04, run `20261204-080407`. The
join test is built around one piece of reasoning in its header. Every node of
that fixture is a cold-start roster peer and is therefore never challenged, so a
suite that only watched the cluster come up would report a working gate having
never exercised it. Its first assertion is a negative control: turn the gate on
and see a runtime join refused, before believing anything that follows.

The links are in the hier suite's sequence: its setup script and its link
script passed in the same run, 30 and 15 checks with none failed, on three
clusters whose nodes each hold an app key of their own. On the way they bring
every cluster to required TLS, so the transport is exercised in the nightly
too, as the ground the links stand on.

The transport's own script is not in any sequence. The public mutual-TLS script
ran green once on a four-node store fixture, recorded in the design as 32 checks
and no failure on 2026-10-13. Its check of a member returning through the pinned
CA is written and has not run. The suite's own index lists the mutual-TLS
script as not yet in the nightly, and the lite script is outside the hier
sequence.

So admission and the links are **tested** in the nightly; a single cluster's
transport - the certificate on the wire, a cold start and a rotation under
TLS - is **tested** once in a lab fixture; and the lite node's path is
**shipped** with a public script and no run cited. The cryptographic unit
tests are in the closed tree.

## Where the argument fails

**The contract is wider than the code.** "An operator approves a node before it
joins" holds for runtime joins. A cluster's cold-start roster is never asked, an
approved key comes back by proof with no operator, and a key never approved
still comes back by itself from the ping path. The sources say all three; the
sentence does not.

**The proof is not bound to its connection.** Mutual TLS keeps a party on the
path from opening a session as a node. The exporter binding that would make a
proof made on one connection fail on another is designed and not built.

**Required mode keeps three plaintext doors.** The join request, enrollment
and an anonymous ping answer without a certificate, by design: a node without
one has to ask for one somewhere. What a joiner takes back through them is
accepted only through the CA its operator pinned.

**The pillar's sentence is conditional.** The public pillar says that nodes talk
over mutual TLS with certificates from the cluster's own CA. That holds with
`peer_tls` on, which needs the gate, the store, a synced configuration table and
an app key on each node, none of which a default install has.

**Nothing is priced.** No source measures a handshake, a throughput or latency
change, or the CPU cost of required TLS. The rotation under load counts failures
and times nothing.

**The issuance is documented by the code alone.** The design leaves the
transport unspecified at the byte level. What a certificate carries and that it
is issued from the approved key without a request are read from the build, not
from a document.

**An organisation's own PKI has no path.** No source says what a shop with an
internal CA does instead. That is the first question such a reader asks.

**Approval is one node at a time.** The install step that would record a new
cluster's fingerprints in advance is not built, as chapter 03 said, and no
source gives an operator's cost per node.

## What follows

Admission ends where the store begins. The approved-key record this chapter
earns is what chapter 05's store wraps the master key for, through the mirror
under `/secret/` that consumers read. Chapter 15 carries the rest of the
lifecycle: `ytctl --skv-retire` deleting a node's certificates and listing its
key as revoked in the same transaction as the rotation, the CA rotating with the
master key, and recovery. Chapter 16 takes approvals as a flow beyond the
admission of a node, and chapter 18 the record of who did what.

## Examples

One is **verified**, lifted from the public join test the nightly runs, with
the lines the nightly logged for it on the run read for chapter 19, trimmed
where marked. Two are **simulated**: programs run on the machine this book was
written on, on keys made for the run, with their real output. One is
**illustrative**: the public mutual-TLS script, described from its text, with
no output, because no run of it was read. The rest of this chapter's evidence
is already shown elsewhere and is not repeated. The gate off and on, the held
node, the pending entry naming the key and the approval from refusal to
admission are `ex/p3/01-admission/`; the privilege on `yt_config` is
`ex/p3/01-doors/`; the restart door is `ex/p3/03-readmitted-by-proof/`; the
fingerprint an operator compares is `ex/p3/03-fingerprint-by-hand/`; and the
links - the approval of a lower's CA, the countersignature, the plaintext
refusal and both rotations, from the nightly's hier suite - are
`ex/p3/02-linked-clusters/`, with the certificates of each cluster in
`ex/p3/02-app-key-per-node/`. `ex/README.md` defines the classes.

- `ex/p3/04-signed-approval/` - cases 9 and 12 of the public join test: the
  leader signing the entry it holds, its own signature with one bit changed
  refused as not verifying, the SQL approval admitting the node and recording
  its fingerprint; then a change of leader, in which the next leader keeps the
  entry and its challenge and the approval signed under the old leader's
  process key is given again. It marks what the fixture cannot show: an
  approval under the master key carried across the change.
- `ex/p3/04-certificate-shape/` - a CA for each of two versions and a
  certificate of each from one approved public key, made without a request:
  the uuid as common name and DNS name, a signing key usage, client and server
  use, the approved fingerprint in both, and the first certificate refused by
  the second CA alone. It marks what it cannot show: the product's exact
  fields, and the custody of the CA's key under the master key.
- `ex/p3/04-first-byte/` - a TLS 1.3 ClientHello made in memory beside two
  plaintext openings, and the one byte that tells them apart. It shows why one
  port can carry both protocols, and says nothing about which peers are then
  trusted.
- `ex/p3/04-mutual-tls-script/` - the public mutual-TLS script case by case:
  the CA and a certificate per node, TLS required with three doors open, the
  certificate on the wire, a cold start and a rotation under TLS, and
  `peer_tls` off again, with the pinned-CA case written and not run. It marks
  that the nightly does not run it.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- the public join test - sections 1 and 2 (the gate off and on), 3 and 3b (the
  pending entry naming the key), 4 (a stable challenge), 5 to 8b (the trigger,
  the leader-only rows, a hand-written approval admitting nothing, a pending
  row for the sweep, which it does not time, the approved-key record), 9 (the
  SQL approval and the leader's signature with one bit changed), 11 (the
  restart door) and 12 (a change of leader: the entry kept with its challenge,
  a process-key approval given again); its header for the negative control and
  the stated limitation. In the nightly, run `20261204-080407`, suite
  `topology-3`.
- the public privilege test - the privilege on `yt_config`. In the same run.
- the public mutual-TLS script - the CA and certificates, TLS required, the
  certificate on the wire, plaintext refused with the doors open, a cold start,
  a rotation under load, `peer_tls` off again; the pinned-CA case written and
  not run. Not yet in the nightly, per the suite's own index.
- the hier suite's setup script and link script - the links set up from both
  ends, each lower's CA approved and countersigned, an approval naming another
  key refused, neighbours under one upper, TLS required in every cluster, a
  plaintext call across a link refused, a lower's rotation and the upper's. In
  the nightly, run `20261204-080407`, suite `hier`, 30 and 15 checks, none
  failed.
- the hier suite's lite script, read for what it asserts; outside the hier
  sequence, no run cited.
- `release-notes/1.19.0.md` - the gate, the store, peer mTLS, linked clusters
  over TLS, approvals as SQL; under Changed, the join proof without the app key
  and the approve command refusing without the trigger.
- `release-notes/1.20.12.md` - the dial's last fallback across linked clusters.

Also public: `yt/pillars.md` pillar 23, the sentence this chapter qualifies.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/ytserv/skv.md` on the decisions, the configuration, the joiner, the
leader and its view, the pending row, the node key, the approval, the restart
door and the approved-key record; `yt-cluster/ytserv/skv-secrets.md` on what an
approval protects against, what a plaintext transport leaves open, the relay,
what `peer_tls` closes, the crypto suite, the operator surface, the
configuration, what is built, the hierarchy and the app key, and the choice of a
trust model for the transport; `yt-cluster/yt-lite.md` on the lite node's CA;
`yt-cluster/ytserv/locales/en.yml` for the settings' descriptions and the
transport's two errors. The certificate's contents are read from
the build.

External: none cited beyond TLS 1.3 itself.

To verify before publication: that `combined-config.md` gains rows for
`skv_secrets` and `peer_tls`.

<!-- nav -->
*[&larr; 3.03 Master key against node key](03-master-key-against-node-key.md) &middot; [up: Part 3](00-part.md) &middot; [3.05 SecretKV on the etcd KV &rarr;](05-secretkv-on-the-etcd-kv.md)*
<!-- /nav -->
