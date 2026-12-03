# 11-deploy-gate - two sets of four slots, and they are not the same four

**Class: Illustrative** - `db.yml` needs a cluster and a CI runner that reaches
it; `verify-db.sql` needs the database a roll left behind. **Neither was run
for this book**, and no output of either is shown anywhere below. The authoring
machine has no cluster, no container runtime, no local PostgreSQL and no CI
runner.
**Requires:** for `db.yml`, a self-hosted runner that reaches one node, the
node's password in the GitHub environment `db`, the required reviewers in the
environment `production`, `psql` on the runner, and a `C sge_role` row naming
the role the CI connects as - the cluster's service grants that role the use of
the history's schema and three functions, on every node, a node that joins
later too. `PGHOST` must name one node's host and never the DNS alias, because
a check's rows stay on the node that compared. For `verify-db.sql`, `psql` and
a connection to each node in turn; it writes nothing and is safe under traffic.

**Chapter:** 2.11, *Backward compatibility: the rule that matters*
**Supports:** the section *The deploy order has four slots, not two* - that
keeping the database's code apart from the application's buys less downtime,
credentials the application never holds, and an order of four steps rather than
two; and the sentence that follows it, that what the four slots lack is a
cluster definition of verify.

## What it shows

**Both sets of slots have four of them, and they are not the same four.** That
is the finding, and it is a table rather than an argument:

| # | the author's four, one database | the cluster's four, shipped |
|---|---|---|
| 1 | change the database | roll a **backward-compatible** change, before the app |
| 2 | **verify the database** | hear the end: a `failed` message stops the release |
| 3 | deploy the application | deploy the application |
| 4 | **verify the application** | the **contract step**, its own roll, after the app is out |

Slot 3 is the only one both agree on. The author's two verify slots have no
counterpart on the cluster at all, and the cluster's slot 4 has no counterpart
in the article. `db.yml` carries all seven jobs that follow from putting the two
sets side by side, and every job is labelled in the file with which of the two
it comes from, because they do not have the same standing:

| job | standing |
|---|---|
| `plan` | **shipped** - the sample workflow of the subsystem's own documentation |
| `approval_and_classification` | **shipped** job, and the classification is the chapter's **asserted** obligation |
| `roll` | **shipped** - only a compatible change goes before the app |
| `verify_db` | a **design position**, worked on one database |
| `app` | **shipped** and the article's at once: the one shared slot |
| `verify_app` | a **design position**, worked on one database |
| `contract` | **shipped** - its own roll, after the app is out |

**The verify jobs are the weak ones and the file says so.** The article's phase
one ends by reading the logs and the recorded version and exercising the
application's main paths with the old code against the new schema, and it names
the failures to look for: locks, constraints, uniqueness. `verify-db.sql` is
those three checks plus the version, written as queries. All four are a
**design position** written for one database, and the file's own header says
it: no source says what verifying the database consists of across six nodes,
nor what a CI should do with four nodes answering well and two not. So the job
runs the file once per node, prints the rows, and **does not fail the run**.
Deciding would mean inventing.

**Three things in `verify-db.sql` are worth the file.** Section 4 lists
constraints that are `NOT VALID` - a constraint added that way is not enforced
against the rows already there, so a migration that left one behind has
deferred its own failure. Section 5 lists indexes that are not valid or not
ready - a `CREATE INDEX` that met a duplicate can leave the index behind
unused and unenforced, and nothing but a query says so. Both are the article's
named failures turned into the question PostgreSQL can actually answer, and
both are **derived**: the article names the failure, not the query.

**Section 2 is the one check in the file that is about more than one node**,
and it is not the article's. It reads the `yt:` rows: whether every node reached
`yt:done`, and whether anything is halted. That is the cluster's own slot 2 -
hearing the end - and it is the whole of what the shipped four slots do between
the roll and the application.

**Where the classification goes, and that it goes nowhere else.** The approval
job's only step prints the sentence a reviewer is asserting by approving: that
the change is backward compatible, or that schema-adaptive code is already
deployed, before the migration and not with it, and that there is no third. The
job is named `approval_and_classification` because that is the only place in
the whole workflow where the verdict can be made. Nothing on the plan path
carries it: compatibility is left to the reviewer and a contract step reads
like any other statement, a recorded gap in the integration's own analysis
(`sge_worker.md` section 12, gap 7), and marking the statements that are not
backward compatible in the plan digest is listed as later work and is **not
built**.

**And the contract step is not reachable from a push.** It is its own roll,
after the application is out, so `db.yml` puts it behind
`workflow_dispatch` with the version as an input: a person types it. What makes
it safe is that the application that stopped reading the column is deployed
everywhere, and no job in this file can check that.

## How to run it

`db.yml` goes in `.github/workflows/` of the repository whose `db/` directory
holds the migrations, with `verify-db.sql` beside them as `db/verify-db.sql`.
Then:

```sh
# slots 1 to 4, on a merge that touches db/**
git push origin main

# the contract step, by hand, once the application is out everywhere
gh workflow run db.yml -f contract_version=1.3
```

