# 14-node-answers - six answers, one window, and the answer no node gives

**Class: Verified** for the rules quoted below - each is an assertion of a test
that runs unattended, with the test named. The unit half is
`ytserv/src/state/sge_worker_test.rs`, run by `cargo test --workspace` in the
nightly's `unit` suite; the cluster half is
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, twenty-seven assertion groups in
the nightly's second topology group (`topology/run_a.sh`, `PART_2`), of which
W1, W2 and W3 are the ones used here. `node.sql` and `every-node.sh` are the
same reads from the command line and **were not run**: the authoring machine has
no PostgreSQL, no container runtime and no cluster, so **no cluster output is
shown in this directory**.
**Class: Simulated** for `window.py` alone - a self-contained program, no
database, which **was run here** and whose output is pasted below exactly as it
printed. It is arithmetic over two shipped constants and models an argument
about what a node can still see; it exercises no product code and is evidence
about nothing else.
**Requires:** for the quoted half and for `window.py`, nothing but `python3`.
For `node.sql`: `psql` and a connection to one node's own database. For
`every-node.sh`: `psql` reaching **every** node, `NODES` and `YX_DB` in the
environment, and optionally `T` naming a table to compare. Both read only and
write nothing, so they are safe on a running cluster.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the section *A node answers for itself, and for nothing else* -
that there is no status query for a roll, that each node's `sge_history` holds
that node's part only, that an operator cannot label another node's rows, and
that "checking state" is therefore N reads set side by side or one check row.
Also the last section's point that the chapter's figures are limits rather than
measurements, which `window.py` makes true of its own numbers too.

## What it shows

Three things: what one node will say, what six of them say together, and how
much of a cluster's past a node can still see.

### What a node answers about, and about what it will not

Four surfaces, all **shipped** (`yt-cluster/sge_worker.md` section 7):

| surface | what it answers |
|---|---|
| gRPC | this node's own part of a roll, and whether its worker holds one |
| `yt_info('E')`, the `sge` row | the worker's state, five values, below |
| `sge_history`, rows `msg like 'yt:%'` | this node's part, and the untargeted rows |
| `sge info` | **one** node's deployment status, as JSON |

Not one of the four is cluster-wide. `node.sql` is the third of them written
out; `every-node.sh` is the second and third asked of every node in turn.

### The `sge` row has five values, not four

**Shipped**, `ytserv/src/state/sge_worker.rs` - `STATUS` is set at six call
sites and `info_value()` turns an empty one into `off`:

| value | where it is set |
|---|---|
| `off` | the empty status: module `M` holds no row, so the worker is not on |
| `idle` | a roll, a check or a halt has let go |
| `rolling <db> version <v>: <n> of <m> nodes` | the node whose worker holds the roll (`sge-worker-rolling` in `ytserv/locales/en.yml` line 320) |
| `halted <db> version <v>: <n> node(s) failed` | that worker, after the halt |
| `checking <kind> of <db>: <n> of <m> nodes answered` | that worker, while a check row runs |

**One addition to the chapter, and it is an addition to the book rather than a
correction of the code.** The chapter lists four - `off`, `idle`, `rolling ...`
and `halted` - and the fifth, `checking ...`, is the one an operator sees most
often if a CI writes check rows. It matters to a reader of this chapter because
a node that says `checking` is not idle, and a roll asked for then waits for the
check (**shipped**, section 7).

Three of the five are **tested**: W2c asserts `off` before module `M` holds a
row, W1b asserts `idle` once it does, and W3f asserts `idle` again after a roll.
W8g asserts the negative case that matters for the fourth - after a retry
finishes, the origin's row no longer starts with `halted`.

### A node's rows are its own, and cannot be lent

`node_state` reads one node's reply into one of five states, and five of its
assertions are the whole of this section. **Tested**,
`what_a_nodes_answer_says`:

| the reply | the state | what it settles |
|---|---|---|
| no reply at all | `Away` | silence is a state with a name |
| a reply with no rows | `Todo` | nothing done here yet |
| `yt:pending` then `yt:done` | `Done` | the newest row wins |
| `yt:failed no such table` | `Failed(reason)` | the reason travels in the row |
| `yt:pending`, no run going | `Todo` | **a run that died is work to do** |
| `yt:pending`, a run going | `Running` | the two look identical from SQL alone |
| a row whose `target` names another node | `Todo` | **a physical copy carries its source's rows, not its own** |

