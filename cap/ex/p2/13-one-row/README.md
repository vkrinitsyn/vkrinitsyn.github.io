# 13-one-row - the whole write side of the operator interface

**Class: Verified** - everything quoted below is an assertion of a test in the
repository, named. `yt-cluster-lite/tests/topology/38_sge_worker.sh` carries
twenty-seven assertion groups on the roll and runs unattended in the nightly's
second topology group (`topology/run_a.sh`, `PART_2`, line 50); W1, W2c, W3 and
W7 are the four this directory is built from, and `V1_0__a.sql` and
`V6_0__f.sql` are that test's own scripts verbatim. `trigger.sql` is the
product's own SQL from `ytserv/src/state/sge_worker.rs`. `one_row.sh` is the
same sequence driven by `psql` instead of the repository's fixture helpers, and
it **was not run**: the authoring machine has no PostgreSQL, no container
runtime and no cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half and for `trigger.sql`, nothing - they are read
out of the test and out of the source. For `one_row.sh`: a three-or-more-node
lab, `psql` on the node you run it from, `psql` and `git` present on **every**
node because that is what `sge` executes scripts through, `NODE_ORIGIN`
`NODE_LEADER` `NODES` `YX_DB` and `SRC` in the environment, and a way to copy
two files into `$SRC` on every node. It needs module `M` to hold a row, which
turns the worker on cluster-wide; the script prints that insert rather than
making it. It leaves the cluster on version 6.0; the last block says what can
and cannot be undone.

**Chapter:** 2.13, *Rolling across the cluster*
**Supports:** the section *A roll is one row, and any node will do* - the insert
being the whole of the write side, module `M` as the switch, the trigger and the
5 s look behind it, and the three kinds of row that start nothing. Also *The
origin applies first, the leader last*, for the order read back as two separate
timestamp assertions and for a roll started from the leader. Also *One row per
node, and no node reads another's*, for the per-node rows being grown by the
nodes rather than written up front.

## What it shows

The entry point, in the order an operator meets it: nothing, then a switch, then
one `insert`, then rows appearing one at a time, then the order they appeared in.

### Nothing happens until module `M` holds a row

Empty, there are no rolls and the worker is off. Once it holds one, every node
creates the history table and its trigger in each of its databases, a node that
joins later too, and the `sge` row of `yt_info('E')` moves from `off` to `idle`.
**Shipped**, `yt-cluster/sge_worker.md` section 2. **Tested** as three separate
assertions:

| assertion | what it settles |
|---|---|
| W2c | the `sge` row says `off` before module `M` holds anything |
| W1 | the history table and its `yt_sge_roll` trigger are on **every** node |
| W1b | the `sge` row says `idle` once the row is there |

W1 is a wait, not a read: the test polls every node for up to 90 s and names the
nodes that never got the trigger. The table is node-local, so this is a question
asked of each node separately - `module_m.sql` keeps that shape.

The switch is also a refusal surface. A key `sge` does not know is refused at the
statement, as is one `ytserv` sets per node and one that would name where the
history lives or carry a password - **shipped**, section 2, **tested** by W2,
W2b and W2d, which also assert that a refused row applies nothing.

