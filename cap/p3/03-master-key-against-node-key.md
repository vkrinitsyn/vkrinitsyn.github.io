---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "03"
order: 303
title: "Master key against node key"
permalink: /cap/3/03-master-key-against-node-key/
---

# 03. Master key against node key

> Chapter 02 named three keys and walked the chain they make. This chapter
> takes the two that are the cluster's own business - the master key, one per
> cluster, and the node key, one per box - and answers three questions about
> them: why there are two, how a node comes to hold the master key, and what a
> retired node loses. The short answers: the master key is the one cluster key
> nobody carries by hand, so it can be withdrawn; a node receives it only as a
> wrap for the key an operator approved, delivered in a replicated row; and a
> retired node loses the next version, not the ones it held. The mechanism is
> shipped in 1.19.0 and off by default. Its public end-to-end checks are mostly
> not yet in the nightly - the nightly runs an enrollment on formed clusters and
> a restart re-admitted by proof, not a retirement - and nothing in the chapter
> is measured.

## Three keys, and the question each one answers

Chapter 02's table sets the app key, the node key and the master key version
side by side: who makes each, how it reaches a node, its scope, how it is
taken back and what it protects. Read as questions instead, the three answer
different ones, and that is the easier way to keep them apart.

- **The app key** answers "is this the operator, on this box?". It opens the
  node's own `node.key` on its own disk and authenticates the operator's `ytctl`
  to the daemon on the same host. It answers nothing between nodes.
- **The node key** answers "which box is this?". Its fingerprint is what an
  operator approves, what the leader records, what a wrap is addressed to and,
  with `peer_tls`, what a certificate is issued for.
- **The master key version** answers "is this box one of the cluster's current
  holders?". A node holding version n opens every value sealed under n, and a
  returning node proves its membership with it.

Two of the answers are facts the cluster keeps and one is a fact the host
keeps. The node key and the master key are what the cluster knows about a box;
the app key is what a box knows about its operator. The rest of this chapter is
about the first two. The app key appears where it seals the node key, and once
more where retirement cannot reach it.

## Why a master key at all, when every node already holds the app key

Chapter 02 gave the design's three premises in one paragraph and left the
argument here. Each answers a different objection.

The first is revocation. An app key reaches a box out of band - an environment
file or a key file the operator put there - and nothing the cluster does takes
it back: a retired box keeps it. A master key version can be withdrawn in-band.
Retiring a box takes it off the list the next version is wrapped for, and since
no version is ever sealed under another, nothing else in the table leads the
retired box to it.

The second is optionality. A node with no security configured has no app key at
all. If the values hung from the app key, their holders would be whoever was
given the file. Under the master key they are exactly the nodes whose
fingerprints were approved. The build narrows the point, because the store
refuses to run without an app key - no app key, no master key - but it keeps
the definition: membership in the store is an approval, not the possession of a
file.

The third is separation. With the values sealed under a key other than the app
key, a leaked app key together with a stolen database backup opens nothing. The
backup carries the wraps, but not `fs_dir`, so not `node.key`, so no master key.

A fourth reason carries the most weight. The app key is each node's own, and
chapter 02 lists what it does not do between nodes. Something still has to be
the cluster-wide key, and the design names the master key for that role. Who
makes it follows from the same reasoning. The operator runs genesis on the
leader. A leader that made the key by itself on seeing the store turned on would
turn an election race into a key race, and a key made offline and installed on
every box, as the app key is installed, would make the master key an out-of-band
secret like the app key, which is the one thing it exists not to be.

So the master key is made on the leader by one deliberate operator act,
`ytctl --skv-genesis`, and the operator asks for it without ever handling its
bytes. The recovery key's holder can open one more wrap of it; that road is
chapter 15's. The premises are the design's, **asserted**. Genesis on the leader
is **tested** by `topology/34_skv_store.sh` K2 to K4: refused on a follower and
naming the leader, made on the leader, and a second genesis changing nothing.

<figure>
<img src="/cap/img/p3-03-two-keys.svg" alt="the app key, the node key and the master key version as three questions, beside the four reasons the cluster's key is not the app key">
<figcaption><b>Figure 3.03.1.</b>
Why two keys: the app key answers for the operator on one box and cannot be
taken back, the node key names the box, and the master key version names the
cluster's current holders - withdrawn in-band, held only by approval, apart
from the app key and the backup, the one cluster-wide key, made on the leader
by the operator's genesis.
</figcaption>
</figure>

