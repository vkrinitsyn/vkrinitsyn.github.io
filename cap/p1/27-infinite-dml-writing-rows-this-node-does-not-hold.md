---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "27"
order: 127
title: "Infinite DML: writing rows this node does not hold"
permalink: /cap/1/27-infinite-dml-writing-rows-this-node-does-not-hold/
---

# 27. Infinite DML: writing rows this node does not hold

> Chapter 26 closed a door: not propagated means not readable, with query
> forwarding and read-through caching both considered and rejected. This chapter
> is the one exception, and it matters that the exception is a **write**. An
> application issues the same statements for rows this node does not own; the
> write is forwarded to the owners, and a short-lived local copy exists only so
> that SQL's own read-modify-write shape still works. It is a design - revision
> fourteen of one, decided in review, with no code yet - and the most useful
> part of it is the thirteen revisions of *not* doing it.

## What is being added, and what is deliberately not

The pattern this exists for is the ordinary one: insert a row, read it back,
modify it, read it again - inside one transaction, in one application, written
once for every row whether this node owns it or not.

What is *not* being added: general reads of foreign rows. The copies serve that
pattern, within a short window, and nothing else. There is no read-through
cache, no forwarding of a `SELECT`, and no promise that a foreign row is
readable here at all. Chapter 26's boundary stands; this is a hole cut for one
shape of transaction, not a door.

The honest status, before any of the mechanism: **analysis and architecture, no
code**. Four implementation phases are planned with their test criteria written,
and this chapter is careful throughout to say which claims are about behaviour
and which are about intent.

## First, a refusal that names the next action

The first phase is not the mechanism. It is the error message.

| Statement on the native table | Answer |
|---|---|
| inserting a foreign row, the feature off | an error naming the row's owner and the setting to turn on |
| inserting a foreign row, the feature on | an error naming the row's owner and the view to write through |
| updating or deleting a foreign row | matches nothing: the row is not here, so no trigger fires |
| anything on an owned row | as today |

Two things in that table are worth more than the feature. The first is that each
refusal **names the next action** - chapter 03's rule that a refusal with a
message is a correct outcome, applied to a case where the application genuinely
cannot guess. The second is what it replaces: today that refusal has no SQL
state of its own, so the client sees a lost connection. A refusal that arrives
as a transport error is chapter 25's lying signal in its purest form, and the
fix is a code in a vendor class that cannot collide with the database's own.

The update-and-delete row is also deliberate: matching nothing is the honest
answer, because the row is not here and nothing local could notice that it
exists elsewhere. The design records it as "won't work anyway, by design" rather
than inventing a partial behaviour.

*Example: `ex/p1/27-refusal/`.*

## One name the application writes

A view is that name. It appears when the table's configuration row turns the
feature on, and from then on the application writes it for own and foreign rows
alike:

- **Own rows pass straight through** to the native table - a plain wrapper, whose
  write is the ordinary cluster write of chapter 14. The routing decision is made
  from the node's shard map, cached in the backend, so it costs no extra call.
- **Foreign rows are forwarded** to the key's owners, and the resulting image is
  kept in a local copy so the next statement in the same transaction can see it.

The view carries the native table's column defaults, explicitly, because an
insert through a view fills omitted columns from the *view's* defaults and not
from the table's - a detail that would otherwise turn every identity column into
a null.

Three settings live in the table's own configuration row and replicate with it:
the flag, the name of a timestamp column of the native table, and a number of
seconds. **The flag is refused without the other two**, by the operator tool and
by the server, and the column check belongs to the server because the tool
cannot see the table. If a later schema change drops or retypes that column, the
feature turns itself off and foreign writes go back to naming the reason until
the configuration is fixed. A null in that column counts as expired.

That is chapter 16's lesson in a new place: a setting whose prerequisites are
not enforced is a setting that will be wrong in production, so the refusal
happens where the truth is visible.

*Example: `ex/p1/27-one-name/`.*

## The copies: one parent, children that come and go

The local objects live in their own schema, so the cleanup can never drop
anything outside it.

