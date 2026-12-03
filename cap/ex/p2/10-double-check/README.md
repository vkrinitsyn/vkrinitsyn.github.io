# 10-double-check - the gate compares dry runs, not databases

**Class: Simulated** - `gate.py` is a self-contained program, no database, no
project file touched, run on the authoring machine, and the output below is its
real output. It composes two dry-run SQL files by the rule sge composes them by,
runs the real `cmp -s` on them in a temporary directory of its own, and reports
what the gate saw for six things that can change between the approval and the
migration. One part of it is a port with a cited line - the include line, the
data file's statements, the `checksum` branch - and one part is a **model**, not
a port: what a YAML schema file generates against a given database, derived from
`sge/rollout.md`'s statement of the SchemaGuard options and from the two shapes
sge's own test asserts on the page. No statement it prints is claimed to be
byte-identical to what `schema_guard` emits, and the gate's verdict in every row
turns only on whether the generated text changed, never on its wording.
`src/`, `bodies/`, `sge.cfg` and `pipeline.sh` need a PostgreSQL and **were not
run**: they show no output at all.
**Requires:** Python 3 and `cmp` for `gate.py` - no arguments, no network, and
without `cmp` on the path it compares bytes itself and says so in its own
output. For `pipeline.sh`: the `sge` binary at **2.6.0 or later**, `psql`,
`cmp`, a PostgreSQL reachable by `sge.cfg`, and a user who may create the schema
`app`. No cluster, no container runtime, no local PostgreSQL on the authoring
machine.

**Chapter:** 2.10, *One database: plan, approval, double check, migrate*
**Supports:** that the pipeline's whole safety mechanism is a `cmp` of two dry
runs, and the chapter's **derived** claim that a versioned script whose body was
edited between the plan and the migrate passes that `cmp` unchanged while
`checksum` guards only a script that has already run. It extends the claim in
one direction the chapter does not: the same gate is blind to any change to the
database that the declaration says nothing about.

## What it shows

**The pipeline, in the five steps the sample workflow runs them in.** Every
piece of it is a decision, and the decisions are in `sge/README.md`'s *GitHub
Actions* section (**shipped**, as documentation - a sample in the README, not a
workflow that runs in sge's own CI, whose seven files are packaging, audit,
coverage, end to end, SBOM and two image scanners):

| step | what it does | the decision in it |
|---|---|---|
| trigger | `push` on `main`, `paths: ["db/**"]`, plus `workflow_dispatch` with `target` and `double_check` inputs | a schema change has its own path to production |
| plan | `plan` into `plan.md` and `--dry_run_to=plan.sql`, in environment `db` | `db` holds the password, its deployment branches `main` alone |
| | `cat plan.md >> "$GITHUB_STEP_SUMMARY"`, both files kept as the artifact `plan` | the reviewer reads the run's own page, and the artifact is what the next job compares |
| | `grep -q '[^[:space:]]' plan.sql && echo changes=yes` | a plan with nothing to change asks for no approval |
| approval | a job in environment `production` whose only step is `echo` | required reviewers, **no secrets**: one approval a run, costing attention and nothing else |
| migrate | `: > now.sql; sge --dry_run_to=now.sql plan; cmp -s now.sql approved/plan.sql` | the double check comes **before** the migration, not after it |
| | `|| { echo "::error::the database changed since the plan"; exit 1; }` | one that differs stops the run |
| | `sge migrate`, `concurrency: {group: db, cancel-in-progress: false}` | two runs of the pipeline do not overlap |

Two qualifications the chapter makes and this directory cannot remove. Nothing
in this book has watched that workflow execute - it is a sample in
documentation. And it pins `dbinvent/sge:2.3.0` while the crate is at 2.6.0
(`sge/version.md` line 1), so the workflow and the current version cannot be
quoted in one breath without saying which is which. `pipeline.sh` here runs
whatever `sge` is on the path and says so in its own header.

**And then the gate, which is one line.** `cmp -s now.sql approved/plan.sql`.
Everything else in the pipeline is where a secret lives and who may click; this
is the only step that can refuse. What it can catch follows from what those two
files contain, which is `ex/p2/10-plan-text/`'s subject: generated SQL for the
declarative half, one include line per versioned script. `gate.py` takes six
things that can change in the gap and asks `cmp` about each.

## `gate.py`, as run

