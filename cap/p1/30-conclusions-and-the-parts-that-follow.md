---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "30"
order: 130
title: "Conclusions, and the parts that follow"
permalink: /cap/1/30-conclusions-and-the-parts-that-follow/
---

# 30. Conclusions, and the parts that follow

> This chapter introduces no evidence and no argument of its own. The first half
> restates what the twenty-nine chapters before it established, as briefly as it
> can be put. The second half is about the four parts that follow, because what
> this part settled is only useful to a reader who knows what it is settled
> *for*.

## What this part said

The theorem is true and it is not the problem. The theorem concerns an
arbitrary register under an adversarial network; production concerns a schema
whose writes, counted honestly, hardly overlap. Four reads for every write, and
the writes in that remaining fifth already split along a line the business drew
before anyone chose a database - a user, a tenant, an account, an order. The
trade-off binds exactly where those boundaries are crossed, which in a normal
schema is a minority of statements rather than all of them. Resolving it once,
for a whole product, gives away far more than the theorem ever asked for.

So the question an operator actually faces is narrower and harder than the one
the theorem settles: **on this table, how many other machines should a commit
wait for, and what happens to a write when one of them cannot be reached.**
Twenty-nine chapters answered that. Three sentences carry the answer.

**The boundary is already drawn.** A business entity is the unit of work and the
unit of ownership at once, so a real schema arrives pre-sharded and most writes
touch one boundary. A transaction needs agreement only with the nodes that could
conflict with it - which is two, not the cluster. Half the cluster is for the
dictionary that is read constantly and written almost never.

**The cost is round trips, not milliseconds of wire.** Half of a hop is the wire
and half is the local asynchronous stack, which is why removing the whole
network and removing one sequential round trip are worth about the same, and
only the second is achievable.

**The price is per table, and a refusal is an outcome.** Each table declares how
wide agreement must be, a conflicting write is refused with a code rather than
merged by a clock, and the refusal must reach whoever decided - which is the
half of "first commit wins" that production adds.

Around those three sit the things the part refused to trade away. A transaction
is one atomic decision across several rows, not a banking feature. A relational
schema is business rules in executable form, and moving them into application
code retires the enforcement while keeping the rule. Eventual consistency is
entirely correct until a read becomes an input to a write, or a constraint has
to hold on more than one machine - and those two conditions, not a ruling made
in year one, are what decide a table's setting. The algorithm belongs neither in
the application nor at the price of the database: an extension and a server
process beside a vanilla PostgreSQL, and a command that takes them away again.

The rest was mechanism, and it was costed rather than asserted: the write path
accounted for microsecond by microsecond, consistency as configuration with a
procedure for choosing it, shape declared as rules and changed under load,
copies re-read and voted on and repaired with the unvouchable row blocked rather
than guessed at, and nine defects found by that work which 231 passing unit
tests had not caught. Nine of the part's nineteen claims are the author's
positions rather than measurements, and are marked as such in their own
chapters. That is the honest shape of it: the prices are measured, the
judgements about when to pay them are argued.

## What this part is a foundation for

Everything above is machinery, and machinery is worth its price only if it buys
something a company actually needs. What it buys is an in-house, on-premises
system of the kind people now rent from a cloud.

Almost every company needs IT, a web presence and data, and all of that data
needs storage. That storage had better be durable and it had better be
available. That is the whole requirement, and the twenty-nine chapters above
are the theory of how it is met: agreement chosen per table, a refusal rather
than a merge, and a price list for both.

What distinguishes the result is how cheaply it can be tried and how cheaply it
can be abandoned. It installs beside a vanilla PostgreSQL as an extension and a
server process, so **there is no data migration to try it** - and sometimes not
even a restart. There is a command that takes it away again, and what is left
is the single PostgreSQL that was there before, with its data where it always
was. Chapter 10 argued that the algorithm must not be bought at the price of
the database; this is what that argument is worth in practice. A decision that
can be reversed is a decision that can be taken by someone who is not yet
certain.

Set against a managed cloud service, two claims follow. Both are the author's
positions rather than measurements this part took, and they are marked as such
here for the same reason the other nine are marked in their own chapters.

**The features are not on offer elsewhere without paying for them in
performance.** Agreement chosen per table, a shape that changes under load, a
refusal with a code - a managed cloud database does not offer these, and the
reason it would struggle to is structural: several layers of virtualization sit
between the query and the disk, and each one takes its share.

**For an operation already running, the bill is the larger half.** A company
already running a real load across dozens of fully operational servers is
paying for those servers either way. The difference between owning them and
renting their managed equivalent is not a rounding
error.<!-- TODO: link to the article on this -->

Neither claim is measured here. The first would need the head-to-head benchmark
that chapter 29 lists among the things not built; the second is an arithmetic
that depends entirely on whose price list is used. They are stated because they
are the reason the machinery was built, and flagged because this chapter
introduces no evidence.

## What it did not settle, and who takes it up

