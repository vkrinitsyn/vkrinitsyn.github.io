# 11-three-rolls - expand, deploy, contract, and the two places it stops

**Class: Illustrative** - `roll.sh`, `compare.sh` and `history.sql` need a
multi-node cluster. **They were not run for this book**, and no output of any
of them is shown anywhere below. The authoring machine has no cluster, no
container runtime and no local PostgreSQL. The nearest thing that *is* run
anywhere is `sge/e2e/run.sh` steps Y1 and Y2, which roll three schema versions
across a real three-node cluster in CI and then assert every node's snapshot is
the same text - but that run has no contract step in it, so it is cited below
as evidence for the roll and not for this sequence.
**Requires:** a three-node lab or larger - three or more PostgreSQL 18
instances with the cluster extension installed and the service running,
reachable from one another, `max_prepared_transactions` raised. `psql` on the
host that runs the scripts, reaching every node; `NODE1`, `NODE2` and `NODE3`
in the environment, with `NODE1` the origin. The nodes must be able to read
`expand/` and `contract/` as module `M`'s script source, because each node runs
an ordinary `sge` deploy on its own database. For `compare.sh` phase 2, a
`pg_dump` of the server's major or newer on every node. Phase 2 of `roll.sh`
needs an application release, which no script here can supply.

**Chapter:** 2.11, *Backward compatibility: the rule that matters*
**Supports:** the section *Expand and contract: three rolls, and a contract
step that is a script* - that the way out of the five shapes is three
individually safe rolls, that the contract step is always an explicit versioned
script and never a declaration, and that the second roll has to be finished
rather than merely started.

## What it shows

One column moved from `app.orders.city varchar(50)` to
`app.orders.city_id int8`, in three rolls, and **the script stops twice on
purpose.** The two stops are the example.

| phase | what it is | who can do it |
|---|---|---|
| 1 expand | a roll to 1.1: `expand/S1_1__orders.yaml` | `roll.sh` |
| 2 deploy | **not a roll**: the application's release, and the backfill | nobody here |
| 3 contract | a roll to 1.3: `contract/V1_3__orders_drop_city.sql` | `roll.sh contract` |

A script that ran all three in one go would misrepresent the sequence. What
makes the third roll compatible is that nothing reads the column any more, and
that is a fact about deployed code: it is not in the history table, not in a
snapshot, not in a plan, and not knowable from any node. `roll.sh` therefore
requires a second invocation with the word `contract`, and prints the sentence
whoever types it is asserting.

**The expand step is a declaration and adds nothing it was not asked for.**
`expand/S1_1__orders.yaml` is the whole 1.1 schema, not a delta, and against
the 1.0 schema the only statements it generates are `ALTER TABLE app.orders ADD
COLUMN city_id int8` and `CREATE TABLE app.cities`. `city` is restated exactly
as 1.0 has it, so nothing touches it: the column the third roll drops is left
alone by the first. That a column the file restates unchanged produces no
statement, and that a column the file does not mention is left as it is, are
both **shipped** - `ex/p2/04-absent-means-unchanged/` is that behaviour, and it
is the reason deleting the `city` block from the YAML would not drop anything.

**The contract step is a `V` script, and both reasons are properties of the
tool.** The declarative half only adds and amends: nothing in a declaration
drops a column, a constraint or `sql` added to an existing declaration produces
no `ALTER TABLE`, and a foreign key is expressible only as SQL. All **shipped**,
`sge/README.md`'s deploy-by-definition restriction notice and
`yt-cluster/sge_worker.md` section 6, which says the contract step is *always*
an explicit `sge` script, never a YAML schema. The second reason is the
record: a `V` script is applied once, by version, with its checksum stored, so
there is one history row per node saying this exact text ran there. `history.sql`
section 2 reads both rows side by side, and the asymmetry is the point - the
declaration's row does not say what ran, the script's row does.