## The node key is an identity, not a key store

The node key is a NIST P-256 key pair the node makes through OpenSSL at its
first start. The curve follows from a reason two sections ahead: the master
key is wrapped for this same key by ECDH. Ed25519 cannot take a wrap that way
without an X25519 key beside it, which means two keys and two fingerprints, or a
conversion between them. RSA makes the keys and the wraps bulky. With P-256 one
key does all three of its jobs: ECDSA for proofs of possession and for the
`peer_tls` certificate, ECDH for the wraps. The 1.19.0 release notes record the
same choice on the dependency side: `ytserv` uses OpenSSL's key types and no
RSA crate. **Shipped**.

It is an identity in the plain sense: it holds nothing but itself. No value is
sealed under it, and what is addressed to it is the wraps. What makes it usable
as an identity is that its name can be checked by hand. The fingerprint is
`SHA256:` followed by the unpadded base64 of the SHA-256 of the public key's DER
SubjectPublicKeyInfo. The node keeps its public half as PEM beside the private
key, and an operator who does not want to trust the command-line tool's
fingerprint command for the number gets the same string from that file with
OpenSSL alone:

```
openssl pkey -pubin -in <public key PEM> -outform DER \
  | openssl dgst -sha256 -binary | base64 | tr -d =
```

The format is **shipped**; the command is the design's stated reproduction and
no public script runs it. Chapter 02 has the two rules that keep the identity
one: `node.key` is sealed under the app key at rest, and a key file that does
not open is reported and never replaced.

*Example: `ex/p3/03-fingerprint-by-hand/`.*

## The master key exists in two places only: memory, and a wrap

Chapter 02 listed where the master key never is: on disk in plaintext, in SQL,
in a log, in the etcd mirror in plaintext. Put positively, a live version
exists in the memory of each node that holds it, in a buffer zeroed when it is
released, and as wraps in the replicated configuration table, one per approved
node, plus the recovery wrap when a recovery key was given at genesis. There is
no third place.

Three rules of the design decide how it gets from the one place to the other.

- **One authority.** The `ytserv` leader sequences genesis, every wrap, every
  value written and every rotation, each as a cluster transaction on the
  configuration table. A wrap is on a node because the leader committed it,
  never because one node handed it to another. The etcd mirror under `/secret/`
  copies the rows and is never authoritative; it is chapter 05's.
- **A version and its wraps commit together.** Genesis writes the version
  number, the version's canary, a record of the genesis itself, and a wrap for
  the leader and for every node whose key is already approved, as one
  transaction; a rotation does the same for its version. A partition without
  quorum cannot commit it, and a leader that dies during genesis leaves all of
  it or none.
- **No person in the path.** The 32 bytes come from the operating system's
  generator on the leader, and the operator's act is to ask. The design's
  operator surface has no command that takes a master key as input or prints
  one.

All three are **shipped**. A cluster that has a version and a leader that does
not hold it refuses a second genesis and says to approve the leader or move the
leadership; K4 asserts the plainer case, a second genesis on a holder changing
nothing.

## How a node gets it: a wrap in a replicated row

The handoff has five steps, and one of them is a person's.

1. A node with the store on and no wrap of the current version offers its
   public key to the leader - through the join gate when it is joining at
   runtime, by enrolling when it is already a member (section 7).
2. The leader records a pending entry - a single-use challenge, an expiry and
   the key's fingerprint - and refuses for now, handing the challenge back.
3. The operator compares the fingerprint the leader shows with the one the node
   prints for itself, and approves: `yt_approve` in SQL on the leader, or
   the same act from the command-line tool. The act is chapter 04's.
4. The node asks again, now with a signature by its private key over the
   challenge and the identities on both sides. The leader consumes the entry
   only if it was approved, the offered key is the approved one, the signature
   verifies under it, and no other node is recorded with that fingerprint. It
   then records the approved fingerprint and keeps the request's public key in
   one cluster transaction, and a leader that holds the master key writes the
   node's wrap of every live version.
5. The configuration change reaches the node like any other. The node opens its
   wrap with its private key, checks the wrap's authenticated data against
   itself - this cluster, its own uuid, its own fingerprint, the version - opens
   that version's canary, and only then holds the key.

