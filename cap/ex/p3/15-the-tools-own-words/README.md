# 15-the-tools-own-words - the lifecycle commands as the command-line tool describes them

**Class: Verified** - the lines quoted below are the nightly's own log of the
`lxc` suite in the run `20261204-050027` (2026-12-04 05:00 UTC), the section
for its second step, which pushes the tool into the container and asserts
that `ytctl --help` runs, and so prints the tool's help into the log. The
suite installs the cluster in a disposable container; at that step it pushed
the run's binaries, and the next step's first line reports them as
`ytctl 1.21.11`. The suite passed 99
checks, failed none. Nothing was run on the authoring machine. What the log
records is the shipped tool's own description of its commands: it is
evidence of what the tool says, not a test that the store behaves so.
**Requires:** to read: nothing. To run: a checkout of `yt-cluster-lite/tests`, an
LXD host for its `lxc` suite, and the cluster's package or binaries.

**Chapter:** 3.15, *Key rotation, revocation, recovery*
**Supports:** the sections *Four things called rotation, and one that is
not* - the master key's rotation and a value's rotation are two commands of
the tool, each on the leader, and no command of it changes the app key;
*Re-sealing, and the confirmation without which the old version does not
die* - both versions live until every value is re-sealed and every node has
confirmed the new one, the overlap at the least; *Retirement is a deletion
and a rotation in one command* - `ytctl --skv-retire` deletes, lists the key
as revoked and rotates; and *The recovery key: the one key the cluster never
sees* - the public half given at genesis and wrapped with every version, the
private half read from a file given to the recover command, on the leader.

## What it shows

| the tool's line | the chapter's claim | status |
|---|---|---|
| the recovery public key, with `ytctl --skv-genesis`, wraps every master key version - the way back if every node loses its key | given at genesis, wrapped with every version | **shipped** |
| the rotate command publishes the next version on the leader, wrapped for every approved node; both versions stay live until every value is re-sealed and every node confirmed the new one, the overlap at the least; then the old one is retired | the order of section 3 | **shipped** |
| `ytctl --skv-retire` deletes the node's approval, its key and its wraps, lists its key as revoked, and rotates | the deletion and the rotation in one command | **shipped** |
| the recover command, on the leader, opens the store with the offline recovery key given as a file, and every other node enrolls again and is approved | recovery on the leader, the others approved | **shipped** |
| genesis with its discard option drops every secret first, after a typed confirmation | the way back without a recovery key | **shipped** |
| a value's rotation, on the leader, hands out the new value while the old one is still accepted | the other rotation, chapter 05's | **shipped** |

The help names no command that changes an app key, and none for a column's
key, which is a job requested through `ytproxy` rather than a command of this
tool.

## The run, as the nightly logged it

From the log of run `20261204-050027`, suite `lxc`. The names of the
rotate and recover commands, their flags, a row's name, a setting's name and
the step's script are cut where marked `[... cut]`; nothing else in the
quoted lines is changed.

```
──── [name cut] 05:36:07
  [... 90 lines trimmed: where the binaries came from, and the help from
       its first line to the store's fingerprint command ...]
      [flag cut] <FILE>
          [skv] With --skv-genesis: also wrap every master key version for this offline public key (PEM or DER), the way back if every node loses its key
      [flag cut]
          [skv] With --skv-genesis: drop every secret first (asks you to type discard, unless --yes)
      [command cut]
          [skv] Publish the next master key version, on the leader, wrapped for every approved node. Both versions stay live until every value is re-sealed and every node confirmed the new one ([setting cut] at the least); then the old one is retired
      --skv-retire <UUID>
          [skv] Retire node UUID from the secret store, on the leader: delete its approval ([row name cut]), its key and its wraps, list its key as revoked, and rotate - the new version is wrapped for everyone else
      [command cut]
          [skv] Every node lost its key: open the store with the offline recovery key ([flag cut] <file>), on the leader, and wrap it for this leader's current key. Every other node enrolls again and is approved
      [flag cut] <FILE>
          [skv] With [command cut]: the recovery key's private half (PKCS#8 PEM or DER) - the counterpart of [flag cut] at genesis
  [... 4 lines trimmed: two flags of the store's get ...]
      [command cut] <NAME>
          [skv] Rotate this secret's value, on the leader: the new value is handed out and the old one is still accepted - until [flag cut] after the new one is in use, [flag cut] after the start at the latest. Not there yet: created
  [... 66 lines trimmed: the value rotation's other flags and their
       defaults - chapter 05 has them - and the rest of the help ...]
  OK: ytctl --help runs
Artifacts pushed.
──── [name cut]: PASS
  [... 743 lines trimmed: the batch install, the services, the purge and
       the negative installs ...]
---- lxc: 99 passed, 0 failed ----
```

The help's long lines are the tool's own.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a host with LXD, from `lxc/`, as that
suite's README describes; or, on any host with the package installed:

```sh
ytctl --help
```

## What to look for

- **"until every value is re-sealed and every node confirmed the new one".**
  The order of section 3, in the tool's words: a published version does not
  end the old one; the re-seal and every node's confirmation do, and the
  overlap is a floor.
- **"and rotate".** Retirement is not a deletion followed by a separate
  step the operator might forget; the command does both.
- **"the offline recovery key".** The private half reaches the leader as a
  file the operator gives the recover command; nothing in the help stores
  it.

## What it cannot show

- **That any of it happens.** The step asserts that the help prints, not
  what a command does. The rotation, retirement and recovery are asserted by
  `topology/34_skv_store.sh` K12 to K14, which the nightly does not run:
  `ex/p3/02-versions-overlap/`, `ex/p3/01-retired-node/` and
  `ex/p3/01-backup-is-ciphertext/` describe them.
- **The certificates.** The retire command's line does not name them; their
  deletion with the approval record is the design's, **shipped**, with no
  public assertion.
- **The column key.** Its rotation is a job, with no line here; see
  `ex/p3/13-the-audit-and-the-approval/`.
- **That this is the package a reader has.** The step pushed binaries rather
  than installing the package; the run's next step reports them as 1.21.11.

## Source

The nightly's log of the run `20261204-050027`, suite `lxc`, its second
step (the assertion that `ytctl --help` runs), and the suite's last line.
The step's script is in `yt-cluster-lite/tests/lxc/` (PolyForm Noncommercial).
