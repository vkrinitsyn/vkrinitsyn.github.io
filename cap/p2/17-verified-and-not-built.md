---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "17"
order: 217
title: "Verified, and not built"
permalink: /cap/2/17-verified-and-not-built/
---

# 17. Verified, and not built

> Part 2 has made claims; this chapter asks what checks them. The answer is
> uneven, and the unevenness is the finding. A roll across a running cluster is
> covered end to end by one nightly script with twenty-seven assertion groups,
> of which exactly one argues correctness and the rest guard against regression.
> A live database migrated into a cluster is covered by 145 checks on the real
> package. The generator's sixteen example directories are covered by nobody but
> a person who runs them. Against that the chapter publishes what is designed,
> asserted, parsed and ignored, or not built at all - including the problem the
> design itself calls the real correctness problem in a cluster, which has no
> check because nothing orders it. No source times a roll, so no figure for the
> mixed window appears here.

## A claim is worth checking only if it can fail

Written as propositions a check could falsify rather than as features, this
part's chapters assert that: a schema change applied to a running cluster leaves
every node on one schema, every acknowledged write on all of them, and no row on
some nodes only (chapter 13); a declaration adds and amends and never drops, so
a contract step has to be an explicit versioned script (chapter 05); a roll that
halts halfway can be read and finished from rows in a table (chapter 14); an
`rppd` function states the schema version it needs and a mismatch is refused
(chapter 15); one declaration deploys against PostgreSQL, MySQL and SQLite
(chapter 16); and - the one this chapter owns - a PostgreSQL server with an
application writing to it becomes a cluster node by node, without downtime and
without losing or inventing a row.

Two of the part's claims are not this chapter's to check, because they are not
claims about anything built. Restricting a roll to the cluster, judging whether
nodes and versions are compatible, and acting on a verdict that says they are
not, are the subject of two reserved chapters, and every line behind them is
**design**. The part runs to seventeen numbered chapters with two more reserved:
nineteen planned.

<figure>
<img src="/cap/img/p2-17-proposition-estates.svg" alt="six propositions as rows, with where each one's named check lives and how strong it is">
<figcaption><b>Figure 2.17.1.</b>
Part 2's claims written as propositions a check could falsify, against the
evidence that exists for each. Two are covered by the roll's own file, one by
the migration suite, two by the generator's own CI - one of those resting on a
single live trial with no suite behind it - and one has nothing to falsify,
because the column it is about is read by nothing.
</figcaption>
</figure>

## Four estates of evidence, and the nightly reaches three

The evidence comes from four places, gated four different ways, and that
distribution matters more than any single figure below.

**The topology scripts.** `topology-1` to `topology-4` and `topology-py`, run
nightly against a seven-node container fixture, their line coverage counted.
This is where the roll's evidence lives.

**The package suites.** `lxc/` installs, purges and reinstalls the real package
in a disposable container; `migrate/` carries a running database into a cluster.
Both are in the nightly, and `migrate` is named on the list of suites the
coverage measurement does not count: it installs the package the way an operator
does, and no measurement can list what its containers run.

**The generator's cargo tests, through two gates.** The unit tests alone run
inside the nightly, as the `deps` suite, which tests each of the owner's own
projects whose crates the cluster builds from crates.io, and only when that
project's code has changed. The run of 2026-12-01 is what that looks like from
outside: `sge` among the changed repositories, its 150 library tests passed, one
of the binary's ten failed - an assertion about the banner, against the string
the tool prints at 2.6.0 - the suite failed, and the run published nothing. The
whole `cargo test`, integration tests included and each of those starting a
throwaway PostgreSQL of its own, runs separately in that repository's own CI
under `cargo llvm-cov`: 93% of the lines of `src/`, a line-coverage ratio over
one repository's source measured on each push by that one workflow, badge drawn
from `lcov.info`. The workflow sets no `--fail-under-lines` and says so in its
own comment. It measures; nothing is gated on what it measures.

A second workflow in that repository gates it. `e2e.yml` builds the binaries,
runs every example and every other step of `e2e/run.sh` against real databases in
Docker, and fails under 85% of the lines. It is part of `sge` 2.6.0 and passed on
the release push, run `46928947673`.

