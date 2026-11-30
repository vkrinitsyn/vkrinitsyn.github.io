# 10-outbox-vs-cluster-tx - the same change, written twice

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `outbox.sql` and `consumer-view.sql` need any PostgreSQL and one
session. `cluster-tx.sql` needs a cluster node and the encoded setting value
from the operator tool, because the whole point is that the setting does the
work the worker was doing.

**Chapter:** 1.10, *Not in the application*
**Supports:** §The outbox - "the one on the list that is actually correct, and
this chapter should say so plainly" - and the chapter's precise reading of what
it demonstrates: that it carries the guarantee **by putting the critical part
back inside a database transaction**.

## What it shows

One business change - an order is paid, and the warehouse has to know - written
twice.

**`outbox.sql`** is the correct version of the substitute. The business change
is two statements and one commit: the order row and the outbox row, which
cannot come apart because they are rows in the same transaction. Everything
after that is the price of at-least-once, and the file lays out all four of the
chapter's honest costs as the code or the query that bears each one:

| Cost | What appears in the file |
|---|---|
| the worker is a service | `claim_batch`, with `FOR UPDATE SKIP LOCKED` and a lock expiry |
| every consumer must be idempotent | a stable `(topic, key)` so a repeat is detectable - but the refusing is somebody else's code |
| the consumer's view trails | the pending count, the oldest pending age, the stuck count |
| the table is hot and needs pruning | the prunable count, and a second job to act on it |

Plus the partial index `WHERE sent_at IS NULL`, which on a busy system is the
difference between the worker scanning a day of history every second and not.

**`cluster-tx.sql`** is the same change where the warehouse's table is a table
in the same cluster. Two configuration rows, read back as the cluster resolves
them with the source of each field, and then the same two statements and one
commit. There is no delivery state, no attempts column, no claim function, no
lag metric and no pruning job, because nothing is in flight.

It then says plainly what is *not* being claimed: the write is priced at the
setting - 2.686 ms against 16.134 ms on the three-node rig - the far side does
not scale with concurrency, and it requires the warehouse to be a table in this
cluster. A warehouse belonging to another company is the case where a saga is
the correct shape, and the chapter says so.

**`consumer-view.sql`** is the eight questions a consumer actually asks,
answered for both designs. Three of them decide which design you want:

- **can it see the change twice?** The outbox is at-least-once, so yes, and
  every consumer must be idempotent - a requirement on code written by other
  teams, enforced by convention.
- **in what order do events arrive?** By outbox id *if there is one worker*. Two
  workers with `SKIP LOCKED` deliver out of order, and that is usually discovered
  after the second worker is added for throughput.
- **who finds out when it stops working?** The lag metric, if somebody built it
  and somebody is watching it - against a write that fails at the writer with a
  SQLSTATE.

## How to run it

```sh
psql -f outbox.sql
psql -f consumer-view.sql
psql -v two="$CFG_TWO" -f cluster-tx.sql     # on a cluster node
```

`outbox.sql` creates and drops a schema it owns. `consumer-view.sql` is a temp
table and some selects.

## What to look for

- **Both files make exactly one commit.** That is the comparison. The difference
  is what the thing after the commit is: in one case a subsystem the application
  owns, in the other a field.
- **`FOR UPDATE SKIP LOCKED` is load-bearing and it costs the ordering.**
  Without it a second worker blocks behind the first and the design is
  single-threaded. With it, delivery order is no longer outbox order. Those two
  facts are usually learned months apart.
- **The lock expiry in `claim_batch` is a timeout standing in for a failure
  detector.** A worker that dies holding a claim has to have its rows released by
  somebody, and "somebody" is a clock - which is the chapter's third shared
  property: correct only under assumptions that are not written down.
- **Row 8 of the consumer table is the one nobody plans for.** Events in flight
  when the schema changes are a JSON payload written by the old code and read by
  the new. That is a migration with no type checking in it.
- **The chapter is not against the outbox, and neither is this directory.** Every
  row of the outbox column is a thing that has to be known, documented and
  maintained, and the chapter's fifth shared property is that the business pays
  twice: once in the milliseconds a configured guarantee would have taken, and
  again in the engineering weeks, which do not appear in any latency table.

## What it cannot show

- No output is included, because nothing here was run - the authoring machine
  has no cluster, and the other two files were not run either.
- **The outbox version is complete and the cluster version is not.** A real
  dispatch table needs its own consumer too; what it does not need is a delivery
  pipeline between the two commits. Claiming the cluster version removes all the
  work would be an overclaim, and the comparison is narrower: it removes the part
  that exists because two commits had to be made to agree.
- `cluster-tx.sql` configures and commits. It does not measure, and the figures
  it quotes are chapter 08's.
- It says nothing about the saga's real cost, which the chapter thinks is the
  worst of the five: durable instances, a scheduler, timeouts, idempotent steps,
  an operator view of stuck workflows, and a migration path for in-flight
  instances. `../10-dual-write-window/` shows the compensation being a visible
  event; the subsystem around it is not something an example this size can hold.

## Source

§The outbox, §The saga, §What the five have in common and §The same rule,
declared once are the chapter's own, as are the four outbox costs listed
verbatim there. `FOR UPDATE SKIP LOCKED`, partial indexes, `jsonb_build_object`
and the catalogue functions are documented PostgreSQL. The `yt_config` and
`yt_info` conventions follow `../03-dictionary/configure.sql`. The outbox
schema, the worker, the eight consumer questions and the comparison are written
for the book.
