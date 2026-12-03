# 10-plan-text - a dry run writes the declaration and names the script

**Class: Verified** - the asymmetry this directory exists to show is already
settled in sge's repository by one CI-run example directory and two unit tests,
all three cited below with their paths and names: `sge/examples/dryrun/`, whose
committed expectation for a whole dry run is a database with no relations in it,
and `a_dry_run_deploy_writes_the_script_it_would_run` and
`a_dry_run_appends_what_it_would_run` in `sge/src/dbm_log.rs`, the first of which
asserts the include line character for character. `src/`, `sge.cfg` and `run.sh`
here widen the same run to all three kinds of source file at once and **were not
run**: no output of theirs is shown anywhere below.
**Requires:** for the cited half, nothing - it is read out of sge's own tree.
For `run.sh`: the `sge` binary at **2.6.0 or later**, a PostgreSQL reachable by
the four lines of `sge.cfg`, and a user who may create the schema `plan` in it.
No cluster, no container runtime, no local PostgreSQL on the authoring machine -
which is why nothing here was run.

**Chapter:** 2.10, *Dry run, plan, approval*
**Supports:** the sections *A plan is the same dry run, only read* and *What the
dry run writes down, and what it only names* - that `plan` is `migrate` with two
options forced, that the file it writes is appended to, and that the declarative
half lands as SQL while the imperative half lands as a file name.

## What it shows

One dry run, one `--dry_run_to` file, three kinds of line in it - and the fourth
kind that is missing is the whole point.

**One: `plan` is `migrate` with two options forced, and it forces them itself.**

```rust
cfg.insert(&"dry_run".to_string(), "yes");
cfg.insert(&"createdb".to_string(), "false");
```

**Shipped**, `sge/src/lib.rs`, `plan_md`. Nothing in a configuration file can
talk a plan out of being one, and no plan brings a database into existence in
order to describe it. The run then happens inside `dbm_digest::scope`, and when
it is over one further connection is opened and the database is asked, read
only, what the run's steps hinge on - `ex/p2/10-questions/` is that connection.
`plan_text` is the same function returned instead of printed, for a caller that
compares two databases' text rather than reading one (**shipped**, same file).

**Two: the declarative half lands as real SQL.** A YAML schema file is migrated
by `schema_guard`, and a dry run hands it a callback instead of a transaction:

```rust
let dry_run_fn: Box<DryRun<'_>> = Box::new(|input: Vec<String>, table: Option<&str>, changes: Option<&Changes>| {
    dbm_digest::changes(table, changes);
    cfg.dry_run(input)
});
```

**Shipped**, `sge/src/lib.rs`, twice - once for sge's own history table and once
for every declared table - and passed only `if cfg.is_dry_run()`. `input` is the
statements `schema_guard` would have executed, and `cfg.dry_run` appends them to
`--dry_run_to`. So `src/S1_0__plan.yaml` reaches the file as `CREATE TABLE` and,
on a database that already has the table, as `ALTER TABLE ... ADD COLUMN`. That
callback carries the digest's data in the same call, which is why one plan's two
artifacts never disagree about a declaration.

**Three: the imperative half lands as its name.** For a `V`, `R` or `P` script
`deploy()` never reaches psql at all:

```rust
if self.dry_run {
    self.dry_write(cfg, log)
} else {
    let mut cmd = Command::new("psql");
```

and `dry_write` writes one line:

```rust
crate::dbm_digest::script(self.source_type, &self.version, &self.source, &cfg.get("source_dir"));
StatementLog::dry_store(
    cfg.get_opt("dry_run_to"),
    format!("\\i [{}]{} \n", cfg.get("source_dir"), self.source),
    log,
)
```

**Shipped**, `sge/src/dbm_log.rs`. **Tested**, and the test asserts the text
rather than the shape of it:

```rust
assert_eq!(fs::read_to_string(&plan).unwrap(), format!("\\i [{}]V1__a.sql \n", d));
```

(`a_dry_run_deploy_writes_the_script_it_would_run`, same file - it writes a
`V1__a.sql` containing `select 1;`, calls `deploy` with `dry_run` on, and finds
the include line and nothing else in the plan file.) Note the trailing space
before the newline, which `run.sh` shows with `cat -A`; `src/V1_1__orders.sql`
and `src/R1__totals.sql` are here to put a `V` and an `R` through that same
branch in one run.

The line before the include line is the one worth reading twice.
`dbm_digest::script(...)` hands the script to the digest, where `sqlparser`
reads it. So a versioned script *is* read for the Markdown page and *is not*
read for the SQL file, in the same plan, from the same function. The chapter's
asymmetry is two consecutive statements of Rust.

**Four: a data file's rows land as statements too** - which the chapter does not
say. `EtlComposer::execute` in `sge/src/dbm_etl.rs` branches on `dry_run` before
it touches the transaction:

```rust
if self.etl.dry_run {
    let _ = StatementLog::dry_store(self.etl.dry_run_to.clone(), format!("{};\n", sql), &self.log)?;
    Ok(0)
}
```