The point of the ladder is where the master key travels, and it does not travel
in the reply. The leader's answer to an approved request carries no key
material. A joining node held out as unconfirmed receives nothing until it is
admitted, and then catches up the configuration rows like any other member, the
wrap among them. The delivery channel is the configuration table, which already
has quorum, durability, repair of a divergent copy and leader-only writes. That
is why the handoff uses it rather than a protocol of its own on the etcd plane,
a store without consensus of its own. The wrap's construction and what its
authenticated data refuses are chapter 02's.

**Tested** by `34_skv_store.sh` K11: every other node enrolls, the operator
approves each, and every node holds version 1 and reads the value. The nightly
runs the same road in its `hier` suite, on three formed clusters: the store
turned on, genesis on each leader, every other node approved, and every node
holding version 1. The node's check of the authenticated data before trusting
what it opened is a unit test in the closed tree, **shipped** with no public
check.

*Example: `ex/p3/03-enrolled-in-the-nightly/`.*

<figure>
<img src="/cap/img/p3-03-handoff.svg" alt="a node, the leader and the operator in five steps, from an offered public key to a version held, with the master key travelling only in a replicated row">
<figcaption><b>Figure 3.03.2.</b>
How a node comes to hold the master key: it offers its key, the leader holds it
pending, the operator compares and approves, the node proves possession and the
leader wraps for the key it recorded, and the wrap arrives in a replicated row
that the node opens and checks against its canary - nothing in the reply.
</figcaption>
</figure>

## Wrap for the key we approved, not the key we found

Chapter 01 counted this rule among what an approval buys. Here is why it is
written the way it is. The fingerprint has to be in the pending record the
operator reads, and a key read from a plane that is plaintext and that any peer
can write to is the thing being defended against, so it cannot also be where the
key to wrap for comes from.

The rule as built has two halves. A wrap is made only for a public key whose
fingerprint the leader recorded as approved for that node. And the key's bytes
come from the leader's own record of the request the operator approved - kept in
the replicated configuration when the request was consumed - and never from
anything a peer published. The fingerprint check alone would catch a substituted
key; taking the bytes from the leader's record leaves nothing to substitute.

Three rules sit around it.

- **One key, one uuid.** Chapter 02 has it: a fingerprint already approved for
  another node is refused, because that is an `fs_dir` copied between boxes.
- **The backlog.** Whichever leader holds the master key writes the wraps from
  one scan: every node with an approved fingerprint and a kept public key, and
  no wrap of the current version. The same scan serves genesis, a fresh approval
  and a rotation, so one piece of code decides who is wrapped for, and it reads
  only the leader's records.
- **A leader without the key.** A leader that holds no master key - say the
  node genesis wrapped for stopped leading - still records approvals. A wrap of
  a version it does not hold is asked of a member that holds it, and that
  member wraps only for a key its own copy of the records shows as approved. The
  request therefore gives nothing away: asked to wrap for a key nobody approved,
  the member writes nothing.

The rule and the backlog are **shipped**, with no public test aimed at a wrap
refused for an unapproved key. The keyless leader is **tested** in K11: the
leadership has moved to a node that holds no key, that leader enrolls with
itself, a put on it is refused saying why, and once approved every node holds
version 1, the keyless leader wrapped for by a holder.

## Two doors, one approval: join and enroll

The join gate challenges a node that joins at runtime: a member resuming from a
pause, a spare asking to become a follower. That is not every node that needs
the master key. Three kinds of member never meet the gate with the store on:

- a roster node at the cluster's cold start, which is promoted in the ping loop
  and never asked;
- a node that lost its key, or whose `fs_dir` was wiped;
- every node of a cluster that turned the store on after it formed.

For them the store has a second door, enrollment. A member that holds no master
key offers its public key to the leader, and asks again about every ten seconds
until it holds one. Enrollment shares what matters with the join gate: the
leader's registry of pending entries, the same pending record marked as an
enrollment, and the same approval, so one approval of one uuid covers both
doors. What differs is what the entry gates. A join entry holds the node out of
the quorum until it is approved. An enroll entry holds nobody out: the node
stays a full member, takes part in writes and in the quorum, and lacks only the
secrets. Consuming it admits nothing; it records the key, and the backlog wraps
for it.

