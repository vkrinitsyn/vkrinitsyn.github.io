# 20-zone-delete-refused - one reachable use for the force flag, and a remedy that passes through the worst state

**Class: Simulated** - `delete.py` is a self-contained enumeration and a model
of the stale map, no cluster, no database, run on the authoring machine, and
the output below is its real output. `drop-zone.sh` needs a cluster, was **not
run**, and shows no output.
**Requires:** Python 3 for `delete.py`. `drop-zone.sh` needs three or more
nodes, `NODES` and `HOME_NODE` in the environment, two encoded rules from the
operator tool in `CFG_ZONED` and `CFG_FLAT`, and - for its third phase only -
`ZONE_MODULE` and `ZONE_NAME` read off its own second phase. **It deletes a
configuration row and deliberately leaves a table routed to a zone that does
not exist**, which is the state the chapter says must not be reached, so it is
for a test cluster whose zones you are willing to rebuild.

**Chapter:** 1.20, *Zones, tiers and the shape as data*
**Supports:** §Creating and deleting a zone is a job, and the delete is the hard
one - the runtime gap, the precondition that names the nodes and the tables, and
the narrow force flag.

## What it shows

**The refusal names two blockers, and that is not politeness.** Two of the four
zones in the fixture are blocked for two reasons each. An operator who moves
the tables and retries is refused again for the nodes - so a message carrying
only the first blocker teaches the second one round at a time, and the
chapter's insistence that the refusal names both is the difference between one
round trip and two.

**The order is not in the chapter and the arithmetic supplies it.** There are
two things to move and two orders to move them in. Tables first leaves a zone
with nodes and no table, which is idle and inert. Nodes first leaves **a table
routed to a zone with no nodes in it** - zero holders, which is chapter 19's
single-holder floor case gone one worse, and chapter 16 with no zone to resolve
against. So the precondition is unordered and the operation is not, and nothing
in the refusal says which way round to work.

**The force flag has exactly one reachable use, and it is the forbidden state.**
Four reachable combinations of nodes and tables. Where no table is routed, the
plain delete already succeeds and the flag is not needed. Where the nodes are
up, the flag is for a different situation by its own definition. That leaves
**one row: nodes gone, table still routed** - which is precisely the state the
chapter calls dangerous two paragraphs later. So the sentence "only for a zone
whose nodes are all gone" has two readings:

| the flag bypasses | `lab` | what is left behind |
|---|---|---|
| the node rows only | still **REFUSED** | nothing - the table precondition still binds |
| whatever remains once the nodes are gone | **deleted** | a routing rule naming a zone that is gone |

Only the first is consistent with the chapter's own warning, and under it the
flag does exactly one honest job: clean up the configuration rows of
decommissioned hardware. The second makes the flag a way to reach the state the
chapter forbids, and chapter 16's read-time resolution would then answer with a
default and say nothing. **The missing sentence is not that the flag is narrow -
it is which of the two preconditions it narrows.**

**And the remedy passes through the worst state on its way.** Before the fix the
only cure for a stale map was a restart, so model a cluster part-way through a
rolling one: restarted nodes have dropped the deleted zone, un-restarted nodes
still have it, and both are serving. The ends agree and the middle does not -
**18 of 30 ordered node pairs disagree at three nodes restarted of six**, the
maximum, and a rolling restart is how an operator would deploy the fix. Nothing
raises while they disagree: the stale node resolves against the old node set,
the fresh node against chapter 16's default, both answer, neither errors. Which
is what the chapter means by the worst kind of stale. Not that the window is
long, though it is unbounded - that the window is **quiet**.

**The asymmetry between create and delete is one fact, followed twice.** An
unknown zone resolves to a default. For a create, a node that has not caught up
does not know the zone, so the rule does not fire yet and records travel further
than they need to: wasteful. For a delete, a node that has not caught up still
knows the zone, so the rule still fires and records are withheld from nodes that
should have them: wrong. The create job's wait is therefore a cost-saving
measure and the delete's rebuild is a correctness one - and the gap fell on the
delete side for the reason gaps usually fall somewhere, which is that the other
side of the same mechanism failed safe and so nothing pointed at it.