### The entry point is an insert, and there is no other

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.0', 'yt:roll');
```

**Shipped**, section 5, and **tested** by W3, which is that statement on a
**follower**: the leader is not required, and the node the row was committed on
becomes the roll's origin. There is **no HTTP way in** - section 10 lists that
among what is not built. The same table carries the roll's progress and its
outcome, which is chapter 14's subject.

`trigger.sql` is what the row wakes, and the reason it is worth reading in full
is that its one condition is the entire entry point. **Shipped**,
`ytserv/src/state/sge_worker.rs`, `trigger_sql()`; **tested** by the unit test
`the_trigger_wakes_for_an_operators_row_alone`, which asserts the generated text
carries `NEW.msg = 'yt:roll'`, the `sge.rolling` guard, `AFTER INSERT` and
`pg_notify('yt_sge'`.

The trigger only saves time. Each node also looks at its own rows every 5 s -
`TICK` in the same file, **shipped** - so a row written while its `ytserv` was
down is still found, and a notification sent while `ytserv` was away is not sent
again.

### Three rows that start nothing

`starts_nothing.sql` is the three, each one a line of the trigger or the absence
of one:

| row | why it is inert | status |
|---|---|---|
| a hand-written `yt:pending` naming a node outside the cluster | a pending row is a local worker's word about itself, never an instruction | **tested**, W3g: no row for the writing node's own uuid appears |
| a row written with `sge.rolling` set, as a worker writes | the trigger's `coalesce(current_setting('sge.rolling', true), '') <> '1'` skips it | **shipped**; the guard is `sge::dbm_yt::ROLLING_GUARD` |
| the rows `sge` writes for its own scripts | none of them says `yt:roll`, so a roll cannot fan out | **shipped**, section 5 |

Taken together they are why the interface is safe to leave in a database an
application also connects to.

### The rows are grown by the nodes, not expanded above them

An operator sees a request row with an empty `target` and, beside it, one row per
node. Each node's local worker creates its own `yt:pending` row, `target` naming
that node, when it is told, and marks the same row when its run ends - so in a
serial roll the rows appear **one at a time** as the roll moves. **Shipped**,
section 5. No other node sees that row, and no node holds another's database
credentials.

### The order, read back as two assertions

Origin first, then the followers, the leader last. **Shipped**, section 5;
**tested** over the rows' `executed_on`:

| assertion | what it compares |
|---|---|
| W3c | the origin's timestamp is `<=` every other node's |
| W3d | every node's timestamp is `<=` the leader's |
| W7b | a roll written on the leader: the leader's is `<=` every other node's |

The unit test `the_order_of_a_roll` asserts the same rule on the function that
decides it, including the two cases a reader is most likely to get backwards:
`order("o", "l", ...)` puts the origin first and the leader last;
`order("l", "l", ...)` - the origin **is** the leader - puts the leader first.
A third case, `order("gone", "l", ...)`, is an origin no longer in the roster.

W7 is here rather than in a directory of its own because it is the one case
where the ordering's reason does not hold: when the roll starts on the leader,
nothing has been proven on a follower before the leader takes its DDL locks.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, W1, W2c, W3 and W7. To run that
test itself, the repository's fixture and its nightly driver do it:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODE_ORIGIN=... NODE_LEADER=...
export NODES="n1 n2 n3"
export YX_DB=app SRC=/tmp/sge_w
# copy V1_0__a.sql and V6_0__f.sql into $SRC on every node
sh one_row.sh
```

`one_row.sh` prints module `M`'s insert rather than writing it, because turning
the worker on is a cluster-wide change and the script will not make it silently.
It will not copy files into your hosts either. Everything after that it does.
`module_m.sql` and `starts_nothing.sql` are run with `psql -f` on one node;
`trigger.sql` is for reading and says so in its header.

## What to look for when `one_row.sh` is run

- **`off`, then `idle`.** Two reads of the same row, with the module `M` insert
  between them. One of them alone says nothing.
- **The trigger on every node, including one that was down when the row was
  written.** W1 names the nodes that did not get it; the script stops rather
  than rolling without it.
- **The per-node rows appearing one at a time.** The script prints every node's
  row at each poll for exactly this reason. A roll where all of them appear at
  once is the all-at-once mode, which is `ex/p2/13-all-at-once/`, not this.
- **Both timestamp comparisons, reported separately.** Origin earliest and
  leader latest are two facts, and "the order looked right" is not a result.
- **The operator's row reaching `yt:done` and the worker returning to `idle`.**
  Report the node count explicitly: "3 of 3 nodes" is the honest form.
- **Version 6.0 starting on the leader.** If it did not, the leader-last rule
  has been applied to a roll whose origin is the leader, and the roll is waiting
  on something that will not happen.

## What it cannot show

**Nothing here was run**, so no timing, no row count and no transcript in this
README came from a cluster. Every statement quoted is quoted from the test, from
`sge_worker.md` or from `sge_worker.rs`.

**It does not price anything.** The chapter says what a roll costs is unknown,
and this directory adds nothing to that: no source publishes a per-node duration
or a node-to-node handoff interval, and a one-statement script measures the
fixture rather than a migration. The 5 s look is a constant in the source, not a
measurement.

**It stages no failure.** W4 and W16 are `ex/p2/13-halt-written/`, W6 is
`ex/p2/13-away-and-back/`, W8 and W9 are `ex/p2/13-all-at-once/`, and the
notification at the end is `ex/p2/13-notify/`. W5, the origin dying mid-roll, and
W10, the nemeses, are staged by none of them: both need a container fixture to
kill things with. Chapter 17 reads that test assertion by assertion.

**It says nothing about whether the migration should be rolled at all.** The
scripts here are one `alter table ... add column` each and are backward
compatible by inspection. Nothing in this path records that verdict - that is
`ex/p2/08-diff-verdict/`, shipped in `sge` 2.6.0 - and chapter 12 carries the
rule.

## Source

`yt-cluster/sge_worker.md` - section 1 for the two workers and the `psql` and
`git` dependency, section 2 for module `M`, the config rows and the refusals,
section 5 for starting a roll, the origin, the trigger, the 5 s look, the move
and the order, section 7 for the reading surfaces, section 10 for the absent
HTTP way in. Status header: 2026-11-04, `sge` 2.3.0 and `ytserv` 1.20.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - its header lists all twenty-seven
assertion groups; W1, W2, W2b, W2c, W2d, W3 and W7 are the ones used here, and
`V1_0__a.sql` and `V6_0__f.sql` are its own scripts.
`yt-cluster-lite/tests/topology/run_a.sh` line 50 for its nightly membership, and
`topology/env.sh` lines 169 to 172 for the deterministic node uuid.
`ytserv/src/state/sge_worker.rs` - `trigger_sql()` for `trigger.sql`, and `TICK`
for the 5 s look; `ytserv/src/state/sge_worker_test.rs` -
`the_trigger_wakes_for_an_operators_row_alone` and `the_order_of_a_roll`, both
`#[test]` functions in the product's own source, compiled and run by `cargo test`
in `ytserv`. `ytserv/src/state/stat.rs`, the `DetailInfo` arm, for the `self` row
the scripts read a node's uuid from. `yt-cluster-lite/tests/it_init.sql` for what a
fresh node needs before any of this. `ex/README.md` defines the four classes.
