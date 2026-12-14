# 02-lost-links - a node without its wrap, a leader without the key, and every key lost

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are cases K3, K5 and K11 of
`yt-cluster-lite/tests/topology/34_skv_store.sh`, a public script (PolyForm
Noncommercial), read from its text; K14 of the same script is described in
`ex/p3/01-backup-is-ciphertext/` and only placed here. The script is **not in
the nightly** - the suite's own index lists it as not yet run there - so no
recorded run of it was read for this book.
**Requires:** to read: nothing. To run: the same as
`ex/p3/02-versions-overlap/`, and the script's earlier cases, because K11
works on the store K3 made.

**Chapter:** 3.02, *The chain of protection*
**Supports:** the section *What the loss of each link costs* - the three rows
of its table that have public tests: a node without its wrap, the leader
without the master key, and every node's `node.key` lost.

## What it shows

The table in the chapter has seven rows. Three of them are cases of this
script.

| row of the loss table | case | what is asserted | status |
|---|---|---|---|
| `node.key`, on one node, in its plainest form: no wrap for the node's key | K3 | a follower that has every store row and no wrap says version 1 is not held there, naming the missing wrap | **tested**, not in the nightly |
| the same | K5 | a value put on the leader is refused on that follower as not held there | **tested**, not in the nightly |
| the master key, on the leader | K11 | the leadership is moved, by the operator's forced election if needed, to a node genesis never wrapped for; that leader holds no key | **tested**, not in the nightly |
| the same | K11 | the keyless leader enrolls with itself, and each follower without the key enrolls too, recorded as an entry the operator reads | **tested**, not in the nightly |
| the same | K11 | a cluster write commits while every enrollment is pending: nobody is held out of the quorum | **tested**, not in the nightly |
| the same | K11 | a put on the keyless leader is refused, saying it does not hold the current master key | **tested**, not in the nightly |
| the same | K11 | approved on that leader, every node holds version 1 - the leader wrapped for by a member that held it - and every node reads the value | **tested**, not in the nightly |
| every approved node's `node.key` | K14 | every `node.key` deleted, no node holds the key; the leader recovers with the recovery key; the others enroll with new keys, are approved, and the value reads on every node | **tested**, not in the nightly; see `ex/p3/01-backup-is-ciphertext/` |

K11 is the row worth reading slowly. The leader is where the cluster's writes
are sequenced, and here it has no master key. The script shows what the loss
table says follows: the leader still records approvals - it is where they are
given - and refuses a put with its reason rather than sealing under nothing;
and the wrap it needs is written by a member that holds the key. That such a
member wraps only for a key its own rows record as approved is the design's
rule, **shipped**; the script shows the wrap arriving, not the rule refusing.

## How to run it

As `ex/p3/02-versions-overlap/`:

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
```

K11 prints which node led after K10's restart and, if that node already held
the key, moves the leadership before asserting anything.

## What to look for

- **K11's first check.** It asserts that the leader holds no key before it
  asserts anything about what follows, so the case cannot pass on a leader that
  happened to keep the key.
- **The cluster write during enrollment.** An enrolling node is not a pending
  joiner: it stays in the quorum while it waits for its wrap.
- **The reason on the refused put.** The loss table's "refused with a reason"
  is a line an operator reads, not a silent failure.

## What it cannot show

- **The other four rows.** An app key lost or changed on one node, the etcd
  mirror damaged, a wrap of the current version missing beside older ones, and
  every node restarted at once are the design's statements, **shipped**, with
  no public case; K10 restarts one node, not every node.
- **Rotations and wraps refused on the keyless leader.** K11 asserts the
  refused put; it does not try a rotation or a wrap there.
- **A loss to a thief.** These are links gone or wrong. What a retired node or
  a stolen backup gets is chapter 3.01's, in `ex/p3/01-retired-node/` and
  `ex/p3/01-backup-is-ciphertext/`.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, cases K3, K5, K11 and K14 as its
header lists them, and K11's own comments on the forced election;
`topology/README.md` for "not in the nightly yet".
