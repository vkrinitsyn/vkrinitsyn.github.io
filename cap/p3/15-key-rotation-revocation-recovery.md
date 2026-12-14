---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "15"
order: 315
title: "Key rotation, revocation, recovery"
permalink: /cap/3/15-key-rotation-revocation-recovery/
---

# 15. Key rotation, revocation, recovery

> Chapters 02 to 05 built the keys and left their lifecycle here. This
> chapter takes it as procedure. Four operations are called rotation - of
> the master key, of a secret's value, of the cluster's CA with the master
> key, and of a column's key - and each protects something different; the
> app key, which the cluster never holds, has none of them. Revocation
> reaches a node's seat - its approval record, its wraps, its certificates -
> and not the copies it already holds. Recovery opens one more wrap of the
> master key with a key the cluster never sees. The master key's rotation,
> retirement and recovery are shipped in 1.19.0 and tested end to end by
> public scripts not yet in the nightly; a value's rotation is shipped in
> 1.20.8 with no run of its assertions cited; the column key's rotation is a
> job shipped in YT Cluster 1.21.7 and `ytproxy` 0.3.x. Nothing is timed.
> The reader should finish able to say what each rotation protects, what a
> retired node keeps, and what the recovery key is for.

## Four things called rotation, and one that is not

The word covers four operations that share no code path and answer different
questions.

| operation | what changes | who asks | what it rewrites |
|---|---|---|---|
| the master key version | the key every value is sealed under | the operator, with the command-line tool's rotate command on the leader, or `ytctl --skv-retire` | every envelope, every wrap, the canary |
| a secret's value | the value itself - a password, an API token | the operator, with the tool's command that rotates one named secret | that secret's row |
| the cluster CA and node certificates | the transport's identities | nobody: they ride the master key version | a CA and a certificate per node, per version |
| a column's key | the store secret that seals one encrypted column | a person through `ytproxy`, as a cluster job | every value in the column |

None of them implies another. A master key rotation leaves every value as it
was, so a database password that leaked stays valid. A value's rotation
leaves the master key as it was, so a box that held the key still opens the
new value. A column's key changes the rows of one column and neither the
master key nor any other secret. Which one to run depends on what is no
longer trusted: a box, a value, or a column's key.

The fifth key has no row. The app key reaches a node out of band, the cluster
keeps no copy of it in any form, and no command of the store changes it.
Section 13 says what follows from that.

Every rotation in this chapter is an operator's or a person's command. None
runs on a schedule, and a secret that expires by itself is outside the
store's scope, as chapter 05 said. The master key rotation, the CA with it
and retirement are **shipped** in 1.19.0; a value's rotation in 1.20.8; the
column key's job in YT Cluster 1.21.7.

*Example: `ex/p3/15-the-tools-own-words/`.*

<figure>
<img src="/cap/img/p3-15-four-rotations.svg" alt="a table of four operations called rotation - the master key version, a secret's value, the CA and certificates riding the version, a column's key - with what each changes, who asks, what it rewrites and what is no longer trusted when it is run, and below them, dashed, the app key, which no command of the store changes and which nothing in the cluster is rewritten for, over a band: none implies another">
<figcaption><b>Figure 3.15.1.</b>
Four rotations and the app key. Each rotation answers a different loss of
trust - a box, a value, a column's key - and none implies another; the app
key has no rotation, because the cluster holds nothing of it to rotate.
</figcaption>
</figure>

## Rotation's two rules: no chain, and one transaction

The first rule is chapter 02's: version n+1 of the master key is never sealed
under version n. It exists only inside wraps for the approved nodes' public
keys and the recovery key. Under a version are sealed only the values, that
version's canary and, with `peer_tls`, that version's CA key. A node holding
version n and every row of the table has nothing to derive n+1 from, which
is what lets a rotation leave a box behind.

The second rule is what makes a rotation safe to run on a live cluster. The
rotate command runs on the leader and goes in three steps.

1. **Refuse unless it can finish.** The leader must hold the current version,
   and no rotation may be running. A second request while one runs is refused,
   so two requests publish one version.
2. **List who the new version is for.** Every approved node whose kept public
   key hashes to the fingerprint the operator approved. A node whose approval
   record has no usable key beside it is named in the output; the rotation
   goes on without it, and that node enrolls later through chapter 03's
   second door.
