---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "11"
order: 111
title: "A node is a PostgreSQL you already have"
permalink: /cap/1/11-a-node-is-a-postgresql-you-already-have/
---

# 11. A node is a PostgreSQL you already have

> Not a fork, not a proxy, not a copy. A node is an unmodified PostgreSQL with
> an extension in it and a daemon beside it: row triggers, one transaction
> callback, some SQL functions, and a unix socket. This chapter states where
> that boundary runs, when in a transaction's life it acts, what it refuses to
> touch, how a running server joins without a restart, how it is paused, and
> how it goes back to being a plain PostgreSQL with all its data.

## The claim, and why it is checkable

Claim 8: do not compromise the database to get the cluster. Chapter 10 argued
the first half - that the algorithm should not be hardcoded into the
application. The obvious way to satisfy that and still fail is to put the
algorithm into a database that is no longer the one the reader has: a fork, a
compatible reimplementation, or a proxy that owns the connection and decides
what SQL means.

The claim of this chapter is narrow and, unusually for an architectural claim,
falsifiable in an afternoon: there is a command that removes the cluster and
leaves the server running with its data. If that command exists and works, the
engine was never replaced. If it does not, it was.

Three things this is not:

| Not a | Which would mean | What that costs the reader |
|---|---|---|
| **fork** | a patched `postgres` binary, built and shipped by the vendor | the vendor's release cadence instead of PostgreSQL's, no PGDG packages, extensions that may not load, and a version that is only ever as new as the fork |
| **compatible reimplementation** | a different engine speaking the wire protocol | the planner, the storage, the extension ecosystem and the operational knowledge are all new, however familiar the SQL looks |
| **proxy in front** | a process that owns the client connection and rewrites or routes statements | a second thing on the hot path of every query, its own failure mode, and a translation layer between what the application sent and what the server ran |

Each of those is a legitimate design with real products behind it. The point is
not that they are wrong; it is that they each move the engine, and the reader's
existing database, backups, monitoring, extensions, roles and operational
habits are attached to the engine.

*Example: `ex/p1/11-paused-node/`.*

## What the extension actually is

Three things in the database, and one process beside it.

**Row triggers.** A synchronized table gets a trigger whose function is in the
extension. It fires per row change and sends that change to the node's daemon
over a unix socket. The table is an ordinary table: the trigger is an ordinary
trigger, visible in the catalog, and the rows are stored by PostgreSQL's own
storage in PostgreSQL's own files.

The design decision is not the trigger but where in the transaction's life it
sits. A row trigger sees the change **while the transaction is still open**, so
the node has the data before the commit: it can validate it, take its place in
the order, and start the network work for it - on several nodes at once - with
the client's transaction still running. By the time `COMMIT` arrives, the only
thing left to do is agree.

Replication driven by the write-ahead log cannot be arranged that way. The log
entry that makes a change replayable is ordered by the commit, so a peer's own
transaction starts *after* the origin's commit, and whatever the origin would
have wanted to learn from the other nodes - above all whether anyone else has
touched this row - it can only learn afterwards. PostgreSQL's synchronous
replication does ship the log before the client is answered, which is the
durability half of the job; what it cannot do is bring the origin an answer
from the peers in time to change the outcome. Chapter 14 turns the difference
into milliseconds: by the time the client says `COMMIT`, most of a cluster
write's remote work is already done.

**One transaction callback.** At commit, the extension asks the daemon to
prepare, commit or roll back the cluster side, so that the other nodes reach
the same outcome as this one. That is where the two-phase commit of chapter 24
is entered, and it is the only place the extension inserts itself into the
transaction lifecycle.

**SQL functions.** `yt_info` for the node's state, `yt_setup` for a table's
configuration, `yt_merge` and the diff helpers, `yt_advisory_lock` and
`yt_nextval` for cluster-wide locks and sequences - ordinary functions, with
ordinary signatures, declared in the extension's SQL script. `yt_nextval` takes
a `regclass` exactly as `nextval()` does, so a column default reads the same as
it did before.

**The daemon.** `ytserv`, the Rust process on the node. It speaks to the
database through that unix socket and to the other nodes over TCP. It is a
separate process with a separate lifecycle, and the division is deliberate:
nothing in the replication path lives in PostgreSQL's address space.

What that leaves untouched is the list worth reading slowly: the planner, the
executor, the storage, indexes and index types, the WAL, roles and
permissions, `pg_dump` and `pg_basebackup`, logical and physical replication,
other extensions, the version policy, and the way the shop already operates
the server.