**The sixteen example directories.** Gated by `e2e.yml`. All sixteen carry a
`test.sh`, all assert by `diff` against a committed fixture, `test-all.sh` runs
them in turn and `test.sh` starts a Docker `postgres:14` for each. None of the
other six workflows in that repository - apt, audit, coverage, sbom, scout, trivy
- invokes either script; the seventh, `e2e.yml`, runs all sixteen as step E1 of
`e2e/run.sh`, so **tested** there means a build ran them against the committed
expected output, as it did on the 2.6.0 release push.

*Example: `ex/p2/17-estates/`.*

<figure>
<img src="/cap/img/p2-17-four-estates.svg" alt="four estates of evidence as four columns, each with its gate and what the gate can stop">
<figcaption><b>Figure 2.17.2.</b>
The four estates and the gates over them: the nightly's topology suites, its two
package suites, the generator's tests behind three gates, and the sixteen example
directories. The column widths are the suites' reported check counts; the badges
beneath each say whether the coverage measurement counts it and whether a failure
stops a publish. The one estate the nightly does not reach is the one whose gate
lives in another repository - and since 2.6.0 that gate runs.
</figcaption>
</figure>

## W1 to W27: the roll taken apart assertion by assertion

`38_sge_worker.sh` is the end-to-end case for chapter 13's mechanism, about
twelve minutes on the container fixture, and its header states what it asserts
as twenty-seven numbered groups. By subject rather than in order:

- the configuration itself - module `M` through the sync path, the history table
  and its trigger on every node, a bad row refused at the statement (W1, W2);
- order and origin, from a follower and from the leader (W3, W7);
- a halt and its recovery, the file's largest subject at six groups: who says
  why, a second roll refused, an abandoned roll letting a later version through,
  a node that cannot write its row, a node told again, and a roll of a version
  already done everywhere refused rather than left pending (W4, W15 to W17, W27);
- a worker that dies mid-roll - the origin killed, and `ytserv` killed under its
  `psql` between two scripts (W5, W14);
- a node away with the roll unfinished until it returns, and a node down counted
  as no answer rather than as the same (W6, W21);
- all at once, by cluster and by table while another goes in turn (W8, W9);
- an archive on the origin alone, carried to every node with its tag, md5 and
  size, including after the origin is killed; and git resolved once, each node's
  clone on one commit while the branch moves (W11 to W13);
- the three cross-node compares, a table on one node alone named as the
  difference, and a check refused while a roll runs (W18 to W20, W22, W25);
- the CI's own rights - a bad role name refused at the statement, the grants what
  it needs and nothing more (W23, W24, W26).

The script's text carries 155 distinct assertion labels inside those groups, at
157 call sites - `W27c` and `W27e` each appear twice - and a count of call sites
is a lower bound on a run rather than a figure for it: one inside a loop fires
once per node. The nightly reports the suite, not the script. This one sits in
`topology-2` with one other script, and `topology-2` reported 368 checks, none
failed, on the run of 2026-11-30, whose totals were 8903 passed and 0 failed and
which published 1.21.9. The roll's own share of those 368 is published nowhere.

*Example: `ex/p2/17-roll-assertions/`.*

<figure>
<img src="/cap/img/p2-17-one-argues.svg" alt="twenty-seven assertion groups, twenty-six drawn as regression guards and one as an argument">
<figcaption><b>Figure 2.17.3.</b>
The roll taken apart: twenty-seven groups, 155 distinct assertion labels, and
exactly one group that argues a proposition rather than guarding against a
regression. Bar length is the group's label count; it measures how finely a
subject was cut up and not how much it establishes - W26 has thirteen labels,
and W10, with four, is the one that argues.
</figcaption>
</figure>

## One check argues correctness; the rest catch regressions

Of the twenty-seven, W10 is the only one that is an argument rather than a smoke
test. During a single roll, with writes going on beside it, a node is killed, one
is paused, one is cut off the network and two are taken down together. The
assertions at the end are the shape of chapter 13's whole claim: every node on
the same schema, more than ten writes acknowledged while it ran, every node
holding the same rows, and no acknowledged write lost - that last asserted as a
count against zero, from a log of which write went to which node and when.