3. **Publish in one cluster transaction.** The new version is 32 bytes from
   the operating system's generator. One transaction writes a wrap of it for
   each listed node, the recovery wrap when a recovery key was given, the new
   version's canary, and the version number itself.

Because the wraps and the version number commit together, a node that has
applied the new version number has applied its own wrap with it. Advancing
the version strands nobody. A partition without quorum cannot commit the
step, and a leader that dies during it leaves all of it or none, as for
genesis. With `peer_tls` on, the new version's CA and a certificate per node
are made with the rotation, from the same approved keys.

The rules are **shipped** in 1.19.0. That a second rotation is refused while
one runs is **tested** by `topology/34_skv_store.sh` K12, and that the new
CA comes with the rotation by M8 of the public mutual-TLS script.

*Example: `ex/p3/15-two-versions-on-a-timeline/`.*

## Re-sealing, and the confirmation without which the old version does not die

Publishing a version changes what new writes are sealed under. Everything
written before is still under the old one, and a rotation that stopped there
would leave the old key opening every value the cluster held. So the leader
re-seals, and the design's rule for when it may do so is stricter than "as
soon as the version is published".

- **Nothing is re-sealed until every holder confirmed.** Each member the new
  version was wrapped for reports in its pings that it holds it, and with
  `peer_tls` that it holds its certificate of it too. Only when every one of
  them has reported does the re-seal pass begin, so no member is handed an
  envelope it cannot open.
- **The pass runs in batches on the leader's tick.** Each batch opens up to 50
  envelopes of an older version, by default, and seals each under the new one
  with a new nonce and its new position in the cluster's history, as one
  cluster transaction. A value's rotation in progress stays one sealed
  payload, chapter 05's second format.
- **Writes do not wait for it.** Writes are sequenced by the leader, so a put
  during the pass is sealed under the new version and the pass skips it.
- **A kill loses nothing.** Each batch is atomic, and every node still holds
  every live version. A new leader resumes the pass on the start of its
  tenure, because an envelope older than the current version means the pass
  is unfinished.
- **The old version goes last.** It is retired only once no envelope names it
  and an overlap has passed since the new version was published, 300 seconds
  by default. One transaction then deletes its wraps and its canary, keeping
  the recovery wrap, and every node drops the old version from memory on
  apply.

Reads work throughout, because every envelope names its version and every
node holds every version still named. A reader that meets a version whose
wrap is already in its rows but not yet opened refreshes once before it
answers. The key view of `yt_info` shows the pass on the leader as a count
of envelopes re-sealed out of the total.

So two versions are live at once for as long as a rotation runs, and the old
one is invalidated only once the new one is known to work on every holder;
chapter 02's Figure 3.02.3 draws the two side by side. **Shipped** in
1.19.0, the overlap's default stated in its release notes and the batch size
in the design's configuration.

*Examples: `ex/p3/15-the-tools-own-words/`,
`ex/p3/15-two-versions-on-a-timeline/`.*

## Measured: not one read failed across a rotation

The evidence for the two previous sections is a count, not a time. Two public
scripts rotate the master key on a four-node store fixture while traffic
runs, and assert that nothing failed.

K12 of `topology/34_skv_store.sh` starts a reader in the background that asks
every node for one value, a round a second for 45 rounds, and then rotates.
It asserts:

- the new version published, and a second rotation refused while it runs;
- every node holding version 2;
- the value's envelope re-sealed under version 2;
- version 1 retired - its canary gone, and every wrap of it made for a
  node;
- every node holding version 2 alone, having dropped version 1 on apply;
- of every read the reader counted, none failed.

The run sets the overlap to 20 seconds rather than 300, so that version 1
retires within the test. That setting is part of the result: the script shows
that reads survive the whole sequence, not how long it takes at the default.
And it observes the end state - every node on version 2, version 1 gone - not
the order: that the re-seal waited for every holder and the retirement for
the overlap is the design's, **shipped**, as the previous section says.

M8 of the public mutual-TLS script repeats the rotation with `peer_tls`
required and with writes in the traffic. For 40 rounds it puts a new value on
the leader and reads a value on every node, and it rotates meanwhile. It
asserts that the CA of version 2 came with the rotation; that version 1's CA
and its certificates are gone by the end, which again is the end state and
not the order; that every node then speaks TLS with version 2 alone; and
that none of the puts and reads failed. It also looks for the moment when
every node holds certificates of both versions, and notes rather than fails
when the overlap passed before it looked.

