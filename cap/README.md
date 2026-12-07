---
layout: book
book: cap
lang: en
kind: front
order: 0
title: "Solving CAP"
permalink: /cap/
---

# Solving CAP

### Consistency, availability and partition tolerance as per-table configuration - and what it costs

*Vladimir Krinitsyn*

[Articles](https://vkrinitsyn.github.io) &middot; [the article this grew from](/cap.md) &middot; [YT Cluster](/yt/) &middot; [the plan](PLAN.md) &middot; [Русский](ru/README.md)

## Contents

- **[Part 1. Solving CAP - a practical guide](part1.md)** - Theory + practice.
- **[Part 2. SGE: schema in a cluster](part2.md)** - DB Schema migration tool.
- **[Part 3. Security: LABAC](part3.md)** - Simplifying [ABAC](https://en.wikipedia.org/wiki/Attribute-based_access_control). 
- **[Part 4. Microservices and beyond](part4.md)** - Serverless architecture.
- **[Part 5. YUI: the cluster's face](part5.md)** - nocode dashboard

---

## Annotation

The CAP theorem is a theorem, and nothing in this book breaks it. What this book
disputes is the habit built on top of it: resolving the trade-off **once, for a
whole cluster, at design time**, and then living inside that decision for the
life of the system. DynamoDB chose for you. Spanner chose for you, and chose a
private wide-area network while it was at it. CockroachDB chose, and priced the
choice. Every one of those is a defensible engineering position, and none of
them is a position you can change on a Tuesday because one table turned out to
need something different from the other four hundred.

This book is an account of the other route, taken to the end on a real system:
make the level of consistency a property of **the table**, declared as a rule,
rewritten while the table is being written to - and then publish what each
setting costs in milliseconds. It is written from vanilla PostgreSQL plus an
extension and a server process, on hardware you own, with no forked engine, no
dedicated master and nothing to promote when a node disappears.

It is a practical book. It takes the write path apart statement by statement and
accounts for every microsecond. It shows the configuration that runs 1.7x faster
than PostgreSQL's own synchronous replication, and on the same page the
configuration that runs 4.1x slower, because printing the first without the
second is how benchmarks become advertisements. It describes the reshape
protocol that moves a partition while writes continue, and the nine defects
found while proving the protocol worked - alongside the 231 unit tests that
caught none of them. It reproduces all 51 Jepsen findings and what each fix was.

Five parts: the cluster core; the platform that grows around a database able to
hold application logic; the security model that becomes necessary once it does;
the schema discipline without which a multi-writer cluster cannot be changed at
all; and the operator's surface. Written for engineers who run PostgreSQL on
their own hardware and have been told their only route to scale is a rewrite or
a contract.

---

## The parts

### Part 1 - Solving CAP: a practical guide

Theory, confirmed by practice. A production schema is not the register the theorem is about:
four reads for every write, and the writes in that remaining fifth already split
by a user, a tenant, an account. The workload arrives pre-partitioned, and the
trade-off binds only where those boundaries are crossed - so this part argues
before it documents. Transactions are not a banking feature, and a relational
schema is not advice: uniqueness, foreign keys and checks are business rules the
database can enforce, and moving them into application code retires the
enforcement, not the rule. Hence the line the part turns on - eventual
consistency is correct until a read becomes an input to a write, or a constraint
has to hold on more than one machine. Then where the algorithm belongs: not in a
shard router, a dual write and a nightly reconciliation, and not in a forked
engine either. Only then the mechanism: consensus with no single entry point,
the write path in microseconds, consistency as per-table configuration,
transaction boundaries derived at runtime, zones and shards rewritten online,
divergent copies voted on and repaired, hierarchy - and the test estate that
backs all of it, including what it does not cover.

*[Read Part 1](p1/00-part.md)* &middot; [one page](part1.md)

### Part 2 - SGE: schema in a cluster

DB Schema migration management tool by practice.

The unglamorous part that decides whether any of the rest works. A cluster whose
nodes disagree about what a column means has no consistency left to defend, so a
schema change has to be ordered against ordinary writes on every node - which is
a distributed-systems problem wearing a DBA's clothes. The industry standard
kept and the JVM dropped: versioned, immutable and repeatable scripts, tracked
by checksum per environment, next to a whole schema declared in one YAML file
and turned into SQL for you. Expand and contract, and what breaks when it is
skipped. A migration rolled node by node through rows in a table, and recovered
when it halts halfway. One declaration against PostgreSQL, MySQL and SQLite, with
the limits of that stated rather than implied.

*[Read Part 2](p2/00-part.md)* &middot; [one page](part2.md)

### Part 3 - Security: LABAC

Every node accepts writes, so every node holds key material: that is the threat
model, and it is harsher than a single-primary one. The chain of protection from
root to master key to node key to application key, and what the loss of each
costs. Secrets kept encrypted inside the cluster, readable only on nodes an
operator approved. Identity, single sign-on and machine accounts. Then LABAC -
leveled attribute-based access control - its model, its mapping from roles, and
the three places enforcement can live: in Rust, in SQL beside row-level
security, or as a rewrite in the proxy, each with a different thing to lose.
Column encryption, filtering on the way in and out, key rotation, approvals as a
modelled flow, and an audit record meant to be read. Parts of this are design
rather than product, and the chapters say which.

*[Read Part 3](p3/00-part.md)* &middot; [one page](part3.md)

### Part 4 - Microservices and beyond

What becomes possible, and what becomes unnecessary, once the database has
consensus, a queue and a runtime of its own. Python functions running next to
the data on insert, update and delete. A key-value store, change streams and
point-to-point queues behind the standard etcd API, so any language with an etcd
client is already a client. A message reaching a Python function with no SQL on
the way. Bridges to Kafka, JMS, MQTT, HTTP and CloudEvents. ClickHouse as a
shadow cluster and DataFusion planning against the declared topology. SQLite for
the embedded node at the edge. Documents whose concurrent edits commute instead
of colliding. Where data should live, decided rather than defaulted. And a local
language model that answers in whichever dialect of SQL the data's location
demands.

*[Read Part 4](p4/00-part.md)* &middot; [one page](part4.md)

### Part 5 - YUI: the cluster's face

Almost every operation in this system is a row in a table and almost every
status is a `select`, which is the right API and a poor interface. This part is
about the interface: a console installer that shows every command it runs, a
dashboard built for the five seconds an operator has, and a typed editor over a
single cell of configuration. Sign-in through the identity service, bearer tokens
against proof of possession and which one an operator console actually needs,
approvals as a modelled process, and what a user at a given level may see. It
closes with the roadmap as it stands - done, in progress, not started - because
this is the part of the system that changes fastest.

*[Read Part 5](p5/00-part.md)* &middot; [one page](part5.md)

---

## How to read it

Part 1 stands alone and assumes only PostgreSQL. Parts 2 to 5 assume Part 1's
vocabulary - *subterm*, *party*, *frame*, *counting set*, *leaf AZ* - and each
is otherwise independent of the others. Appendix A is the glossary; Appendix D
collects every measurement in the book into one table with its full conditions,
so no number has to be taken on trust.

Three conventions worth knowing before the first chapter:

- Every claim about a feature carries its state: **shipped**, **tested**
  (shipped and covered by a named public check), **design** (specified, not yet
  built) or **not built** (considered, deferred, with the reason). A design is
  never described as though it were a product.
- Every number carries the baseline it was measured against, the node count,
  the concurrency, the network round-trip time and the per-table configuration.
  Numbers without those are not evidence.
- The product was called **YaXAHA** until October 2026 - "Yet Another XA HA" -
  and is called **YT Cluster** now. The older name appears once more, in Part 1,
  and then not again.

---

*Status: the plan and this annotation are complete; the parts are being written.
See [the plan](PLAN.md) for the chapter list, the source map and the order of
work.*
