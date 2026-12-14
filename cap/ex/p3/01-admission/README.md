# 01-admission - the join gate, from a refused joiner to an approved one

**Class: Verified** - every line quoted below is an assertion of
`yt-cluster-lite/tests/topology/98_skv_join.sh`, a public script (PolyForm
Noncommercial) in the third part of the nightly's regular topology group
(`topology/run_a.sh`, `PART_3`). The output shown is the nightly's own log of
the run `20261204-080407`, suite `topology-3`, build 1.21.11, trimmed where
marked. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the seven-node topology fixture, and the
cluster's package built for it.

**Chapter:** 3.01, *A threat model for a multi-writer cluster*
**Supports:** the section *Admission is the boundary, and an approval is one
comparison* - that a runtime joiner is held until an operator approves its key,
that the pending entry names the offered key by fingerprint, and that the first
three things the comparison buys - key substitution, a forged approval, a stale
approval - each have an assertion behind them. Also, in its first case, the
section *The default configuration has none of this*: with the gate off, a join
is unchallenged.

## What it shows

The script calls itself a gate that must be seen to gate. Every node of the
fixture is a cold-start member and is never challenged, so a suite that only
watched the cluster come up would report a working gate it never exercised. The
script therefore opens with a negative control: it turns the gate on, pauses
one follower, and asserts that the node is **not** let back in, before it
believes anything that follows.

What the chapter claims, against what the script asserts:

| the chapter's claim | the script's cases | status |
|---|---|---|
| with the gate off, nothing is asked | 1: the subject resumes, no pending row is written | **tested** |
| a runtime joiner is held out of the quorum and sent no history | 2: neither Follower nor Spare - Spare still receives replication | **tested** |
| the leader records a single-use challenge, an expiry and a `SHA256:` fingerprint | 3, 3b: the pending row's shape, a 32-byte challenge, the offered key named | **tested** |
| the challenge is stable while the node retries | 4: the same challenge 25 s later | **tested** |
| a trigger refuses an approval nobody armed | 5: an unarmed `ok` is not stored | **tested** |
| only the leader may write the join rows | 6: a follower stores no approval | **tested** |
| a hand-written approval admits nothing | 7: the row forced with the trigger off, the node still held | **tested** |
| an expired entry is swept | 8: a fresh pending row is written for the sweep - the TTL itself is not timed | **shipped** |
| the approval is SQL on the leader, and records the fingerprint the row showed | 9: refused on a follower, a typed value refused, `yt_approve` on the leader admits, `K <uuid>` equals the pending row's fingerprint | **tested** |
| an approved key re-admits its node with no operator | 11: a restart comes back through the gate by proof | **tested** |
| a pending entry survives a change of leader | 12: the next leader keeps the entry and its challenge; with no master key it does not arm the old leader's approval, and the operator approves again | **tested** |

Two rows deserve a closer look.

**Case 7 is the one the design rests on.** The configuration table replicates,
so a row saying `ok` could have come from anywhere. The script writes that row
itself, by the most direct route it has, and asserts the node is still held.
Admission is the leader's check of its own signature over its own entry; the
row is a record of the decision, not the decision.

**Case 8 is narrower than the chapter's sentence.** The script writes a fresh
pending row "to time the sweep against", and its own comment says the approval
TTL is not timed here. So the expiry is **shipped**, and what this run shows is
that a pending row exists to be swept, not that one was.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `topology-3`. The node uuid and
the fingerprint, both fixture values, are cut; nothing else is changed.

```
───────── 98_skv_join.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== skv join: a runtime joiner is admitted only on proof ==
  leader is n1, subject is n6 ([uuid trimmed])
  OK   skv off: the subject paused
  OK   skv off: the subject resumed unchallenged
  OK   skv off: no J row is written
  skv on: leader is n1, subject is n6 ([uuid trimmed])
  OK   skv on: the subject is not a Follower
  OK   skv on: the subject reached neither Follower nor Spare
  OK   a pending join row was written with a challenge and an expiry
  OK   the challenge is 32 bytes base64
  OK   the pending row names the offered key (SHA256:[trimmed])
  OK   the challenge survives the node's retries
  OK   an unarmed 'ok' was refused and nothing was stored
  OK   a follower cannot store an approval
  OK   a forged 'ok' row admits nothing: the arming is the decision
  OK   a fresh pending row was written
  note: no K row yet - the subject was never granted in this run
  OK   a follower cannot rewrite an approved key
  [... five lines trimmed: the pending row with time left, its fingerprint,
       its copy on a follower, the follower's approve refused, the leader's
       signature ...]
  OK   a typed approval is refused by the trigger: it does not verify
  OK   nothing armed: yt_info('J:<uuid>') still refuses
  OK   the refusals leave the J row as it was
  OK   the subject is still held after the refused approvals
  OK   select yt_approve('<uuid>') on the leader recorded the approval
  OK   the approved subject reached Follower within 120 s
  OK   the J row is gone once the approval was consumed
  OK   the leader recorded K <uuid> = the fingerprint the J row showed
  [... trimmed: three more OK lines of case 9, the K row on a follower; the
       2 OK lines of case 11 and the 8 of case 12, with 4 progress lines ...]
  OK   cluster restored with skv off
  ---- 41 passed, 0 failed ----
── 98_skv_join.sh: PASS (338 s)
```

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`:

```sh
YX_GROUP=regular YX_PART=3 ./run_a.sh
```

That is the nightly's third part: it brings the fixture up and runs the join
script among the others of `PART_3`, each from a restarted cluster. It takes
the host for some minutes and the join script alone for over five.

## What to look for

- **The first two OK lines after `skv on`.** Everything later in the log is
  believed because these two say the gate refused a node it could have let in.
- **`a forged 'ok' row admits nothing`.** The replicated row is not the
  authority. This is the line that lets the join rows replicate at all.
- **`the leader recorded K <uuid> = the fingerprint the J row showed`.** The
  key that is approved is the key the operator was shown, which is what makes
  comparing a fingerprint worth doing.

## What it cannot show

- **Whether an operator compared anything.** The script approves by SQL; the
  out-of-band comparison is a person's act, and an approval given without it is
  trust on first use whatever this log says.
- **The fourth thing the comparison buys** - that the master key is wrapped
  only for the approved key - has no assertion here: the master key needs a
  genesis this fixture does not run. It is **shipped**, with no public test
  aimed at it.
- **The transport.** The script's header states its own limit: a proof over a
  challenge shows possession of a key, not ownership of the connection, and the
  peer transport here is plaintext. `peer_tls` is not exercised by this script.
- **That this is the build a reader has.** The run is one nightly's, on 1.21.11;
  that run passed this suite and did not publish, because other suites failed.

## Source

`yt-cluster-lite/tests/topology/98_skv_join.sh`, cases 1 to 12 as its header lists
them; `topology/run_a.sh`, `PART_3`, for its place in the nightly. The log is
the nightly's record of run `20261204-080407`, suite `topology-3` (473 passed,
0 failed; this script 41 passed, 0 failed), as chapter 3.19 reads it.