Both are **tested**: the design records both scripts green on the four-node
fixture, and the suite's own index lists both as not yet in the nightly. No
script times a pass, so no figure exists for what a rotation costs a running
cluster.

*Examples: `ex/p3/02-versions-overlap/`, `ex/p3/04-mutual-tls-script/`.*

## Rotating a value, not the key that seals it

Chapter 05 has the mechanism of the other rotation whole: from its start the
new value is handed out and both are accepted by the check call; the old one
is discarded a configured interval after the new one is first used on any
member, and at the latest a fixed time after the start; one rotation at a
time, with a put refused while it runs; a value made by `ytserv` when none is
given; the state sealed as one payload; and a rotation refused while any
member cannot open that payload. That chapter has the defaults and the
evidence too.

What this chapter adds is where it sits beside the master key's rotation.

- **It is the tool for what a rotation of the master key cannot reach.** A
  master key rotation keeps a value; a value's rotation changes it. Section 7
  needs the second after the first.
- **It is a consumer's change, not a box's.** It goes on while the master key
  stays, and a master key rotation running meanwhile re-seals the rotating
  secret as one payload, leaving the value's rotation as it was.
- **It travels with the store.** A split or a combine carries a rotating
  secret whole, the old value with it, and the other cluster's leader takes
  the rotation on.

**Shipped** in 1.20.8. Its operator-side assertions are K15 of
`topology/34_skv_store.sh`, and its use-driven side is in the public
function-secret script; the design's run record does not cover either, so
this chapter cites no run of them.

*Example: `ex/p3/05-value-rotation/`.*

## Retirement is a deletion and a rotation in one command

`ytctl --skv-retire <uuid>` on the leader is how a node, or a `ytproxy` that
is a store member, leaves the store. In one cluster transaction it deletes
the node's approval record, its kept public key and every wrap addressed to
it, deletes its certificates, lists its key as revoked, and rotates the
master key by the procedure of section 2.

The rotation is part of the command because the command is the moment to
rotate. A hand-edited deletion of an approval record rotates nothing: the
key view of `yt_info` then says that a rotation is due, and the operator
runs one. A rotation that started by itself on a deleted row would surprise
whoever edited it; one that the retiring command runs does not.

K13 of `topology/34_skv_store.sh` asserts the deletion and its effect:

- the command reports the node retired and version 3 published;
- the node's approval record, kept public key and every wrap of it gone;
- its key listed as revoked;
- every other node holding version 3, and the retired node not;
- a value put after the retirement not readable on the retired node, which
  says the version is not held there.

**Tested**, with the same run record as section 4. The certificates' deletion
is the design's and is not asserted by K13; section 9 has what it does.

*Examples: `ex/p3/15-the-tools-own-words/`, `ex/p3/01-retired-node/`,
`ex/p3/15-what-retirement-reaches/`.*

## The honest converse: a retired node keeps what it already opened

Chapters 01 and 03 stated it, and this is where it belongs. The retired node
still opens every envelope it already has, of every version it held. A
rotation protects values written after it. The values written before it
were sealed under versions the node held, their envelopes are in its own
database, and nothing the cluster does reaches what the node has already
read.

The command says so itself. `ytctl --skv-retire` prints that the node can
still open every envelope it already has, and that protecting the older
values means changing the values themselves - the database password, the
API token. K13 asserts that the sentence is printed.

Read together with section 5, the converse turns into a procedure. Retiring
a box takes it off everything written next. The values it could read before
are every value the store held at the moment of retirement, and each of
those that matters is changed with a value's rotation, which hands out the
new one while the old one still works, so its consumers do not break. That
sequence is **derived** from the two mechanisms; no source writes it as a
runbook.

The design states the converse as a property, **asserted**, and the printed
sentence is **tested**.

*Example: `ex/p3/15-what-retirement-reaches/`.*

## Pause is not retirement, and re-approval is a fresh identity

Chapter 03 set the two side by side. A pause is maintenance: the paused node
keeps its versions and its approval record, a rotation made while it was
paused wrote its wrap anyway, and on resume it proves it holds the current
version and the leader re-arms it with no operator. A pause therefore costs
nothing to undo and revokes nothing. **Shipped**, with no public script aimed
at it.

