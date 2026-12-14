---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "11"
order: 211
title: "Backward compatibility: the rule that matters"
permalink: /cap/2/11-backward-compatibility-the-rule-that-matters/
---

# 11. Backward compatibility: the rule that matters

> A single database has two schemas, the one before a migration and the one
> after. A cluster has a third, and it lasts as long as the roll. Everything
> here follows from that: two categories of change are safe to roll and there is
> no third; five shapes break the nodes that have not migrated and the ones that
> have at the same moment, and a sixth changes what an already shipped data file
> means; expand and contract is three rolls, and its contract step is the one
> the cluster's own extension got wrong first. Replication is stricter than
> reading, which is the cluster's addition to a rule as old as deploying against
> a running application. What this chapter will not do is price any of it: no
> source gives the length of a mixed window, the share of writes that fail
> inside one, or a SQL state an application could branch on.

## The mixed window is the mechanism, not a transient

While node 3 of 6 is migrating, three nodes have the new schema and three have
the old one, and application traffic is being served by both. There is no window
in which that is untrue, and shortening it does not make an incompatible change
safe. The subsystem states this as its one rule, then says the long version of
it is the rule in this chapter.

The window is structural. DDL deliberately does not travel the row-replication
path: replication carries row changes between nodes that already agree on a
schema, and there is no row in `CREATE INDEX`. A migration is therefore a second
distributed protocol beside the first - chapter 01's argument - and one `ALTER
TABLE` on one node is a divergence rather than a step towards agreement. All of
that is **shipped**. Telling every node at once is a setting that compresses the
interval without removing it; chapter 13 owns the roll, its order and that mode.

So the question is which changes may be put through a window that cannot be
closed.

## Two ways to be safe, and there is no third

The rule is older than the cluster that now enforces it. In the author's own
account of taking a database from a pet project to production - one database, no
cluster, no replication - backward compatibility is already the absence of
incompatible changes, with renaming tables and columns, and converting a string
to a number, a date or a boolean, excluded by name, and widening a string or a
number noted as quite acceptable. That is a **design position** carrying no
date: the article names the product by its older name and reasons about one
database, so the ordering rests on that frame rather than a timestamp. The
replication constraint later in this chapter did not invent the rule. It removed
the option of ignoring it.

Every migration rolled across a cluster has to satisfy one of two conditions.

**(1) The change is backward compatible.** Old code runs unchanged against the
new schema:

- adding a **nullable** column;
- adding a table, an index, a view;
- widening a type (`varchar(50)` to `varchar(200)`, `int` to `bigint`);
- adding an optional function parameter.

The subsystem's own comment on that list is that it should be the overwhelming
majority of migrations.

**(2) The code is schema-adaptive.** It detects which shape it is talking to and
handles both. Required when a change genuinely cannot be made compatible, and
the adaptive code is deployed **before** the migration, never with it.

There is no third condition. A change that is neither is not a roll, and the
classification gates the start of one rather than appearing in a release ticket.
Both categories are **shipped** as stated rules of the integration and of the
tool, in the same words. Three of the first list's four shapes are also
**tested** against live databases, in the library the tool is built on: one
schema is made, then a version that adds a nullable column, widens a type and
adds an index is applied in place with the rows kept, and the same version run
again has nothing to do - on PostgreSQL, on SQLite and on MySQL, in a committed
test that a build gates. Nothing tests the fourth, an optional function
parameter.

<figure>
<img src="/cap/img/p2-11-five-rules.svg" alt="the two safe lists and the five breaking shapes over one table, each of the five carrying the question it asks">
<figcaption><b>Figure 2.11.1.</b>
The two ways to be safe and the five shapes that are neither, over one table:
every change in the first two bands asks nothing of a person, and every one of
the five asks a question only deployed application code can answer.
</figcaption>
</figure>

## Five changes break both halves of the cluster - and a sixth breaks a data file

Five shapes are named as the changes that are neither:

- dropping a column still read;
- renaming a column or a table in place;
- adding `NOT NULL` without a default;
- narrowing a type, or tightening a constraint against existing rows;
- changing a function's signature in place.

The symmetry is what makes this a rule rather than a list of regrets. On a
single database an incompatible migration breaks the old code, and the
mitigation is to deploy the new code immediately after. On a cluster the same
change breaks the nodes that have not migrated **and equally** the ones that
have: the un-migrated because the structure they are asked about no longer
exists, the migrated because their writes now name something their peers refuse.
Both halves are wrong at once, so no deployment order rescues it.

<figure>
<img src="/cap/img/p2-11-both-halves.svg" alt="one database against a cluster, the same incompatible change breaking one half and then both at once">
<figcaption><b>Figure 2.11.2.</b>
The same incompatible change, twice: on a single database it breaks the old code
and deploying the new code immediately after is the mitigation; on a cluster it
breaks the un-migrated nodes and the migrated ones at the same moment, and the
enumeration of deploy orders says which of the five that is strictly true of.
</figcaption>
</figure>

The list is **asserted** - the project's own statement, restated as the author's
position in the article series, with no source showing an application break on
one of the five. Two of them have a mechanical mirror in the generator, chapter
05's subject: a narrowed type is refused unless the migration options include
`with_size_cut`, and `NOT NULL` is never added to an existing column.

The sixth case is not a schema break at all. Changing a column's nullability
silently changes what an already shipped CSV file means, because CSV cannot
distinguish an absent string from an empty one and the escaping that recovers
the difference is applied only to a nullable text column. Under `NOT NULL` to
`NULL` the word `NULL` in the file begins loading as SQL NULL; under `NULL` to
`NOT NULL` the same word loads as the three-character string. That still holds
in the current build, where escapability is computed per column from the live
catalog and the YAML at load time. And because a data file's history row is
keyed by the file's name and gated on its checksum, an unchanged file is never
loaded again - so two nodes that loaded it either side of the flip keep
different values. That step is **derived**, no test covers it, and the ETL path
is chapter 08's.

## The classification is a human obligation, and the tool says so

`sge` cannot make the classification, and the documentation says so in those
words: whether a column is still read is a fact about application code, not
about the database. The obligation sits outside the tool, which states it as an
invariant for an agent working unattended - never assume a migration is backward
compatible, and if you cannot show it falls in category (1), say so and stop.
The classification is also to be stated in the report before the roll starts.
"Adds a nullable column - category (1), backward compatible" is the kind of
sentence the instructions ask for.

Nothing on the plan-review-apply path carries that verdict today. It is a
recorded gap in the integration's own analysis: compatibility is left to the
reviewer, and a contract step reads like any other statement. Marking the
statements that are not backward compatible in the plan digest is listed as
later work and is **not built**.

A verdict can also be taken from the schema rather than from the script: `sge
diff` compares a snapshot taken before a migration with one taken after, judges
the difference by the rules above and names what is not compatible - **shipped**
in `sge` 2.6.0, published 2026-12-02. One limit of it belongs here even though
its mechanics do not: a snapshot holds no CHECK constraint, function, trigger,
view query or index expression, so a function signature changed in place, one of
the five, is outside anything a diff can judge. It judges the schema; whether the
code still reads a column stays a person's business. Chapter 09 owns the snapshot
and the diff, chapter 11 the plan a reviewer reads, and the two reserved chapters
the verdict's use in restricting a roll.

*Example: `ex/p2/11-classify/`.*

## Expand and contract: three rolls, and a contract step that is a script

The standard way out of the five shapes is three rolls, each individually safe.

1. **Expand.** Add the new column alongside the old one. Backward compatible by
   the first list, so it rolls node by node under traffic.
2. **Deploy code.** The application writes both columns and reads the new one
   with a fallback to the old. Backfill happens here.
3. **Contract.** Drop the old column, once nothing reads it - compatible by then
   because the column is genuinely unused, which is a fact about the
   application's code and is why the second roll has to be finished rather than
   merely started.

A rename is expand and contract with a copy in the middle. It is never a rename.

The contract step is always an explicit versioned script, `V...sql`, never a
declarative YAML schema, and both reasons are properties of the shipped tool.
The YAML only adds and amends - SQL or a constraint on an existing column
produces no `ALTER TABLE`, a foreign key is expressible only as SQL, and nothing
in a declaration drops a column, which is chapter 05's subject. And the schema
gate holds a column one node still has out of comparison until the drop has
rolled everywhere.

Step 2's quiet half has no source behind it. Backfilling a new column at size on
a running cluster is described nowhere in this material, and no chapter of this
part owns it.

<figure>
<img src="/cap/img/p2-11-three-rolls.svg" alt="expand, deploy and contract on one timeline, with the two stops and the step that has no source">
<figcaption><b>Figure 2.11.3.</b>
Expand and contract is three rolls and two stops: the declaration that adds the
column, the application release that has to finish rather than merely start, and
the versioned script that drops the old column - with the backfill inside the
middle step marked as the one piece this material does not describe.
</figcaption>
</figure>

*Example: `ex/p2/11-three-rolls/`.*

## Backward compatible is about reading; replication is stricter

Backward compatible, in the ordinary sense, is about reading: old code runs
unchanged against the new schema. On a cluster replication is stricter, and this
is the rule a single-database background will not have prepared a reader for.

A row carries every column of the node it was written on, and **a member never
drops a column it does not have** - decided 2026-10-12, strict. So once a node
has the new column, even a nullable one the application never sets, a write
there reaches members lacking it as a statement naming a column they do not
know. They refuse it, and the write fails with `party short` or `no response
from any nodes`. A write originating on a node that has not migrated names only
columns every member has: it commits, and replicates to the migrated nodes too,
where the column's `DEFAULT` fills. That asymmetry is the whole of the mixed
window's behaviour, and it is **shipped**.

<figure>
<img src="/cap/img/p2-11-write-asymmetry.svg" alt="a party of six with one new column, the write from each side, and the failing share climbing across the roll">
<figcaption><b>Figure 2.11.4.</b>
Replication is stricter than reading: a write from a node that has the new
column is refused by every member that lacks it, a write from a node that has
not migrated commits and fills the `DEFAULT` on the ones that have, and the
share of origins that cannot write climbs to five of six just before the roll
ends.
</figcaption>
</figure>

Two things hold and both are **tested**: a failed write leaves nothing behind on
any node, and nothing fails once every node has the change. The mixed-window
script records the id of every write that failed during a roll, then asserts
that no node holds a row for any of them.

So for the length of a roll the operator has two moves, both named by the
subsystem: pause writes to the table being changed, or let the application
retry. A roll of a table nobody writes to is unaffected, and there is no
cluster-side quiesce of a single table. The author's own practice adds a third,
as a **design position** for one database - a read-only maintenance mode entered
without closing the application or its connections.

The strictness has a designed relaxation, and the two are different things. In
the rollout change request, decided 2026-12-01 with nothing built, a member that
has not migrated would drop the columns the roll's diff names as new, but only
while the row holds that column's default or NULL, a write setting anything else
staying refused until the roll ends. Expand, then use. That is **design**, owned
by the two reserved chapters. Shipped today is the strict rule, with no setting,
flag or mode that relaxes it.

The schema gate is easily mistaken for protection here: it stops the comparison
of a table whose nodes disagree, not the writes to it, and its mechanics belong
to chapter 14 and the reserved compatibility chapter. What no source gives is
the magnitude - how many writes fail across a real mixed window, for how long,
and what a retry loop costs. Nor is the failure a SQL state: it arrives as
outcome text, so there is no code to branch on.

*Example: `ex/p2/11-write-asymmetry/`.*

## The column the extension kept counting

The release that decided the strict rule also fixed its mirror image inside the
cluster's own extension, and the defect is this chapter's argument in miniature.

A dropped column does not leave a PostgreSQL table's tuple descriptor. It stays
there marked as dropped, renamed to a placeholder of dots, NULL in every row.
The extension's trigger built its column list from that descriptor and sent the
dropped column along with the live ones, so every member's statement named it,
and the placeholder parsed as a syntax error at the dots. After one `ALTER TABLE
... DROP COLUMN`, no write to that table committed anywhere. The fix skips a
dropped attribute in both the column list and the values; values are keyed by
attribute number, so every remaining column stays addressed as it was.
**Shipped**, published 2026-10-13, in the release whose other entry is the
no-drop decision of the day before.

So the contract step was the dangerous one in the cluster's own code as well as
in the application's: a drop that is backward compatible for every reader of the
table was not backward compatible for the path that carries the writes.

## The deploy order has four slots, not two

Keeping the code that changes the database apart from the application's own code
buys three things in the author's account, and the third is the one this chapter
needs: less downtime, because the database can change without stopping the
application; credentials the application never holds; and more safety, because
the order is not two steps but four - database, verify the database,
application, verify the application.

The verification steps are not decoration. Phase one ends by reading the logs
and the recorded version and exercising the application's main paths with the
old code against the new schema, and the failures it looks for are named: locks,
constraints, uniqueness. All of that is a **design position** written for one
database.

The cluster's own slots are shipped and there are fewer of them. Only a
backward-compatible change goes before the application release; schema-adaptive
code goes before its migration and never with it; the contract step is its own
roll, after the application is out; and a failed roll's message stops the
release rather than letting it proceed onto a half-rolled schema.

<figure>
<img src="/cap/img/p2-11-four-slots.svg" alt="the author's four deploy slots against the cluster's four, with the missing verify slot drawn as a hole">
<figcaption><b>Figure 2.11.5.</b>
Two sets of four slots, and they are not the same four: the author's
single-database order is database, verify, application, verify, while the
cluster's shipped order is a compatible roll, hearing the end, the application,
and the contract step as its own roll - so the two verify slots have no
counterpart at all.
</figcaption>
</figure>

What the four slots lack is a cluster definition of verify. The article's checks
are a single database's, and no source says what verifying the database consists
of across six nodes, nor what a CI should do with four nodes agreeing and two
not. Its closing requirement, that application code and database version be
checked against each other, goes to the reserved chapters; and the two-phase and
blue-green sequences beside it are written for one database and one application
server, so they are not the cluster's roll.

*Example: `ex/p2/11-deploy-gate/`.*

## Code that ships with the schema

Category (2) says the adaptive code is deployed before the migration, never with
it. There is a case where that is impossible: PL/pgSQL that lives in the
database and ships in the same migration run as the schema change. A trigger
function uses its table's context, so the schema change and the function change
are one unit, and there is no before for them to occupy.

The author's answer is to bind them deliberately in one version rather than
pretend they are separable. A repeatable script has two usable forms, and the
versioned one is for this case: if the body uses fields that will appear in 1.1,
the file is copied under a new name rather than edited in place. Two obligations
come with it, stated as rules - keep backward compatibility in repeatable
scripts, and mark the body with a version and a ticket comment so an operator
can read which code version a given database runs. The first is this chapter's
obligation applied to a function body while some callers are still on the old
release.

The mechanism underneath is chapter 03's: a repeatable script runs when its
recorded checksum differs, the version is the outer loop, and the order inside
one version puts the function body after the schema. One consequence is
**derived** and stated by no source: that ordering holds inside one node, and
nothing orders a body's arrival across nodes, so the mixed window applies to
code in the database exactly as it applies to the schema.

The one rollback-like move for a function body follows from the same mechanism -
make the recorded checksum differ and the previous body redeploys - and it is
impossible if the schema moved without a version number. No source documents
clearing a checksum as an operation, so it is the author's position and not a
feature.

*Example: `ex/p2/11-versioned-r/`.*

## The order is one-way, and the reverse script is the dangerous one

Expand and contract has a direction, and the direction is a deploy-process rule
rather than a schema rule. Once the application that needs the new column has
shipped, reversing the schema does not make that application slow. It breaks it.
And the data written into the new column since the roll is destroyed by the
reverse script, which is the part no amount of testing recovers.

Three arguments come with it. A reverse script has to be tested as thoroughly as
the forward one, including whether it deletes something still needed - and on a
test database a wrong deletion is neither critical nor noticeable, while on
production it is both and is found too late. A reverse run by hand invites the
wrong version number, 1.0 typed where 10 was meant. And the honest substitute is
backup, deploy, restore: worth having, worth testing and worth practising.

The tool's own limit is narrower and is cited from its documentation:
transactional changes with rollback inside a script, or a configurable
non-transactional mode. Nothing reverses an applied version, so after a roll
that succeeded and was wrong the only move is a new forward version. The rest of
this section is a **design position**. The comparison with the frameworks that
do offer an undo path is chapter 02's, and recovering from a roll that succeeded
and was wrong is a question this part does not yet assign to anybody.

## What is tested, and the one test that is not in the nightly

Two public scripts carry this chapter's cluster evidence and they are not
equally available. `38_sge_worker.sh` runs a roll end to end in the nightly,
with nodes killed, paused and cut off during it and writes going on beside it,
in about twelve minutes on the container fixture. It is the roll's test rather
than this rule's, and chapter 17 reads it in detail.

`32_schema_change.sh` is the test of this chapter's subject: nine assertions
covering every node's schema before and after, writes across the mixed window
from both sides, the gate reporting the window and clearing, the new column
replicating, then a second roll adding an index and a `NOT NULL` column with a
default, and finally the contract step. It is **held out of the automated group
run** on the owner's call of 2026-10-12, until a TCP-attached spare node stops
missing rows committed during a roll, and is run by hand on a running fixture
meanwhile. That hold still stands: the note is in `run_a.sh` as of 2026-12-02.

Two things have landed on the single-database side since, and they are not the
same kind of thing. The shapes of category (1) now have a committed test:
`tests/e2e_evolve.rs` in the library the tool is built on makes a schema, applies
a version that adds a nullable column, widens a type and adds an index, checks
that the rows survived, then runs the same version again and finds nothing to do
- once on PostgreSQL, once on SQLite and once on MySQL. A build gates it, because
`ci.yml` installs PostgreSQL in both matrix cells and in the coverage job and
`e2e.yml` adds the SQLite and MySQL features and a MySQL service, so all three
engines are reached. The tool's own end-to-end harness is the other thing:
`e2e/run.sh` with `.github/workflows/e2e.yml` rolls a schema node by node across
three nodes and checks `sge diff`'s verdict on the snapshots either side, and it
is part of `sge` 2.6.0, run `46928947673` on its release push. It asserts two of
the verdict's rules, a narrowed type refused and a nullable column allowed, and
nothing else in this chapter rests on it.

So the strongest honest status for the three-roll sequence is tested by hand on
a running fixture, not gated by a build. Nothing in the article series is a
test, and no screenshot in an article is a measurement.

## The claim that is ahead of the code

Everything above is about shape: which columns exist where. The harder question
is about order, and it is **not built**.

Pillar 19 of the product page states that each migration is ordered against
ordinary writes on every node of the cluster, because otherwise the nodes stop
agreeing about what their data means. The integration's own document says the
current integration does not address ordering against in-flight DML, and gives
the instruction that follows: do not roll a schema change through a cluster
under heavy write load on the tables the migration touches. The design analysis
behind the claim calls ordering against DML the whole correctness problem, in a
file headed as analysis with nothing implemented.

That is this rule's limit rather than a separate subject. A migration landing on
the wrong side of a subterm does not corrupt rows, it corrupts their meaning, on
some nodes and not others, so a change that passes every classification here can
still be wrong about when it happened. Chapter 17 carries the discrepancy as
status.

## What rests on a single database

The deploy process in this chapter is the author's design position, worked on a
single database. The four slots, the one-way order and the versioned-code answer
come from articles written under the product's older name, for one database with
no cluster and no replication. Nothing shows database, verify, application,
verify executed against a rolled cluster, and this chapter does not print it as
practice.

## What follows

Chapter 13 is the roll itself: the request row, the per-node children, the order
that puts the leader last, and the all-at-once mode named above in one sentence.
Chapter 14 is checking state across every node and recovering a roll that
halted, and it owns the schema gate - whose three-valued verdict and
`with_size_cut` asymmetry go on to the two reserved chapters on restricting a
rollout and on checking that nodes and versions are compatible, along with the
requirement that application code and database version be checked against each
other. Chapter 15 is how a server function declares the schema version it
requires, which is category (2) moved inside the database. Chapter 08 is the
data file whose meaning a nullability change moves, and chapter 02 the framework
comparison this chapter does not make. Chapter 17 is the ledger of what a public
check verifies and what is not wired. And Part 1 chapter 22 is the same
three-step shape applied to data rather than structure: dual write, backfill,
flip.

## Examples

One is **verified** - a trigger function bound to its schema change by a
version number, the repeatable file copied under a new name rather than edited.
Two are **simulated** and ran here: eleven candidate changes over one schema
put through the reading rule, the deploy-order enumeration and the cluster's
write rule, and the write asymmetry at its smallest and then across a whole
roll. The other two are **illustrative**, one column moved in three separate
rolls and the deploy gate as one workflow, both written for the lab and not
run. `ex/README.md` defines the classes.

- `ex/p2/11-classify/` - the two safe categories and the five breaking shapes as
  a checklist over one schema, each stated as the question a person has to
  answer, then the same shapes put through `sge diff` on two snapshots of a
  staging database, so the tool's verdict and the hand classification can be
  read side by side - including the one shape the diff cannot see.
- `ex/p2/11-three-rolls/` - expand, deploy, contract on one column as three
  separate rolls with the history rows of each, the contract step written as a
  versioned script, and every node's schema compared after the drop.
- `ex/p2/11-write-asymmetry/` - the rule at its smallest: one nullable column
  added on one member of a party, a write from each side of the window, the
  refusal's text, and the check that the failed write left no row anywhere.
- `ex/p2/11-deploy-gate/` - the four slots as a CI job, with the cluster's own
  slots mapped onto them and the verification steps marked as the
  single-database checks they are.
- `ex/p2/11-versioned-r/` - a trigger function bound to its schema change in one
  version: the repeatable file copied under a new name rather than edited, the
  version and ticket comment in the body, and the order that puts the body after
  the columns it uses.

## Sources

Project material:

- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - this chapter's spine. Section 6 has the one rule, both
  categories, the five shapes, expand and contract, and writes while it rolls;
  section 9 the agent's invariants, section 5 the cluster's deploy slots,
  section 10 the ordering that is not built, section 12 the gap that nothing on
  the plan path carries the classification.
- `sge/README.md` - the same rule in the tool's own voice, the
  deploy-by-definition restriction notice, the rollback limit, and the execution
  order repeatable scripts sit in, with `sge/examples/sql-and-yaml/` as its
  layout. `schema_guard/agent.md`'s generated-DDL table: a narrowed type refused
  unless `with_size_cut`, `NOT NULL` never added to an existing column.
- `sge/rollout.md`, designed 2026-12-01 with nothing built - items 1 and 7 the
  designed relaxation of the strict rule, its *Today* section the shipped half,
  and its closing *Built in sge (2.6.0, 2026-12-01, published 2026-12-02)*: `sge
  diff`, its verdict rules and what a snapshot cannot hold, shipped in the tool.
  `sge/version.md` line 1 is `sge` 2.6.0.
- `yt-cluster-lite/tests/release-notes/1.18.86.md`, published 2026-10-13 - the strict
  no-drop decision of 2026-10-12 under *Changed* and the dropped-column defect
  under *Fixed*, whose code and record of the failure mode are in
  `yt-cluster-lite/ytpgc/src/yt_cluster.c`.
- `yt-cluster-lite/tests/topology/32_schema_change.sh`, whose header states the write
  rule in full, with assertions S1 to S9; `38_sge_worker.sh` for the end-to-end
  roll; `run_a.sh` for the hold of 2026-10-12; `topology/README.md`.
- `yt-cluster/rdbm.md`, 8.9 K, 2026-09-19, headed as analysis with nothing
  implemented - ordering against DML as the whole correctness problem.
  `yt/pillars.md` pillar 19 is the claim side.
- `cap/p4old/`, the author's article series: 04 for compatibility defined on a
  single database and the two-phase deploy, 06 for the four-slot gate and the
  case against a reverse script, 03 for versioned against editable repeatable
  scripts and the checksum as the only rollback-like move, 07 section 1.1 for
  the NULL conversion table. All four are design position and worked practice
  under the product's older name; no figure in them is a measurement.
- `sge/src/dbm_etl.rs`, `sge/src/dbm_log.rs` - that the conversion table still
  describes the current build: escapability per column from the live catalog and
  the YAML, and a data file's row keyed by name and skipped on an unchanged
  checksum.
- `schema_guard/tests/e2e_evolve.rs`, committed - one schema's life on each
  database: made, then a nullable column added, a type widened and an index added
  in place with the rows kept, then the same version with nothing to do, on
  PostgreSQL, SQLite and MySQL. `schema_guard/.github/workflows/ci.yml` installs
  PostgreSQL in both matrix cells and in the coverage job, and `e2e.yml` adds the
  SQLite and MySQL features and a MySQL service, so all three are reached.
  Against it, `sge/e2e/run.sh` and `sge/.github/workflows/e2e.yml`, which would
  roll a schema node by node across three nodes and diff the snapshots either
  side: part of `sge` 2.6.0, run `46928947673` on its release push; nothing here
  rests on them beyond the two verdict rules they assert.

To verify before publication: the length of a mixed window on a cluster of a
stated size, and the count and rate of writes that fail across one, neither of
which any document gives. Whether the failure has a SQL state an application can
branch on. Whether the TCP-attached spare's missing rows are resolved, which is
what would put `32_schema_change.sh` back in the nightly group run - as of
2026-12-02 it is still held out and `run_a.sh` still carries the note of
2026-10-12. Whether the author stands by the four-slot gate, the one-way order
and the versioned-code answer as stated here for a cluster, given that all three
are worked on a single database. Whether a function body's arrival across nodes
is ordered by anything, which is an inference here.

<!-- nav -->
*[&larr; 2.10 Dry run, plan, approval](10-dry-run-plan-approval.md) &middot; [up: Part 2](00-part.md) &middot; [2.12 Why schema is the hard part of high availability &rarr;](12-why-schema-is-the-hard-part-of-high-availability.md)*
<!-- /nav -->
