# 04-contract-two-edits - the column comes back, and the fix has a deadline

**Class: Simulated** - `recreate.py` is a self-contained program, no database,
run on the authoring machine, and the output below is its real output. It models
four rules read out of the sources and is evidence about the argument - that a
contract step is two edits and not one - never about the product's code.
`one-edit/`, `two-edits/` and `run.sh` need a PostgreSQL and were **not run**:
they show no output.
**Requires:** Python 3 for `recreate.py`, nothing else, no arguments. For
`run.sh`, `psql` and the `sge` binary, a database you may create a schema in,
and the four connection lines of `sge.cfg`. No cluster, no container runtime,
and no option turned on - nothing here asks the generator to drop anything,
which is the whole problem.

**Chapter:** 2.04, *What the generator will not do*
**Supports:** the section *Contract is two edits, not one* - the operating
instruction that a contract step is always an explicit versioned script, the
article's account of the entity coming back, and the clause that
non-destructive is not reversible.

## What it shows

Four rules, and the shape they make when a contract step is done with one edit
instead of two. Each rule is transcribed from a source and each is **shipped**:

| rule | where |
|---|---|
| An `S` file is compared against the catalogue on **every** run; no history gate | `sge/src/lib.rs`, `deploy_all_schemas` applies `files.schemas.get(ver)` unconditionally |
| A declared column the database lacks is created; one it has and the file does not mention is left alone | `schema_guard/src/table.rs`, the ABSENT MEANS UNCHANGED block |
| A `V` script runs **once** and is recorded; a recorded version does not run again | `sge/README.md`; the history table's `source_type` and `version` (`sge/src/hl_table.yaml`) |
| In one run, versions in order, and inside a version: `P`, `S`, `V`, `R` | `sge/src/lib.rs`, `migrate_all_versions` |

Rule 1 against rule 3 is the whole mechanism. The declaration is re-read every
run and the script is not, so **the declaration wins every argument after the
first run.** Run the one-edit source set twice with nothing changed on disk and
the column the script dropped is back, with a history in which both halves did
exactly what they are specified to do.

**And the fix has a deadline, which the article's one line does not say.** The
article's remedy is to remove the entity from the schema file too. Part 3 of the
program applies only that, to a database where the column has already returned,
and the column stays - because absence is unchanged, so a file that has *stopped*
naming a column is a file that leaves it exactly where it is, and because the
script that would drop it is recorded and will not run again. What is then needed
is a third action: the same drop at a version that has not run. The two edits are
not two things to do in either order; they are two things to do **together**.

```
what was done          old_col   outcome
the V script alone     present   the column returns
both edits at once     gone      gone, and stays gone
the second edit later  present   there: a third action needed
```

That is also the reason `one-edit/` carries `V2_0__contract.sql` and
`two-edits/` carries `V3_0__contract.sql` with an identical statement in it. The
statement was never the hard part.

## `recreate.py`, as run

```

==========================================================================
PART 1 - the one edit that looks sufficient
==========================================================================

  The declaration keeps old_col. V2 drops it. Two runs.

  -- run 1
     S1  created old_col, new_col
     V2  dropped old_col
  -- run 2
     S1  created old_col
     V2  recorded already, not run

  columns:  id, new_col, old_col
  history:  S1, V2

  old_col is back, and nothing in the history looks wrong. V2 ran
  once and is recorded, exactly as a versioned script should be.
  S1 ran again, exactly as a declaration should. Each half did its
  job and the entity returned.

==========================================================================
PART 2 - the second edit, made at the same time
==========================================================================

  The same contract step done as two edits in one change: V3 drops
  the column AND the declaration stops naming it. The database
  starts where part 1's first run left it - the column is there,
  from the release that expanded the table - so V3 has something
  real to drop.

  -- run 1
     S1  nothing to do
     V3  dropped old_col
  -- run 2
     S1  nothing to do
     V3  recorded already, not run
  -- run 3
     S1  nothing to do
     V3  recorded already, not run

  columns:  id, new_col
  history:  S1, V3

  Gone on the first run and gone on every run after it. Three runs
  here rather than two, because once is not evidence of a steady
  state: the failure in part 1 only appears on the SECOND run.

==========================================================================
PART 3 - the second edit, made afterwards
==========================================================================

  Part 1's database, where the column has already come back. The
  article's fix is one line: remove the entity from the schema
  file. Apply only that.

  -- run 1
     S1  created old_col, new_col
     V2  dropped old_col
  -- run 2
     S1  created old_col
     V2  recorded already, not run
  -- the schema file edited: old_col no longer declared
  -- run 3
     S1  nothing to do
     V2  recorded already, not run

  columns:  id, new_col, old_col
  history:  S1, V2

  Still there. The edit stopped the RECREATION and did not undo
  it: absence is unchanged, so a column the file has stopped
  naming is a column the generator leaves exactly where it is.
  And V2 is recorded, so the script that would drop it will not
  run again. What is needed is a THIRD action - a new versioned
  script at a version that has not run - which is the same
  contract step over again at full price.

==========================================================================
PART 4 - the three, side by side
==========================================================================

  what was done          old_col   outcome
  the V script alone     present   the column returns
  both edits at once     gone      gone, and stays gone
  the second edit later  present   there: a third action needed

  Neither edit alone leaves the schema where the operator
  intended, least of all the one that looks sufficient. The
  asymmetry is the point: the declaration is re-read every run and
  the script is not, so the declaration wins every argument after
  the first run.

  And one clause about what this is not. Non-destructive is not
  reversible. Nothing in part 3 is a way back; it is the same
  forward step again, written again, at a new version.

all assertions passed

```

