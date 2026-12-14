---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "05"
order: 305
title: "SecretKV on the etcd KV"
permalink: /cap/3/05-secretkv-on-the-etcd-kv/
---

# 05. SecretKV on the etcd KV

> Chapters 01 to 04 built the keys and the admission; this one says where a
> secret actually lives and who gets its plaintext. It starts by correcting its
> own title. The store is a set of rows in the replicated configuration table,
> written by the leader alone, and the etcd key-value server holds only a
> per-node, read-only mirror of those rows under `/secret/`, answered to local
> callers. "Readable only on approved nodes" is a property of the wraps, not of
> the mirror, and who may read a value is decided by the path the value takes,
> because a loopback connection names no caller. There is no separate vault to
> deploy, and no vault's feature set either: no access list over the namespace,
> no remote read, no value that expires by itself. The store, its consumers and
> the rotation of a value are shipped and off by default; the end-to-end checks
> are public scripts not yet in the nightly, and nothing here is measured. This
> is the part's aim at its plainest: a secret is turned on by configuration, and
> read through the etcd key-value API a consumer already speaks. The reader
> should finish able to say where each copy of a secret is, in what form, and
> which paths hand out its plaintext.

## "SecretKV" names a mirror; the store is a config table

The name suggests a vault built on etcd. What is built is the other way round.
A secret is a row of the replicated configuration table, `yt_config`, written
only by the `ytserv` leader as a cluster transaction and carried to every node
by the cluster's own commit. The etcd server each node embeds holds a mirror of
those rows under `/secret/`, which each node writes from its own copy of the
table. Nothing in etcd is authoritative, and losing it loses nothing.

Chapter 03 gave the reason in one sentence, as the channel the wraps travel
by. The full reason is the difference between the two stores, and `etcds`'
own documentation states its side of it.

| | the configuration table | `etcds` |
|---|---|---|
| who writes | the leader alone, as cluster transactions | any node: a put is applied where it is taken and sent to every peer |
| agreement | a quorum commit | none: the last write a node receives wins |
| durability | survives a restart of every node | memory only: a cluster that stops entirely starts empty |
| a node starting | catches up the committed rows | loads the keys of the first peer that answers |
| a copy that diverged | repaired against the majority | - |
| a link between clusters | never sent across it | - |

`etcds` does its own jobs - discovery, configuration, queues - on those terms.
They are the wrong terms for the one durable copy of a key: a broadcast store
cannot make two requests publish one version, and a memory-only store loses
everything in a restart of the whole cluster. The configuration table already
has the single writer, the quorum, the durability and the repair, so the store
uses them and adds no protocol of its own. **Shipped** in 1.19.0.

The nightly's etcd script shows the broadcast side from outside, with an
ordinary etcd client and the store off: a key put on one node reads on
another, and a node late for one put gets the next. **Tested**. The last write
winning, the memory-only keys and a starting node loading a peer's keys have
no case there, and stay **shipped**.

The store is the catalog's. Its rows live in the configuration table of the
database `ytserv` starts with, and nowhere else: a users database may not hold
one. A store row written there is refused on the node it is written on, one
that arrives anyway is recorded and not applied, and one found at load is
counted as ignored. The approval records of chapter 04 are the catalog's for
the same reason. **Shipped**.

*Example: `ex/p3/05-etcd-kv-surface/`.*

<figure>
<img src="/cap/img/p3-05-mirror.svg" alt="the store as rows of the configuration table, written by the leader alone and committed to every node, and each node's etcd holding a local, read-only mirror of those rows under /secret/ beside the ordinary broadcast keys">
<figcaption><b>Figure 3.05.1.</b>
SecretKV names a mirror: the leader alone writes a store row, a quorum commit
carries it to every node's `yt_config`, and each node writes its own mirror
under `/secret/` from its own rows - local, local only, read only - while
ordinary etcd keys are broadcast; below, what the KV adds and what a vault
would.
</figcaption>
</figure>

## Row kinds, and the one that never leaves the database

The store's rows share one module of the table and are told apart by name. A
secret's row is named for the secret; every other row's name starts with `@`,
and a secret's name may not, so the two never collide. A secret's name is 1 to
200 characters of letters, digits and `_ . : / -`.

