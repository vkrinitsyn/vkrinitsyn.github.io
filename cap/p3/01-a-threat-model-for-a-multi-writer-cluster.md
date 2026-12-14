---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "01"
order: 301
title: "A threat model for a multi-writer cluster"
permalink: /cap/3/01-a-threat-model-for-a-multi-writer-cluster/
---

# 01. A threat model for a multi-writer cluster

> Every node of this cluster accepts writes, so every node holds what opens the
> secrets: the sealed values replicate to all of them, the master key lives in
> the memory of every approved node, and each node keeps a private key of its
> own. This chapter says who the adversary is under that premise - nine of them,
> each with what it can and cannot do - what is protected, where each chain of
> protection is rooted, and what is out of scope: a node's own PostgreSQL
> superuser and root. The machinery is shipped and off by default, admission and
> the transport have public tests behind them, and the adversary analysis itself
> is reasoning read from the code, with no external audit behind it. The reader
> should finish able to say what a stolen backup, a retired node, a database
> role or a hostile network gets, and why.

## Every node writes, so every node holds the key material

In a single-primary deployment, write authority and the material that opens
secrets can sit on one box, and a standby holds a copy it does not use until it
is promoted. A cluster in which every node accepts writes cannot keep that
shape. Each node must be able to serve a write that needs a secret, so each node
must be able to open one.

The secret store makes the consequence concrete. A secret's value is sealed -
AES-256-GCM under the cluster master key - and kept as a row of the replicated
configuration table, so the sealed value is on every node, in the cluster WAL,
and in each node's etcd mirror. The master key exists in plaintext only in the
memory of approved nodes; on disk it is a set of wraps, one per approved node,
each made for that node's public key. Each node keeps its own P-256 private key,
`node.key`, under its `fs_dir`. **Shipped** in 1.19.0, and off by default.

So the reach of one compromised host is, for every value that host can open, the
whole cluster's. That is the design rather than an accident, and the rest of
this part is about bounding it. The sentence this chapter refuses is the obvious
one: "every node is a vault, so a stolen node is a stolen cluster". Half of it
holds - root on an approved node reaches every live secret. The other half is
wrong in the cases that come up in practice: a database backup, a physical copy
of the database, an ordinary database role, the network, and a node retired
before a value was written each get far less, and the sections below say how
much.

## Two threat models in one part: the box and the person

Part 3 carries two adversaries, and they are stopped in different places. The
first is a box or a wire: a host that should not hold the key, a node that held
it once, a copy of the data that left the building, a network between the nodes.
Its enforcement points are the `ytserv` leader, which sequences every write to
the store and every wrap, and the join gate, which admits a node only after an
operator approves its key. Chapters 02 to 05 and 15 are about it, and this
chapter's tables are about it alone.

The second is an authenticated person: someone with an account, a token and a
level, reading rows and columns through the cluster. Its enforcement point is
`ytproxy`, by design, with row-level security in the database as the alternative
chapter 11 weighs. Chapters 06 to 14 are about it. No source models that
adversary as a list of capabilities the way the store's design models the first,
so the split here rests on the plan's chapter mapping rather than on a written
threat model, and this chapter does not supply one.

<figure>
<img src="/cap/img/p3-01-two-adversaries.svg" alt="two panels: the box and the wire, stopped at the leader and the join gate; the authenticated person, stopped at the proxy">
<figcaption><b>Figure 3.01.1.</b>
The two adversaries of Part 3 and where each is stopped: a box or a wire at
the `ytserv` leader and the join gate, with a written can-and-cannot table
behind it; an authenticated person at `ytproxy` by design, with row-level
security as the alternative, and no written threat model at all.
</figcaption>
</figure>

## The one rule the rest of the part is checked against

Every chapter after this one can be checked against one rule, which the project
holds for every component it ships: no secret is stored in a database
unencrypted. It has three branches.

- A value needed back - a key, a password a program logs in with - is encrypted,
  and its key is held outside the database.
- A value only checked - a login password, a token - is hashed: argon2id for
  anything a person chose or anything drawn from few values, plain SHA-256 only
  for 32 random bytes.
