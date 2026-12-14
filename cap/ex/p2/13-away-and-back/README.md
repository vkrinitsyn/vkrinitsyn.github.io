# 13-away-and-back - every node you can reach has it, and the roll is not over

**Class: Verified** - everything quoted below is an assertion of a test in the
repository, named. `yt-cluster-lite/tests/topology/38_sge_worker.sh` W6 stops a
follower, rolls a version, asserts the others finish, asserts the request row is
still open at that moment, brings the node back and asserts the row closes; the
test runs unattended in the nightly's second topology group
(`topology/run_a.sh`, `PART_2`, line 50), and `V5_0__e.sql` is its own script
verbatim. `clocks.md` is the six intervals with the constants that carry them,
read out of `ytserv/src/state/sge_worker.rs`. `away.sh` is the same sequence
driven by `psql`, and it **was not run**: the authoring machine has no
PostgreSQL, no container runtime and no cluster, so **no output is shown in this
directory**.
**Requires:** for the quoted half and for `clocks.md`, nothing - they are read
out of the test and out of the source. For `away.sh`: a three-or-more-node lab
with module `M` already holding a row, `psql` on the node you run it from,
`psql` and `git` present on **every** node, `NODE_ORIGIN` `NODE_AWAY` `NODES`
`YX_DB` `SRC` `STOP_CMD` and `START_CMD` in the environment, a way to copy one
file into `$SRC` on every node, and a way to stop and start one node's service.
`NODE_AWAY` must not be the leader. It leaves the cluster on version 5.0, which
nothing undoes.

**Chapter:** 2.13, *Rolling across the cluster*
**Supports:** the section *A node that is away is waited thirty seconds, and the
other clocks* - the 30 s wait, the rule that the roll is not finished until the
absent node has it too, the six intervals, and nodes that disagree about the
last version done being themselves a roll to finish. Also *Serial, not parallel,
on purpose*, for every node not currently migrating being up and serving.

## What it shows

One roll, one node down for the whole of it, and the one question an operator
gets wrong: is this roll stuck, or is it open?

### The wait, and then the move

A node that does not answer is waited **30 s** - for a quick restart - and then
the cluster worker takes another node and returns to this one later. **Shipped**,
`yt-cluster/sge_worker.md` section 5; the constant is `AWAY_WAIT` in
`ytserv/src/state/sge_worker.rs`, whose doc comment states the same rule.

The unit test `a_node_away_is_waited_for_then_returned_to` asserts it on the
function that decides each move, with the clock passed in so the two branches
can be read side by side:

| the states | with no time elapsed | with `AWAY_WAIT` elapsed |
|---|---|---|
| origin done, `a` away, `b` and the leader to do | `Wait` - "a quick restart" | `Run(b)` - "then another node" |
| origin done, `a` away, `b` and the leader **done** | `Wait` | `Wait` |
| origin done, `a` to do, `b` and the leader done | `Run(a)` - "back" | - |

The second row is the whole example in one line. Every node that can be reached
has applied the version, the away wait has long since passed, and the next step
is still `Wait`: there is nothing left to do except the node that is not there,
and the roll does not finish without it.

### The request row stays `yt:roll`, and that is the result

**Tested**, three assertions in sequence:

| assertion | what it settles |
|---|---|
| W6 | every node but the stopped one reaches `yt:done` |
| W6b | at that moment the operator's row still reads **`yt:roll`** |
| W6c | the node, started again, applies its part |
| W6d | and then the operator's row reads `yt:done` |

W6b is the assertion worth reading twice. It is a direct read of one row's `msg`
at a moment chosen to be maximally confusing: the roll looks finished from every
node you can log in to. `rows.sql` keeps the two questions apart as two
statements, because asking the first and reporting its answer is the mistake the
pair exists to prevent.

The same rule has a second face. Nodes that disagree about the last version done
are themselves a roll to finish, which is how a node that joined later catches
up - **shipped**, section 5. The unit test `what_a_leader_takes_over` asserts it
on the adopting function: two nodes `yt:done` at different versions give the
later version back as a roll to take up, as does a node with no rows at all
beside one that is done, and two nodes agreeing give nothing. Versions compare
by number there, not as text: `1.9` and `1.10` resolve to `1.10`.

Away nodes say nothing in that decision. The same test asserts that a roster
where one node did not answer yields no roll to adopt - a node that cannot be
asked is not evidence of disagreement.

### The six clocks

