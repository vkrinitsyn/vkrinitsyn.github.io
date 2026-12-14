---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "02"
order: 302
title: "The chain of protection"
permalink: /cap/3/02-the-chain-of-protection/
---

# 02. The chain of protection

> A secret in the store hangs from a key, the key from another, and the last
> one from something an operator holds. This chapter walks that structure link
> by link - the app key a node is given, the private key the node makes for
> itself, the master key version wrapped for it, and the envelope that seals a
> value - and says what each link binds, what follows when one is gone, and
> which of chapter 01's seven roots the structure reaches. It is a forest more
> than a chain: one root reaches the master key, the recovery key reaches one
> more wrap of it, and five roots reach no master key at all. The mechanism is
> shipped in 1.19.0 and off by default; the end-to-end checks are public
> scripts, the cryptographic unit tests are not, and nothing in it is measured.

## There is no single root: seven of them, each held somewhere different

Chapter 01 listed seven roots, each a file or an environment in an operator's
hands, with what each one opens. This chapter sorts them by a different
question: which of them the store's chain actually reaches. They are not
stacked one under another. They sit side by side, and each opens its own set of
values.

- **The app key** reaches the master key. It opens the node's private key at
  rest, the private key opens the wraps addressed to that node, and the wraps
  hold the master key.
- **The recovery key**, optional and kept offline, reaches the master key by a
  road of its own: one more wrap of each version is made for its public half,
  and its private half never touches the cluster.
- **The other five** - the web UI's key file, `signon`'s environment, the
  environment and configuration file `etcds` starts with, the lite node's CA key
  file and `ytproxy`'s own files - reach no master key. Each protects its own
  values, and the master key protects none of them.

The secrets that do hang from the master key are the ones the store holds:
values an operator puts, the passwords a bridge or an S3 location names by a
setting, the secrets a server function reads through `SECRET.get`, and the
private key of each version of the cluster's CA. "The chain" in the rest of
this chapter is that one. The roots beside it belong to the chapters of the
services that hold them: `signon`'s to chapter 06, `ytproxy`'s to chapter 14.

<figure>
<img src="/cap/img/p3-02-forest.svg" alt="two roots reaching the master key and what it seals, beside five roots that reach no master key">
<figcaption><b>Figure 3.02.1.</b>
A forest more than a chain: the app key reaches the master key through the
node's private key and its wrap, the recovery key through one more wrap of each
version, and the master key seals the values, the named passwords, a function's
secrets and each version's CA key; the five roots beside them reach no master
key and protect their own values.
</figcaption>
</figure>

## The four links inside the cluster, in order

Read from the top, the store's chain inside one cluster has four links.

1. **The app key.** 32 bytes an operator gives a node out of band, from a key
   file or derived from a passphrase, held in `ytserv`'s memory. In the chain it
   does one thing: it seals the node's private key on disk. Beside the chain it
   authenticates the operator's `ytctl` to its own node's daemon: a store call
   that does not carry a MAC under it is refused.
2. **The node key.** A P-256 key pair the node makes for itself at first start,
   kept as `node.key` under `fs_dir`, mode 0600, PKCS#8 encrypted under the app
   key. Its public half travels in every join request, and its fingerprint -
   SHA-256 over the public key's SubjectPublicKeyInfo - is what an operator
   approves. The leader writes the approved fingerprint into the replicated
   configuration as a record no other node may write. The private half opens
   the wraps addressed to this node and, with `peer_tls` on, stands behind its
   certificate. One key is one identity: the leader refuses a request whose
   fingerprint is already approved for another node, which is what an `fs_dir`
   copied between boxes looks like.
3. **The master key version.** 32 random bytes from the operating system's
   generator, made once per cluster by the operator on the leader (`ytctl
   --skv-genesis`) and again at every rotation. A node receives it only as a
   wrap: a configuration row that only that node's private key opens, written
   in the same cluster transaction as the version number, so a node that sees a
   new version has its wrap too. A leader holding no master key still records
   approvals, and the first holder writes the missing wraps; a wrap of a version
   the leader does not hold is asked of a member that does, which wraps only for
   a key its own rows record as approved.