Six things were named and left open, and five of them are a later part's job.

| Left open | Where it goes |
|---|---|
| Serializability - cross-node write skew stands, G-single and G2 allowed by design | nowhere; a workload that needs it needs something this book does not offer |
| Security, named as mechanisms only throughout | **Part 3**, where protection is the subject |
| The analytical contract - stabilised data with an advisory stability window, drawn and not tested | **Part 4**, which builds the other side of it |
| Schema agreement across nodes, assumed by every consistency argument | **Part 2**, which makes it operational |
| Operating through rows, which works and works better with something reading them | **Part 5** |
| Switching a live workload between shards with no single writer to stop | a later part's, and still the hard case |

That table is the honest handover. The four parts that follow are not
continuations of this one; each takes a thing this part declared out of scope
and makes it the subject.

## Part 2. SGE: schema in a cluster

**The unglamorous part that decides whether any of the rest works.** A cluster
whose nodes disagree about what a column means has no consistency left to
defend. Every argument in Part 1 quietly assumed schema agreement; Part 2 is
where that assumption is paid for. A schema change has to be ordered against
ordinary writes on every node, which is a distributed-systems problem wearing a
DBA's clothes - and it is chapter 07's "the schema is not a suggestion" made
operational.

The industry standard is kept and the JVM is dropped: versioned, immutable and
repeatable scripts, tracked by checksum per environment. Around that sit table
templates, custom SQL inside a declared schema, dictionaries and built-in ETL,
and the rule that matters - backward compatibility, expand and contract, and
what breaks when it is skipped. But three things in this part have no equivalent
anywhere else, and they are why it is a part rather than a chapter.

**One tool across the whole life of a project.** Intensive collaborative
development wants the declarative mode: a whole schema in one YAML file, several
people changing it at once, no script order to argue about. Approaching a
release the same project wants the opposite - versioning, immutable scripts and
checksums, so that what was reviewed is what runs. Every other tool makes you
choose a philosophy first and then change tools when the phase changes. Here the
declarative and the imperative are two modes of one tool, and moving between them
is a decision about how much control you want rather than a migration. The
chapter on mixing them is not a caveat; it is the point of the part.

**A YAML declaration that keeps working against several engines.** One schema
against PostgreSQL, MySQL and SQLite - not a one-off generation but a continuing
relationship: dump, compare and reverse engineer, so the declaration stays the
thing that is true while the databases drift away from it and from each other.
The limits of that are stated rather than implied.

**A roll that is approved, and node by node.** A dry run, a plan and an approval
before anything runs, as a Terraform user would expect - and then the roll goes
node by node through rows in a table, which is chapter 22's job-as-a-row shape
applied to DDL. Everyone else takes a lock across the whole cluster and waits.
This does not, and the chapter on checking state and recovering a roll that
halted halfway is the one that decides whether the design is usable.

Then the rest of the operational half: where scripts come from, server functions
with schema-version requirements closing the loop with Part 4, and a chapter on
what is verified and what is not built.

## Part 3. Security: LABAC

**Every node accepts writes, so every node holds key material.** That is the
threat model, and it is harsher than a single-primary one. Part 1 named security
as mechanisms only: the key-material module letter, the object store's rule that
credentials never live in a configuration value, the analytical store's secret,
the publication gate. Nineteen chapters make it the subject.

The chain of protection comes first - root to master key to node key to
application key - with what the loss of each one costs, and the distinction
between a master key and a node key, which is the distinction between losing a
cluster and losing a machine. Admission, mutual TLS and the cluster's own
certificate authority follow, and then SecretKV on the etcd key-value surface:
secrets kept encrypted inside the cluster and readable only on nodes an operator
approved, which is Part 1's module-X design finally built.

Identity is its own run of chapters: the `signon` service, authentication for
machines as a first-class case rather than an afterthought, and single sign-on
through OAuth2, SAML and a broker.

Then LABAC itself - leveled attribute-based access control - defined, mapped
from the roles an organisation already has, and set against row-level security
so the trade is visible. Enforcement can live in three places: in Rust, in SQL
beside RLS, or as a rewrite in the proxy, each with a different thing to lose,
and the part says which. Levels declared in the schema, column encryption,
filtering on the way in and on the way out, and key rotation, revocation and
recovery. It ends with approvals as a modelled flow, notifications, and an audit
record meant to be read rather than merely retained - then a verification
chapter, because parts of this are design rather than product and the chapters
say which.

## Part 4. Microservices and beyond

**What becomes possible, and what becomes unnecessary, once the database has
consensus, a queue and a runtime of its own.** Part 1 argued that a shard
router, a dual write, a saga, an outbox and a nightly reconciliation job are
business logic rewritten as infrastructure. Part 4 is what is left of the
service layer when the database already does those things - and it is a
different question from "how do I distribute my data", which is why it needs
twenty-one chapters of its own.