- **A secret**: its envelope, under the secret's own name.
- **The current version**: the number new writes seal under, committed in the
  same transaction as that version's wraps.
- **A canary per version**: an envelope of a fixed text, chapter 02's check at
  boot.
- **A kept public key per approved node**: written by the leader from the
  approved request, the bytes chapter 03 wraps for.
- **A wrap per version per holder**, and, when a recovery key was given, a
  recovery wrap per version and the recovery key's public half.
- **The transport's rows**, with `peer_tls`: each version's CA certificate and
  its key sealed as an envelope, a certificate per node, and the revoked keys -
  chapter 04's.
- **The genesis record**: which leader made version 1, in which term and when,
  kept for the check that two leaders never both ran genesis.

Every row but the genesis record is mirrored under `/secret/`, the secrets
under one branch and the store's own rows under another. The genesis record
stays in the table. So do the approval records, which sit in another module.

`topology/34_skv_store.sh` K3 asserts the rows genesis writes - the version, a
canary, the genesis record, the leader's wrap and approval - and that every node
holds the same rows. K9 asserts that the leader's mirror holds exactly one key
per row but the genesis record. **Tested**, by a public script not yet in the
nightly.

## The envelope, and the four substitutions its AAD refuses

Chapter 02 compared the two sealed formats and left this one's binding here.
An envelope is a format byte, the key version as four bytes, a 12-byte random
nonce, the ciphertext and the GCM tag, kept base64 in the row. The cipher is
AES-256-GCM under the master key version the envelope names. The version is in
clear because a node needs it to pick the key and a rotation needs it to find
what is left to re-seal.

The authenticated data is not stored. It is a domain label naming the format,
the cluster's uuid, the secret's name, the key version, and the row's position
in the cluster's history - its term and sequence. The opener rebuilds it from
where it found the envelope, so an envelope moved anywhere else fails its tag.
That refuses four substitutions:

- **another name**: an envelope copied under another secret's name does not
  open, so one value cannot be passed off as another;
- **another cluster**: an envelope carried to another cluster does not open
  there;
- **another version**: the clear version field cannot be changed to send the
  opener to another key;
- **another position**: an envelope written back into the history at another
  place - an old value restored over a newer one - does not open.

Two refusals come before any decryption: a truncated envelope and an unknown
format byte are rejected by their structure. The second format holds the state
of a value's rotation, section 11's, as one payload sealed whole under a domain
label of its own; finishing the rotation writes the plain first format back. A
master key rotation re-seals every envelope with a new nonce and its new
position, and keeps a rotation's payload a payload.

All of it is **shipped**. As chapter 02 said of the binding cases, each one is
a unit test in the closed tree; the public check is end to end and coarser.
That the opener rebuilds the data from the envelope's place is **derived** from
the format: the data is not in the envelope, so it can come from nowhere else.

*Example: `ex/p3/05-envelope-binding/`.*

<figure>
<img src="/cap/img/p3-05-envelope.svg" alt="the envelope's bytes - format, key version, nonce, ciphertext, tag - above the authenticated data the opener rebuilds from the envelope's place, and the four substitutions that data refuses">
<figcaption><b>Figure 3.05.2.</b>
The envelope and its binding: a format byte and the key version in clear, a
random nonce, the ciphertext and the tag; the authenticated data - label,
cluster, name, version, term and sequence - is not stored but rebuilt from
where the envelope is found, so another name, cluster, version or position
fails the tag, and a truncated envelope or an unknown format never reaches the
cipher.
</figcaption>
</figure>

## "Readable only on approved nodes" is the wrap, not the mirror

The plan's sentence for this chapter says a secret is readable only on
approved nodes. The mirror is not what makes that true. Every node's mirror
holds the same ciphertext a database backup holds: every envelope, the wraps of
every holder, the public keys. What makes a value readable on a node is a wrap
its own key opens, and chapter 03 has how a wrap comes to exist: only for a key
the leader recorded as approved, its bytes taken from the leader's record of
the request the operator approved.

