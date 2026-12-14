# 11-write-asymmetry - one column, two directions, two outcomes

**Class: Simulated** - `window.py` is a self-contained enumeration, no
database, no cluster, no network, standard library only, run on the authoring
machine, and every figure below is its real output. `asymmetry.sh` needs a
cluster, **was not run**, and shows no output anywhere in this directory.
`window.py` models the rule as the sources state it in one sentence, so it is
evidence about that rule's consequences and never about the product's code, and
nothing in it is a measurement.
**Requires:** Python 3 for `window.py`, and nothing else - no arguments, no
files, no network. For `asymmetry.sh`: a three-node lab - three PostgreSQL 18
instances with the cluster extension installed and the service running,
reachable from one another, `max_prepared_transactions` raised. `psql` on the
host that runs it, reaching every node; `NODE1`, `NODE2`, `NODE3` and `CFG` in
the environment, `CFG` being the encoded table configuration from the operator
tool, because this book prints no encoded value. A user who may create and drop
a table, create a trigger on every node, and write a configuration row.

**Chapter:** 2.11, *Backward compatibility: the rule that matters*
**Supports:** the section *Backward compatible is about reading; replication is
stricter* - that a member never drops a column it does not have, that the
asymmetry between the two directions is the whole of the mixed window's
behaviour, that a failed write leaves nothing behind, that nothing fails once
every node has the change, and that the designed relaxation turns on the value
rather than on the origin.

## What it shows

### The four cases, and only three of them can arise

```text
origin                 the statement      strict     relaxed (design)
has migrated           leaves city_id out REFUSED    commits
has migrated           sets city_id       REFUSED    REFUSED
has not migrated       leaves city_id out commits    commits
has not migrated       sets city_id       cannot arise: no such column there
```

**The striking row is the first.** Under the shipped rule it makes no
difference whether the write sets the new column: a migrated origin fails
either way, because the statement *names* the column whatever value it carries.
That is what "a member never drops a column it does not have" means -
**shipped**, decided 2026-10-12, strict - and it is why a nullable column the
application never sets is not a safe thing to add under traffic. Backward
compatible is about reading. This is not about reading.

**The third row is the other half, and the pair is the example.** A write
originating on a node that has not migrated names only columns every member
has, so it commits, and it reaches the migrated nodes too, where the column's
`DEFAULT` fills. Neither outcome has anything to do with the application's
code, so no deploy order moves either of them - which is the one place in this
chapter where the deploy-order argument has no purchase at all.

**The fourth column is design and nothing is built.** `sge/rollout.md` item 7,
decided 2026-12-01: a member that has not migrated would drop the columns the
roll's diff names as new, but only while the row holds the column's default or
NULL, and a write setting anything else stays refused until the roll ends.
Expand, then use. The model puts it beside the shipped rule to show what it
changes and what it does not: it turns on the *value*, not on the origin, so
row 2 is refused under both.

### The window, step by step

```text
a party of 6, one node migrated at a time:
  migrated   origins ok   failing   under the relaxation
  0 of 6     6 of 6       0%        6 of 6 ok
  1 of 6     5 of 6       17%       6 of 6 ok
  2 of 6     4 of 6       33%       6 of 6 ok
  3 of 6     3 of 6       50%       6 of 6 ok
  4 of 6     2 of 6       67%       6 of 6 ok
  5 of 6     1 of 6       83%       6 of 6 ok
  6 of 6     6 of 6       0%        6 of 6 ok
```

The first and last rows are the two moments nothing fails. In between, exactly
the nodes that have migrated are the nodes that cannot write, so the share of
origins that fail climbs to five of six just before the roll finishes and then
drops to nothing when the last node lands. "Nothing fails once every node has
the change" is the bottom row, and it is **tested**: the mixed-window script
records the id of every write that failed during a roll and asserts that none
failed after the roll ended.

### The figure that does not improve with size