The last line is the one an operator has to hold on to. The test's own comment
says it: "a physical copy carries its source's rows: not its own". A node cloned
from a machine that was on version 2.0 reads as having nothing done, because the
rows it brought name the other node in `target`.

And the rows cannot be relabelled into place, because `db_target` is set per
node by `ytserv` rather than by hand. The cluster half asserts the operator's
side of that: **W3g** writes `('roll', 'nobody', 'Y', '0.1', 'yt:pending')` by
hand and asserts, after 8 seconds, that **no row for that version appears for
any node of the cluster** - a hand-written `yt:pending` against a name that is
not a node's uuid starts nothing.

Where the history itself lives is settled too. **Tested**,
`where_the_history_lives`: `public.sge_history` by default, `hist` means
`public.hist`, `ops.` means `ops.sge_history`, and `a b`, `a;drop`, `1a`, `.t`,
`a.b.c` and `a."b"` are each refused.

### The two cases that look identical, and the one way out

A `yt:pending` row that does not change is either a run still going or a run
that died. From SQL they are the same row; the difference is whether a worker
holds it, which is a gRPC answer, and `node_state` distinguishes them on exactly
that (**tested**, the two `yt:pending` lines above). Three timings bound what
follows, all **shipped** constants in `ytserv/src/state/sge_worker.rs`:

| constant | value | what it is |
|---|---|---|
| `TICK` | 5 s | how often each node looks at its own rows, told by the trigger or not |
| `LEAD_CHECK` | 15 s | how often a leader asks every node about a roll no worker holds |
| `UNRUN_SHOWN` | 60 s | how long a node that cannot write its row says so |

A roll has no deadline of its own (**shipped**, section 7), so there is nothing
to appeal to: a migration can take hours. The only documented way to end a
script that will not return is on its own node, and the roll then halts:

```sql
select pg_terminate_backend(pid) from pg_stat_activity
 where application_name = 'sge-roll';
```

**Shipped**, section 7. There is no cancel that leaves the cluster where it was,
and `ex/p2/14-halt-recovery/` is what follows.

### How much of the past a node can still see

Two numbers, both **shipped** in `ytserv/src/state/sge_worker.rs`:

- a node's monitor reads **the last 200** `yt:` rows of its own history, oldest
  first - `sge_rows`, whose statement ends `order by id desc limit 200`;
- **the last 20 checks** are kept - `CHECKS_KEPT = 20` - and an older check's
  rows are deleted together with its own untargeted history row, by the
  `with kept as (...)` statement at the end of `sge_check_finish`.

The second exists because of the first: without it a CI writing check rows would
push a roll's rows out of the 200 a node reads. `window.py` does the arithmetic
over the two, and this is its real output:

```text
the window a node reads: 200 rows; the checks kept: 20

rows a roll leaves in ONE node's history, and the rolls that fit:

  shape                                 rows  rolls
  ------------------------------------ -----  -----
  a clean roll                             2     90
  a roll that halted and was retried       4     45
  a roll abandoned and replaced            6     30

  a clean roll = 2: the operator's untargeted row, and this node's own row
  a roll that halted and was retried = 4: the two above, the halt's own row (source halt), and the halted row
  a roll abandoned and replaced = 6: the two rows of each of the two versions, plus a halt's two

the checks can never take more than 20 of the 200 rows, whatever a CI does:

  checks per merge           kept      merges  rolls still in the window
  ---------------------- --------  ----------  ----------------------
  1                            20          20                      90
  2                            20          10                      90
  3                            20           6                      90
  5                            20           4                      90
  10                           20           2                      90
  20                           20           1                      90
  40                           20          <1                      90

  the third column is how many later merges a given check's text
  survives; the fourth does not move, which is the point: the cap is on
  the checks, so a CI cannot crowd a roll's rows out of the window.

what the arithmetic does NOT settle:
  - 90 rolls is a ceiling on what a node can still see, not a
    guarantee: any other writer of `yt:` rows into that history shares
    the same 180 rows.
  - nothing here says how long 90 rolls is in days.
  - the row counts per shape are read off the recovery statements, not
    counted on a cluster.
```

That is a partial answer to one of the chapter's own open questions - how fast
the twenty-check window closes against a CI checking on every merge. It closes
at 20 divided by the checks per merge, and it closes **only on the checks**: the
fourth column does not move, because the cap is on them. The rows-per-roll
column is **derived**, read off the recovery statements of section 8 rather than
counted on a cluster, and the program says so itself.

## How to run it