So the sentence holds in a precise sense. A node reads a value when it holds a
wrap of the value's version, which it has when an operator approved its key and
the version was not published after the node was retired. A member without a
wrap holds the same rows and the same mirror as every other node and reads
nothing; asked, it says it does not hold the version, and why. K3 asserts that
answer on a follower after genesis and K5 a read refused there, while the
leader reads. **Tested**.

The mirror is therefore an interface to ciphertext. Of the consumers in section
7, one opens envelopes from it, the proxy of section 9; every other one gets
its plaintext from `ytserv`'s memory and does not touch the mirror. That
reading is **derived** from the consumers the sources list; no source names
another reader of the mirror.

## `/secret/` is local, read-only, and never broadcast

With the store on, `ytserv` gives its embedded etcd three rules for the same
prefix at once.

- **Local**: a write under `/secret/` is not sent to the peers. Each node's
  mirror is its own, written from its own rows.
- **Local only**: the prefix is answered only to a caller on the node itself,
  in the same process or over loopback.
- **Read only**: every client write under it is refused. `ytserv` alone writes
  it, through the embedder's own calls.

What the three buy is stated in the 1.19.0 release notes: the prefix stays
local, remote callers cannot range, watch, snapshot or hash it, and clients
cannot write it. Nothing under `/secret/` crosses the KV plane, so the mirror
adds nothing to what the peer traffic carries, which without `peer_tls` is
plaintext. A remote caller reading the whole key space gets every other key
and none of these. A local process cannot change what a node's own consumers
read there.

The mirror is derived, and losing it costs nothing. `etcds` keeps its keys in
memory, so after it restarts the mirror is empty, and `ytserv` writes it again
from the rows. A damaged or empty mirror means its consumers see nothing while
the values are untouched, and it is rewritten on the next pass over the
configuration; a key the node failed to write is logged and written again at
the next tick. After a restart of every node, each one opens its own wraps from
its own database and needs nothing from the network, as chapter 02's loss table
has it. A node that serves etcd also listens on the loopback, at the same port,
which is where a local consumer reads the mirror. **Shipped**; the rewrite
and the loopback listener are stated in 1.21.10's release notes.

K9 puts a value and asserts three things: the leader's mirror holds one key per
row but the genesis record; a remote get of the value's key is refused; and a
remote range over everything returns no key under `/secret/`. **Tested**. The
script says plainly what it does not show: in the fixture a node reaches its
own etcd only over its own network address, so "local" there means in-process,
and the mirror is counted from `ytserv`'s side rather than read over loopback.
Watch, snapshot and hash are refused by the same rule and have no public script
aimed at them, and neither has a client's write: **shipped**.

## Where the plaintext is, place by place

The design keeps one table of where the store's material rests, and it reads
the same way for every place but two.

| place | holds | plaintext |
|---|---|---|
| the configuration table, every node | envelopes, wraps, public keys, canaries, names | the names |
| the cluster WAL in `fs_dir` | the same rows, as committed | the names |
| the etcd mirror, every node | the same rows but the genesis record | the names |
| a database backup or physical copy | the table's rows | the names |
| `node.key` under `fs_dir` | the node's private key | no: sealed under the app key when there is one |
| `ytserv`'s memory | the live master key versions; a value while it is used | yes |
| a file the operator asks for | one value | yes, in a file of mode 0600 |

The names are the rule's third branch from chapter 01: a secret's name is not a
secret, and it is plain everywhere the rows are, on the wire too while the peer
transport is. A name should therefore say nothing a reader of the table should
not learn. That advice is **derived**.

In memory, a master key version sits in a buffer zeroed when it is released,
and a `ytserv` holding an app key cannot be dumped, as chapter 02 said. The
plaintext in memory is the price of every node being able to serve a write that
needs a secret, which is chapter 01's premise.

Three public checks search for the plaintext where it must not be. K6 searches
the configuration table on every node, values and names, and finds the value
in none, and the row that reached a follower is ciphertext. The public
function-secret script puts the value through a server function and finds it
in no table - not the function's output table, not the function log, not the
configuration table. The public bridge script finds the broker's password in
no configuration row and in no node's log, plain or URL-encoded. **Tested**; the
bridge script is run by hand on the build that carries the bridge, and this
chapter cites no run of it. The search of the raw bytes of the cluster WAL and
an etcd snapshot is chapter 01's **design** item and is still unwritten.

