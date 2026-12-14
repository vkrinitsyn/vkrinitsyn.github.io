# 01-retired-node - retirement protects what is written next, and says so

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are case K13 of
`yt-cluster-lite/tests/topology/34_skv_store.sh`, a public script (PolyForm
Noncommercial), read from its text. The script is **not in the nightly** - the
suite's own index lists it as not yet run there - so no recorded run of it was
read for this book.
**Requires:** to read: nothing. To run: the same as
`ex/p3/01-backup-is-ciphertext/` - the `yt-cluster-lite/tests` repository, a Docker
host with the topology fixture up, a build with the secret store - and the
script's earlier cases, because K13 retires a node from a store that K3 to K12
made and filled.

**Chapter:** 3.01, *A threat model for a multi-writer cluster*
**Supports:** the section *A retired node keeps what it has already read* -
both halves of the asymmetry, and the sense in which the public sentence that
the master key is "revoked with a retired node" is true.

## What it shows

One command, `ytctl --skv-retire <uuid>`, run on the leader against one
follower, and what the rest of the cluster and the retired node each hold
afterwards.

| what the script asserts | which half | status |
|---|---|---|
| the command reports the node retired and a new master key version published | the command | **tested**, not in the nightly |
| the command prints the converse: the node can still open every envelope it already has | the half that stays | **tested**, not in the nightly |
| the node's approval record, its public key and every wrap made for it are gone | the half that goes | **tested**, not in the nightly |
| its key is listed as revoked | the half that goes | **tested**, not in the nightly |
| every other node holds the new version | the half that goes | **tested**, not in the nightly |
| the retired node does not hold it | the half that goes | **tested**, not in the nightly |
| a value put after the retirement does not read on the retired node | the half that goes | **tested**, not in the nightly |
| approved again, the node holds the new version, and its revocation entry goes with the new approval | re-admission | **tested**, not in the nightly |

The second row is the one to dwell on. The script does not merely tolerate the
converse; it fails if the command does not print it. The asymmetry is part of
the interface, said to the operator at the moment it matters, rather than a
property somebody discovers later.

What the converse means in practice is the chapter's point: rotating the master
key protects values written after the rotation. Protecting the values the node
already read means changing them - the database password, the API token - and
no command of the store can do that for the operator.

## How to run it

As `ex/p3/01-backup-is-ciphertext/`: K13 runs inside the same script, after
the rotation of K12, so the version it publishes is the third.

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
```

## What to look for

- **The converse line in the command's own output.** It is the one assertion
  about what the command says rather than what it does.
- **The read that fails on the retired node.** It is a value put after the
  retirement; nothing in the script tries the values put before it, because
  those still open there, by design.

## What it cannot show

- **That the old values were changed.** No script can show an operator
  rotating a downstream password; the converse is printed so that a person
  does it.
- **The app key.** Retirement acts on the master key and the node's approval.
  The app key reached the box out of band and cannot be taken back in-band; the
  reason two keys exist is chapter 3.03's.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, case K13 as its header lists it;
`topology/README.md` for "not in the nightly yet". The public sentence
qualified is `yt/pillars.md` pillar 23.
