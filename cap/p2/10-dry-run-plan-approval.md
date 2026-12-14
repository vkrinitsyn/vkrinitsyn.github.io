---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "10"
order: 210
title: "Dry run, plan, approval"
permalink: /cap/2/10-dry-run-plan-approval/
---

# 10. Dry run, plan, approval

> A plan is not a safety mechanism. It is a dry run that somebody reads: the
> same `migrate` with its writes turned off, printed as Markdown for a reviewer
> and, on a cluster, run on every node so their answers can be compared. This
> chapter publishes what that artifact contains - the statements a schema file
> would generate, a versioned script as its name alone, the rows counted in the
> database as it is now - and what it refuses to say. It carries no compatibility
> verdict, and it is not tied to the database it will land on. Both halves of one
> contradiction are printed here: the author's position that scripts checked once
> on a pre-production copy beat a dry run read every time, and the shipped
> pipeline whose safety step is exactly that dry run.

## A plan is the same dry run, only read

`sge plan` is `sge migrate` with two options forced. `dry_run` goes to `yes` and
`createdb` to `false`, so the run changes nothing and will not bring a database
into existence in order to describe it. The run happens inside a digest scope
that collects, per table, what each script would change; when it is over, one
further connection is opened and the database is asked, read only, what the
run's steps hinge on. The result is printed as Markdown on standard output.
**Shipped**, in `sge` 2.6.0. Two siblings sit beside it for machines rather than
readers: `plan_text` returns exactly what `plan` prints, so a caller can compare
the text between two databases instead of reading it, and `snapshot_text`
returns the schema `snapshot` writes, sorted by name for the same reason - which
is why one chapter covers the plan a human approves and the plan a CI diffs.

A plan does not take the lock a migration takes. A `migrate` holds its history
row with `select ... for update` for the length of the run, and the dry run is
the documented exception - so a plan is not a reservation, and nothing about it
keeps a migration from starting underneath.

## What the dry run writes down, and what it only names

`dry_run_to` names a file, and the file is **appended** to rather than
rewritten, which is why the sample workflow truncates it before each run. What
lands in it depends on which half of the schema a script belongs to.

A YAML schema file (`S`) is migrated by `schema_guard`, and in a dry run its
generated statements are handed to sge's callback and written out: real SQL, the
`CREATE TABLE` and the `ALTER TABLE ... ADD COLUMN` as the declarative half
would have executed them. A versioned, repeatable or pre-script (`V`, `R`, `P`)
is not read at all. The file gets its include line and nothing else:

```text
\i [./sql]V1__a.sql
```

So the plan's SQL file is the declarative half's statements plus a list of file
names for the imperative half. The rollout change request states it outright: in
a dry run a `V` or `R` script shows as its name only, and what SQL it changes is
known after it runs. **Shipped**, covered by a unit test that asserts the exact
include line and that nothing executed, and exercised by the one dry run in
sge's example suite, whose recorded result is a database with no relations in it.

Each half of that dry run is covered by something different. The declarative
half's statement callback - the one `schema_guard` hands its generated SQL to -
is exercised inside a transaction that is then rolled back, on PostgreSQL, SQLite
and MySQL, by `schema_guard`'s own end-to-end test: **tested**, and run rather
than skipped, because that repository's CI installs PostgreSQL in both matrix
cells and in the coverage job while a workflow of its own reaches the other two
engines. What the callback collected is printed when the deploy after it turns
out to have something to do, rather than asserted statement by statement. On
sge's side, steps S1 and M1 of `e2e/run.sh` run `--plan` against real SQLite and
MySQL databases and assert that it names the schema file and the script, and
names neither after the run: **tested** in sge's own CI, run `46928947673` on the
2.6.0 release push.

Even on the declarative side, a plan sees only what a snapshot sees. The
restriction notice bounds it: column names and types and the primary key, each
column's index since 2.6, and not an index's expression or `WHERE`, not a check
constraint, not special SQL on a definition.

Keep that asymmetry in hand. Every consequence in this chapter that looks
surprising follows from it: a plan is informative about a declaration and nearly
mute about a script.

*Example: `ex/p2/10-plan-text/`.*