<figure>
<img src="/cap/img/p3-05-places.svg" alt="where each copy of a secret is: the configuration table, the cluster WAL, the etcd mirror and a backup holding ciphertext and plain names, node.key sealed under the app key, and plaintext only in ytserv's memory and the operator's 0600 file">
<figcaption><b>Figure 3.05.3.</b>
Where each copy is, and in what form: every place the rows are - the table,
the cluster WAL, the mirror, a backup - holds ciphertext and plain names;
`node.key` is sealed under the app key; plaintext is in `ytserv`'s memory and
in a file the operator asks for, and the public checks search the rows, the
function's tables and the bridge's logs for it.
</figcaption>
</figure>

## Authorization is the path a value takes, because loopback is not identity

A loopback connection carries no caller identity: every process on the host
looks the same to a server bound there. `etcds` can check users and roles
against `signon`'s accounts, but the cluster does not turn that on. So the
store offers no generic read of a plaintext value through etcd at all, and who
may read is decided by the path a value takes.

| path | how the value travels | who that admits |
|---|---|---|
| `ytserv` itself | opened in process, by name | `ytserv`'s own code: a bridge's password, a database password, object-store keys |
| a server function | `SECRET.get`, for a name in the function's list | whoever may write the function table (section 8) |
| the operator | the command-line tool's get, over the unix socket, MACed under the app key; a 0600 file, or printed when asked | whoever reaches the socket - `ytserv`'s OS user and root - and holds the app key |
| the proxy | its own wrap and the envelopes, read from the mirror and opened in its own code | the proxy, an approved member (section 9) |
| SQL | nothing returns a value | - |

The 0600 file stands in for an access list: the operator's path ends in a file
only its owner reads. Its limit is chapter 01's floor. The users who can reach
the socket are the database superuser's OS user and root, and nothing in the
store keeps a value from them.

Two pieces sit in the design and are **not built**: a decrypt-on-read view
under `/secret/` for local callers, and the etcd users and roles that would
give such a view a caller to check. Until both exist the mirror serves
ciphertext only, and the table above is the whole list of ways to plaintext.
The paths are **shipped**: in-process opens in 1.19.0, the function path in
`rppd` 0.2.16, the proxy in 1.21.7.

<figure>
<img src="/cap/img/p3-05-paths.svg" alt="the four paths that hand out a plaintext value - ytserv in process, a server function by its list, the operator over the socket, the proxy from the mirror - and who each admits, beside SQL and etcd clients that get nothing and the plaintext view that is not built">
<figcaption><b>Figure 3.05.4.</b>
Authorization is the path: a loopback connection names no caller, so a value
reaches plaintext only through `ytserv` in process, a server function's
`SECRET.get` for a listed name, the operator's get over the socket, or the
proxy opening the mirror with its own wrap; SQL returns nothing, an etcd
client gets ciphertext or nothing, and a plaintext view is design.
</figcaption>
</figure>

## A function's list of secret names is its grant

`rppd` puts a `SECRET` object into a server function's scope, beside its
database and etcd clients, when `ytserv` runs with the store on. It has four
calls: `SECRET.get` for a value as text, one for the value as bytes, one that
checks whether a presented value is the secret's, and one that lists the names
the function may open. The object exists only for a function whose row lists
secret names, and opens only those; any other name raises a permission error.
The list holds names, never values - the rule's third branch again.

The value is opened in the node's memory with the master key, through an
opener `ytserv` hands `rppd` in process, and goes into that interpreter only:
not to the function log, not to the database. The same holds for passwords in
settings: a function receives a URL setting without its password, and a
function that needs the password names the secret in its list.

`rppd`'s own documentation states the boundary plainly. Whoever may write the
function table decides which function reads which secret, and because the
table replicates, its GRANTs are the boundary. A function's code and its list
of names sit in one row, so the right to change either is the right to read
the listed secrets.

A function also has an etcd client, and that is not the path. Under `/secret/`
it would find ciphertext and no key to open it, and a plaintext view there
would hand every local process the same reads, which is the identity problem
of the previous section. **Shipped**. The public function-secret script
asserts that a function reads the name it lists, is refused one it does not,
and leaves the value in no table - chapter 01's evidence for the list check.
**Tested**, not yet in the nightly.