Retirement cannot be undone, only followed by a new admission. A retired
node that comes back is a new member as far as the store is concerned: a
fresh enrollment, a fresh approval of its key, a fresh approval record, and
wraps of the live versions only - nothing of a version retired while it was
out. The new approval takes its key off the revoked list. K13 ends that way:
approved again, the node holds version 3, and the revocation entry is gone
with the new approval. **Tested**.

The difference matters to an operator deciding which to run. A box going
away for a disk swap is paused. A box leaving the operator's custody - sold,
handed to another team, suspected - is retired, and its values rotated after
it.

*Examples: `ex/p3/15-what-retirement-reaches/`,
`ex/p3/03-readmitted-by-proof/`.*

<figure>
<img src="/cap/img/p3-15-retire-or-pause.svg" alt="the retiring command on the leader as one transaction that deletes the node's approval record, kept public key, wraps and certificates, lists its key as revoked and rotates the master key, beside a pause that keeps the versions and the record, writes the paused node's wrap in a rotation and re-arms it on resume with no operator; below, what the retired node keeps - every envelope it has and every value it already read - and loses - every later value and its seat on the transport - then each value rotated, and a retired node coming back as a fresh identity">
<figcaption><b>Figure 3.15.2.</b>
Retire or pause. Retirement deletes the node's seat and rotates in one
transaction, protecting what is written next; what the node already read
stays read, so each value that matters is rotated after it. A pause keeps
everything and revokes nothing.
</figcaption>
</figure>

## Certificates are where revocation actually bites

Old ciphertext cannot be taken back, so revocation acts on what the node
needs next: its seat on the transport. Chapter 04 has how the cluster's CA
and the certificates are issued. This section is what retirement does to
them.

- **The certificates go.** Retirement deletes the node's certificates in the
  same transaction as its approval record.
- **The key is listed as revoked.** The cluster's revocation list names the
  retired key, and a TLS handshake refuses a revoked key.
- **The old CA goes too.** The rotation that retirement runs makes a new CA,
  and once the old version retires, its CA and its certificates are deleted,
  as M8 asserts.

With `peer_tls` required, a node without a valid certificate is refused on
every peer call but the three a node without one needs to get one - the join
request, enrollment and an anonymous ping - and through those a retired key
gets nothing until an operator approves it again. So a retired node takes no
further part in the cluster's peer traffic, not only in its secrets. Without
`peer_tls` it loses its wraps and its approval, and the peer transport is
plaintext, as chapter 01 said.

Across a link the same idea runs one level up. A lower cluster's CA key that
is no longer live there is revoked on the upper and checked at every depth of
a chain, and an upper retires its old
version only once every approved lower presents a CA countersigned by the
new one, as chapter 04 described. A node that misses the countersigned row
keeps its own CA and speaks TLS inside its cluster.

**Shipped** in 1.19.0. The revoked key's listing is **tested** by K13; the
old CA and certificates deleted after a rotation by M8. Across links, the
nightly run of 2026-12-04 **tested** both directions with the hier suite's
cross-cluster script: a lower cluster rotates, its new CA is countersigned
by continuity and the upper revokes its old CA key; the upper rotates and
retires its old version, and both lowers are still countersigned. The script
observes the end state, not that the upper waited for the lowers, and its
fixture has one level of links, so a deeper chain is **shipped** only.

*Examples: `ex/p3/15-what-retirement-reaches/`,
`ex/p3/02-linked-clusters/`.*

## The recovery key: the one key the cluster never sees

Every approved node holds the master key, so losing it means every approved
node losing its `node.key` at once - a fleet rebuilt from images, say, or a
fixture wiped. For that case the store has an optional recovery key, a key
pair the operator makes outside the cluster.

- **Given at genesis.** `ytctl --skv-genesis` takes the recovery key's public
  half. Genesis writes it and a recovery wrap of version 1 in the same
  transaction as the rest.
- **Wrapped with every version.** Each rotation's transaction writes a
  recovery wrap of the new version beside the nodes' wraps.
- **Kept when a version retires.** The recovery wrap of a retired version may
  stay, so that the recovery key's holder can still open an old backup made
  under that version. **Shipped**, with no public check: K12 rotates a store
  made without a recovery key, so there is no recovery wrap for it to keep.
- **Never in the cluster.** The private half is stored nowhere in the
  cluster. It is read from a file the operator gives the recover command, and
  is otherwise the operator's to keep.