<figure>
<img src="/cap/img/p2-10-two-halves.svg" alt="one dry run, two artifacts: generated SQL and file names in one, the script read in the other">
<figcaption><b>Figure 2.10.1.</b>
One dry run, two artifacts. The SQL file holds the declarative half's generated
statements, a data file's statements and, for every versioned script, one
include line; the Markdown holds a reading of that same script. Two consecutive
statements of one function decide it.
</figcaption>
</figure>

## What the digest reads, and what a question may ask

The Markdown is not the SQL file in prose. It is a digest, and every line has a
stated origin: a schema file's changes from what `schema_guard`'s dry run hands
over, a data file's from its rows, an SQL script's from `sqlparser` reading the
script, and sge's own history table as source kind `B`, because the tool
redeploys that table before each run. Nothing is read back out of the database.
Three shapes are deliberately not read - `COPY`, `INSERT ... SELECT`, and psql's
own backslash commands - and are counted instead, as `statements not read: N`.
An honest unread count is worth more than a wrong summary, and the reading has
had a defect of exactly that shape: built against a newer parser, the statements
after a `COPY ... FROM STDIN` were taken for its data and left out of the plan.
Fixed in 2.5.1.

The steps are then taken against the database as it is now. A DDL's
`IF [NOT] EXISTS` and a `DO` block's `IF` are checked, and a condition that does
not hold contributes no change; an `UPDATE`'s or a `DELETE`'s `WHERE` is counted,
and an `INSERT`'s where the table has its key. Each is one question, and the
safety of a question is the part worth publishing:

```sql
BEGIN READ ONLY; SET LOCAL lock_timeout = '10s'; SET LOCAL statement_timeout = '60s'
```

then the question, then `ROLLBACK`. Read only, so a condition that tries to
write changes nothing; the settings are `LOCAL`, so a question that turns read
only off again does not affect the next; the locks go with the rollback; and one
question refused or locked out is unanswered and costs no other its answer.
**Tested** against a throwaway PostgreSQL the test starts itself: it asks a
question calling `set_config` and one calling `nextval`, then asserts that no
lock remains on the table, that the sequence never advanced, and that the
session is read-write as it was. The two timeouts are limits, not timings: no
source records how long a plan takes, nor how often a question is locked out.

*Example: `ex/p2/10-questions/`.*

<figure>
<img src="/cap/img/p2-10-one-question.svg" alt="one question's own read-only transaction, and the three things that cannot escape it">
<figcaption><b>Figure 2.10.2.</b>
Every step a plan takes becomes one question in a transaction of its own: read
only, two `LOCAL` timeouts, then a rollback. A write it attempts, a setting it
changes and a lock it takes all end there, and a question that is refused is
simply unanswered.
</figcaption>
</figure>

## What a reviewer actually reads on the plan page

The wording is fixed, and a reviewer learns it once. The page opens with a title
naming the target and a summary - `## sge plan: dev`, then
`tables: 3, scripts: 4`. If anything was left uncounted a caveat line follows
and says so in those terms: rows counted in the database as it is now, and
`N statements` whose rows are not counted, on a table the plan creates or a
statement that cannot be counted. Then the body: with `--jira_prefix`, tables
grouped under `### PROJ-1` headings ordered numerically and a `No ticket` group
for the rest; without it, by table alone. Under each table comes one line per
script that changes it, labelled by its file:

```text
- **public.orders**
  - `V1_2__orders.sql`: ddl alter: add note | dml insert 3 + 2 statements
```

A DML count of zero drops its word from the line entirely. An `other` bucket
collects what belongs to no table - a schema, a function, a lone index - with
the unread count and, for a script the tool could not read, `not read: <err>`.
The Russian edition prints the same page from the same locale file.

What the page does not contain is a verdict. No line says a change is backward
compatible or is not, and there is no field where one could be recorded: neither
the digest's code nor its strings contain the word. Chapter 12 is the
compatibility rule a reviewer is left holding in their head, and marking the
incompatible statements on the digest is a later intention, not a feature.

*Example: `ex/p2/10-plan-page/`.*

