# 12-subterm-order - the same order, on every node

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes of your own, `psql` able to
reach each of them, and the encoded consistency level from the operator tool
in `CFG_TWO`.

**Chapter:** 1.12, *No single entry point: Raft terms and subterms*
**Supports:** §Terms and subterms: cluster transactions - "Every node applies
transactions in subterm order, which is what makes the replay deterministic" -
and the sentence under it about `version` separating the statements inside one
transaction.

## What it shows

Two claims, each with its own check.

**Claim one: every node applies the same transactions in the same order.**
Every node fires two hundred single-statement transactions at one append-only
table, all at the same time. Afterwards each node is asked what order it
applied them in, and the answers are compared as one digest per node.

The order is read from the heap: `order by ctid`. For a freshly truncated table
that is only ever inserted into, PostgreSQL appends, so heap order is arrival
order - and on a node that did not originate a row, arrival is apply. No log is
consulted and the cluster is not asked what it believes it did, which is the
property that makes this worth running at all.

**Claim two: the statements inside one transaction keep their order.** Two
nodes each write three values to the same row inside one transaction, with the
transaction held open long enough to overlap. The row afterwards must read one
tag's third value, and the same one on every node.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_TWO=...          # from the operator tool, never hand-written
./run.sh
```

`ROUNDS` defaults to 200. The files also run one at a time by hand, which is
the better way to see what each one does.

## What to look for

- **Step 4 is the whole example: one digest per node, and they are equal.**
  Everything else is scaffolding to make that one line meaningful. Two hundred
  transactions from each of three nodes, hashed in applied order, and the hash
  agrees - that is determinism stated as a number rather than as a promise.
- **Section 1 of `order.sql` can invalidate the run, and that is deliberate.**
  If the bursts did not overlap, every node agrees for the trivial reason, and
  `switches` near zero says so. An example that cannot report "this run proved
  nothing" is not a check. It is the same habit as the interleaving the chapter
  needs: the claim is about concurrent writes, so the writes have to have been
  concurrent.
- **Section 3 is the weaker property and the one that must never fail.** One
  node issued its own writes one transaction at a time, so its subterms were
  strictly increasing; a node that applied them out of order has lost the
  property that `40001` exists to protect. If the digests disagree but
  `own_order_kept` holds everywhere, the disagreement is between origins and is
  a different and much more interesting bug than reordering within one.
- **`\gexec`, not a `DO` block.** A loop inside a `DO` block is one
  transaction and takes **one** subterm, so it would say nothing about ordering
  between transactions. Two hundred separate simple queries are two hundred
  subterms. The distinction is the chapter's own - a subterm is taken at a
  transaction's first statement - and getting it wrong is the easiest way to
  write an example that passes without testing anything.
- **`one-key.sql` has three acceptable outcomes**, and the file says so rather
  than asserting one: both transactions commit and the later one's third value
  stands; one is refused with `40001` and the other's stands; or one blocks
  until the other finishes and then its own stands. All three leave a value
  ending in `3`. What must not appear is `a2` - half a transaction - or two
  nodes holding different tags.
- **`(origin, n)` as the primary key, not a sequence.** No node has to
  coordinate to pick an id, so nothing in the example depends on `yt_nextval`
  or on a shared counter, and the key itself says who wrote the row and which
  of their writes it was. Keeping the example to one mechanism is most of what
  makes it readable.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing here
  was run for the book.
- **`ctid` means arrival only under the conditions this example arranges.** A
  fresh table, inserts only, no updates, no deletes, no `VACUUM` reusing free
  space, no `CLUSTER`. Point this technique at a table that is being updated
  and it will report an order that is about page reuse rather than about
  anything. `one-key.sql` updates rows and so reads no `ctid` at all.
- **It does not read the subterm.** The chapter's plan for this example said
  the subterm each transaction took would be printed beside the apply order,
  and that is not what was built: the subterm is internal, this book does not
  document a function that returns it, and inventing a name for one would make
  the example unrunnable in the one way that matters. What is printed is the
  *consequence* - the order - which is the claim the chapter actually makes.
  The cost is that a disagreement between nodes could not be attributed to a
  subterm from this output alone.
- **It cannot show the ordering surviving a repair or a replay.** The apply key
  is the triple `(term, subterm, version)`, and nothing here crosses a term
  boundary, loses a node, or replays a gap. Chapter 23 is divergence and
  repair; chapter 13 is the catch-up.
- It says nothing about cost. The single serialized point - the subterm
  counter being one `fetch_add` on one leader - is priced by the chapter's three
  measured checkin figures, and none of them is measured here.
- Two hundred transactions per node is enough to interleave and not enough to
  exercise a term boundary, which needs 131,070 subterms.

## Source

§Terms and subterms: cluster transactions is the chapter's own, including the
apply key, `version` as the per-statement number and the `40001` at the edge.
The heap-order technique, `\gexec` as a way to get one transaction per
statement, `string_agg` with `order by` and the digest comparison are
documented PostgreSQL and psql. The three acceptable outcomes of `one-key.sql`
are **derived** from the chapter rather than observed.