| Object | What it is |
|---|---|
| the view | the name the application writes |
| the copies' parent | empty by construction - a constraint that cannot hold, not inherited; reading it reads every copy |
| the copy tables | the parent's children, one per window, written only by the server |

The details that matter are the ones that make a copy *not* a replica:

- **Indexes are not inherited**, so each copy gets the native table's primary key
  and unique indexes plus an index on the timestamp column - which is what makes
  the expiry check one lookup.
- **Foreign keys are not copied**, because they are checked at the owner, where
  the parent row lives.
- **No triggers at all**, so a copy never replicates and the native table's own
  triggers never run on one.
- **One side per key**: the native table holds only owned rows and the copies only
  foreign ones. An ownership change - a reshape, or a ring change from chapter 21
  - purges this node's copies of keys it now owns, locally, with nothing to
  synchronise.
- **Names are recorded in configuration rather than composed and parsed**, because
  a composed name is ambiguous and identifiers are capped at sixty-three bytes.
- **Privileges**: the application gets the view and the function; the parent and
  the copies are granted to nobody. That, and not a convention, is what keeps
  writes off the copies.

<figure>
<img src="/cap/img/p1-27-objects.svg" alt="the view, the parent, the copies and the native table, with who may write which">
<figcaption><b>Figure 1.27.1.</b>
The view, the parent, the copies and the native table, with who may write
which.
</figcaption>
</figure>

## Why the obvious design waits on itself

This is the part worth the chapter, and it is a lesson about PostgreSQL rather
than about clusters.

Revisions eleven to thirteen did the natural thing: swap the view each time a
copy table appears, so the view always names exactly the current set. It cannot
work, and the reason is a lock ordering that cannot be rearranged:

- replacing a view takes an **exclusive** lock on it;
- a writer inside a statement on the view holds a **row-exclusive** lock on the
  view until its transaction ends;
- so a writer that waits for the swap it needs **is waiting on itself**.

The consequence in those revisions was that writers had to bounce with a
serialization failure every time a copy table was created - a retry storm built
into the design. Partitions fail for the same reason: attaching a partition takes
an exclusive lock on its parent.

The settled design removes the conflict instead of scheduling around it. There
is **one** parent, which joins the view once, and copy tables join the *parent*
as inherited children. Joining a child takes a lock that does not conflict with
the view's readers or writers, so a copy can appear while statements are running
on the view. The view therefore changes exactly **once in its life** - at the
first foreign insert or pull - which costs exactly one serialization failure per
view, ever, for the writers in flight at that instant. After that:

- a writer that needs a new copy **waits on a per-view mutex** while the server
  creates it, instead of bouncing;
- the writer's own transaction sees the new table at once, because the planner
  takes the parent's children from the catalog rather than from the transaction's
  snapshot;
- prepared statements re-plan on the change by themselves.

The transferable form: **a lock you must take to change a shared object is a lock
you must not already be holding** - and in PostgreSQL a view is a shared object
that every writer on it holds. The same mutex then serialises the parent's first
join, the drops, and the rebuild after a schema change, which is the whole of the
concurrency design in one sentence.

*Example: `ex/p1/27-one-view-change/`.*

<figure>
<img src="/cap/img/p1-27-lock-cycle.svg" alt="the rejected design's wait-on-itself, beside the inherited child that conflicts with nothing">
<figcaption><b>Figure 1.27.2.</b>
The rejected design's wait-on-itself, beside the inherited child that
conflicts with nothing.
</figcaption>
</figure>

## The pattern's "insert for update"

SQL's usual way to hold a row before modifying it is unavailable twice over:
there is no local row to lock, and PostgreSQL rejects locking a union anyway. So
the design replaces the lock with a **copy**: a function that pulls rows which
already exist at their owners into the current copy table, so that the update
which follows finds them through the view.

```
begin;
  select yt_pullshard('public.orders', '[ … store_id = 7, id = 42 … ]');
  update <the view> set status = 'paid' where store_id = 7 and id = 42;
commit;
```