<figure>
<img src="/cap/img/p1-11-boundary.svg" alt="the node">
<figcaption><b>Figure 1.11.1.</b>
The node: the engine's own parts in one colour, the extension's three
insertion points in another, the daemon beside it and the socket between them.
</figcaption>
</figure>

## The install that needs no restart

A node has three settings, and the table matters because only one of them
requires a restart, and only sometimes.

| Setting | Why | Applies on |
|---|---|---|
| `max_prepared_transactions = 100` | the cluster commit is a two-phase commit, and PostgreSQL's default of 0 refuses every `PREPARE TRANSACTION` | a restart - none where it is already set |
| `shared_preload_libraries = '<the server's own>,yt_cluster'` | **only** for a client's own two-phase commit: a `COMMIT PREPARED` from any session must finish the cluster side first | the next restart, whenever it comes |
| `yt.node = '<uuid>'` | the node's identity in the roster | a reload |

The second row is the interesting one, because it is the row most readers
expect to be mandatory. It is not. The extension needs no preload to
replicate: its initialisation claims no shared memory and starts no background
worker, and the sync trigger is one of its C functions - so the first
replicated write in a backend loads the library, and the commit callback is
registered inside that same transaction, including in connections that were
opened before the extension was installed. Creating the trigger conflicts with
writers, which is what makes each transaction fall wholly before or wholly
after it.

So on a server that already runs with `max_prepared_transactions` set, node 1
joins with a reload: no restart and no reconnect, while the application keeps
writing. Where the setting is at its default 0, node 1 restarts once for it -
and an application that issues its own `PREPARE TRANSACTION` restarts once
later, for the preload, at a time when other nodes carry its traffic.

The settings go in an include file beside `postgresql.conf` rather than into
it, which is also how they come out again. On Debian and Ubuntu the
`include_dir` line is on by default; on the PGDG packages for Enterprise Linux
it is commented out and has to be set first.

*Example: `ex/p1/11-join-with-a-reload/`.*

## The way out

There is a position in between, and it is a reload away. `yt.node = local`
puts the node's cluster side to sleep without uninstalling anything: the
extension stays, the triggers stay and go on firing, and nothing is asked of
the daemon or of the other nodes. The cluster locks fall back to PostgreSQL's
own advisory locks and `yt_nextval` to the local twin's `nextval()`, so the SQL
an application wrote against the cluster still runs. The same value works for
one session - `SET yt.node = 'local'` - which is how a single connection opts
out of the cluster while the node stays in it.

Nothing is queued while a node is paused. Writes made on it in that window
went to no other node, and nothing sends them later, so a pause is for a node
whose traffic has already been moved off - a maintenance window, a dump, a long
batch - and not a way to go on writing locally and catch up afterwards. Coming
back is the same reload with the uuid restored, after which the node is behind
and catches up the way chapter 13 describes: as a Spare, pulling its gaps,
until the leader admits it again.

Then the way out proper, the same procedure in reverse, one node at a time:

1. Move the application's connections off the node.
2. Delete the node's roster row on the leader. The members retire it at once:
   not pinged, not counted, not waited for.
3. In each database it replicated: `DROP EXTENSION yt_cluster CASCADE`. The
   sync triggers and the extension's own tables go. **The data stays.**
4. `ytctl --purge` on the node: the daemon stops, its files, the cluster WAL
   and the include file are removed. PostgreSQL goes on running, and starts
   without the library at its next restart.

One check belongs in step 4 rather than in a footnote: `pg_prepared_xacts`
must be empty before that next restart, because a prepared transaction left
with no slot to hold it stops PostgreSQL from starting.

The last node left is a plain PostgreSQL server with all the data. That is the
falsifiable half of this chapter's claim, and the procedure delivers it:
retirement under load and the purge-and-drop both have suites behind them.

The caveat is not about the procedure but about the shape of the data. On an
unsharded cluster every node holds everything, so whichever node is last has
the whole database and the four steps are all there is to it. On a sharded one
each node holds its own part by design, and going back to a single server means
merging those parts together first. That is the hard part of leaving, and it is
hard in proportion to how much the sharding was doing while it was there.

The forward direction is the better-tested one. A running database becomes a
cluster one node at a time - install, back up, carry a dump to the next box,
restore, add the node - with no downtime, because every node joins while all
the others take writes. That procedure runs nightly against four nodes, each
writing throughout, compared row by row at the end.

*Example: `ex/p1/11-purge-back-to-plain/`.*

<figure>
<img src="/cap/img/p1-11-in-and-out.svg" alt="the install and the purge as one reversible path, with the single restart marked and the condition that removes it">
<figcaption><b>Figure 1.11.2.</b>
The install and the purge as one reversible path, with the single restart
marked and the condition that removes it.
</figcaption>
</figure>