## How to run it

```sh
python3 recreate.py               # needs nothing

# the live half, which was not run for the book
$EDITOR sge.cfg                   # the four connection lines
sh run.sh                         # five runs over one database
psql -c 'drop schema ct cascade'
```

The two source sets are separate folders rather than an edit in place, so that
both versions of the declaration stay readable side by side. They run against
the same database on purpose: sge's history lives there, so the two-edit run
meets `V2` already recorded, which is the situation an operator who fixes this
late is actually in.

## What to look for

- **`old_col` present after run 2, with nothing changed on disk.** That is the
  finding. A second run is required: the first run is correct, and one run is
  not evidence of a steady state.
- **The history after run 2.** `V2` once, `ok`, and no second attempt. Nothing
  in the record is wrong, which is why this is hard to notice from the log
  rather than from the schema.
- **Which run drops the column in `two-edits/`.** `V3` has not run, so run 3
  should do it. If it does not, read why before reading anything else - a
  recorded version is recorded whatever the file beside it now says, and the
  point of the directory is what a recorded version does rather than what the
  script expected.
- **No refusal anywhere.** No `SG-E` code, no skipped block, no option
  consulted. The generator was never asked to drop anything; it was asked to
  create something, twice. `ex/p2/04-refusals/` is the other half of the
  chapter, where asking is refused loudly.
- **The late-fix case on its own**, which `run.sh` describes at the end:
  one-edit twice, then its declaration replaced with the two-edit one, then
  one-edit again. The column stays, and the only route out is a new version.

## What it cannot show

- **`recreate.py` is not the product.** There is no parse, no catalogue read, no
  generated statement and no transaction in it. Four rules and a column list.
  What it tests is the interaction of the rules, which is the part the article
  is about and the part that is wrong in real deployments; a rule transcribed
  wrongly would make every part of it wrong together, which is what the
  assertions are for.
- **One column, one table, one schema file.** A contract step that drops a
  table, an index, a constraint or a trigger is not modelled. Columns are the
  case the article states and the case the never-drop rule is strongest about.
- **The version resolution is simplified.** The model treats a version as a
  string and deploys in sorted order; sge resolves versions from file names with
  `--target` and a history table, which is chapter 2.02's subject and
  `ex/p2/02-order/`'s.
- **Nothing here is reversibility.** The `IF EXISTS` in both scripts makes them
  re-runnable by hand and buys no way back, which is the article's argument that
  re-runnable plain SQL and `UNDO` are perpendicular concerns. A roll that
  succeeded and was wrong is the reserved compatibility material's question.
- **No cluster.** The contract step on a cluster - the gate holding a column one
  node still has out of comparison until the drop has rolled everywhere - is
  `yt-cluster/sge_worker.md`'s and chapter 14's, and nothing in this directory
  touches it.
- **No measurement.** How often a contract step is done with one edit, and what
  it costs when it is, is not counted anywhere in this book or in the sources.

## Source

The author's article series in `cap/p4old/`,
`02-pre-and-post-scripts-and-versioning.md` §*Final mix* - the scenario in the
author's own words, that a table or column created in YAML and dropped by a
later SQL script will be created again on the next run while the `V` script will
not run again, and the one-line fix: remove the entity from the YAML file.
Design position, undated, carrying no measurement; article 06, on migrating from
Flyway and Liquibase, for `IF NOT EXISTS` and `UNDO` as perpendicular concerns.
`yt-cluster/sge_worker.md`
§*Expand / contract* for the operating instruction that a contract step is
always an explicit `V...sql` script and never a YAML schema, "because
SchemaGuard YAML only adds and amends, it never drops a column". `sge/src/lib.rs`
for `migrate_all_versions`, `deploy_all_schemas` and `deploy_all_files` - the
order, and the absence of a history gate on an `S` file; `sge/README.md` for
`V<version>__name.sql` run once; `sge/src/hl_table.yaml` for the history table's
`source_type` and `version`; `sge/examples/versions/README.md` for `V` scripts
as the immutable type against the mutable YAML model.
`schema_guard/src/table.rs` for ABSENT MEANS UNCHANGED. Chapter 2.04 for the
argument, chapter 2.02 and `ex/p2/02-order/` for version resolution, chapter 06
for the hybrid schema that results, and chapter 12 for expand and contract in
full.