```
==============================================================================
Part 1 - the plan file the reviewer approved
==============================================================================
  source_dir: ./db/sql
  --dry_run_to, 259 bytes:
    | CREATE TABLE app.orders (id serial, customer text);
    | INSERT INTO app.regions VALUES (1, 'north') ON CONFLICT DO NOTHING;
    | INSERT INTO app.regions VALUES (2, 'south') ON CONFLICT DO NOTHING;
    | SELECT setval('app.regions_id_seq', 2);
    | \i [./db/sql]V1_1__orders.sql 

  Read the last line twice. The V script's body is nowhere in this
  file: the file holds its name. Everything above the include line
  is generated - the declaration's statements and the data file's
  rows - and is therefore in the comparison.
==============================================================================
Part 2 - six things that change between the plan and the migrate
==============================================================================
  gate: cmp -s, the real binary

  what changed after the approval                      cmp        the pipeline then
  ---------------------------------------------------- ---------- ------------------
  nothing changed                                      same       migrate runs
  a V script's body edited, same name and version      same       migrate runs
  a second V script added to the directory             differs    stops: the database changed since the plan
  a column added to the YAML declaration               differs    stops: the database changed since the plan
  the database gained the declared table by hand       differs    stops: the database changed since the plan
  the database gained a table no declaration mentions  same       migrate runs
==============================================================================
Part 3 - the 2 the gate does not see, in full
==============================================================================
  a V script's body edited, same name and version
    cmp -s exit 0: the two files are byte-identical
    the plan file, both times:
      | CREATE TABLE app.orders (id serial, customer text);
      | INSERT INTO app.regions VALUES (1, 'north') ON CONFLICT DO NOTHING;
      | INSERT INTO app.regions VALUES (2, 'south') ON CONFLICT DO NOTHING;
      | SELECT setval('app.regions_id_seq', 2);
      | \i [./db/sql]V1_1__orders.sql 

  the database gained a table no declaration mentions
    cmp -s exit 0: the two files are byte-identical
    the plan file, both times:
      | CREATE TABLE app.orders (id serial, customer text);
      | INSERT INTO app.regions VALUES (1, 'north') ON CONFLICT DO NOTHING;
      | INSERT INTO app.regions VALUES (2, 'south') ON CONFLICT DO NOTHING;
      | SELECT setval('app.regions_id_seq', 2);
      | \i [./db/sql]V1_1__orders.sql 

==============================================================================
Part 4 - and the 3 it does see, as a diff of the two files
==============================================================================
  a second V script added to the directory
    cmp -s exit 1
      +\i [./db/sql]V1_2__extra.sql 

  a column added to the YAML declaration
    cmp -s exit 1
      -CREATE TABLE app.orders (id serial, customer text);
      +CREATE TABLE app.orders (id serial, customer text, note text);

  the database gained the declared table by hand
    cmp -s exit 1
      -CREATE TABLE app.orders (id serial, customer text);

==============================================================================
Part 5 - checksum, on the one case the gate let through
==============================================================================
  The edited V script is the case that matters, so ask what
  `checksum` does about it, in the two states the history can be in.

  the script has not run yet (the pipeline's case)
    checksum=false no history row: the script runs, whatever its body
    checksum=true  no history row: the script runs, whatever its body

  the script has already run, at its original body
    checksum=false changed, checksum off: passed over, not run
    checksum=true  SGE-E305: refused, the checksum differs

  So `checksum` guards a script that has already run, and the plan
  only ever contains scripts that have not. The gate and the
  checksum cover different scripts, and the edited one in a pending
  release is in neither's reach.
==============================================================================
Part 6 - what the gate is, stated as the result of the five above
==============================================================================
  It sees:   a change to the declarative half's generated text
             (the YAML edited, or the database it is generated
             against changed in a way the declaration covers), and
             a script added to or removed from the directory.
  It misses: a script's body, edited under the same name and
             version, and any change to the database that the
             declaration says nothing about.

  It compares dry runs, not databases - which is the chapter's
  sentence, and Part 2 is six rows of why it matters.
```

## Reading the six rows

**Row 2 is the chapter's claim, and `cmp` agrees with it.** The two plan files
are byte-identical with the script's body replaced in between. Part 3 prints
both files in full so that there is nothing to take on trust: the only line
belonging to that script is `\i [./db/sql]V1_1__orders.sql `, and a file name
does not change when its contents do. The include line is **shipped**
(`sge/src/dbm_log.rs`, `dry_write`) and its exact text is **tested**
(`a_dry_run_deploy_writes_the_script_it_would_run`), so this row rests on an
assertion and not on a reading.

**Row 6 is the extension.** A table, an index, a constraint, a trigger or a
grant made by hand on the database between the plan and the migrate, which no
declaration mentions, moves no byte of either plan file. The declarative half
generates statements for what it declares, and about everything else it is
silent; so the gate's name is not quite its job. The error message it would
print - "the database changed since the plan" - is the claim the gate cannot
actually make: it detects that *a plan of this database* changed, which is a
narrower thing. **Derived**, from the composition rule and the six rows.

**Rows 3 to 5 are what it does catch, and they are worth having.** A script
added or removed changes the list of include lines. A column added to the YAML
changes the generated `CREATE TABLE`. And a database that gained the declared
table between the two plans changes the generated statements from a `CREATE
TABLE` to nothing at all - which is the case the gate was built for, and the
one a reviewer would most want stopped: somebody else's migration landed in the
gap.

