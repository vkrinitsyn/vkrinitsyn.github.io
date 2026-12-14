---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "15"
order: 215
title: "Server functions and schema version requirements"
permalink: /cap/2/15-server-functions-and-schema-version-requirements/
---

# 15. Server functions and schema version requirements

> A server function is Python in a table row, deployed by an UPDATE of one
> column. The schema it reads arrives by a roll, one node at a time. Nothing
> joins the two, and the product says so: a function declares the schema version
> and revision it needs in three columns of its own row, and rppd keeps those
> columns and reads none of them - its own release note calls one of them stored
> only. This chapter publishes the declaration, the enforcement contract the
> table definition states as a design, and the one gate of the same shape that
> is built, on the column beside them. Then what a deploy can check today, and
> why "the version the whole cluster has deployed" is a number nothing computes.
> No refusal on a schema mismatch is described here, because none exists.

## A function's body is a row, and its schema is somebody else's deploy

A function's body is the `code` column of a row of `rppd_function`, `text` and
`NOT NULL`, beside a `checksum` holding its sha256 that rppd watches to know
when to refresh its cache. Deploying one is therefore an UPDATE, and the
documentation gives the whole statement in a line: `update rppd_function set
code = :'code', test_level = 1, test_timestamp = null where id = 12`. Part 4
chapter 02 is the mechanism; what matters here is that no release, no artifact
and no version number is involved. **Shipped.**

What the body reaches is a connection called `DB`, and the documented sample
assembles its SQL as a Python string at call time -
`"SELECT * FROM {} where a = %s".format(TABLE)`, then `cur.execute`. So the
columns a function depends on are named inside a string inside a row of a
table, and nothing in the deploy path records that dependency. A history row
keeps the checksum of the script file that ran; a YAML snapshot covers tables
and columns, their defaults, keys and owners, and no functions or view queries
at all; and `pg_dump --schema-only`, which does see catalog functions, does not
see a Python body held in a table row, because that is data. **Derived**, from
three stated limits: a function's dependency on a column is invisible to every
comparison the cluster performs.

<figure>
<img src="/cap/img/p2-15-two-sides.svg" alt="a function's row and a node's history table facing each other with no edge between them">
<figcaption><b>Figure 2.15.1.</b>
The declaration and the fact, written by two people: three columns of one
`rppd_function` row on the left, each node's own `sge_history` on the right, and
no arrow anywhere between them. The column the body depends on is named inside a
string inside the `code` cell, so it is a column nowhere - and the three
instruments underneath do not see it either.</figcaption>
</figure>

Two further facts shape the rest. In a YT Cluster rppd has no `rppd_event`
trigger, so a deploy is picked up when rppd starts or at its next whole-table
reload a minute later - **shipped**, stated in the header of the public check
that exercises a function's own test, whose first group **tests** the restart
half and nothing of the minute. And whether a deployed row reaches another node
at all is a per-table cluster configuration, Part 1 chapter 16's subject: rppd's
column descriptions assume the table replicates, which is what makes its GRANTs
the boundary of who may deploy a function, while both public cluster checks say
in their own comments that `rppd_function` is a plain local table there.

## The declaration is three columns: two say what, one says which

`min_schema_version`, `varchar(80)`, is the lowest sge schema version the body
runs against. `schema_git_tag`, `varchar(80)`, is the exact schema revision the
body was written against, and its description gives the reason there are two: a
tag is identity, not ordering. `required_version`, `char(1)`, says which of them
a deploy must meet:

| `required_version` | A deploy must meet |
|---|---|
| NULL | nothing |
| `V` | `min_schema_version`, the database's version from its `V` scripts |
| `R` | `schema_git_tag`, which `R` scripts ran |
| `B` | both |

The pairing is not redundancy. sge versions a schema two ways at once: `V`
scripts by version, and repeatable `R` scripts by the git tag they carry. A
repeatable script runs again on a node whenever its content has changed, and its
content can change inside one version, so a version number cannot say which `R`
ran. One value orders; the other identifies.

Printed immediately beside that table is the sentence that decides this chapter:
rppd only keeps these columns and reads none of them, and forcing them is up to
the deploy. The release note that introduced the flag, dated 2026-11-04, is
blunter - a column of a function, stored only - and the extension's own comment
on the column repeats it. Three documents, one statement: the absence is
recorded by the product rather than inferred here.