```text
  party      mean share of origins failing, over the steps inside the window
  3 nodes    50.0%
  4 nodes    50.0%
  6 nodes    50.0%
  12 nodes   50.0%
```

One half, for every party size, and the arithmetic says why: the failing share
at step k is k/n, and the mean of k/n over k = 1 to n-1 is one half whatever n
is. **Derived**, under two assumptions no source supplies - that writes are
spread evenly over the nodes that could originate them, and that each step of a
roll lasts as long as the others.

Read it for what it is. It is a share *of origins*, not of writes, not a rate,
and not a measurement of anything: the chapter lists the real magnitude - how
many writes fail across a mixed window, for how long - among what has to be
verified before publication, and this is not it. What the model does settle is
the direction of the intuition. A bigger cluster does not dilute this.

### The retry that never succeeds

```text
  migrated retry on the same origin   retry on any origin
  1 of 6   never, until the roll ends 1.2 attempts expected
  3 of 6   never, until the roll ends 2.0 attempts expected
  5 of 6   never, until the roll ends 6.0 attempts expected
```

The two moves the subsystem names for the length of a roll are to pause writes
to the table being changed, or to let the application retry. The model splits
the second one in half, and the halves are not alike: **a write that retries on
the connection it already holds retries on the node that refused it**, and that
node goes on refusing until every member has the column. A retry has to reach
another node to have a chance at all, and with five of six migrated it needs
six attempts across random origins to expect one success. **Derived**, by the
same two assumptions; no source describes a retry loop against this failure,
and the failure arrives as outcome text rather than as a SQL state, so there is
no code for one to branch on.

The output ends with five self-checks, which is how the program says the tables
above are the rule's consequences rather than a transcription of it:

```text
  ok   a migrated origin is refused even leaving the new column alone
  ok   an un-migrated origin commits in the same window
  ok   nothing fails before the roll starts or after it ends
  ok   the relaxation turns on the value, not on the origin
  ok   the mean failing share is one half for every party size
```

## How to run it

The half that was run:

```sh
python3 window.py
```

No arguments, no files, no network. A `FAIL` line in part 5 would mean the rule
as encoded no longer has the consequence the chapter claims.

The half that was not:

```sh
export NODE1=... NODE2=... NODE3=...     # NODE2 gets the column first
export CFG=...                           # the encoded table configuration
sh asymmetry.sh
```

`asymmetry.sh` creates its own table, registers it for synchronisation - a
trigger on every node, because that is DDL, and one configuration row written
through the cluster, because the configuration table is itself synchronised -
adds the column on `NODE2` alone, writes from each side, then finishes the roll
and retries the write that failed. It drops its table at the end. If it is
interrupted between phase 2 and phase 5 the table is left with the column on
some nodes and not others; the table is the script's own, so dropping it
everywhere is the way out.

## What to look for when `asymmetry.sh` is run

- **Phase 3 failing, and the exact text of the failure.** The chapter cites
  `party short` and `no response from any nodes`. Whether a run produces one of
  those, or something else, and whether it carries a SQL state at all, is the
  single most useful thing this script would settle: the chapter says there is
  no code to branch on, and that is the claim a run confirms or refutes.
- **Phase 3 failing on an `INSERT` that does not set the column.** If the
  refusal depends on the value, the strict rule is no longer strict and the
  designed relaxation has arrived early.
- **Phase 4 committing, and the row reaching `NODE2`.** With no `DEFAULT` on
  the column the migrated node should hold NULL for it; with a `DEFAULT` it
  should hold that. Both are the `DEFAULT` filling.
- **Phase 5's first count being zero on every node.** The failed write must
  have left nothing behind anywhere. A row on one node is divergence that
  reading the error alone would never have shown, and it is **tested** in the
  mixed-window script by exactly this check.
- **Phase 5's retry committing once the column is everywhere**, with the
  column now set. That is the end of the window, and the second half of what
  the script exists to show.
