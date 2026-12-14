# 01-backup-is-ciphertext - what a copy of the database carries, and the search that checks it

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are those of
`yt-cluster-lite/tests/topology/34_skv_store.sh`, a public script (PolyForm
Noncommercial), read from its text. The script is **not in the nightly**: the
suite's own index lists it as not yet run there, and no group of
`topology/run_a.sh` names it. So no recorded run of it was read for this book,
and the class says so rather than borrowing the nightly's word.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the topology fixture, and a build with the secret
store. Every node of the fixture runs with the app key, which the store needs.

**Chapter:** 3.01, *A threat model for a multi-writer cluster*
**Supports:** the section *A stolen backup is ciphertext, and a search is how
that is checked* - the backup thief's row of the adversary table, and the line
the section draws between what is checked on the table's rows and what is
checked nowhere.

## What it shows

A database backup carries the configuration table, so it carries the sealed
envelopes, the wraps and the names. It does not carry `fs_dir`, where a node's
private key is, or the app key, which is the operator's. The claim that the
backup is therefore noise is a claim about bytes, and four cases of the script
check the part of it that can be checked from SQL.

| case | what the script does | what it asserts | status |
|---|---|---|---|
| K6 | puts a random value under a name, then searches the configuration table of **every** node for it, in values and in names | no row on any node contains the plaintext; the row that reached a follower is not the plaintext | **tested**, not in the nightly |
| K7 | lists the store through `yt_info('X')` and the command-line tool, then removes the value | the name and the version are listed, never the value; the removal reaches every node | **tested**, not in the nightly |
| K9 | lets the leader mirror the store's rows into its etcd under `/secret/`, then asks that etcd from another node | a remote get of the mirrored key is refused, and a remote range over everything returns no `/secret/` key | **tested**, not in the nightly |
| K14 | makes the master key with a recovery key, deletes every node's private key, recovers on the leader with the recovery key, approves the others again | every value sealed before the loss reads again | **tested**, not in the nightly |

K14 is the backup row's one exception, shown working: the holder of the
recovery key is the one holder for whom an old copy is not noise, by intent,
which is why that key is kept offline.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up and a build that carries the store:

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
```

`run_a.sh`'s own comment gives that form for one script on a running fixture.
The script turns the store on, runs K1 to K15 in order, and changes the
fixture's master key as it goes; it is not a read-only check.

## What to look for

- **K6 searches every node, not the one that sealed the value.** The value was
  put on the leader; the search is of each node's copy of the replicated table,
  which is what a backup of any one of them would hold.
- **K6's second line.** A follower has the row, and the row is not the value:
  the envelope replicated, the plaintext did not.
- **K9 is about the third place the rule counts as a database.** The etcd
  mirror holds the same envelopes; what is asserted is that another node cannot
  read even those.

## What it cannot show

- **The bytes.** K6 is an SQL search of the table's rows. A search of the raw
  bytes of the table's files, of the cluster WAL files and of an etcd snapshot
  for the plaintext is written into the design's test plan and into no script:
  **design**. The backup row holds by construction there and is not tested.
- **A real backup.** No dump or physical copy is taken and opened elsewhere.
  What is shown is what such a copy would contain, by the rows it copies.
- **That an envelope copied to another name or cluster does not open.** That
  binding is **shipped** and unit-tested outside the public tree; nothing here
  asserts it.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, cases K6, K7, K9 and K14 as its
header lists them; `topology/README.md` for "not in the nightly yet";
`topology/run_a.sh`, whose four parts do not list it.