It opens with the glue moved into the database: Python functions running next to
the data on insert, update and delete, with bindings to the database itself, to
ClickHouse, to secrets and to DataFusion. A function is a row in a cluster
table, versioned by checksum and invoked by the event rather than called by
anyone, so there is no second deployment that can drift from the schema it
reads - which is chapter 28's point made into a programming model. Testing one,
with a declared test level, gets a chapter because a function that cannot be
tested is a defect waiting for chapter 25's treatment. Cadence, a circuit
breaker and a traffic shaper follow, which is where an event-driven runtime
either stays out of the write path or does not.

Then the surfaces. The cluster speaks the etcd v3 API, so its key-value store,
change streams and point-to-point queues are addressable by any language with an
etcd client and nobody has to adopt a bespoke one. Queues with order and a
delivery guarantee; a key reaching a Python function with no SQL on the way; and
the distinction between a notification and a stored message, which is the
difference between a system that loses work quietly and one that does not.
Outward from there, the bridge: AMQP 1.0 and JMS, MQTT 5, Kafka, HTTP and
CloudEvents, so the cluster joins the traffic a company already has rather than
replacing it.

Then reading. ClickHouse as a shadow cluster and as a queue destination, and
MPP through DataFusion planning against the topology the cluster already
declares - chapter 26's `yt_info('p:')` answer put to its intended use. This is
where Part 1's analytical boundary is finally built on: a planner that knows
where rows live and how to cut them can read in parallel without asking the
transactional path for anything.

And then the edges. SQLite and Turso for embedded configuration, the lite node
as a leaf availability zone, and hybrid clusters spanning PostgreSQL, MySQL and
SQLite. Commuting patches - the row change that blocks nobody - and documents
over the MongoDB API and `jsonb`, which is where concurrent edits stop colliding
and start merging, a different answer from Part 1's refusal and an honest one
for the data that suits it. Data placement across PostgreSQL, ClickHouse, Mongo
and S3, decided rather than defaulted. Service discovery through DNS. It closes
with a local language model as glue, and - in the chapter that matters more -
with that model's measured quality and the guardrail around it.

## Part 5. YUI: the cluster's face

**Almost every operation in this system is a row in a table and almost every
status is a `select`, which is the right API and a poor interface.** Chapter 29
showed that operating a cluster through SQL works; Part 5 is the admission that
it works better when something reads those rows for you, and it continues that
chapter directly.

It argues first why SQL stays the API even once there is a face - because an
interface that is the only way in is a single point of failure for operations,
and because every screen in this part is a query a person could have typed.
Then `ytctl`, the console installer and operator that shows every command it
runs; the web interface built into the cluster rather than deployed beside it;
the dashboard designed for the five seconds an operator has; and a typed editor
over a single cell of configuration, which is the only humane way to edit the
rows chapter 29 described.

Basic configuration requirements, then no-code forms and flows - choosing a base
and the plan that follows from it. Sign-in through `signon`, bearer tokens
against proof of possession and which one an operator console actually needs,
BPMN for approvals and processes, LABAC in the interface, and audit in the
interface - each of which is a Part 3 mechanism given a surface.

It closes with the status and the roadmap as they stand - done, in progress, not
started - because this is the part of the system that changes fastest, and a
roadmap printed honestly ages better than a feature list printed optimistically.

## A plan that is not yet anyone's chapter

One thing is planned and belongs to none of the four parts above: a small
specialised language model, trained for this job alone, that reads a schema and
the traffic against it and proposes the cluster's synchronisation settings -
which table gets which level, where a zone rule or a shard group would pay - in
the same breath as the PostgreSQL settings a tuning advisor already suggests.
Chapter 17 gives the procedure for choosing a level per table by hand; this
would be that procedure offered as advice, with the operator still deciding. It
is a plan rather than a product, and it is written here so that it is not
mistaken for one.

## One sentence

The letters are not a choice between three goods but a bill, itemised and
payable per table; the work of the last twenty-nine chapters was to read that
bill out loud, and the work of the four parts that follow is everything a
database still has to do once the bill is settled.

## Sources

- `cap/p1/00-part.md` - the part's own statement of what it is for, which the
  first section restates and does not extend.
- `cap/p4/00-part.md`, `cap/p3/00-part.md`, `cap/p2/00-part.md`,
  `cap/p5/00-part.md` - each part's scope in its own words, and its chapter
  count.
- The chapter lists of Parts 2 to 5, which are the structure the four sections
  above follow; no chapter is described beyond what its title and its part's
  landing page state.
- The chapters of Part 1 only, for the recap. Every figure's own source is cited
  in the chapter that carries it, and this chapter deliberately introduces no
  document that those chapters did not already use.

<!-- nav -->
*[&larr; 1.29 Operating it with SQL, and proving it](29-operating-it-with-sql-and-proving-it.md) &middot; [up: Part 1](00-part.md) &middot; [Part 2 &rarr;](../p2/00-part.md)*
<!-- /nav -->