- **Either half alone passing.** A run where phase 3 refuses and phase 4 also
  fails is not this rule; it is a broken party. The pair is the finding.

## What it cannot show

- **How long a window lasts, or how many writes actually fail in one.** No
  source gives the length of a mixed window on a cluster of a stated size, nor
  the count or rate of failed writes across one. `window.py` enumerates
  *origins*, which is a different quantity, and says so in its own output.
- **The refusal's text.** It is cited from the subsystem's own prose, never
  produced here. No transcript of a refusal exists anywhere in this directory,
  and `window.py` prints the word `REFUSED` of its own model, not of a cluster.
- **That a failed write leaves nothing behind.** That is a product guarantee
  and a model cannot evidence it. It is **tested** by
  `yt-cluster-lite/tests/topology/32_schema_change.sh`, whose `failed_cleanly`
  collects the id of every write that failed during the roll and asserts no
  node holds a row for any of them - but that script is **held out of the
  automated group run** on the owner's call of 2026-10-12, until a TCP-attached
  spare node stops missing rows committed during a roll, and is run by hand on
  a running fixture meanwhile. So the honest status is tested by hand.
- **Three rows of the companion table.** `ex/p2/11-classify/` part 3 marks as
  `no source` what a write from a migrated node does when the change was an
  added *table*, a *widened* column, or a function. This model does not reach
  them either: it has one new column in it.
- **The schema gate.** It is easily mistaken for protection here and is not:
  it stops the comparison of a table whose nodes disagree, not the writes to
  it. Its mechanics are chapter 14's, and
  `yt-cluster-lite/tests/topology/32_schema_change.sh` S3 and S5 are the gate
  reporting the window and clearing.
- **Anything about a table nobody writes to.** A roll of one is unaffected, and
  this directory is entirely about the case where that is untrue.
- **A cluster-side way to quiesce one table.** There is none. The author's own
  practice adds a read-only maintenance mode entered without closing the
  application or its connections, which is a **design position** worked on a
  single database and is not a feature of the cluster.

## Source

`yt-cluster/sge_worker.md` section 6, *Writes to the changing table, while it
rolls*, for the sentence `window.py` models: the row carrying every column of
the node it was written on, the member never dropping a column it does not
have, the decision of 2026-10-12, the refusal's two texts, the un-migrated
origin committing and reaching the migrated nodes with the `DEFAULT` filling,
the two things that hold, and the operator's two moves. Section 1 for DDL not
travelling the replication path, which is why `asymmetry.sh` runs its `ALTER`
on one node and its triggers on all of them.

`sge/rollout.md`, *Today*, for the same rule in the change request's own words,
and item 7 of *Decided*, 2026-12-01, for the designed relaxation: a member
dropping a new column only while the row holds its default or NULL, a write
setting anything else refused until the roll ends, expand then use. Nothing of
it is built.

`yt-cluster-lite/tests/release-notes/1.18.86.md`, published 2026-10-13, *Changed*,
for the decision as the release states it - writes to a table whose columns
differ keep failing until the nodes agree, and column drops go through explicit
scripts. `yt-cluster-lite/tests/topology/32_schema_change.sh` for the assertions this
directory's script is a reduction of: its header states the write rule in full,
S2 covers writes from both sides of the window and `failed_cleanly` the two
things that hold; `topology/run_a.sh` for the hold of 2026-10-12 and the
by-hand instruction; `topology/env.sh` for what registering a table consists of
- the row trigger on every node and the configuration row - and
`yt-cluster-lite/tests/it_init.sql` for the rows a fresh node needs.

Chapter 2.11 for the argument, chapter 2.13 for the roll's order and its
all-at-once mode, chapter 2.14 for the schema gate.
`ex/p2/11-classify/` part 3 for the same rule over eleven changes instead of
one, `ex/p2/11-three-rolls/` for the roll these writes happen during, and
`ex/p1/01-cap-partition/` for the convention that an encoded configuration
value is passed in and never printed in this book.