- The name of a secret is not a secret. A setting that names the secret to use,
  and a server function's list of the secrets it may read, stay plain.

What gives the rule teeth is its definition of a database: every PostgreSQL and
SQLite table, the cluster's WAL, and etcd's key-value store. A password written
plain into a replicated setting breaks the rule even though nobody created a
table for it, and so does a value an etcd peer could read. The rule is the
project's own, **asserted**; where a component meets it, the chapter that owns
the component says so with its evidence.

## The assets, and what losing each one costs

Four things are worth protecting, and each lives somewhere different.

| asset | where it lives | what its loss opens |
|---|---|---|
| secret values | sealed rows of the replicated configuration table on every node; the cluster WAL; each node's etcd mirror | the downstream systems they open - a database, an object store, a bridge |
| the master key, every live version | the memory of approved nodes; on disk only as wraps, one per approved node | every value sealed under that version |
| a node's private key | `node.key` under `fs_dir`, mode 0600, encrypted with the app key when there is one | that node's identity, and every master key version wrapped for it |
| the app key | the operator's, given to each node out of band in an environment or key file; `ytserv`'s memory | that node's private key at rest, the material sealed under the app key, and the authority of the operator's commands to that node's daemon |

Two properties of the hierarchy follow from the table and matter before any
adversary is named. There is no chain: version n+1 of the master key is never
encrypted under version n, so a node holding an old version and every row of the
table still cannot derive the new one. And a node fails at boot rather than at
first read: each version has a canary, so a node holding the wrong key says so
when it starts. Both are **shipped**. The hierarchy itself is chapter 02's, and
the reason for two keys is chapter 03's.

## Seven roots, and every one of them is in an operator's hands

No chain of protection in this system ends in a service. Each ends out of band,
in something a person holds, and there are seven such roots rather than one.

| root | what it opens |
|---|---|
| the YT app key: 32 bytes, from a key file or derived from a passphrase | each node's private key at rest and the material sealed under it; through the private key, the master key and every store secret |
| the web UI's key file (`yui`) | the configuration row the UI and `ytctl` share, and the UI's sessions |
| the recovery key, optional and kept offline | one more wrap of each master key version, so an old backup can still be opened |
| `signon`'s environment | its OAuth client secrets, its mail and admin keys, and the keys its tokens are signed with |
| the environment and configuration file `etcds` starts with | its peer token and the passwords of its bridges |
| the lite node's CA key file | the lite node's certificates |
| `ytproxy`'s files | its backend passwords, the key it checks tokens with, its TLS keys |

Each is a file or an environment, protected by its mode and by whoever
administers the host. An operator who can read all seven on their hosts holds
everything, and no amount of cryptography inside the cluster changes that. What
the design does is make the store's chain need only the first root plus an
approval. The inventory is **shipped** behaviour, read from the code by the
project rather than exercised as a whole; chapters 02 and 03 walk the chains
these roots terminate.

<figure>
<img src="/cap/img/p3-01-seven-roots.svg" alt="seven roots held out of band, and the store's chain from the app key to the node key to the master key to the values">
<figcaption><b>Figure 3.01.2.</b>
Seven roots, each a file or an environment in an operator's hands, and the
one chain the secret store adds: the app key protects a node's private key, the
private key opens that node's wrap of the master key, an approval is what lets
the wrap be made, the recovery key adds one more, and the master key seals the
values.
</figcaption>
</figure>

## The adversaries, and what each one cannot do

The store's design states its adversaries as a table of what each can and cannot
do, and of what changes once `peer_tls` is required. The cannot column is the
actual claim of the design. It is reasoning read from the code and the design,
not the result of an adversarial exercise; where a row has a public test behind
it, the sections after this one name the test.

