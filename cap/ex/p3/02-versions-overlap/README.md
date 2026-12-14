# 02-versions-overlap - a rotation in which two versions live side by side

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are case K12 of
`yt-cluster-lite/tests/topology/34_skv_store.sh`, a public script (PolyForm
Noncommercial), read from its text. The script is **not in the nightly**: the
suite's own index lists it as not yet run there, and no group of
`topology/run_a.sh` names it. So no recorded run of it was read for this book.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host with the topology fixture up, a build with the secret store, and
the script's earlier cases, because K12 rotates a store that K3 to K11 made,
filled and had every node approved into.

**Chapter:** 3.02, *The chain of protection*
**Supports:** the section *No chain: `MK_(n+1)` is never sealed under `MK_n`* -
that versions overlap rather than replace one another: a rotation publishes a
new version, re-seals the envelopes under it, and retires the old one, while
reads go on.

## What it shows

One command, `ytctl --skv-rotate`, run on the leader while a background loop
reads one value on every node once a second. The script shortens the overlap to
20 seconds first, so the old version can be retired within the test.

| what the script asserts | status |
|---|---|
| the command reports version 2 published | **tested**, not in the nightly |
| a second rotation, asked while the first runs, is refused as in progress | **tested**, not in the nightly |
| every node holds version 2 | **tested**, not in the nightly |
| the store's envelope is re-sealed under version 2 | **tested**, not in the nightly |
| version 1 is retired: its canary is gone, and so is every wrap of it made for a node | **tested**, not in the nightly |
| every node dropped version 1 and holds version 2 only | **tested**, not in the nightly |
| every read on every node during the rotation returned the value | **tested**, not in the nightly |

The last row is the overlap seen from outside. The value was re-sealed from
version 1 to version 2 while nodes were reading it, and no read failed: a node
held both versions for as long as an envelope named the old one.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up and a build that carries the store:

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
```

`run_a.sh`'s own comment gives that form for one script on a running fixture.
The script runs K1 to K15 in order and changes the fixture's master key as it
goes; it is not a read-only check.

## What to look for

- **The refused second rotation.** Rotation is one at a time; a version cannot
  be published over one that is still being rolled out.
- **The wrap count that excludes the recovery wrap.** The script counts the
  wraps of version 1 made for nodes, and asserts that none is left.
- **The reader's tally.** Forty-five rounds of reads on every node, and the
  case fails on one failed read.

## What it cannot show

- **The order.** The chapter says the re-seal waits until every member the new
  version was wrapped for reports holding it, and that the old version is
  retired only after that and the overlap. The script observes the end state -
  every node on version 2, version 1 gone - and does not assert that the steps
  happened in that order or that the overlap was waited out. The order is
  **shipped**, as the design states it.
- **The recovery wrap kept.** The genesis this script made in K3 had no
  recovery key, so there is no recovery wrap of version 1 to keep; the script
  only leaves it out of its count. That a retired version's recovery wrap may
  be kept is **shipped**, with no public check.
- **More than one value.** At K12 the store holds one value, so "every
  envelope re-sealed" is shown on one.
- **That `MK_(n+1)` is not sealed under `MK_n`.** That is a property of what
  is never written, and no script searches for it; it is **shipped**, the
  design's rule.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown. A rotation retiring a version 1 does run in the nightly, in a
  lower cluster of the hierarchy: `ex/p3/02-linked-clusters/`, case H8.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, case K12 as its header lists it;
`topology/README.md` for "not in the nightly yet"; `topology/run_a.sh`, whose
four parts do not list it.
