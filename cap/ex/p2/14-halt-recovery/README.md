# 14-halt-recovery - the halt that outlives its node, and the two ways out

**Class: Verified** - every row, refusal and recovery statement quoted below is
an assertion of a test that runs unattended, with the assertion named. The
cluster half is `yt-cluster-lite/tests/topology/38_sge_worker.sh`, twenty-seven
assertion groups in the nightly's second topology group (`topology/run_a.sh`,
`PART_2`): W4 for the halt and the retry, W15 for the abandon, W16 for a node
that cannot write its row, W17 for one never told the roll finished, and W27g to
W27k for a row of another commit written while a roll halted. `V2_0__block.sql`
is that test's own script verbatim. The unit half is
`ytserv/src/state/sge_worker_test.rs`, run by `cargo test --workspace` in the
nightly's `unit` suite. `halt.sh`, `retry.sql` and `abandon.sql` are the same
sequence driven by `psql` instead of the repository's fixture helpers, and they
**were not run**: the authoring machine has no PostgreSQL, no container runtime
and no cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the two test
files. For `halt.sh`: a four-or-more-node lab, `psql` reaching every node,
`psql` and `git` present on **every** node because that is what `sge` executes
scripts through, module `M` configured with a source every node can read,
`sw_t (id int primary key, v text)` on every node, `V2_0__block.sql` copied into
that source on every node, and `NODES`, `ORIGIN`, `LEADER`, `FAIL` and `YX_DB`
in the environment. `ORIGIN` and `FAIL` must both be followers. `halt.sh`
**applies a schema version and deliberately halts a roll**; both routes leave
the cluster recovered, and an interrupted run leaves a halted roll that
`retry.sql` is how to get out of by hand. The `stop-node` route additionally
needs whatever the lab uses to stop and start a node, which the script does not
guess at.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the sections *Why a roll halts, and what the halt blocks*, *The
two ways out, and the case that only looks like a halt* and *Two edits on the
ledger, and the roll that applied and was wrong* - that a `yt:failed` row blocks
the next migration by design, that the halt outlives the node that caused it,
that the two exits are a judgement about the migration rather than about the
node, that deletion is not an abandon, and that nothing reverses an applied
version.

## What it shows

One halt, read from every node, then each of the two exits. The failure is
staged without any fault injection at all.

### The failure, staged with one `create table`

`sw_block` is created by hand on one node first, so `V2_0__block.sql` - a single
`create table sw_block (x int);` - succeeds everywhere except there and halts
with PostgreSQL's own `already exists`. **Shipped** as the ordinary shape of the
failure; **tested** as **W4**, whose assertion is that the node's own row says
`yt:failed <reason>` with the reason in it.

That matters because the chapter's taxonomy of causes is weaker than this. The
author's own account names three - a lock, a constraint, and a uniqueness
violation against rows already there - and it is **asserted**, from
single-database practice before any of this ran on a cluster: **two of the three
appear in no test, no error code and no sample row in any source**. The one
cause a named test exercises is none of the three. This directory is honest
about that by staging the one that is tested.

### The six words, and the one with no target

**Shipped**, `sge_worker.md` section 7, and the constants are in
`ytserv/src/state/sge_worker.rs`:

| `msg` | constant | what it says |
|---|---|---|
| `yt:roll` | `MSG_ROLL` | the operator's row: start a roll, or one still going |
| `yt:pending` | `MSG_PENDING` | this node was told, and has not finished |
| `yt:done` | `MSG_DONE` | applied; on the operator's row, when every node is done |
| `yt:failed <reason>` | `MSG_FAILED` | applied and failed. On an operator's row: refused |
| `yt:failed halted <node>: <reason>` | `MSG_HALTED` | **no target**: the roll is halted, whoever failed |
| `yt:abandoned` | `MSG_ABANDONED` | given up by an operator: no node finishes this version |

The fifth is the cluster worker's word, and its source comment gives the reason
it exists: "a failed node that goes down says nothing itself, and the roll stays
halted". That is the whole mechanism of the next section.

### The halt outlives the node that caused it

Four assertions, and the order they are made in is the argument:

