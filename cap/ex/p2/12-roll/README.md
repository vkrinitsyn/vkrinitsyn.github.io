# 12-roll - a roll is a row, and a halt is the operator's to clear

**Class: Verified** - everything quoted below is an assertion of a test that
runs unattended, with the assertion group named.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` carries twenty-seven assertion
groups on the roll and runs in the nightly's second topology group
(`topology/run_a.sh`, `PART_2`); W3 and W4 are the two this directory is built
from, and `V1_0__a.sql` and `V2_0__block.sql` are that test's own two scripts
verbatim. `roll.sh` is the same sequence driven by `psql` instead of the
repository's fixture helpers, and it **was not run**: the authoring machine has
no PostgreSQL, no container runtime and no cluster, so **no output is shown in
this directory**.
**Requires:** for the quoted half, nothing - it is read out of the test. For
`roll.sh`: a three-or-more-node lab, `psql` on the node you run it from, `psql`
and `git` present on **every** node because that is what `sge` executes scripts
through, `NODE_ORIGIN` `NODE_LEADER` `NODE_FAIL` `NODES` `YX_DB` and `SRC` in
the environment, and a way to copy two files into `$SRC` on every node. It
writes a module `M` configuration row, which turns the worker on cluster-wide,
and leaves the cluster on version 2.0; the last block of the script says how to
undo it.

**Chapter:** 2.12, *Why schema is the hard part of high availability*
**Supports:** the section *A roll is a row, one deploy per node, and the leader
last* - the insert being the whole interface, the order and why the leader is
last, the serial roll's known number of nodes migrated, the refusal of a second
roll, and that nothing undoes an applied version. Also *Starting a roll takes a
database connection, and the history is the record*, for the history being the
only record of which nodes carry which schema.

## What it shows

A roll from one `insert`, read back node by node; then a migration that is
correct on every node but one, and the two moves an operator has afterwards.

### The interface is an insert, and there is no other

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.0', 'yt:roll');
```

**Shipped**, `yt-cluster/sge_worker.md` section 5, and **tested** by W3, which is
that statement on a **follower**: the leader is not required, and the node the
row was written on is the roll's origin. A trigger on `sge_history` wakes that
node's `ytserv` once the row is committed; the trigger only saves time, because
each node also looks at its own rows every 5 s, so a row written while its
`ytserv` was down is still found.

There is **no HTTP way in** - `sge_worker.md` section 10 lists that among what is
not built. The row is the interface, and the same table carries the roll's
progress and its outcome.

Two things that cannot start a roll, both **tested**:

| | assertion |
|---|---|
| a row whose `target` names no node of the cluster | W3g: no row for it appears on any node, and the hand-written `yt:pending` starts nothing |
| the rows `sge` writes for its own scripts | they never say `yt:roll`, so a roll cannot fan out (**shipped**, section 5) |

### Each node applies it to its own database

The cluster worker chooses the next node and tells it over gRPC; that node's
**local** worker creates its own `yt:pending` row with `target` naming the node,
runs an ordinary `sge` migrate against its own database, and marks the row. No
other node sees that row, and no node needs another's database credentials.
**Shipped**, section 1 and section 5.

The local worker runs on a thread of its own because `sge` executes scripts
through the `psql` client and a git source through `git`, and that call blocks -
so **both must be on every node**. **Shipped**, section 1 and `sge/README.md`.

### The order, and why

Origin first, then the followers, **the leader last**. The next node is chosen
at each move, so a leader change mid-roll puts the new leader last if it has not
applied yet. **Shipped**, section 5; **tested** as two separate assertions over
the rows' `executed_on`:

| assertion | what it compares |
|---|---|
| W3c | the origin's timestamp is `<=` every other node's |
| W3d | every node's timestamp is `<=` the leader's |

The reason the chapter gives is the test's own: a leader taking DDL locks is the
node whose stall costs most, and by the time it is reached the change has been
proven on every follower.

And serial rather than parallel on purpose: every node not migrating is up and
serving, and a failure halts with a **known** number of nodes migrated rather
than an arbitrary one. **Shipped**, section 5. The all-at-once setting gives that
up - `sge_all_at_once` in the config table, a failure there stops none of the
others, and a bad migration reaches every node. **Shipped**, section 5;
**tested** by W8 and W9, which are not exercised here.

