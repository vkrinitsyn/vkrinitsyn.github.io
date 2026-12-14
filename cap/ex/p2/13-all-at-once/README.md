# 13-all-at-once - a shorter mixed window, bought with both of the payoffs

**Class: Verified** - everything quoted below is an assertion of a test in the
repository, named. `yt-cluster-lite/tests/topology/38_sge_worker.sh` W8 sets the mode
for every roll and compares the nodes' completion times; W8c stages a failure in
that mode; W9 sets it for one table and rolls twice, once naming the table and
once not, so the two spreads answer each other. The test runs unattended in the
nightly's second topology group (`topology/run_a.sh`, `PART_2`, line 50), and
`V7_0__g.sql`, `V8_0__block.sql`, `V9_0__s.sql` and `V10_0__s.sql` are its own
scripts verbatim. `all_at_once.sh` is the same sequence driven by `psql`, and it
**was not run**: the authoring machine has no PostgreSQL, no container runtime
and no cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the test. For
`all_at_once.sh`: a lab of at least three nodes with module `M` already holding
a row, `psql` on the node you run it from, `psql` and `git` present on **every**
node, `NODE_ORIGIN` `NODE_FAIL` `NODES` `YX_DB` and `SRC` in the environment,
and a way to copy four files into `$SRC` on every node. **It writes the `C` row
`sge_all_at_once`**, which changes how every roll in the cluster behaves while it
is set, and it halts a roll on purpose in step 2. The last block removes the row
and prints it back; the applied versions stay.

**Chapter:** 2.13, *Rolling across the cluster*
**Supports:** the section *All at once shortens the mixed window; it does not
remove it* - the setting as `*` and as a table list, a roll naming its table in
its row's `source`, `sge` never seeing the mode at all, a failure stopping
nothing, and the nightly's figures measuring the mode rather than the cost of a
roll. Also *Serial, not parallel, on purpose*, read backwards: this directory is
what the two payoffs cost when they are given up.

## What it shows

One setting, four rolls, and two numbers that only mean something as a pair.

### It is a `C` row, so `sge` never sees it

The mode is set in `yt_config` as a `C` row - the cluster's own - not as a module
`M` row, which is what `sge` is told. **Shipped**, `yt-cluster/sge_worker.md`
sections 2 and 5. A roll's scripts, its history rows and its `sge` invocation are
identical in both modes; only who is told, and when, differs.

```sql
insert into yt_config (name, module, value)
values ('sge_all_at_once', 'C', '*');    -- or 'public.orders, items'
```

A roll matches a table list by what its row's `source` says, where an ordinary
roll says `roll`. **Shipped**, section 5; **tested** by the unit test
`all_at_once_by_cluster_or_table`, which asserts seven cases, and the two worth
reading are the generous one and the strict one: `items` in the setting matches a
roll whose source is `public.items` - a bare name - while `public.orders` in the
setting does **not** match `app.orders`, because the schema is part of the match.
Case is ignored. `all_at_once.sql` carries all seven as a table.

### Together or in turn, told apart by a spread

The instrument is a `pg_sleep` and the spread between the nodes' `executed_on`
timestamps. **Tested**, four assertions that only work as two pairs:

| assertion | the roll | the script | what is asserted |
|---|---|---|---|
| W8b | setting `*`, source `roll` | 6 s each | spread **under 12 s** - together |
| W9b | setting one table, source **that table** | 4 s each | spread **under 8 s** - together |
| W9d | setting one table, source `roll` | 3 s each | spread **at least 9 s** - in turn |

W9b and W9d are one experiment. One setting, two rolls, and the only difference
is what the row's `source` says; the second number is the control that makes the
first mean something. A single spread read against a tolerance would be a
reading; the pair is a result.

The fixture those tolerances were chosen against has **six** nodes by default -
`topology/env.sh` line 60, `NODES=(n1 n2 n3 n4 n5 n6)`. Six nodes each sleeping
3 s cannot finish within 9 s of one another unless they ran together, which is
what makes W9d's lower bound a real discriminator; on three nodes it would not
be. That is why `all_at_once.sh` prints its node count first and says to report
it with any number.

The test also waits for the setting to have reached the nodes before it rolls -
it polls `cfg.sge_all_at_once` on two of them. `all_at_once.sh` waits for every
node and refuses to roll otherwise, because a roll started while half the cluster
still holds the old value measures the sync path rather than the mode.

### A failure stops nothing, and that is the first thing given up

**Shipped**, section 5: in this mode the other nodes finish, the worker notifies,
and what to do next is the operator's. **Tested** by W8c and W8d - the same
script, failing on the same single node, as `ex/p2/13-halt-written/` stages in
turn, with the opposite outcome.

The unit test `all_at_once_a_failure_stops_nothing` asserts it on the function
that decides each move, and the sequence is the argument:

| the states | next step |
|---|---|
| all three to do | `Run([o, a, l])` - **every node at once** |
| origin `Failed("x")`, the other two running | `Wait` - "the others finish" |
| origin `Failed("x")`, one to do, one done | `Run([a])` - "also one back from away" |
| origin `Failed("x")`, both others done | `Halted([("o", "x")])` |

