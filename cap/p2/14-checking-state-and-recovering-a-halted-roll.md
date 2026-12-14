---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "14"
order: 214
title: "Checking state, and recovering a halted roll"
permalink: /cap/2/14-checking-state-and-recovering-a-halted-roll/
---

# 14. Checking state, and recovering a halted roll

> There is no status query for a roll. Every node answers about one, and no node
> holds another node's rows, so checking state is N answers put side by side, or
> one row that asks every node the same question and compares the replies. This
> chapter is the operator's half: the six words a roll's row can say, the three
> depths a cross-node check compares at and what each cannot see, the live schema
> gate read through `yt_info('W')` and the two ways to clear it, and the recovery
> of a roll that halted - retry or abandon, with the one ledger edit the author
> endorses and the three never made. It promises no more than the instruments
> give: a check shows the absence of a difference three narrow comparisons can
> see, it stops nothing, and nothing here reverses a version that applied and was
> wrong. No source gives the cost of a check, so none is printed.

## A node answers for itself, and for nothing else

Every node will answer about a roll. Over gRPC it reports its own part and
whether its worker holds one; from SQL, `yt_info('E')`'s `sge` row takes one of
five values - `off`, `idle`, `rolling <db> version <v>: <n> of <m> nodes` on the
node whose worker holds it, `halted <db> version <v>: <n> node(s) failed` after a
halt, and `checking <kind> of <db>: <n> of <m> nodes answered` while a check row
runs; and `sge info` returns one node's deployment status as JSON. That is
**shipped**, and `off` and `idle` **tested**.

What no node has is another node's rows. Each node's `sge_history` holds that
node's part only: the local worker writes a row whose `target` names the node,
and a node reads just the rows naming itself, so the rows a physical copy brings
from the machine it was cloned from are not its own. Nor can an operator label
them - `db_target` is set per node by `ytserv`, not by hand.

```sql
-- this node's part of a roll, and the revision this database is on
select target, source, version, msg, executed_on from public.sge_history
 where msg like 'yt:%' order by id;
select distinct script_tag from public.sge_history where ok order by 1 desc;
```

Run that on six nodes and you have six answers. "Checking state" is not a view:
it is either N per-node reads set beside each other, or one check row that puts
the same question to every node.

*Example: `ex/p2/14-node-answers/`.*

## What a roll's row says, and what to do with a row that says nothing

Six values of `msg` are the whole vocabulary, and they are **shipped**:

| `msg` | what it says |
|---|---|
| `yt:roll` | the operator's row: start a roll to this version, or one still going |
| `yt:pending` | this node was told, and has not finished |
| `yt:done` | applied; on the operator's row, when every node is done |
| `yt:failed <reason>` | applied and failed - the roll is halted. On an operator's row: refused |
| `yt:failed halted <node>: <reason>` | no target: the roll is halted, whoever failed |
| `yt:abandoned` | given up by an operator: no node finishes this version |

<figure>
<img src="/cap/img/p2-14-five-states-six-words.svg" alt="the six words a roll's row can say, with the five values of the sge row beside them">
<figcaption><b>Figure 2.14.1.</b>
The six values of `msg` as the states of one row, with arrows for who writes each
transition - the local worker, the cluster worker, or the operator by hand - and
the five values of `yt_info('E')`'s `sge` row ranged beside them as the
continuous reading of the same roll.</figcaption>
</figure>

The hard reading is a `yt:pending` row that does not change, because two cases
look identical from SQL. If a run is going there is nothing to do and no deadline
to appeal to: a migration can take hours, and a script that never ends keeps the
roll `rolling`. If no run is going, that row is abandoned and a leader takes it
up - within 15 seconds once it knows, and each node looks at its own rows every 5
seconds anyway. A node that cannot even write its row, the database not being
there, answers with a failure for 60 seconds and halts the roll rather than
hanging it; the nightly script asserts the halt and that the reason arrives in
the database's own words (**tested**). And the only documented way to end a
script that will not return is to kill its backend on its own node:

```sql
select pg_terminate_backend(pid) from pg_stat_activity
 where application_name = 'sge-roll';
```

The script fails and the roll halts. There is no cancel that leaves the cluster
where it was.

## The check row: a read that applies nothing

The second instrument is a row that asks every node the same question. Three
forms, **shipped** and **tested**:

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '1.4', 'yt:plan') returning id;  -- what a roll would do
-- or 'yt:snapshot', or 'yt:dump', at version '0'
select msg from public.sge_history where id = 42;
select node, state, md5, body from public.sge_history_check
 where history_id = 42;
select md5, nodes, reference, body from public.sge_history_check_groups
 where history_id = 42;
```

The row ends `yt:same`, or `yt:differs <nodes>; no answer: <nodes>; failed:
<node> <why>`. The nodes named are those that differ from most of them, and on a
tie from the origin. One row per node lands in the check table with that node's
state, md5, size and text; the groups view holds one row per distinct text.

That it applies nothing is asserted rather than assumed: the plan check in
`38_sge_worker.sh` verifies that no node has the column the plan would add, that
no node grew a history row of its own, and that `ok` on the check row stays
false. A check's `yt:` rows are not versions and `sge` counts none of them. A CI
reaches them without rights on the history table, through two functions and
`SELECT` on the check tables granted to the role named in `C sge_role` - chapter
11's path, with the boundary that belongs here: a retry and an abandon stay an
operator's.

*Example: `ex/p2/14-check-row/`.*

## Three depths, and what each one cannot see

What separates the three check kinds is the set of objects a hand-made change
can hide in.

**A plan** is `sge plan` on each node's own connection, with the scripts a roll
would use - the same archive or commit, or the commit the row names. The nodes
compare the statements, and from the digest what each script does to the schema
of that node's database and what could not be read. It answers a different
question from the other two: not "do these databases match" but "would this
migration do the same thing to each of them". The test stages the case that
matters: one node already has the column the script adds, so its plan says it
adds nothing, and that node is named (**tested**).

**A snapshot** is `sge snapshot`, sorted by name, without the cluster's own
tables. It covers what `sge snapshot` shows - tables and columns, their defaults,
keys and owners - so a table existing on one node alone is a difference. What it
does not cover is the catalog's whole middle: `NOT NULL`, foreign keys, unique
and check constraints, indexes, triggers, functions, views, sequences, grants and
policies. That limit is chapter 09's at length. `sge` 2.6.0 narrows it, its
snapshot writing each column's index, and that is **shipped**, published
2026-12-02.

**A dump** is `pg_dump --schema-only --no-subscriptions` of each node's own
database, minus the same cluster tables and the checks' own view and sequences.
It is the depth at which an index, a constraint, a trigger, a function, a view, a
grant or a policy made on one node alone finally shows: the test adds an index on
one node and changes one node's function body, and in each case that node is
named and its group's text carries the object (**tested**). It also costs more
than a connection - a `pg_dump` of the server's major version or newer on every
node, `ytserv`'s login able to read every table, UTF8, and at most 10 seconds of
waiting for a lock.

So none of the three answers "the nodes agree". A matching plan speaks about what
a migration would do, a matching snapshot about columns, defaults, keys and
owners. Only the dump speaks about the schema, and even it has exclusions.

<figure>
<img src="/cap/img/p2-14-three-instruments.svg" alt="a plan, a snapshot and a dump as three regions over the objects a hand-made change can hide in">
<figcaption><b>Figure 2.14.2.</b>
What each instrument reaches. A snapshot holds tables, columns, defaults, keys
and owners; a dump adds indexes, constraints, `NOT NULL`, triggers, functions,
views, sequences, grants and policies; and a plan is not a deeper region at all
but a different question, asked of the statements a roll would run.</figcaption>
</figure>

*Example: `ex/p2/14-three-depths/`.*

## What is not compared, and what a reviewer reads

Each comparison leaves things out on purpose. From a plan: the DML row counts,
since `sge` counts the rows a script would touch "in the database as it is now"
and a count of zero drops the line from the digest; the plan's title, which names
a host; and the folder a script was read from. From a dump: `pg_dump`'s comments,
the session settings at the top of the file, the `\restrict` key a newer
`pg_dump` draws at random, and what `ytserv` keeps beside the history - while a
`SET` between objects and anything inside a quoted string or a function body stay
in. Every option whose name says it holds a secret is kept as `'***'`, so it is
never compared at all.

The row counts are the interesting exclusion, because a false alarm bought them.
With the counts in the digest, every node under writes read as `yt:differs` while
holding identical statements: a count is a property of the moment, not of the
schema. The opposite error was available too - comparing statements alone would
have let a node where a versioned script does something else read as the same,
because in a dry run `sge` writes a versioned script as its name only. So the md5
settled where it is, the statements plus what each script does to the schema and
minus the counts, and both halves are **tested**: one assertion group has every
node counting differently and still making one plan, the next has a node whose
database makes the script behave differently named as a difference.

What a reviewer reads is the groups view: one row per distinct md5, the nodes
that have it, which is the reference - the text most nodes hold - that text once,
and a `texts` count where one group covers per-node variants. Seven nodes and two
distinct plans is two texts to read rather than seven, and the difference between
groups is the reader's `diff -u`. The view is deliberately inert: replaced in
place, and never a reason a roll or a check stops.

<figure>
<img src="/cap/img/p2-14-groups-fan-in.svg" alt="seven nodes' texts grouped into two, with the reference chosen and two nodes in no group at all">
<figcaption><b>Figure 2.14.3.</b>
What the groups view saves a reviewer, and what it quietly leaves out: seven
nodes become two texts to read, the reference is the md5 most of them hold, the
difference between groups is the reader's own `diff -u` - and the nodes that gave
no answer have no md5, so they appear in the per-node table and in no
group.</figcaption>
</figure>

*Example: `ex/p2/14-groups/`.*

## No answer is never the same, and a difference stops nothing

Silence is a result with its own name. A node that does not answer within 30
seconds is recorded as `no answer`, never as `same`, and the row names it in its
own clause; a check that hangs ends as failed after 10 minutes. The first is
**tested**, by stopping a node and asserting both the row text and the `no
answer` state in the check table. A dump's prerequisites end the same way rather
than in a verdict: the `pg_dump` on every node, the login that can read every
table and the 10 seconds of patience for a lock are conditions of an answer, so
a busy node is a `failed` entry.

A check is refused outright while a roll is running, halted or left pending,
because the nodes differ by design then - and the refusal is on record, as
`refused` in the check table rather than an absent row, so a CI polling for an
answer gets one. In the other direction a roll asked for while a check runs waits
for it.

Then the part that disappoints: a difference stops nothing. A row saying
`yt:differs` does not hold back a later `yt:roll`, and no option, setting or
documented practice makes it do so. The evidence is shallower than it looks, too:
the texts live on the node the row was written on, which is why a CI names one
node's host rather than a DNS alias, and only the last 20 checks are kept, older
ones going so that a long run of checks cannot push a roll's own rows out of what
a node reads.

So a check that names a node hands you a question, not an exception to record.
The author's own answer is organisational before it is technical - why did an
unaccounted-for table appear here - and that is as far as the sources go: no
option, column or practice records an accepted per-node difference, which is
exactly what the reader wants at that moment (**asserted**).

## Why a roll halts, and what the halt blocks

The author's own account of a halted database deploy, from single-database
practice and before any of this ran on a cluster, names three causes: a lock, a
constraint, and a uniqueness violation against rows already there. It is worth
having because the cluster material offers no taxonomy at all - and it is
**asserted**, pre-cluster, with two of the three appearing in no test, no error
code and no sample row in any source here. Its lock remedies do not survive the
move. Killing the blocking backend or restarting the application fast are sound
where one process dies rather than the service; here the application is
`ytserv`, a node's `ytserv` is its membership, and the only kill the sources
document ends the roll. The uniqueness case does carry over - repair the rows by
hand once, then write the data-fix script against a restored copy so the next
environment does not meet it.

What the code bounds is narrower. SchemaGuard's `with_ddl_retry` wraps each
`ALTER TABLE` it generates for a declared table in a `DO` block: `lock_timeout`
set to `1000ms`, up to 100 attempts, catching `lock_not_available` alone and
raising `Failed to perform DDL` when they run out. On a cluster it is one field
of the `C sg_migration` row, **off by default**, covering an `S` (YAML) script's
generated statements only, so a `V` or `P` script run through `psql` gets none of
it (**shipped**). No other timeout is a roll's: the 10-second lock wait and
60-second statement timeout belong to the read-only transactions a plan's digest
asks its questions in, and a roll has no deadline.

The one halt a named test exercises is none of the three: the script creates the
table on one node first, so the migration's `create table` fails there with the
database's `already exists`. What follows is the mechanism to know. A `yt:failed`
row blocks the next migration by design, because divergence should not compound
quietly: the failing node's row says why, the operator's row and a row on every
other node say `yt:failed halted <node>: <reason>`, and a roll of another version
is refused while that stands. The test asserts the leader is never reached, that
a second roll started meanwhile is refused and that the operator's row reads
halted - then stops the failed node altogether and asserts the leader still has
not been reached and still knows the roll is halted (**tested**). The halt
outlives the node that caused it, which makes it a lock rather than a message.

<figure>
<img src="/cap/img/p2-14-halt-outlives-its-node.svg" alt="a serial roll halting, with the halted row on every node and the leader never reached">
<figcaption><b>Figure 2.14.4.</b>
Why a halt is a lock rather than a message: the failing node's row says why, the
operator's row and a row on every other node say
`yt:failed halted <node>: <reason>` with no target of their own, and the leader
has no row at all - so taking the failed node away changes nothing.</figcaption>
</figure>

## The two ways out, and the case that only looks like a halt

Two exits, and the choice is a judgement about the migration rather than about
the node. **Retry**, when the node was wrong: fix the node and set its row back,
and a leader takes it up within 15 seconds, the roll finishes, and the `halted`
rows elsewhere close as `yt:done`.

```sql
update public.sge_history set msg = 'yt:pending', ok = false
 where target = '<the node>' and version = '1.4';
