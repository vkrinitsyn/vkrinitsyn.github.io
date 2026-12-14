# 02-linked-clusters - one master key per cluster, and trust in a CA across the links

**Class: Verified** - the lines quoted below are assertions of two public
scripts (PolyForm Noncommercial) of the nightly's `hier` suite:
`yt-cluster-lite/tests/hier/15_store.sh`, cases S3 to S6, and
`yt-cluster-lite/tests/hier/80_skv_link_tls.sh`, cases H7 to H9. The output shown is
the nightly's own log of the run `20261204-080407`, suite `hier`, build
1.21.11, trimmed where marked. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the hierarchical fixture - an upper cluster of
three nodes and two lower clusters, east and west, of four each - and the
cluster's package built for it.

**Chapter:** 3.02, *The chain of protection*
**Supports:** the section *Off unless configured, mandatory for a hierarchy* -
that each cluster has its own master key and none crosses a link; that what
crosses is trust in a CA, the upper countersigning a lower's CA once it is
approved on the upper's leader; that the lower pins the upper's root; that a
lower's rotation is countersigned again by continuity; and that a hierarchy
runs on the store and the transport together.

## What it shows

`15_store.sh` first gives each of the three clusters its own store - genesis on
each cluster's own leader, shown in `ex/p3/02-app-key-per-node/` - and then
sets the links up with `ytctl` from both ends, the way an operator does.
`80_skv_link_tls.sh` then checks what holds across the links and rotates a
lower cluster and the upper one.

| case | what is asserted | status |
|---|---|---|
| S3 | `ytctl --link-lower` on the upper leader prints the upper's root, its CA of version 1, and the line the lower's operator runs | **tested** |
| S3 | a lower cluster's sign-in to the upper is refused until its CA is approved | **tested** |
| S3 | `ytctl --link-upper` on each lower leader prints the approval the upper's operator runs, and every lower node pins the upper's root | **tested** |
| S4 | an approval of east's CA that names west's key is refused; each lower's CA approved on the upper leader with the printed line | **tested** |
| S5 | each lower's CA is countersigned by the upper, the upper's root held on every node | **tested** |
| S5 | east and west, neighbours under the same upper, hold no approval request for each other and sign in to each other | **tested** |
| S6 | every cluster requires TLS, its links included | **tested** |
| H7 | a plaintext peer call from a lower leader to an upper node is refused | **tested** |
| H8 | east rotates: its version 2 and a new CA, countersigned by continuity with no operator; its version 1 retired; the upper revokes east's old CA key | **tested** |
| H9 | the upper rotates, and retires its version 1 only once both lowers hold a CA countersigned by the new one; each lower holds the upper's one live root; every cluster still requires TLS | **tested** |

Three rows carry the section's argument.

**H8 is one cluster rotating alone.** East publishes its version 2 and retires
its version 1 while the upper and west keep theirs. No master key moved
between clusters to do it; what the other clusters needed was a new
countersignature on east's new CA, and they got it by continuity - the
previous approved key signing the new CA - with no operator.

**S4 is the approval across a link as one comparison.** The upper's operator
approves a lower's CA by the fingerprint its own leader printed, and an
approval that names the other lower's key is refused - the same rule as a
node's approval, one level up.

**S5's neighbour rows are narrower than the release notes' sentence.** The
release notes say that neighbours cross-approve CAs. Here the two neighbours
share an upper, and the script asserts that neither leader holds an approval
request for the other: the upper's countersignature vouches for both. That is
the case this run shows; a pair of neighbours without a common upper is not in
the fixture.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `hier`. The uuids and
fingerprints, fixture values, are cut, and so are two parenthesised references
to the design document in the S3 and S5 lines; nothing else is changed.