<figure>
<img src="/cap/img/p2-10-plan-page-anatomy.svg" alt="a plan page with every line labelled by the place it comes from, and one empty space marked">
<figcaption><b>Figure 2.10.3.</b>
The page a reviewer learns once, annotated. Every line comes from one of nine
places and from nothing else, and the tenth callout is empty: no line records
whether a change is backward compatible, and there is no field where one could
be.
</figcaption>
</figure>

## The weaker gate and the stronger one

So far this is a plan read before every apply. The author's own position is that
this is the weaker of the two available gates, which is worth stating plainly
because the shipped pipeline two sections below does the opposite.

The argument runs from the difference between a database under development and a
database under load. Early on, frequent generated schema changes are what make
parallel work by several developers tractable, and one readable file beats SQL
for noticing what somebody else changed. Once the thing is in production with
traffic on it the requirement inverts: what matters is control of every script
that will run, and it is easier to check the scripts once on a pre-production
copy than to keep performing a dry run and reading what is about to be executed.
Generation, if permitted at all, must then guarantee create-and-add only - never
a drop, never an incompatible change, and chapter 12 carries the list of what
that excludes. The same author makes the same move against undo: write a new
script, run it on the pre-production databases, deploy - by the clock it may even
beat an undo.

This is a design position, **asserted**. There is no defect count on either side
of it, no comparison and no incident, and the last section records where it
collides with what sge ships.

## Restore production downward, rehearse there, write the repair scripts

A gate made of scripts checked once needs somewhere to check them. The typical
failures of a database deploy are named from practice: locks, constraints,
uniqueness. For a uniqueness failure the first instinct is to find the offending
rows and fix them by hand, and the author's position is that this is the worse
answer: better to down-propagate the production database and write scripts that
repair the situation automatically. In full the practice is dump, restore,
obfuscate, propagate - a copy close to production, a stress test around it, the
schema deploy rehearsed there and its statistics compared, and the copy carried
down to development and local databases after sampling to acceptable sizes. Both
halves are **asserted**: no size, no duration, no obfuscation tooling and no
sampling ratio appears anywhere, so this chapter can state the practice and not
its price. Nor is there a worked rehearsal to point at - no example directory, no
workflow and no test takes a production dump, restores it lower down and runs the
migration there.

What current code contributes is one subcommand, chapter 09's subject. `sge diff`
takes two snapshots of that staging database, before the migration and after it,
and writes one marked diff file with a compatibility verdict in it: **shipped**
in `sge` 2.6.0, published 2026-12-02. What matters here is that the verdict
exists in this pipeline and sits outside the artifact a reviewer approves, while
its cluster half - a diff carried on the roll's own row - is **design** with
nothing built.

## One database: plan, approval, double check, migrate

Underneath the pipeline is an architectural claim worth stating before it: a
schema change is a separate artifact with its own path to production, so the
credentials that can change the database need not be in the application at all,
and the privileged accounts able to change a schema are separate from the working
accounts a program uses. Both are **asserted**. Nothing in sge enforces or checks
either, no source shows an application role without DDL rights, and the tool's
own quickstart connects as `db_user=app`.

sge documents one complete pipeline, for one database, as a sample workflow, and
every piece of it is a decision. A push touching `db/**` on the main branch
starts it. Two environments carry the trust: `db` holds the database's password
and restricts its deployment branches to main alone, while `production` holds
the required reviewers and no secrets at all, which is what makes one approval
per run cost nothing but attention. The plan job writes the Markdown to the run's
summary page, keeps it and its SQL file as an artifact, and sets an output only
if the SQL file came back non-empty - so a plan with nothing to change asks for
no approval.

Then the double check, which runs before the migration and not after it: a fresh
plan into a new SQL file, `cmp` against the approved one, and a run that stops
with `the database changed since the plan` if the two differ. That is the
pipeline's whole safety mechanism, and it compares dry runs, not databases.

What that comparison can catch follows from the include line. For a versioned
script the compared file holds that line alone, so a script whose body was
edited between the plan and the migrate passes `cmp` unchanged, and `checksum`
guards only a script that has already run. **Derived**, from the include line,
the comparison and the sample workflow together.

