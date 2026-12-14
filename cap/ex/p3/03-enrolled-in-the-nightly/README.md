# 03-enrolled-in-the-nightly - members of a formed cluster enroll, are approved, and hold the key

**Class: Verified** - the lines quoted below are assertion S1 of
`yt-cluster-lite/tests/hier/15_store.sh`, a public script (PolyForm Noncommercial)
that the nightly's `hier` suite runs right after bringing its fixture up
(`hier/run_all.sh`), with the approval loop of `topology/skv_lib.sh` that it
calls. The output shown is the nightly's own log of the run
`20261204-080407`, suite `hier`, build 1.21.11, trimmed where marked. Nothing
was run on the authoring machine.
**Requires:** to read: nothing. To run: the same as
`ex/p3/02-app-key-per-node/` - the `yt-cluster-lite/tests` repository, a Docker
host able to bring up the hierarchical fixture of eleven nodes in three
clusters, and the cluster's package built for it.

**Chapter:** 3.03, *Master key against node key*
**Supports:** the section *How a node gets it: a wrap in a replicated row* -
the handoff from an offered key to a held version, with the operator's
approval as the one person's step - and the section *Two doors, one approval:
join and enroll*, for the third kind of member that never meets the join gate:
every node of a cluster that turned the store on after it formed.

## What it shows

The three clusters of the fixture are up and formed before this script runs.
S1 then does, in each cluster, what an operator does to start the store on a
running cluster, and nothing more.

| step | what the script does | the chapter's step | status |
|---|---|---|---|
| 1 | sets the join gate and `skv_secrets` on, as configuration rows | - | **tested** |
| 2 | runs genesis on the leader until it answers that version 1 is made | genesis on the leader, which wraps for the leader | **tested** |
| 3 | reads the pending entries on the leader and approves each one with the command-line tool's approve command; each approval prints one `approved` line | steps 1 to 3: the offer, the pending entry, the approval | **tested** |
| 4 | waits until every node of the cluster holds version 1 | steps 4 and 5: the proof, the wrap, the node opening it | **tested** |

Every node but the leader starts with no wrap, because genesis wraps only for
the leader and for keys already approved, and none is. None of them is a
joiner either: they are members of a formed cluster, so the gate never
challenges them. They reach the leader by the second door, enrollment, and the
operator's approval of each pending entry is what turns into a wrap. The
script asserts the end of that road - every node holds version 1 - not each
step on it; that the entries it approves are enrollments rather than joins is
read from the fixture's order, not asserted by a line.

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
  [... 27 OK lines trimmed: S2 to S6, the certificates and the links - see
       ex/p3/02-app-key-per-node/ and ex/p3/02-linked-clusters/ ...]
  ---- 30 passed, 0 failed ----
── 15_store.sh: PASS
```

Two approvals in the upper cluster of three nodes, three in each lower cluster
of four: one per node that is not the leader. The leader of each cluster has
no `approved` line because genesis wrapped for it.

## How to run it

As `ex/p3/02-app-key-per-node/`, from `hier/` in a clone of
`yt-cluster-lite/tests`, with `YT_CLUSTER_DEB` naming the package to test:

```sh
./00_build.sh && ./run_all.sh
```

## What to look for

- **No `approved` line for the leader.** Genesis wraps for the node it runs
  on; every other node is wrapped for only after an approval.
- **One `approved` line per remaining node.** The script approves pending
  entries as they appear and stops when every node holds the version; an entry
  approved for nothing, or a node held without one, would show as a count
  that does not match the cluster.
- **`all hold v1` after the approvals, not before.** The version reaches each
  node in its wrap, through the configuration table, once its key is approved.

## What it cannot show

- **The operator's comparison.** The script approves by uuid as entries
  appear; it does not compare the fingerprint the leader shows with the one
  the node prints. That comparison is a person's act - the chapter's last
  section says what an approval without it is.
- **The steps one by one.** The pending record, the node's proof, the record
  of the approved fingerprint and the kept public key, and the node's check of
  its wrap are not separate assertions here. The public script that asserts
  more of them is `topology/34_skv_store.sh` K11, which is not in the nightly;
  it is described in `ex/p3/02-lost-links/`.
- **A wrap refused for an unapproved key.** **Shipped**, with no public test
  aimed at it.
- **Timing.** The script waits in a polling loop with a timeout; no line
  times a handoff.

## Source

`yt-cluster-lite/tests/hier/15_store.sh`, case S1 as its header lists it;
`topology/skv_lib.sh` for the store's setup, genesis and the approval loop;
`hier/run_all.sh` for its place right after the fixture comes up. The log is
the nightly's record of run `20261204-080407`, suite `hier` (111 passed, 0
failed; this script 30 passed, 0 failed), as chapter 3.19 reads it.