### What a roll looks like while it runs, and when it is done

| surface | what it answers |
|---|---|
| `yt_info('E')`, its `sge` row | `off`, `idle`, `rolling <db> version <v>: <n> of <m> nodes` on the node whose worker holds it, or `halted ...` |
| `sge_history`, rows with `msg like 'yt:%'` | this node's part, and the operator's untargeted row |
| gRPC | any node answers about a roll: its own part, and whether its worker holds one |
| `sge info` | one node's deployment status, as JSON |

**Shipped**, section 7, and `history.sql` here is those statements. **Tested**:
W1b asserts the worker says `idle` once module `M` holds a row, W2c asserts it
says `off` before that, W3e asserts the operator's row reaches `yt:done`, and W3f
asserts the worker is `idle` again afterwards.

The six messages, **shipped**, section 7:

| `msg` | meaning |
|---|---|
| `yt:roll` | the operator's row: start a roll to this version, or one still going |
| `yt:pending` | this node was told, and has not finished |
| `yt:done` | applied; on the operator's row, on every node |
| `yt:failed halted <node>: <reason>` | no target: the roll is halted, whoever failed |
| `yt:abandoned` | given up by an operator: no node finishes this version |
| `yt:failed <reason>` | applied and failed - the roll is halted. On an operator's row: refused |

### The failure, staged without any fault injection

`sw_block` is created by hand on one node first, so `V2_0__block.sql` - `create
table sw_block (x int);` - succeeds everywhere except there and halts with
PostgreSQL's own error. That is the ordinary shape of the failure a roll has to
survive: a migration that is fine on five nodes and wrong on the sixth.

Four assertions follow, and the second is the one that matters most:

| assertion | what it settles |
|---|---|
| W4 | the failing node's own row says `yt:failed <reason>`, with the reason in it |
| W4b | **the leader's row for that version is empty** - the roll halted before reaching it |
| W4e | the operator's row says `yt:failed halted <node>: <reason>` |
| W4c | a second roll, of another version, is **refused** while one is halted |

W4b is the serial roll's whole value made into an assertion. The leader is
untouched, and the operator knows exactly how many nodes carry the new schema.

Then W4f and W4g stop the halt from evaporating: the failing node is **stopped**
and the leader is read again, and the halt is still there - `yt:failed halted` on
the leader's own untargeted row - so nothing moves on if the failed node goes
down with its row.

### Recovery is the operator's, and there are exactly two moves

**Shipped**, section 8. Read the reason, fix the node, then either:

- **retry** - set that node's row back to `msg = 'yt:pending'`, `ok = false`. A
  leader takes it up within 15 s, and at its end the `halted` rows say
  `yt:done`. **Tested**, W4d, and W4h asserts the roll's end is said on the
  operator's row.
- **abandon** - on every node holding rows of that version, set `msg =
  'yt:abandoned'`, `ok = false`, then fix the migration and start a new roll at
  a **later** version. **Deleting the rows is no abandon**: nodes that have the
  version would disagree with those that do not, and a leader would finish it.

Three rules around that, all **shipped**, section 8 and section 9:

- **Nothing undoes an applied version.** `sge` offers transactional rollback
  inside a script; there is no down migration. After a roll that succeeded and
  was wrong, the only move is a new forward version - which is also why a roll
  halts rather than carrying on, since a schema present on half the cluster is
  strictly worse than a migration that failed cleanly.
- **Never mark a row `yt:done` that did not apply.** The history is the only
  record of which nodes carry which schema, and a false entry is worse than the
  failure it hides.
- **Never clear a `yt:failed` row to unblock yourself.** It is blocking on
  purpose.

And a fourth, which is the gate on this whole chapter: **never assume a
migration is backward compatible.** If you cannot show it falls in section 6
category (1), say so and stop - whether a column is still read is not knowable
from the schema. `V1_0__a.sql` carries its classification in a comment for that
reason.

### What a halt is not