That gives the cluster a state the gate alone does not have: a member without
secrets. It is the same state a node falls into when a canary fails or its
`node.key` does not open, and the design makes it an ordinary one - a member
that, asked, says it does not hold the current version and why. K11 asserts it
directly: each follower's pending enrollment is a record the operator reads,
and a cluster write commits while every follower's enrollment is pending.

A node whose key the leader has already recorded as approved does not wait for
the operator: its own proof arms the enrollment. The design's way to make that
the normal case for a new cluster - an install step that collects every box's
fingerprint over SSH and records them in advance - is **not built**, so a
cold-start roster is approved one node at a time. Enrollment is **shipped** in
1.19.0 and **tested** by K11, and in the nightly for the third kind of member:
the `hier` suite turns the store on in clusters already formed. Who may
approve, and how the approval is signed, is chapter 04's.

*Example: `ex/p3/03-enrolled-in-the-nightly/`.*

## What a node keeps on disk, and what never leaves the database

The design keeps the on-disk inventory short on purpose.

- **A directory of the node's own under `fs_dir`**, mode 0700, owned by
  `ytserv`'s OS user.
- **`node.key`**, the private key: PKCS#8, mode 0600, sealed under the app key
  when the node has one.
- **The public key as PEM**, readable, so the fingerprint can be printed and
  checked without the private key.
- **A note of the key the leader approved**, taken from the leader's grant and
  kept beside the key, which section 9 needs.
- **Every live master key version, in memory only.**

What is not there matters more: no master key and no wrap. The wraps are durable
in the configuration table already, and every extra copy is one more place to
leak. So a node needs two halves to hold the master key - its `fs_dir` for the
private key and its database for the wrap - and the two are copied by different
tools. A physical database copy takes the database and not `fs_dir`, which is
chapter 01's stolen backup: ciphertext and no key. A copied `fs_dir` holds a
private key sealed under an app key that is not in it, and on another box
joining the same cluster it is refused as a second uuid for one key.
**Shipped**; the two design documents name the directory under `fs_dir`
differently, and the chapter names none.

## A restart needs nothing from the network

Chapter 02 has the restart sequence and its five cases. For the two keys of this
chapter the consequence is simple: the node key and the wraps are both local,
so a node that restarts - or a whole cluster restarting at once - holds again
what it held, from its own disk and its own database, with no peer, no leader
and no quorum. K10 shows the leader, restarted, holding version 1 again by the
canary at boot: **tested**.

What does involve the cluster on a restart is membership, and with the join gate
on, the node key decides it rather than a person. An approved member restarting
into a live term does not promote itself. It stays a spare, asks to follow, and
the leader re-admits it by the proof of its approved key: possession, the
leader's record of that key, and, with the store on, a proof under the current
master key. The member knows its key was approved because every grant with the
gate on names the key it admitted, and the member keeps that note. A member
whose key was never approved - a cold-start roster member - comes back by
itself. The 1.19.0 release notes state the approved case in one line. The
re-admission by the proof of the approved key is **tested** by section 11 of
the public join test, which runs in the nightly. That fixture makes no master
key, so the proof under the current version is **shipped**, with no public test
aimed at it.

For secrets the restart door is harmless either way: a node holds exactly the
versions its own key opens from its own rows, whatever path brought it back.

*Example: `ex/p3/03-readmitted-by-proof/`.*

<figure>
<img src="/cap/img/p3-03-restart.svg" alt="what a node holds locally in two halves, and the two things a restart settles: the versions from its own disk, and membership by the proof of an approved key">
<figcaption><b>Figure 3.03.3.</b>
A restart by proof: the node holds its versions again from its own two halves,
the key under `fs_dir` and the wraps in its database, with no peer
and no quorum; and with the join gate on, an approved member asks to follow and
is re-admitted by the proof of its key, with no operator.
</figcaption>
</figure>

## Paused keeps its key; retired loses the next one, not the last one

Chapter 01 has retirement and its converse, which chapter 15 owns. This section
sets it against a pause, because the two are easy to confuse and do opposite
things to the key list.

A pause is maintenance. The paused node keeps its master key versions and its
approved record. On resume it proves that it holds the current version and
offers its recorded key, and the leader arms its entry itself, with no
operator. A rotation made while it was paused wrote its wrap anyway, and the
wrap arrives with the configuration catch-up. A pause changes nothing about
which keys a node holds. **Shipped**, with no public script aimed at a pause.