The specification is an array of conditions - a column, an operator (equality,
membership, or a half-open range), values and their type - and **the shard column
must be among them** with equality or membership, because otherwise the server
cannot know whose owners to ask.

Then the part that should be copied by anyone building something similar: **no
SQL text reaches the owners.** Each column is checked against the catalogue, each
type resolved by the database's own type lookup, the identifiers quoted, and the
values bound as parameters and cast *at the owner* in its own session - so an
ISO date reads the same under any date style. The format belongs to the server,
not to the extension, so it can gain operators without a new extension version.

The call returns how many rows it pulled, or how many were already here, or
zero. Four behaviours in it are each a decision:

- **Rows already here are not pulled again**, because a stale copy is caught at
  the update rather than at the pull.
- **A pull over the cluster's limit fails whole, inserting nothing** - and the
  reason is the good one: a partial copy would read as the whole set to every
  later call.
- **The copies are held for the caller's transaction** with a share lock, so
  nothing can drop them while it runs.
- **Under repeatable read or serializable the call is refused inside a
  transaction block**, because the transaction's snapshot is older than the
  copies the server just committed. On its own it still works, and the next
  transaction sees the rows. That is a limit stated rather than papered over.

An upsert is not available as one statement, because PostgreSQL does not support
conflict handling on a view with instead-of triggers. The pattern becomes: pull,
then update if it found something, insert if it did not - and an insert that
loses a race fails as a duplicate from the owner, with the retry taking the
update path.

*Example: `ex/p1/27-pull-then-update/`.*

## Staleness, windows, and a drop that waits

A copy can be stale, and the design says where that is caught: at the write, by
the owner's compare-and-set - chapter 16's refusal code, doing exactly the job
chapter 16 gave it. Before that failure reaches the client the server refreshes
the copy from the owner's row, so the client's retry works on fresh data.

The expiry is windowed rather than per-row. A copy table takes new rows for the
configured seconds after its creation; an update moves a row's image into the
current copy and out of an older one; and a copy is dropped **whole** once its
window is over and its newest timestamp is older than the configured age. There
are no row deletes and no vacuum, which is the real reason for the window: an
ephemeral table is cheaper to drop than to clean.

The drop is also where the design is careful:

- it takes an exclusive lock on **that copy only** - never the parent, never the
  view - so it waits for every transaction still holding that table, and a
  transaction keeps every copy it wrote, pulled or read until it ends;
- it runs with a short lock timeout and is retried on the next tick, so a
  statement that meets a pending drop waits at most that long and then reads the
  parent without that table;
- it is allowed only inside the shadow schema and only for tables recorded as
  that view's.

Normally there are at most two copies per view: the current one and its
predecessor until its rows expire.

And the sentence that bounds the whole feature: **this node is not an owner and
receives no later changes of these rows, so a copy can be stale for reads while
it lives. Writes are always checked at the owner.**

<figure>
<img src="/cap/img/p1-27-window.svg" alt="two copy windows, a row moving forward into the current one, and the drop that waits for a transaction">
<figcaption><b>Figure 1.27.3.</b>
Two copy windows, a row moving forward into the current one, and the drop that
waits for a transaction.
</figcaption>
</figure>

## What the cluster side has to admit

Three concessions in the consensus layer, each small and each load-bearing:

- The leader admits a **forwarded** entity whose party is the key's **owners**,
  sized over the owners only - chapter 19's derived party, with its membership
  coming from the placement rule rather than from the writer's scope.
- For such an entity the leader **skips its own stale-copy check**, because the
  owner's compare-and-set validates instead. One check, in one place, rather than
  two that can disagree.
- A pull is a plain **read** at the owners: no entity, no party, nothing logged.

And one line that connects this chapter to three others: the recovery path, the
commit-time sinks and the reconciliation **all skip rows this node does not
hold**. Which is why chapter 23's repair has nothing to say about a copy - a copy
is not a replica, and the machinery that keeps replicas honest deliberately does
not see it.

## Thirteen revisions of not doing it

The most instructive section of the source document is the list of designs that
were tried and dropped. Each failed on one of exactly three things.

