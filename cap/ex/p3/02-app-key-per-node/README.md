# 02-app-key-per-node - a store and its certificates, with no two nodes sharing an app key

**Class: Verified** - the lines quoted below are assertions S1 and S2 of
`yt-cluster-lite/tests/hier/15_store.sh`, a public script (PolyForm Noncommercial)
that the nightly's `hier` suite runs right after bringing its fixture up
(`hier/run_all.sh`). The output shown is the nightly's own log of the run
`20261204-080407`, suite `hier`, build 1.21.11, trimmed where marked. Nothing
was run on the authoring machine.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the hierarchical fixture - eleven nodes in three
clusters - and the cluster's package built for it.

**Chapter:** 3.02, *The chain of protection*
**Supports:** the section *The app key vouches for nothing across nodes* - that
the app key is a node's own key and not the cluster's shared secret, so that
nothing a node is given by another node, and nothing it proves to one, is
under it.

## What it shows

The hierarchical fixture starts every node with an app key of its own. Its
bring-up script says so in its header: node *n* runs with a passphrase made
from a fixture prefix and the node's own name, "an instance's own key, shared
with no other node or cluster". No two of the eleven nodes hold the same app
key, and no node holds another's.

On that fixture, `15_store.sh` sets the secret store up the way an operator
does, in each of the three clusters, and then turns the transport on.

| case | what the script does | what it asserts | status |
|---|---|---|---|
| S1 | in each cluster: `skv_secrets` on, genesis on the leader, every other node's key approved | every node of every cluster holds master key version 1 | **tested** |
| S2 | `peer_tls` on in every cluster | every node holds a certificate of its own cluster's CA, version 1 | **tested** |

Read against the fixture, the two cases make the section's point by
construction. A node of the store got its wrap of version 1, and later its
certificate, from another node of its cluster. If either were sealed under the
app key, or needed the app key to be the same on both ends, S1 or S2 would
fail on this fixture, where the app keys all differ. Both pass. What the
approval and the wrap rest on is the node's own key pair and the operator's
approval of its fingerprint, which is what the section says.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `hier`. The node uuids, fixture
values, are cut; nothing else is changed.

```
───────── 15_store.sh ─────────
== hier store: every cluster on the secret store and TLS, the links set up with ytctl ==
  approved [uuid trimmed]
  approved [uuid trimmed]
  OK   S1 upper: the store on, genesis on u2, every node approved: all hold v1
  approved [uuid trimmed]
  approved [uuid trimmed]
  approved [uuid trimmed]
  OK   S1 east: the store on, genesis on a1, every node approved: all hold v1
  approved [uuid trimmed]
  approved [uuid trimmed]
  approved [uuid trimmed]
  OK   S1 west: the store on, genesis on b3, every node approved: all hold v1
  OK   S2 upper: every node holds its certificate of v1
  OK   S2 east: every node holds its certificate of v1
  OK   S2 west: every node holds its certificate of v1
  [... 24 OK lines trimmed: the links, S3 to S6 - see
       ex/p3/02-linked-clusters/ ...]
  ---- 30 passed, 0 failed ----
── 15_store.sh: PASS
```

Each `approved` line is the operator's approval of one node's key on its
cluster's leader: two in the upper cluster of three, three in each lower
cluster of four. The leader itself was wrapped for at genesis.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `hier/`, with
`YT_CLUSTER_DEB` naming the package to test:

```sh
./00_build.sh && ./run_all.sh
```

That is what the nightly's `hier` suite runs. `run_all.sh` brings the three
clusters up and runs `15_store.sh` first, because every script after it needs
a link, and a link needs the store.

## What to look for

- **`all hold v1` in each cluster.** Every node but the leader holds the
  version from a wrap another node made for its key, on a fixture where no two
  app keys match.
- **S2 after S1.** The certificates come from each cluster's own CA, whose key
  is sealed under the master key version, not under any node's app key.

## What it cannot show

- **The join proof of a runtime joiner.** The fixture's nodes are cold-start
  members, so the challenge a runtime joiner signs is not exercised here; it is
  the public join test's, shown in `ex/p3/01-admission/`, on a fixture whose
  nodes do share one app key.
- **The daemon refusing an operator's call that carries no MAC.** That check is
  local to a node. The only public assertion near it is
  `topology/34_skv_store.sh` K8, which runs the command-line tool without the
  app key and asserts that the tool refuses a put before anything is sent: the
  tool's side, not the daemon's. The daemon's refusal is **shipped**, with no
  public check.
- **Whether a real installation gives every node its own app key.** This
  fixture does; the topology fixture of the other examples gives all its nodes
  the same one. Both run.

## Source

`yt-cluster-lite/tests/hier/15_store.sh`, cases S1 and S2 as its header lists them;
`hier/10_up.sh` and `hier/env.sh` for the app key each node starts with;
`hier/run_all.sh` for the order. The log is the nightly's record of run
`20261204-080407`, suite `hier` (111 passed, 0 failed; this script 30 passed,
0 failed), as chapter 3.19 reads it.
