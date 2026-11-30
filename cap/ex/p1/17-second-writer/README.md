# 17-second-writer - the assumption nothing enforces, and three ways to keep it

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `detect.sql` runs on **any PostgreSQL** - the pattern and the
constraint need no cluster, though only a cluster makes them interesting.
`audit.sql` needs a cluster node. `two-writers.sh` needs two or more nodes and
two encoded levels from the operator tool in `CFG_ZERO` and `CFG_ONE_SC`.
Hosts come from `NODES` in the environment.

**Chapter:** 1.17, *Choosing a level per table*
**Supports:** §Six questions, in this order, question 3 - "this is a question
about the application's routing, not about the data, and it is the one most
schemas get wrong by not asking" - and §What to do when the answer changes,
whose first case is **a second writer appears**, called "the most dangerous
change in this chapter".

## What it shows

The chapter's own remedy for question 3 is a comment in the schema and a line
in the runbook, because "nothing in the database enforces it". A comment and a
runbook line are what you write when the database cannot help. This directory
is the argument that it can, in three steps of increasing commitment, plus the
failure they are protecting against.

**`detect.sql` - record, detect, refuse.**

1. **Record.** Two `inet` columns: `first_by`, set by a default on insert and
   never touched again, and `last_by`, set explicitly on every write. Both are
   evaluated *at the origin*, which is why this works at all -
   `ex/p1/14-value-not-delta` is where that is established, and the pattern is
   useless if the row image is not what ships.
2. **Detect.** One query. A row where the inserting node and the last writing
   node differ is a row question 3 was answered wrongly about, and the answer
   changed without anyone editing a configuration. The chapter says the symptom
   is "rows blocked for manual resolution later, under load, with no obvious
   cause". This is the obvious cause, available before the load.
3. **Refuse.** `check (first_by = last_by)`. The second writer now gets
   `23514` at the origin, locally, at the moment the routing changes, naming
   the table. That is the error the chapter says does not exist.

And then what step 3 costs, because it is not a free safety net: **a row
becomes unwritable** when its client legitimately moves, and the constraint
cannot tell a misconfiguration from a failover - so every table taking it needs
a documented reset, which for `sessions` is a `delete` and for a table whose
row cannot be discarded means this is the wrong tool. It **costs two columns**
on the table the chapter describes as rewritten on nearly every request. It
**does not catch the first write** - two nodes inserting the same key
concurrently both satisfy the check - and it is **a local check on a global
property**, since an application behind a proxy that changed address has not
changed sources. The summary the file lands on: step 2 on every `nodes` count 0
table, step 3 on the ones whose rows can be discarded.

**`audit.sql` - the runbook line, computed.** A line in a runbook is a memory,
and a memory of which tables sit at `nodes` count 0 is right when it is written
and wrong six months later. The file produces the list: every table with a
module A configuration row and its effective level, then the subset whose level
is count 0 - the population whose correctness rests on an application property
- with a column saying whether `detect.sql`'s pattern is present on each. It
also flags the two things to read before the levels: a configuration row for a
table that is not here, and a table that is here with nothing in effect.

**`two-writers.sh` - the failure itself, in four phases.** One writer, then two
at once, then whether the row is blocked, then the fix. Phases 1 and 2 run the
**same statement at the same level** and differ only in how many nodes ran it,
which is question 3 made concrete: the answer is a property of routing, not of
the data, the schema or the configuration - and the configuration cannot tell.

Phase 2's most important output is **the absence of an error**. Both clients
were told their write succeeded. Nothing was wrong at the moment the change was
made, which is why the chapter calls it the most dangerous change in it.

## How to run it

```sh
psql -f detect.sql                 # any PostgreSQL

psql -f audit.sql                  # a cluster node

export NODES="host-a host-b"
export PGDATABASE=... PGUSER=...
export CFG_ZERO=... CFG_ONE_SC=...
./two-writers.sh
```

## What to look for

