# 03-dictionary - a ledger and a dictionary, side by side

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a three-node lab, the operator tool for two encoded rule values,
and `pgbench` for the timing half.

**Chapter:** 1.03, *Consistency, from the observer's side*
**Supports:** claim 11 - two nodes is the ordinary answer and half the cluster
the rare one - by putting both on one schema and timing them.

## What it shows

Two tables in one database, deliberately configured differently, and then
measured:

- **`ledger`** - something decides on it inside a write, so conflicts must be
  refused. It is configured for the ordinary answer: the origin plus one peer.
- **`dictionary`** - read at every checkout and written once a quarter. A stale
  read here is a wrong price, so it is configured for a majority.

Then four measurements on the same lab, in one table: a write to each, and a
read of each. The expensive rule costs what it costs on *this* lab; the chapter
reports what it cost on the book's rig, with its conditions, and the two should
not be added together.

What the reader should come away with is the *ratio* and its direction: the
dictionary's write is much more expensive and almost never happens; the ledger's
write is cheaper and happens constantly; and both reads are local and cost
essentially the same, because nothing in the extension fires on `SELECT`
(chapter 15).

## How to run it

```sh
export NODE1=... NODE2=... NODE3=...
export CFG_TWO="$(ytctl --encode-table-cfg ...)"    # origin plus one peer
export CFG_HALF="$(ytctl --encode-table-cfg ...)"   # a majority
psql -v two="$CFG_TWO" -v half="$CFG_HALF" -f configure.sql
./measure.sh
```

`configure.sql` creates the two tables, writes the two rules, and then prints
the effective rule for each with the source of every field - so the measurement
afterwards is against a configuration that was read back, not assumed.

## What to look for

- **The write ratio between the two tables.** That ratio is the price of
  agreement on this hardware, and it is the number to take into a design
  conversation. The absolute values travel badly; the ratio travels.
- **The read column should be flat.** A dictionary at a majority commit reads
  exactly as fast as a ledger at two nodes, because a read never leaves its
  node. If the reads differ materially, something else is going on - start with
  what else was running.
- **How rarely the dictionary is written.** Multiply its write cost by its write
  rate and compare against the ledger's. On most schemas the expensive table is
  not the expensive *workload*, which is the chapter's argument for choosing per
  table rather than per cluster.

## Source

The classification is chapter 03's and chapter 05's; the levels are chapter
16's; the "two nodes ordinarily, half the cluster for the rare dictionary"
position is the author's, stated as claim 11 and marked **asserted** there. The
measured prices this is compared against are chapter 02's and chapter 03's, with
their rig and conditions given in those chapters.