## A consumer that is not a node: ytproxy enrolls through the KV

Chapter 02 has the proxy's membership: a P-256 key of its own, sealed with the
cluster's secret, an approval with `yt_approve` as for a node, a wrap of every
version, retirement with `ytctl --skv-retire`. What this chapter adds is where
the etcd key-value server stops being a mirror and becomes an interface, the
one place it does.

- **The enrollment is in the shared KV.** The proxy writes its request - its
  public key and a MAC showing it holds the cluster's secret - to a key outside
  `/secret/`, in the part of the KV every node shares. The leader answers with
  a challenge in a key beside it, and the proxy writes its proof over that. A
  request under a node's own uuid is refused, and one without the MAC is
  deleted unanswered. Because those keys are readable by any reader of the KV,
  the MAC is made with a stretched key, PBKDF2-HMAC-SHA256 at 600,000 rounds,
  which the leader derives the same way.
- **The reads are from the mirror.** Once wrapped for, the proxy reads its wrap
  and the envelopes from `/secret/` on its own node and opens them with its own
  code. Nothing opened travels. To the cluster it is an etcd client: it calls
  nothing of `ytserv` and shares no code with it.
- **It runs on the node's host.** The mirror answers loopback callers only, so
  the proxy runs beside a node that serves etcd and reads it on the loopback
  port.
- **It opens what its configuration lists.** The list names the store secrets
  it needs; as chapter 02 said, a proxy trusted as a node could open every one.

**Shipped** in 1.21.7 and `ytproxy` 0.3.0, the loopback requirement stated in
`ytproxy` 0.3.1 and 1.21.10. No public test is aimed at the proxy's
enrollment.

## A secret named is not a secret set: the bridge's password

The store is how the rest of the platform keeps a password out of its settings,
and the message bridge - `etcds`' bridge to AMQP, MQTT, Kafka and HTTP, run on
the node's own etcd by the build of `ytserv` that carries it - shows the pattern
whole. Its two passwords, the broker login it dials with and the login its own
listener checks, are not settings. Each is named by a setting that holds a store
secret's name, and `ytserv` opens the secret in process when it builds the
bridge's configuration. `etcds` cannot open the envelope; only `ytserv` holds
the master key. The configuration rows that replicate carry the names alone. The
ClickHouse password and the object store's access keys follow the same rule.

Two refusals make it hold.

- **A password in a URL setting is refused.** A password written into the
  broker's URL, or into the ClickHouse, DataFusion or meter-report URL, in the
  userinfo or as a password parameter, is refused where it is used, with an
  alert - alone or beside the secret's name. So is a secret named while the
  store is off.
- **A bridge prefix under `/secret/` is refused** while the store is on. The
  bridge runs in process with the node's own access, so it would read the
  mirror a remote caller cannot, and send the wraps and public keys to a
  broker. `ytserv` checks the prefix against what the node serves no remote
  caller before the bridge starts, and the bridge checks it again at every
  change it sends. Turning the store on builds a running bridge again, so a
  bridge of the whole key space started earlier is stopped then.

A put or a rotation of the secret builds the bridge again. During a value's
rotation the two logins differ: the outgoing login takes the value a client
takes, the new one from the rotation's start, and that login counts as its
use; the listener checks its clients against the value they hold, the old one
until the rotation ends.

**Shipped**: the bridge and its secrets in 1.20.8, the refusal of a password in
a URL in 1.21.7. The public bridge script asserts a login with the secret's
value, the password in no row and no log, a wrong value refused by the broker
with no message lost, the prefix under `/secret/` refused, and a changed value
taken up with no setting changed. It is run by hand; no run is cited here.

*Example: `ex/p3/05-bridge-password/`.*

## Rotating a value while both of them are accepted

Chapter 02's rotation changes the key that seals the values, and chapter 15
owns it. This is the other rotation, of a value itself - a password, an API
key - and it is the part of rotation a consumer sees.