Beside it is `32_schema_change.sh`, and its standing has to be stated plainly
because other chapters cite it. It compares, on every node and before, during and
after a roll, every column with its type, nullability, default and position, the
constraints, and the indexes with their names; and it says why triggers are
excluded, since the sync triggers are installed per node by `register_table` and
are not something the nodes are meant to share column for column. It carries nine
numbered assertions.

And it is **held out of the nightly group run**, on the owner's call of
2026-10-12, until a TCP-attached spare node stops missing rows committed during
a roll - its own row-comparison assertions, S7 and S8, on that node. It is run by
hand meanwhile. So it is tested, and it is not nightly, and those are different
facts: a hand-run script asserts what it asserts on the day somebody runs it and
guards nothing in between. The node concerned is defined by the fixture's own
environment as one whose PostgreSQL is reached over TCP, which is exactly why it
can never be Main - a Forever-Spare, in the roster and not in the quorum. Rows
missing there threaten no promotion. They are still missing rows on a copy.

The gate's own script, `86_schema_block.sh`, is in the nightly, and it is where
two numbers get confused. Its header states **five** numbered assertions. Its run
record is **ten** checks - seven `ok` calls and three `check` calls - and the
suite's own plan records it as 10/10 PASS. Five is what the script sets out to
establish; ten is what a run of it reports. Publishing either as the other makes
the gate's coverage look like something it is not.

*Example: `ex/p2/17-nemeses/`.*

<figure>
<img src="/cap/img/p2-17-five-and-ten.svg" alt="three test scripts, each with its header count beside its run count and its standing in the nightly">
<figcaption><b>Figure 2.17.4.</b>
Three scripts over the same mechanism, three different things a number can
mean. A header count is what a script sets out to establish; a run count is
what a run of it reports; and a suite count is neither, because a suite holds
more than one script. Publishing any of the three as another makes a gate's
coverage look like something it is not.
</figcaption>
</figure>

## The migration in: 145 checks, 31 minutes, on the real package

The strongest evidence in this part is not about a roll. It is the suite that
takes an ordinary PostgreSQL server with an application writing to it and turns
it into a cluster.

The conditions travel with the figures. Ubuntu 24.04 LXC containers;
PostgreSQL 18 from apt.postgresql.org; the real `.deb` installed by `ytctl
--batch` through systemd, with one genuine PostgreSQL restart on the first node
because `max_prepared_transactions` starts at its default of 0. Four nodes join
one at a time, each from a dump of the one before it, while every node already
in the cluster keeps writing; a fifth is added the other way, by physical copy.
Then the leader's `ytserv` is restarted to force a new term, the traffic stops,
and every node's database is compared with every other's. Each writer sends 1500
rows, one a second.

The nightly records that suite at 145 checks passed, 0 failed, 31 to 36 minutes,
in 23 runs from 2026-11-14 onward, green in every one. The count is not a
coverage figure: `migrate` is exempt from the coverage measurement by name, so
those checks establish that the procedure worked, not what share of the code they
exercised. The workspace figure that does exist is a different measurement again:
93.6% of 73,941 lines for the daemon, taken on 2026-11-28 against version 1.21.7
and published by crate and by suite, with the migration and Jepsen suites
excluded from it.

## The writers' own logs are the oracle, and a copy has to catch up

What makes those checks worth more than a smoke test is where the expected answer
comes from. It is not a fixture. Each node runs a writer that sends one plain
`BEGIN` / `INSERT` / `COMMIT` a second over TCP with a password, as an
application would and with nothing of the cluster in it, and records what it was
told: `OK`, `ERR` for a clean error where nothing committed, `NOC` where nothing
was sent, or `UNK` where the connection broke mid-transaction and either outcome
is possible so long as it is the same on every node.

The nodes' rows are then judged against that log, and the judgement names three
distinct failures rather than one: **lost**, a row the writer was told had
committed and that is missing; **phantom**, a row the writer was told had not
committed and that is there; and **foreign**, a row from an origin no writer has
or with a sequence number no writer sent. That is an oracle in the sense testing
uses the word - an independent statement of the right answer, produced by the
client rather than by the system under test. The final comparison adds both
tables' digests across every node, the roster count, one term, and one table
never put on the cluster at all, which reaches a new node in the dump alone.