4. **The envelope.** The value itself, sealed with AES-256-GCM under one master
   key version and kept as a replicated configuration row.

The three keys differ in every respect an operator cares about.

| | app key | node key | master key version |
|---|---|---|---|
| made by | the operator | the node, at first start | the leader, at genesis or a rotation |
| reaches a node | out of band: a file or an environment | generated in `fs_dir` | as a wrap in a replicated row, after approval |
| scope | the node it is given to | one node | the cluster |
| taken back | not in-band | by retiring the node: its approval record, public key and wraps deleted | by a rotation that wraps the next version for nobody retired |
| protects | `node.key` at rest; the operator's calls to its own daemon | that node's wraps; its identity in proofs and certificates | the values |

The direction is one way. Each link opens the one below it, and nothing below
opens anything above: a value says nothing about the master key, a wrap nothing
about the node key, and no row of the table holds the app key in any form. The
whole structure is **shipped** in 1.19.0, behind `skv_secrets`. Its
cryptographic core has unit tests in the closed tree; the public checks are
end-to-end, in `topology/34_skv_store.sh`, which is not yet in the nightly.

## A wrap is not an envelope, and the AAD says where each one belongs

The two sealed formats use the same cipher and answer different questions. A
wrap answers "for whom"; an envelope answers "as what, and where".

A wrap carries one master key version to one node. The leader makes a fresh
P-256 key for that wrap alone, agrees a shared secret with the node's public key
by ECDH, and derives the wrapping key with HKDF-SHA256 over that secret, salted
with the fresh public key and the node's SubjectPublicKeyInfo. Because the
wrapping key exists for one wrap only, AES-256-GCM can use a fixed nonce under
it. The authenticated data names the cluster, the node's uuid, the node's
fingerprint and the version. A node does not trust what it opened until it has
checked that data against itself - this cluster, its own uuid, the fingerprint
of its own key - and then opened that version's canary. A wrap relabelled for
another node or another fingerprint does not open.

An envelope carries one value. It is AES-256-GCM under the version it names,
with a random nonce, and its authenticated data names the cluster, the secret's
name, the version and the row's position in the cluster's history. The version
travels in clear at the front, which is how a node picks the key to open it with
and how a rotation finds what is left to re-seal. What the envelope's binding
refuses, case by case, is chapter 05's; here it matters that the two bindings
are different. A wrap opens only for the node it names, with the key that node
was approved for. An envelope opens only as the value it was written as.

Both formats are **shipped**. The binding cases - a wrong name, cluster, version
or position, a relabelled wrap, a truncated envelope - are unit tests in the
closed tree. The public check is coarser and end-to-end: `34_skv_store.sh` K6
puts a value and finds its plaintext in no configuration row on any node, and
the row that reached a follower is ciphertext.

<figure>
<img src="/cap/img/p3-02-links.svg" alt="four links from the app key to the node key to a master key version to the envelope, beside what a wrap and an envelope bind">
<figcaption><b>Figure 3.02.2.</b>
The four links inside a cluster, each opening only the one below, and the two
sealed formats: a wrap bound to one node's uuid and fingerprint, an envelope
bound to its cluster, name, version and position - the bindings unit-tested in
the closed tree, the absence of plaintext tested end to end.
</figcaption>
</figure>

## No chain: `MK_(n+1)` is never sealed under `MK_n`

The word "chain" suggests a ladder of key-encrypting keys, each version kept
under the one before it. The design forbids exactly that. A new version appears
in two kinds of place only: wraps under the public keys of the nodes it is
for, and the recovery wrap. Under a version are sealed only the values, that
version's canary and that version's CA key. So a node holding version n and
every row of the table still has nothing from which to derive n+1.