| adversary | can | cannot | once `peer_tls` is required |
|---|---|---|---|
| passive network observer | read every replicated row, the sealed envelopes, the wraps, public keys, secret names and join challenges | open an envelope or a wrap | reads nothing of the peer traffic |
| active network attacker | substitute the key in a join request; inject, replay or drop traffic that is not sealed | get the master key wrapped for its own key, if the operator compares fingerprints; forge an envelope; get a key it published elsewhere wrapped | cannot open a session as any node |
| a box with the package, not approved | ask to join; ask to enroll its key | be admitted at runtime; receive a wrap | the same |
| a retired node | read every value up to the last version it held, from its own database | read anything sealed after the rotation that excluded it | the same |
| a database role, not superuser | read the store's rows - ciphertext and names - and the approved fingerprints | open anything; write the store's rows on a follower; approve a join, move the leadership or repair a copy without `UPDATE` on `yt_config` | the same |
| a writer of server function code | read, inside the function, the secrets that function lists | read a secret its function does not list | the same |
| PostgreSQL superuser on a node | everything `ytserv`'s OS user can | - | the same |
| root on a node | everything | - | the same |
| a thief of a database backup | the ciphertext | open it: `fs_dir` and the app key are not in a database backup | the same |

Two rows rest on mechanisms the table does not show. The function writer is
bounded because `ytserv` strips the app key from the environment of every child
process it starts and, holding an app key, makes itself non-dumpable, while a
function reaches a secret only through `SECRET.get` for a name in its own list.
The list check is **tested** by `topology/36_skv_rppd.sh`: a function reads the
name it lists, is refused one it does not, and the plaintext lands in no table
(R2 to R4). The database role is bounded by a privilege the extension checks,
which section 12 has. The last column is the one the transport changes, and
section 11 says how far.

*Example: `ex/p3/01-function-secrets/`.*

## Out of scope, said plainly: root and the postgres user

The concession comes before the defences because the table's last rows depend on
it. A PostgreSQL superuser is the `postgres` OS user, and `ytserv` runs as that
user - its unit says `User=postgres`. Nothing in this design keeps a node's
secrets from its own superuser or from root: they can read `fs_dir`, the
daemon's memory and its environment, and the master key in that memory opens
every live value.

What the design does keep the secrets from is listed in the same breath: other
OS users on the host, ordinary database roles, the network, unapproved nodes,
retired nodes and stolen backups. That is a real boundary, and it is the one the
rest of this part defends.

One assumption sits under it and no source states it: single tenancy. Putting
the superuser and root out of scope is reasonable on a node one team
administers, running nothing else under the `postgres` account. On a host shared
with another tenant's administrators, the boundary above is not the one that
matters, and nothing in this part argues that case. The assumption is
**derived** here, and a deployment onto shared hosts should treat its threat
model as unwritten.

## A stolen backup is ciphertext, and a search is how that is checked

The backup thief is the one adversary with a cheap mechanical test, because the
claim is about bytes. A database dump or a physical copy of the database carries
the configuration table, so it carries the sealed envelopes, the wraps and the
names - and not `fs_dir`, where the node keys are, and not the app key, which is
in the operator's files. With no node key there is no master key, and with no
master key the envelopes are noise. An envelope is also bound to its place: its
authenticated data names the cluster, the secret, the key version and the row's
position in the cluster's history, so a value copied to another name or another
cluster does not open. **Shipped**.

The one holder for whom a stolen backup is not noise is the holder of the
recovery key, by intent: it opens one more wrap of each version, and the
recovery wrap of a retired version may be kept so that an old backup can still
be opened. Keeping that key offline is the operator's half of the claim.
Recovery with it is **tested** in `topology/34_skv_store.sh` K14, every node's
key deleted and every value read again.

What is checked publicly is narrower than the claim, and the difference matters.
The same script puts a value, searches the configuration table of every node for
the plaintext - in values and in names - and asserts no match, and that the row
which reached a follower is ciphertext (K6). It asserts that `yt_info('X')`
lists a secret's name and version and never its value, and that a removal
reaches every node (K7). And it asserts that the etcd mirror under `/secret/` is
refused to a remote caller, for a get and for a range over everything (K9).
**Tested**, by a script in the public suite that is not yet in the nightly.