The physical copy is the sharper case, because a backup is taken over an interval
and the cluster commits during it. While the fifth node is added by
`pg_basebackup`, a second load updates a hot table as fast as the leader commits,
each transaction touching one shared row and one of its own out of 20,000. The
checks are then that the copy follows, is in every roster, has a recorded backup
end saying it held at least one of those writes, keeps its divergence count at 0,
loses its copy rows once it holds records of its own, and ends on the same hot
table as everybody else. A copy that merely restored cleanly would pass a weaker
test.

*Example: `ex/p2/17-writer-oracle/`.*

<figure>
<img src="/cap/img/p2-17-oracle-three-failures.svg" alt="a writer's log beside the nodes' rows, with lost, phantom and foreign each marked">
<figcaption><b>Figure 2.17.5.</b>
Why the expected answer has to come from the client. Every node holds exactly
the same rows, so the cross-node comparison is green across the whole figure -
and the writers' own logs still find three distinct failures inside that
agreement: a row told committed and missing, a row told refused and present,
and a row no writer ever sent.
</figcaption>
</figure>

## What the migration test does not run

The operator's procedure names its own holes in the sentence rather than in a
footnote, which is the right place for them. The suite's first server starts with
`max_prepared_transactions` at 0, so it exercises the restart path, and the
install that needs no restart because the setting is already high enough is not
in a suite yet. Enterprise Linux and the PGDG packages are untried: the
`include_dir` line those packages ship commented out, and the service name
`postgresql-18` where the tool restarts `postgresql`. And the way back out is
covered in parts rather than as one run - retirement under load in two suites,
the purge and the `DROP EXTENSION` in a third, with Part 1 chapter 11 carrying
the author's correction on that point. None of the three has a source saying what
covering it would take, so this chapter can name the hole and cannot price it.

## Not built: nothing orders a migration against in-flight DML

The worker's operating instructions list four things as **not built**, and the
second is the one that matters. A migration landing on the wrong side of a
subterm does not corrupt rows; it corrupts their meaning, on some nodes and not
others. The current integration does not address that, and the instruction that
follows is written down: do not roll a schema change through a cluster under
heavy write load on the tables the migration touches. The next section draws the
boundary in one sentence - the worker is enough to roll a compatible schema
change across a running cluster, and not enough to order a migration against
concurrent writes. What would order it exists as analysis, in a file whose own
third line says nothing in it is implemented.

The change request that would close the cluster's half is dated 2026-12-01. Its
tool half is in `sge` 2.6.0: the snapshot's indexes and its mark, a `diff`
subcommand over two snapshot files, the compatibility verdict over that diff with
its rules written out, and a library entry point for the cluster to call; eight
tests in that module exercise the verdict and a ninth covers the command line.

The cluster's half is **design**: the diff found from the roll's own
`rollout-<version>.yaml`, from a kept verdict or from a trial on a follower
paused as a spare; the refusal below `min_cluster_size`; the verdict that refuses
an incompatible roll unless the operator forces it; the forced all-at-once roll
with writes to the changed tables paused; and the rollout gate, `sge_rollout`,
that lets a write which leaves a new column at its default commit on every node.
Chapter 13 describes it. What it does not judge: a version some node has run
already gets no gate, and a default that is an expression, `now()` or a sequence,
is never taken for the value a row holds. Its eight messages are YT-E1950 to
YT-E1957.

## Not built: no way in, and no view out

Two absences get conflated in this part and they are not the same absence. The
first is the way in. There is no HTTP interface: starting a roll takes a database
connection and an insert. The worker's list records it as **not built**, and
chapter 13 has the mechanism.