## What the boundary refuses to touch

A boundary that is real has places where it says no, and a chapter that only
lists capabilities is not describing a boundary. These are the refusals, and
the first is the one to read twice.

**A savepoint rolled back over a replicated write.** A party member holds a
transaction's rows and commits or rolls back all of them; nothing undoes one
write there. So a transaction that rolls a savepoint back *over a write it has
already sent to the cluster* cannot commit: the commit fails with SQLSTATE
`0A000` and the transaction is on no node. This includes a PL/pgSQL
`EXCEPTION` block, which is a savepoint, and which is extremely common in
existing code. A savepoint rolled back over no replicated write - a duplicate
key caught before anything was sent - commits as before, and a write to a
table the configuration ignores reached no node and does not count. A write
the cluster *refused* does count, because it may have reached some members.

**`PREPARE TRANSACTION` while holding a cluster transaction lock.** Refused.
PostgreSQL would carry the lock into the prepared transaction, and a cluster
lock belongs to the backend.

**The apply on other nodes is `READ COMMITTED`.** The origin's isolation level
is sent, and the party member runs the synchronous modify at that level - but
the apply on the remaining nodes replays committed row images in commit order,
which does not need and does not get the origin's level. Chapter 07's isolation
table is where that lands precisely; chapter 15 is where reads land.

**Every synchronized table needs a primary key.** A new node copies the
synchronized tables from a member, and a table without a primary key is
refused by name. Chapter 07 argued the schema is not a suggestion; here it is
a precondition.

**Keys written on different nodes must not collide.** Every node takes writes,
and a plain PostgreSQL sequence counts on its own node only - so two nodes
inserting from the same `serial` produce the same ids. The three answers are
uuid keys, a node column in the key, or a range per node; the fourth is the
cluster sequence, `yt_nextval`, which keeps the local sequence as a twin and
moves the cluster sequence past every number the twin gave before handing out
another.

**A conflicting row is not retried blind.** A row that a concurrent write
changed is refused with `55409` - *do not retry; review the row* - because a
plain `UPDATE` run again would overwrite the other writer's change unseen. A
session whose statements are deltas declares that (`yt_cluster.delta = on`,
off by default), and then the refusal is reported as `40001`, which drivers
retry. This is the mechanical half of chapter 08's point that what reaches the
other nodes is the computed value and not the delta; chapter 14 takes it
statement by statement.

*Example: `ex/p1/11-savepoint-refusal/`.*

## Why a fork is a decade-long liability

This is an argument rather than a measurement, and it is worth stating as one.

A fork starts as a patch set against one PostgreSQL release. From then on it
owes three debts, and they compound rather than amortise.

**The merge debt.** Every PostgreSQL major release changes internals a patch
set touches, and the patch set has to be re-applied, re-reviewed and
re-tested. The work does not shrink with time, because upstream does not stop,
and the longer the fork lives the further its internals drift from the ones the
next release assumes.

**The ecosystem debt.** A fork's binary is not the distribution's binary, so
extensions built against the distribution may not load, managed services do
not run it, and the monitoring and backup tools that were qualified against
PostgreSQL are now qualified against something else. The reader's existing
operational estate was built against the engine, not against the SQL.

**The version debt, which the user pays.** A forked product is as new as its
fork, and a reader who wants the current PostgreSQL major gets it when the
fork gets there. For a feature in the engine - a new index type, a planner
improvement, a `COPY` option - the delay is the whole of it.

The extension's own version policy is the counter-example, and it is small
enough to state exactly: the extension's version is only its name. The
previous version and the current one have the same C code and speak the same
protocol to the daemon, so during an upgrade a PostgreSQL may run the library
of either version under a daemon of either version, and a database at the old
version works with a new daemon until it is updated. The patch number changes
nothing a database sees. That is what a boundary narrow enough to be stable
buys: an upgrade that does not have to be simultaneous.

<figure>
<img src="/cap/img/p1-11-three-nots.svg" alt="fork, reimplementation, proxy and extension as four stacks side by side, with what each one replaces shaded">
<figcaption><b>Figure 1.11.3.</b>
Fork, reimplementation, proxy and extension as four stacks side by side, with
what each one replaces shaded.
</figcaption>
</figure>

## Where the argument fails

**It is still a second process.** The daemon has to be installed, started,
watched and upgraded, and it is on the commit path even though it is not in
the engine. "A PostgreSQL you already have" describes the engine, not the
estate: the estate gains a daemon on every node, a port between them, and the
cluster WAL on each node's disk. Part 5 is about operating that.