- **Both accepted.** From the rotation's start every node hands out the new
  value, through `SECRET.get` and the operator's get alike, and the check call
  accepts the old and the new one. A consumer that checks a presented key
  should use the check, not compare against what get returns.
- **The old one goes after the new one is used.** A use is a value taken in
  process or a presented value matched; the operator's get is not one. Each
  member reports a use in its pings, and the leader writes the time into the
  secret, so a change of leader keeps it. The old value is discarded a
  configured interval after the first use, 60 seconds by default, and at the
  latest an hour after the start, used or not - the hard discard.
- **One at a time.** A second rotation, or a put, is refused while one runs. The
  new value can be replaced only while it is unused; the leader waits two ping
  rounds and looks again, so a use a member saw just before is heard.
- **A value made for the operator.** Given no value, `ytserv` makes one, 32
  random bytes as 43 characters of URL-safe base64, printed once or written to
  a 0600 file. A name not there yet is created with it.
- **The state is sealed whole.** While it rotates, the secret's row is the
  second envelope format: the old and the new value, the start, the first use
  and the two timers, encoded and sealed as one payload. The timers are as
  protected as the values and change in one row. A value that is not UTF-8 text
  is not rotated.
- **A mixed cluster is refused.** A member that cannot open the second format
  says so in its pings, and the rotation is refused until every member can;
  one not heard from since the leader started counts as not.

**Shipped** in 1.20.8, with the defaults stated in its release notes, and the
check call in `rppd` 0.2.17. K15 asserts the operator's side: a name created
with a value printed once, the new value handed out on the leader and on a
follower, the store's view saying it rotates without showing a value, a second
rotation and a put refused, the new value replaced before any use, the hard
discard, and no value in any configuration row. The public function-secret
script asserts the use-driven side with a function as the consumer: both
values accepted, the
replaced one and a wrong one refused, a match of the new one counting as its
use, and the old value refused once the interval passed. Both scripts are
public and not yet in the nightly; the report of a use from another member's
pings is a unit test in the closed tree. **Tested**.

*Example: `ex/p3/05-value-rotation/`.*

## What the operator sees, and what no query returns

The read surface is two views in `yt_info` and a handful of commands, and none
of them returns a value through SQL.

- **The store's view**: one row per secret, with its key version, the node
  that wrote it, its size in bytes and, while it rotates, since when, whether
  the new value is in use and when the old one goes; one secret can be asked
  for by name. A line counts the keys under `/secret/`, which is
  the mirror's own health. Never the value and never the ciphertext. The CA
  fingerprints in the same view are chapter 04's.
- **The key view**: the versions this node holds, or none and why; the current
  version; the canary's verdict, or the version that failed it; the node key's
  fingerprint and whether it is sealed; and on the leader, how many approved
  keys hold the current version's wrap, the rotation's progress and the
  backlog.
- **The command-line tool**: a put reads the value from standard input without
  echo, or from a file, and never from its arguments; a get writes a 0600 file
  unless asked to print; list and remove; a status command that prints both
  views. A value given on the rotation command's line sits in the shell history
  and the process list, and the file form does not.

Every call that changes the store or returns a value travels over a service
`ytserv` mounts on its unix socket only, and carries a MAC under the app key.
`ytctl` and `ytserv` must come from the same release for those calls. SQL
returns no value at all, so no value lands in a client's log, the statement
log or a statistics view; the design gives that as the reason, **asserted**.

K7 asserts that the store's view lists a secret's name and version and never
its value, and that a removal reaches every node; K8 that the command-line
tool, run without the app key, refuses a put before it sends anything; K3 the
canary's `ok`; K9 the mirror's count. **Tested**, not yet in the nightly. That
the service itself refuses a call without the MAC is **shipped**; no public
case sends it one.

## Off unless configured, and mandatory in a hierarchy

Chapter 01 gave the default and chapter 02 the links; this section is the
setting itself. `skv_secrets` is `false` by default, and with it off nothing of
the store runs: no key is generated and no row is written. Turned on, it
requires three things and refuses without them.

- **The join gate on**, because a node gets the master key only through an
  approval.
- **A synced configuration table**, because the rows the leader writes must
  reach every node; without the table's sync trigger the setting refuses to
  turn on.
- **An app key on each node**, because the node key is sealed under it: no app
  key, no master key.