That invariant is what makes retirement mean anything. Retiring a node takes it
off the list the next version is wrapped for, and nothing else in the table
leads it there. Chapter 01 has what the retired node keeps; the point here is
that the boundary holds by construction rather than by anyone's care.

Versions overlap rather than replace one another. Every envelope names its
version, and a node keeps every version some envelope still references, and
only those. A rotation re-seals the older envelopes under the new version in
batches, but not before every member the new version was wrapped for has
reported holding it, so no member is handed an envelope it cannot open. The old
version is retired once no envelope names it and an overlap has passed, 300
seconds by default: its wraps and canary are deleted in one cluster transaction
and every node drops it from memory. The recovery wrap of a retired version may
be kept, so an old backup can still be opened by the recovery key's holder.

**Tested** by `34_skv_store.sh` K12, on a store holding one value: a second
rotation is refused while one runs, reads on every node never fail, every node
holds the new version, the value ends under it, and the old version is retired,
its canary and its nodes' wraps gone and every node dropping it. The order is
**shipped**: the script sees the end state, not that the re-seal waited for
every member or the retirement for the overlap. So is the kept recovery wrap,
because that store's genesis made none. The procedure is chapter 15's.

*Example: `ex/p3/02-versions-overlap/`.*

<figure>
<img src="/cap/img/p3-02-versions.svg" alt="a timeline in which version n and version n+1 overlap, with the five steps of a rotation and the rule that n+1 is never sealed under n">
<figcaption><b>Figure 3.02.3.</b>
A rotation with two versions side by side: n+1 wrapped for every approved node,
the re-seal once every member holds it, n retired after the overlap, its
recovery wrap possibly kept - the refusal, the reads and the end state tested,
the order shipped - and no chain, n+1 never sealed under n.
</figcaption>
</figure>

## Why a master key at all, when every node already has the app key

Chapter 03 owns this argument; the chain needs only its three premises. The app
key cannot be taken back in-band, while a master key version can be retired and
the next one not wrapped for a box. The app key is optional - a node with no
security configured has none - while the master key's holders are exactly the
approved fingerprints. And keeping the values under a separate, rotatable key
means a leaked app key together with a stolen database backup opens nothing,
because the backup carries no `fs_dir` and so no `node.key`.

The store runs only with an app key - no app key, no master key - so in
practice the second premise is about who holds the master key rather than
whether an app key exists. Membership in the store is an approval, not the
possession of a file. The reasoning is the design's, **asserted**.

## The app key vouches for nothing across nodes

The app key is a node's own key: it seals that node's private key and
authenticates the operator's tools to that node's daemon. The cluster's key is
the master key, and none of the three things that pass between nodes rests on
the app key.

- **The join proof** is possession of the offered key - a signature over the
  challenge transcript - plus the operator's approval of its fingerprint. A
  returning approved node adds a proof under the current master key. The 1.19.0
  release notes say it in one line: the app key is not part of the proof.
- **The approval** is signed under a key derived from the master key, as
  chapter 01 described.
- **The certificate bundle** a joining node receives is taken only when its CA
  matches a CA fingerprint the operator gave the node at install, or chains to
  it through a rotation's cross-signature. Nothing in the bundle is under the
  app key.
- **A link's answer** is the upper cluster's countersignature, checked against
  the upper's root that the lower pinned when the link was set up.

What stays under the app key is local: `node.key` at rest, the daemon's check of
the operator's calls, and a small set of key material that configuration names.
That an app key once given cannot be recalled is chapter 15's subject. In this
chapter it matters only as the reason the values are not kept under it. The
three replacements are **shipped** in 1.19.0. The operator's call check is
**shipped** too, with no public check of the daemon's side: `34_skv_store.sh`
K8 runs the command-line tool without the app key and asserts only that the
tool refuses a put before anything is sent.

