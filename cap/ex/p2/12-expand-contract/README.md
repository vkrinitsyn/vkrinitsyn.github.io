# 12-expand-contract - three rolls, and the middle one has no SQL file

**Class: Illustrative** - `three-rolls.sh` needs a cluster. **It was not run
for this book**, because the authoring machine has no PostgreSQL, no container
runtime and no cluster, so **no output is shown in this directory at all**. Its
run instructions are intact, so running it is a matter of having the lab rather
than of writing anything new. Every claim below carries its status, and the one
question this directory cannot answer is marked as a question rather than
answered.
**Requires:** a three-or-more-node lab, `psql` on the node you run it from,
`NODES` (every node, the leader first) and `YX_DB` in the environment, and
`public.ec_orders` registered as a synced table between the script's two
halves. It creates one table and drops it at the end; it changes no
configuration row and restarts nothing.

**Chapter:** 2.12, *Why schema is the hard part of high availability*
**Supports:** the section *Expand and contract is three rolls, and a rename is
never a rename* - the three steps, the contract step having to be a versioned
script for two separate reasons, the gate holding the table until the drop has
rolled everywhere, and the replication defect a contract step once exposed on
every node at once. Also *Two categories are safe, and the third breaks both
halves at once*, for why a rename is not an option.

## What it shows

One column replaced by another, across a cluster, in three rolls - and the
observation that **only two of the three are migrations**.

| roll | file here | what it is | category |
|---|---|---|---|
| 1 | `V1_0__expand.sql` | add `courier_ref` alongside `courier` | (1), backward compatible |
| 2 | *none* | deploy code that writes both, reads new with a fallback to old, and backfills | (2), schema-adaptive - and deployed **before** the migration it adapts to |
| 3 | `V2_0__contract.sql` | drop `courier`, once nothing reads it | (1) by then, because the column is genuinely unused |

**Shipped** as the documented way out, `yt-cluster/sge_worker.md` section 6. The
two categories and the list of what breaks are the same section, and the chapter
carries both lists at length.

A rename is this, with a copy in the middle. It is never a rename, and the
cluster-specific reason is in the chapter: `alter table ... rename column`
breaks the nodes that have not migrated *and equally* the ones that have - the
unmigrated because the structure they are asked about no longer exists, the
migrated because their writes now name something their peers refuse. Both
halves are wrong at once, so no deployment order rescues it.

### The contract step cannot be a declarative schema, and that is a property

Two reasons, both **shipped**:

- **SchemaGuard's YAML only adds and amends.** Under the cluster's
  `sg_migration` options a missing column is added, an existing one is left
  alone except for a size extension or a compatible promotion, and a NOT NULL
  the YAML does not have is dropped. There is no key in the format that drops a
  column, so deleting `courier` from `S1_1__orders.yaml` drops nothing - the
  column stops being declared and the node keeps it. `sge_worker.md` section 2
  and section 6.
- **The schema gate holds a column one node still has out of comparison until
  the drop has rolled everywhere.** `sge_worker.md` section 6 says so in that
  sentence, and it is the gate working as intended rather than something to
  route around. `ex/p2/12-gate/` is that half.

So the contract step is always an explicit `V...sql`. `S1_1__orders.yaml` here
is the declared schema *after* the expand, kept so a reader can see that the
drop is not expressible in it; its format is SchemaGuard's own, as
`sge/examples/sql-and-yaml/S1_0__schema.yaml` writes it.

### The defect a contract step exposed, and why three statements are checked

A table that has had a column dropped keeps it in its descriptor -
`pg_attribute.attisdropped`, the name rewritten as
`........pg.dropped.N........`. The replication trigger used to send that name,
every member's `INSERT` named it, and the statement **failed with a syntax
error on every node, for good**. Fixed in `yt_cluster.c`, deb 1.18.84.
**Shipped** fix, and the source for both the defect and the fix is the comment
in `yt-cluster-lite/tests/topology/32_schema_change.sh` at its contract step.

The shape of the defect is why the script checks three statements rather than
one: `UPDATE` and `DELETE` send only the changed and key columns, while
`INSERT` names every column, so the three failed differently. **Tested** -
`32_schema_change.sh` S8 asserts all three after the drop, each from a
different origin, and then asserts the leader holds all three results. This
example's last block is that check, and it is the most valuable thing in the
directory: a contract step that works on a single database can still be the
statement that breaks every node of a cluster at once.

### The schema compare, and what it is wider than

`schema.sql` is `32_schema_change.sh`'s own `SCHEMA_SQL` with the table name
changed: every column with its type, nullability, default and position, the
constraints, and the indexes with their names - what an application and
`to_jsonb(t.*)` see. Triggers are deliberately out of it, because the cluster's
sync triggers are installed per node when a table is registered and differ
legitimately.

That is **wider than the live gate**, which keeps column names, types and the
primary key only. So this script can see a drift the gate would not report, and
the reader should keep the two apart: a clean digest comparison is a stronger
statement than a clear gate.

### The step with no file, and the one open question in this directory

Roll 2 is code, not SQL, and it has three parts in a fixed order: deploy the
adaptive code, let it write both columns, backfill the old values into the new
column. The chapter's phrasing is "deploy code that writes both and reads new
with a fallback to old and backfills".

**What this directory does not answer: what a bulk data `UPDATE` inside a
per-node migration script does on a cluster.** A write to a synced table
replicates, and a migration script runs once per node, so a backfill written as
a `V` script would be applied by every node in turn and replicate from each.
Whether that is idempotent in practice, whether it is refused, or whether it
merely wastes the work, is not stated by any source read for this chapter -
`sge_worker.md` says nothing about data migrations, and neither does `rdbm.md`.
So `three-rolls.sh` makes the backfill the application's, through the cluster
write path, a batch at a time, and says in its own output that this is an open
question rather than a settled pattern. **No plausible answer is asserted
here**, which is the same rule as not inventing a transcript.

