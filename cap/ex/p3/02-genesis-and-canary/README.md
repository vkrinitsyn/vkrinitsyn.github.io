# 02-genesis-and-canary - a master key made on the leader, and a node that knows at boot

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are cases K1 to K4 and K10 of
`yt-cluster-lite/tests/topology/34_skv_store.sh`, a public script (PolyForm
Noncommercial), read from its text. The script is **not in the nightly** - the
suite's own index lists it as not yet run there - so no recorded run of it was
read for this book.
**Requires:** to read: nothing. To run: the same as
`ex/p3/02-versions-overlap/` - the `yt-cluster-lite/tests` repository, a Docker host
with the topology fixture up, a build with the secret store. Every node of that
fixture runs with the app key, which the store needs.

**Chapter:** 3.02, *The chain of protection*
**Supports:** the section *Fail at boot, not at first read: the canary* - the
canary `ok` after genesis, the leader holding version 1 again after a restart,
by the canary, and a node without the key saying so and why. Also, from the
section *The four links inside the cluster, in order*, that a master key
version is made by the operator on the leader.

## What it shows

The script turns the store on in a running cluster and makes the master key.

| case | what is asserted | status |
|---|---|---|
| K1 | with the store just turned on, every node reports that there is no master key in this cluster yet | **tested**, not in the nightly |
| K2 | genesis asked of a follower is refused, naming the leader, and writes nothing | **tested**, not in the nightly |
| K3 | genesis on the leader makes version 1: the version row, a canary and a genesis record, the leader's own wrap and its approval record naming its key | **tested**, not in the nightly |
| K3 | the leader holds version 1, and its canary is `ok` | **tested**, not in the nightly |
| K3 | every node has the same store rows; a follower says version 1 is not held there, and names the missing wrap as the reason | **tested**, not in the nightly |
| K4 | a second genesis changes nothing: still version 1 | **tested**, not in the nightly |
| K10 | the leader, restarted, holds version 1 again from its own rows and key, its canary `ok`, and reads a value | **tested**, not in the nightly |

K3's follower is the chain stopping at a missing link, and saying where. At
genesis only the leader is wrapped for; a follower has every row of the store
and no wrap for its key, so it holds nothing, and what it reports is that, with
the name of the wrap it lacks - not an error at the first read.

K10 is the restart the canary is for. Nothing is fetched from another node: the
leader opens its own `node.key` with its app key, opens its own wrap from its
own copy of the table, checks the canary, and holds version 1 again.

## How to run it

As `ex/p3/02-versions-overlap/`:

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
```

K1 to K4 run first; K10 runs after the values of K5 to K9 are in the store.

## What to look for

- **K2 before K3.** Genesis is the leader's alone, and a follower's refusal
  names the leader, so the operator knows where to run it.
- **The follower's reason in K3.** The script fails unless the answer both says
  "not held" and names the wrap.
- **K10's canary line after the restart.** The version is held again because
  the canary opened, not because a value read.

## What it cannot show

- **A canary that fails.** No case replaces a node's `node.key` or corrupts a
  wrap and asserts the startup error naming the version; that case is in the
  design's test plan and in no script - **design**.
- **Two version-1 keys after a split.** The design's reasoning about two
  geneses healing, each half failing the other's canary, is **asserted**; no
  script creates it.
- **That the master key comes from the operating system's generator.** That is
  **shipped**, the design's statement; nothing here inspects the bytes.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, cases K1 to K4 and K10 as its
header lists them, and its preamble for "only the leader gets a wrap at
genesis"; `topology/README.md` for "not in the nightly yet".