*Example: `ex/p3/02-app-key-per-node/`.*

## The app key's own root: a key file, or a passphrase

The top link comes from one of two places. A key file holds 32 random bytes,
which are the app key as they stand. A passphrase sits in the service's
environment, and the app key is derived from it. Either reaches the node
outside the cluster, by whoever installs it, and the cluster never sends either
one anywhere. Once read, `ytserv` removes the passphrase from the environment of
every child process it starts and, holding an app key, makes itself
non-dumpable.

Under it, `node.key` is sealed as PKCS#8 with a passphrase made from the app
key, and a plain key file found once an app key is given is sealed in place. A
key file that does not open - another app key, none for an encrypted file, not a
P-256 key at all - is never replaced, because replacing it would mint a new
identity behind the operator's back. The node logs it, `yt_info` says why, and
the node runs without a key until someone fixes it. A wiped `fs_dir` is
different: it means a new key, and so a new fingerprint to approve.

The published advice is the 1.21.7 release notes': a passphrase should be
random and 32 characters or more, or the key file should be used instead. This
part assumes the key file. Where a key is derived from the passphrase for a
check another process makes - the store member of the next section - the
derivation is PBKDF2-HMAC-SHA256 at 600,000 rounds. **Shipped**; the stripping
and the non-dumpable process are 1.19.0's, the advice and the stretched
derivation 1.21.7's.

## The master key is wrapped for `ytproxy` as it is for a node

Who holds the master key is the chain's real boundary, and the list is longer
than the roster. Since yt-cluster 1.21.7 and `ytproxy` 0.3.0 it holds every
approved node and every approved `ytproxy`. The proxy needs store secrets of its
own - chapter 13's column keys among them - and it holds them the way a node
does.

- **Its own key pair**, P-256, the private key in a key file of the proxy's own
  format, sealed with the cluster's secret: the passphrase, or the app key file.
- **Enrollment through etcd**: the proxy writes its request into its node's
  etcd and the leader answers there. A request under a node's own uuid is
  refused, and one that does not show the cluster's secret is deleted
  unanswered. The proof of that secret is the stretched derivation of the
  previous section, which the leader computes the same way.
- **Approval as a node**: the operator runs `yt_approve` on the leader after
  comparing the fingerprint, exactly as for a joining box.
- **A wrap of every version**, written as for any approved node.
- **Its own reads**: the proxy takes its wrap and the envelopes from the etcd
  mirror under `/secret/` on its node and opens them with its own code. Nothing
  opened travels, and the proxy calls nothing on a node; to the cluster it is an
  etcd client.
- **Retirement as a node**: `ytctl --skv-retire` deletes its wraps and its
  approval record and rotates, as for a box.

Two consequences follow, and the sources state the first. A proxy trusted as a
node opens every store secret, not only the ones it needs. And this is the one
path where a value derived from the operator's secret is checked by a process
other than the one holding it, so a store with a proxy member assumes that the
leader and the proxy were given the same secret. The membership is **shipped**,
stated in both release notes, with no public test aimed at it.

## What the loss of each link costs

"Cost" here is a consequence, not a price: no source puts a number on any of
it. Chapter 01's asset table says what each link opens in someone else's hands.
This section takes the other kind of loss, a link that is gone or wrong, from
the design's failure table.

| what is lost | what follows | the way back |
|---|---|---|
| the app key, on one node, lost or changed | that node's `node.key` does not open; it runs as a member without secrets, and says so at start | give it its app key again, or delete `node.key`, enroll and be approved again |
| `node.key`, on one node | that node holds no master key | enroll the new key and approve it |
| every approved node's `node.key` | the sealed rows are intact and nobody can open them | with the recovery key, the leader opens the recovery wrap and the others enroll and are wrapped for again; without it, a new genesis that discards the store, and every value put again |
| a wrap of the current version, on one node | it holds the older versions; a read of a newer envelope fails, naming the missing wrap | the leader rewrites missing wraps on its next pass |
| the master key, on the leader | values still read on the holders; puts, rotations and wraps refused with a reason; approvals still recorded | approve the leader, or move the leadership |
| the etcd mirror, damaged or empty | its consumers see nothing; the values are unaffected | rebuilt from the rows on the next configuration pass |
| every node restarted at once | each opens its own wraps from its own database and needs nothing from the network | none |