**And the drop is the roll whose result is worth checking four ways.**
`compare.sh` does a `yt:snapshot` check row, then a `yt:dump` check row, then
reads the columns off each node directly, and then writes to the table from
three different origins. The fourth phase is there because of the defect the
chapter tells: a dropped column stays in PostgreSQL's tuple descriptor, marked
as dropped and renamed to a placeholder of dots, and the extension's trigger
built its column list from that descriptor and sent the dropped column along
with the live ones, so every member's statement named it and failed with a
syntax error at the dots. After one `ALTER TABLE ... DROP COLUMN`, no write to
that table committed anywhere. **Shipped** and fixed, published 2026-10-13,
`yt-cluster-lite/ytpgc/src/yt_cluster.c`, whose comment records the failure mode
in those words. Three statement kinds are written and not one, because they
build their column lists differently: an `INSERT` names every live column,
while an `UPDATE` and a `DELETE` send only the changed and key columns. The
`INSERT` is where the defect showed.

**One foreign key is deliberately absent**, and the reason belongs to this
chapter rather than to chapter 05. A foreign key from `city_id` to `cities` is
expressible only as SQL, so it cannot be in the `S` file - and by the rollout
verdict's rules a foreign key *given to a column that was there before* is not
a compatible change (**shipped**, `sge/rollout.md`). So if `city_id` is ever to
have one it goes in the same roll that creates the column, or in no roll at
all. The three-roll sequence does not make every change reachable; it makes one
shape of change reachable.

## How to run it

```sh
export NODE1=... NODE2=... NODE3=...     # NODE1 is the origin
export DB=app                            # optional, this is the default

sh roll.sh                                # phase 0, phase 1, then it stops
# ... the application's release and the backfill happen here ...
sh roll.sh contract                       # phase 3
sh compare.sh                             # the four checks after the drop

psql -X -h "$NODE1" -d app -f history.sql # once per node
psql -X -h "$NODE2" -d app -f history.sql
psql -X -h "$NODE3" -d app -f history.sql
```

`roll.sh` starts each roll the way the subsystem documents: one row in the
history table on the origin,

```sql
insert into public.sge_history (source, source_type, version, msg)
values ('roll', 'Y', '1.1', 'yt:roll') returning id;
```

and then polls that row until it leaves `yt:roll`. A trigger wakes the node's
service once the row is committed, and each node also looks at its rows every
5 s, so the trigger only saves time. A roll has no deadline of its own, so the
`WAIT` in `roll.sh` is this script's patience and not the cluster's.
`history.sql` is run once per node because each node's history holds that
node's part only.

## What to look for when it is run

- **`yt_info('E')`'s `sge` row reading `idle` on every node before phase 1**,
  and no `yt:failed` row anywhere. The worker refuses to start a roll while one
  is in progress, halted or abandoned, and so does `roll.sh` phase 0.
- **Phase 1 reaching `yt:done` on the operator's row and on a row of each
  node's own.** The per-node row names the node in `target`; the operator's row
  has an empty one.
- **The order in the worker's log: the origin first, the leader last.** A
  leader taking DDL locks is the node whose stall is most expensive, and by the
  time the leader is reached the change has been proven on every follower.
- **Writes to `app.orders` failing during phase 1, from the nodes that have
  already migrated, and committing from the ones that have not.** That is not a
  defect of the expand step; it is the write rule, and
  `ex/p2/11-write-asymmetry/` is it at its smallest.
- **`compare.sh` phase 1 and phase 2 each coming back as one group.** One group
  in `_check_groups` means every node produced the same text. Two or more
  groups, and the diff between their bodies is the finding - a dump sees an
  index, a constraint, a trigger, a function, a view, a grant or a policy that a
  snapshot does not.
- **No `city ` in any node's column list, and `city_id` in all of them.** A
  node whose list still has `city` is a node the contract roll did not reach,
  whatever its rows say.
- **The schema gate clear on every node after phase 3.** While the drop was
  rolling, a node that had already dropped the column reported the table as a
  schema difference and named the column. A node still reporting one is the
  signal the roll is not finished.
- **All three writes of phase 4 committing, from three different origins, and
  the three row counts agreeing.** If the `INSERT` fails and the `UPDATE` and
  `DELETE` succeed, the extension on those nodes is older than the fix of
  2026-10-13, and that is the single most valuable thing anybody could find
  here.

## What it cannot show

- **Phase 2, which is half the sequence.** The application's release is not a
  database operation and leaves no row in the history table. More to the point,
  the backfill inside it has **no source**: how to backfill a new column at
  size on a running cluster - in what batches, under which level, with what
  effect on the party commits going on beside it - is described nowhere in the
  material this book is written from, and no chapter of this part owns it.
  `roll.sh` prints what has to be true and exits rather than inventing one.
