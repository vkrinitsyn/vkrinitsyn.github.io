# 13-halt-written - the halt is a row on every node, not a fact in one memory

**Class: Verified** - everything quoted below is an assertion of a test in the
repository, named. `yt-cluster-lite/tests/topology/38_sge_worker.sh` W4 stages a
script that fails on one follower and then **stops that node with its failed row
inside it**; W16 takes the history table away from a node mid-roll so it cannot
record anything at all. The test runs unattended in the nightly's second
topology group (`topology/run_a.sh`, `PART_2`, line 50), and `V2_0__block.sql`
and `V80_0__cw.sql` are its own scripts verbatim. `halt.sh` is the same sequence
driven by `psql`, and it **was not run**: the authoring machine has no
PostgreSQL, no container runtime and no cluster, so **no output is shown in this
directory**.
**Requires:** for the quoted half, nothing - it is read out of the test. For
`halt.sh`: a three-or-more-node lab with module `M` already holding a row,
`psql` on the node you run it from, `psql` and `git` present on **every** node,
`NODE_ORIGIN` `NODE_FAIL` `NODE_LEADER` `NODES` `YX_DB` `SRC` `STOP_CMD` and
`START_CMD` in the environment, a way to copy two files into `$SRC` on every
node, and a way to stop and start one node's service. **It halts a roll on
purpose, twice**, and a halted roll refuses every later roll until an operator
clears it, so not on a cluster anyone else deploys to. It leaves applied
versions behind, which nothing undoes.

**Chapter:** 2.13, *Rolling across the cluster*
**Supports:** the section *A failure halts the roll, and the halt is written on
every node* - the three places the halt is recorded, the two reasons for the
duplication, the leader's row asserted empty, the second roll refused, the halt
surviving the failed node's stop, and the harder case of a node that cannot
write its row answering with a failure for 60 s in the database's own words.
Also *Serial, not parallel, on purpose*, for the failure halting with a **known**
number of nodes migrated.

## What it shows

A migration that is correct on every node but one, and then the same failure with
its only first-hand witness switched off.

### The halt is written in three places

| where | what it says | status |
|---|---|---|
| the failed node's own row | `yt:failed <reason>` | **shipped**, section 5; **tested**, W4, which asserts the reason is in it |
| the operator's request row | `yt:failed halted <node>: <reason>` | **tested**, W4e |
| a row on **every other node** | `yt:failed halted <node>: <reason>`, source `halt` | **shipped**, sections 5 and 7; **tested**, W4g |

The duplication has two reasons, both **shipped**, section 5: nothing moves on if
the failed node then goes down and takes its own evidence with it, and a roll of
another version is refused by any node holding the halt. The second is what makes
the first useful - a halt nobody else recorded would be a halt that a restart
clears.

### The leader is not reached, and the empty row is the result

**Tested** twice over:

| assertion | what it settles |
|---|---|
| W4b | the leader's row for the failed version is **empty** |
| W4f | it is **still empty** after the failed node has been stopped |

The unit test `one_node_at_a_time_a_failure_halts` asserts the same rule on the
function that decides each move, and its last line is the one that matters:
with the origin done, one follower `Failed("x")` and the leader still to do, the
next step is `Halted([("a", "x")])` - commented in the test as "the leader is not
reached". The steps before it are the serial rule itself: one node at a time
(`Running` gives `Wait`), then the next follower, then `Run(l)` - "the leader
last" - and only then `Finished`.

`halt_rows.sql` asks for that empty row as its own statement, because an empty
result is easy to read past and it is the answer this directory exists for.

### A second roll is refused, with its reason on the row

**Tested**, W4c: a roll of another version written while one is halted is
refused. The refusal is not politeness - it keeps a CI from waiting for something
that will never happen, and it is why nothing is marked done that did not run.
**Shipped**, section 5's refusal list.

The unit test `a_newer_row_of_a_halted_or_done_version_is_held` asserts the
decision on the rows, including the three cases that are **not** a halt:

- a row whose version is a different one - `Go`;
- a row that was itself refused (`yt:failed not a whole commit`) - `Go`, "a
  refused row is no halt";
- the row the halted roll was started from - `Go`, because holding that one would
  deadlock the roll against itself.

`a_node_heard_of_a_halt_by_its_rows` asserts the other half: which rows count as
a node having heard of a halt. A halted row does, the halt's own row does in any
state, this node's own failure does - and another node's failure appearing in
this node's rows does **not**, nor does a halt's own row turned `yt:done`, which
means that halt is over.

### The failed node goes down, and nothing moves on

W4f and W4g are the pair the chapter builds its argument on. The test stops the
failed node **with its row inside it**, waits 45 s - longer than the 30 s away
wait - and then reads the leader: its row for that version is still empty, and
its copy of the request row still says `yt:failed halted`.

That is a halt that survives the loss of the only node that knew why. It is also
why `halt_rows.sql` is a file you run on every node in turn rather than once.

### The harder case: a node with nowhere to write

A node that cannot even write its row - no such database on it, say - answers
with a failure for **60 s**, which halts the roll. **Shipped**, section 7; the
constant is `UNRUN_SHOWN` in `ytserv/src/state/sge_worker.rs`.

W16 stages it by renaming the history table away mid-roll, and the three
assertions are:

| assertion | what it settles |
|---|---|
| W16 | the operator's row says `yt:failed halted` |
| W16a | it contains **`does not exist`** - the database's own words |
| W16b | the leader was not reached |