Recovery runs on the leader: the command-line tool's recover command, given
the recovery private key's file, opens the recovery wrap of the current
version and holds that version. The other nodes then enroll with their new
keys, the operator approves each, and the leader's backlog wraps the version
for them. Without a recovery key there is no way back to the values: the
only path is `ytctl --skv-genesis` with its discard option, which after a
typed confirmation deletes every row of the store in one transaction, and
every value is put again.

K14 of `topology/34_skv_store.sh` runs the case end to end: a genesis with a
recovery key, a value put, every node's `node.key` deleted and every node
restarted together, no node holding the master key, the recover command on
the leader, the leader holding version 1, the others enrolled and approved,
and the value sealed before the loss read on every node. **Tested**.

Two things are outside what K14 shows. It recovers a live cluster whose keys
were deleted; nothing opens an old backup with a kept recovery wrap. And how
the private half is generated, kept and handed over is the custody gap
chapter 02 named: the fixture makes the key pair beside the test, which is a
test's convenience and not a procedure.

*Examples: `ex/p3/15-the-tools-own-words/`,
`ex/p3/01-backup-is-ciphertext/`.*

<figure>
<img src="/cap/img/p3-15-recovery-key.svg" alt="a key pair made outside the cluster by the operator, its public half given to genesis and its private half kept by the operator with no stated custody; the cluster's rows holding, per master key version, the node wraps and a recovery wrap, a retired version's recovery wrap kept for an old backup; when every node.key is lost, the recover command on the leader opens the current version's recovery wrap and the other nodes enroll and are approved; without a recovery key, genesis with its discard option and every value put again">
<figcaption><b>Figure 3.15.3.</b>
The recovery key. Every version gets one more wrap, for a key whose private
half never enters the cluster; K14 shows it bringing back a cluster whose
every key was deleted, and nothing yet shows it opening an old backup.
</figcaption>
</figure>

## What each failure costs, and why it fails at boot

Chapter 02 has the loss of each link and the canary that makes a wrong key
loud at start. For the lifecycle of this chapter the design's failure table
reads as a contract with four clauses.

| situation | what happens | what brings it back |
|---|---|---|
| the leader holds no master key | values still read on the holders; puts, rotations and wraps refused with a reason; approvals still recorded | approve the leader, or move the leadership; the backlog catches up |
| a partition, on the minority side | no puts, no rotation, no approvals; reads go on | the partition heals |
| the leader dies mid-rotation | the publication was one transaction, committed or not; a started pass resumes under the next leader | nothing |
| a wrap of the new version missing on one node | the node holds the older versions; a read of a newer envelope fails naming the missing wrap | the leader's backlog rewrites it |

The common thread is that a rotation never leaves a node with an envelope it
cannot open while its own state is sound: the version is not published
without the wraps, the pass does not start before every holder confirmed,
and the old version does not go while any envelope names it. A node whose
own state is not sound - a wrong `node.key`, a wrong app key - fails its
canary at start, names the version, and runs as a member without secrets, as
chapter 02 described. That is the design's "fail at boot, not at first
read", and it applies to every version a rotation leaves behind.

The rows are **shipped** behaviour as the design states it. The leader
without a key is **tested** by K11, chapter 03's; the others have no public
script aimed at them.

*Examples: `ex/p3/15-two-versions-on-a-timeline/`, `ex/p3/02-lost-links/`.*

## A key whose rotation rewrites the data

A column's key is the one rotation that touches rows, and it is a job rather
than a command. Chapter 13 has the job's path - requested through `ytproxy`,
approved by the leader on a signature and a level, run batch by batch back
through the proxy, the requester read again at every batch. What is
particular to a rotation is how the column carries two keys while it runs.

- **The group names both.** A group's JSON names, for the column, the store
  secret that keys it now and, while a rotation runs, the previous one. Both
  are store secrets like any other.
- **Each value names its key.** A column's envelope carries in clear the
  name of the key that sealed it, so a row sealed under the previous key
  and a row under the new one both read during the job; each opens with the
  key it names. A version column, when the group declares one, holds the same
  name per row, and the proxy sets it on every write it seals.
- **The job opens and seals inside the proxy.** It opens each value with the
  previous key and seals it with the new one. It needs the lowest step of the
  encryption scale above zero, 1, which gets no plain value back: a requester
  at level 1 rotates a column it cannot read.
- **The count says when.** Each key's encryptions are counted across the
  cluster, with a warning past 2^31 and no sealing near 2^32. A key near its
  bound is rotated by this job.

