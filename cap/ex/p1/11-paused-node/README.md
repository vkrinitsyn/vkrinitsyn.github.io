# 11-paused-node - a pause is not a queue

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes of your own, `psql` able to reach
each of them, and the ability to edit the include file and reload on one node.

**Chapter:** 1.11, *A node is a PostgreSQL you already have*
**Supports:** §The way out - the position in between, `yt.node = local` - and
the warning that comes with it: "Nothing is queued while a node is paused.
Writes made on it in that window went to no other node, and nothing sends them
later."

## What it shows

Three phases, with every node writing a labelled row in each:

| Phase | State | Expected afterwards |
|---|---|---|
| `before` | nothing paused | every row on every node |
| `during` | node 1 paused with `yt.node = local` | the unpaused nodes have each other's rows and not node 1's; node 1 has its own and not theirs |
| `after` | node 1 back, uuid restored | the catch-up pulls the gap - but node 1's own `during` row is still only on node 1 |

The final table prints, per node, the count of rows from each phase. Two numbers
matter:

- **`during` on every node** - the catch-up pulled the gap, so what the other
  nodes wrote while node 1 was away is now on node 1 too. That is chapter 13:
  back as a Spare, pulling its gaps, until the leader admits it again.
- **node 1's own `during` row on the others** - and if it is absent, the
  chapter's warning is confirmed.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export PAUSED_NODE_UUID=...
./pause.sh
```

The script pauses at each configuration change and tells you what to put in the
include file. It never edits a configuration file itself.

## What to look for

- **It is a reload, not a restart, and nothing is uninstalled.** The extension
  stays, the triggers stay and go on firing. The cluster locks fall back to
  PostgreSQL's own advisory locks and `yt_nextval` to the local twin's
  `nextval()`, so SQL written against the cluster still runs. That is what makes
  this a usable maintenance state rather than a half-removed one.
- **The paused node is not *behind*. It is *outside*.** Being behind is a
  condition the catch-up fixes. Node 1's own `during` row is not a gap anybody
  will pull: the row is on one node, for ever, and no amount of waiting moves it.
- **So the warning is the useful half of this example.** A pause is for a node
  whose traffic has already been moved off - a maintenance window, a dump, a long
  batch. It is not a way to go on writing locally and catch up afterwards, and
  the failure mode if you treat it as one is silent: recovering those rows is a
  manual job, and nobody will know to do it unless they were told.
- **`SET yt.node = 'local'` for one session is the subtler form.** One
  connection opts out of the cluster while the node stays in it - useful for a
  bulk load that should not replicate, and the same hazard at session scope.
- **The `yt_info('E')` block in the SQL file is what each node thinks it is.**
  Run against the paused node it is the direct answer to "did the reload take
  effect", which is worth more than inferring it from row counts.
- **The script says what would contradict the chapter**, and asks for the node,
  the phase and the catch-up log if it happens. An example that only describes the
  expected result is not a check.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing was
  run for the book.
- **It cannot say how long the catch-up takes**, and `after` is run after a
  prompt rather than after a measured condition. A phase-3 run that is too quick
  will show a gap that is about timing rather than about the pause, which would
  read as a failure and is not one. Chapter 13 is the catch-up path.
- It uses one small table. A pause during a real maintenance window interacts
  with the size of the gap, the cluster WAL's retention and whether the node
  returns before its gap is still available - none of which a `pulse` table
  exercises.
- It does not show the advisory-lock fallback doing anything. That the SQL still
  runs is visible; that the locks it takes are PostgreSQL's own rather than the
  cluster's is a claim this example repeats rather than tests.

## Source

§The way out is the chapter's own, including `yt.node = local`, the
session-scoped form, the advisory-lock and `yt_nextval` fallbacks, the sentence
that nothing is queued, and the return path as a Spare. `pg_reload_conf`,
`current_setting` with its `missing_ok` argument and the include-file mechanism
are documented PostgreSQL. The three-phase `pulse` table and the comparison are
written for the book.