What "lowest" means is left to the deploy, though sge has an answer to borrow.
It parses a script's version with the semver crate after expanding the short
forms, `1.4` to `1.4.0` and `3` to `3.0.0`, and a database's version is the
highest such version its successful history rows hold for that target -
**shipped**, with its own unit test. The join is what is missing:
`min_schema_version` is a `varchar(80)` no code parses.

*Example: `ex/p2/15-declare/`.*

## The gate the table definition describes, and the gate the code lacks

The description of `min_schema_version` in rppd's schema is not a description.
It is an enforcement contract in two sentences: the value is checked against
what the whole cluster has deployed before install, and unmet means not
installed, with the reason in `error`. Three behaviours - a cluster-wide read, a
refusal to install, a named place for the reason - and all three are **design**.
The YAML states them; no code performs them.

The loader's column lists are where that shows. rppd builds its select from ten
columns it always reads plus seventeen it reads where the table has them and
substitutes a default for where it does not, and the comment over the second
group says why it exists: an install made by the extension's CREATE-only
script, or by hand, may lack a column, and a select naming a missing column
would load no function at all. None of the three names is in either group, and
the row the loader builds has no field for them. A search of rppd's Rust, of
`sge` and of `schema_guard` finds the three names only in documents, in the YAML
and in the extension script. So a reader who sets `min_schema_version` and
`required_version = 'V'` and deploys has recorded an intention and not a
guarantee.

<figure>
<img src="/cap/img/p2-15-loader-columns.svg" alt="the loader's select laid out as two column groups with four names standing outside both">
<figcaption><b>Figure 2.15.2.</b>
Why the contract has no code behind it, drawn as a column list: rppd's select
names ten columns always and seventeen where the table has them, substituting a
default where it does not - and `min_schema_version`, `schema_git_tag`,
`required_version` and `error` are in neither group, and in no field of the row
the loader builds.</figcaption>
</figure>

The `error` column the contract names does exist, and something does write it:
a gate of the same shape, on the column immediately below.

## A gate of exactly this shape that is built: the `runtime` column

`rppd_function.runtime` asks for `CPython` or `RustSandbox`. A row asking for a
runtime this build does not have is held back - the load drops it from the
node's map instead of loading it, and the reason goes into `error`, one code
where the runtime is a real one this build lacks and another where the name is
not a runtime at all. **Shipped** in rppd 0.2.22, whose release note records it,
and **tested** twice under one name: a unit test on both codes, run by every
entry of `ci.yml`'s feature matrix, and the same test against a real PostgreSQL
in rppd's e2e workflow, which walks the whole scenario - the row absent from the
loaded map, the reason written, the reason cleared when the row loads, and a
reason written by hand left alone. One half of it no run asserts against a real
database: the e2e builds the sandbox in, so the row that would be held back for
a missing runtime loads there instead.

Two details of how that reason is written follow from the table being shared,
and are the ones a version gate would have to copy. Only the master writes it,
and only when the value changes, because nodes of different builds reading one
table would each write their own view. And rppd clears only its own two
reasons, so a reason written there by anything else is never overwritten and
never cleared: the column the design names as the place for a version refusal
is already safe to write into from outside, which is the one part of the
contract needing no new code. What is absent is the refusal. rppd never selects
`error`, so nothing it reads can hold a function back for a reason somebody
else recorded.

<figure>
<img src="/cap/img/p2-15-two-gates.svg" alt="the same three behaviours on two adjacent columns, one performed and one only described">
<figcaption><b>Figure 2.15.3.</b>
One column down, the same gate is built. `min_schema_version`'s description
states a cluster-wide read, a refusal to install and a reason in `error`;
`runtime` performs all three, with two codes and one writer - and the clear
scoped to rppd's own reasons is the one part of the version contract that already
works.</figcaption>
</figure>

The last piece of the built gate is where a cluster differs from a single host.
A standalone rppd that lacks a runtime its functions ask for leaves the master
role to a live peer that has it, recording each host's runtimes in its
configuration row. Embedded in a YT Cluster the master is ytserv's choice, and
choosing it by runtime is listed as **open** work in the sandbox's own notes.

*Example: `ex/p2/15-held-back/`.*