The column key sits under the master key as a store secret, so a master key
rotation re-seals the key's envelope and leaves the column's rows untouched;
the column's own rotation is the only operation that rewrites them.

**Shipped**: the job and its approval in YT Cluster 1.21.7, the batches and
the use count in `ytproxy` 0.3.x. The groups' JSON and the encryption level
are `signon` 1.2.0's and **shipped**, as chapter 13 said. The one public check
on a rotate job is the leader's refusal of a job row that no approved proxy
signed, in the public column-encryption job script, **tested** in the nightly
run of 2026-12-04; no public script reads a column across the two keys.

*Examples: `ex/p3/15-two-keys-in-one-column/`,
`ex/p3/13-the-audit-and-the-approval/`.*

## The app key is the link that does not rotate

The app key is a node's own: it seals that node's `node.key` at rest and
authenticates the operator's `ytctl` to that node's daemon, and nothing
crosses nodes or clusters under it, as chapter 02 said. The cluster holds no
copy of it, in any form. So the store has nothing to rotate it with, and
needs nothing: a rotation of the master key is how the cluster stops trusting
a box, and retiring the box does not need to reach its app key, as chapter 03
derived.

Changing a node's app key is a change to that node alone, and the design's
failure table gives its shape. Given another app key, the node's `node.key`
does not open, and the node starts as a member without secrets and says so.
The way forward is the way of a lost key: delete `node.key`, let the node
make a new key pair, enroll it and approve it. That is a new fingerprint, a
new approval record and wraps of the live versions - the same fresh identity
section 8 described for a re-approved node. The old fingerprint can be
retired first, so the cluster stops trusting the old key before it trusts
the new one. That sequence is **derived** from the failure table and the two
doors; no source writes it as a procedure.

The rest of the chain has a rotation, and this is the part of the picture
the design states for itself: a master key version retires in-band, and the
app key is given out of band and stays with the box. **Asserted**, the
design's own reasoning for having a master key beside it.

## Where the argument fails

**Revocation is forward only.** A retired node keeps every value it could
read. The design says so and the command prints it; the remedy is to change
the values, one rotation per secret.

**Nothing is priced.** No source times a re-seal pass, a publication or a
value's rotation, and the tests count failures. The batch of 50 envelopes and
the 300-second overlap are stated as defaults without a sizing, and no source
says how many secrets a real store holds, so this chapter adds no row to
Appendix D.

**The newest assertions have no run cited.** The value's rotation and its
use-driven discard are outside the run the design records, and their public
scripts are not in the nightly; they are shipped with checks that this
chapter cannot cite as green. The master key's rotation, retirement and
recovery are tested on that record, by scripts the nightly does not run.
The cross-cluster rotations are green in the nightly.

**The column key's change is not checked in public.** The public script
checks the leader's approval of a rotate job, not a column read across the
two keys.

**Recovery is tested on a live cluster, not on an old backup.** The kept
recovery wrap exists for a backup made under a retired version; no test
checks that it is kept, and none restores such a backup.

**No cadence.** No source says how often to rotate the master key, a value
or a column's key, beyond the column key's encryption bound. Every rotation
is an operator's or a person's command.

**The recovery key has no stated custody.** Chapter 02 said it, and this
chapter has nothing to add: the mechanism and its test exist, the procedure
for the key itself does not.

## What follows

Chapter 16 takes the approving act that admission, re-approval and recovery
all rest on - one operator's, on the leader - and treats approvals as a flow
with more than one person in it. Chapter 17 is the alert side of the
lifecycle: what an operator is told when something does not open. Chapter 18
is the record of who did what, and chapter 19 is the end-to-end check that
the person-side and the box-side halves of this part are wired together.

## Examples

One is **verified**: the command-line tool's own help for the lifecycle
commands, as the nightly's `lxc` run of 2026-12-04 logged it, trimmed where
marked. Three are **simulated**: programs run on the machine this book was
written on, and their real output. `ex/README.md` defines the classes.

- `ex/p3/15-the-tools-own-words/` - the tool's descriptions of the master
  key's rotation, with both versions live until every value is re-sealed and
  every node has confirmed the new one; of `ytctl --skv-retire`, which
  deletes, lists the key as revoked and rotates; of recovery on the leader
  with the offline recovery key; and of a value's rotation. It marks that the
  help is what the tool says, not a test of what it does.
