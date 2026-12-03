# 05-round-trip - each half undoing the other, and the two edits that stop it

**Class: Illustrative** - not run for the book, and not run anywhere else
either. CI does run a mixed directory now - case E1 of `sge/e2e/run.sh` over
`sge/examples/sql-and-yaml/`, green in run `46928947673` of 2026-12-02, where a
`V` script adds a column and a later `S` file is deployed over it - and neither
hazard is in it: the column that script adds is one the later `S` file leaves
out, and a YAML deploy never drops what the file leaves out. Nothing in `sge`
or in `schema_guard` composes a `V`-added constraint with an `S` file that
declares that column nullable, or drops in SQL what an `S` file still declares.
**No output is shown at all.**
Both behaviours it composes are documented and one of them is marked verified
in the library's code; the round trip between them is **derived**, which is
exactly why this directory exists and why it carries source files rather than
a transcript.
**Requires:** `psql`, the `sge` binary, a database you may create a schema
called `rt` in, and the four connection lines of `sge.cfg`. No cluster, no
container runtime, and **no option turned on** - neither hazard needs one,
which is the point. The authoring machine has no PostgreSQL, so nothing here
has been run.

**Chapter:** 2.05, *Mixing declarative and imperative*
**Supports:** the section *Two hazards, one in each direction* - that a
constraint added by a `V` script is removed by the next `S` deploy of a file
that declares the column without `nullable: false`, that an entity an `S` file
declares comes back after a script drops it, and the one instruction both
halves add up to: a change that removes something is two edits, the script
that removes it and the declaration that stops asking for it.

## What it shows

Two hazards, four source sets, and one rule each is enough to produce them.
Every rule below is transcribed from a source:

| rule | status | where |
|---|---|---|
| An `S` file is compared with the database on **every** run; no history gate | shipped | `sge/src/lib.rs`, `deploy_all_schemas` |
| A `V` script runs once and is recorded; a recorded version does not run again | shipped | `sge/man/en.h2m` §1; the deployed set in `sge/src/dbm_log.rs` |
| Database `NOT NULL`, YAML nullable: `ALTER COLUMN ... DROP NOT NULL`, never for a primary-key column | shipped | `schema_guard/agent.md`, *What it generates* |
| Database nullable, YAML `nullable: false`: **nothing**. `NOT NULL` is never added to an existing column | shipped | the same table, and trap 2, marked verified in the code |
| A schema file creates what is missing, alters what differs, and drops nothing it merely leaves out | shipped | `sge/man/en.h2m` §13 |
| On a yt cluster under the defaults, a `NOT NULL` the YAML does not have is dropped | shipped | `yt-cluster/sge_worker.md` §*SchemaGuard options on a cluster* |

**Hazard one, where the declaration wins.** `one/` is a directory with two
prefixes in it. `S1_0__schema.yaml` declares `email` and says nothing about
nullability, so it declares it nullable - `nullable` defaults to true.
`V1_0__tighten.sql` back-fills the column and adds the `NOT NULL`, which is
the only way to add one to a column that already exists. `S` runs before `V`
inside a version, so run 1 ends with the constraint in place and both files
recorded.

Run 2 changes nothing on disk. The `S` file is read and compared again; the
database now has a `NOT NULL` the YAML does not have; the generator emits
`ALTER COLUMN ... DROP NOT NULL`. The `V` script is recorded and does not run
again. **The constraint is gone, under the defaults, with no option asked for
and no refusal.** That composition is **derived**: both halves are documented,
and nothing runs them in sequence.

**And the remedy for hazard one has a deadline.** `one-fixed/` adds one key -
`nullable: false` - and that is the whole edit. Applied to the database run 2
left behind, it generates **nothing at all**, because a `NOT NULL` is never
added to an existing column. It stops the next drop; it does not undo the last
one. Getting the constraint back is a third action: the same `ALTER` again, at
a version that has not run. `ex/p2/04-contract-two-edits/` is the same deadline
in the other direction, for a column that comes back.

**Hazard two, where the script loses.** `two/` declares `account` and `audit`
at 1.0 and drops `audit` at 2.0. Run 5 ends with the table gone. Run 6 changes
nothing on disk and the table is **back, empty**: the `S` file still names it
and is compared every run, `V2_0` is recorded and will not run again, and an
unchanged `R` would not run either. The author states this case and his remedy
in one line - remove the entity from the YAML file - and `two-fixed/` is that
edit, with the drop moved to `V3_0`, a version that has not run, because `V2_0`
is recorded whatever the file beside it now says.

**Both hazards are hybrid-only.** Neither can happen in a directory with one
prefix in it: with only `S` files there is no script to undo, and with only
`V` scripts there is nothing that re-reads a declaration and argues with the
database. That is this chapter's addition to a contract rule chapter 2.04
states for a single database and chapter 12 places in the expand-and-contract
sequence.

**One line of the cluster document says the same thing about hazard one**, and
it is worth holding beside the single-node case: ytserv sets `yt_cluster =
true` for every run, each node applies an `S` file under the cluster's own
`C sg_migration` row, and empty or absent means SchemaGuard's defaults - "a
NOT NULL the YAML does not have is dropped". So the round trip is not a
single-node accident; it is what a roll does on every node, by the same
setting the schema gate judges differences with.

## How to run it