- **In `detect.sql`, that the single-machine run makes the columns look
  pointless.** `first_by = last_by` on one node always. The file says to run
  the same upsert from a second node, and that is the whole demonstration.
- **The `23514` in step 3.** It is an ordinary check violation, which is the
  point: the mechanism is PostgreSQL's, not the cluster's, and it works because
  the row image carries the origin's address to every node.
- **In `audit.sql`, the field-name pattern match is the weakest part**, and the
  file says so where it matters: an empty result from a wrong pattern looks
  exactly like an empty result from a well-configured cluster. Check one table
  by hand against the first query before believing the second.
- **In `two-writers.sh` phase 2, that neither client gets an error.** At this
  level the origin is the whole party, so both commits succeed locally and the
  problem moves into the cluster rather than into either application.
- **Phase 3's three outcomes, all informative.** It succeeds - the subterms
  differed and the higher one won, which is the likely case and is why this
  level is survivable rather than fatal. `55000` - the row is blocked, and
  `ex/p1/16-every-refusal/classify.py` is the handler, with a backoff of a
  minute rather than 5 ms. Or it succeeds and the nodes still disagree - the
  two writes took the same term *and* subterm, which chapter 16 says is
  resolved by hand, and that is the outcome that leaves work behind.
- **Phase 4 is a level, not a cleverness**, and it costs what
  `ex/p1/17-the-fourth-row` brackets: 12.9 to 18.3 ms against 2.577 on the lab
  those figures come from. For a table rewritten on nearly every request that
  is a large bill, which is why the chapter's alternative - guarantee the
  routing - is the one to try first. This directory exists to make the cost of
  *not* guaranteeing it visible, so the bill has something to be compared with.

## What it cannot show

- **No output is included.** The authoring machine has no cluster, no
  PostgreSQL and no container runtime, so nothing here was run for the book -
  including `detect.sql`, which needs only a PostgreSQL.
- **`two-writers.sh` deliberately creates the state the level says not to
  create**, and the file says so before the phase that does it. On this level
  that is recoverable by design, since the subterm picks a winner; the one
  outcome that is not is an exact term-and-subterm tie. Use a cluster whose
  `sessions` table you are willing to truncate.
- **It cannot force the tie.** Two writes landing on the same term *and*
  subterm is the case that needs an operator, and arranging it would mean
  controlling subterm issue, which nothing in this book's documented surface
  exposes. The script names the symptom instead.
- **Step 3's constraint is a proposal, not the project's design.** Nothing in
  the system suggests it and nothing in the book measures it. What recommends
  it is that it turns a silent assumption into an error, and what argues
  against it is the four costs listed in the file. A reader should decide
  rather than copy.
- **`audit.sql` cannot distinguish a stale configuration row from a correct
  one for a table in another database**, which `db_source` allows. It says so
  rather than reporting the first as a problem.
- **The detector catches a change of writer over time, not two writers at
  once.** That is the condition the chapter warns about - a pool reconfigured,
  a background job added - so it is timely for the realistic case and blind to
  the simultaneous one, which is what phase 2 is for.
- It says nothing about how to *guarantee* routing, which is the chapter's
  preferred answer and is an application-architecture question rather than a
  database one.

## Source

§Six questions, in this order and §What to do when the answer changes are the
chapter's own, including question 3's framing, "the most dangerous change in
this chapter", the symptom arriving later as blocked rows, and the remedy of a
schema comment and a runbook line. Chapter 16's §Combinations the system now
refuses is where `nodes=0` with more than one writer is set out - the higher
subterm from its own source winning, the row blocked until the copies agree,
and an exact tie resolved by hand. The row image carrying origin-evaluated
expressions is chapter 14's and `ex/p1/14-value-not-delta`'s. `55000`'s
handling is `ex/p1/16-every-refusal`'s and the cost of count 1 is
`ex/p1/17-the-fourth-row`'s bracket. `inet_server_addr()`, `23514` and check
constraints are documented PostgreSQL. The three-step pattern, the
`single_source` constraint, the audit queries and the four phases are written
for the book and are **derived** rather than measured.