The quoted half needs nothing: it is read out of
`ytserv/src/state/sge_worker_test.rs` and
`yt-cluster-lite/tests/topology/38_sge_worker.sh`. To run the unit half:

```sh
cargo test -p ytserv state::sge_worker      # from the yt-cluster tree
```

and the cluster half, on a running fixture:

```sh
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The arithmetic, which **was** run here:

```sh
python3 window.py
```

The lab reads, which were not:

```sh
psql -X -h "$NODE1" -d app -f node.sql     # once per node, six times for six

export NODES="n1 n2 n3 n4 n5 n6"
export YX_DB=app
export T=sw_t                               # the table to compare, optional
sh every-node.sh
```

`node.sql` is run once per node because each node's history holds that node's
part only. `every-node.sh` does the same thing in one pass and prints the
answers side by side; both write nothing at all.

## What to look for when the lab reads are run

- **`off` on a node and `idle` on the others.** That is not a quorum question:
  it means module `M`'s rows have not reached that node, and nothing will roll
  to it. W1 is the assertion that the table and its trigger arrive everywhere.
- **A node whose own rows name a different `target`.** A cloned machine. Its
  rows are evidence about the node it was cloned from, and the honest reading is
  that this node has the migrations still to do.
- **Two nodes on different `script_tag`s with no `yt:failed` row anywhere.** A
  roll that is still going, or one that ended without reaching a node. Chapter
  2.13 has the first, and `yt_info('E')` tells them apart.
- **A `yt:pending` row that does not change.** Read `yt_info('E')` on that node
  before touching anything: `rolling` means wait, and `idle` means a leader will
  take the row up within 15 s.
- **Any `yt:failed` row.** Report the node and the reason and stop. The
  invariant is **shipped**, section 9: do not clear it to unblock yourself.
- **A count near 200 in query 6 of `node.sql`.** The oldest rows of that node's
  history have left the window the monitor reads. Nothing is lost - the rows are
  still in the table - but a leader's view of what rolled is built from the 200.

## What it cannot show

- **Nothing here was run against a cluster**, so no row, timing or transcript
  below the `window.py` block came from one. Every statement quoted is quoted
  from the test or from `sge_worker.md`.
- **The one answer none of these gives is the point of the directory**, and a
  reader should not take `every-node.sh`'s last section for a substitute. Its
  column comparison is made on the host that ran it, over one table, over column
  names and types. It sees no index, no constraint, no `NOT NULL`, no trigger,
  no function and no grant. `ex/p2/14-three-depths/` is what does.
- **It does not distinguish a run that is going from one that died.** That is a
  gRPC answer and `psql` cannot ask for it; `yt_info('E')` on the node in
  question is as close as SQL gets.
- **`window.py` measures nothing.** It is arithmetic over two constants, and it
  prints its own three limits. In particular it does not say how long 90 rolls
  is in days, which is the form an operator would actually want.
- **It stages no failure at all.** Every halt, refusal and recovery in this
  chapter is `ex/p2/14-halt-recovery/`.

## Source

`yt-cluster/sge_worker.md` section 7 for the four reading surfaces, the `msg`
vocabulary, the no-deadline rule and `pg_terminate_backend` against
`application_name = 'sge-roll'`; section 1 for each node's history holding that
node's part only and for `db_target` being set per node by `ytserv`; section 9
for the invariants a reader of a `yt:failed` row is bound by.
`ytserv/src/state/sge_worker.rs` - `info_value()` and the six `show(...)` call
sites for the five `sge` values; `sge_rows` for the 200-row read;
`CHECKS_KEPT`, `TICK`, `LEAD_CHECK` and `UNRUN_SHOWN` for the four numbers; the
`with kept as (...)` statement in `sge_check_finish` for an older check's rows
going with its history row.
`ytserv/locales/en.yml` line 320 for the `rolling` format string.
`ytserv/src/state/sge_worker_test.rs` - `what_a_nodes_answer_says` and
`where_the_history_lives` for every assertion quoted above.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W1 and W1b for the table, the
trigger and `idle`; W2c for `off`; W3f for `idle` again; W3g for a row naming no
node of the cluster; W8g for a halt no longer said. Its `differing()` and
`same_schema()` helpers are the shape `every-node.sh` follows.
`yt-cluster-lite/tests/topology/env.sh` lines 168 to 172 for the deterministic node
uuid, which is why `target` cannot be written by hand.
`ex/p2/14-check-row/` is the other way to check state, `ex/p2/14-halt-recovery/`
is what a `yt:failed` row leads to, and `ex/README.md` defines the four classes.
