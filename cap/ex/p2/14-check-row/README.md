# 14-check-row - a row that asks every node, and applies nothing

**Class: Verified** - every rule, state and refusal quoted below is an assertion
of a test that runs unattended, with the assertion named. The cluster half is
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, twenty-seven assertion groups in
the nightly's second topology group (`topology/run_a.sh`, `PART_2`); W18 to W22
are the groups this directory is built from, with W25 for the dump kind and W26
for the CI's way in. The unit half is
`ytserv/src/state/sge_worker_test.rs`, run by `cargo test --workspace` in the
nightly's `unit` suite. `check.sql`, `nothing-applied.sql` and `check.sh` here
are the same sequence driven by `psql` instead of the repository's fixture
helpers, and they **were not run**: the authoring machine has no PostgreSQL, no
container runtime and no cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the two test
files. For `check.sql` and `check.sh`: a multi-node lab with module `M`
configured and a script source every node can read, `psql` reaching every node,
and `NODES`, `ORIGIN`, `YX_DB`, `VER`, `COL` and `TBL` in the environment.
Steps 1 to 5 of `check.sh` write one check row and nothing else; step 6 is a
real roll and is held behind a second invocation. A `yt:dump` check additionally
needs a `pg_dump` of the server's major version or newer **on every node**,
`ytserv`'s login able to read every table, and UTF8.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the section *The check row: a read that applies nothing* - the
three forms, the verdict grammar, the one row per node, that it applies nothing
and that this is asserted rather than assumed, and the CI path with the boundary
that a retry and an abandon stay an operator's. Also *No answer is never the
same, and a difference stops nothing*, for the refusals and the record they
leave.

## What it shows

A check is one `insert` and three `select`s, and the interesting part is what
the three `select`s are allowed to say.

### The interface is a row, and the row is the whole interface