```
───────── 15_store.sh ─────────
== hier store: every cluster on the secret store and TLS, the links set up with ytctl ==
  [... 14 lines trimmed: S1 and S2, the store and certificates in each
       cluster - see ex/p3/02-app-key-per-node/ ...]
  OK   S3 --link-lower eastc on the upper leader prints its root and the lower's line
  OK   S3 --link-lower westc on the upper leader prints its root and the lower's line
  OK   S3 the root it printed is the upper's CA v1 (yt_info X @ca/1)
  OK   S3 the upper leader u2 holds the CA of both lower clusters for approval
  OK   S3 east's sign-in is refused until its CA is approved [ref. cut] - 10 line(s) on a1
  OK   S3 --link-upper on east's leader prints the approval: ytctl --skv-approve [uuid trimmed] --fingerprint SHA256:[trimmed]
  OK   S3 every east node pins the upper's root (Z top.root)
  OK   S3 west's sign-in is refused until its CA is approved [ref. cut] - 12 line(s) on b3
  OK   S3 --link-upper on west's leader prints the approval: ytctl --skv-approve [uuid trimmed] --fingerprint SHA256:[trimmed]
  OK   S3 every west node pins the upper's root (Z top.root)
  OK   S4 an approval of east naming west's key is refused
  OK   S4 the operator approved east's CA on the upper leader
  OK   S4 the operator approved west's CA on the upper leader
  OK   S5 east: its CA countersigned by the upper cluster, the upper's root held on every node
  OK   S5 west: its CA countersigned by the upper cluster, the upper's root held on every node
  OK   S5 the upper recorded both approvals (K ca:<az>)
  OK   S5 --link-neighbor on east's leader prints west's line and the approval
  OK   S5 east's leader holds no approval request for its neighbour westc [ref. cut]
  OK   S5 east signed in to its neighbour westc
  OK   S5 west's leader holds no approval request for its neighbour eastc [ref. cut]
  OK   S5 west signed in to its neighbour eastc
  OK   S6 upper requires TLS, its links included
  OK   S6 east requires TLS, its links included
  OK   S6 west requires TLS, its links included
  ---- 30 passed, 0 failed ----
── 15_store.sh: PASS
  [... trimmed: the six scripts between, 20_relations.sh to
       70_failover.sh ...]
───────── 80_skv_link_tls.sh ─────────
== skv link TLS: the upper cluster's CA countersigns each lower cluster's CA ==
  OK   H7 a plaintext peer RPC from the lower leader a4 to u1 is refused
  OK   H8 east rotates: v2 and its CA published
  OK   H8 east's new CA countersigned by continuity - no operator
  OK   H8 east retired its v1
  OK   H8 ...and the upper revoked east's old CA key (the new one works)
  OK   H8 east still requires TLS
  OK   H9 the upper rotates: v2 and its CA published
  OK   H9 the upper retired its v1 - once both lower clusters were countersigned by v2
  OK   H9 east holds the upper's one live root
  OK   H9 east: every node still countersigned
  OK   H9 west holds the upper's one live root
  OK   H9 west: every node still countersigned
  OK   H9 upper still requires TLS
  OK   H9 east still requires TLS
  OK   H9 west still requires TLS
  ---- 15 passed, 0 failed ----
── 80_skv_link_tls.sh: PASS
```

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `hier/`, with
`YT_CLUSTER_DEB` naming the package to test:

```sh
./00_build.sh && ./run_all.sh
```

That is the nightly's `hier` suite: it brings the eleven nodes up and runs
`15_store.sh` first and `80_skv_link_tls.sh` last, with the relation, quorum,
dial, table, neighbour and failover scripts between them. The store and TLS
stay on to the end; a hierarchy cannot run without them.

## What to look for

- **`east retired its v1` beside `the upper rotates`.** Two clusters rotate
  their own master keys at different moments, each retiring its own version 1.
  A master key is a cluster's, linked or not.
- **`the upper retired its v1 - once both lower clusters were countersigned
  by v2`.** The upper's old CA stays until every lower can chain to the new
  one, so no lower is left holding a root that no longer signs.
- **H7.** Across a link, as inside a cluster once TLS is required, a plaintext
  peer call is refused.

## What it cannot show

- **That a link is refused when either cluster lacks the store or TLS.** The
  scripts' headers state the rule and set the fixture up to satisfy it; no case
  tries a link without them. That refusal is **shipped**, stated in the 1.19.0
  release notes, with no public assertion.
- **A split or a combine.** Neither is in these two scripts.
- **The single-use challenge a lower signs in with.** The run shows the
  sign-in refused before approval and working after it; the challenge itself
  is not asserted.
- **That this is the build a reader has.** The run is one nightly's, on
  1.21.11; that run passed this suite and did not publish, because other
  suites failed.

## Source

`yt-cluster-lite/tests/hier/15_store.sh`, cases S3 to S6, and
`hier/80_skv_link_tls.sh`, cases H7 to H9, as their headers list them;
`hier/run_all.sh` for their order. The log is the nightly's record of run
`20261204-080407`, suite `hier` (111 passed, 0 failed; `15_store.sh` 30 passed
and `80_skv_link_tls.sh` 15 passed, none failed), as chapter 3.19 reads it.
`release-notes/1.19.0.md` for the neighbour sentence and the link rule.