Turning the store on makes no key. Genesis is the operator's act on the leader,
`ytctl --skv-genesis`, as chapter 03 has it, and a cluster that turned the
store on after it formed enrolls its members through the second door chapter 03
describes.

For a flat cluster, for zones and for shards the store stays optional, because
nothing in them needs it. For a hierarchy it is mandatory: a link to an upper,
a lower or a neighbour is refused unless `skv_secrets` and `peer_tls` are on in
both clusters, since the link's trust is built from the store's CA - chapter
02's outline and chapter 04's mechanics. **Shipped**, the defaults and the link
rule stated in 1.19.0's release notes.

## Where the argument fails

**It is not a vault in the feature sense.** "No separate vault" holds for
deployment: no second process, no second quorum, no second lifecycle. It does
not hold for features. There is no access list over the namespace - etcd users
and roles are the design for one, **not built** - no secret that expires by
itself, no policy per secret and no dynamic secrets. A reader who needs those
needs something this is not.

**There is no remote read.** `/secret/` never leaves its node, so every
consumer sits on a node's host, the proxy included. A sentence that says any
language with an etcd client can use the store is false for `/secret/`: an etcd
client on the node gets ciphertext, and one elsewhere gets nothing.

**The floor is the node's superuser.** The socket and the 0600 file keep other
OS users out. They do not keep out the user `ytserv` runs as, which is the
database superuser's, or root - chapter 01's line, unchanged here.

**Names are plaintext everywhere.** In the rows, the cluster WAL, the mirror, a
backup and, without `peer_tls`, the wire. That is the rule's choice, and it
puts the burden of a harmless name on whoever chooses it.

**A function's grant is a table's GRANT.** The store enforces a function's
list of names; who may write that list is the database's privilege on one
replicated table, as `rppd`'s documentation says, and the store leaves it
there.

**The evidence is end to end and not standing.** The envelope's bindings are
unit tests in the closed tree. The store and function scripts are public and
not in the nightly, the bridge script is run by hand, and the proxy's
enrollment has no public test.

**Nothing is measured.** No source times an in-process open, the mirror's
rewrite, a value's rotation or the bridge's rebuild, and the mirror's rewrite
is documented as "the next tick" rather than as an interval.

## What follows

Chapter 06 starts the other adversary of chapter 01, the authenticated person,
with identity and `signon`. Chapters 09 and 10 are the levels and groups that
decide who may use a key; this chapter decided only which process may open
one. Chapter 13 is column encryption, whose keys are store secrets opened by
the proxy of section 9. Chapter 15 is the master key's own rotation, a node's
retirement and recovery with the recovery key, and the app key that does not
rotate.

## Examples

One is **verified**, lifted from the nightly's etcd script, with the lines the
nightly logged for it on the run read for chapter 19, trimmed where marked. One
is **simulated**: a program run on the machine this book was written on, on
keys made in memory for the run, with its real output. Two are
**illustrative**: the store's own scripts, described from their text, with no
output, because none of them is in the nightly and no run of them was read.
The rest of this chapter's evidence is already shown elsewhere and is not
repeated. The rows genesis writes, the canary and a follower without the key
are `ex/p3/02-genesis-and-canary/` and `ex/p3/02-lost-links/`; no value in any
configuration row, the store's view naming and never showing a value, and the
mirror refused to a remote caller are `ex/p3/01-backup-is-ciphertext/`; a
function reading the names it lists and no other is
`ex/p3/01-function-secrets/`; and the store set up in each of three linked
clusters, in the nightly, is `ex/p3/03-enrolled-in-the-nightly/`.
`ex/README.md` defines the classes.

- `ex/p3/05-etcd-kv-surface/` - the etcd v3 surface a node serves, asked by an
  ordinary etcd client with the store off: the round trip, a key put on one
  node read on another, a watch streamed, and a node late for one put getting
  the next. It is the broadcast store the chapter's first table describes,
  and it marks what the run does not show: the last write winning, the
  memory-only keys, and the mirror, which with the store off does not exist.