The second is the way out, and it has had no status until now. The author's own
article series proposes a web application over an external copy of the deploy
history, showing which environment is on which schema version. Nothing serves
such a view. `sge info` answers for one node, as JSON, and the plan, snapshot and
dump texts stay on the node the request row was written on, one row per node in a
local check table. On a cluster the external copy the design rests on is
unavailable by construction: the `logdb*` keys sit under *Not part of a roll* in
the worker's refused-key list and are refused at the statement, while the
environment-variable route into the same settings is a silent bypass the same
section warns against leaving in the daemon's environment. The mechanism itself
is real and has its own example directory in the tool - a single-database
feature, chapter 03's. Status of the cross-environment view: **design**, asserted
by the author, not built; and no source says what it would read on a cluster, so
this chapter states the absence and sketches no route out of it.

Beside those two, the design analysis specifies schema archives, content
addressed and promoted between environments, and deltas for amend. None exists;
a roll carrying a script zip is not that. And one piece was declared and
withdrawn: a `mutate()` RPC left as `todo!()`, so that a peer calling it crashed
the node, removed in `ytserv` 1.1.83.

## The inventory, in one table

The absences read better together than scattered, and each belongs to the chapter
that carries its mechanism. This is a status register, not a second telling.

| absence | status | mechanism belongs to |
|---|---|---|
| An HTTP way in; a roll takes a database connection | **not built**, on the worker's own list | chapter 13 |
| A cross-environment read-out of schema versions | **design**, asserted by the author; unavailable to a roll by construction | here; the log database is chapter 03's |
| A roll's git credentials in the secret store | **not built**, and a deliberate choice with a stated reason: the password never in a row, credentials left as file paths because the row replicates, a token in a git URL refused at the statement | chapter 10 |
| Schema-level `functions:`, `procedures:`, `roles:`, `views:`, `sequences:` | parsed and validated, acted on by nothing - reserved for future usage, in the format's own comment | chapter 04 |
| Masking from production into test and dev | **not built**; the workaround is a masked view the dump reads instead | chapter 08 |
| `rppd_function.required_version` | stored, read by nothing - forcing it is the deploy's job | chapter 15 |
| The remaining options on the MySQL and SQLite binaries; a per-vendor matrix test | **not built**, named as wanted | chapter 16 |
| Schema archives, deltas, promotion between environments | **design**, in a file headed as analysis only | the reserved chapters |
| `mutate()` RPC | declared, left `todo!()`, removed in `ytserv` 1.1.83 | - |
| Ordering a migration against in-flight DML | **not built** | the reserved chapters |

Two rows have a provenance worth naming, because the idea is older than the code
it describes. Putting a function body, or a git link to one, into the schema
structurally, and a regular pushback of schema and data from production into test
and dev with cleaning and obfuscation, are both the author's own, from the
article on deploying code in the database. That article carries no internal date,
so both are a prior statement of intent rather than a dated roadmap.

*Example: `ex/p2/17-not-built/`.*

## Two chapters bounded by their own repository

Chapter 16's claim first. SQLite, embedded through `turso`, and MySQL, through
`sqlx`, have existed since 2.4.0 as a binary each, with the history table on each
target, schemas mapped for the target before deploy, `.sql` files applied by the
database's own client, `--plan` and `--snapshot`. That much is **shipped**. What
is left is in the same repository's task list: the config file, data files,
compare, digest, and the git and zip script sources on those binaries, with their
image and rpm builds. MySQL is recorded as tried on one live MySQL 8.0, with no
suite behind it; Oracle is at the plan stage, and the plan states that an Oracle
binary would ship none of Oracle's own software; a per-vendor matrix test over
the mappings is named as wanted and does not exist. So the honest form of the
claim is one declaration, three engines, with PostgreSQL carrying all the
evidence, MySQL resting on a single trial, SQLite on the embedded use in the
open-source leaf node, and Oracle on nothing.

Chapter 09's next. The tool carries two restriction notices in its own voice,
which is a habit worth more than a feature list: schema and table definitions in
YAML only, a constraint added to an existing column producing no `ALTER TABLE`
and a composite primary key only at create; and, for the snapshot, no `NOT NULL`,
no foreign keys, no `CHECK` constraints, no special SQL. The second notice moved
at 2.6. The snapshot now reads indexes - each column's, one to a column, the
strictest unique one where a column appears in several, an expression and a
`WHERE` clause still unread - and now starts with a mark naming the database's
last versioned script and the tag its repeatable scripts last ran with. The
consequence is this chapter's to record: the limit that made the cross-node
whole-schema compare a `pg_dump` job rather than a snapshot job is narrower than
it was when that choice was made. The worker's gap list still puts indexes among
what the snapshot compare cannot see, and at 2.6 it sees them. The gap is real
and smaller, and chapter 09's limit list needs the same correction.