## `test(level)` runs on a deploy, and it refuses nothing

One check does fire on a deploy. A function's code may define `def test(level:
int = 0) -> int`; with `test_level` set and `test_timestamp` NULL - a new row,
or one deployed with the timestamp nulled, as that one-line statement does -
rppd runs the code's definitions only, never its body, then `test(level)`, on
the master. Zero returned is passed, anything else failed, and each run is a log
row. Part 4 chapter 04 is where the discipline belongs; two properties of it are
this chapter's.

The first is that it can see the schema. A test is handed `DB` and no event, and
what it leaves open in `DB` is rolled back, so a test that selects the columns
its body will select fails on a database that does not have them, without
writing anything.

The second is that it refuses nothing. For a deploy-triggered run rppd writes
`test_timestamp` after updating the log row, with no reference to the outcome;
the function stays loaded, and the next event runs its body. **Shipped**, read
from the code, and **tested** in halves by `92e_rppd_test.sh`: the test ran at
its level with no error and its own output, the body did not run and what the
test wrote was rolled back, the timestamp was stamped, and a test returning 5
failed with that value in its row. The same script's last assertion is this
chapter's subject from the other side - that rppd's start added
`required_version` as one character wide, and that it is NULL unless somebody
sets it.

<figure>
<img src="/cap/img/p2-15-deploy-and-stamp.svg" alt="a timeline from one UPDATE to the body running, with the failure recorded and acted on by nobody">
<figcaption><b>Figure 2.15.4.</b>
The one check that fires on a deploy, end to end: an UPDATE of one column arms
it, the master runs the definitions and then `test(level)`, the failure goes into
a log row - and the stamp is written with no reference to the outcome, so the
next event runs the body against the same database.</figcaption>
</figure>

So the check that exists detects a mismatch and reports it. Turning a report
into a refusal is the deploy's work, and the stamp is the signal to read.

*Example: `ex/p2/15-test-level/`.*

## While a roll is open there is no one cluster version to compare against

"What the whole cluster has deployed" presumes a number. There is not one while
a roll is open, and nothing computes it at any time.

Each node's `sge_history` holds that node's part only: a node writes rows with
`target` naming itself and reads only rows naming itself, so a deployed version
is a per-node fact by construction. The cluster-wide answer is reachable only by
asking, and two instruments ask, both **shipped** and both covered by the roll's
end-to-end check: `yt_info('E')`, whose `sge` row says `off`, `idle`, `rolling`
with how many nodes of how many are done, or `halted`; and a check row - a plan,
a snapshot or a whole-schema dump - which polls every node and ends `yt:same`,
or `yt:differs` naming the nodes that differ from most of them. Chapter 14 reads
all of it properly.

Two properties of those checks decide the section. They answer same or
different, not which version each node is on: a plan is compared as the
statements a roll would run, a snapshot as the schema text. And they are refused
outright while a roll is running, is halted, or has left a node pending, with
the reason that the nodes differ by design then - precisely the window in which
a function deploy would want to know. So the quantity a gate honouring the
contract would need, the lowest version any node has deployed, is computed by
nothing, and where it matters the instrument that would gather the inputs
declines to run. **Derived**, from the per-node history and the checks' own
stated refusal.

One artifact that would carry the pair exists. In sge 2.6.0, published
2026-12-02, a YAML snapshot begins with a mark: a comment holding the last `V`
version applied and the tag the `R` scripts last ran with, from sge's history for
that run's target. That is exactly the two facts a function's two columns
declare, on one line, per database. Nothing reads it into `rppd_function`.

<figure>
<img src="/cap/img/p2-15-no-cluster-version.svg" alt="a roll in progress with five per-node versions and an empty box where the cluster's version would be">
<figcaption><b>Figure 2.15.5.</b>
The quantity the contract needs, and the window in which it cannot be had: each
node's history holds that node's part only, the two instruments that ask across
nodes answer same or different rather than which version, and a check is refused
outright in exactly that window. Nothing computes the lowest version any node has
deployed.</figcaption>
</figure>

The window itself is chapter 12's. Node against node - what one node has
deployed measured against its peers - belongs to the reserved compatibility
chapter, which this chapter hands it rather than borrowing it.

## Expand, deploy code, contract: where a function's deploy sits

The standard sequence is three rolls and the middle one is not a roll: expand by
adding the new column alongside the old, deploy code that writes both and reads
new with a fallback to old, then contract once nothing reads the old one.
Chapter 12 carries the sequence and the lists of what breaks. What belongs here
is the middle step when the code is a server function.

The rule on that step is stated in two places and is unambiguous: the adaptive
code must be deployed before the migration, never with it. For an application
release that is a deployment order somebody controls, with a build artifact to
point at. For a server function it is an UPDATE of one column of one row. Where
the table replicates it lands on every node at commit, by the data path Part 1
describes, including the nodes the roll has not reached. Where it does not, it
is one UPDATE per node in whatever order the operator issues them. Neither case
is ordered against the roll, and the second is not ordered against itself.

`min_schema_version` is exactly the ordering that would stop the second step
landing ahead of the first on a node that has not got there: a body whose
declared minimum is above what this node has deployed is a body this node must
not run. It is also the ordering nothing applies.

## rppd's own tables are a declaration, so a column can be missing

The product's own instance of the rule it is describing, and the mechanism that
makes a declared-but-unread column cheap enough to be likely.

rppd's tables are one definition, `rppd.yaml`, applied with SchemaGuard at
startup to an existing install - one that already has `rppd_function`: missing
columns and tables added, nothing dropped, triggers left to the extension, and a
difference needing something destroyed skipped. **Shipped**, and it is chapter
04's declarative model applied to the product itself. Because that deploy is
additive and never destructive, the loader is written for the install that is
behind: an install without `runtime` runs every function on CPython, and one
without both test columns runs no test - both or neither, deliberately, since a
level without a timestamp would be stamped nowhere and tested at every start.

The extension's CREATE-only script is the same definition in the other form, and
its header says which columns drifted and why: it cannot express an ALTER, which
is how the git-source columns, `min_schema_version` and `schema_git_tag` came to
be missing from installs made by it. It has since grown ALTERs for the later
columns, `required_version` among them, and not for those two. So an install
made from the extension alone can hold the column that says which of two
requirements to meet and neither of the columns it points at, until rppd's
startup pass adds them. A column nothing reads costs nothing to add, and nothing
to be missing.

## Four tags, two repositories

Four things on these two tables look like a revision, and they name two
different repositories.

| column | names | state |
|---|---|---|
| `rppd_function.script_tag` | the commit the current body was installed from | declared; no rppd code reads or writes it |
| `rppd_function.source_git` and its four companions | the repository a body would be fetched from | declared; absent from rppd's source entirely |
| `rppd_function.schema_git_tag` | a revision of the **schema** repository | declared; read by nothing |
| `sge_history.script_tag` | the revision that produced this database | written by sge, per node |

The code repository and the schema repository are different repositories, and
`schema_git_tag` belongs to the second. Reading it as the first is the mistake
this chapter exists to prevent: a body can sit at one revision of the
application's repository while the schema it reads sits at another revision of
the schema's, and only the second is what the column means. Where scripts come
from, and the commit a roll records, are chapter 10's. The git-sourced body
needs the plainer statement: the `code` column's own description explains that
such a row is inserted with a placeholder which the cluster then replaces, and
none of the five columns appears anywhere in rppd's source. They exist; a body
arriving from git does not.

## The check is a process requirement, and what it takes to meet one

The author's own statement that this check is required predates the cluster, and
it is **asserted**: an undated article of his own, written for a single
database, naming the product by its older name, with no measurement in it. Its
closing section on CI/CD makes the point as the fifth item of a list - even when
the application ships its own scripts, tracking their execution is still
necessary, and so is checking that the application's code matches the
database's version. That rests on the first item: schema-change code is kept out
of the application, which is what lets the database change without stopping it.

A server function inverts the arrangement exactly. Its body lives in a row
beside the schema it reads, in the same database, deployed by a statement on the
same connection by whoever may write that table. The separation that earns the
first item's benefit is gone, and the check the fifth asks for is the only thing
left standing between the two halves. So the three columns are not a feature
somebody forgot to finish; they are a process requirement written down where a
process can read it. The four-stage deploy the article frames this in, with a
verification step between each pair, is chapter 12's.

Meeting it today takes four steps, assembled from parts that exist. The assembly
is **derived**: no source states this procedure and nothing in either repository
runs it.

**Read every node's version and revision, before the roll.** A plan row at the
target version, or a snapshot row, polls every node and says whether they agree;
each node's own history holds the per-node facts. Take the lowest version and
the revision they share, and expect to be refused while a roll is open - which
is why this is a pre-roll step.

**Compare in SQL, before the UPDATE.** The function's row holds the requirement
and `required_version` says which half applies. The ordering is the deploy's to
choose, because nothing supplies one for that column; sge's semver rule is the
one to copy, and copying it deliberately beats inheriting a string comparison by
accident.

**Set `test_level` and null `test_timestamp` in the UPDATE that deploys the
code**, so the shape is exercised on the master, then read the function's last
log row before treating the deploy as done. The documented statement already has
that form; what it lacks is anybody reading the result.

**Keep the table's GRANTs as the boundary of who may do any of it.** Whoever may
write `rppd_function` decides which code runs and which secrets it may open, and
rppd's documentation states that as the boundary rather than as advice; Part 3
is where it is enforced. The article's second item, credentials kept out of the
application, is the same argument at process level.

*Example: `ex/p2/15-version-check/`.*

## What this chapter cannot settle

Two documents disagree about whether the gate is live. The sandbox's design
notes say, of a row asking for a runtime the build lacks, that it is held back
as an unmet `min_schema_version` is today. The README says rppd reads none of
those columns, the release note says the flag is stored only, and the loader's
column lists do not name them. This book asserts neither reading; which
document is current is a question for the author.

The requirement's source is also the weakest kind this book cites. The article
closes the "why" of this chapter and nothing else: no mechanism, no grammar
for comparing two versions, no statement of what a failed check should do, and
nothing about a cluster, which did not exist when it was written. The four
steps above stand on parts that exist separately, and this chapter claims no
more for them than that.

## What follows

Chapter 16 takes one declaration to PostgreSQL, MySQL and SQLite and states the
limits of that. Chapter 17 separates what the public checks proved from what is
not wired, and these three columns belong on the second list, beside the
per-node execution loop and the secret store. The reserved compatibility chapter
takes node against node: what one node has deployed measured against its peers
is that chapter's axis, and what an application's code needs measured against
its own database is this one's.

## Examples

One is **verified** - a gate of exactly the shape the `min_schema_version`
contract describes, built on the column below it. One is **simulated** and ran
here: the chapter's four steps assembled from the parts that exist, with the
ordering nothing supplies executed against a port of the tool's own version
parse. The other two are **illustrative**, a function row read against each
node's history and a `test(level)` deployed against a database one column
short. `ex/README.md` defines the classes.

- `ex/p2/15-declare/` - one function row with all three columns set, beside the
  two queries that read what the database actually is: the highest version its
  successful history rows hold, and the revision those rows name. The pair is
  the point, because the two sides are written by different people and nothing
  makes them agree.
- `ex/p2/15-held-back/` - the gate that exists, worked end to end: a row asking
  for a runtime this build lacks, the reason rppd writes beside it, the row
  absent from what the node loaded, and the reason cleared when the row loads.
  Then a reason written by hand into the same column, to show which of the two
  rppd clears.
- `ex/p2/15-test-level/` - a `test(level)` that asks for the column its body
  will read, deployed against a database that does not have it: the failing log
  row, the stamp written anyway, and the body running on the next event.
- `ex/p2/15-version-check/` - the four steps above as SQL, ending in the UPDATE
  that deploys only where the comparison passes, with the refusal a roll in
  progress returns instead of an answer.

## Sources

Project material:

- `rppd/README.md`, 22 K - the declaration and the sentence that decides this
  chapter (§What a function requires of the schema), the deploy statement
  (§§Usage, Python samples), the runtime gate (§Runtime), `test(level)` and its
  four columns (§Test a function), rppd's additive schema deploy (§Schema).
- `rppd/rppd/rppd.yaml`, the one definition of rppd's tables - the three
  schema-requirement columns with their descriptions, `error` and `runtime`
  beside them, the five git-source columns and `script_tag`, the `code` column's
  own note, and the statement that this table's GRANTs are the boundary.
- `rppd/release-notes/0.2.19.md`, 2026-11-04 - `required_version` as a column of
  a function, stored only. `rppd/version.md` line 1 is rppd 0.2.22, recording
  the runtime hold-back, its two codes and the master standing aside as built.
- `rppd/rppd/src/` - `rd_fn.rs` for the loader's two column lists and the
  seventeen optional columns; `rd_config.rs` for the load that holds a row back,
  its one writer and the clear scoped to rppd's own two codes; `engine.rs` for
  which reason is which, with the unit test on both; `rd_test.rs` for the stamp
  written whatever the outcome. `rppd/locales/en.yml` holds the codes counted
  here. The two tests of one name run in two places: `engine.rs`'s in every entry
  of `.github/workflows/ci.yml`'s matrix, and `rd_config_cov_test.rs`'s against a
  real PostgreSQL in `.github/workflows/e2e.yml`, which runs with the sandbox
  built in.
- `rppd/rppd-pg-c/pg_setup.sql` - the same tables in the extension's CREATE-only
  form, its header on which columns went missing because such a script cannot
  express an ALTER, the later ALTERs, and the column comment repeating that rppd
  only keeps the flag.
- `rppd/monty.md`, design notes of 2026-11-29 with what is built dated
  2026-11-30 and 2026-12-01 - the runtime per function, what of it is built, the
  open item leaving the embedded master's choice by runtime to YT Cluster, and
  the sentence asserting that an unmet `min_schema_version` holds a row back
  today, which the README and the loader contradict.
- `yt-cluster-lite/tests/topology/92e_rppd_test.sh` - seven assertion groups on
  `test(level)`, the last on `required_version`; `92_rppd.sh` for functions
  fired by a cluster commit; both scripts' statement that `rppd_function` is a
  plain local table there. `yt-cluster-lite/tests/release-notes/1.20.10.md` for the
  column's arrival on the cluster side. `topology/38_sge_worker.sh` is the roll's
  end-to-end check named above: its W18 to W25 are the cross-node comparisons and
  its W22 is the refusal while a roll runs.
- `yt-cluster/sge_worker.md`, status header 2026-11-04 at sge 2.3.0 and ytserv
  1.20 - the script kinds (§4), the compatibility rule and expand/contract (§6),
  the per-node history and the cross-node checks with what refuses them (§7),
  the Not built list (§10). It carries nothing about server functions: one
  incidental mention of an rppd job.
- `sge/README.md` - `S` files (§Schema files), the snapshot's limits and its mark
  (§Schema snapshot restriction notice), the cluster's SchemaGuard options (§YT
  Cluster). `sge/src/dbm_files.rs` for the semver parsing and ordering of a
  script version, `dbm_log.rs` for a database's version as the highest its
  history holds per target, `hl_table.yaml` for the history table's columns.
  `sge/version.md` line 1 is sge 2.6.0, and `sge/rollout.md` of 2026-12-01
  carries the snapshot's mark in its section on what 2.6.0 has built.
- `cap/p4old/06-migrating-from-flyway-and-liquibase.md`, its closing section on
  CI/CD, items 1, 2, 3 and 5 - the author's own article, undated, written for a
  single database before the cluster existed and naming the product by its older
  name. Item 5 is the requirement this chapter is built on; nothing else in it
  is used, and its stale details are not reprinted.
- Chapter 12 for the compatibility rule at full length, chapter 14 for reading
  state across nodes, chapter 04 for the declarative model rppd's own tables
  use, and Part 1 chapter 16 for the per-table configuration that decides
  whether a written row reaches another node.

To verify before publication: whether the sandbox's design notes or the README
is current on `min_schema_version`, since one says a row with an unmet
requirement is held back today and the other says the column is never read.
Whether the enforcement contract is still intended, and if so which process runs
it, how two version strings are to be compared, and where a refusal is written,
since no code reserves a place or a message for one. Whether a function already
loaded when a roll changes its table is meant to be held, and whether a server
function's body is expected to be schema-adaptive. And whether `rppd_function`
is meant to replicate in a cluster, since the column descriptions assume it does
while both public checks run with it local to each node.

<!-- nav -->
*[&larr; 2.14 Checking state, and recovering a halted roll](14-checking-state-and-recovering-a-halted-roll.md) &middot; [up: Part 2](00-part.md) &middot; [2.16 One schema, several engines &rarr;](16-one-schema-several-engines.md)*
<!-- /nav -->