- **That the third roll is safe.** Nothing here can check it. The verdict is
  not on the plan path either: compatibility is left to the reviewer and a
  contract step reads like any other statement, a recorded gap
  (`sge_worker.md` section 12, gap 7) that is **not built**. Marking the
  statements that are not backward compatible in the plan digest is listed as
  later work.
- **How long the window lasts, or how many writes fail inside it.** No source
  gives the length of a mixed window on a cluster of a stated size, nor the
  count or rate of failed writes across one, and nothing here measures either.
  Both are on the chapter's list to verify before publication.
- **A rename.** A rename is this sequence plus a copy in the middle, and the
  copy is phase 2's business, so the same gap swallows it. What this directory
  shows is that it is never a rename: there is no roll in which the column has
  one name on one node and another on another.
- **Any of this gated by a build.** The public test of this chapter's subject,
  `yt-cluster-lite/tests/topology/32_schema_change.sh`, does run the expand roll
  under writes, the gate reporting and clearing, a second roll, and the
  contract step - but it is **held out of the automated group run** on the
  owner's call of 2026-10-12, until a TCP-attached spare node stops missing
  rows committed during a roll, and is run by hand on a running fixture
  meanwhile. So the strongest honest status for the sequence is tested by hand,
  not gated.
- **The write path's own version.** Phase 4 checks that the extension on these
  nodes carries the fix; it does not establish which version they are on.
  `select yt_info(...)` and the package version do that, and chapter 17 is the
  ledger of what a public check verifies.

## Source

`yt-cluster/sge_worker.md` section 6, *Expand / contract*, for the three steps
and for the contract step being always an explicit `V` script and never a YAML
schema, with the two reasons - the declarative half never drops a column, and
the schema gate holds the column out of comparison until the drop has rolled
everywhere. Section 5 for starting a roll with one history row, for the trigger
and the 5 s poll, for the order that puts the origin first and the leader last,
and for the failure that halts the roll. Section 7 for `yt_info('E')`'s `sge`
row, for the `yt:` message table `history.sql` reads against, and for the
`yt:snapshot` and `yt:dump` check rows and their `_check_groups` view, including
what each kind can and cannot see. Section 9 for the classification stated
before a roll starts. Section 12, gap 7, for nothing on the plan path carrying
the verdict, and *Later* for the digest marks that are not built.

`sge/README.md` for the deploy-by-definition restriction notice - an added `sql`
or `constraint` on an existing declaration produces no `ALTER TABLE` - and for
`sge/examples/sql-and-yaml/` as the layout `expand/` and `contract/` follow.
`sge/rollout.md`, *Today*, for the roll as it works now and for a drop being an
explicit `V` script, and its *Built in sge* section for a foreign key given to a
column there before being incompatible.

`yt-cluster-lite/tests/release-notes/1.18.86.md`, published 2026-10-13, *Fixed*, for
the dropped column still counted in the rows the extension sent, and
`yt-cluster-lite/ytpgc/src/yt_cluster.c` for the code and the comment recording
the failure mode, the placeholder name and the attribute-number keying that
keeps every remaining column addressed as it was.
`yt-cluster-lite/tests/topology/32_schema_change.sh` for the same sequence as an
assertion suite, S1 to S9, including its own contract step and the three
statement kinds of phase 4; `topology/run_a.sh` for the hold of 2026-10-12 and
the by-hand instruction. `yt-cluster-lite/tests/it_init.sql` for the configuration
rows a fresh node needs.

`sge/e2e/run.sh` steps Y1 and Y2 with `sge/e2e/compose.yml` and
`sge/.github/workflows/e2e.yml`, for the one schema roll across a real
three-node cluster that does run in CI - three versions applied a node at a
time, every node's history checked and every node's snapshot compared by md5 -
and for the fact that it contains no contract step, which is why this directory
is Illustrative and not Verified.

Chapter 2.11 for the argument, chapter 2.05 for what a declaration will not do,
chapter 2.13 for the roll itself and chapter 2.14 for checking state across
nodes. `ex/p2/04-absent-means-unchanged/` for absence meaning unchanged,
`ex/p2/11-classify/` for why B1 of its table survives only the
application-first order, `ex/p2/11-write-asymmetry/` for the writes during phase
1, and Part 1 chapter 22 for the same three-step shape applied to data rather
than structure.