| assertion | what it settles |
|---|---|
| W4 | the failing node's own row says `yt:failed <reason>`, in the database's words |
| W4b | **the leader's row for that version is empty** - the roll halted before reaching it |
| W4e | the operator's row says `yt:failed halted <node>: <reason>` |
| W4c | a roll of **another version** is refused while one is halted |
| W4f | the failed node **stopped**, and after 45 s the leader is still not reached |
| W4g | and the leader still says `yt:failed halted` on its own untargeted row |

W4b is the serial roll's whole value made into an assertion: the leader is
untouched, so the operator knows exactly how many nodes carry the new schema.
W4f and W4g are what make a halt a lock rather than a message - the failed node
is gone, with its row, and nothing moves on.

The leader's side of that is **tested** as a unit too.
`what_a_leader_takes_over` asserts five things about what a leader will and will
not adopt, and three of them are this section:

- a `yt:pending` row with no worker over it **is** taken up - "a run that died";
- a version a node reports `yt:failed` on is **not** - "halted: the operator's";
- halted, with the failed node away and another node done, is **not** taken up -
  "the disagreement is not a roll to finish";
- abandoned on any node that answers is **not** taken up, whether another node
  is pending or done;
- the row a node's own operator wrote is that node's to start, not a leader's.

And `a_node_heard_of_a_halt_by_its_rows` draws the line that keeps the halt from
being too wide: **a refused row is no halt.** `yt:failed not a whole commit` on
an untargeted row is a refusal, and a leader does not read it as a halted roll.

### Retry, when the node was wrong

**Shipped**, section 8. Fix the node, then set its row back; a leader takes it
up within 15 s (`LEAD_CHECK`), the roll finishes, and the `halted` rows close as
`yt:done`.

```sql
update public.sge_history set msg = 'yt:pending', ok = false
 where target = '<the node>' and version = '1.4';
```

**Tested** by **W4d** (set back, it finishes on every node) and **W4h** (the
roll's end is said on the operator's row). The same route is asserted twice more
in other shapes: **W8e and W8f** under `sge_all_at_once`, and **W27i and W27j**
inside the refusal group.

Where the halt was a node that could not write its row at all - no such database
on it - there is no row of that node's to set back, so the **operator's** row
goes back to `yt:roll` with `ok = false` instead, and the row the halt left
beside it, source `halt`, can be set back by the same wider statement without
harm. **Shipped**, section 7; **tested** as **W16c**, after **W16** asserts the
roll halts rather than hanging and **W16a** asserts the reason arrives **in the
database's own words** (`does not exist`). The node says it cannot start for
`UNRUN_SHOWN` = 60 s and then the roll halts, which is why `halt.sh`'s W16-shaped
path waits 62 s before setting back. **W16b** asserts the leader was not reached
there either.

### Abandon, when the migration was wrong

**Shipped**, section 8. On every node holding rows of that version, then roll a
later one:

```sql
update public.sge_history set msg = 'yt:abandoned', ok = false
 where msg like 'yt:%' and version = '1.4';
```

**W15** stages it and **W15b** asserts the half that matters - after 35 s, two
of a leader's looks, **no leader has finished it**: no row of that version on the
leader says anything but `yt:abandoned`. **W15c** then asserts a later version
goes. `what_a_leader_takes_over` is the unit-level version, with two assertions:
abandoned and done on another node, and abandoned and pending on another node,
are each left alone.

**Deleting the rows is not an abandon and must not be used as one.**
**Shipped**, section 8: nodes that still hold them would disagree with the nodes
that do not, and a leader reads that disagreement as a roll to finish - so a
delete can restart the very migration being abandoned. `what_a_leader_takes_over`
is the mechanism: `abandoned("d", [done("l","1"), done("a","2")])` returns
version 2, because the two nodes disagree, and the comment is "the worker died
between two nodes: they disagree". A node with no rows at all reads the same way
- "or a node joined". Deletion has exactly one use, **shipped** in section 8: a
node rebuilt from scratch, which picks the migrations up through the ordinary
deploy path.

### The case that only looks like a halt