`drop-zone.sh` cannot exercise the precondition, because the chapter describes
the delete as a job and this book names no call for it. What it does instead is
the raw operation underneath - **and that is the exact operation whose
replication caused the gap**. Delete the configuration row with SQL, then ask
every node what the table's routing resolves to. Identical and changed means
the fix is in this build; identical and unchanged means the gap is, on every
node at once; and lines that differ are `delete.py` part 4 on real hardware.
Phase 4 then writes to the table whose zone is gone, to see whether anything
says so.

## `delete.py`, as run

```

============================================================================
1. four zones, in the three states a delete can meet
============================================================================

  zone   node rows        of them up tables routed to it
  ------------------------------------------------------------------
  eu     n1,n2            n1,n2      eu_events,eu_mirror
  us     n3,n4            n3,n4      eu_mirror
  lab    n5,n6            none       lab_traces
  old    -                none       -

  `rate_card` has no zone rule at all, so it is routed nowhere in
  particular and blocks nothing - the same collapse-to-flat that
  ex/p1/20-zone-write part 2 relies on, seen from the delete side.

============================================================================
2. the delete, and what the refusal has to name
============================================================================

  drop zone eu    -> REFUSED
        nodes placed in it and running: n1,n2
        tables routed to it: eu_events,eu_mirror

  drop zone us    -> REFUSED
        nodes placed in it and running: n3,n4
        tables routed to it: eu_mirror

  drop zone lab   -> REFUSED
        node rows, all of them gone: n5,n6
        tables routed to it: lab_traces

  drop zone old   -> deleted

  Two of the four are refused for two reasons each, which is why the
  refusal naming them matters: an operator who moves the tables and
  retries gets refused again for the nodes, and learns the second
  half one round at a time if the message carries only the first.

Then the ORDER, which the chapter does not state and the arithmetic
does. There are two things to move and two orders to move them in:

  order                        intermediate state         safe?
  ----------------------------------------------------------------------
  tables first, then nodes     a zone with nodes and no   yes
                               table - idle, inert        
  nodes first, then tables     a table routed to a zone   NO
                               with no nodes in it        

  The second order passes through a state the chapter names as the
  dangerous one in a different context: a routing rule pointing at
  something with nothing in it. Chapter 19's denominator is then zero
  holders, which is the single-holder floor case its own unit test
  exists for, and chapter 16's resolution has no zone to resolve
  against.

  So the precondition is unordered and the operation is not. Moving
  the tables first is the safe order, and nothing in the refusal says
  so - it names both blockers and leaves the sequence to the reader.

============================================================================
3. the force flag has one reachable use, and two readings of it
============================================================================

The chapter: there is a force flag, and it is narrow - only for a zone
whose nodes are all gone.

Four reachable states, and what each one does without the flag:

  nodes          tables         plain      is the flag needed?
  ------------------------------------------------------------------
  live           routed         REFUSED    cannot help - nodes are up
  live           none           REFUSED    cannot help - nodes are up
  gone           routed         REFUSED    YES - this is the one
  none           none           deleted    no - it already deletes

  One row. The flag is not narrow, it is a single state: nodes gone,
  table still routed. Where no table is routed the plain delete
  already works, and where the nodes are up the flag is for a
  different situation by its own definition.

  And that single state is the one the chapter calls dangerous two
  paragraphs later. So which precondition does the flag bypass?

  reading                          lab       what is left behind
  ----------------------------------------------------------------------
  it bypasses the NODE rows only   REFUSED   nothing - the table refuses
  it bypasses whatever remains     deleted   a rule naming a dead zone

  Only the first reading is consistent with the chapter's own warning.
  Under it the flag does exactly one job - clean up the configuration
  rows of decommissioned hardware - and the table precondition still
  binds, so no routing rule is ever left pointing at a zone that does
  not exist. Under the second it is a way to reach the state the
  chapter says must not be reached, and chapter 16's read-time
  resolution would then quietly answer with a default.

  That is one sentence the chapter is missing: not that the flag is
  narrow, but WHICH of the two preconditions it narrows. The sentence
  as written leaves the dangerous reading available.

============================================================================
4. the stale map, and the rolling restart that made it worst
============================================================================

The gap: a deleted configuration row arrives as its key alone, and the
placement map kept the entry until the next restart. The fix rebuilds
the map from the rows on any configuration delete.

So model a cluster part-way through the rolling restart that was the
only remedy before the fix. A node that has restarted has dropped the
deleted zone; a node that has not still has it. Both are serving.

  restarted  still stale  agree?   disagreeing    share
                                   node pairs         
  --------------------------------------------------------
  0          6            yes               0       0%
  1          5            no               10      33%
  2          4            no               16      53%
  3          3            no               18      60%
  4          2            no               16      53%
  5          1            no               10      33%
  6          0            yes               0       0%

  The two ends agree and the middle does not, which is the finding:
  the cluster's maps are MOST divided exactly half way through the
  rolling restart - 18 of 30 ordered pairs at 3 restarted of 6 - and
  a rolling restart is how an operator would deploy the fix. The
  remedy passes through the worst state on its way.

  And nothing raises while it does. A node with the stale entry
  resolves a table routed to the deleted zone against the old node
  set; a restarted node resolves it against chapter 16's default. Both
  answer. Neither errors. Two nodes enforcing different placement
  rules for the same table is the one thing this chapter cannot
  tolerate, because every rule in it is computed from the map -
  ex/p1/20-map-from-rows is that claim from the other side.

  Which is what the chapter means by the worst kind of stale. Not that
  the window is long, though it is unbounded: that the window is
  QUIET.

============================================================================
5. the same default, opposite consequences - create against delete
============================================================================

Adding a zone applies live and the job waits until every member, and
every linked cluster holding the catalogue, reports the zone in its
own map - so created means known everywhere rather than written once.
Deleting one kept the entry until a restart. Same mechanism, and the
asymmetry is not an accident of which was written first.

An unknown zone resolves to a default. Follow that one fact through
both operations:

  operation  a node that has not      so the rule            which is
             caught up                                       
  ------------------------------------------------------------------------
  create     does not know the zone   does not fire yet      wasteful
  delete     still knows the zone     still fires            WRONG

  A zone that is not yet known means records travel further than they
  need to: every node gets a copy it could have been spared. A zone
  that is still known means records are withheld from nodes that
  should have them, and accepted by nodes that should not.

  So the create job's wait is a cost-saving measure and the delete's
  rebuild is a correctness one, and the gap fell on the delete side
  for the reason gaps usually fall somewhere: the other side of the
  same mechanism failed safe, so nothing pointed at it.

  Two things the fix is worth noting for. It rebuilds the map on ANY
  configuration delete rather than on a zone delete, which is the
  cheaper and more general shape - and it is what the roster already
  did for node rows, so the fix made two paths agree rather than
  adding a third.

============================================================================
6. what this cannot show
============================================================================

* The fixture is four zones chosen to cover the states a delete can
  meet. No deployment anywhere was measured, and the zone names,
  node counts and table routings are this file's.
* The force flag's reading is not settled here. Part 3 says which of
  the two is consistent with the chapter's own warning; which one the
  code does is a question for the author, and the answer decides
  whether a routing rule can be left naming a zone that is gone.
* Part 4's restart model has no time in it. It counts how divided the
  maps are at each point of a rolling restart and says nothing about
  how long a cluster spends there, because the window before the fix
  was until the next restart and that is not a duration.
* The disagreement count is ordered pairs of nodes, which is a measure
  of how divided the cluster is and not of how much damage follows. A
  pair that disagrees about a table nobody is writing costs nothing.
* Nothing here is the product's code. The two apply paths in part 4
  are a model of one sentence about what a key-only delete did to an
  in-memory map.
* The create side is not modelled at all, only reasoned about. What
  the job waits for, how long it waits and what it does on timeout is
  not published, and a linked cluster reached by a relay makes the
  wait a question about two clusters - chapter 26's subject.
* And nothing is timed. drop-zone.sh is the run that would put a
  number on the refusal and on the rebuild; it needs a cluster with
  two zones and a table to move between them.

all assertions hold.
```