**Leaving a sharded cluster is not symmetric with joining.** Joining is one
node at a time with no downtime. Leaving a cluster whose tables were sharded
means bringing the parts back onto one server before the last node can be that
server, and nothing above makes that step cheap - the more the sharding was
doing, the more there is to merge.

**Same major everywhere.** Every node needs the same PostgreSQL major, and the
package is built per major. The cluster does not help a shop run mixed
majors - it needs them aligned, which is one more thing to schedule.

**Enterprise Linux is not proven.** The PGDG packages for EL need the
`include_dir` line set by hand, and the service name differs from the one the
installer restarts. Not tried there yet, and said so here rather than
discovered later.

## What follows

The substrate is settled, so the next three chapters are the mechanism on top
of it. Chapter 12 is the coordinator: what a term is, what a subterm is, and
why the node that arbitrates is not the node the data goes through. Chapter 13
is who is in the cluster and who may vote. Chapter 14 then walks one write
from the trigger to the commit and accounts for every microsecond of it, which
is where this chapter's unix socket turns out to cost more than the protobuf
on the wire.

## Examples

All four are **illustrative**, and three of the four need a cluster. Two files
in them run on any PostgreSQL and are useful on their own: the pre-install
check, and the proof that an `EXCEPTION` block is a savepoint. `ex/README.md`
defines the classes.

- `ex/p1/11-join-with-a-reload/` - first the pre-install check, which
  answers the three-row table above for the server in front of you and
  sometimes ends the experiment: at `max_prepared_transactions = 0` the join
  needs a restart, and a restart kills the connection the test is about. Then
  the test itself - a `psql` reading from a fifo stays connected, so its
  backend exists before the extension does. It writes, the operator installs,
  and the same connection writes again with `pg_backend_pid()` printed both
  times. The first row reached no peer and nothing sends it later, which is why
  the forward procedure carries a dump.
- `ex/p1/11-purge-back-to-plain/` - "all the data" turned into a number
  first: per table, the row count and an `md5` digest ordered by primary key.
  Then the four steps, with the two that belong to the operator tool left as
  named placeholders, and the `pg_prepared_xacts` check between steps 3 and 4
  as a **hard stop** rather than a warning - its failure is invisible until a
  restart weeks later, and the symptom then is a server that will not come up.
  Afterwards the same census file runs again and the two outputs are diffed.
- `ex/p1/11-paused-node/` - three phases, every node writing a labelled row
  in each, and a final table of counts per node per phase. The catch-up pulls
  the gap, so what the others wrote arrives. The paused node's **own** write
  does not travel, and the example's point is the distinction: a paused node is
  not behind, it is outside. Being behind is a condition the catch-up fixes;
  that row is on one node for ever, and recovering it is a manual job nobody
  will know to do.
- `ex/p1/11-savepoint-refusal/` - the fact the refusal rests on, shown
  without any cluster: a `SAVEPOINT` round a deliberate `23505`, then the same
  outcome from a function containing no `SAVEPOINT` keyword, then
  `pg_current_xact_id()` unchanged inside the handler - it is a subtransaction,
  not a new transaction. Plus the query listing every PL/pgSQL function in the
  database that contains a handler. Then the cluster part: the refusal, the two
  cases that commit, and the trap - a write the cluster **refused** still
  counts, because it may have reached some members, so "it failed, so it does
  not count" is exactly backwards.

## Sources

- `yt-cluster/migration.md` - the three settings and which of them restarts,
  the initialisation property that makes a reload sufficient, the migration
  procedure one node at a time, the nightly four-node suite, the way back to
  plain PostgreSQL, and the historical cluster-of-one point. Cited at
  mechanism level.
- `yt-cluster-lite/ytpgc/README.md` - what the extension is: the row trigger,
  the transaction callback, the SQL functions, the client's own two-phase
  commit, the isolation levels, the conflicting-row codes and the delta
  setting, the cluster locks and sequences, and the savepoint limit with its
  SQLSTATE.
- `yt-cluster/ytserv/README.md` - the daemon as a separate process with its
  own lifecycle, for the division this chapter rests on.
- `cap.md` §2 - the product's own statement that it is a PostgreSQL extension
  with no forked or patched engine, which is the claim this chapter makes
  checkable.
- PostgreSQL documentation, *Extending SQL* and *Server Programming
  Interface* - the published API the extension is written against, and
  *Two-Phase Transactions* for `pg_prepared_xacts` and the restart condition.

<!-- nav -->
*[&larr; 1.10 Not in the application](10-not-in-the-application.md) &middot; [up: Part 1](00-part.md) &middot; [1.12 No single entry point: RAFT, terms, subterms &rarr;](12-no-single-entry-point-raft-terms-subterms.md)*
<!-- /nav -->