A node can miss the end of a roll, since that is a message sent once. When every
node's own row says `yt:done`, a leader turns a stale `halted` row done within
15 s, and later rolls go - and **it needs every node to answer**. **Shipped**,
section 8; **tested** three ways:

| assertion | what it settles |
|---|---|
| W17 | a `yt:failed halted as if never told` row inserted by hand is **gone** within 60 s |
| W17b | a later version rolls afterwards |
| `a_finished_roll_a_node_was_not_told_of` | the four cases where it must **not** fire |

The four negatives are the interesting half, and each has its own assertion:
another database's rows, nothing halted, a node whose own row is still
`yt:pending`, a node with **no row at all** ("it could not write one"), a node
**away** ("away, and maybe the one that failed"), and a worker that still holds
the roll. A leader that closed a halt on partial information would be marking a
row done that did not apply, which is the first of the three invariants.

Whether an end is newer than the halt is decided by time where there is one and
by id otherwise, and **both** are **tested** in
`a_halt_is_over_when_the_end_of_the_roll_is_newer_than_it`, including the case
of an end on one node older than a halt on another, which is no end of it.

And a row of a **different commit** written while a roll was halting is neither
halted with it nor finished with it: **W27h** asserts it is refused on its own
terms while the halt stands, and **W27k** asserts it is still refused after the
halted roll has been finished. `a_newer_row_of_a_halted_or_done_version_is_held`
is the unit test, and it carries the exception that keeps recovery working: **the
row the roll was started from is never held**.

### What the code bounds about locks, and what it does not

The author's lock remedies do not survive the move to a cluster, and the chapter
says so (**asserted**): killing the blocking backend or restarting the
application fast are sound where one process dies rather than the service, and
here the application is `ytserv`, a node's `ytserv` is its membership, and the
only kill the sources document ends the roll.

What the code bounds is narrower and precise. SchemaGuard's `with_ddl_retry`
wraps each `ALTER TABLE` it generates for a declared table in a `DO` block -
**shipped**, `schema_guard/src/table.rs`, the `RPT1`/`RPT2` constants and the
`append()` that uses them:

```text
lock_timeout CONSTANT text := '1000ms';
max_attempts CONSTANT INT := 100;
...
      EXCEPTION
         WHEN lock_not_available THEN
           NULL;
...
      RAISE EXCEPTION 'Failed to perform DDL';
```

100 attempts at a 1000 ms `lock_timeout`, catching `lock_not_available` **alone**
and raising `Failed to perform DDL` when they run out. On a cluster it is one
field of the `C sg_migration` row and it is **off by default** - every field of
`MigrationOptions` defaults to false (**shipped**, `schema_guard/src/lib.rs`).
It covers an `S` (YAML) script's **generated** statements only, so a `V` or `P`
script run through `psql` gets none of it.

No other timeout is a roll's. The 10-second lock wait and 60-second statement
timeout belong to the read-only transactions a plan's digest asks its questions
in (**shipped**, `sge/src/dbm_digest.rs` line 611), and a roll has no deadline
at all.

### Two edits on the ledger: one endorsed, three never made

The endorsed one is the closest thing to a rollback here: when a function needs
its previous body back, clear the recorded checksum of the repeatable script
that installed it, so the file deploys again. The code bears it out and adds an
asymmetry the author's article does not state. **Tested**,
`a_changed_version_script_is_refused_only_with_checksum_on` in
`sge/src/dbm_log.rs`, which pins all three outcomes on one database:

| the recorded checksum | `checksum` | what `deploy` does |
|---|---|---|
| equal | either | returns `Ok(0)` - not run again |
| differs, script is `V` or `P` | `true` | **refused**, `SGE-E305` |
| differs, script is `V` or `P` | false | passed over silently, `Ok(0)` |
| differs, any other type | either | re-runs |

So clearing a `V` script's checksum achieves nothing, and only deleting its row
would make it run again - which the invariants forbid. **Nothing exercises a
repeatable re-deployed across a cluster to put a body back**: the unit test is
one database, and no topology assertion covers it. The edit also restores a
*file*, not an installed body, and nothing records which function body a node is
running, which is why the author marks a body with its version and ticket in a
comment (**asserted**). A node whose function was hand-patched reads as matching
at every depth except the dump - which is block C of
`ex/p2/14-three-depths/`.