The stronger check - a search of the raw bytes of the table, the cluster WAL
files and an etcd snapshot for the plaintext - is written into the design's test
plan and into no script. That is **design**. So the backup row holds by
construction everywhere, is tested on the table's rows, and is not tested at the
byte level for the cluster WAL or the etcd snapshot.

*Example: `ex/p3/01-backup-is-ciphertext/`.*

## A retired node keeps what it has already read

Revocation is asymmetric, and the design states the asymmetry rather than
leaving it to be found. `ytctl --skv-retire <uuid>` deletes the node's approval
record, its public key, its wraps and its certificates, lists its key as
revoked, and rotates the master key, in one transaction. The new version is
wrapped for nobody it excluded, so nothing sealed afterwards opens on the
retired node. The converse is printed by the command itself: the node still
opens every envelope it already has, of every version it held. Rotating the
master key protects values written later; protecting the old ones means changing
the values - the database password, the API token.

Both halves are **tested** by `topology/34_skv_store.sh` K13: the retired node
holds no new version and reads nothing re-sealed, the converse is printed, and
once approved again the node holds the new version. The public sentence that the
master key is "revoked with a retired node" is true in exactly this sense and no
stronger.

The same asymmetry is why a master key exists beside the app key at all. The app
key reaches a box out of band and cannot be taken back in-band: a retired box
keeps whatever it was given. A master key version can be retired in-band, and
the next one is not wrapped for that box. Keeping the store's values under the
rotatable key also means that a leaked app key together with a stolen database
backup opens nothing. The reasoning is the design's, **asserted**; chapter 03
has the two keys and chapter 15 the procedures.

*Example: `ex/p3/01-retired-node/`.*

## Admission is the boundary, and an approval is one comparison

A node gets the master key only by being admitted, and admission comes down to
one act a person performs: comparing a fingerprint. A joining node offers its
public key. The leader records a pending entry - a single-use challenge, an
expiry, and the key's fingerprint, `SHA256:` over its SubjectPublicKeyInfo - and
holds the node out of the quorum, sending it no history, until the entry is
approved. The operator reads the fingerprint on the leader and compares it, out
of band, with the one the joining box prints for itself through the
command-line tool.

The approval is SQL on the leader, `select yt_approve('<uuid>')`, or the
command-line tool's approve command, which shows the uuid, the fingerprint and
the expiry, asks, and runs the same SQL; given `--fingerprint`, it refuses when
the pending entry names another key. The leader signs the approval - a MAC over
the challenge, the expiry, the uuid and the fingerprint, under a key derived
from the master key that never leaves memory - and a trigger hands the written
value back to the leader, which checks it against its live entry and arms the
entry, or refuses the write. **Shipped** in 1.19.0.

What the comparison buys is four things:

- **key substitution in flight**: an attacker who replaces the offered key
  changes the fingerprint, and the comparison fails;
- **a forged approval**: a hand-written approval admits nothing, because the
  arming is the leader's check of its own signature over its own entry, not the
  row;
- **a stale approval**: the challenge is single-use and expires, and an expired
  entry is swept;
- **a wrap for an unapproved key**: the master key is wrapped only for a key
  whose fingerprint was approved, taken from the leader's record of the approved
  request and never from anything a peer published.

The first three are **tested** by the public join test, which opens with a
negative control - with the gate on, a runtime join is refused, before anything
else is believed - and goes on to the challenge staying stable across retries,
the trigger refusing an approval nobody armed, a hand-written approval admitting
nothing, and the SQL approval admitting the node and recording its fingerprint.
It runs in the nightly. The expiry of a stale approval is **shipped**; the test
writes a pending entry for the sweep but does not time it. The fourth is
**shipped**: a rule of the leader's wrap planning, with no public test aimed at
it.

What the comparison does not buy is three things. An operator who approves
without comparing has given trust on first use, and should call it that. Whoever
may write the configuration table on the leader over a local connection may
approve - one operator's approval is enough, and dual control is not part of the
design. And an approval says nothing about the data plane, which stays plaintext
until `peer_tls` is required.

*Example: `ex/p3/01-admission/`.*