Two qualifications. This is a sample in documentation, not a workflow that runs
in sge's own CI - what runs there is packaging, audit, coverage, SBOM and two
image scanners - so nothing in this book has watched it execute. A seventh
workflow, `e2e.yml`, which builds the binaries and runs them against real
databases in Docker, is part of 2.6.0 and ran on its release push, and it asserts
no `cmp` either: the double check is the one step of this pipeline that nothing
in the repository exercises. And it pins the `dbinvent/sge:2.3.0` image while the
crate is at 2.6.0, so the workflow and the current version cannot be quoted in
one breath without saying which is which.

*Example: `ex/p2/10-double-check/`.*

<figure>
<img src="/cap/img/p2-10-double-check-blind-spot.svg" alt="the pipeline's timeline with the gap between approval and migration marked, and what crosses it unseen">
<figcaption><b>Figure 2.10.4.</b>
The pipeline's whole safety mechanism is a `cmp` of two dry runs. It stops a
changed declaration and a database the declaration covers; a versioned script
edited under the same name and version crosses the gap unseen, and `checksum`
guards only a script that has already run.
</figcaption>
</figure>

## On a cluster the plan is a row, and the commit ties it to the roll

On a cluster the same step is a row in the history table, written through a
function:

```sql
select public.yt_sge_request('yt:plan', '1.4', '3fa9c1e...');
```

That adds one operator row with no target, which is never applied, and returns
its id. Each node then runs an ordinary `sge plan` against its own connection,
with the scripts a roll would use. The row ends `yt:same`, or
`yt:differs <nodes>` naming the nodes that differ from most of them. Nothing is
applied and `ok` stays false, so the check is not a version in anybody's
history. This **works** per the integration's own status table and is **tested**
by the public topology suite, which asserts that every node made the same plan,
that no node has a row of its own afterwards, and that the version just planned
still rolls. The texts stay on the node the row was written on, local as the
history is, and only the last twenty are kept - otherwise they would push a
roll's own rows out of what a node reads. So a CI names one node's host rather
than the cluster's DNS alias, and polls the row it wrote there.

The tie between a plan and the roll that follows is the commit. Either row may
carry a whole commit, and the worker plans, or rolls, that commit instead of
resolving the configured git reference - which chapter 10 owns, with everywhere
else a script can come from. Naming the commit twice makes both steps run the
same scripts even when the branch moves between them, and the public check stages
exactly that. Each constraint has its refusal: the commit must be on a branch of
the configured repository, because a node fetches it by hash and then every
branch, so a pull request's head from a fork is not found; a branch name is
refused as not a whole commit, a commit against a folder source as not git. A
plan given no commit records the one it resolved - the branch's head at that
moment, and not a promise.

The CI's own rights are shaped the same way: it gets the right to *ask*, not the
right to change. A configuration row names the role it connects as, and the
cluster's daemon grants that role, on every node, execute on the two functions
that add and read an operator's rows and `SELECT` on the checks - and nothing on
the history table, because sge redeploys that table before each run and would
fail on a grant its definition does not carry. **Shipped**, **tested** down to
the refusals. Which commits reach a row at all is the CI's own branch rules:
nothing here checks that one was merged.

What the cluster does not have is the double check. A CI rolls the commit it
planned and a reviewer approves what each node said it would do, but a database
changed in between is not detected: the roll applies to it as any roll does and
halts at the first failure. The alternative was specified and rejected - a roll
naming `plan:<id>` rather than a version, with a double check on each node at its
turn - so this is a decision and not an oversight. An approval on a cluster is a
statement about a commit, and not about the databases it will land on.

*Example: `ex/p2/10-cluster-plan/`.*

## What the nodes are compared on, and how a plan that differs is approved

Comparing plans between nodes needs a definition of same, and this one was got
wrong twice before it was got right. The md5 a node is compared on is taken from
the plan's statements plus, out of the digest, what each script does to that
node's schema and what could not be read. Three things are left out
deliberately: the DML row counts, because a plan counts rows in the database as
it is now and under writes no two nodes count the same; the plan's title, which
names a host; and the folder a script was read from. The text kept on the node
has all of it, and only the comparison is narrowed.

The two earlier definitions are instructive. Built first on the statements
alone, the comparison read a node on which a versioned script does something
else as the same - the include line of this chapter's second section, doing
exactly the damage it promises. Built next on the statements plus the whole
digest, it read differing row counts as a schema difference and raised a false
alarm on any table under writes. The suite asserts each half of what survived: a
table with a different number of rows on every node still makes one plan, and a
node given the column a script adds is named as differing.

