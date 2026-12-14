---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "29"
order: 129
title: "Operating it with SQL, and proving it"
permalink: /cap/1/29-operating-it-with-sql-and-proving-it/
---

# 29. Operating it with SQL, and proving it

> Two halves, and they are the same argument. The first: almost every operation
> is a row - settings, operator actions, jobs - and almost every answer is a
> `select`, returned in the same shape as the rows, so there is no second
> command language to learn. The second: a claim about a distributed database is
> worth what its test estate is worth, so here is the whole estate, scale by
> scale, with what it does not cover stated beside it.

## Why configuration is a table

The project's own answer is six reasons, and they are worth repeating because
they are about *people* rather than about elegance:

1. There are many parameters, and some appear and disappear at runtime - tables
   and nodes among them.
2. Values are easier to add and change in a table that has a description column
   and a default column beside the value.
3. A change can be tracked by adding a history table with a trigger - the
   database already has the machinery for that.
4. Cluster management is done by developers and database administrators who may
   not have shell access to the machine at all.
5. Viewing and changing rows is easier to expose in a web interface than a set
   of files and command-line tools.
6. The node returns its **runtime** parameters in the same format as the table,
   so one query reads the stored and the live values alike.

That last point is the load-bearing one. The read surface and the write surface
have the same shape, which is why an operator can learn one thing and get two.

## One table, a letter per kind of row

Every configuration row carries a module letter, and the letter decides who may
write it, whether it travels, and where it lives. These are the letters that
exist today:

| Letter | What it holds | Travels | Leader-only |
|---|---|---|---|
| S | server facts injected at load, and the operator's command typed on the box | never | no |
| C | the cluster knobs - over a hundred names - plus per-node values and node-local runtime rows | when the table is synchronised; the runtime rows never | yes |
| N | the roster: a node's address and description | when synchronised | yes |
| K | key material, named by other rows | uuid-named rows only | yes |
| Z | the zone map: node to zone, tier, level, host | when synchronised | **no** |
| G | shard groups | when synchronised | **no** |
| A | the per-table rule of chapters 16 to 21, as an encoded value | with its table's own database | yes |
| J | a pending join | never | yes |
| B | an object store, one row per setting | when synchronised | yes |
| M | what the schema tool may do, one row per setting | when synchronised | yes |
| U | which databases are replicated, one row each | when synchronised | yes |
| F | small maps by prefix - the feed, tracing, the reconciliation | when synchronised | yes |

Two of those rows should make an operator sit up, and they are the honest half
of this chapter's first page.

**Z and G are not leader-restricted.** The zone map and the shard groups - the
rules chapters 20 and 21 enforce at three points each - can be written on any
node, while the commit levels and the roster cannot. Chapter 20 recorded the gap
and the mitigating fact, which is that writing such a row already requires
database access on that node. It remains an asymmetry an operator should know
about rather than discover.

**The same table holds rows that travel and rows that never do.** The runtime
rows - the term, the leader, the current reshape - are written with the
replication trigger off and are node-local by design. A table that mixes
cluster-wide configuration with node-local state is convenient and is also a
trap for anyone who assumes that everything in it means the same thing
everywhere.

<figure>
<img src="/cap/img/p1-29-one-table.svg" alt="the module letters, with what travels, what is node-local and what the leader alone may write">
<figcaption><b>Figure 1.29.1.</b>
The module letters, with what travels, what is node-local and what the leader
alone may write.
</figcaption>
</figure>

## The answer surface, and the three questions it answers well

Information comes back from one function, by letter or prefix, in the same
row shape as the configuration table. The letters that answer are never stored -
they are computed per call - which is how the surface stays honest about live
state. Three of its answers matter more than the rest:

**"What is this setting, really, and who set it?"** The effective-value call
returns the value in force, the source it came from - a default, the cluster
catalogue, this node's own row, a database override, or a session setting - and
each layer's value beside it. A companion call lists every setting whose
effective value differs from its default, with provenance. This is chapter 16's
distinction between a stored value and an effective one, given an interface.

**"What is this table's rule, after every fallback?"** The per-table call returns
the resolved rule *and* a source line for every field that came from a fallback
rather than from the table's own row - a timeout of thirty seconds, from the
cluster default, with zero stored. An operator who has to reason about which of
four hundred tables will block on a write needs exactly this and nothing else.

**"What is happening right now, and what went wrong?"** The runtime letters
carry the node's own outcomes: the reconciliation counters of chapter 23, the
alert rows, the per-node result of applying the analytical store's definition
from chapter 28, the partition plan of chapter 19, the placement answer of
chapter 28 with its authoritative flag, and the leadership move of chapter 18 -
which is an operator *command* issued through the same function, not a separate
administrative protocol.

*Examples: `ex/p1/29-effective-value/`, `ex/p1/29-table-rule/`.*

<figure>
<img src="/cap/img/p1-29-layers.svg" alt="default, cluster, node, database, session - and the effective value that comes out">
<figcaption><b>Figure 1.29.2.</b>
Default, cluster, node, database, session - and the effective value that comes
out.
</figcaption>
</figure>