`clocks.md` is the collection, which is **derived**: the chapter says no document
gathers them, each is stated in `sge_worker.md` where it matters, and the
worker's constants carry the same six values with doc comments that restate
them. The file names the constant for each and says what it looks like when it
is the reason nothing seems to be happening. It also carries the one that is not
a clock: **a roll has no deadline**, and ending a script that never finishes is
a decision to halt the roll.

### What is serving while this happens

Every node not currently migrating is up and serving. **Shipped**, section 5, and
it is the first of the two payoffs the serial roll is chosen for. During this
example that means: the stopped node is serving nothing because it is stopped,
and every other node serves throughout, on one schema or the other. Which writes
fail in that window is chapter 12's, and `ex/p2/12-mixed-window/` models it.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, W6. To run that test itself:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODE_ORIGIN=... NODE_AWAY=...        # NODE_AWAY must NOT be the leader
export NODES="n1 n2 n3"
export YX_DB=app SRC=/tmp/sge_w
export STOP_CMD='ssh n2 systemctl stop ytserv'
export START_CMD='ssh n2 systemctl start ytserv'
# copy V5_0__e.sql into $SRC on every node, the away one included
sh away.sh
```

It takes the stop and start as commands because there is no one way to make a
node go away: the test uses its container fixture, a lab may use the service
manager, and neither belongs hard-coded in an example. `rows.sql` is run with
`psql -f` on one node, and is worth running on each node in turn - that is the
point of it.

## What to look for when `away.sh` is run

- **The operator's row at the moment every reachable node says `yt:done`.** One
  read, one value, and it is `yt:roll`. If it says `yt:done` while a node is
  still missing the version, the rule has been broken and the finding belongs in
  the chapter, not in this README.
- **`<n> of <m>` in the `sge` row of `yt_info('E')`,** with `n < m` and nothing
  failed. Report both numbers. "Rolling" alone cannot distinguish a roll that is
  working from one that is waiting.
- **No `yt:failed` row anywhere.** An away node blocks nothing: it leaves the
  roll open. A halt is a different state and a different directory.
- **How long after the restart the node applies its part.** It is found either
  by its own 5 s look or by a leader's 15 s look at a roll no worker holds; the
  script prints the wait rather than asserting a bound, because no source
  publishes one.
- **Every node's columns of `sw_t` identical at the end.** The test's
  `same_schema` compares exactly that string between nodes and names the ones
  that differ.

## What it cannot show

**Nothing here was run**, so no timing, no row count and no transcript in this
README came from a cluster. Every statement quoted is quoted from the test or
from the source.

**It does not measure how long the window is.** A node away extends the mixed
window by however long it is away, and that is unbounded by design - the roll
waits. The lower bound the chapter derives is the sum of the per-node runs plus
30 s for each node that is away; it is **derived** from the mechanism and is not
measured here, and nothing above turns it into a figure.

**It does not stage a node that comes back wrong.** A node restarted into a
state where it cannot write its row at all is W16, and it halts rather than
waits: `ex/p2/13-halt-written/`. A node killed while it is the one driving the
roll is W5, which needs a container fixture to kill things with and is staged by
no directory here.

**It does not stage a leader going away.** Stopping the leader starts an election
and changes the roll's order under it - the next node is chosen at each move, so
a new leader goes last if it has not applied yet. **Shipped**, section 5, and
asserted by the unit test `the_order_of_a_roll`'s third case, but not exercised
by any script here.

## Source

`yt-cluster/sge_worker.md` - section 5 for the 30 s wait, the rule that the roll
is not finished until the away node has it, the serial choice, and nodes that
disagree being a roll to finish; section 7 for the reading surfaces, the `<n> of
<m>` line and the absence of a deadline; section 8 for the 15 s a leader takes.
Status header: 2026-11-04, `sge` 2.3.0 and `ytserv` 1.20.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W6, W6b, W6c and W6d, and
`V5_0__e.sql` is its own script; `topology/run_a.sh` line 50 for its nightly
membership. `ytserv/src/state/sge_worker.rs` - `TICK`, `AWAY_WAIT`, `ZIP_STALL`,
`UNRUN_SHOWN`, `LEAD_CHECK`, `CHECK_LIMIT`, `POLL` and `RPC_MS`, with their doc
comments, for `clocks.md`. `ytserv/src/state/sge_worker_test.rs` -
`a_node_away_is_waited_for_then_returned_to`, `what_a_leader_takes_over` and
`the_order_of_a_roll`, `#[test]` functions in the product's own source, compiled
and run by `cargo test` in `ytserv`. `ytserv/src/state/stat.rs`, the `DetailInfo`
arm, for the `self` row the scripts read a node's uuid from. `ex/README.md`
defines the four classes.