A master key version has no row of its own, because it has no copy outside the
wraps and the memory of its holders: it is lost only as the third row. Three
rows have public tests in `34_skv_store.sh`. K14 is the third: every node loses
its key, the leader recovers with the recovery key, the others enroll and are
approved, and every value reads again. K3 is the second in its plainest form: a
node that holds no wrap says that it does not hold the version, and why. K11 is
the fifth: it moves the leadership to a node that holds no key, which enrolls
with itself and, once approved, is wrapped for by a member that holds one. The
other rows are **shipped** behaviour as the design states it, not exercised by
a public script. The loss to a thief - a retired node, a stolen backup - is
chapter 01's and chapter 15's.

*Example: `ex/p3/02-lost-links/`.*

## What the chain does not protect against, stated

Chapter 01 drew the line: a node's PostgreSQL superuser and root are out of
scope, because `ytserv` runs as the `postgres` OS user. For the chain the
consequence is concrete. Every link above ends, on a running node, in the app
key in the daemon's environment and the master key in its memory, and both are
the daemon's own user's to read.

What the chain adds on the host is narrower than that, and real. The master key
is never on disk in plaintext, never in SQL, never in a log and never in the
etcd mirror in plaintext. `node.key` is mode 0600 in a directory of the daemon's
user. The daemon strips the app key from its children and, holding one, cannot
be dumped. Its unix socket answers its own OS user and root only. Together these
keep other OS users out. They do not keep out the user the daemon is. And the
chain says nothing about what the five roots beside it hold. **Asserted**, the
design's own statement of scope; the host measures are **shipped**.

## Fail at boot, not at first read: the canary

A chain that is broken should say so when the node starts, not when an
application first asks for a value. Each master key version has a canary: a row
holding an envelope of a fixed text, sealed under that version and named for
it. A node holding the wrong key for a version fails that version's canary,
and so knows before it serves anything.

A restart needs nothing from the network. The node reads `node.key`, opening it
with the app key when it is encrypted; opens every wrap addressed to it in its
own copy of the configuration table; checks each version's canary; and holds the
versions that pass. Then, by case:

| at boot | result |
|---|---|
| everything opens | the node holds its versions, and `yt_info` says which |
| a canary does not open | a startup error naming the version; the node runs as a member without secrets until fixed |
| `node.key` encrypted and no app key given | no master key, said at startup; a member without secrets |
| `node.key` missing | a new key pair, whose fingerprint is not the approved one: enroll and be approved again |
| the current version's wrap missing here | older versions only; a read of a newer envelope fails naming the missing wrap, until the leader rewrites it |

The canary also makes the worst case loud. Two version-1 master keys could only
exist through a bug that let two leaders each run genesis; on healing, half the
nodes would fail the other half's canary at apply and at boot, each naming the
version. That case is the design's reasoning, **asserted**.

The rest is **tested** in `34_skv_store.sh`: K3 has the canary `ok` after
genesis, K10 has the leader restarted holding version 1 again, by the canary,
at boot, and K1 and K3 have a node without the key saying truthfully that it
does not hold it, and why. A replaced `node.key` failing at boot with the
canary's message is in the design's test plan and in no script: **design**.

*Example: `ex/p3/02-genesis-and-canary/`.*