**Part 5 is the two halves of `checksum` not meeting.** The branch is four
lines of `deploy()`:

```rust
} else if self.source_type == 'V' || self.source_type == 'P' {
    return if cfg.get_bool("checksum", false) {
        Err(tr!("log.checksum", version = self.version, file = self.source))
    } else {
        Ok(0)
    };
}
```

reached only where the history already holds that version (**shipped**,
`sge/src/dbm_log.rs`). **Tested**, three assertions in one test
(`a_changed_version_script_is_refused_only_with_checksum_on`): an unchanged
script with `checksum` on is `Ok(0)` and "not run"; a changed one with it off is
`Ok(0)` and passed over; a changed one with it on is `SGE-E305`. Put that beside
what a plan contains - the scripts that have *not* run yet, because a script
with a history row produces no change and no page line - and the two guards
cover disjoint sets. `checksum` protects the past; the gate protects the
present; the script in a pending release that is edited after its approval is in
neither's reach. **Derived**, and the chapter says the same thing in one
sentence.

**One honest limit of Part 5.** With `checksum=true` and the edited body, the
pipeline's own run would fail at `SGE-E305` only in the *second* release - the
one where the version has already been applied. It is not a defence against the
first, and turning `checksum` on is therefore not an answer to row 2. Nothing in
either repository proposes an answer to row 2; the alternative the cluster
specified and rejected - a roll naming `plan:<id>` with a double check on each
node at its turn - would not have helped either, since the plan it names still
holds the script by name.

## How to run it

The model, which is what the output above is:

```sh
python3 gate.py
```

No database, no arguments, nothing of this directory written: it composes its
two files in a temporary directory and removes it. It prints the approved plan
file, the six rows, the two it misses in full, the three it catches as a diff,
and the `checksum` table.

The pipeline against a real database, which was not run for the book:

```sh
$EDITOR sge.cfg              # the four connection lines
sh pipeline.sh               # nothing changes in the gap
sh pipeline.sh edit          # the V script's body swapped after the approval
sh pipeline.sh add           # a second V script added after it
sh pipeline.sh dbchange      # the declared table created by hand after it
sh pipeline.sh checksum      # the edited body on a version already applied
```

Each run is plan, a prompt that stands in for the environment's reviewers, the
change named by the argument, the `cmp`, and then `migrate` twice - once with
`checksum` off and once with it on. It prints the history table at the end. The
teardown it names at the end removes `src/V1_1__note.sql`, which step 0 writes
from `bodies/approved.sql`, so the directory ends as it was committed.

The assertions the port rests on:

```sh
cd sge
cargo test --lib a_dry_run_deploy_writes_the_script_it_would_run
cargo test --lib a_changed_version_script_is_refused_only_with_checksum_on
```

Neither needs a database.

## What to look for when `pipeline.sh` is run

- **`sh pipeline.sh edit`: `cmp: the same`, then a migration that drops the
  table.** The run completes, the history records `V1_1__note.sql` as applied,
  and `app.orders` is gone. That is the whole finding, performed rather than
  argued.
- **`cat -A out/plan.sql` at step 1: one `\i` line, with `$` after a space.**
  The include line's trailing space before its newline. It is what makes the
  two files equal in the edit case, and it is the thing `cmp` is comparing.
- **`sh pipeline.sh add`: the diff shows one added `\i` line and nothing
  else.** The new script's body is not in the diff either - only its name
  arrived. A reviewer reading that diff learns which file is new and nothing
  about what it does.
- **`sh pipeline.sh dbchange`: the diff shows the generated `CREATE TABLE`
  gone.** The plan of the same declaration against a different database is a
  different plan. This is the gate working as intended.
- **`sh pipeline.sh checksum`: `SGE-E305` from step 5b and not from step 5.**
  With `checksum` off the edited script is silently passed over - not run, not
  refused, no mention - and with it on the run is refused. The difference
  between "passed over" and "refused" is the whole of what the flag does.
- **The history at step 6.** A `V` row for version 1.1 with `ok` true. In the
  edit case that row is the edited body's, and nothing in the table says which
  body it was: the `checksum` column holds the checksum of what ran, and there
  is no record of what was approved.
- **Step 1 exiting early on a second run with nothing to change.** `grep -q
  '[^[:space:]]'` over an empty plan file, which is the sample workflow's own
  condition, so a release with no schema change asks nobody for anything.

## What it cannot show

- **`gate.py` is half a port and half a model.** The include line, the data
  file's statements and the `checksum` branch are ported with their source lines
  and their tests named. What a YAML schema file generates against a given
  database is a model, **derived**, and its wording is not sge's. If
  `pipeline.sh` and `gate.py` ever disagree, `gate.py` is wrong.
