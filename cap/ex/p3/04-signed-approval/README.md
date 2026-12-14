# 04-signed-approval - the leader signs, the row records, and a new leader asks again

**Class: Verified** - the lines quoted below are cases 9 and 12 of
`yt-cluster-lite/tests/topology/98_skv_join.sh`, the public join test (PolyForm
Noncommercial), in the third part of the nightly's regular topology group
(`topology/run_a.sh`, `PART_3`). The output shown is the nightly's own log of
the run `20261204-080407`, suite `topology-3`, build 1.21.11, trimmed where
marked. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the same as `ex/p3/01-admission/` -
the `yt-cluster-lite/tests` repository, a Docker host able to bring up the
seven-node topology fixture, and the cluster's package built for it.

**Chapter:** 3.04, *Admission, mutual TLS and the cluster's own CA*
**Supports:** the section *The approval is a signed row, written as SQL on the
leader* - that `yt_approve` has the leader sign the approval of the entry it
holds and then writes the row; that a value someone typed is refused because
it does not verify; that nothing reads the row to admit anyone; and that after
a change of leader a pending entry keeps its challenge while an approval signed
under the old leader's process key has to be given again.

## What it shows

`ex/p3/01-admission/` walks the same script from a refused joiner to an
approved one and trims most of case 9 and all of case 12 from its log. This
example is those two cases, the ones about the approval itself.

| what the script does | what it asserts | status |
|---|---|---|
| waits for a pending entry with at least 30 s left | the entry names the offered key, `SHA256:` and a fingerprint, not a dash; the row is on a follower too | **tested** |
| runs the command-line tool's approve command on a follower | refused: not the leader | **tested** |
| asks the leader to sign (`yt_info('J!:<uuid>')`) | it signs; the key id printed is `local`, the leader's own process key, because this fixture makes no master key | **tested** |
| changes one character of that signature's MAC - one bit - and writes the row | the trigger refuses it: it does not verify; nothing is armed; the row is as it was; the node is still held | **tested** |
| `select yt_approve('<uuid>')` on the leader | the approval is recorded, the node a follower within 120 s, the row gone, the approved-key record equal to the fingerprint the row showed, and not rewritable from a follower | **tested** |
| case 12: holds the node off the network, approves it on the leader, moves the leadership | the approval reached the next leader; the next leader took the rows over and holds the entry with its challenge and expiry unchanged, **not armed** | **tested** |
| approves again under the new leader, brings the node back | the new leader admits it, its challenge unchanged | **tested** |

Two rows carry the section's argument.

**The typed approval is the leader's own signature, damaged by one bit.** It
has every field right - the key id, the challenge, the expiry, the uuid, the
fingerprint - and differs from a value the leader would accept only in its
MAC. The trigger hands it to the leader, the leader checks it against its own
entry, and the write is refused. A row that looks right admits nothing; the
leader's check of its own signature is the decision.

**Case 12 shows the process-key half of a leader change, not the master-key
half.** With no master key, the approval is signed under a key of the old
leader's process, which no other node holds. The new leader adopts the entry -
the same challenge, so the joiner is not challenged afresh - and does not arm
it; the operator approves again. Under a master key the approval itself would
carry over, because the next leader can verify it. That half is not in this
fixture.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `topology-3`. The node uuid, the
fingerprint and one node address, fixture values, are cut, and so is the body
of one call's answer; nothing else is changed.

```
───────── 98_skv_join.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== skv join: a runtime joiner is admitted only on proof ==
  leader is n1, subject is n6 ([uuid trimmed])
  [... 16 lines trimmed: cases 1 to 8b - 14 OK lines, the "skv on" progress
       line and one note; see ex/p3/01-admission/ ...]
  OK   a pending J row with time left to approve
  OK   the subject offered its node key: the row names SHA256:[trimmed], not '-'
  OK   the pending row reached a follower (n2): a next leader holds it
  OK   ytctl --skv-approve on a follower is refused: not the leader
  OK   yt_info('J!:<uuid>') on the leader signs the approval (local)
  OK   a typed approval is refused by the trigger: it does not verify
  OK   nothing armed: yt_info('J:<uuid>') still refuses
  OK   the refusals leave the J row as it was
  OK   the subject is still held after the refused approvals
  OK   select yt_approve('<uuid>') on the leader recorded the approval
  OK   the approved subject reached Follower within 120 s
  OK   the J row is gone once the approval was consumed
  OK   the leader recorded K <uuid> = the fingerprint the J row showed
  OK   the K row reached a follower (n2)
  OK   a follower cannot rewrite the approved key (on n2)
  OK   a follower's rewrite does not reach the leader either
  [... 2 lines trimmed: case 11, the restart door; see
       ex/p3/03-readmitted-by-proof/ ...]
  OK   12 the subject is a joiner again: a pending row
  n6 off the network
  OK   12 approved on the leader n1
  OK   12 the approval reached n2
  force-election to n2 ([address trimmed]): [... the call's answer, cut ...]
  (leader not settled: claimed by [nobody], named by 0)
  OK   12 the leadership moved from n1 to n2
  OK   12 the new leader n2 took the J rows over
  OK   12 n2 holds the subject's entry with its challenge, not armed: a local approval is given again
  n6 back on the network
  OK   12 approved again under n2
  OK   12 the new leader n2 admitted the subject, its challenge unchanged
  OK   cluster restored with skv off
  ---- 41 passed, 0 failed ----
── 98_skv_join.sh: PASS (338 s)
```

## How to run it

As `ex/p3/01-admission/`, in a clone of `yt-cluster-lite/tests`, on a Docker
host, from `topology/`:

```sh
YX_GROUP=regular YX_PART=3 ./run_a.sh
```

## What to look for

- **`(local)` after the leader's signature.** The key id. Here it names the
  leader's process key; with a master key it would name a version, and that is
  the difference case 12 turns on.
- **`it does not verify`.** The refusal names the MAC, not the shape of the
  value: the row was well formed.
- **`not armed: a local approval is given again`** beside **`its challenge
  unchanged`.** The entry survives the change of leader; the approval signed
  by the old leader's process does not.

## What it cannot show

- **An approval under the master key carried across a leader change.** The
  fixture runs no genesis, so every approval here is signed under a process
  key. That an approval signed under the current version stays armed for the
  next leader is **shipped**, with no public test aimed at it.
- **The other refusal reasons.** An expired challenge, another fingerprint,
  another challenge, a key id the leader does not hold and a missing signature
  are each a refusal in the design; this run exercises the bad MAC and the
  follower. The rest are **shipped**.
- **The sweep of an expired entry.** The script's own comment says the sweep
  is not timed here - **shipped**.
- **Whether an operator compared anything.** The script approves by SQL; see
  `ex/p3/01-admission/`.

## Source

`yt-cluster-lite/tests/topology/98_skv_join.sh`, cases 9 and 12 as its header lists
them, and the comments under case 12 on the key id; `topology/run_a.sh`,
`PART_3`, for its place in the nightly. The log is the nightly's record of run
`20261204-080407`, suite `topology-3` (473 passed, 0 failed; this script 41
passed, 0 failed), as chapter 3.19 reads it.