**Shipped**: one `INSERT` per row of `src/D1__customers.csv`, and the sequence
`setval` after them, go into the same file as generated SQL. The chapter's "the
declarative half's statements plus a list of file names for the imperative half"
is therefore a simplification of three kinds of line, not two - a `D` file sits
on the declarative side of this split, because sge generates its SQL rather than
reading it.

**And the file is appended to, never rewritten.** `dry_store` opens it with

```rust
.append(true)
.create(true)
```

(**shipped**), and the test writes twice and asserts
`"select 1;\nselect 2;\n"` (**tested**, `a_dry_run_appends_what_it_would_run`,
which also asserts that a `--dry_run_to` naming a directory fails with
`SGE-E309` rather than quietly writing nothing). That is why sge's own sample
workflow opens with `: > plan.sql` and why `run.sh` here does the same. A second
plan into an untruncated file reads as a plan of twice the work.

**A plan takes no lock.** A `migrate` holds its history row for the length of
the run with `select ... for update`; the dry run is the documented exception:

```rust
"select version from {} where target = $1 and source_type='S' and source = '{}' {}",
log_st, BASELINE, if dry_run { "" } else { "for update" }
```

and a failure to read that row at all is `Ok(empty)` in a dry run where it is
`log.lock` otherwise (**shipped**, `StatementLog::load_all` in
`sge/src/dbm_log.rs`; the doc comment on `ConfigMap::is_dry_run` in
`sge/src/dbm_cfg.rs` states the rule, and
`a_migrate_is_no_dry_run_unless_one_is_asked_for` asserts that only
`dry_run=yes` or `true` makes one). So a plan is not a reservation: nothing about
it keeps a migration from starting underneath, which is exactly the hole the
double check of `ex/p2/10-double-check/` is there to cover, and does not close.

**That the whole of it writes nothing is in CI already.**
`sge/examples/dryrun/` is a complete run - `test.cfg` carries `dry_run=yes`,
`createdb=yes`, a renamed history table `sge.sql_history`, and
`S1_2__schema.yaml` declares `test_schema.test_table` with two columns. Its
`test.sh` runs `migrate`, then dumps `\dt` and diffs it against the committed
`test_result.txt`, whose entire content is

```text
Did not find any relations.
```

**Tested**: `sge/e2e/run.sh` step E1 runs every `examples/*/test.sh` against a
fresh PostgreSQL 14 on push, on pull request and daily at 07:50
(`sge/.github/workflows/e2e.yml`). A dry run that declared a table, was told it
might create the database, and renamed the history table into a schema of its
own, left a database in which `psql` finds nothing at all.

## How to run it

The cited half needs only sge's own tree:

```sh
cd sge/examples/dryrun && ./test.sh <port>     # or sge/test-all.sh
cargo test --lib a_dry_run                     # the two dbm_log.rs tests
```

`test.sh` takes the port of a PostgreSQL that is already up and `test.cfg`
points at localhost; `sge/e2e/run.sh` is the one that brings the server up
itself. The two unit tests need no database.

The wider half, which was not run for the book:

```sh
$EDITOR sge.cfg                 # the four connection lines
sh run.sh
psql -c 'drop schema plan cascade'
rm -rf out
```

`run.sh` truncates `out/plan.sql`, plans with `--jira_prefix=PROJ`, prints the
Markdown and then the SQL file through `cat -A`, and counts the three kinds of
line separately. It ends by asking the database whether the schema or the
history table exists, and by pointing `--dry_run_to` at a directory.

To see the declarative half change its mind, migrate for real, uncomment the
`note` column in `src/S1_0__plan.yaml`, and plan again: two `CREATE TABLE`s
become one `ALTER TABLE`, while the include lines are the same two strings they
were.

## What to look for when it is run

- **Two include lines, and not one line of either script's body.** `\i` for
  `V1_1__orders.sql` and for `R1__totals.sql`, each with the `source_dir` in
  square brackets and a space before the newline. `grep -F 'ADD COLUMN note'`
  over the SQL file must find nothing: that statement is in the V script and
  belongs to the half a plan does not read.
- **`ADD COLUMN note` in the Markdown all the same.** The page says
  `V1_1__orders.sql: ddl alter: add note | dml ...` while the SQL file says only
  the file's name. One plan, two artifacts, one of them nearly mute.
- **`CREATE TABLE plan.orders` and `CREATE TABLE plan.customers` as SQL**, from
  the YAML. Uncomment the `note` column after a real migration and the same
  grep finds an `ALTER TABLE ... ADD COLUMN note` instead - generated against
  the database as it is, which is why these lines and not the include lines are
  worth a reviewer's time.
- **Three `INSERT INTO plan.customers` statements and a sequence `setval`**,
  from `D1__customers.csv`. Three rows in the CSV, three statements in the file.