The three never made are **shipped** as the agent invariants of section 9, and
`retry.sql` carries all three as comments so that nobody reaching for a
statement has to look them up:

1. never mark a row `yt:done` that did not apply;
2. never clear a `yt:failed` row to unblock yourself;
3. never start a roll while one is in progress or abandoned.

Nor has either kind of edit a command behind it. `sge` has six subcommands -
`migrate`, `prepare`, `plan`, `snapshot`, `info` and `diff` (**shipped**,
`sge/src/main.rs` lines 189 to 194) - and none treats the history as an
interface, so every recovery here is hand-written SQL.

### And nothing reverses an applied version

A refused deploy and an interrupted one have nothing to reverse: a `V` script
that opted out of the single transaction and failed partway is re-executed
**from the first line of the file** on the next attempt, with its earlier
statements already committed, which is why such a script is written to survive a
second run (**asserted**).

A roll that applied on every node and was wrong is a different problem, and
nothing in `sge` or the worker reverses an applied version - no down migration,
no `UNDO` artifact, no source describing one. The chapter's four reasons are
**asserted** design position, from the author's own article series, and this
directory does not improve on them: the application deployed after the schema
needs the new column; rows written since the roll live in the objects a reverse
script drops; a reversal run by hand can mistype the version boundary; and an
`UNDO` is itself a forward script, to a state the developer only believes
preceded the change. What replaces it is a rehearsal - dump, restore, obfuscate,
propagate down to a near-production copy, then a stress test and the statistics
compared - and **no command or setting performs any of it, and no source records
a rehearsal having been run**.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh` and
`ytserv/src/state/sge_worker_test.rs`. To run them:

```sh
cargo test -p ytserv state::sge_worker
cargo test -p sge dbm_log                                     # the one edit
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
export NODES="n1 n2 n3 n4" ORIGIN=n1 LEADER=n2 FAIL=n3
export YX_DB=app SRC=/tmp/sge_w
# copy V2_0__block.sql into $SRC on every node first

sh halt.sh retry          # stage, roll, read the halt, set back, finish
sh halt.sh abandon        # stage, roll, read the halt, abandon, check nobody
                          #   finished it
sh halt.sh stop-node      # stage, roll, read the halt, then stop and tell you
                          #   what to read while the failed node is away