## How to run it

```sh
python3 delete.py                  # no arguments, no dependencies

export NODES="host-a host-b host-c" HOME_NODE=host-a ZONE=throwaway
export PGDATABASE=... PGUSER=...
export CFG_ZONED=... CFG_FLAT=...
./drop-zone.sh                     # phase 3 prints and skips the delete
export ZONE_MODULE=... ZONE_NAME=...   # from phase 2's own output
./drop-zone.sh                     # now phase 3 deletes one named row
```

## What to look for

- **Part 2's two-blocker refusals**, then the order table under them. The
  intermediate state of the wrong order is the one worth reading, because it is
  the chapter's dangerous state arrived at by an operator following the rules.
- **Part 3's `is the flag needed?` column.** Three rows say no for two
  different reasons and one says yes. The file asserts that exactly one of the
  four states both needs the flag and can use it.
- **Then part 3's two readings.** `REFUSED` against `deleted` from one
  sentence, and the file asserts the two disagree, so it fails if the fixture
  stops testing it.
- **Part 4's shape, not its peak.** Zero, rising, maximum in the middle,
  falling, zero. The peak is 18 of 30 here and the shape is the finding: the
  disagreement is a product of two counts, so it is largest when they are
  equal.
- **And the paragraph under it.** Both nodes answer. Neither errors.
- **Part 5's two rows.** `wasteful` against `WRONG`, from the same default
  resolving in two directions.