**Shipped**, `yt-cluster/sge_worker.md` section 7. Three kinds, one trigger:

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '1.4', 'yt:plan') returning id;
```

with `'yt:snapshot'` or `'yt:dump'` in place of `yt:plan`, at version `'0'`.
`check_kind` maps exactly those three words and nothing else, and the trigger
`yt_sge_roll` fires `pg_notify` for all three as well as for `yt:roll`
(**tested**, `a_dump_is_a_check_with_its_groups`, which asserts
`check_kind("yt:dump") == Some("dump")` and that `trigger_sql` contains
`'yt:dump'`). The trigger only saves time: each node looks at its own rows every
5 s anyway (**shipped**, `TICK`).

There is no `sge` subcommand for any of this. The tool has six - `migrate`,
`prepare`, `plan`, `snapshot`, `info` and `diff` (**shipped**,
`sge/src/main.rs` lines 189 to 194) - and none of them treats the history table
as an interface.

### The verdict is a sentence with up to three clauses

**Shipped**, `CheckOutcome::msg()` in `ytserv/src/state/sge_worker.rs`:

```text
yt:same
yt:differs <nodes>; no answer: <nodes>; failed: <node> <why>
```

and each clause appears only if it has members. The whole message is cut to 250
characters. Five assertions pin it, all **tested** in
`a_check_compares_what_nodes_answered`:

| the four nodes answered | the row |
|---|---|
| all four alike | `yt:same` |
| three `x`, one `y`, origin is the odd one | `yt:differs c` - and `reference` is `x`, "though the origin says otherwise" |
| two nodes, one md5 each, origin is `b` | a tie: the reference is the origin's |
| one answered, one still running, one errored, one silent | `yt:differs no answer: b,d; failed: c no psql` |
| nobody answered | `yt:differs no answer: a,b,c,d` |
| forty nodes, none answered | the message is 250 characters at most |

Two of those are worth saying in words. **A node that did not answer is never
`same`**, and it is named in a clause of its own. And **the reference is the md5
most nodes hold, except on a tie, when it is the origin's if the origin is
among the leaders** - `check_outcome` computes exactly that, falling back to the
first md5 in `BTreeMap` order when the origin is not.

### The states a row can carry, and the one that is not a node

**Shipped**, the `report` loop and the `insert` in `sge_check_finish`:

| `state` | `md5` | when |
|---|---|---|
| `same` | the node's | it answered, and its md5 is the reference |
| `differs` | the node's | it answered, and otherwise |
| `no answer` | NULL | it never answered, or it was still running when the wait ran out |
| `failed: <why>` | NULL | it answered with an error of its own |
| `YT-E1170 <state>, its text not fetched: <error>` | NULL | it had an answer and the origin could not fetch the text |
| `refused` | NULL | **the check was refused: one row, and `node` is empty** |

The md5 is written as `nullif($5, '')`, so the last four are NULL rather than
empty - which is why `ex/p2/14-groups/` finds them in the check table and in no
group. The `refused` row is the one that matters to a CI: a refusal is on record
as a row rather than as an absent row, so a CI polling for an answer gets one.
**Tested** twice - `a_checks_report_is_kept_per_node_and_its_row_marked`
asserts the refused case inserts exactly one row, and **W22a** asserts the
`state` is `refused` on a cluster.

### That it applies nothing is asserted, not assumed

**W18d and W18e** are the three assertions, and `nothing-applied.sql` is them by
hand:

| assertion | what it reads |
|---|---|
| W18d, first half | **no node** has the column the planned script would add |
| W18d, second half | **no node** grew a history row of its own for that version |
| W18e | `ok` on the check row is **false** |

`ok` is false by construction and not by luck: the update at the end of
`sge_check_finish` sets `ok = false` explicitly, with the comment "a check
applied nothing, and no version counts it" (**shipped**). **W18f** then rolls
the version that was planned and asserts it reaches every node, which is the
other half of the claim: a check does not consume the version it planned.

Two further assertions keep the plan honest about what a node's own run adds.
**W18b** asserts each node's text contains the script and the change
(`body like '%V90_0__pc.sql%add pc%'`), and **W18c** asserts that **no** text
contains `sge-tmp` - the per-node unpacking folder, which would make every node
differ from every other for no reason. **W18g and W18h** run the same plan again
after the roll and assert `yt:same` with nothing left to do.

### What refuses a check, and what waits for one

**Shipped**, section 7, and **tested** by
`a_check_is_refused_when_nodes_differ_by_design`:

| the cluster | the check |
|---|---|
| a worker holds a roll (`working`) | refused, "in progress" |
| a run is going on a node (`running`) | refused, "in progress" |
| a node holds a `yt:failed halted ...` row | refused, "halted" |
| a node holds a `yt:pending` row | refused |
| every node's own row says `yt:done` | allowed |
| an **earlier check's** refusal is on an operator's row | allowed - "it stops nothing" |

The last line is the one that keeps a CI from wedging itself: a refused check is
a `yt:failed` row, and a `yt:failed` row from a *check* is not a halt. The unit
test asserts exactly that, and `a_node_heard_of_a_halt_by_its_rows` asserts the
same distinction from the halt's side.

In the other direction a roll asked for while a check runs **waits** for it
(**shipped**, section 7; **tested**,
`a_roll_waits_for_a_check_and_refuses_another_commit_of_a_version_rolling`), and
**W22b** asserts on a cluster that the roll a refused check ran beside was not
disturbed.

### Three limits, and they are limits rather than measurements

**Shipped** constants in `ytserv/src/state/sge_worker.rs`:

| constant | value | what it bounds |
|---|---|---|
| `AWAY_WAIT` | 30 s | a node that has not answered is `no answer` |
| `CHECK_LIMIT` | 600 s | a check that hangs ends as failed after 10 minutes |
| `CHECK_KEEP` | 600 s | how long a node keeps the text it made, for the origin to fetch |
| `CHECKS_KEPT` | 20 | the checks a node keeps, the last ones |
| `CHECK_MAX` | 256 MiB | the most of another node's text a node will take |

**W21** is the 30 s one on a cluster: a node is stopped, and the row reads
`yt:differs no answer: <uuid>` with `no answer` in the check table. **W19f and
W19g** are the retention: twenty-five old check rows are inserted by hand, a new
check is run, and exactly 20 distinct `history_id`s remain - with the same count
of history rows, because an older check's untargeted `yt:` row is deleted with
its check rows. `ex/p2/14-node-answers/` has the arithmetic for why 20.

### A CI reaches this without rights on the history table

**Shipped**, `yt-cluster/sge_worker.md` section 12 gap 6 and
`ytserv/src/state/sge_worker.rs` - two functions and `SELECT` on the check
tables, granted to the role named in `C sge_role`. `CI_ROWS` is the whitelist,
and it is exactly four words: `yt:roll`, `yt:plan`, `yt:snapshot`, `yt:dump`.
**W26** asserts the whole boundary on a cluster:

| assertion | what it settles |
|---|---|
| W26 | a value that is not a role name is refused at the statement |
| W26a | the two functions and `SELECT` on the checks, on **every** node |
| W26b | **no** right on `sge_history` itself, on any node |
| W26c, W26d | the role adds a check, it runs, and the role reads its groups |
| W26h | `yt:done` through the function: refused, "not a row a CI may add" |
| W26j | a direct `insert`, `update`, `select` or `delete` on the history: permission denied |
| W26l | the role no longer named: its rights are gone on every node |

So the boundary the chapter draws is the code's: a CI may ask for a check, a
plan and a roll, and **a retry and an abandon are hand-written SQL by an
operator with rights on the table**. There is no function for either
(**shipped**, `CI_ROWS`), which is `ex/p2/14-halt-recovery/`.

Beside the row, one message goes on `sge_notify_queue` with `check`, `id`,
`origin` and `outcome` `same` or `differs`, plus a node list carrying each
node's reason (**shipped**, `sge_notify_check`). It is skipped entirely when no
queue is configured.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh` (W18 to W22, W25, W26) and
`ytserv/src/state/sge_worker_test.rs`. To run them:

```sh
cargo test -p ytserv state::sge_worker                   # the unit half
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh   # the cluster half
```

The lab half, which was not run:

```sh
export NODES="n1 n2 n3" ORIGIN=n1 YX_DB=app
export VER=90.0 COL=pc TBL=sw_t

sh check.sh            # steps 0 to 5: one check row, and the three assertions
sh check.sh roll       # step 6, which APPLIES $VER

psql -X -h n1 -d app -f check.sql                       # the reads, by hand
psql -X -h n1 -d app -v id=42 -v ver=90.0 -v col=pc -v tbl=sw_t \
  -f nothing-applied.sql                                # once per node
```

`check.sh` asks every node whether a check is even allowed before it writes the
row, because a check during a roll is refused by design and a reader should see
that happen on purpose rather than by accident. `nothing-applied.sql` is run
once per node: the three assertions have to hold everywhere, and the second of
them is about rows that only that node holds.

## What to look for when it is run

- **The row leaving `yt:plan`.** A row still saying the word it was written with
  has not been answered. That is not a failure state; it is the state of a check
  still running, and `yt_info('E')` says `checking <kind> of <db>: <n> of <m>
  nodes answered` while it is.
- **`ok = f` on the check row.** The single most load-bearing character in this
  directory. A check row with `ok = t` would be counted as a version by `sge`.
- **One row per node in `sge_history_check`, and no more.** Fewer means a node
  was not asked; more means a second check wrote under the same id.
- **A `no answer` clause naming a node you did not expect.** Read it as a node
  that was away for 30 s, not as a node that agrees. The two readings are
  opposite and the row deliberately does not let them blur.
- **A `refused` row with an empty `node`.** That is the refusal on record, and
  it is the correct outcome while a roll is going. Retrying it immediately will
  get the same answer.