A reviewer gets a page showing each distinct plan once with the nodes that make
it, and a `diff -u` of each against the reference, the one most nodes have. A
plan that differs is **approved as it is**, because each node applies its own
plan, which is what it was shown to do. That is the normal case for a declarative
schema file on nodes that have drifted: each node's plan is what it lacks. The
view those groups are read from is chapter 14's.

<figure>
<img src="/cap/img/p2-10-cluster-md5.svg" alt="what a node's plan is compared on, three exclusions, and the two definitions that failed first">
<figcaption><b>Figure 2.10.5.</b>
Comparing plans between nodes needs a definition of same, and this one was got
wrong twice. The md5 is the statements plus what each script does to that
node's schema and what could not be read; the row counts, the title and the
folder are left out, and the text each node keeps has all of it.
</figcaption>
</figure>

## Refused with a reason, never left waiting, never marked done

A CI that waits forever is worse than one that fails, so every request gets a
definite answer with its reason written on the row. A commit git cannot fetch
and a version sge cannot read are refused before any node runs; a kind outside
the four is refused at the statement; a version already done on every node, at
the commit it is done at, is marked done, which is the one case where a request
succeeds by doing nothing. The refusals that are about a roll's state rather
than a request's - a version done at another commit, a halted one, another
commit of a version rolling - are chapter 13's, and all of them are **tested**,
including a row that waits beside a halted roll and is neither halted with it
nor finished with it. Rows waiting their turn go oldest first, and a row that
waits keeps none behind it from theirs.

How a CI learns the answer is the unglamorous part. A refused row, and a row
marked done because nothing was left to run, put nothing on the notify queue, so
the CI polls the row it wrote. A check ends within ten minutes by its own limit;
a roll has no deadline, so the only limit is the job's. And a GitHub workflow
cannot be woken by the cluster's message bridge at all, because the event it
would have to post wants its own payload shape.

## What this chapter cannot settle

The two gates are not reconciled here. The author's position is that a dry run
read before every apply is the weaker gate, and the only shipped pipeline's
safety step is exactly that. Nothing read here chooses between them or measures
either.

The other limit is one of sources. No full plan page from a real schema, and no
body of a cluster check, is recorded in any source, so the shape of both is
visible only through code and test assertions.

## What follows

Chapter 12 is the backward-compatibility rule the reviewer is left holding, with
the breaking-change lists and the two-phase and blue-green deploy sequences the
articles put around them. Chapter 13 is the roll an approval releases; 14 is the
same plan, snapshot and dump compared as an operator's instrument, and the
recovery of a halted roll. Chapter 09 is `sge diff` and the snapshot it reads,
10 is where the scripts a plan reads come from, 17 is what a public check
verifies.

Two chapters are reserved, and most of what this one had to refuse belongs to
them: the verdict taken over a diff, the trial on a follower paused to spare, an
incompatible roll refused, and the forced all-at-once roll with writes to the
changed tables paused. All of it is **design** as this is written. Approval as a
modelled process with its own audit record, rather than an environment's button,
is Part 3's chapter on approvals as a flow.

## Examples

Two are **verified**: the dry run that appends rather than rewrites the plan
file, and each step of a plan as one question in its own read-only transaction
with two local timeouts and a rollback. Two are **simulated** and ran here -
the whole fixed wording of a plan page in seven rendered parts, and the shipped
pipeline's safety step put to six things that can change between the approval
and the migration. The fifth, a cluster's plan as one operator row, is
**illustrative**: it needs the three-node lab. `ex/README.md` defines the
classes.

- `ex/p2/10-plan-text/` - both halves of a dry run's SQL file in one run: a YAML
  schema file whose generated statements land in it, and a versioned script that
  lands as its include line alone.
- `ex/p2/10-questions/` - a conditional DDL, a counted `UPDATE` and a `COPY`
  that is not read, then the locks and session settings inspected afterwards to
  show that nothing survived the questions.
- `ex/p2/10-plan-page/` - one page read line by line: title and summary, the
  caveat line, the grouping with and without a ticket prefix, a table's script
  line in full, the `other` bucket and an unreadable script.