- **In `drop-zone.sh`, phase 2's `matched_on` column.** A row that matched on
  the value only is almost certainly the table rule, which must survive phase
  3 - the whole experiment is a table still routed to a deleted zone.
- **And phase 3's three outcomes.** All three are worth having, and the third
  is the one `delete.py` part 4 counts.

## What it cannot show

- **The precondition and the force flag themselves.** They are reached only
  through the job, and this book names no call for it. Part 3 is an enumeration
  of the four states and a reading of one sentence, not a test of the code.
- **Which reading of the force flag ships.** The file says which one is
  consistent with the chapter's own warning; the answer decides whether a
  routing rule can be left naming a zone that is gone, and it is a question for
  the author.
- **Part 4 has no time in it.** It counts how divided the maps are at each
  point of a rolling restart and says nothing about how long a cluster spends
  there, because "until the next restart" is not a duration.
- **The disagreement count is ordered node pairs**, which measures how divided
  the cluster is and not how much damage follows. A pair that disagrees about a
  table nobody is writing costs nothing.
- **The create side is reasoned about, not modelled.** What the job waits for,
  how long, and what it does on timeout is not published - and a linked cluster
  reached by a relay makes the wait a question about two clusters, which is
  chapter 26's subject.
- **`drop-zone.sh` reads a resolved value, not a map.** That is the closest
  thing to reading the map this book documents, and a resolved value is
  downstream of the map: two nodes could resolve the same value from different
  maps. `ex/p1/20-map-from-rows` is the same gap from the other side.
- **Nor are phase 3's three outcomes provably the only three.** A node that
  rebuilt its map from rows that had not all arrived would print something the
  script would read as one of them.
- **Nothing is timed.** Neither the refusal nor the rebuild has a cost here.

## Source

The zone delete as a job, the runtime gap with the key-only delete and the map
kept until restart, the fix that rebuilds from the rows on any configuration
delete, the precondition naming the nodes and the tables, the narrow force flag,
the warning about a zone deleted under a live table, and the create job that
waits until every member and every linked cluster reports the zone are chapter
20's. The read-time resolution to a default is chapter 16's. The roster's own
rebuild on a node-row delete is chapter 13's. The single-holder floor the wrong
order walks past is chapter 19's. The four-zone fixture, the order argument, the
one-reachable-state finding for the force flag, the rolling-restart curve and
the create-against-delete asymmetry are this file's and are **derived**.
