# 16-levels-side-by-side - what the row says, and what is in effect

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes and five encoded `CfgTabl`
values from the operator tool in `CFG_NONE`, `CFG_ZERO`, `CFG_TWO`,
`CFG_HALF`, `CFG_ALL`. Hosts come from `NODES` in the environment.

**Chapter:** 1.16, *Consistency as configuration*
**Supports:** §What a level is, and where it lives - the sparse row, the
resolution chain, and "reading the stored row tells you what was *written*;
only `yt_info('a:<table>')` tells you what is *in effect*" - and §The five
commit levels, whose "what the other nodes get" column is the one this
directory observes.

## What it shows

Two files, and the second is the one that matters more.

**`run.sh` + `levels.sql` - the five levels, in order, on one table.** Each
level is set, the *effective* configuration is read back rather than assumed,
one transaction is run and timed, and then every node is asked whether it has
the row. The five rows of the chapter's table become five blocks of output
with a per-node answer under each.

The `none` row is the one to watch. "Nothing, ever" is easy to state and easy
to get wrong, and the chapter is careful about why it is worth stating at all:
the trigger fired, and synchronisation was skipped anyway. The script's
`SETTLE` knob is what tells `none` apart from `nodes=0` - lower it until
`nodes=0` starts showing absent rows and you have measured the cluster's apply
lag with a shell loop; `none` shows absent rows at every value of it, because
at that level there is no later.

**`written-vs-effective.sql` - the same configuration read two ways.** First
the stored row: an encoded protocol-buffer message, base64 in a text column,
which is why the project's test documents show `CggSAhACGgIQAQ==` where a
reader expects SQL. Then the resolved view from `yt_info`, which has **more
fields than the row encodes** - and every extra field came from the resolution
chain and will change under this table without the row being rewritten.

Then the `timeout_sec` trap, stated as the chapter states it: a stored `0` is
not a table without a timeout, it is a table timing out at whatever the
default resolves to today.

Then the probe this directory exists for. The chapter's §Where the argument
fails describes a closed bug whose *class* outlives it: the registration
function wrote the name with a leading dot, the lookup read it without one,
and every field fell back to a default while the operator read the row they
had written. "In a system where a missing field means a default, a misfiled
row and a correct row are indistinguishable from the row." So the file files
the same encoded value under the wrong name, on purpose, and **both outcomes
are results**:

- **Refused** - the natural key the combined-configuration work introduced is
  doing its job, and the class is closed. That is the chapter's claim,
  observed rather than quoted, and the file says to stop reading there.
- **Accepted** - there are now two rows for one table, one of which is stored,
  displayed and never read, and the file goes on to ask whether adding it
  changed anything that is in effect.

It deletes the probe row afterwards. Leaving a misfiled configuration row
behind would be a poor thing to do to somebody's cluster and a worse thing to
do to the next person who reads it.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_NONE=... CFG_ZERO=... CFG_TWO=... CFG_HALF=... CFG_ALL=...
./run.sh

# and the one that needs a single node
psql -f written-vs-effective.sql -v two="$CFG_TWO"
```

Every `CFG_*` value is an encoded message from the operator tool. None is
hand-written, here or in any other example in this book: a hand-made one is
either invalid or quietly different from what it claims, and the second is
worse.

## What to look for

- **The field count, `yt_info` against the row.** More fields in the resolved
  view than the row encodes is the resolution chain made visible, and it is
  the premise of everything else in the chapter.
- **Whether the misfiled insert raises.** This is the single most informative
  line in the directory, whichever way it goes.
- **`none` staying absent at every `SETTLE`.** With `nodes=0` the absence is a
  race you can win by asking sooner. With `none` it is not a race.
- **`nodes2` at `SETTLE=0`.** The count includes the origin, so a count of two
  means one *other* node acknowledged inside the commit, and the rest arrive
  afterwards. At `SETTLE=0` you see the difference; at `SETTLE=3` everything
  looks like `all`.
- **`all` with a node stopped.** It still commits, because `all` means every
  node online at that moment and not every node configured. The floor is a
  majority of the node set, and the reason for the floor is in the chapter: a
  leader cut off with a minority would otherwise commit to itself alone and
  call that `all`.
- **No sequence on the probe table**, and the comment saying why. A
  `bigserial` would take a cluster number through `yt_nextval` on every
  insert, which is a round trip on some levels and none on others, and the
  timing would then be measuring two things at once.

## What it cannot show

- **No output is included.** The authoring machine has no cluster, no
  PostgreSQL and no container runtime, so nothing here was run for the book.
- **The timings are single samples and are labelled as such.** `psql`'s
  `\timing` gives one figure per level, which is enough to see an order of
  magnitude and not enough to compare two levels. `ex/p1/16-strongest-wins`
  drives pgbench, and that is the right instrument for a latency claim.
- **There is no measured figure for `all` in this book.** It is bounded below
  by `half`, and the chapter's own description of its shape is four remote
  round trips. On a three-node cluster `all` and `half` are nearly the same
  set, which is exactly why the chapter's advice is sized per table rather
  than per cluster.
- **It cannot read the level the way the server reads it.** `yt_info` is the
  resolved view the system itself publishes, and this directory trusts it. If
  the resolution chain were wrong, `yt_info` would be wrong in the same way
  and nothing here would catch it. What would catch it is the behaviour -
  which is why `run.sh` asks every node for the row instead of stopping at
  the configuration.
- **The misfiled-row probe tests one name shape**, the historical one. It is
  not a search for other ways to misfile a row, and the chapter's point is
  about the class rather than about that one spelling.
- It says nothing about `wal`, `recon`, `ignore_col`, `filter` or the
  placement fields, which have their own chapters.
  `ex/p1/16-wal-is-inert` is the one field in this chapter that is worth an
  example of its own, because it does nothing.

## Source

§What a level is, and where it lives and §The five commit levels are the
chapter's own, including the encoded `CfgTabl`, the three writers of the row,
the resolution order, the `timeout_sec` sentence, the count including the
origin, `all` meaning online rather than configured, the majority floor, the
`half` denominator counting Down members and excluding Spares, and the
leading-dot failure recorded in §Where the argument fails. The price list is
chapter 01's measured round, repeated here. `gen_random_uuid()` and defaults
being evaluated on write are documented PostgreSQL. The `SETTLE` design, the
per-node query and the misfiled-row probe are written for the book and are
**derived** rather than measured.
