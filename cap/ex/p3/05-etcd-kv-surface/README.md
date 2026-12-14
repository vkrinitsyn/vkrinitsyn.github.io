# 05-etcd-kv-surface - the key-value API a consumer already speaks, outside `/secret/`

**Class: Verified** - the lines quoted below are the assertions of
`yt-cluster-lite/tests/topology/93_etcd.sh`, a public script (PolyForm
Noncommercial) that the nightly runs in the third part of its topology suite
(`topology/run_a.sh`, `PART_3`). The output shown is the nightly's own log of
the run `20261204-080407`, suite `topology-3`, build 1.21.11, trimmed where
marked. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the topology fixture of seven nodes, the
cluster's package, and the small etcd client the script stages into the
nodes (its header says how it is built).

**Chapter:** 3.05, *SecretKV on the etcd KV*
**Supports:** the section *"SecretKV" names a mirror; the store is a config
table* - the `etcds` column of its table: an ordinary key written on one node
is sent to the peers and read on another, so the key-value server is a shared
store of its own and not the place a durable key belongs. And the chapter's
opening line, that a consumer reads through the etcd key-value API it already
speaks.

## What it shows

The fixture runs with the secret store off. What this script exercises is the
plain etcd v3 surface a node serves on its own peer port, asked by a client
built on the ordinary Rust etcd client and nothing of `etcds` itself, so what
it sees is what any etcd tool would see.

| what the script does | what it asserts | the chapter's status |
|---|---|---|
| asks the node for its status | the surface answers, and names `etcds` | **tested** |
| puts, gets, ranges and deletes keys on one node | the round trip works; an absent key is reported as absent, not as an error | **tested** |
| reads, on a second node, the key the first one wrote | the key is there: a put is sent to every peer | **tested** |
| watches a prefix while a key is put under it | the change is streamed as it happens | **tested** |
| pauses the second node for one put, then puts again | the late node gets the next put, and the writer says it brought a peer back | **tested** |

The third and fifth rows are the chapter's point. Outside `/secret/` the
key-value server is a store that any node writes and every peer receives, with
its own rules for a late peer; the configuration table has a single writer, a
quorum and repair. The store keeps its one durable copy in the table and gives
`etcds` only a mirror, written by each node from its own rows and never sent to
a peer.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `topology-3`. Two lines about the
fixture's own client are trimmed, and the name of the setting that turns the
surface on is cut, as marked; nothing else is changed.

```
───────── 93_etcd.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== etcd: the v3 key-value surface, from an ordinary etcd client ==
  [... 2 lines trimmed: the fixture's etcd client staged onto the 7 nodes,
       and checked to run there ...]
  OK   the cluster has a leader (n1)
  writer=n1  reader=n2
  OK   [setting cut] is on for n1
  OK   etcd status answers on n1: version=rust etcds/0.25.2 registry/2 dbsize=7
  OK   a key written on n1 reads back on n1
  OK   a prefix range returns both keys (2)
  OK   a missing key is reported as absent (rc 3), not as an error
  OK   a deleted key is gone
  OK   n2 sees the key n1 wrote - the kv propagates across the cluster
  watching /yxtest/3735408/w on n1 while writing to it...
     watch output: PUT	/yxtest/3735408/w/1	streamed watch: 1 event(s) 
  OK   the watch streamed the change as it happened (1 event(s))
  n2 frozen while n1 writes one key...
  OK   a node late for one put gets the next: put 2 after it, on n2
  OK   n1 says so: 0 not online; 1 brought back
  OK   every node holds every peer online
  [... 1 line trimmed: the note that the surface is off by default and the
       fixture turns it on ...]
  ---- 14 passed, 0 failed ----
── 93_etcd.sh: PASS (75 s)
```

The suite's total for that run is 473 passed, 0 failed.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up:

```sh
../nightly/locked.sh ./run_a.sh 93_etcd.sh
```

## What to look for

- **`n2 sees the key n1 wrote`.** The surface is a cluster key-value store,
  not a per-node one. That is right for discovery and configuration, and it is
  the reason the store does not live there: a broadcast store cannot make two
  requests publish one version.
- **The late node.** A peer that missed a put is brought back by its
  embedder, and gets the puts after it. That is the broadcast's own recovery,
  not the configuration table's repair against the majority.
- **No `/secret/` here.** The store is off in this fixture. The same surface,
  with the store on, keeps `/secret/` local, answers it to local callers only
  and refuses every client write under it; that is the chapter's
  *`/secret/` is local, read-only, and never broadcast*.

## What it cannot show

- **The rest of the table's `etcds` column.** That the last write a node
  receives wins, that the keys are in memory only so a cluster that stops
  entirely starts empty, and that a starting node loads the first answering
  peer's keys are **shipped**, from `etcds`' own documentation; no case here
  asserts them.
- **The mirror.** With the store off there is none. The mirror's refusals to a
  remote caller are cases of the store's own script, described in
  `ex/p3/01-backup-is-ciphertext/` and not in the nightly.
- **A consumer of `/secret/`.** The one consumer that reads the mirror is the
  proxy, and no public test is aimed at its reads.

## Source

`yt-cluster-lite/tests/topology/93_etcd.sh`, its five numbered assertions as its
header lists them; `topology/run_a.sh` for `PART_3`; the nightly's log
`logs/20261204-080407/topology-3.log` for the run.