psql -X -h n3 -d app -f retry.sql      # the statements by hand, one at a time
psql -X -h "$n" -d app -f abandon.sql  # once per node, for step 1
```

`retry.sql` is three alternative statements with placeholders in them, not a
file to run as a whole: there are three different halts and only one statement
matches any given one. `abandon.sql`'s step 1 is run **on every node** holding
rows of the version, which is what makes it an abandon rather than a local edit.

## What to look for when it is run

- **The leader's own row for the failed version being empty.** If the leader has
  a row for the version that failed, the halt did not hold and the serial roll
  lost its whole point.
- **`yt:failed halted` on every node, not only on the origin.** That is what
  keeps the halt after the failed node goes down.
- **The next version being refused.** A second roll starting while one is halted
  would be the most serious finding available in this directory.
- **The reason in the database's own words.** `relation "sw_block" already
  exists`, not a wrapper. W16a asserts the same for the missing-database case,
  and a reason that has been rewritten on the way is a reason an operator cannot
  act on.
- **After a retry: every node's own row `yt:done` and every operator row
  `yt:done`.** Report the count explicitly. "4 of 4 nodes" is the honest form,
  and so is "3 of 6 nodes migrated, halted on n4 with `<reason>`".
- **After an abandon: nothing but `yt:abandoned` for that version, on every
  node.** A `yt:pending` or `yt:done` there means a leader picked the version
  up, and the abandon did not hold - which is exactly what deleting the rows
  instead would have caused.
- **The `script_tag` the cluster is on afterwards.** `select distinct script_tag
  from public.sge_history where ok order by 1 desc`, on every node, and report
  it.

## What it cannot show

- **Nothing here was run**, so no row, reason, timing or transcript in this
  README came from a cluster. Every statement quoted is quoted from the test,
  from the source, or from `sge_worker.md`.
- **Two of the three causes the chapter names.** A lock and a constraint
  violation appear in no test, no error code and no sample row in any source
  here, and `halt.sh` stages neither. Whether they have been seen on a cluster
  at all is on the chapter's list to verify.
- **The lock remedies.** Killing a blocking backend is documented for a
  single-database deploy and does not carry over; the only kill the sources
  document for a roll ends it. Nothing here exercises a lock at all, so
  `with_ddl_retry`'s 100 attempts are quoted from the code and never run.
- **The endorsed edit across a cluster.** The three checksum outcomes are one
  unit test on one database. Nothing exercises a repeatable script re-deployed
  across a cluster to put a function body back, and this directory adds no
  evidence for it.
- **Any reversal.** There is nothing to show, which is the finding. No
  rehearsal is scripted here either: dump, restore, obfuscate, propagate, stress
  test and compare are six steps no command performs.
- **How long a halt costs.** Not the time a cluster spends halted, not the share
  of rolls that halt, not how long a recovery takes. Every number in this
  README is a limit read out of a constant, and a limit is not a measurement.

## Source

`yt-cluster/sge_worker.md` section 8, *Recovering a halted roll*, for the two
exits, the 15 s pickup, the operator's row going back to `yt:roll` for a node
that could not write one, deletion not being an abandon and its one use, the
stale `halted` row needing every node to answer, and the rule against marking a
row done that did not apply. Section 7 for the six `msg` values, the no-deadline
rule and the 60 s a node says it cannot start. Section 9 for the three
invariants.
`ytserv/src/state/sge_worker.rs` - `MSG_ROLL` through `MSG_ABANDONED` for the
six words and for `MSG_HALTED`'s own comment on why the cluster worker writes
it; `LEAD_CHECK` = 15 s and `UNRUN_SHOWN` = 60 s for the two timings.
`ytserv/src/state/sge_worker_test.rs` - `one_node_at_a_time_a_failure_halts`,
`what_a_leader_takes_over`, `a_finished_roll_a_node_was_not_told_of`,
`a_newer_row_of_a_halted_or_done_version_is_held`,
`a_node_heard_of_a_halt_by_its_rows`, `a_version_rolls_at_what_it_is_deployed_at`
and `a_halt_is_over_when_the_end_of_the_roll_is_newer_than_it`.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W4 to W4h for the halt and the
retry, W8c to W8g for the same under all-at-once, W15 to W15c for the abandon,
W16 to W16c for a node that cannot write its row, W17 and W17b for one never
told, W27g to W27k for a row of another commit beside a halt. `V2_0__block.sql`
is its own script.
`schema_guard/src/table.rs` - `append()`, `RPT1` and `RPT2` for the `DO` block,
the 1000 ms `lock_timeout`, the 100 attempts, the `lock_not_available` handler
and `Failed to perform DDL`; `schema_guard/src/lib.rs` for `MigrationOptions`
and `with_ddl_retry` defaulting to false.
`sge/src/dbm_log.rs` - `deploy`'s early return on an equal checksum and its
`'V' || 'P'` branch, and `a_changed_version_script_is_refused_only_with_
checksum_on` for all three outcomes and `SGE-E305`. `sge/src/dbm_digest.rs`
line 611 for the plan's 10 s and 60 s, which are not a roll's.
`sge/src/main.rs` lines 189 to 194 for the six subcommands.
`cap/p4old/` - the author's own article series, design position and
single-database practice rather than measurement: article 04 for the halt
taxonomy, 03 for the endorsed checksum edit and marking a function body with its
version, 06 for the arguments against a reversal and the rehearsal that replaces
it, 02 for a script re-executed from its first line.
`ex/p2/14-node-answers/` for reading a halt off every node, `ex/p2/14-check-row/`
for why a check is refused while a halt stands, `ex/p2/14-three-depths/` for the
hand-patched function body that only a dump sees, `ex/p2/12-roll/` for the roll
this halt interrupts, and `ex/README.md` for the four classes.