<figure>
<img src="/cap/img/p3-02-boot-canary.svg" alt="a restart in four steps from the node's own disk, beside what the node says when each link does not open">
<figcaption><b>Figure 3.02.4.</b>
The canary at boot: a node opens its key, its own wraps and each version's
canary from its own disk, holds what passes and says which; beside it, what it
says when a link does not open - a failed canary, a key it cannot open or has
lost, a missing wrap - with the one case a script tests and the one still in
design.
</figcaption>
</figure>

## Off unless configured, mandatory for a hierarchy

Chapter 01 gave the defaults, and chapter 05 owns the setting: with
`skv_secrets` off none of these links exists - no master key, no wraps, no rows.
What this chapter adds is where the chain stops between clusters.

Each cluster has its own master key, linked or not, and no master key crosses a
link. What crosses is trust in a CA. An upper cluster's CA countersigns a lower
cluster's CA once the lower is approved on the upper's leader; the lower pins
the upper's root when the link is set up; a lower is admitted by its approved CA
plus a challenge it may use once; a lower's rotation is signed again by
continuity, the previous approved key signing the new CA; neighbours approve
each other's CAs, and two lowers under one upper need no approval of each
other, its countersignature vouching for both. Because that trust is built from
the store's CA, a link is refused unless `skv_secrets` and `peer_tls` are on in
both clusters. A split
gives the new cluster a store of its own - its leader runs genesis and the
values are re-sealed under its key, the parent approving its CA - and a combine
carries the values into the target, where the target's value wins on a shared
name.

For a flat cluster, zones and shards the store stays optional: nothing in them
needs it, and their suites pass without it. A design in which the upper cluster
stores a lower cluster's sealed rows is recorded and **not built**; each
cluster keeps its own. The rest is **shipped** in 1.19.0, stated in its release
notes. The links are also **tested** in the nightly's `hier` suite: each of
three clusters makes its own master key, the links are set up and approved
with `ytctl`, a lower and then the upper rotate, and a plaintext peer call
across a link is refused. That a link is refused without the store and TLS,
and a split or a combine, are not in those scripts.

*Example: `ex/p3/02-linked-clusters/`.*

## Where the argument fails

**It is not a chain.** One of seven roots reaches the master key, and the
recovery key one more wrap of it. Five reach none and protect their own values
by file mode and the host's administration, as chapter 01 said. A reader who
hears "chain of protection" and pictures every secret in the product under the
master key pictures more than is built.

**The loss table is read, not run.** Recovery, a node without the key and a
leader without it have public tests. An app key lost on one node, a missing
wrap, a rebuilt mirror and a canary failing for a replaced key are the design's
statements.

**The cryptography's own tests are closed.** The bindings of the wrap and the
envelope, the canary, the proof transcript: all are unit tests in the closed
tree. The public evidence is end-to-end - no plaintext in a row, every value
readable after a recovery - and cannot show a binding failing.

**The holder set grew.** A proxy that is a store member opens every store
secret, not the subset it uses. That is the design's stated choice, and it
makes the proxy's host a holder of the whole store.

**The recovery key has no stated custody.** Its public half is given at genesis
and its private half is to be kept offline. No source says how it is generated,
what its file holds, or who keeps it apart from the app keys.

**Nothing is priced.** No source times a wrap, a genesis, the canary check at
boot or a re-seal pass, so this chapter adds no row to Appendix D.

## What follows

Chapter 03 takes the two keys this chapter only named, master and node: why
there are two, how a node gets the master key, and what a retired node loses.
Chapter 04 is admission and the cluster's own CA, which is how an approved
fingerprint and a certificate come to exist. Chapter 05 is the store itself on
the etcd key-value server, where a consumer reads an envelope and what its
binding refuses. Chapter 15 is rotation, revocation and the recovery key's
procedure, and the app key that does not rotate.

## Examples

