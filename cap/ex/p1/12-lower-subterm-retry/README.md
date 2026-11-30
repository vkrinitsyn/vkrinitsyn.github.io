# 12-lower-subterm-retry - the refusal at the edge, and where the loop lives

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `lower-subterm.sh` needs a cluster of at least two reachable
nodes and the encoded consistency level from the operator tool in `CFG_TWO`.
**Part 1 of `why-not-in-plpgsql.sql` needs only a PostgreSQL 13 or later and no
cluster at all**, and it is the half worth running first.

**Chapter:** 1.12, *No single entry point: Raft terms and subterms*
**Supports:** §Terms and subterms: cluster transactions - "A write arriving
with a lower subterm after a higher one has already committed on that node is
refused with `40001`, and the origin retries with a higher subterm... which is
the point of chapter 05's argument that the retry belongs in the driver."

## What it shows

**`lower-subterm.sh` - the refusal.** Producing a lower subterm that arrives
late needs no special machinery, only a slow transaction, because a subterm is
taken at a transaction's *first statement*:

| | session A, node 1 | session B, node 2 |
|---|---|---|
| t0 | first statement - **takes subterm S** | |
| t1 | held open | first statement - **takes S+k** |
| t2 | held open | commits |
| t3 | commits - **arrives with S, after S+k landed** | |

A gets `40001`. It then retries, and the retry is a **new transaction**,
because that is the only thing that takes a new subterm. The balance afterwards
is 970 on every node with `attempts = 2`, and the arithmetic is in the script's
closing note - A's first attempt has to have left nothing behind anywhere.

A fifo holds A's `psql` open while the script runs B, the same mechanism
`11-join-with-a-reload/held-open.sh` uses.

**`why-not-in-plpgsql.sql` - why the driver, and not here.** "The retry belongs
in the driver" reads like a preference until the alternative is tried. A
PL/pgSQL `EXCEPTION` handler is a subtransaction, so a retry loop built on one
never leaves its transaction - and never leaves its subterm. The file prints
one transaction id four times across three attempts, which is the whole
argument, and then shows the same thing a second way: a write inside the block
is gone after the handler runs while a write outside it survives, which is a
savepoint's behaviour and nothing else's.

Part 2 is the cluster half, and it is shorter because there is less to say: on
a replicated table that loop does not merely fail to help, it cannot run.
A savepoint rolled back over a replicated write is `0A000`, which is chapter
11's refusal arriving from the other direction.

## How to run it

```sh
# the part that needs nothing
psql -f why-not-in-plpgsql.sql

# the part that needs a cluster
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_TWO=...          # from the operator tool, never hand-written
./lower-subterm.sh
```

## What to look for

- **The retry is a new transaction, and that is not a detail.** Everything
  else in this example follows from one sentence of the chapter's: the subterm
  is taken at the first statement. Retrying the statement inside the same
  transaction retries under the same subterm, so a refusal for being out of
  order is a refusal again, and again. The loop has to be outside the
  transaction because the thing it needs to change is the transaction.
- **One transaction id, three attempts.** That is `why-not-in-plpgsql.sql`'s
  output in one line, and it is why the whole shape is wrong rather than
  merely in the wrong place.
- **`unique_violation` stands in for `40001` in Part 1, and the file says so.**
  A serialization failure needs two sessions; this part is deliberately
  runnable with one. Nothing about the argument depends on which code the
  handler catches - the `WHEN` clause is the only line that differs.
- **The script reports a clean commit as a failed experiment**, not as a pass.
  If A's commit succeeds, the two transactions did not overlap and the sleep
  needs lengthening. `40P01` instead of `40001` means a deadlock was detected -
  also retryable, also fine for the application, and a different mechanism from
  the one under test.
- **`attempts = 3` would be the interesting failure.** It would mean A's first,
  refused attempt left its increment behind on some node. A refusal has to
  leave nothing, and a counter is the cheapest way to see whether it did.
- **The loop at the end of the file is four lines and has nothing cluster-
  specific in it.** That is the claim: the same handler a single PostgreSQL
  under `SERIALIZABLE` already needs. `ex/p1/04-retry/retry.py` is the bounded
  form with its duplicate-safety assertion and its cost against a 99.99%
  budget; `ex/p1/09-the-refusal/refusals.sql` is which codes may be retried
  and which must never be.

## What it cannot show

- No output is included: the authoring machine has no cluster, and the
  single-node part was not run for the book either.
- **It does not read the subterm, and so it cannot prove the refusal was
  *about* the subterm.** What is observable is a `40001` in a shape the chapter
  says produces one. A `40001` from ordinary write-write contention would look
  identical from here. The internal rule - whether the comparison is per row,
  per table or per node - is not documented in this book, and inventing a
  function name to read it would make the file unrunnable in the one way that
  matters.
- The timing is arranged with `sleep`, so it is a race the script tries to win
  rather than a condition it waits for. That is why a clean commit is a
  possible outcome and is reported as "run it again" rather than hidden.
- It says nothing about the **cost** of taking a subterm. The three measured
  checkin figures - about 2,500 µs when the leader is remote, about 650 µs
  with a lease held locally, 120-270 µs when the leader is this node - are the
  chapter's, measured there, and nothing here touches them.
- **Nothing here crosses a term boundary.** A term holds at most 131,070
  subterms and the example uses a handful, so the case where the subterm space
  runs out and a new term opens with no election is argued in the chapter and
  not exercised here.
- The driver loop is shown and not run. It is written as what an application
  should do, which is the same standing `04-retry` has: the retry is the
  client's and is **not built** as a supplied library.

## Source

The refusal, the `40001`, the subterm being taken at the first statement and
the retry taking a higher one are the chapter's own, as is the cross-reference
to chapter 05's argument about the driver. The `EXCEPTION`-is-a-savepoint fact
and the `0A000` are chapter 11's, and `pg_current_xact_id()`, subtransaction
semantics and the fifo technique are documented PostgreSQL and shell. The
table of four timestamps, the `attempts` counter and the three acceptable
outcomes are **derived** for the book; no figure here comes from the test
record.