## What this chapter cannot settle

Four boundaries, and a reader about to quote a green figure should read them
first.

**One lab, one network, one major version.** Every green figure here comes from
four to six nodes in LXC or Docker on the project's own hardware, one network,
one PostgreSQL major per suite. No source records a rolling migration performed
on a production estate by anyone else, nor a failure report from one. A green
badge is strong evidence that the code does what its tests say, and no evidence
at all about an estate.

**A green roll says nothing about compatibility as code reads it.** The schema
side of that question now has an answer in the tool, `sge diff` in 2.6.0, and the
cluster's use of it is **design**. The other half is not a database question:
whether a column is still read is a fact about application code, and the tool's
own documentation says so in those words.

**Some rows in this part are older than the code.** The worker's status table is
dated 2026-11-04 at `sge` 2.3.0 and `ytserv` 1.20, while the tool's version file
opens at 2.6.0 and the nightly published 1.21.9 on 2026-11-30. Every status this
chapter carries from that table is carried with that skew attached.

**The one problem that matters has no check.** Ordering a migration against
in-flight DML is what the design analysis calls the real correctness problem in a
cluster, and there is no assertion about it anywhere - not because nobody wrote
one, but because nothing orders it, so there is nothing to assert. This part
cannot close the way Part 1 chapter 30 did, with every number in one table beside
its conditions. There are almost no numbers here: check counts, suite durations,
and one coverage ratio.

## What follows

The operator keeps doing by hand what no interface does for them: writing a
roll's row, writing a check's row, reading the cluster's status row and the
history table on each node. Chapters 13 and 14 set that work out, and nothing in
this part is waiting on an interface in order to be correct.

The two reserved chapters take the questions this one declined - restricting a
roll to the cluster, judging whether nodes and versions are compatible, and what
to do when they are not. Their source is a change request dated 2026-12-01 in
which the cluster's half is design and the tool's half shipped in `sge` 2.6.0.

Part 5 is then asked to put a face on all of it: a roll watched while it is
halted, a schema version read across environments, the operator's view this part
describes in SQL. Part 5 is itself unsettled pending the no-code work, which is
the right order - a correct mechanism with no interface is a smaller problem than
an interface over a mechanism that does not order its writes.

## Examples

Three are **simulated** and ran here: the twenty-seven groups of the roll
script counted and joined to this chapter's six propositions, the migration
suite's own judge copied byte for byte and set on a fixture, and twenty-eight
probes over the inventory's ten rows and seven further claims. The other two
are **illustrative** - the four estates as a gate map cited to the line of
configuration each cell came from, and the nemesis run reduced to its smallest
arguing form. Nothing here was run against a cluster, which is this chapter's
own subject. `ex/README.md` defines the classes.

- `ex/p2/17-estates/` - which gate runs which suite, read from each gate's own
  configuration, and the night a changed generator failed a nightly suite and
  stopped a publish.
- `ex/p2/17-roll-assertions/` - the twenty-seven groups mapped against the
  propositions in this chapter's first section, so a reader can see which of
  Part 2's claims has a named check behind it and which has none.
- `ex/p2/17-nemeses/` - the correctness case at its smallest: one roll, one node
  killed, writes going on, and the three assertions at the end.
- `ex/p2/17-writer-oracle/` - the writer's log and the judgement against it, with
  a lost row, a phantom row and a foreign row each injected on purpose, so the
  oracle is shown failing as well as passing.
- `ex/p2/17-not-built/` - each row of the inventory checked against the tree it
  claims about. An inventory nobody re-checks is a liability.

## Sources

Project material:

