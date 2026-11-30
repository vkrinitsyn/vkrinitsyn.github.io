# 15-how-far-behind - the position gap, and the thing it does not measure

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes, the ability to edit one node's
configuration include file and reload it, and the encoded consistency level
from the operator tool in `CFG_TWO`. Hosts come from `NODES` in the
environment.

**Chapter:** 1.15, *The read path, and what "eventual on read" costs*
**Supports:** §How far behind is this node - the per-term record of complete
and missing subterms, the least and the last; "the question is answered by
subtracting positions, not timestamps"; "the honest staleness alarm is the
missed count" - **and** the caveat that closes it, that the number is a bound
on transactions and not on bytes.

## What it shows

Two gaps, in one run, of **exactly the same size in subterms and a factor of
8192 apart in bytes**.

`write.sql` takes `rounds` and `blocks` separately: `rounds` is how many
transactions, and therefore how many subterms, and `blocks` is how much data
each one carries. `gap.sh` opens the gap once with `blocks=1` and once with
`blocks=8192`, both with `rounds=100`. A position-based answer to "how far
behind is this node?" returns the same number for both. One of them drains in
a moment and the other moves twenty-five megabytes per writing node.

That is the chapter's own caveat, turned into something an operator can see
in two columns of the same output. It is not an argument against positions:
positions answer *which writes has this node not seen, and in what order*,
and they answer it with no clock anywhere, which is why two nodes whose clocks
disagree by a second still agree about who is behind. It is an argument
against reading a catch-up *duration* off a position number.

The files:

- **`setup.sql`** - one table, `gap_rows`, configured for replication.
  Deliberately not named `pulse`: `ex/p1/11-paused-node` uses that name with a
  different shape, and these two get run against the same database.
- **`write.sql`** - `rounds` transactions of `blocks` blocks each, one
  transaction per row via `\gexec`, so each row is its own subterm.
- **`version.sql`** - the node's own identity and status payload, then the
  data side of the same gap in rows and bytes, then a one-line digest.
- **`gap.sh`** - phase 0 empty, phase 1 everyone current, phase 2a and 2b the
  two gaps, phase 3 after the catch-up, with the data version read on every
  node at each phase.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export PAUSED_NODE_UUID=...      # the uuid to restore afterwards
export CFG_TWO=...               # from the operator tool, never hand-written
./gap.sh
```

The script stops twice and waits, because taking a node out and putting it
back is a configuration reload on that node and not something a script should
be doing to somebody's cluster on its own.

## What to look for

- **The two `gap-` phases, side by side, on a node that stayed in.** Same row
  count, same subterm count, payload totals a factor of `LARGE` apart. This is
  the one comparison the directory exists for:
  ```sql
  select phase, count(*), pg_size_pretty(sum(octet_length(payload))::bigint)
    from gap_rows where phase like 'gap-%' group by 1 order by 1;
  ```
- **The missing list on the node that was out, during phase 2.** The chapter's
  claim is that the gap presents as a *list of missing subterms in a term*,
  not as an estimate and not as a timestamp. Read it in that shape.
- **Then watch the list shrink in subterm order**, not all at once. That is
  chapter 13's Spare pulling by subterm, which is the same mechanism seen
  from the other side.
- **The digests in phase 3.** Equal row counts are not equal contents; the
  `md5` over `origin:seq` is. If the digests agree, the catch-up is done in
  the sense that matters.
- **Phase 0's version output, before anything is written.** Worth one look,
  because a node with nothing to be behind on still has a position, and
  seeing the empty case makes the populated one readable.

## What it cannot show

- **No output is included.** The authoring machine has no cluster, no
  PostgreSQL and no container runtime, so nothing here was run for the book.
- **It does not parse the per-term record.** `version.sql` prints the status
  payload as it comes back and names the four fields to find in it - complete,
  missing, least, last - rather than selecting them by name. Which field
  carries the per-term list depends on the build, this book does not document
  the field names, and inventing one would make the file unrunnable in the one
  way that matters. The four names are the chapter's own vocabulary; the
  payload is where they live.
- **A paused node is outside, not behind,** and that is a real difference.
  `ex/p1/11-paused-node` is where it is argued: nothing is queued for a paused
  node, so what phase 3 measures is a node *readmitted* and catching up, not a
  node that was merely slow. For a node that stays in the cluster and falls
  behind under load, `ex/p1/13-spare-promotion/on-a-cluster.sh` phase 3 is the
  right instrument - it stalls a node's apply with a held lock, which makes it
  behind rather than outside.
- **It never writes on the paused node**, and the script says so in capitals.
  A write there would reach no other node and would never be sent later, which
  turns this example's gap into chapter 23's divergence - a different subject
  with a different repair.
- **It cannot show a term-sized hole.** The chapter notes that "a term-sized
  hole reads as a term", which is why the Spare pulls by subterm rather than by
  row. Producing one needs a term change, which a pause and a reload do not
  cause, so that sentence stays unillustrated here.
- **The payload is random hex rather than a repeated character**, for a reason
  worth knowing: a megabyte of one character compresses to a few hundred
  bytes, TOAST would store that, and every size column would then be measuring
  compressibility rather than volume. It still is not a measurement of what
  crosses the wire, which no part of this directory can see.
- It does not time the catch-up. It could, and the number would be about one
  cluster's disks and network on one afternoon. The point is the *shape* of
  the mismatch between the two units, which does not need a stopwatch.

## Source

§How far behind is this node is the chapter's own, including the per-term
record, the four fields, "subtracting positions, not timestamps", the missed
count as the honest alarm, the term-sized hole, and the closing caveat about
bytes - which this directory exists to make visible rather than to establish.
The pause mechanism and the warning that a paused node is outside rather than
behind are chapter 11's and `ex/p1/11-paused-node`'s. The Spare pulling by
subterm is chapter 13's. `\gexec` sending each generated statement as its own
simple query, `octet_length`, `pg_total_relation_size` including the TOAST
relation, and TOAST compressing repetitive values are documented PostgreSQL.
The two-gap design, the block sizing and the digest are written for the book
and are **derived** rather than measured.
