# 02-disjointness - a disjoint write set, and a contended one

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a three-node lab with the cluster running, `pgbench` on the origin
node, and the operator tool to produce the two encoded rule values. The reduced
matrix takes about fifteen minutes.

**Chapter:** 1.02, *The workload is already partitioned*
**Supports:** claim 2 - that a disjoint write set scales with concurrency and a
contended one does not, which is the measurable difference between a schema that
is pre-partitioned and one that only looks it.

## What it shows

The same workload at one, four and eight clients, against two configurations,
with one deliberate twist: it is run **twice**, once where each node writes its
own key range and once where every node writes the same rows.

- **Disjoint.** Throughput rises with concurrency. The only cross-node work is
  replication, so adding clients adds work the cluster can do in parallel.
- **Contended.** Throughput is flat or falls. Adding clients adds arbitration,
  not work.

Those two curves are the chapter's claim made visible, and the chapter reports
the measured version: `nodes=0` rising 333-378 / 496.8 / 577.8 tps against
`nodes=half` flat at 54.3 / 60.9 / 57.2 at the same three concurrencies. This
example reproduces the *shape* of that experiment on a smaller matrix; it does
not reprint those numbers as its own.

## Why `pgbench`'s own workload cannot be used

The built-in `tpcb-like` workload updates `pgbench_branches` in every
transaction, and at scale 1 that is a single row. Every node would then be
measuring conflict resolution on one row, and could not scale by construction -
the contended case would be the only case available.

The repository solves it with a per-node stream: each node owns a disjoint slice
of the branch, teller and account ranges, so the only cross-node work is
replication. That file is lifted here unchanged, with its own header intact:

- `stream.sql` - from `yt-cluster-lite/tests/bench/stream.sql`. **Verified** in the
  sense that matters: it is the repository's own benchmark input, not written for
  this book.
- `hot.sql` - written for the book, the contended twin: every node writes the
  *same* ten branches, so the write sets overlap completely.

## How to run it

```sh
export NODE1=... NODE2=... NODE3=...
./matrix.sh                       # both rules x both workloads x c=1,4,8
```

`matrix.sh` prints each case before running it, and prints the configuration it
believes is in force - read from the cluster, not from what it just wrote -
before every measurement. That check is not ceremony: chapter 16's point is that
a stored value and an effective value are different things, and a matrix that
does not verify the level it measured is a matrix that cannot be trusted.

## What to look for

- **The slope, not the absolute numbers.** The rig here is not the rig the book
  measured on. A disjoint run whose throughput rises and a contended run whose
  throughput is flat is the result; the tps values are local.
- **Failed transactions must be zero in the disjoint runs.** A non-zero count
  means the key ranges overlap after all - usually a scale too small for the node
  count, which `stream.sql` warns about in its own header.
- **The contended run at the majority level is the worst case in the book**, and
  it is worth seeing once: it is what every table pays if one rule is applied to
  the whole schema.

## Source

`stream.sql` is `yt-cluster-lite/tests/bench/stream.sql`, unchanged. The matrix
procedure - wipe to an equal starting state, restart, wait for a leader, verify
convergence, then measure - follows the repository's own configuration matrix
script, `yt-cluster-lite/tests/cluster-test3-matrix.sh`, reduced to what this example
needs and rewritten so that it needs no lab-specific access. The measured curves
it is compared against are chapter 02's, with their conditions stated there.