- **`yt:differs` and then a later `yt:roll` going through anyway.** That is
  the chapter's disappointment and it is the designed behaviour: a difference
  stops nothing, and no option makes it do so.
- **Twenty distinct `history_id`s in the check table, and not twenty-one.** If a
  twenty-first survives, the retention statement did not run, and a CI checking
  on every merge will eventually push a roll's rows out of the 200 a node reads.

## What it cannot show

- **Nothing here was run**, so no verdict, md5, size or timing in this README
  came from a cluster. Every statement quoted is quoted from the test, from the
  source, or from `sge_worker.md`.
- **The cost of a check.** No source gives it at any cluster size, and this
  directory measures nothing: not the wall time of a plan, a snapshot or a dump,
  not the bytes each node's text runs to, not what a dump's `pg_dump` costs a
  busy node. It is the first thing an operator asks and the chapter lists it as
  unanswered.
- **What each depth can and cannot see.** This directory is the mechanism; the
  three depths and the differences each one misses are
  `ex/p2/14-three-depths/`, and the reading of several texts is
  `ex/p2/14-groups/`.
- **Anything about a difference that is real.** Every check here is expected to
  come back `yt:same`. A check that names a node hands an operator a question,
  and no option, column or practice records an accepted per-node difference -
  which the chapter marks **asserted** and leaves open.
- **The dump's prerequisites failing.** A missing `pg_dump`, a login that cannot
  read every table, or ten seconds of lock patience running out are each a
  `failed` entry rather than a verdict; `a_dump_asks_the_database_what_to_leave_
  out_and_reports_pg_dump_failing` is that path as a unit test, and nothing here
  stages it.

## Source

`yt-cluster/sge_worker.md` section 7, *Comparing every node: a plan, a snapshot
and a dump*, for the three inserts, the verdict grammar, the 30 s and 10 minute
limits, the last 20 checks, the groups view, the refusals, that it stops nothing
and the queue message. Section 12's table of what the design builds on, and gap
6 for the CI having no access of its own.
`ytserv/src/state/sge_worker.rs` - `check_kind` for the three words;
`CheckOutcome::msg()` and `check_outcome` for the verdict and the reference;
`sge_check_finish` for the per-node rows, the `nullif($5, '')`, the `refused`
row, `ok = false` and the retention statement; `sge_notify_check` for the queue
message; `CI_ROWS`, `AWAY_WAIT`, `CHECK_LIMIT`, `CHECK_KEEP`, `CHECKS_KEPT` and
`CHECK_MAX` for the constants; `check_table_sql` for the check table's columns.
`ytserv/src/state/sge_worker_test.rs` - `a_check_compares_what_nodes_answered`,
`a_check_is_refused_when_nodes_differ_by_design`, `a_checks_tag_names_its_
database`, `a_dump_is_a_check_with_its_groups`,
`a_checks_report_is_kept_per_node_and_its_row_marked`,
`a_check_is_begun_once_for_a_row_while_it_runs`,
`a_roll_waits_for_a_check_and_refuses_another_commit_of_a_version_rolling` and
`a_dump_asks_the_database_what_to_leave_out_and_reports_pg_dump_failing`.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W18 to W18i for the plan and the
three assertions, W19 to W19g for the snapshot and the retention, W20 for a
difference named, W21 for `no answer`, W22 and W22a for the refusal on record,
W25 for the dump kind, W26 for the CI's role.
`sge/src/main.rs` lines 189 to 194 for the six subcommands.
`ex/p2/14-node-answers/` for the other way to check state and for the 200-row
window, `ex/p2/14-three-depths/` for what each kind can see,
`ex/p2/14-groups/` for the reader's view, `ex/p2/14-halt-recovery/` for the two
moves a CI may not make, `ex/p2/11-deploy-gate/` for the CI path into these rows
at chapter 11, and `ex/README.md` for the four classes.