<figure>
<img src="/cap/img/p3-01-admission.svg" alt="a joining node, the leader and the operator: a pending entry, a fingerprint compared out of band, a signed approval, a wrap">
<figcaption><b>Figure 3.01.3.</b>
Admission as one comparison: the joiner offers a key, the leader holds it
pending under a fingerprint, the operator compares that fingerprint with the
one the box prints for itself, and the leader arms only an approval it signed -
with what the comparison buys, tested and shipped, beside what it does not.
</figcaption>
</figure>

## Possession is not identity: what mutual TLS closed, and what it left

A proof over a challenge shows that someone holds a key. It does not show that
the someone is at the other end of this connection. Over a plaintext peer
transport, that gap lets a party on the path be taken for a node it is not; it
learns no master key that way, because none is sent, but it holds a member's
seat until the cluster notices. The join test states this in its own header as a
known limitation. Only binding the proof to the channel closes it, and that is
what `peer_tls` is for.

`peer_tls` is **shipped** in 1.19.0, off by default. The cluster runs its own
certificate authority, one per master key version, with the CA's key sealed
under that version, and each approved node gets a certificate naming its uuid.
One peer port carries both protocols - the listener tells a TLS hello from
plaintext. TLS is 1.3, both ends are verified against this cluster's live CAs
only, revoked keys are refused, and the dialled uuid is checked. Once every
member has reported a certificate, the leader marks TLS required, and from then
on plaintext peer calls are refused, except the doors a node without a
certificate needs to get one: the join request, enrollment and an anonymous
ping. A stranger is refused at the handshake, and the etcd server's notion of a
peer becomes an authenticated one.

`topology/35_skv_mtls.sh` covers it, M1 to M8: the CA and a certificate per
node; TLS required once every member has one; a peer answering a TLS hello with
its own certificate and refusing a client without one; a plaintext peer call
refused while the doors stay open; writes replicating over TLS; a cold start of
the whole cluster with TLS required; and a master key rotation under load that
falls back between two certificate versions with no failed read or write.
**Tested**, by a public script that is not yet in the nightly.

Two qualifications travel with it. A relay cannot open a session as a node
without that node's private key, because the session itself needs the key. The
further step - carrying the TLS channel's exporter inside the proof transcript,
so that a proof made on one connection does not verify on another - is **not
built**. And a closed transport does not close an approval given without
comparing fingerprints, a compromised approved node, or the operator's own
access used on the leader's host.

## Who may change the cluster from inside a node

The database-role adversary gets a section of its own because its answer is a
privilege, not a password. `yt_info` is the extension's window onto the daemon,
and most of what it answers is reading. The commands that change the cluster
through it - signing a join's approval, arming it, moving the leadership,
repairing a copy - require `UPDATE` on `yt_config`, the privilege that already
guards the roster and every cluster setting. A role without it is refused, and
the same role can still read. `topology/34b_doors.sh` asserts both, D1 to D3,
and passes in the nightly: **tested**.

Below the database, `ytserv`'s unix socket answers its own OS user and root
only, decided by the connecting peer's credentials. That check is `ytserv`'s own
unit test rather than a topology script, because the test image has no second OS
login to probe it from: **shipped**, with no public check. Together the two make
the boundary of the out-of-scope section concrete: an ordinary database role or
another local user can read, and can change nothing that admits a node or moves
a key.

*Example: `ex/p3/01-doors/`.*

## The default configuration has none of this

The status statement this whole part is read against is a default, and it is the
one most easily got wrong. The join gate, the store and the transport are each
off unless configured: `skv`, `skv_secrets` and `peer_tls` are all `false`. With
`skv_secrets` off nothing of the store runs, no key is generated and no row is
written. The person-side enforcement starts off too: Schema Guard's security
mode defaults to off, so a deploy installs no row-level policy and registers
nothing for the proxy's rewrite unless it is told to.

Under that sits a further default. A node with no security configured has no app
key at all, and then its private key sits plain on disk, by design: there is
nothing to encrypt it with. The store does not run that way - no app key, no
master key - so such a cluster has no store for the key to protect.