W16a is the only output shape in this directory that nobody chose. The reason
travelling to the request row is PostgreSQL's error text, from a node that had
nowhere to record it, and that is what makes the request row readable as a
diagnosis rather than as a status.

Recovery here differs in one detail worth knowing before you need it: the
set-back is on the **operator's** row, by its id, because the node has no row of
its own to set back. W16c does that and asserts the roll then finishes on every
node. The full retry-or-abandon procedure is chapter 14's;
`halt_rows.sql` section 7 carries the two statements and the three rules around
them.

### How many nodes carry the new schema

A failure halts with a **known** number of nodes migrated rather than an
arbitrary one. **Shipped**, section 5, and it is the second of the two payoffs
the serial roll is chosen for. `halt_rows.sql` statement 6 is that count, with
the warning that no single node can answer it for the cluster: each node's table
holds that node's part only. Report it as "3 of 6 nodes migrated, halted on
`<node>` with `<reason>`".

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, W4 and W16. To run that test
itself:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODE_ORIGIN=... NODE_FAIL=... NODE_LEADER=...
export NODES="n1 n2 n3"
export YX_DB=app SRC=/tmp/sge_w
export STOP_CMD='ssh n3 systemctl stop ytserv'
export START_CMD='ssh n3 systemctl start ytserv'
# copy V2_0__block.sql and V80_0__cw.sql into $SRC on every node
sh halt.sh
```

`halt.sh` clears both halts itself, by retry, and prints what is left on every
node at the end. `halt_rows.sql` is run with `psql -f`, on each node in turn.

## What to look for when `halt.sh` is run

- **The leader's row for the failed version, as an empty result.** Print it in
  brackets so that empty is visibly empty. If the leader has a row for the
  version that failed, the halt did not hold and that is the most serious finding
  available in this directory.
- **`yt:failed halted` on every node, not only the origin's.** Run
  `halt_rows.sql` statement 1 everywhere. One node holding the halt and the
  others not would make a restart of the wrong node clear it.
- **The same thing again after the failed node is stopped.** Not a repeat: the
  first read has the witness alive, the second does not.
- **Version 3.0 refused while 2.0 is halted,** with a reason on its row rather
  than a row that never changes.
- **`does not exist` in the request row for 80.0.** The exact text is
  PostgreSQL's and may differ by version; what matters is that the database's
  words reached a row on another node.
- **The count of migrated nodes, stated as a fraction.** "Halted" without a
  number is not a result an operator can decide from.
- **Nothing left blocking at the end.** The script prints it; read it before
  walking away, because a halted roll refuses the next release.

## What it cannot show

**Nothing here was run**, so no timing, no row count, no error text and no
transcript in this README came from a cluster. Every statement quoted is quoted
from the test or from `sge_worker.md`. In particular `does not exist` is quoted
as the substring W16a asserts, not as a captured message.

**It does not show what recovery costs.** How long a halted roll leaves a cluster
on two schemas depends on how long the operator takes, and nothing bounds that.
The 15 s a leader takes to pick up a retry is a constant (`LEAD_CHECK`), not a
recovery time.

**It stages neither of the two harder failures.** A node killed while its own
`ytserv` is driving the roll is W5; `ytserv` killed under its `psql` between two
scripts - the at-most-once window, where a script that **ended** with no
`ytserv` left to write its row has none and so runs again - is W14. Both need a
container fixture to kill things with, and the chapter states the exception
plainly rather than claiming more than the source does.

**It is not the recovery procedure.** Retry and abandon, the 15 s in which a
leader takes either up, and reading a halt back across the cluster are chapter
14's; `halt_rows.sql` carries the statements so that nothing has to be invented
later, and `ex/p2/12-roll/` carries the two moves with W4d and W15 beside them.

**It says nothing about whether the migration was right.** A roll that halts
cleanly is the good outcome here; one that succeeds everywhere and was wrong is
worse, and nothing in this path records that verdict - `ex/p2/08-diff-verdict/`,
shipped in `sge` 2.6.0.

## Source

`yt-cluster/sge_worker.md` - section 5 for the halt, the rows it is written on,
the two reasons for the duplication, the serial roll's known count and the
refusal list; section 7 for the `msg` vocabulary, the halt's own `halt` row and
the 60 s answer of a node that cannot write its row; section 8 for retry,
abandon and the three rules. Status header: 2026-11-04, `sge` 2.3.0 and `ytserv`
1.20. `yt-cluster-lite/tests/topology/38_sge_worker.sh` - W4, W4b, W4c, W4d, W4e,
W4f, W4g, W4h, W15, W16, W16a, W16b and W16c, and `V2_0__block.sql` and
`V80_0__cw.sql` are its own scripts; `topology/run_a.sh` line 50 for its nightly
membership. `ytserv/src/state/sge_worker.rs` - `MSG_HALTED` and `UNRUN_SHOWN`,
whose doc comments state the rule in one line each, and `LEAD_CHECK`.
`ytserv/src/state/sge_worker_test.rs` - `one_node_at_a_time_a_failure_halts`,
`a_newer_row_of_a_halted_or_done_version_is_held`,
`a_node_heard_of_a_halt_by_its_rows` and
`a_halt_is_over_when_the_end_of_the_roll_is_newer_than_it`, `#[test]` functions
in the product's own source, compiled and run by `cargo test` in `ytserv`.
`ytserv/src/state/stat.rs`, the `DetailInfo` arm, for the `self` row the scripts
read a node's uuid from. `ex/README.md` defines the four classes.