- `ex/p3/15-two-versions-on-a-timeline/` - a model with its own names of one
  rotation in ticks: the publication in one transaction, the pass waiting for
  every holder, batches, a put skipped, the leader killed mid-pass and the
  pass resumed, and the old version retired last with its recovery wrap
  kept; beside it an eager leader that does not wait, and a node left
  holding no version; and a box with version 1 and every row deriving
  version 2 only in a design with a chain.
- `ex/p3/15-what-retirement-reaches/` - a model with its own names of a
  retirement as one transaction, a hand-edited deletion that rotates
  nothing, a pause and a resume with no operator, the retired member's data
  call refused while the three doors answer, the values it already read
  staying read until each is rotated, and a re-approval as a fresh identity.
- `ex/p3/15-two-keys-in-one-column/` - a model with its own names and a toy
  cipher: a master key rotation re-seals the column keys' envelopes and
  changes no row, and the column's job, batch by batch, rewrites every row
  while rows under either key read.

The rest of this chapter's evidence is in the examples of chapters 01 to 05
and 13, which it does not repeat: the store script's rotation, K12, in
`ex/p3/02-versions-overlap/`; its retirement, K13, in
`ex/p3/01-retired-node/`; its recovery, K14, in
`ex/p3/01-backup-is-ciphertext/`, and the keyless leader, K11, in
`ex/p3/02-lost-links/` - none of them in the nightly, so none with a run
shown; the mutual-TLS script's rotation under load, M8, with no run read, in
`ex/p3/04-mutual-tls-script/`; a value's rotation in
`ex/p3/05-value-rotation/`; a lower and an upper cluster rotating across
links, in the nightly, in `ex/p3/02-linked-clusters/`; a member re-admitted
by proof after a restart in `ex/p3/03-readmitted-by-proof/`; and the
leader's refusal of an unsigned rotate job, in the nightly, in
`ex/p3/13-the-audit-and-the-approval/`. The section on the app key has no
example.

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/34_skv_store.sh` - K12 (rotation with readers on every node, a
  second rotation refused, re-sealing, the old version retired with the
  recovery wrap kept, the overlap set to 20 seconds), K13 (retirement, the
  key revoked, the converse printed, re-approval), K14 (recovery with the
  recovery key), K15 (a value's rotation; no run cited). Not yet in the
  nightly, per the suite's own index.
- the public mutual-TLS script - M8 (a rotation under load with `peer_tls`
  required: the new CA, both versions' certificates, the old CA and
  certificates retired, no failed put or read). Not yet in the nightly.
- the public function-secret script - the use-driven discard of a value's
  rotation; no run cited.
- the hier suite's cross-cluster script - a lower and an upper rotation across
  links, the old lower CA key revoked on the upper; in the nightly, green in
  the run of 2026-12-04.
- the public column-encryption job script - the leader's refusal of an
  unsigned job row, a rotate job among them; in the nightly, green in the run
  of 2026-12-04.
- the nightly's `lxc` suite - the command-line tool's help, logged in the run
  of 2026-12-04.
- `release-notes/1.19.0.md` - the master key's rotation with its overlap and
  default, retirement, recovery, the CA per version with revocation lists.
- `release-notes/1.20.8.md` - the rotation of a value and its defaults.

Published release notes: `yt-cluster/release-notes/1.21.7.md` (`ytproxy`
retired as a node; the column encryption's three jobs and their approval).
Public documentation: `ytproxy/README.md`, section Column encryption (the
groups' JSON with the current and previous secret and the version column,
the encryption level, the use count, the jobs).

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/ytserv/skv-secrets.md` on the rules, the key hierarchy and its
versions, genesis, paused, retired and re-admitted nodes, rotation, the
rotation of a value, the failure table, the operator surface, the
configuration and what is built; `yt-cluster/secrets.md` on the column
encryption's configuration and its apply, revert and rotation; the module
header of the leader's column-encryption jobs in `ytserv`.

External: none.

To verify before publication: whether the value's rotation and its
use-driven discard run green; and whether a published procedure for the
recovery key is planned.

<!-- nav -->
*[&larr; 3.14 Filtering input and output](14-filtering-input-and-output.md) &middot; [up: Part 3](00-part.md) &middot; [3.16 Approvals as a flow &rarr;](16-approvals-as-a-flow.md)*
<!-- /nav -->