- `ex/p2/10-double-check/` - the single-database pipeline as a shell script:
  plan, approve by hand, plan again, `cmp`, migrate. Then the case it cannot
  see, a versioned script's body edited between the two plans, with `checksum`
  on and off.
- `ex/p2/10-cluster-plan/` - the cluster plan from a row: the request, the row's
  answer, each distinct plan with its nodes, and a `diff -u` between two groups.

## Sources

Project material:

- `sge/src/lib.rs` - `plan`, `plan_text`, `snapshot_text` and `diff`: the forced
  `dry_run` and `createdb`, the digest scope, the read-only connection opened
  after the run, the two dry-run callbacks. `sge/src/dbm_cfg.rs` for the history
  row's lock a dry run does not take.
- `sge/src/dbm_digest.rs`, 157 K with 33 tests - where each plan line comes
  from, `questions`, `ask` and `one` with the read-only transaction and its two
  timeouts, `render`, `group`, `label` and `describe` for the page's shape, and
  the test `a_question_holds_no_lock`. With `sge/locales/digest.yml`, every
  string on that page in six languages. Neither file contains a verdict.
- `sge/src/dbm_log.rs` - `dry_store`, which appends, `dry_write`, which writes a
  script's include line, and the two tests behind this chapter's second section
  and its `checksum` concession. `sge/release-notes/2.5.1.md` for the
  `COPY ... FROM STDIN` defect; `sge/examples/dryrun/` for the suite's dry run.
- `sge/README.md`, 24 K, read entire - the `Usage` quickstart and its
  `db_user=app`; the `GitHub Actions` sample workflow, its environments, its
  `cmp` double check and its `dbinvent/sge:2.3.0` image; the snapshot restriction
  notice; the 2.6 section on a migration's diff file. `sge/version.md` line 1 is
  2.6.0; `sge/.github/workflows/` is sge's own CI, where `e2e.yml` and the
  `e2e/run.sh` it calls - which plans and runs against real SQLite and MySQL
  databases - are part of 2.6.0, run `46928947673` on its release push.
- `schema_guard/tests/e2e_evolve.rs` with `.github/workflows/ci.yml` and
  `e2e.yml` - the declarative half's dry run through a statement callback in a
  transaction that is rolled back, on three engines, and the CI that installs
  PostgreSQL in both matrix cells and in the coverage job.
- `sge/rollout.md`, the rollout change request of 2026-12-01: its `Today`
  section is the premise that a dry run shows a `V` or `R` script by name only
  and that nothing classifies a change as backward compatible, its closing
  section the diff file and verdict built at 2.6.0, with
  `sge/src/dbm_rollout.rs` and `sge/src/dbm_rollout_test.rs`, eight tests.
- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 - section 5 for the
  plan and roll of one named commit, the CI's role and the refusals; 7 for what a
  check compares; 10 for what is not built; 12 for the gaps and the decisions
  behind the comparison basis and the role. With
  `yt-cluster-lite/tests/topology/38_sge_worker.sh`, W18 to W27 in the nightly.
- The author's own articles, design position and worked practice rather than
  measurement: `cap/p4old/04-from-pet-project-to-production.md` for the Omnitool
  production requirements and the deploy failures with their down-propagation
  remedy, and `cap/p4old/06-migrating-from-flyway-and-liquibase.md` for dump,
  restore, obfuscate, propagate and the case against undo.
- Part 2 chapter 01, whose mixed window and roll mechanism this chapter plans
  against rather than restates.

To verify before publication: how long a plan takes, on one node and across a
cluster, which no source gives - the ten-minute check limit and the plan's own
two timeouts are limits and not timings - and how often a read-only question
against a busy production database is locked out, which decides the real cost of
planning against live traffic. A full plan page from a real schema, and one
cluster check body, neither of which exists in any document. And whether the
author stands by the pre-production position now that it is printed beside the
shipped double check it contradicts.

<!-- nav -->
*[&larr; 2.09 Where scripts come from](09-where-scripts-come-from.md) &middot; [up: Part 2](00-part.md) &middot; [2.11 Backward compatibility: the rule that matters &rarr;](11-backward-compatibility-the-rule-that-matters.md)*
<!-- /nav -->