## Jobs are rows, and that is the whole operator protocol

Chapter 22 built it and this chapter generalises it: an operation that takes
time is a row an operator inserts, and its progress is a `select`.

The shape, from chapter 22: requested, approved, running, flipped, done, failed
or cancelled; approval by the leader only; locks derived from the active rows
rather than held in memory; cancellable up to the point of no return. Zone
creation and deletion, a table's move between zones, a split, a combine, a
manual reconciliation round, a schema migration - each is a row, with its status
readable from the same surface as everything else.

Three properties fall out of that choice, and they are the argument for it:

- **It replicates.** The job is cluster state, so every node sees the same queue
  and the leader's decision is visible rather than reported.
- **It survives a restart**, because it was never in anyone's memory.
- **It is auditable** without a separate audit mechanism: the row is the record,
  and the history table of reason 3 above is a trigger away.

The cost, which chapter 22 paid in defects, is that a control plane stored in
the thing it controls has a chicken-and-egg problem at installation time -
chapter 25's registration deadlock, where the configuration write *was* a
cluster write and a non-leader refused it. The principle that came out of that
is the operator's sentence for this whole chapter: **a cluster that cannot elect
a leader must still be installable.**

*Example: `ex/p1/29-job-as-a-row/`.*

## The tool is a client of the same surfaces

The command-line tool is not a second control plane. It installs the extension,
the configuration table and the service; it writes the same rows; it reads the
same answers.

What it adds is the part SQL is bad at. A console interface walks an operator
through installing a node, checking the dependencies and the database version
first and **showing every command it runs**; a second console interface controls
a running cluster, with views for nodes, databases, tables and configuration, so
that editing a cluster knob asks which scope it belongs to and writes the right
row. An unattended mode does the same install from flags for a fleet, and a
lint pass reports rows that are misplaced or will never be loaded.

That last one deserves its own sentence, because it is the counterpart of
chapter 25's lesson about silent nothing: a row in the wrong module, or in a
database nobody loads configuration from, is **written and never applied**. The
cluster lists such rows in its own answer surface and the tool reports them,
rather than leaving an operator with a setting that is present and inert.

## The estate, scale by scale

Here is what the claims in this part actually rest on. Each row is a suite that
runs, not a plan.

| Estate | Shape | What it is for |
|---|---|---|
| unit tests | one process | the workspace's own tests, the tool's console interface among them |
| topology | **seven nodes**, docker | zones, tiers, shards, write origins, reshape, reconciliation, alerts, blocking, recovery, partitions, server functions, the key-value interface, the analytical sink, the query engine, document merge, the secret store, the commit path, concurrency, network splits, peer streaming |
| hierarchy | **three linked clusters** | relations, quorum, dialling, tables across a boundary, neighbours, failover |
| resilience and membership | **three linked clusters, eleven to seventeen nodes** | chapter 26's estate: growth at runtime, leadership moves, restarts, a whole cluster replaced one node at a time |
| topology jobs | the same layout | chapter 22's estate: the job layer, zones, moves with purge, approval and locks, split and combine, faults, refusals, membership |
| Jepsen | **five nodes** plus a control node | chapters 16, 23 and 24's estate: list-append and read-write workloads on every node at once under partitions, packet faults, kills and pauses, judged by Elle |
| replication cost | **three nodes** | chapters 14, 18 and 24's numbers, stage by stage in microseconds |
| many-to-many writers | **six nodes** over two hosts | writers on every node's own tables, two clients on one row 0 to 400 ms apart, healing within a bounded multiple of the statement timeout |
| document comparison | **two clusters of four** | the same workload against a document database and against this one, one document per node, each node writing its own path |
| packages | LXC containers | install, unattended install, purge and reinstall, and the failure cases of each |
| migration | **four nodes** in containers | a running database migrated into a cluster: one database restart on the application's server, then each node joined from a dump of the one before it while every node writes, and the databases compared at the end |
| language model | three cluster nodes and three analytical nodes | questions in plain language answered through three engines |
| on-commit chain | one pipeline | chapter 28's path end to end: a benchmark write, a function, a queue, a function, the analytical store |
| nightly | every suite above but two | what gates a release |

The two numbers in that table worth holding on to: **the largest single cluster
in it is seven nodes**, and the largest arrangement of any kind is three linked
clusters of seventeen. Chapter 26's thousand-node arithmetic has no estate.

<figure>
<img src="/cap/img/p1-29-estate.svg" alt="every suite by node count, with the claims each one carries and the empty space above seven nodes">
<figcaption><b>Figure 1.29.3.</b>
Every suite by node count, with the claims each one carries and the empty
space above seven nodes.
</figcaption>
</figure>

## What gates a release, and one policy worth copying

The nightly run fingerprints the source of every watched repository and **stops
when nothing changed** - no build, no results row, no package, however it was
started. When something did change it builds the extension for every supported
database major version, runs the suites, and only then builds and publishes the
release.

