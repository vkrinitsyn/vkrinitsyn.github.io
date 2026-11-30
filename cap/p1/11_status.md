---
published: false
---

# 1.11 A node is a PostgreSQL you already have - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A node is an unmodified PostgreSQL: the cluster is an extension plus a daemon, and the engine's storage, planner, WAL, roles and other extensions are untouched | **shipped** - the extension is C against the published API, and the daemon is a separate process |
| The extension inserts itself in exactly three places: row triggers on synchronized tables, one transaction callback at commit, and declared SQL functions | **shipped**, as the extension's own interface describes it |
| Replication needs no `shared_preload_libraries`: the first replicated write in a backend loads the library and the commit callback is registered in that transaction | **shipped**, and it is why a join can be a reload |
| The preload is required only for a client's own `PREPARE TRANSACTION` / `COMMIT PREPARED` | **shipped** |
| On a server already running with `max_prepared_transactions` set, node 1 joins with a reload - no restart, no reconnect | **shipped**; the migration suite tests the path that does restart, and the no-restart path is not in a suite yet |
| A running database becomes a cluster one node at a time with no downtime, every node joining while the others take writes | **tested** - the nightly migration suite, four nodes, each writing throughout, compared row by row at the end |
| A row trigger sees the change while the transaction is still open, so validation, ordering and the network work all start before `COMMIT`, which leaves agreement as the only thing the commit does | **asserted** - the author's statement about the design, with chapter 14's measured split between what is paid per statement and what is paid at the commit as its evidence |
| Replication driven by the write-ahead log has to start the peers' transactions after the origin's commit record, so it cannot bring the origin an answer from the peers in time to affect the outcome | **derived** from how the log orders a change by its commit; PostgreSQL's synchronous replication still ships the log before the client is answered |
| `yt.node = local` pauses the cluster side with the extension installed and the triggers firing: no call to the daemon and none to the other nodes, cluster locks falling back to PostgreSQL's advisory locks and `yt_nextval` to the local twin | **shipped** for the session form, which the extension documents; **asserted** for the node-wide pause, on the author's statement |
| Nothing is queued while a node is paused, so writes made on it in that window reach no other node and are not sent later | **derived** - there is no queue in the paused path, and a returning node catches up as a Spare by chapter 13's rules |
| `DROP EXTENSION ... CASCADE` plus `ytctl --purge` leaves a plain PostgreSQL server with all its data | **shipped** - retirement under load and the purge-and-drop each have suites behind them |
| Leaving a *sharded* cluster means merging the parts back onto one server first, and that is the hard step | **asserted** - the author's statement, and it follows from each node holding only its own part |
| A transaction that rolls a savepoint back over a replicated write cannot commit: `0A000`, and the transaction is on no node. A PL/pgSQL `EXCEPTION` block is a savepoint | **shipped**, and the boundary's sharpest limit |
| The apply on nodes other than the party member replays committed row images in commit order at `READ COMMITTED`, whatever the origin's level | **shipped** |
| Every synchronized table needs a primary key, and a table without one is refused by name | **shipped** |
| Plain sequences collide across nodes, and the answers are uuid keys, a node column, a range per node, or the cluster sequence | **shipped** for the first three; `yt_nextval` and its twin are **shipped** and unit-tested, with the end-to-end topology test not yet run |
| A row a concurrent write changed is refused `55409`; a session that declares its statements are deltas gets `40001` instead | **shipped** |
| The extension's version is only its name: the two current versions share C code and protocol, so an upgrade need not be simultaneous | **shipped** |
| A fork owes a merge debt, an ecosystem debt and a version debt, and they compound | **asserted** - an argument from how upstream releases and distribution packaging work, not a measurement |
| The estate gains a daemon per node, a port between nodes, and a cluster WAL on each disk | **shipped**, and stated here as the cost of the boundary |
| Enterprise Linux is not proven: `include_dir` and the service name differ | **recorded** - the project's own open point |