- **`statements not read: 1` in the Markdown**, for the `COPY ... FROM stdin` in
  the V script. The count is honest about what the reading could not do;
  `ex/p2/10-plan-page/` is where that line's wording comes from.
- **No schema `plan` and no `sge_history` afterwards.** The count at the end of
  `run.sh` is zero. If it is not, the run was not a plan.
- **`SGE-E309` from the last step.** A `--dry_run_to` that names a directory is
  refused, not silently dropped.

## What it cannot show

- **Nothing in this directory was run here.** The include line, the appending,
  the `SGE-E309` and the empty database are sge's own test and example
  fixtures, quoted with their paths and names. `src/`, `sge.cfg` and `run.sh`
  are **shipped** and **derived** from the lines named above, and no transcript
  of them exists.
- **What a `V` script would actually have done.** That is the chapter's point
  and this directory cannot improve on it: the dry run's file holds a name, and
  what SQL the script changes is known after it runs. The Markdown's reading by
  `sqlparser` is a reading of the file's text, not an execution of it, and the
  shapes it declines to read are counted rather than guessed.
- **A plan compared with the migration that followed it.** `run.sh` plans and
  stops. The pipeline that plans, approves, plans again and compares is
  `ex/p2/10-double-check/`, and what that comparison cannot catch follows
  directly from the include line asserted here.
- **How long a plan takes.** No source read for the chapter records a plan's
  duration, on one node or across a cluster, and nothing here measures one. The
  two timeouts in `ex/p2/10-questions/` are limits, not timings.
- **The declarative half's own limits.** A plan sees only what a snapshot sees,
  and the restriction notice bounds that: no index expression or `WHERE`, no
  check constraint, no special SQL on a definition. That is chapter 2.08's
  subject and `ex/p2/08-what-a-snapshot-keeps/` is where it is read out of the
  loader and the writer.
- **A cluster.** Each node runs an ordinary `sge plan` against its own
  connection; what is then compared between nodes, and what is left out of the
  comparison, is `ex/p2/10-cluster-plan/`.

## Source

`sge/src/lib.rs`: `plan`, `plan_text` and `plan_md` for the two forced options,
the digest scope and the read-only connection opened after the run; the two
`Box<DryRun<'_>>` closures, one in the history table's self-deploy and one per
declared schema, each passed to `schema_guard` only `if cfg.is_dry_run()`;
`snapshot_text` beside them for the machine-readable sibling.

`sge/src/dbm_log.rs`: `StatementLog::deploy` for the `if self.dry_run` branch
that replaces the whole psql invocation; `dry_write` for the
`dbm_digest::script` call and the `\i [{}]{} \n` format string; `dry_store` for
`.append(true).create(true)` and for the `SGE-E309` error on a path it cannot
open; `persist_into` for the dry run returning before a history row is written;
`load_all` for the `for update` that a dry run omits and for a lock failure read
as an empty history instead of `log.lock`. The two tests in the same file,
quoted above: `a_dry_run_appends_what_it_would_run` and
`a_dry_run_deploy_writes_the_script_it_would_run`.
`a_changed_version_script_is_refused_only_with_checksum_on`, also there, is the
`checksum` concession `ex/p2/10-double-check/` turns on and off.

`sge/src/dbm_cfg.rs`: `ConfigMap::is_dry_run` with its `[lock]` doc comment,
`ConfigMap::dry_run` as the callback's one line, and the test
`a_migrate_is_no_dry_run_unless_one_is_asked_for`.

`sge/src/dbm_etl.rs`: `EtlComposer::execute` for the `dry_store` of every
generated statement, and the `cnt > 0 || (self.etl.dry_run && rows > 0)` guard
that puts the sequences in a plan that counted no rows.

`sge/examples/dryrun/`: `test.cfg` for `dry_run=yes` beside `createdb=yes` and
the renamed history table, `S1_2__schema.yaml` for the declaration, `test.sh`
for the `\dt` diff, and `test_result.txt` for the one line it expects.
`sge/e2e/run.sh` step E1 with `sge/.github/workflows/e2e.yml` for the runs that
make it **tested**; `sge/test-all.sh` runs the same set by hand.

`sge/README.md`, the *GitHub Actions* sample workflow, for the `: > plan.sql`
this directory copies and for `--dry_run_to` and `--jira_prefix` as a pipeline
passes them. `sge/rollout.md`, its *Today* section, for the premise in the
author's own words: in a dry run a `V` or `R` script shows as its name only, and
what SQL it changes is known after it runs. `sge/release-notes/2.5.1.md` for the
`COPY ... FROM STDIN` defect behind the V script's last statement - built
against sqlparser 0.64, the statements after it were taken for its data and left
out of the plan. `sge/version.md` line 1 for 2.6.0.

Chapter 2.10 for the argument. `ex/p2/10-plan-page/` for the Markdown this run
prints, `ex/p2/10-questions/` for the connection opened after it,
`ex/p2/10-double-check/` for what comparing two of these files can and cannot
catch, and `ex/p2/10-cluster-plan/` for the same plan on every node.