Two are **verified**, lifted from the public scripts of the nightly's `hier`
suite, the fixture of three linked clusters, and each shows the lines the
nightly logged for them on the run read for chapter 19, trimmed where marked.
The other three are **illustrative**: their assertions are read from
`topology/34_skv_store.sh`, which the nightly does not yet run, so no run of
it was read and none of them shows output. None was run on the machine this
book was written on. `ex/README.md` defines the classes. The admission of a
key, and what a stolen backup or a retired node gets, are chapter 01's
examples and are not repeated here.

- `ex/p3/02-app-key-per-node/` - a fixture on which no two nodes share an app
  key, and each of three clusters still makes its master key, approves and
  wraps for every node, and hands every node its certificate. Nothing between
  nodes can be under a key the two ends do not share.
- `ex/p3/02-linked-clusters/` - the links set up from both ends with `ytctl`,
  a lower's CA approved on the upper's leader and countersigned, a lower and
  then the upper rotating their own master keys, and a plaintext call across a
  link refused. It also marks where the run is narrower than the release
  notes: the two neighbours it shows share an upper, and need no approval of
  each other.
- `ex/p3/02-versions-overlap/` - a rotation under reads on every node: the
  second rotation refused, no read failed, the old version retired. It marks
  what the script does not assert: the order of the steps, and a recovery wrap
  kept.
- `ex/p3/02-genesis-and-canary/` - genesis refused on a follower and made on
  the leader, the canary `ok`, a follower without its wrap saying so and why,
  and the leader holding its version again after a restart.
- `ex/p3/02-lost-links/` - the rows of the loss table with a public case: a
  node without its wrap, a leader without the master key that still records
  approvals and refuses a put with its reason, and every key lost and
  recovered.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/34_skv_store.sh` - K1 and K3 (a node without the key says so; the
  canary `ok` after genesis), K2 and K4 (genesis on the leader only, once), K5
  (a value refused where its version is not held), K6 (no plaintext in any
  configuration row), K8 (the command-line tool refusing a put without the app
  key), K10 (the canary at boot), K11 (enrollment, with the leadership moved to
  a node that holds no key), K12 (rotation with overlapping versions), K14
  (recovery). Not yet in the nightly, per `topology/README.md`.
- `hier/15_store.sh` - S1 to S6 (the store in each of three clusters, every
  node with an app key of its own; the links set up and approved with
  `ytctl`); `hier/80_skv_link_tls.sh` - H7 to H9 (a plaintext call across a
  link refused; a lower and the upper rotating). Both passed in the nightly of
  2026-12-04, run `20261204-080407`, suite `hier`.
- `release-notes/1.19.0.md` - the store, enrollment, rotation with an overlap,
  peer mTLS, linked clusters over TLS, approvals as SQL; under Changed, the join
  proof without the app key, links refused without the store and TLS, the app
  key removed from child processes.

Published release notes: `yt-cluster/release-notes/1.21.7.md` (`ytproxy` a
member of the secret store; the stretched derivation; the advice on a
passphrase) and `ytproxy/release-notes/0.3.0.md` (the proxy's key, enrollment
and reads from the mirror).

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/secrets.md` on the roots, the cluster's secrets and the proxy as a
store member; `yt-cluster/ytserv/skv-secrets.md` on the rules, the key
hierarchy and its versions, the crypto suite, genesis, the handoff, restart,
rotation, the comparison of the three keys (reworded for the current build),
failure and recovery, what is built, the app key's scope, recovery and the one
master key per cluster; `yt-cluster/ytserv/skv.md` on the node key and the
approval.

External: none.

To verify before publication: whether an installation gives every node the
same app key, since the design treats it as a node's own and the proxy's
enrollment checks a secret the leader and the proxy share; and that
`combined-config.md` gains rows for `skv_secrets` and `peer_tls`.

<!-- nav -->
*[&larr; 3.01 A threat model for a multi-writer cluster](01-a-threat-model-for-a-multi-writer-cluster.md) &middot; [up: Part 3](00-part.md) &middot; [3.03 Master key against node key &rarr;](03-master-key-against-node-key.md)*
<!-- /nav -->