So the threat model has two configurations, and the adversary table describes
only one of them. In the default, the transport is plaintext, every replicated
row is readable on the wire, and there is no store to hold a secret in. One
exception is enforced rather than defaulted: a link between clusters - an upper
and a lower, or two neighbours - is refused unless `skv_secrets` and `peer_tls`
are on in both. The defaults are **shipped** and stated in 1.19.0's release
notes; the link rule is **shipped**, in the code.

## Where the argument fails

**Nobody outside has attacked it.** There is no external audit and no
penetration test anywhere in the estate. Every cannot in the adversary table is
reasoning from the code and the design, not tested. Part 1 could cite a public
defect record of its own; for security there is no public record to cite.

**The thesis asks about writes, and the model answers about keys.** The design's
threat model is about key material and secrets. No source models an adversary
who abuses the multi-writer write path itself: the majority vote that repairs a
divergent copy, writes to rows a node does not hold, the arbiter. Part 1
examines those for failure, not for an adversary. A compromised approved node is
named as something the transport does not close, and then not analysed: what it
could do to rows, to the roster, to a cluster transaction or to a term is
written nowhere. In a chapter about a cluster where every node writes, that is
the largest hole.

**Availability has no security treatment.** Denial of service appears in one
clause, among the things a plaintext transport leaves open, and nowhere else.

**One person approves.** Dual control for a node's approval was considered and
not adopted. The approval needs the configuration table's privilege on the
leader and one operator's comparison, and the single-operator case is not
analysed beyond that.

**Nothing is priced.** No throughput or latency figure exists for a cluster
running with `skv_secrets` or `peer_tls` on, so the book's habit of printing
what a setting costs has nothing to print in this part.

**The coverage is narrower than the design's test plan.** The dedicated suite
the design specifies does not exist. Coverage lives in the topology fixture's
scripts, and of those the join and privilege checks run in the nightly while the
store, the transport and the function-secret scripts do not yet.

**No method is named.** The chapter uses the project's own shape - assets,
adversaries with can and cannot, an out-of-scope paragraph - and no named method
such as an attack tree; the sources name none.

## The aim the rest of the part is held to

Besides the one rule above, the part is held to one aim: configuration stays
simple, and nothing is given up in flexibility for it. Each protection in the
chapters that follow is switched on by one row of the configuration table or
declared by one key in the schema file Part 2 deploys, and stays off until it
is: the join gate and the transport (04), the store (05), a table's department
and levels (12), an encrypted column (13).

Where a framework already exists, the part uses it and extends it rather than
replacing it. A person signs in over OAuth2, OIDC or SAML (06 to 08); LABAC may
answer through an OPA policy server (09); rows are filtered by PostgreSQL's own
row-level security, generated from the same declaration as the proxy's rewrite
(11, 12); a secret is read through the etcd key-value API (05); a node proves
itself with an X.509 certificate over mutual TLS (04).

The third part of the aim is the rewrite. `ytproxy` rewrites each statement a
person sends before any node sees it, so an ad-hoc query - typed in `psql` or
sent by any client - is filtered by the same predicate as an application's
prepared one (11, 14). The same rewrite is the guardrail designed for a
statement a language model writes over the cluster's tables: the statement runs
as the person who asked, with the same predicate added and its tables limited to
the ones that person reaches. The guardrail is **design**, and chapter 14 says
what it adds.

<figure>
<img src="/cap/img/p3-01-the-aim.svg" alt="three columns: one row or one key per protection; existing frameworks used and extended; one rewrite for every statement">
<figcaption><b>Figure 3.01.4.</b>
The aim the part is held to: each protection one configuration row or one
schema key and off until set; existing frameworks used and extended rather
than replaced; and one rewrite in `ytproxy` for every statement a person sends,
with the language model's guardrail still design.
</figcaption>
</figure>

## What follows

