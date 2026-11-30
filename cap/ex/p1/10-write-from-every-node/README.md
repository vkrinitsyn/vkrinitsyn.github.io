# 10-write-from-every-node - the shard router's absence

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `write-here.sql` and `read-back.sql` need a cluster of three
nodes. `router.sql` needs nothing but a plain PostgreSQL - it touches no
cluster, because it is the thing being compared rather than the thing being
demonstrated.

**Chapter:** 1.10, *Not in the application*
**Supports:** §The shard router - the first of the chapter's five substitutes -
and the claim in §The same rule, declared once: "the algorithm belongs in the
engine, declared per table, so that the application contains the business and
nothing else."

## What it shows

**`write-here.sql`** is run on each of three nodes in turn. The interesting
thing about it is what it does not contain: no node name, no key range, no hash,
no map, and no question of which node owns the row. It is an ordinary `INSERT`
with no routing decision in the statement or around it.

**`read-back.sql`** is then run on every node. Each prints what it can see and a
verdict line: whether it can see its own write, only its own write, or writes
from several nodes. The three outputs together are the transcript.

**`router.sql`** is the contrast, written out in full so the two can be compared
on the page. It contains, in order:

1. **the map** - a table of key ranges to hosts, with a `writable` flag and a
   version, which has to live somewhere, be readable by every instance of every
   service, and be updated atomically with a data move;
2. **the lookup** - the function every read and every write passes through, in
   every service, in every language any of them is written in;
3. **the cross-shard query** - because the lookup answers for one key, and every
   question that is not about one key has to be decomposed, dispatched and
   recombined by the application, with no planner and no statistics;
4. **the stale map** - a key range moved, a service instance holding a
   five-minute-old map, a write that succeeds against the old shard and is lost
   at the next clean-up, with no error on either side.

It ends with the four mechanisms needed to close that last one - a version in
every request, a fence at the shard, a map push rather than a poll, and a
read-your-writes story for the instant after a move - and the observation that
every one of them is a consensus problem wearing ordinary clothes.

## How to run it

```sh
# on the cluster:
psql -h node1 -v who=node1 -f write-here.sql
psql -h node2 -v who=node2 -f write-here.sql
psql -h node3 -v who=node3 -f write-here.sql

psql -h node1 -v who=node1 -f read-back.sql
psql -h node2 -v who=node2 -f read-back.sql
psql -h node3 -v who=node3 -f read-back.sql

# anywhere, including a laptop:
psql -f router.sql
```

The host names above are placeholders. Nothing in these files names a machine.

## What to look for

- **Every node took the write.** That is the whole claim of the first two
  files, and it is deliberately narrow: not that reads are immediate, not that
  the nodes agree at the instant you look, just that there is no node that has to
  be found first.
- **The verdict line in `read-back.sql` distinguishes two different "only my
  own write" cases** - still catching up, or not replicating at all. Those look
  identical in a row count and need different responses, which is why the file
  says both rather than printing a number and leaving it.
- **Eventual means the three outputs converge**, not that they are identical
  when you look - and you are looking at three different instants. The
  partitioned case, where that distinction bites, is
  `../../p1/01-cap-partition/`.
- **In `router.sql`, section 3 is where routing stops being routing.** A join
  between two tables sharded on different keys has no decomposition. At that
  point the map has become a schema restriction: the application may no longer ask
  certain questions. That consequence is rarely in the design document.
- **Section 4's failure has no error on either side.** The old shard still holds
  the row, because a move copies before it deletes, so the write lands and is
  discarded later. It is the same shape as the chapter's dual write - invisible
  after the fact - and `../10-dual-write-window/` enumerates that one.
- **The comparison at the end is the chapter's fifth shared property.** One file
  contains ordinary SQL. The other contains a distributed-systems algorithm, and
  it is written once per service by the team whose actual subject is freight.

## What it cannot show

- No output is included: the authoring machine has no cluster, so the first two
  files were not run, and `router.sql` was not run either.
- `router.sql` is a sketch of a real router, not a real one. A production
  router also has connection pooling per shard, a resharding plan, backfill
  throttling, per-shard migrations applied in order, and a way to run a schema
  change across shards that are not all available at once. Leaving those out
  understates the chapter's case rather than overstating it.
- The three-node transcript shows that a write is accepted anywhere. It does
  not show what that costs, which is chapter 08's write column - 2.686 ms at the
  cheap setting against 16.134 ms across the line - nor how it is implemented,
  which is chapter 14.
- Nothing here addresses the one case the chapter grants: a workload that
  genuinely outgrows a cluster and shards horizontally. Switching shards is its
  own chapter, and the book says so rather than pretending the question is closed.

## Source

§The shard router, the five shared properties in §What the five have in common,
and the claim in §The same rule, declared once are the chapter's own. The map,
lookup, decomposition and stale-map sections of `router.sql` are written for the
book, as is the three-node transcript; the `yt_info`-style conventions are not
needed here because neither cluster file configures anything.