Retirement changes the future and nothing else. `ytctl --skv-retire <uuid>` on
the leader deletes the node's approval record, its kept public key, its wraps
and its certificates, lists its key as revoked and rotates, in one
transaction. What the retired node loses:

- **every later version**: the backlog finds no approved fingerprint and no kept
  key for it, so nothing will be wrapped for it again;
- **re-admission by proof**: the record its proof would be checked against is
  gone, and its key is on the revocation list;
- **with `peer_tls`, its seat on the transport**: its certificates are deleted
  and its key revoked, which chapter 15 follows through.

What it keeps is every version it held, and with them every envelope it already
has. The command prints that converse itself. So the precise answer to "what
does a retired node lose" is the next version, not the last one.

A retired node can come back, as a new member would: a fresh enrollment, a fresh
approval, a fresh record, wraps of the live versions only, and the revocation
entry removed with the new approval. `34_skv_store.sh` K13 asserts the whole
cycle: the record, kept key and wraps gone, the key revoked, the next version
held by every other node and not by the retired one, a value put afterwards
unreadable there, the converse printed, and the node, approved again, holding
the new version with its revocation entry gone. **Tested**, not yet in the
nightly.

<figure>
<img src="/cap/img/p3-03-retired.svg" alt="a pause and a retirement side by side against the versions v1 to v3: the paused node keeps every version, the retired one keeps what it held and loses the next">
<figcaption><b>Figure 3.03.4.</b>
Paused against retired: a paused node keeps its versions and is wrapped for a
rotation anyway; a retired node keeps the versions it held and every envelope
it has, and loses the next version, re-admission by proof and its
certificates - until a fresh approval wraps it for the live versions only.
</figcaption>
</figure>

## What retirement cannot take back: the app key

Retirement works on the cluster's records, and the app key is in none of them.
A retired box keeps its app key; no command of the store reaches it, and why the
app key does not rotate is chapter 15's subject. For the master key it does not
need to. On that box the app key opens that box's `node.key`, whose fingerprint
is no longer approved and is revoked, and through it no wrap written after the
retirement. That follows from the no-chain rule and the retirement transaction
above: **derived**.

## Status: built, tested, and mostly not in the nightly

Everything in this chapter is in 1.19.0 behind `skv_secrets`, which is off by
default and needs the join gate on and a synced configuration table. What has
public evidence, and of what kind:

| claim | status |
|---|---|
| genesis on the leader, once per cluster | **tested**, `34_skv_store.sh` K2 to K4 |
| enrollment, approval and delivery of the wrap; a leader without the key | **tested**, K11 |
| enrollment, approval and delivery on clusters that turned the store on after forming | **tested**, the nightly's `hier` suite, S1 |
| a restarted node holding its versions again | **tested**, K10 |
| retirement, its converse, re-approval | **tested**, K13 |
| an approved member re-admitted by the proof of its key on restart | **tested**, the public join test, section 11, in the nightly |
| the returning member's proof under the master key | **shipped**, no public test aimed at it |
| a wrap only for an approved key, from the leader's record | **shipped**, no public test aimed at it |
| the wrap's check against the node, the canary | **shipped**, unit tests in the closed tree |
| a pause keeping the key; re-admission by proof on resume | **shipped**, no public script |
| the roster's fingerprints recorded at install | **not built** |

`34_skv_store.sh` is in the public suite and not yet in the nightly; the join
test and the `hier` suite are. Chapter 19 has what the nightly runs.

## Where the argument fails

**Retirement is forward only.** The contract asks what a retired node loses, and
the honest answer is the next version. Everything it already read stays read.
The design says so, and the command prints it; protecting old values means
changing them.

**Every handoff rests on one comparison.** The wrap goes to the key the operator
approved. An operator who approves without comparing fingerprints has given
trust on first use, and the backlog then wraps for that key like any other.

**The design documents disagree with each other in places.** Two of them give
the node's key directory differently. The chapter follows the build, and says
so here.

**Nothing is measured.** The public script waits for a node to hold a version in
polling loops with a timeout. That bounds a test, it does not time a handoff, so
no source gives the time from an approval to a held version, or a rate for
wraps.

