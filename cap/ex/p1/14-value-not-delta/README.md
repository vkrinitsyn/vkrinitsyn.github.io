# 14-value-not-delta - the arithmetic runs once, and where

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of at least two reachable nodes of your own, `psql`
able to reach each of them, `wal_level = logical` for the change-stream file,
and the encoded consistency level from the operator tool in `CFG_TWO`.

**Chapter:** 1.14, *The write path, statement by statement*
**Supports:** §Where the arithmetic runs - "What goes into `set_data`, out
through the fan-out and on to the remaining members is the **result** -
`amount` is now 70 - and not the instruction to subtract 10. The cluster moves
row images, not operations" - and the three consequences under it.

## What it shows

The chapter calls this "a correctness fact that no timing will show", and
`VERIFY.md` has it as **asserted** - the author's statement about the cluster,
consistent with the apply path and with chapter 09's severe finding. So the
useful thing an example can do here is give a reader a way to check it on their
own cluster, in three ways of increasing directness.

**`arithmetic-runs-once.sql`** - the test that needs no instrumentation at all.
Reading 70 on every node after one subtraction proves nothing: a
delta-shipping system would produce that too. So the second statement writes
`clock_timestamp()` and `inet_server_addr()` into the row. Those are evaluated
*where the statement runs*. Read the row on three nodes:

- identical everywhere → the row image was shipped, and the arithmetic ran once
- different per node → each node evaluated the statement for itself

That is a one-query discriminator between the two designs, and it is worth
running before reading much further into Part 1.

**`on-the-wire.sql`** - a `test_decoding` slot on a *receiving* node, so the
image this node wrote while applying can be read. There is no subtraction in
the change stream and nothing in it names 10. The caveat is in the file's
header: a slot sees what this node's own backends wrote, which is one step
removed from the bytes on the network.

**`delta.sh`** - the part that catches a real misreading. `yt_cluster.delta`
changes the refusal code for a changed row from `55409` to the retryable
`40001`, and does **not** change what crosses the wire. Two rounds, two
SQLSTATEs, one change stream.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_TWO=...          # from the operator tool, never hand-written
psql -h host-a -f setup.sql -v two="$CFG_TWO"
psql -h host-a -f arithmetic-runs-once.sql -v who=host-a
#   then read row 7 on host-b and host-c
psql -h host-b -f on-the-wire.sql           # on a NON-origin node
./delta.sh
```

## What to look for

- **`last_by` identical on every node is the whole example.** One row, three
  reads, and a design question answered. A system that shipped statements
  could not produce the origin's microseconds on two other machines.
- **70 on every node, on its own, proves nothing**, and the file says so rather
  than presenting it as the result. That is the trap this example exists to
  avoid: the observable both designs share is the one a reader reaches for
  first.
- **The three consequences are not three examples.** They are one fact with
  three places it bites, and they are the spine of several later chapters: the
  deciding node must not be behind (chapter 09's severe finding, and chapter
  03's rule that a node serving stale reads still blocks before writing those
  rows); apply order is load-bearing, because a peer holding a value cannot
  re-derive or repair it; and the delta setting is about retries.
- **`delta.sh`'s second check matters more than its first.** That the error code
  changes is easy to believe. That the change stream does not is the half a
  reader gets wrong, and getting it wrong leads somewhere specific: if peers
  could re-apply an increment, apply order would not matter, and chapter 14's
  high-water mark and chapter 23's repair would both be unnecessary. They are
  not.
- **So the setting is a promise, not a mechanism.** It tells the cluster that
  re-running this statement against a changed row is safe. Whether that is true
  of *your* statement is your claim: `amount = amount - 10` is safe to retry and
  `amount = 70` is not, and the setting is per session rather than per
  statement, so one session's declaration covers every statement it runs.
- **Drain the slot before the write.** `on-the-wire.sql` does it, and without it
  the output is the table's whole history rather than the write under test -
  which reads as a much more confusing result than it is.
- **The slot is dropped at the end of the file, on purpose.** A forgotten
  logical slot holds WAL until the disk fills, which is a more expensive
  mistake than this example is worth.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing here
  was run for the book.
- **It does not read the wire.** A logical replication slot sees what the local
  backends write, so `on-the-wire.sql` observes the apply path's write rather
  than the bytes that crossed the network. The inference is sound - an apply
  writing a computed value received one - but it is an inference, and the
  chapter's own status for this claim is **asserted** rather than measured.
- **`arithmetic-runs-once.sql`'s discriminator has one escape route.** A system
  that shipped statements *and* evaluated volatile functions on the origin only
  would also produce identical stamps. No such design is in play here, but the
  test rules out the naive statement-shipping case rather than every possible
  one.
- It does not show the **cost** of the fact, which is where it does its damage.
  A node computing against a stale value propagates a wrong number, and the
  magnitude of that is chapter 09's - `ex/p1/09-oversell` and
  `ex/p1/09-zero-row-apply` price it. Nothing here makes a node stale.
- **It cannot show apply order being violated**, which is the second
  consequence. That needs the ordering defect the chapter records - one subterm
  inversion at position 253 of 351 applies losing exactly 98 rows - and that is
  a measurement from the test report, not something to reproduce by hand.
- `delta.sh` arranges its conflict with `sleep`, so it is a race the script
  tries to win. If both rounds commit cleanly, the transactions did not
  overlap; lengthen the sleeps.
- The setting is read here only through the error code it produces. What the
  cluster does differently internally when it is on is not observable from SQL
  and is not claimed.

## Source

§Where the arithmetic runs is the chapter's own, including the three
consequences, `yt_cluster.delta` being off by default and changing `55409` to
`40001`, and the statement that the setting does not change what crosses the
wire. `test_decoding`, logical slots, `clock_timestamp()` and
`inet_server_addr()` being evaluated where the statement runs, and
`VERBOSITY verbose` printing the SQLSTATE are documented PostgreSQL and psql.
The volatile-function discriminator and the two-round comparison are written
for the book and are **derived** rather than measured.