The halt arrives **last**, after every node that could take the migration has
taken it. In turn, the halt arrives first and the leader is never reached. Same
failure, same script, and the two things the serial roll is chosen for are both
gone: no node is up and serving while they all hold the DDL locks together, and
the number of nodes migrated at the halt is whatever happened rather than a
known prefix of the order.

### What the mode actually buys

The schema is still mixed, only for a shorter time. **Shipped**, section 5, in
the integration document's own terms, and three sentences of it are the reason
this is not a way around the compatibility rule:

- every node takes the DDL locks together, so none serves writes to that table
  while they do;
- a bad migration reaches every node;
- what is shortened is the interval during which writes fail once the first node
  has a new column.

Chapter 12 owns why those writes fail, and `ex/p2/12-mixed-window/` models the
asymmetry: a write offered from a node that has migrated fails while any member
has not. Shortening that interval is the whole purchase.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, W8 and W9. To run that test
itself:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODE_ORIGIN=... NODE_FAIL=...
export NODES="n1 n2 n3 n4 n5 n6"
export YX_DB=app SRC=/tmp/sge_w
# copy V7_0__g.sql V8_0__block.sql V9_0__s.sql V10_0__s.sql into $SRC everywhere
sh all_at_once.sh
```

`all_at_once.sql` is run with `psql -f` on one node and is the setting by itself,
with the seven match cases as a comment - useful on its own when the question is
only whether a given roll will go together.

## What to look for when `all_at_once.sh` is run

- **Your node count, printed with every spread.** The tolerances in the test are
  for six nodes. A spread reported without a count cannot be compared with
  anything.
- **Both spreads of step 3, together.** Reporting the named roll's number alone
  is reporting half an experiment.
- **The per-node rows appearing together rather than one at a time.** That is the
  mode visible in the rows themselves, independent of any timing, and it is the
  more robust observation of the two.
- **The other nodes reaching `yt:done` after one has failed.** In turn this would
  be impossible past the failure. If they halt instead, the setting had not
  reached them and the run measured nothing.
- **The `sge` row no longer saying `halted` after the retry.** W8g, and it is the
  thing most easily left behind: a cluster whose origin still says halted refuses
  the next release.
- **`cfg.sge_all_at_once` empty on every node at the end.** The script prints it.
  A row left behind changes how someone else's roll behaves without them choosing
  it, which is the worst way to leave a lab.

## What it cannot show

**Nothing here was run**, so no timing, no spread, no row count and no transcript
in this README came from a cluster. Every number quoted is a tolerance asserted
by the test, quoted as that.

**The numbers measure the mode, not the cost of a roll.** 12 s, 8 s and 9 s are
bounds on the spread between nodes running `pg_sleep` scripts on a container
fixture, chosen to tell "together" from "in turn". They are not a per-node
duration, a handoff interval, or a mixed-window length, and no source publishes
any of those - which is the chapter's own statement and this directory's limit
too. A real migration's cost is the migration's, and all at once changes the
wall-clock sum to roughly the maximum rather than reducing the work.

**It does not measure how much shorter the window gets.** The quantity the mode
exists to reduce - how long the cluster runs two schemas - is the one nothing
here produces, because it would need a real migration on a real cluster under
real load. The **derived** lower bound in turn is the sum of the per-node runs
plus 30 s for each node that is away; all at once replaces the sum with the
longest single run, and nothing above turns either into seconds.

**It does not show the gate.** For the length of any roll the schema gate holds a
synced table whose columns differ between nodes out of row comparison, so a mixed
window presents as one schema difference rather than as every row looking
divergent. **Tested** by `32_schema_change.sh`, and it is chapter 14's;
`ex/p2/12-gate/` is where it sits in this tree.

**It says nothing about whether to use the mode.** A bad migration reaching every
node is a worse outcome than a halted roll, and nothing in this path records a
compatibility verdict - `ex/p2/08-diff-verdict/`, shipped in `sge` 2.6.0. The
**design** that would make a forced all-at-once roll safe, by pausing writes to
the changed tables, is `sge/rollout.md` answer 8, dated 2026-12-01, and nothing
of it is built.

## Source

`yt-cluster/sge_worker.md` - section 2 for the `C` rows and what `sge` is and is
not told, section 5 for the all-at-once mode, the match by the row's `source`, a
failure stopping nothing, and the three sentences on what the mode does not
change; section 5's serial paragraph for the two payoffs it gives up. Status
header: 2026-11-04, `sge` 2.3.0 and `ytserv` 1.20.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W8, W8b, W8c, W8d, W8e, W8f, W8g,
W9, W9b, W9c and W9d, and the four scripts are its own; `topology/env.sh` line 60
for the six-node fixture; `topology/run_a.sh` line 50 for its nightly
membership. `ytserv/src/state/sge_worker_test.rs` -
`all_at_once_by_cluster_or_table` and `all_at_once_a_failure_stops_nothing`,
`#[test]` functions in the product's own source, compiled and run by `cargo test`
in `ytserv`. `ytcluster-types/protos/cluster.proto`, `SgeRoll`, for
`all_at_once` and `source` travelling with the roll between nodes.
`sge/rollout.md` answer 8, 2026-12-01, for the forced roll with writes paused,
which is design and not built. `ex/README.md` defines the four classes.
