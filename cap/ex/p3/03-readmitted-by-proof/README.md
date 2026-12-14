# 03-readmitted-by-proof - an approved member restarts and comes back with no operator

**Class: Verified** - the lines quoted below are case 11 of
`yt-cluster-lite/tests/topology/98_skv_join.sh`, the public join test (PolyForm
Noncommercial), in the third part of the nightly's regular topology group
(`topology/run_a.sh`, `PART_3`). The output shown is the nightly's own log of
the run `20261204-080407`, suite `topology-3`, build 1.21.11, trimmed where
marked. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the same as `ex/p3/01-admission/` -
the `yt-cluster-lite/tests` repository, a Docker host able to bring up the
seven-node topology fixture, and the cluster's package built for it.

**Chapter:** 3.03, *Master key against node key*
**Supports:** the section *A restart needs nothing from the network*, its
second half: with the join gate on, a member whose key was approved does not
promote itself on a restart; it asks to follow, and the leader re-admits it by
the proof of its approved key, with no operator.

## What it shows

`ex/p3/01-admission/` walks the same script from a refused joiner to an
approved one, and trims case 11 from its log. This example is that case. By
the time it runs, the subject node's key is approved: the leader holds the
record of its fingerprint, and the node holds the note of the key the grant
named.

| what the script does | what it asserts | status |
|---|---|---|
| restarts the subject node's container, the gate still on | the node's own log says it is asking to follow, to be re-admitted - it did not take its place by itself | **tested** |
| watches the leader | the leader's log says it re-admitted the node by its proof, and the leader sees it as a member again - no operator act between the restart and this line | **tested** |

A restart under the gate is not a new admission. Nobody approves anything:
the node's possession of the key the leader already recorded is the whole
argument, checked against the leader's own record.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `topology-3`. The node uuid and
the fingerprint, both fixture values, are cut; nothing else is changed.

```
───────── 98_skv_join.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== skv join: a runtime joiner is admitted only on proof ==
  leader is n1, subject is n6 ([uuid trimmed])
  [... 28 lines trimmed: cases 1 to 9, the subject refused, approved and
       admitted - see ex/p3/01-admission/ ...]
  OK   the leader recorded K <uuid> = the fingerprint the J row showed
  OK   the K row reached a follower (n2)
  OK   a follower cannot rewrite the approved key (on n2)
  OK   a follower's rewrite does not reach the leader either
  OK   11 the restarted subject came back by asking to follow, not by itself
  OK   11 ...re-admitted by the proof of its approved key, a Follower again - no operator
  [... 13 lines trimmed: case 12, an approval surviving a change of leader,
       and the cluster restored ...]
  ---- 41 passed, 0 failed ----
── 98_skv_join.sh: PASS (338 s)
```

The four lines before case 11 are the state it starts from: the approved
fingerprint recorded by the leader, replicated, and not rewritable by a
follower.

## How to run it

As `ex/p3/01-admission/`, in a clone of `yt-cluster-lite/tests`, on a Docker
host, from `topology/`:

```sh
YX_GROUP=regular YX_PART=3 ./run_a.sh
```

## What to look for

- **"not by itself".** The first line of case 11 fails if the restarted node
  took its place without asking - the behaviour a never-approved roster member
  still has.
- **"no operator".** Between the restart and the second line the script
  approves nothing.

## What it cannot show

- **The proof under the master key.** With the store on, a returning member
  also proves that it holds the current master key version. This fixture runs
  no genesis - the script's own header leaves the master key to another
  script - so the proof here is of the approved key alone. The master-key
  proof is **shipped**, with no public test aimed at it.
- **That the restarted node holds its versions again.** With no master key
  there is nothing to hold. The leader holding version 1 again at boot is
  `topology/34_skv_store.sh` K10, not in the nightly, described in
  `ex/p3/02-genesis-and-canary/`.
- **A pause.** The chapter's paused member is re-admitted on resume the same
  way; no public script aims at a pause - **shipped**.
- **A never-approved member coming back by itself.** No case restarts a
  cold-start member with the gate on - **shipped**.

## Source

`yt-cluster-lite/tests/topology/98_skv_join.sh`, case 11 as its header lists it, and
its header's note that the master key is not provisioned here;
`topology/run_a.sh`, `PART_3`, for its place in the nightly. The log is the
nightly's record of run `20261204-080407`, suite `topology-3` (473 passed, 0
failed; this script 41 passed, 0 failed), as chapter 3.19 reads it.