A `yt:pending` row on a node with no run going is **abandoned**, and a leader
takes it up. A leader - a new one after an election too - asks every node about
a roll: in progress, held in memory, or abandoned, a row in the table never
updated as completed. A local run still going is not run again: it answers as in
progress, and `sge`'s lock on its history row keeps a second run off that node.
**Shipped**, section 5; **tested** by W5, W14, W15 and W17, none of which this
script stages.

A roll has **no deadline**: a migration can take hours, so a script that never
ends keeps the roll `rolling`. Ending one is `pg_terminate_backend` against
`application_name = 'sge-roll'` on that node, and the script then fails and the
roll halts. **Shipped**, section 7, and it is in `history.sql`.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, W3 and W4. To run that test
itself, the repository's fixture and its nightly driver do it:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODE_ORIGIN=... NODE_LEADER=... NODE_FAIL=...
export NODES="n1 n2 n3"
export YX_DB=app SRC=/tmp/sge_w
# copy V1_0__a.sql and V2_0__block.sql into $SRC on every node
sh roll.sh
```

`roll.sh` prints the module `M` insert rather than writing it, because turning
the worker on is a cluster-wide change and the script will not make it silently.
It will not copy files into your hosts either. Everything after that it does.

## What to look for when `roll.sh` is run

- **Every node's row for 1.0 saying `yt:done`, and the operator's row too.**
  Report the count explicitly: "5 of 5 nodes" is the honest form, and so is "3
  of 6 nodes migrated, halted on n4 with `<reason>`".
- **The timestamps in order, origin earliest and leader latest.** Two
  assertions, not one: a roll that reached the leader first has lost the whole
  point of the ordering.
- **The leader's row for 2.0 being empty.** If the leader has a row for the
  version that failed, the halt did not hold.
- **`yt:failed halted` on every node, not only the origin's.** That is what
  keeps the halt after the failed node goes down.
- **3.0 being refused while 2.0 is halted.** A second roll starting here would
  be the most serious finding available in this directory.
- **The `script_tag` the cluster is on afterwards.** `select distinct
  script_tag from public.sge_history where ok order by 1 desc`, and report it.

## What it cannot show

**Nothing here was run**, so no timing, no row count and no transcript in this
README came from a cluster. Every statement quoted is quoted from the test or
from `sge_worker.md`.

**It does not measure the window.** How long a roll takes, and so how long the
cluster runs two schemas, is published nowhere; this chapter says so and leaves
it unmeasured. The bounds are **derived** from the mechanism: a roll is serial,
so the window is at least the sum of the per-node runs, plus 30 s for each node
that is away - the interval the worker waits for a quick restart before taking
the next node. The upper bound is the migration's, not the cluster's.

**It stages none of the nemeses.** W10 is the hard case - a node killed, one
paused, one cut off the network and two down together, during one roll with
writes going on, ending with every node on one schema and every acknowledged
write on all of them - and it needs a container fixture to kill things with.
W5, W6, W11 to W14 and W16 to W27 are likewise untouched here. Chapter 17 reads
that test assertion by assertion.

**It says nothing about compatibility.** This directory is the mechanism. What
makes a given migration safe to put through it is `ex/p2/12-mixed-window/` and
`ex/p2/12-expand-contract/`, and the verdict no part of this path records today
is `ex/p2/08-diff-verdict/` - shipped in `sge` 2.6.0.

## Source

`yt-cluster/sge_worker.md` - section 1 for what the integration is and is not and
for the two workers, section 2 for module `M` and the config rows, section 3 for
where scripts come from, section 5 for starting a roll, the order, the move, the
30 s wait and the all-at-once setting, section 7 for the message table and the
reading surfaces, section 8 for recovery, section 9 for the agent's invariants,
section 10 for the absent HTTP way in.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - its header lists all twenty-seven
assertion groups; W1 to W4 are the ones used here, and `V1_0__a.sql` and
`V2_0__block.sql` are its own scripts. `yt-cluster-lite/tests/topology/run_a.sh`
`PART_2` for its nightly membership. `yt-cluster-lite/tests/topology/env.sh` lines 169
to 172 for the deterministic node uuid, and `ytserv/src/state/stat.rs`, the
`DetailInfo` arm, for the `self` row that reports it.
`sge/README.md` for the tool, its `psql` dependency and the rollback limit.
`ex/README.md` defines the four classes.