- `yt-cluster-lite/tests/nightly/nightly.sh` with `nightly/results.yaml` - which
  suites run, which are exempt from the coverage measurement, and the per-suite
  counts. The runs cited: 2026-11-30 (8903 passed, 0 failed, published 1.21.9)
  and 2026-12-01 (9474 passed, 1 failed, nothing published), whose `deps` log
  holds the generator's unit tests inside the nightly.
- `yt-cluster-lite/tests/README.md` and `nightly/coverage.md`, from `coverage.yaml`
  for the run of 2026-11-28 at `ytserv` 1.21.7 - the suite inventory, the
  coverage policy, and the per-crate and per-suite tables.
- `yt-cluster-lite/tests/topology/`: `38_sge_worker.sh`, its twenty-seven groups and
  155 labelled assertions; `32_schema_change.sh`, nine assertions and the schema
  comparison's scope; `86_schema_block.sh`, five assertions and ten assertion
  calls; `run_a.sh` for the group membership, each script's partition and the
  hold of 2026-10-12; `env.sh` for the TCP-attached spare; `PLAN.md` for the
  gate script's 10/10 record.
- `yt-cluster-lite/tests/migrate/README.md` with `writer.sh`, `verify.py`,
  `35_copy.sh`, `hot.sh`, `40_term.sh` and `50_compare.sh` - the migration in and
  its conditions, the writers' log as the oracle, and the copy's own checks.
- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - the refused-key list with `logdb*` and the environment-variable
  warning, the three cross-node compares, `sge info`, the four unbuilt items, the
  boundary against ordering writes, and the gap list.
- `yt-cluster/rdbm.md`, 8.9 K, 2026-09-19, headed as analysis only with nothing
  in it implemented - the ordering argument, and the archives, deltas and
  promotion that do not exist. `yt-cluster/migration.md` - the operator's
  procedure and the three paths it says it does not cover.
- `sge/version.md`, line 1 at 2.6.0; `sge/rollout.md` of 2026-12-01, whose
  closing section *Built in sge (2.6.0, 2026-12-01, published 2026-12-02)* is the
  tool's half of it; `sge/src/dbm_rollout_test.rs` and `sge/src/main.rs` for the
  tests over the verdict; `sge/TODO.md` for the other engines; `sge/README.md`
  for the restriction notices and the engine binaries; `sge/tests/README.md` for
  the 93% figure and the split between unit and integration tests;
  `sge/.github/workflows/` for its seven workflows, `e2e.yml` with `e2e/run.sh`
  among them; `sge/test-all.sh`, `sge/test.sh` and the sixteen `sge/examples/`
  directories.
- `schema_guard/src/schema.yaml` and `schema_guard/agent.md` - the schema-level
  blocks that parse and are acted on by nothing. `rppd/README.md` with
  `rppd/release-notes/0.2.19.md`, 2026-11-04 - the version requirement column,
  kept and read by nothing.
- Part 1 chapter 11, for the author's correction on the way back out of a
  cluster; Part 1 chapter 25, for the defect-first form this chapter cannot take.

External:

- The author's own Russian article series, as design position and worked practice
  rather than measurement: the article on microservices, devops and monitoring
  for the web view over an external copy of the deploy history, and the article
  on deploying code in the database for the note on putting a function body or a
  git link into the schema and for the obfuscated pushback from production.
  Neither carries an internal date.

To verify before publication: the gates here were re-read on 2026-12-02, which
answered two of the questions this line used to carry. `32_schema_change.sh` is
not back: the hold of 2026-10-12 stands in `run_a.sh` word for word, so what is
left open is only whether the TCP-attached spare's missing rows have been
resolved or reclassified. The absence of a per-script check count for the
topology suite, which leaves every claim this chapter calls covered resting on a
reading of a test's header and its assertion labels. The absence of a coverage
figure for the schema worker's own file, and of any defect history for the schema
path in the form Part 1 chapter 25 could use. And the absence of any measurement
of a roll: no source times one, or gives the length of the mixed window, at any
node count or table size.

<!-- nav -->
*[&larr; 2.16 One schema, several engines](16-one-schema-several-engines.md) &middot; [up: Part 2](00-part.md) &middot; [Part 3 &rarr;](../p3/00-part.md)*
<!-- /nav -->