The policy worth copying is one clause: **a test of a known gap fails until the
gap is fixed, so it blocks the release too.** Set that beside chapter 25's
finding - that a test which cannot fail is more dangerous than no test - and you
have the pair that makes an estate trustworthy: a passing suite must be able to
fail, and a known defect must be expressed as a failure rather than as a note.

Two more mechanisms, stated as mechanisms:

- **A security gate runs before publishing**: image and dependency scanning, an
  advisory audit over the server's own crates, and a compilation that forbids
  unsafe code. A high or critical finding that has a fix, a high or critical
  advisory, or unsafe code in the project's own crates publishes nothing, and
  each accepted finding is recorded with its reason. This book does not reproduce
  any finding; Part 3 is where protection is the subject.
- **Coverage is measured on a night with no new code**, from instrumented
  binaries that every suite installs in place of the plain ones, with the counts
  written every few seconds so that a killed node still contributes. It counts
  the lines the unit tests and the end-to-end suites ran, with two suites
  excluded, and only a green run counts - so the figure is a day late at best, by
  the project's own description.

The honest footnote the project puts on its own build: the no-unsafe-code
guarantee is the regular server's. The build that embeds a Python runtime holds
unsafe code, because its bindings do. A guarantee that applies to one of two
builds is worth stating as exactly that.

*Example: `ex/p1/29-written-not-applied/`.*

## Where the argument fails

**The estate is Debian-shaped.** The suites run on two Ubuntu releases with one
database major version; the package suites on one of them; one container holds
an older pair for the build test. The project states plainly that it promises
nothing about other distributions, and this book cannot promise more.

**One benchmark in the list has never run.** The plan for a head-to-head
benchmark of a single database against a cluster exists with its tools; the run
does not.

**Several estates run by hand.** The Jepsen suite contributes four cases to the
nightly and is otherwise run deliberately; the document comparison, the
language-model laboratory and the console interface's own walk-through are
by-hand suites. A by-hand suite is evidence of what happened when it was run,
not of what is true today.

**The trigger is source-shaped, not dependency-shaped.** The nightly fires on
changes to the server's own source files. A change that is not in those files -
a dependency, a database point release, the extension's own non-Rust sources -
does not by itself produce a run. That is this book's reading of the mechanism
rather than a defect the project records, and an operator relying on nightly
coverage of a dependency bump should check it.

**Coverage excludes the two most realistic suites.** The migration suite and the
fault-injection suite are not counted, which means the figure describes the code
exercised by everything *except* the two estates that look most like a bad day.

**The configuration surface's own multi-database work is a plan.** Several
decisions in this chapter's source document - a catalogue database separate from
the participants, per-database overrides, discovery modes - are designed with
their tests specified and not all built. Where this chapter describes today's
behaviour it says so; the status table carries the split claim by claim.

**Two modules are not leader-restricted.** Stated above, repeated here because
it is the one thing in this chapter an operator could be harmed by not knowing.

## What follows

Chapter 30 closes the part: what it settled and at what price, every number in
one table with the conditions it was measured under, what is shipped kept
separate from what is designed, and what each of the four parts that follow
builds on this vocabulary. It introduces no new evidence, because a conclusion
that introduces evidence is not a conclusion.

## Examples

- `ex/p1/29-effective-value/` - one setting, four layers, and the call that says
  which one won.
- `ex/p1/29-table-rule/` - a table's resolved rule with a source line for every
  field that fell back.
- `ex/p1/29-job-as-a-row/` - an operation requested, approved, run and read, all
  as rows.
- `ex/p1/29-written-not-applied/` - a row in the wrong module, the surface that
  lists it, and the lint that reports it.

## Sources

- `yt-cluster/combined-config.md` - the module letters with what travels, what is
  leader-only and what lives where today; the information surface including the
  effective-value, per-table and database-registry answers; the command-line
  tool's changes and its console interfaces; and the multi-database decisions
  whose tests are specified rather than run.
- `yt-cluster/.../ytserv/README.md` - the six reasons configuration is a table,
  including that the node returns runtime parameters in the table's own format.
- `yt-cluster-lite/tests/README.md` - the whole estate suite by suite with its node
  counts, the nightly's sequence and its no-change rule, the known-gap policy, the
  security gate, the coverage method and its stated delay, the platform scope, and
  the suites that run by hand.
- `vkrinitsyn.github.io/yt/pillars.md`, pillars 22, 25 and 26 - operation through
  standard SQL, the console installer and control interface, and adding a node
  that starts empty.
- `cap/p1/22-changing-the-shape-under-load.md` - the job-as-a-row shape this
  chapter generalises.

<!-- nav -->
*[&larr; 1.28 Data flow: sources and destinations](28-data-flow-sources-and-destinations.md) &middot; [up: Part 1](00-part.md) &middot; [1.30 Conclusions, and the parts that follow &rarr;](30-conclusions-and-the-parts-that-follow.md)*
<!-- /nav -->