Chapter 02 walks the chain of protection link by link, from the roots above to
the values; 03 says why there are two keys, master and node, and what a retired
node loses; 04 is admission and the cluster's own CA, the mechanics under the
admission and transport sections here; 05 is where a secret actually lives, the
store on the etcd key-value server; 15 is rotation, revocation and recovery.
Then the other adversary, where the aim above is most visible. Chapters 06 to 08
are identity, machine accounts and single sign-on; 09 to 14 are LABAC, its
mapping from roles, the three places enforcement can live, levels declared in
the schema, column encryption, and filtering in the proxy; 16 to 18 are
approvals as a flow, notifications and audit. Chapter 19 is the end-to-end check
that the two halves are wired together.

## Examples

Two are **verified**, lifted from public topology scripts that run in the
nightly's third topology part, and each shows the lines the nightly logged for
them on the run read for chapter 19, trimmed where marked. The other three are
**illustrative**: their assertions are read from public scripts of the same
suite that the nightly does not yet run, so no run of them was read and none of
them shows output. None was run on the machine this book was written on, which
has no cluster and no container runtime. `ex/README.md` defines the classes.

- `ex/p3/01-admission/` - the join gate from the negative control on: a
  runtime joiner refused, its pending entry naming the offered key, an unarmed
  and a hand-written approval admitting nothing, and the SQL approval recording
  the fingerprint the operator was shown. It also marks where the script is
  narrower than this chapter: the sweep of an expired entry is not timed there.
- `ex/p3/01-doors/` - an ordinary role refused the four commands that change
  the cluster through `yt_info`, still reading, and let past the same check once
  granted the privilege, which is the control that makes the refusal mean
  something.
- `ex/p3/01-backup-is-ciphertext/` - the searches behind the backup row: the
  plaintext in no configuration row on any node, names and versions listed
  without values, the etcd mirror refused to another node, and recovery with
  the recovery key - and the byte-level search that no script carries.
- `ex/p3/01-retired-node/` - retirement in both halves: nothing sealed
  afterwards opens on the retired node, and the command prints the converse.
- `ex/p3/01-function-secrets/` - a server function reading the one secret it
  lists, refused another, with the plaintext in no table afterwards.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm Noncommercial):

- `topology/34_skv_store.sh` - K6 and K7 (no plaintext in any configuration row
  on any node; `yt_info('X')` names and versions, never values), K9 (the etcd
  mirror refused to a remote caller), K13 (retirement and its converse), K14
  (recovery with the recovery key). Not yet in the nightly, per the suite's own
  index.
- `topology/35_skv_mtls.sh` - M1 to M8, mutual TLS, a cold start with TLS
  required, a rotation under load. Not yet in the nightly.
- `topology/36_skv_rppd.sh` - R2 to R4, a server function's secrets limited to
  the names it lists. Not yet in the nightly.
- the public join test - the join gate and the SQL approval;
  `topology/34b_doors.sh` - D1 to D3, the privilege on `yt_config`. Both passed
  in the nightly of 2026-12-04, run `20261204-080407`, suite `topology-3`.
- `release-notes/1.19.0.md`, published 2026-10-20 - the secret store and peer
  mTLS, each off by default; approvals as SQL.

Also public: `schema_guard/src/security.rs` (MIT) for the security mode's
default, and `yt/pillars.md` pillar 23, the public sentence this chapter
qualifies.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/ytserv/skv-secrets.md` §§Threat model, The rules, Key hierarchy,
What a node holds, Paused, retired, re-admitted, Built and Not built yet;
`yt-cluster/ytserv/skv.md` §§The leader, Approval; `yt-cluster/secrets.md` §§The
rule, Roots; `yt-cluster/topology.md` on the unconfigured path;
`yt-cluster/arch1_22.md` §6 for the person-side enforcement point.

External: none. No standard or named threat-modelling method is cited, because
the sources cite none for this chapter.

To verify before publication: whether single tenancy is the intended deployment
assumption; whether the proof transcript's TLS exporter is still planned; and
that `combined-config.md` gains rows for `skv_secrets` and `peer_tls`, which it
does not carry today.

<!-- nav -->
*[up: Part 3](00-part.md) &middot; [3.02 The chain of protection &rarr;](02-the-chain-of-protection.md)*
<!-- /nav -->