```sh
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # eight runs; it stops once for input
psql -c 'drop schema rt cascade'
```

`run.sh` prints every command before running it and reads `check.sql` back
after each run. The two source sets of each hazard are separate folders rather
than an edit in place, so that both versions of the declaration stay readable
side by side, and they run against the same database on purpose: `sge`'s
history lives there, so the second set meets the first set's recorded versions
- which is the situation an operator who fixes this late is actually in.

Cleaning up is two steps. Dropping the schema leaves the history rows, and
`V1_0` or `V2_0` still being recorded is enough to make a re-run behave
differently from a first run.

## What to look for when it is run

- **Run 2, `check.sql` query 1: `is_nullable`.** `YES` is the finding. A second
  run is required to see it - run 1 is correct, and one run is not evidence of
  a steady state.
- **Query 2 beside query 1.** `pg_attribute.attnotnull` is the fact;
  `information_schema` is a view over it. If the two ever disagree, read query
  2.
- **The history after run 2.** `V1_0` once, `ok`, no second attempt, and an
  `S` row that recorded a successful change. Nothing in the record is wrong,
  which is why this is found in the schema and not in the log.
- **Run 3, where nothing happens.** The remedy's whole effect is the absence
  of a statement. If a `SET NOT NULL` appears in run 3, that contradicts the
  generation table and is worth more than this directory.
- **Run 6, query 3: the row count of `audit`.** `0`. The table is back and
  empty, which is the shape of this failure - not an error, not a missing
  table, just a table with nothing in it.
- **Run 7, and which of the two edits did what.** The edited `S` file stopped
  asking for the table; `V3_0` dropped it. Had the second edit arrived alone,
  the table would still be there, with nothing recorded as having gone wrong.
- **No `SG-E` code anywhere in either hazard.** The generator was never asked
  to drop anything in hazard two, and in hazard one the drop it does is the one
  destructive statement no option guards. `ex/p2/04-not-null/` is that asymmetry
  on its own and `ex/p2/04-refusals/` is the set of refusals this is not in.

## What it cannot show

- **Nothing here was run, and nothing anywhere runs it.** Both hazards are
  compositions of documented behaviours. The chapter calls them **derived**,
  and this directory is a procedure for checking them rather than a record of
  anyone having done so.
- **Hazard one is one constraint.** A `NOT NULL`. A unique index, a check
  constraint, a changed primary key and a changed trigger are refused rather
  than dropped unless an option is on, which is a different mechanism;
  chapter 2.04 and `ex/p2/04-refusals/` own it.
- **Hazard two is one table.** The column case is
  `ex/p2/04-contract-two-edits/`, with a model of the four rules behind it that
  was actually run. Nothing here duplicates that; what this directory adds is
  the table, whose recreation is empty rather than merely wrong.
- **The order inside a version is relied on and not re-established here.**
  `S` before `V` is why run 1 works at all. `ex/p2/02-order/` is where the
  order is read off, and `ex/p2/05-one-directory/` is where a shipped directory
  depends on it end to end.
- **No cluster.** The cluster line above is quoted from the worker document,
  not exercised. A roll applies a node at a time under the cluster's options
  row, and the review artefacts a hybrid schema is read with - the dry run and
  the snapshot - are on that document's list of what is *not part of a roll*.
- **No measurement.** How often either hazard is met, how long a constraint
  survives before a deploy removes it, how many empty tables are in production
  because of this: counted nowhere, in the sources or here.

## Source

The two documented halves of hazard one are `schema_guard/agent.md` (state of
2026-11-21), *What it generates*: database `NOT NULL` with YAML nullable gives
`ALTER COLUMN ... DROP NOT NULL`, never for a primary-key column; database
nullable with YAML `nullable: false` gives **nothing**, because `NOT NULL` is
never added to an existing column - the second also being trap 2, marked
verified in the code. That `nullable` defaults to true is the same trap. The
cluster's restatement is `yt-cluster/sge_worker.md` (status of 2026-11-04)
§*SchemaGuard options on a cluster*. All **shipped**; the round trip between
them is **derived** and exercised by nothing.

Hazard two is the author's, `cap/p4old/02` §*Final mix*, in his own words: a
table or column created in YAML and dropped by a later SQL script will be
created again on the next analysis of the schema, while a `V` script will not
run again and an unchanged `R` will not either - and the fix, to remove the
entity from the YAML file. The rule underneath, that executing a YAML schema
file never deletes entities absent from the file, is stated in the same place
and shipped as `sge/man/en.h2m` §13. **Design position** for the scenario,
**shipped** for the rule.

The mechanics both hazards rest on are `sge/src/lib.rs` -
`migrate_all_versions` for the order and `deploy_all_schemas` for an `S` file
applied with no history gate - and `sge/src/dbm_log.rs` for the deployed set,
read from the history with `and ok` in its where clause, which is why a
recorded `V` is not run again and a failed one is. `sge/man/en.h2m` §1 states
both contracts. All **shipped**, and chapter 2.03 with `ex/p2/03-twice/`
establishes the declarative half's indifference to history.

Chapter 2.04 states the contract rule for a single database and
`ex/p2/04-contract-two-edits/` models it; chapter 12 places it in expand and
contract. The two-edits instruction here is theirs, read in the one setting
where both directions of the undo are visible at once: a directory with more
than one prefix in it.
