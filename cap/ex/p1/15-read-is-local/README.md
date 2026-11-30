# 15-read-is-local - a read cannot be intercepted

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `triggers.sql` and `what-could-touch-a-read.sql` run on **any
PostgreSQL** and need no cluster; `explain.sql` needs a cluster node and the
encoded consistency level from the operator tool in `CFG_TWO`.

**Chapter:** 1.15, *The read path, and what "eventual on read" costs*
**Supports:** §The read path is the one that was left alone - "a read of a
replicated table is an ordinary read of an ordinary local table... no byte
leaves the machine" - and the sentence that follows it, that this is worth
measuring rather than asserting because a system can touch reads accidentally.

## What it shows

The chapter's own support for the claim is a latency table, and the chapter is
honest that the table does not sort: the cluster at `nodes=0` reads *faster*
than PostgreSQL with no extension installed, which no design does, so the
column is showing the spread between single samples. That is a fair reading and
it is also a weak kind of evidence.

So this example makes the argument the other way round, in three files, and the
first one is the strongest.

**`triggers.sql` - the structural argument.** A PostgreSQL trigger cannot fire
on `SELECT`. There is no such event, on any version: the trigger type is a
bitmask with four event bits - insert, delete, update, truncate - and no fifth.
The file prints them, then attempts `CREATE TRIGGER ... AFTER SELECT` and shows
the syntax error, then lists what is actually declared on the tables at hand.
A replicated table carries a row trigger with insert, update and delete set.
There is no column in that output for a read because there is nothing to put
in one.

That is a property of the engine rather than a promise from the extension, and
it is the difference between "we do not touch reads" and "this mechanism cannot
touch reads".

**`what-could-touch-a-read.sql` - then what is left?** Five routes, enumerated,
with four of them answerable from SQL: a rule or view rewriting the query
(`pg_rewrite`), a row policy adding a predicate (`pg_policy`), a default or
generated expression (evaluated on write only, so not a route at all), a
planner or executor hook in a loaded shared library (**not checkable from
SQL**), and a writer holding a lock or competing for buffers (`pg_locks`, while
it happens).

**`explain.sql` - the plans.** Two tables, same rows, same indexes, one
replicated and one not, same query against each, both caches warm. Same node
types, same index, same `Buffers` counts. Then 200 timed reads of each, with
median and p95, because one `EXPLAIN ANALYZE` is one sample.

## How to run it

```sh
# the two that need nothing
psql -f triggers.sql
psql -f what-could-touch-a-read.sql

# the one that needs a cluster node
export CFG_TWO=...          # from the operator tool, never hand-written
psql -f explain.sql -v two="$CFG_TWO"
```

## What to look for

- **The failed `CREATE TRIGGER` is the most useful line in the directory.** It
  is a syntax error, not a privilege problem and not a version difference, and
  it closes the route a reader would suspect first.
- **Compare the two `Buffers` lines before the two timings.** Identical shared
  hits means the same pages answered the same query, which says more about
  whether anything was added to the read than any millisecond figure.
- **Read the medians last, and read them against their own p95.** If the two
  medians differ by less than the gap between each median and its own p95, the
  difference is the spread. That is the discipline the chapter applies to its
  own table, and it is why that table's strangest row - a replicated read at
  0.075 ms against 0.153 ms with no extension at all - is reported as the tell
  rather than as a result.
- **Route 4 is the honest gap**, and the file says so rather than implying a
  clean sweep. A shared library in `shared_preload_libraries` may install
  planner and executor hooks, and nothing in SQL can say whether it does. What
  supports the chapter is chapter 11's boundary - row triggers, one transaction
  callback, a handful of SQL functions - plus the identical plans. Identical
  plans are weak evidence about hooks and strong evidence about *effects*, which
  is what a reader cares about.
- **Route 5 is real and is not a read-path cost.** A writer holding a lock, or
  competing for the same buffers, slows a reader down - and that is ordinary
  PostgreSQL, priced by chapters 14, 16 and 18 as a cost of the *writes*. Run
  that query during a write-heavy `pgbench` to see the only read-side effect
  replication really imposes.
- **The defaults query is in there for completeness and deserves one glance.**
  A reader who has met a generated column may wonder whether a function could
  hide in one and fire during a read. It cannot: a default is evaluated on
  insert, a stored generated column on insert and update, and a read evaluates
  neither.
- **Two tables on one node is not quite the claim**, and `explain.sql` says so
  in its header. What it tests is whether the extension does anything on the
  read path of a configured table, which is the operative question - but a
  reader who wants the claim tested as stated wants `triggers.sql`.

## What it cannot show

- No output is included: the authoring machine has no cluster, no PostgreSQL
  and no container runtime, so nothing here was run for the book - including
  the two files that need nothing.
- **It cannot rule out a planner hook.** See route 4 above. This is the one
  route left open, and it is left open explicitly rather than quietly.
- **It cannot show that no byte leaves the machine.** That needs a packet
  capture on an idle node while a read runs, which is a different instrument
  from `psql`, and the two identical plans are the indirect form of it.
- It measures one query shape against one table shape. A read whose plan the
  extension could plausibly disturb - a parallel sequential scan, a read of a
  table mid-copy on a joining node, a read under a long-running write - is not
  among them. `ex/p1/13-spare-promotion` is where a table mid-copy appears.
- **The timing loop runs inside one `DO` block**, so it is one transaction and
  one snapshot. That is correct for comparing two tables at one instant, and it
  is not how a real workload reads.
- It says nothing about the read path's one genuine remote case, which the
  chapter's own §Where a read does leave the node covers, nor about the staleness
  a local read can return - `ex/p1/15-how-far-behind` is that.

## Source

§The read path is the one that was left alone is the chapter's own, including
the four-row latency table, the observation that the read column does not sort,
and the reason that is the honest reading. Chapter 11's description of the
extension's boundary is where the list of what fires comes from. The trigger
event bitmask, the absence of a `SELECT` trigger event, `pg_rewrite`,
`pg_policy`, write-time evaluation of defaults and generated columns, the
preload settings and `pg_locks` are documented PostgreSQL. The five-route
enumeration, the two-table comparison and the timing loop are written for the
book and are **derived** rather than measured.