`verify-db.sql` on its own, which is the half worth running first and needs no
CI at all:

```sh
export NODE1=... NODE2=... NODE3=...
for n in "$NODE1" "$NODE2" "$NODE3"; do
    echo "== $n"
    psql -X -h "$n" -d app -v ON_ERROR_STOP=1 -f verify-db.sql
done
```

## What to look for when it is run

- **Section 1 giving a different version or revision on different nodes.** That
  is a roll that did not finish, read from the only table that records it, and
  it is more useful than anything else the file prints.
- **`blocking_rows` greater than zero in section 2.** A `yt:failed` row blocks
  the next migration by design. Resolve the node or abandon the migration
  explicitly, and never clear the row to unblock the pipeline.
- **Section 3 naming a blocking pid during the window.** The article's own
  remedy is a quick restart of the application to release the lock, or killing
  the blocking process, so that one process falls over rather than the whole
  application. On a cluster that advice is untested, and this query only
  reports.
- **Any row at all in section 4 or section 5.** A `NOT VALID` constraint or an
  invalid index is a migration that half succeeded, and both are silent
  otherwise.
- **The `verify_db` job's summary disagreeing between nodes.** The job prints
  and warns and does not fail. What it should do instead is the open question
  this directory exists to name, and a run that produces a real disagreement is
  the material for answering it.
- **Whether the `plan` page carries any compatibility verdict.** It should not,
  today. If one appears, gap 7 has been closed and this directory's approval
  job is out of date.

## What it cannot show

- **Any of it running.** Nothing here was executed: no workflow run, no node
  answered, no row was printed. The file is a workflow and a query file, and
  that is all this directory claims.
- **What verify means on a cluster.** This is the gap, not an omission. The
  article's checks are a single database's; no source says what verifying the
  database consists of across six nodes, nor what a CI should do with four
  nodes agreeing and two not. The `verify_db` job is deliberately
  non-authoritative for exactly that reason.
- **Exercising the old code's main paths.** The article's phase one includes it
  and no script here does. No source describes it for a cluster, and a smoke
  test written for the book would be an invention in the one place the chapter
  is weakest.
- **The application's own release.** The `app` job's step says so rather than
  pretending to deploy something.
- **The two-phase and blue-green sequences beside the four slots.** They are
  written for one database and one application server, so they are not the
  cluster's roll, and nothing of them is in `db.yml`.
- **That application code and database version are checked against each
  other.** The article closes by requiring it; the cluster has no such check,
  and it goes to the two reserved chapters along with restricting a rollout.
  `ex/p2/11-versioned-r/` is the nearest thing in this part: a version comment
  in a function body, so an operator can read which code version a given
  database runs.
- **Recovering from a roll that succeeded and was wrong.** Nothing reverses an
  applied version, so the only move is a new forward version. No chapter of
  this part is assigned the question.
- **A measurement of anything.** No timing, no duration, no count. The chapter
  prices none of this and neither does this directory.

## Source

`yt-cluster/sge_worker.md` section 5, *From an outside CI*, for the cluster's
own slots - the `yt:roll` row before the app, waiting on the message or the
rows, then deploying the app, a `failed` message stopping the release, only a
backward-compatible change before the app, and the contract step as its own
roll after the app is out - and *A CI's plan, review and roll* with the sample
`db.yml` that `plan`, `roll` and `contract` here are taken from, including the
`C sge_role` grants, `yt_sge_request`, `yt_sge_rows`, the
`<history>_check_groups` view, the one-node rule and the polling. Section 7 for
the `yt:` message table `verify-db.sql` section 2 reads against, and for
`yt_info('E')`'s `sge` row. Section 9 for the agent's invariants, including
never clearing a `yt:failed` row to unblock yourself, and for the
classification stated before a roll starts. Section 12, gap 7, for nothing on
the plan path carrying the verdict, and *Later* for the digest marks that are
not built.

`sge/README.md` for the two categories in the tool's own voice, which is the
text the approval job prints the substance of.

`cap/p4old/06`, *A proper CI/CD*, for the four slots and their three benefits -
less downtime because the database can change without stopping the
application, credentials the application never holds, and the order being
database, verify the database, application, verify the application - and for
the case against a reverse script. `cap/p4old/04`, *Two-phase deploy*, for
phase one ending in reading the logs and the recorded version and exercising
the application's main paths with the old code against the new schema, for the
three named failures - locks, constraints, uniqueness - and for the blue-green
sequence beside it. Both are a design position and worked practice under the
product's older name, for one database with no cluster and no replication, and
no figure in either is a measurement.

Chapter 2.11 for the argument, chapter 2.10 for the plan a reviewer reads and
chapter 2.13 for the roll itself. `ex/p2/10-plan-page/` for the artifact the
approval job's reviewer is actually looking at, `ex/p2/11-classify/` for the
verdict the page does not carry, `ex/p2/11-three-rolls/` for the contract job's
other end, and `ex/p2/09-git-source/` for the commit a row may name.
