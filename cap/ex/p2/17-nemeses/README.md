# 17-nemeses - the correctness case at its smallest

**Class: Illustrative** - not run for the book, so **no output is shown
anywhere in this directory**. The authoring machine has no PostgreSQL, no
container runtime and no cluster. The run instructions below are complete, so
running it on a lab needs nothing written first.
**Requires:** a three-node lab, `psql` on the node you run it from and the
ability to reach the other two, `NODE1` (the leader) `NODE2` `NODE3` and `YX_DB`
in the environment, `public.nem_load` registered as a synced table between the
two stages, and `NEM_KILL` and `NEM_REVIVE` - two commands that stop and start a
node, which the script will not guess. No container runtime is assumed: the
victim can be a systemd unit, a container or an LXD box, because the two
commands say which.

**Chapter:** 2.17, *Verified, and not built*
**Supports:** the section *One check argues correctness; the rest catch
regressions* - that W10 is the only one of the twenty-seven groups that is an
argument rather than a smoke test, and that the shape of its assertions is the
shape of chapter 13's whole claim. Also *A claim is worth checking only if it
can fail*, for the proposition the assertions falsify.

## What it shows

W10 of `yt-cluster-lite/tests/topology/38_sge_worker.sh`, reduced to the smallest
thing that still argues. The original kills one node, pauses one, cuts one off
the network and takes two down together, during a single roll, on a seven-node
container fixture, with a writer going throughout. This keeps one nemesis and
three nodes, because the argument does not need four faults and a three-node
lab cannot afford them.

**Shipped** mechanism, **tested** in the nightly: the group is in
`38_sge_worker.sh`, which runs in the nightly's `topology-2` suite. **Not
measured**: the suite reported 368 checks on the run of 2026-11-30 for this
script and one other together, and W10's own share of that is published nowhere.

The reduction keeps four things and drops everything else:

1. **a roll that is serial.** DDL does not travel on the replication path, so a
   schema change is applied node by node and for the length of the roll some
   nodes have the new shape and some the old. The script applies the DDL by hand
   in the worker's own order - the origin, the other follower, the leader last -
   so that a three-node lab needs no worker running to show the case.
   **Shipped**, `yt-cluster/sge_worker.md` sections 1 and 5.
2. **writes going on beside it**, from every node in turn, one every third of a
   second. Without them the roll is a schema migration and not a correctness
   case.
3. **one node killed in the middle of it**, before its own step, and brought
   back. Killed rather than paused, because a kill takes PostgreSQL and `ytserv`
   together and is the harsher of the two.
4. **an oracle that is the client's own record**, not the database's. `writer.sh`
   logs what the client was *told*, and the judgement at the end is against that
   log.

## The four assertions, and why the chapter counts three

`nemesis.sh` ends with four labelled assertions. They correspond to W10, W10b,
W10c and W10d of the original:

| here | the original | what it asserts |
|---|---|---|
| N1 | `W10` with `same_schema W10` | every node ends on the same schema - every column with its type and nullability, in position order |
| N2 | `W10b` | more than ten writes were acknowledged while the roll ran |
| N3 | `W10c` | every node holds the same rows, by count and an md5 over the ids |
| N4 | `W10d` | no acknowledged write is missing, and no refused write is present |

The chapter speaks of three assertions at the end, and that is the right count
for what they establish: N1, N3 and N4 are the claim, and **N2 is a
precondition.** A green N1, N3 and N4 over a roll during which nothing was
written proves nothing at all, which is why N2 is asserted and not merely
printed. A failing N2 means the window was missed, not that the rule was broken,
and the script says so in those words.

N4 adds one half the original does not label separately: a **phantom** - a row
the client was told had *not* committed and that is there anyway. The original's
W10d counts lost writes only; the migration suite's own oracle counts lost,
phantom and foreign, and `ex/p2/17-writer-oracle/` is that. Counting phantoms
here costs two lines and makes N4 symmetric, which is worth the asymmetry with
the original. **Derived**, this book's addition, and stated as one.

## The third value, and the one time W10d found something

A write counts as acknowledged only when `psql` printed no error **and** ended
with status 0. The second half is not caution for its own sake. The comment at
`38_sge_worker.sh` line 87 records why: on the nightly of 2026-11-18, a `docker
exec` killed along with its container ended 137 having printed nothing, was
counted as acknowledged, and produced W10d's one lost write. The cluster had
lost nothing; the harness had counted a write nobody was ever told about.

So the writer here logs three outcomes, and only the first is the oracle:

- `ack` - `psql` said nothing and ended 0. The client was told it committed.
- `refused` - `psql` said something. The client was told it did not commit.
- `unknown` - `psql` said nothing and did not end 0. **Nobody was told
  anything,** so either outcome is correct and N4 does not judge it.

