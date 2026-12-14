# 01-cap-partition - the theorem as two terminals

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a three-node lab, shell access on all three nodes, and the
privilege to drop packets between them.

**Chapter:** 1.01, *The theorem and the trap*
**Supports:** that the letters describe a real and unavoidable choice - and that
the choice is made per table, by a configuration row, rather than by the system.

## What it shows

One register, one partition, run twice.

**Round 1, the table configured for the cheapest level.** The majority side
takes the write and acknowledges it. The minority side, which cannot hear the
write, answers a read with the old value. Two observers, one register, two
answers at the same moment. That is the theorem, demonstrated rather than
argued: under a partition the system has given up consistency to stay available
on both sides.

**Round 2, the same partition with the table configured to require a majority.**
The majority side still takes the write. The minority side now *refuses* it with
a message - the write blocks rather than the read lying. Same partition, same
schema, different configuration row, opposite letter given up.

Nothing in round 2 makes the theorem false. It moves which side of it this table
sits on, which is the whole argument of the chapter: the trap is not the theorem,
it is applying one answer to every table in the database.

## How to run it

Three terminals, one per node, plus the environment:

```sh
export NODE1=... NODE2=... NODE3=...        # addresses as the N rows give them
```

1. `psql -f register.sql` on node 1, with the two encoded rule values passed in
   (see the file's header - the values come from the operator tool, never by
   hand).
2. `./partition.sh isolate` on node 3, which drops traffic to and from the other
   two.
3. `psql -f round1.sql` on node 1 (the write), then on node 3 (the read).
4. `./partition.sh heal` on node 3, then `psql -f round2.sql` the same way.

`partition.sh` prints every command it runs before running it, and `heal` is
idempotent, so an interrupted run leaves no rules behind.

## What to look for

- Round 1: the write on node 1 **commits**; the read on node 3 returns the value
  from before the write. The chapter's point is the pair, not either half.
- Round 2: the write on the minority side is **refused with `55000`** and the row
  is not changed anywhere. A refusal here is the correct outcome, not an error to
  retry past - chapter 03 argues that at length, and chapter 16 lists the codes.
- After `heal`, the minority node catches up on its own. Chapter 13 explains why
  it does not need to be told to.

## Source

The partition technique and the two-sided observation are from the theorem's own
statement (Gilbert and Lynch, 2002) rather than from the project. The
configuration mechanics - one row per table, an encoded rule value, the
information call that reads the effective rule back - are the product's, as
chapters 16 and 29 describe them. The repository's integration initialisation
file, `yt-cluster-lite/tests/it_init.sql`, is the reference for the rows a fresh node
needs before any of this.