```

Where the halt was a node that could not write its row at all, the operator's
row goes back to `yt:roll` with `ok = false` instead, and the row the halt left
beside it - source `halt` - can be set back by the same wider statement without
harm. Both routes are **tested**: the blocking-table case, the missing-database
case, and once more inside the refusal group.

**Abandon**, when the migration was wrong. On every node holding rows of that
version, then roll a later one:

```sql
update public.sge_history set msg = 'yt:abandoned', ok = false
 where msg like 'yt:%' and version = '1.4';
```

The test asserts the two halves that matter: no leader finishes an abandoned
version, and a later version goes. Deleting the rows is not an abandon and must
not be used as one - nodes that still hold them would disagree with the nodes
that do not, and a leader reads that disagreement as a roll to finish. Deletion
has one use, a node rebuilt from scratch, which picks the migrations up through
the ordinary deploy path.

One case looks like a halt and is not. A node can miss the end of a roll, since
that is a message sent once; when every node's own row says `yt:done` a leader
turns the stale `halted` row done within 15 seconds, and later rolls go. It needs
every node to answer. And a row of a different commit written while a roll was
halting is neither halted with it nor finished with it - it is refused on its own
terms both before and after the recovery.

*Example: `ex/p2/14-halt-recovery/`.*

## Two edits on the ledger, and the roll that applied and was wrong

The history table is a ledger and the operator writes to it. One of those writes
is endorsed and three are never made.

The endorsed one is the closest thing to a rollback here: when a function needs
its previous body back, clear the recorded checksum of the repeatable script that
installed it, so the file deploys again. The code bears this out and adds an
asymmetry the author's article does not state. A deploy returns early only on an
equal checksum; a differing checksum re-runs every script type **except** `V` and
`P`, which are refused outright with `checksum=true` and passed over silently
without it. So clearing a `V` script's checksum achieves nothing, and only
deleting its row would make it run again - which is forbidden. That much is
**tested**, by a unit test pinning all three outcomes on one database; nothing
exercises a repeatable re-deployed across a cluster to put a body back. The edit
also restores a *file*, not an installed body - nothing records which function
body a node is running, which is why the author marks a body with its version and
ticket in a comment (**asserted**). A node whose function was hand-patched reads
as matching at every depth except the dump.

The three never made are the invariants for anyone working unattended. Never
mark a row `yt:done` that did not apply, because the history is the only record
of which nodes carry which schema and a false entry is worse than the failure
it hides. Never clear a `yt:failed` row to unblock yourself. Never start a roll
while one is in progress or abandoned. Nor has either kind of edit a command
behind it: `sge` has six subcommands - `migrate`, `prepare`, `plan`,
`snapshot`, `info` and `diff` - and none treats the history as an interface, so
every recovery here is hand-written SQL by someone who has read those three
rules.

Which leaves the failure this chapter would otherwise drop. A refused deploy and
an interrupted one have nothing to reverse: a `V` script that opted out of the
single transaction and failed partway is re-executed **from the first line of the
file** on the next attempt, with its earlier statements already committed, which
is why such a script is written to survive a second run (**asserted**). A roll
that applied on every node and was wrong is a different problem, and nothing in
`sge` or the worker reverses an applied version - no down migration, no `UNDO`
artifact, no source describing one. The answer is a new forward script: the
application deployed after the schema needs the new column, so reversing breaks
it rather than slowing it; rows written since the roll live in the objects a
reverse script drops; a reversal run by hand can mistype the version boundary and
take tables with data down with it; and an `UNDO` is itself a forward script, to
a state the developer only believes preceded the change. What replaces it is a
rehearsal - dump, restore, obfuscate, propagate down to a near-production copy,
then a stress test and the statistics compared - and that is **asserted**
practice: no command or setting performs any of it, and no source records a
rehearsal having been run.

## Two signals, not one: the gate as an operator reads it

Everything above is on demand. Beside it runs a second, continuous signal, and
confusing the two is the commonest way to misread a cluster's schema state.
Before any row checksum, reconciliation establishes that both sides describe the
same columns and the same primary key, each side reading its live schema with
SchemaGuard's own loader and diffing with `diff-doc-rs` against the leader's
document as the reference. Chapter 01 has the argument for it, and the
three-valued verdict with it. This is how to read it.

<figure>
<img src="/cap/img/p2-14-two-signals.svg" alt="the continuous schema gate against the on-demand check row, on one timeline">
<figcaption><b>Figure 2.14.5.</b>
One timeline, two instruments. The gate runs before every reconciliation round,
judges one table against the leader's document and holds that table out of row
comparison; a check row runs once when asked, compares every node and holds back
nothing - and during a roll it is refused outright, which leaves the gate the
only one of the two still speaking.</figcaption>
</figure>

`yt_info('W')` lists the tables with a discrepancy and names the differing
column; `yt_schema_diff('<schema.table>')` returns a SchemaGuard fragment - the
primary key as the anchor plus the differing columns, nothing else - as `jsonb`
or YAML text, with a `suggested_ignore_col` list beside it. `86_schema_block.sh`
asserts that the drifted table is named, that the suggestion names the column an
operator would act on, and that an undrifted table beside it is not listed
(**tested**).

Fragment and suggestion are two ways forward, and neither is applied
automatically: an automatic ignore set would narrow what the cluster compares
without saying so. Converge the schema when the column belongs to the contract -
the fragment is partial by design, since SchemaGuard only adds and amends, so it
reads as "ensure these exist" and leaves the rest of the table alone. Take the
ignore set when the column is genuinely node-local, or while a contract step is
still rolling and one node legitimately still has it. Neither suits a type
conflict: one column with two definitions usually means the nodes have been
*storing* different things, which converging the definition would hide.

`with_size_cut` is where a widening parts company with a rename. The gate judges
a difference by the same `C sg_migration` row `sge` applies an `S` script with,
so a difference SchemaGuard would amend under that row is not held out of
reconciliation at all. Under the defaults an existing column is left alone except
for a size extension or a compatible promotion, so a widened column is not a
drift to act on. A narrowing or an incompatible change is refused unless
`with_size_cut` is set, so a narrowing reported as a difference is a decision
waiting for an operator rather than a glitch. A rename is neither: it arrives as
one column missing on each side, the disjoint shape the diff is built for, and it
is not a thing to converge, because its contract step is a versioned script.

Converging the schema clears the gate unaided, within seconds, which the test
asserts by dropping the column again. A verdict is otherwise cached up to 15
minutes and invalidated at once by a DDL statement on this node, through an
extension event trigger on `ddl_command_end` (**shipped**, built 2026-10-16), so
only another node's DDL waits for the TTL. Two escapes are the operator's -
`ignore-sg`, which skips the gate, and an ignored-tables list.

One defect belongs in the reading. `yt_info` spliced three of its fields into
JSON with a bare `%s`, and `W`'s own values are diff hunks that are themselves
JSON plus a YAML fragment full of newlines, so **`W` had been emitting invalid
JSON since the gate was built**. The fix is an RFC 8259 escaper and needs a
rebuilt extension library, so until that is deployed the report is text to read
rather than JSON to parse.

*Example: `ex/p2/14-gate-vs-check/`.*

## What these instruments cannot settle

Equal text is not an equal schema, in either direction. Secrets are masked to
`'***'`, a snapshot sees no index, constraint or `NOT NULL`, and a plan digest
drops its zero-count lines. In the other direction two nodes can hold one schema
and produce different text, which is why the normalisation exists - and the
normalisation is itself a list that could be incomplete.

None of this orders a migration against in-flight DML. That absence is chapter
01's, and it bounds everything here: a check compares shapes, never the position
of a change in the cluster's own order.

Nor is any of it measured. The figures in this chapter are limits rather than
observations - 30 seconds to no answer, 10 minutes to a failed check, 15 seconds
for a leader to pick a row up, 60 seconds for a node that cannot write its row,
10 seconds of lock patience, 100 DDL attempts at one second - and a limit is not
a measurement.

## What follows

Chapter 15 takes the same history table to a different question: what a server
function requires of a schema, and what refuses a mismatch. Chapter 16 asks what
"compared across every node" can mean where `pg_dump` does not exist. Chapter 17
sets what a public check verifies against what is not wired, and this chapter is
a large part of that account: every claim here about a halt and its repair rests
on one nightly script and the procedure it exercises - **tested**, and neither
measured nor reported from the field. Three questions leave rather than stay.
Restricting a rollout to part of a cluster, checking that nodes and versions are
compatible against the verdict `sge diff` returns at 2.6.0 - **shipped** - and
what to do when they are not, a roll refused as incompatible or forced all at
once with writes paused, belong to the two chapters reserved for the rollout
change request, where almost every line is still **design**.

## Examples

Five are **verified**, each citing the assertion behind it: what one node will
say about a roll and what six say side by side, a check row end to end with its
verdict grammar, five differences staged one node at a time past all three
instruments so the negative results show too, the groups view as a reviewer's
instrument, and a halt read from every node with each exit taken in turn. The
sixth, the continuous gate against the on-demand check row over one drift, is
**illustrative**. `ex/README.md` defines the classes.

- `ex/p2/14-node-answers/` - the per-node read on six nodes side by side, and the
  one answer none of them gives.
- `ex/p2/14-check-row/` - the three check rows and their verdicts, then the
  assertions that nothing was applied, and the planned version rolling after.
- `ex/p2/14-three-depths/` - one difference per depth: a table only one node has,
  caught by the snapshot; an index and a changed function body, caught only by
  the dump; and a plan that differs because one node already has the column.
- `ex/p2/14-groups/` - the groups view for a check with two distinct texts, the
  reference chosen by count, and `diff -u` between groups.
- `ex/p2/14-halt-recovery/` - the worked halt end to end: the blocking table, the
  halted rows elsewhere, the failed node stopped and restarted, the set-back and
  the finish - and beside it the abandon route.
- `ex/p2/14-gate-vs-check/` - the two signals on one drift: `yt_info('W')` with
  its `ignore_col` suggestion, a `yt:dump` check naming the same node, and the
  gate clearing when the column is dropped.

## Sources

Project material:

- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - sections 7 and 8 are this chapter entire: the `msg` vocabulary,
  the timing rules, the three check kinds and their exclusions, the groups view,
  the refusals, the recovery procedure. Also 5 for the roll and the CI's role, 9
  for the invariants, 10 for what is not built, and 12's gaps and decisions of
  2026-11-06 for why the digest and the groups are shaped as they are.
- `yt-cluster/ytserv/frames.md` - the gate as S0: the compare against the leader
  as reference, `yt_info('W')` and `yt_schema_diff()` with
  `suggested_ignore_col`, the verdict table, the two escapes, the 15-minute TTL,
  and the DDL event trigger built 2026-10-16 at `ytserv` 1.1.99.
  `yt-cluster/topology-todo.md` section 1.4 for the same gate as shipped code in
  `ytserv/src/state/schema.rs`; `yt-cluster/df-todo.md`, *Found while verifying*,
  for `yt_info`'s invalid JSON and the escaper that fixes it.
- `yt-cluster-lite/tests/topology/38_sge_worker.sh`, twenty-seven assertion groups in
  the nightly - the halt and its exits (W4, W15 to W17), the checks and their
  refusals (W18 to W22), the row-count groups and the named outlier (W24), the
  dump finding an index and a changed function on one node (W25), the refusals
  around a halted roll (W27). `86_schema_block.sh`, six assertions on the gate,
  the third being that an undrifted table beside the drifted one is not held.
- `schema_guard/src/table.rs`, `src/lib.rs` and `agent.md` - `MigrationOptions`,
  every field defaulting to false; `with_size_cut`; `with_ddl_retry`'s `DO`
  block, 100 attempts at `lock_timeout = '1000ms'`.
- `sge/src/dbm_log.rs`, `deploy` and the unit test pinning all three checksum
  outcomes; `src/dbm_digest.rs` for the plan's read-only questions at 10 s and 60
  s; `src/main.rs` for the six subcommands, `src/i18n/en_clc.yaml` for what
  `diff` compares. `sge/version.md` line 1 is 2.6.0, published 2026-12-02, where
  the snapshot's indexes and `diff` are built; `sge/README.md` for the snapshot
  restriction notice.
- `cap/p4old/`, the author's own article series - design position and worked
  single-database practice, not measurement: article 04 for the halt taxonomy, 03
  for the endorsed checksum edit and marking a function body with its version, 06
  for the arguments against a reversal and the rehearsal that replaces it, 02 for
  a script re-executed from its first line.
- Part 2 chapter 01 for the gate's verdict as an argument and the roll as a row,
  09 for the snapshot's catalog limits, 11 for the CI path into these rows, 12
  for expand and contract.

To verify before publication: the cost of a check at a stated cluster size, which
no document gives and which is the first thing an operator asks. Whether the two
unexercised halt causes have been seen on a cluster, and whether the article's
lock remedies are to be restated for one or withdrawn. What an operator should do
when a drift has reached a majority, which the reference rule leaves open. How
fast the twenty-check window closes against a CI checking on every merge. Whether
anything is to be offered for recording an accepted per-node difference, which no
source provides and the reader needs at exactly the moment a check names a node.
Whether the endorsed edit has ever put a function body back across a cluster
rather than on one database. And whether the `yt_info` JSON fix has shipped in a
rebuilt extension library, since until it has, `W` is read as text.

<!-- nav -->
*[&larr; 2.13 Rolling across the cluster](13-rolling-across-the-cluster.md) &middot; [up: Part 2](00-part.md) &middot; [2.15 Server functions and schema version requirements &rarr;](15-server-functions-and-schema-version-requirements.md)*
<!-- /nav -->