**Shipped** reasoning, cited to the line. It is the single most transferable
thing in this directory: a correctness test whose oracle is "what the client was
told" has to have somewhere to put the writes where nothing was told.

## How to run it

Two stages, because registering a table is the operator tool's job and not this
script's to guess.

```sh
export NODE1=... NODE2=... NODE3=...        # NODE1 is the leader
export YX_DB=app
sh nemesis.sh                               # stage 1: creates the two tables, stops
# register public.nem_load as a synced table with the operator tool
export NEM_KILL='ssh "$1" sudo systemctl stop postgresql ytserv'
export NEM_REVIVE='ssh "$1" sudo systemctl start postgresql ytserv'
REGISTERED=1 sh nemesis.sh                  # stage 2: the roll, the nemesis, the assertions
```

`NEM_KILL` and `NEM_REVIVE` are run with the victim's address as `$1`. On a
Docker lab they are `docker kill "$1"` and `docker start "$1"`. `NEM_VICTIM`
picks the victim, `NODE3` by default - the last follower, so the kill lands
while the roll still has work to do. `NEM_WORK` is where the writer's log goes,
`/tmp/nemesis` by default; it is kept after the run on purpose, because it is
the oracle. The script drops its two tables and restarts nothing but the victim.
`yt-cluster-lite/tests/it_init.sql` is the reference for what a fresh node needs
before any of this.

## What to look for when it is run

- **N2 before anything else.** Read the acknowledged count first. A run with
  nine acknowledged writes has not tested the case, whatever N1, N3 and N4 say.
- **Refused writes are expected, and from which nodes matters.** A write offered
  from a node that has migrated fails while any member lacks the column - that
  is the rule, not a fault, and `ex/p2/12-mixed-window/` is the directory for it.
  What N4 asserts is that such a write left no row anywhere.
- **N3 may take a while.** The killed node catches up on its own; the script
  waits up to four minutes and prints the differing digests if it does not.
  A difference that persists past that is the interesting result.
- **A non-zero `unknown` count is normal and is not a pass.** Those writes are
  not judged. If the count is large, the run says less than it looks like it
  does, and the original's W10d comment is the reason to care.
- **N4 naming a lost id.** Before reading it as a cluster fault, check whether
  the id's line was written as the victim went down - that is exactly the
  accounting fault of 2026-11-18, and it lives in the harness.

## What it cannot show

**One nemesis is not four.** A kill and a revive do not exercise a pause, a
network cut, or two nodes down together, and the second of those is where a
cluster's membership logic is hardest. Only the original W10 does all four, and
only on the seven-node fixture.

**Three nodes is the thinnest quorum there is.** With one node away the other
two are the majority, so nothing here tests what happens below quorum. The
seven-node fixture exists partly for that reason.

**It times nothing.** The length of the mixed window is the quantity the chapter
says no source publishes, and a script with `sleep` in it cannot supply one.

**It argues about rows and shape, not about meaning.** Whether a migration lands
on the right side of a subterm - the problem the design analysis calls the real
correctness problem in a cluster - is **not built**, so there is nothing for an
assertion to catch. N1 to N4 can all pass on a cluster whose rows have had their
meaning changed under them on some nodes and not others.
`yt-cluster/sge_worker.md` section 10 and `yt-cluster/rdbm.md` section 3, the
second being a file whose own third line says nothing in it is implemented.

## Source

`yt-cluster-lite/tests/topology/38_sge_worker.sh` - the header's W10 at lines 24 to
27; the group's body at lines 358 to 420, from which the roll order, the nemesis
sequence, the writer and the four assertions are taken; and the `cw_ack` comment
at lines 85 to 90 for the third outcome and the lost write of 2026-11-18.
`yt-cluster-lite/tests/topology/run_a.sh` line 50, which puts the script in the
nightly's `topology-2`, and `yt-cluster-lite/tests/nightly/results.yaml` entry
`20261130-040041` for that suite's 368 checks.
`yt-cluster-lite/tests/topology/32_schema_change.sh` - its header, for what "the same
schema" is taken to mean here and why triggers are left out of the comparison.
`yt-cluster/sge_worker.md` sections 1, 5, 6 and 10 - DDL off the replication
path, the roll order, the operator's obligation during a roll, and the four
unbuilt items. `yt-cluster/rdbm.md` section 3 for the ordering problem.
`yt-cluster-lite/tests/it_init.sql` for what a fresh node needs.
`ex/p2/12-mixed-window/` for the asymmetry by origin, and
`ex/p2/17-writer-oracle/` for the three-way judgement. `ex/README.md` defines
the four classes.