### The classification is the gate, and nothing records it

Before roll 3 may start, two things must be true: every row has `courier_ref`
set, and no deployed code path reads `courier`. The first is a query. The second
is not, and `sge` says so in those words - whether a column is still read is a
fact about application code, not about the database. **Shipped** statement,
`sge_worker.md` section 6.

Nothing on the plan-review-apply path carries that verdict today, which the
chapter records as a gap: no history row, no plan digest and no config field
records the category a change was declared to be, so a reviewer sees a contract
step that reads like any other statement. A verdict taken from the schema rather
than from the script is **design**, decided 2026-12-01 in `sge/rollout.md` - the
schema a migration leaves diffed against the schema before it, the diff carried
on the roll's row, an incompatible roll refused unless forced - with `sge diff`
and its rule set **shipped** in `sge` 2.6.0, published 2026-12-02.
`ex/p2/08-diff-verdict/` is that verdict, and its tests. The half no diff answers
stays where it was: whether a column is still read is about code.

## How to run it

```sh
export NODES="n1 n2 n3"            # every node, the leader first
export YX_DB=app
sh three-rolls.sh                  # creates ec_orders on every node, stops
# register public.ec_orders as a synced table, then:
REGISTERED=1 sh three-rolls.sh
```

The script stops after creating the table on every node, because registering
one takes an encoded configuration value from the operator tool and this book
never spells one by hand; `yt-cluster-lite/tests/it_init.sql` is the reference for
what a fresh node needs. The second half rolls all three steps by hand, one
`psql` DDL per node, **followers first and the leader last** - the order a real
roll uses, staged the way `32_schema_change.sh` stages it.
`ex/p2/12-roll/` is the worker driving a roll from a row instead.

It drops `ec_orders` on every node at the end, so an interrupted run leaves one
table to drop by hand.

## What to look for when it is run

- **Writes during roll 1 failing from the migrated nodes only.** Either pause
  writes to `ec_orders` for the length of each roll or let the application
  retry; a roll of a table nobody writes to is unaffected. The asymmetry itself
  is `ex/p2/12-mixed-window/`.
- **One digest on every node after each roll.** Three comparisons, not one. A
  single comparison at the end cannot tell a clean sequence from two errors that
  cancelled.
- **`attisdropped` showing the descriptor entry after roll 3.** If it is not
  there, the drop did something other than what this example assumes and
  everything after it needs rereading.
- **All three statement shapes committing, each from a different origin.** This
  is the regression for the defect above, and a failure on `INSERT` alone - or
  on `UPDATE` alone - is a different bug from a failure on all three.
- **`1|updated-after-contract|0` from every node.** The rows, not just the
  statements.
- **The gate clearing between rolls.** It should clear unaided once the last
  node has the change; a table still held is the finding.

## What it cannot show

**Nothing here was run**, so there is no output, no timing and no row count in
this directory that came from a cluster.

**The three rolls are staged by hand.** Each step is one `psql` DDL per node in
the roll's order, not a `yt:roll` row and a worker. That is deliberate - it is
how `32_schema_change.sh` stages the same thing, and it keeps this script to
`psql` - but it means the directory demonstrates the *shape* of expand and
contract and not the worker's behaviour across it. The halt, the set-back and
the refusal of a second roll are `ex/p2/12-roll/`.

**It does not exercise an incompatible migration.** The third category - the
change that is neither compatible nor adaptive - breaks both halves of the
cluster at once, and there is no safe way to stage it on a lab you care about.
The chapter argues it; nothing here runs it.

**It does not settle the backfill question**, which is stated above as a
question and left open on purpose.

**And its evidence runs by hand.** `32_schema_change.sh`, which asserts the
contract step's three statement shapes and compares every node's schema before
and after, is **held out of the nightly group run** on the owner's call since
2026-10-12, until a TCP-attached spare node stops missing rows committed during
a roll - its own row-comparison assertions, on that node. It is run by hand
meanwhile. So the rule this directory illustrates is asserted by a check that
does not gate a build today. That node is in the roster and a full member,
outside the quorum, and can never be the PostgreSQL main, so the missing rows
threaten no promotion; they are still missing rows on a copy.

## Source

`yt-cluster/sge_worker.md` section 6 - the two categories, the list of what
breaks, the three steps of expand and contract, the contract step having to be a
versioned script, and the gate holding a column until the drop has rolled;
section 2 for SchemaGuard's options on a cluster and what the defaults amend.
`yt-cluster-lite/tests/topology/32_schema_change.sh` - its `SCHEMA_SQL` is
`schema.sql` here, its contract-step comment is the source for the dropped-column
defect and the `yt_cluster.c` deb 1.18.84 fix, and its S8 asserts the three
statement shapes; `topology/run_a.sh` lines 145 to 147 for the hold of
2026-10-12, and `topology/env.sh` for the TCP-attached spare's membership.
`sge/examples/sql-and-yaml/S1_0__schema.yaml` for the YAML format.
`sge/rollout.md`, the decisions of 2026-12-01 and its closing section *Built in
sge (2.6.0, 2026-12-01, published 2026-12-02)*, for the compatibility verdict
from a schema diff. `yt-cluster-lite/tests/it_init.sql` for what a fresh node needs.
`ex/p2/08-diff-verdict/`, `ex/p2/12-gate/`, `ex/p2/12-mixed-window/` and
`ex/p2/12-roll/` are the four this one leans on, and `ex/README.md` defines the
classes.