- `ex/p3/05-envelope-binding/` - one value sealed with AES-256-GCM under one of
  two master key versions, with the authenticated data rebuilt from the place
  the opener reads it: the envelope opens where it was written, and fails its
  tag under another name, in another cluster, with its version edited and at
  a later position; a truncated envelope and an unknown format are refused
  before the cipher. It marks what it cannot show: the product's bytes and
  the second format.
- `ex/p3/05-bridge-password/` - the public bridge script case by case: a
  broker that requires a login, one node's bridge naming its password by a
  store secret, a message through, a wrong secret refused with the message
  held and delivered later, a new value taken up with no setting changed, all
  the passwords in no row and no log, and a prefix under `/secret/` refused.
  It marks that the script is run by hand and that no run was read.
- `ex/p3/05-value-rotation/` - the two sides of a value's rotation: the
  operator's, from the store's script, with a value made and printed once,
  both values live, a second rotation and a put refused, an unused new value
  replaced and the hard discard; and the consumer's, from the function-secret
  script, with the check accepting both, a match counting as the use and the
  old value refused once the interval passed. It marks what neither shows: a
  use reported by another member, and the default timers.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/34_skv_store.sh` - K3 (the rows genesis writes; a follower without
  the key), K5 (a read refused on a follower), K6 (no plaintext in any
  configuration row), K7 (names and versions, never values), K8 (a put
  without the app key refused by the tool before it sends), K9 (the mirror: one
  key per row but the genesis record, a remote get refused, a remote range
  clean, and the script's note on what "local" means in the fixture), K15 (a
  value's rotation and the hard discard). Not yet in the nightly, per the
  suite's own index.
- the nightly's etcd script, in the third part of the topology suite - a key
  put on one node read on another, a late node getting the next put; run
  `20261204-080407`, suite `topology-3`, 14 passed.
- the public function-secret script - R2 to R4 (a function reads what it
  lists, is refused the rest, leaves the value in no table), R5 to R10 (the
  use-driven discard). Not yet in the nightly.
- the public bridge script - B3 to B8 (the broker login from a store secret,
  the password in no row or log, a prefix under `/secret/` refused, a changed
  value taken up). Run by hand; no run cited.
- `release-notes/1.19.0.md` - the store, enrollment, `SECRET.get`; under
  Bundled, the mirror prefix local, unreadable to remote callers and unwritable
  by clients; the same release needed for `ytctl` and `ytserv`.
- `release-notes/1.20.8.md` - the rotation of a value, its defaults, the
  refusal while a member cannot rotate; the bridge's passwords from the store
  and its refusal of `/secret/`.
- `release-notes/1.20.11.md` - the object store's access keys from the store.

Published release notes: `yt-cluster/release-notes/1.21.7.md` (no password in
a URL setting; a function given the URL without it; the proxy as a store
member, enrolling through etcd, the stretched derivation) and
`yt-cluster/release-notes/1.21.10.md` (the mirror rewritten at the next tick;
the loopback listener); `ytproxy/release-notes/0.3.0.md` and `0.3.1.md`;
`rppd/release-notes/0.2.16.md` and `0.2.17.md`.

Public documentation: `etcd/agent.md` (the etcds repository) on what `etcds`
is - memory only, a broadcast with the last write winning, a node loading the
first peer's keys - and on the secret mirror, the bridge and its use of the
store, and users and roles not adopted in the cluster; `rppd/README.md` on
`SECRET` and the boundary its documentation states; `ytproxy/README.md` on the
store member and on column keys as store secrets.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/ytserv/skv-secrets.md` on the rules, the scope, where the data
lives, the policy given to etcd, encryption at rest, who may read, the bridge,
the crypto suite, the rotation of a value, the failure table, the operator
surface, the configuration and what is built; `yt-cluster/secrets.md` on the
store's secrets and the etcds row.

External: none.

To verify before publication: that `combined-config.md` gains a row for
`skv_secrets`, as chapters 01 to 04 also ask.

<!-- nav -->
*[&larr; 3.04 Admission, mutual TLS and the cluster's own CA](04-admission-mutual-tls-and-the-clusters-own-ca.md) &middot; [up: Part 3](00-part.md) &middot; [3.06 Identity: `signon` &rarr;](06-identity-signon.md)*
<!-- /nav -->