- **Nothing here has watched the real workflow run.** It is a sample in
  `sge/README.md`. sge's own CI is seven workflows - packaging, audit,
  coverage, end to end, SBOM and two image scanners
  (`sge/.github/workflows/`) - and none of them executes this pipeline against
  a database.
- **The version gap.** The sample pins `dbinvent/sge:2.3.0`; the crate is at
  2.6.0. Whether the 2.3.0 image writes the same include line and the same
  generated statements as the 2.6.0 crate is not checked anywhere, and nothing
  here checks it. 2.6.0 added the indexes a snapshot writes, which is a plan's
  near neighbour (`sge/release-notes/2.6.0.md`).
- **Whether the gate has ever caught anything.** No incident, no defect count,
  no run of this pipeline appears in any source read for the chapter. Rows 3 to
  5 say what it *would* catch; nothing says it has.
- **The stronger gate.** The chapter's other half is the author's position that
  scripts checked once on a pre-production copy beat a dry run read every time,
  with the dump-restore-obfuscate-propagate practice behind it. That is
  **asserted** throughout - no size, no duration, no obfuscation tooling, no
  sampling ratio - and there is no worked rehearsal anywhere to point at: no
  example directory, no workflow and no test takes a production dump, restores
  it lower down and runs the migration there. This directory is the weaker gate
  only.
- **A verdict.** The approval is a button in an environment, and the artifact it
  approves carries no compatibility judgement. `ex/p2/10-plan-page/` shows the
  absence; `ex/p2/08-diff-verdict/` is the verdict that does exist, computed by
  `sge diff` over two snapshots of a staging database - **shipped** in `sge`
  2.6.0, published 2026-12-02 - and sitting outside what a reviewer approves.
- **A cluster.** There is no double check on a cluster at all. A CI rolls the
  commit it planned and a database changed in between is not detected; the
  alternative was specified and rejected. `ex/p2/10-cluster-plan/` is that
  decision.

## Source

`sge/README.md`, the *GitHub Actions* section, read entire: the two triggers and
the two `workflow_dispatch` inputs; the `plan` job with its `: > plan.sql`, its
`--dry_run_to`, its `--jira_prefix`, its `$GITHUB_STEP_SUMMARY` and its
`changes=yes` output; the `approval` job in environment `production` with no
secrets; the `migrate` job with its `download-artifact`, its `cmp -s`, its
`::error::the database changed since the plan` and its `concurrency` group; the
`dbinvent/sge:2.3.0` image on both jobs. `sge/version.md` line 1 for 2.6.0;
`sge/.github/workflows/` for what sge's own CI actually runs.

`sge/src/dbm_log.rs`: `dry_write` for the include line's format string, quoted
in `gate.py`; `dry_store` for the append the `: >` exists to undo; `deploy` for
the `checksum` branch, quoted above, and for the version-already-in-the-history
condition that reaches it; `load_all` for the lock a dry run does not take, so
that a plan is no reservation and the gap the double check covers is real. The
tests in the same file:
`a_dry_run_deploy_writes_the_script_it_would_run` for the include line's exact
text, and `a_changed_version_script_is_refused_only_with_checksum_on` for the
three `checksum` outcomes.

`sge/src/dbm_etl.rs`, `EtlComposer::execute`, for a data file's generated
statements going into the same file, and the `cnt > 0 || (dry_run && rows > 0)`
guard for the sequence after them.

`sge/rollout.md`, its *Today* section, for the SchemaGuard options the model
follows - a missing column added, an existing one left but for a widening, a
drop as an explicit `V` script - and for the premise in the author's own words
that in a dry run a `V` or `R` script shows as its name only.
`sge/release-notes/2.6.0.md` for what 2.6.0 added over the pinned image's
version.

`yt-cluster/sge_worker.md` section 12, *Decided* row 1, for the alternative
rejected on the cluster - "a roll of `plan:<id>` with a double check on each
node at its turn" - and *Design* point 2 for "Nothing is tracked between plan
and apply", which is the same decision stated as a design.

The author's articles for the stronger gate this directory does not show:
`cap/p4old/04-from-pet-project-to-production.md` for the deploy failures and the
down-propagation remedy, and
`cap/p4old/06-migrating-from-flyway-and-liquibase.md` for dump, restore,
obfuscate, propagate and the case against undo. **Asserted**: design position
and worked practice, carrying no measurement.

Chapter 2.10 for the argument. `ex/p2/10-plan-text/` for the two halves of the
file this gate compares, `ex/p2/10-plan-page/` for the artifact the reviewer
reads, `ex/p2/02-checksum/` for the checksum as chapter 2.02 uses it, and
`ex/p2/10-cluster-plan/` for the same pipeline with no double check in it.
