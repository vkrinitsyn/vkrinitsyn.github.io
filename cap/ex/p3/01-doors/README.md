# 01-doors - a database role reads, and changes nothing that admits a node

**Class: Verified** - the three assertions below are
`yt-cluster-lite/tests/topology/34b_doors.sh`, a public script (PolyForm
Noncommercial) in the third part of the nightly's regular topology group
(`topology/run_a.sh`, `PART_3`). The output shown is the nightly's own log of
the run `20261204-080407`, suite `topology-3`, build 1.21.11, unchanged but
for one cut marked in it. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository and
a Docker host able to bring up the topology fixture. The script itself needs a
superuser connection to one node, to create and drop its probe role.

**Chapter:** 3.01, *A threat model for a multi-writer cluster*
**Supports:** the section *Who may change the cluster from inside a node* -
that the commands which change the cluster through `yt_info` need `UPDATE` on
`yt_config`, that a role without it can still read, and so the database-role
row of the adversary table: read the store's rows, change nothing.

## What it shows

`yt_info` is the extension's window onto the daemon. Most of what it answers is
reading; four of its commands change the cluster. The script makes one ordinary
role, takes it with `set role`, and asks for each of the four.

| case | what the role does | what happens | status |
|---|---|---|---|
| D1 | asks `yt_info` to sign a join's approval (`J!:`) | refused: the role needs `UPDATE` on `yt_config` | **tested** |
| D1 | asks it to arm an approval (`J=:`) | refused, the same | **tested** |
| D1 | asks it to move the leadership (`e:`) | refused, the same | **tested** |
| D1 | asks it to repair a copy (`Y+:`) | refused, the same | **tested** |
| D2 | reads `yt_info('O')` | answered | **tested** |
| D3 | is granted `UPDATE` on `yt_config`, asks `J!:` again | past the privilege: the daemon itself answers | **tested** |

D3 is the control. Without it, D1 would pass just as well if the four commands
were refused to everyone. With it, the refusal is shown to be the privilege and
nothing else: the same request from the same role, once granted, reaches the
daemon, which answers for itself about a placeholder uuid rather than with the
privilege's refusal.

The privilege is the one that already guards the roster and every cluster
setting. Nothing new is asked of an operator: whoever may write the
configuration table may change the cluster, and whoever may only read it may
only read.

## The run, as the nightly logged it

From the log of run `20261204-080407`, suite `topology-3`:

```
───────── 34b_doors.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== doors: who may change the cluster through yt_info ==
  OK   D1 J!: refused to a role without UPDATE on yt_config
  OK   D1 J=: refused to a role without UPDATE on yt_config
  OK   D1 e: refused to a role without UPDATE on yt_config
  OK   D1 Y+: refused to a role without UPDATE on yt_config
  OK   D2 the same role still reads yt_info('O')
  OK   D3 J!: passes the gate with UPDATE on yt_config (ytserv answered: [... the
       daemon's own answer about the placeholder uuid, cut ...])
  ---- 6 passed, 0 failed ----
── 34b_doors.sh: PASS (2 s)
```

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`:

```sh
YX_GROUP=regular YX_PART=3 ./run_a.sh
```

The script drops its probe role on exit, whether it passed or not.

## What to look for

- **Four refusals with one reason.** Each names the missing privilege, not the
  command, which is the evidence that one check guards all four.
- **D2 beside D1.** The same session reads. The boundary is between reading and
  changing, not between a role and the extension.

## What it cannot show

- **The layer below.** `ytserv`'s unix socket answers its own OS user and root
  only. The script's header says why it is not probed here: the test image has
  no second OS login to probe it from. That check is `ytserv`'s own unit test,
  outside the public tree - **shipped**, with no public check.
- **Anything about a superuser.** A PostgreSQL superuser has every privilege,
  and the chapter puts the superuser out of scope; this script is about the
  roles below it.

## Source

`yt-cluster-lite/tests/topology/34b_doors.sh`, D1 to D3 as its header lists them;
`topology/run_a.sh`, `PART_3`. The log is the nightly's record of run
`20261204-080407`, suite `topology-3` (473 passed, 0 failed; this script 6
passed, 0 failed), as chapter 3.19 reads it.