**No one outside has reviewed the construction.** The fixed nonce under a
single-use wrapping key, the authenticated data and the key derivation are
argued in the design and tested in the closed tree. No external analysis and no
published test vectors exist.

**There is no operating record.** No source records a real retirement or a real
lost-key recovery outside the test fixture; every consequence above is design
plus one end-to-end assertion.

**A new cluster's roster is approved by hand, node by node.** The install step
that would record the fingerprints in advance is not built.

## What follows

Chapter 04 takes the approval act, the cluster's own CA and mutual TLS: who may
sign an approval, and how a certificate is made from the node key. Chapter 05
takes the `/secret/` mirror in etcd and why nothing there is authoritative.
Chapter 15 takes rotation, revocation and recovery in full, and the app key
that does not rotate. Chapter 13 meets this chapter's shape again one level
down: a key per user or per group sealed under the master key is a recorded
requirement and **not built**.

## Examples

Two are **verified**, lifted from public scripts the nightly runs, and each
shows the lines the nightly logged for them on the run read for chapter 19,
trimmed where marked. One is **simulated**: a script run on the machine this
book was written on, on a key made for the run, with its real output. No
example here is drawn from `topology/34_skv_store.sh`, because the nightly does
not yet run it and its cases are already described in chapter 02's and
chapter 01's examples: genesis and the canary at boot in
`ex/p3/02-genesis-and-canary/`, enrollment with a leader that holds no key in
`ex/p3/02-lost-links/`, and retirement, its converse and re-approval in
`ex/p3/01-retired-node/`. The join gate from refusal to approval is
`ex/p3/01-admission/`. `ex/README.md` defines the classes.

- `ex/p3/03-fingerprint-by-hand/` - the fingerprint computed from a public key
  with the OpenSSL pipeline of this chapter and again by a second
  implementation, the two strings equal, 43 characters after the prefix. It
  shows the format is a definition an operator can compute, and marks what it
  cannot show: that the command-line tool prints the same string for a node.
- `ex/p3/03-enrolled-in-the-nightly/` - three formed clusters turning the store
  on: genesis on each leader, one approval per remaining node, and every node
  holding version 1. These are members that never meet the join gate, so they
  come in by the second door. It marks what the run does not assert: the
  operator's comparison, and each step of the handoff one by one.
- `ex/p3/03-readmitted-by-proof/` - an approved member restarted under the join
  gate, asking to follow and re-admitted by the proof of its key, with no
  operator. It marks where the run is narrower than this chapter: the fixture
  makes no master key, so the proof under it is not exercised.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/34_skv_store.sh` - K2 to K4 (genesis on the leader, once), K10 (the
  canary at boot after a restart), K11 (enrollment, approval, the wrap reaching
  every node, a leader without the key), K13 (retirement, the converse,
  re-approval). Not yet in the nightly, per the suite's own index.
- the public join test - section 11, an approved member re-admitted by proof on
  restart. In the nightly, run `20261204-080407`, suite `topology-3`, passed.
- `hier/15_store.sh` - S1 (the store turned on in three formed clusters,
  genesis on each leader, every other node approved, every node holding
  version 1). In the nightly, run `20261204-080407`, suite `hier`, passed.
- `release-notes/1.19.0.md` - the store and enrollment; under Changed, the join
  proof without the app key and the RSA crate dropped for OpenSSL key types; an
  approved node restarting re-admitted by proof.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/ytserv/skv-secrets.md` on the rules, the key hierarchy, why a master
key beside the app key, the crypto suite, genesis, the handoff and its two
doors, what a node holds, restart, pause and retirement, the comparison of the
three keys (reworded for the current build), what is built, the app key's
scope, and the choices of curve, of who runs genesis and of a second door;
`yt-cluster/ytserv/skv.md` on the node key, the approval and the restart door;
`yt-cluster/secrets.md` on a per-user or per-group key as a requirement.

External: none.

To verify before publication: whether an installation gives every node its own
app key, as chapter 02 also asks; and which directory under `fs_dir` the build
uses for the node's key, since the two design documents differ.

<!-- nav -->
*[&larr; 3.02 The chain of protection](02-the-chain-of-protection.md) &middot; [up: Part 3](00-part.md) &middot; [3.04 Admission, mutual TLS and the cluster's own CA &rarr;](04-admission-mutual-tls-and-the-clusters-own-ca.md)*
<!-- /nav -->