**The application would have to know something.** Shadowing names through the
search path, so that the application's unqualified name resolves to a different
object, was dropped for qualified names. Creating the view only at the first
foreign write was dropped because the application would then have two names to
write.

**The row count or the returned row would be wrong.** A before-trigger returning
null gives a wrong count and no returned row - which is the same class of defect
as chapter 24's warning against using an affected-row count as a signal. A
client-side redirect to another node was dropped because drivers cannot follow
one.

**A lock would wait on itself.** Swapping the view per copy table, and using
partitions, both fail on the view's exclusive lock, as above.

Three more were dropped for being larger than the problem: putting foreign rows
into the real table (it puts them into storage that is supposed to be disjoint),
adding a timestamp column to the copies (the native table's own column serves,
named in the configuration), and pulling for plain reads (the copies serve the
pattern, and the function pulls in order to modify). Two things stay possible as
*separate* tools rather than as part of this: an autonomous forward of a single
statement, and a routing proxy in front of the nodes.

That list is worth more than the design it surrounds, because a reader building
something similar will reach for three of those alternatives first.

## Where the argument fails

**There is no code.** This is revision fourteen of an analysis with four phases
planned and their test criteria written. Everything in this chapter is intent,
and the chapter's status table says so claim by claim.

**It applies only to a table sharded with a disjoint rule.** Mirrors - a
placement that deliberately keeps a second copy - are an open question, as are
pinned owners that are offline.

**A shard-key move is refused outright** in the first version: changing the
column that decides ownership is not a write this pattern performs.

**Stale reads are permitted by design** within the window, for foreign rows, on
a node that is not an owner. An application that reads a foreign row through the
view and treats what it sees as current has misunderstood the feature - and
nothing in the design prevents that reading.

**The strictest isolation levels cannot use the pull inside a transaction.**
Which is to say: the feature is for read-committed applications.

**The operational surface is real.** A schema of shadow objects, a function, a
per-view mutex, a drop loop, a rebuild path for schema changes, and a
three-field configuration triple - per table that wants it, for one shape of
transaction.

**Nothing is measured.** Not the forwarded write, not the pull, not the drop, not
the one-off serialization failure. The phases name their test criteria; no
numbers exist.

## What follows

Chapter 28 leaves the write path for the flow around it: where rows come from and
where they go on commit - the sinks, the analytical reads that take no part in
the write path, and the stabilised data that makes a long report safe to run on a
cluster that is still being written to.

## Examples

- `ex/p1/27-refusal/` - a foreign insert before the feature is on, and the two
  errors that name what to do.
- `ex/p1/27-one-name/` - the same insert and update SQL for an owned and a
  foreign row, through one name.
- `ex/p1/27-pull-then-update/` - the pattern's insert for update, with the counts
  the call returns in each case.
- `ex/p1/27-one-view-change/` - the single serialization failure in a view's
  life, and the mutex that replaces it afterwards.

## Sources

- `yt-cluster/infinite-dml.md` - the whole design: the revision-fourteen
  decisions, the scope and the three settings with their refusals, the error codes
  the native table answers, the objects and their lifecycle, the instead-of
  trigger's routing table, the pull function with its specification and its five
  steps, the windows and the drop, the consensus concessions, the four phases with
  their test criteria, and the list of considered-and-dropped alternatives with
  the open questions.
- `yt-cluster/topology.md` - the "not propagated means not readable" rule this
  chapter is the exception to, and the rejection of query forwarding and
  read-through caching that makes it the only one.
- `cap/p1/19-virtual-dynamic-partitioning.md` and
  `cap/p1/21-sharding-and-placement-you-can-plan-against.md` - the derived party
  and the placement rule whose owners a forwarded write is sized over.

<!-- nav -->
*[&larr; 1.26 Hierarchy: the key to limitless](26-hierarchy-the-key-to-limitless.md) &middot; [up: Part 1](00-part.md) &middot; [1.28 Data flow: sources and destinations &rarr;](28-data-flow-sources-and-destinations.md)*
<!-- /nav -->
