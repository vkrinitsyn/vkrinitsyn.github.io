---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "17"
order: 417
title: "Documents: MongoDB API, `jsonb`, and commuting patches"
permalink: /cap/4/17-documents-mongodb-api-jsonb-and-commuting-patches/
---

# 17. Documents: MongoDB API, `jsonb`, and commuting patches

> Chapter 16 stated the law: two patches against one base commute when they
> are disjoint, and the later one is refused when they are not. This chapter
> is the surface the cluster builds on it. A document lives in a `jsonb`
> column or in DocumentDB's BSON column, and a MongoDB driver can reach the
> second through DocumentDB's gateway. Two writers on different paths of one
> document both land on every node; a writer on a path someone else changed
> is refused with `55409`. The chapter says where the behaviour is switched
> on, what a path is, how arrays and numbers bend the rule, what "neither
> waits" really costs, what one document written by every node measures at
> three commit levels, and what the MongoDB API in front of it does not yet
> have. The reader should finish able to configure a document table, predict
> which concurrent writes merge, retry or refuse, and say why the MongoDB API
> here is a document surface and not a MongoDB cluster.

## Three ways in, one merge path

A document reaches the merge in one of three ways:

- an ordinary `jsonb` column, written with plain SQL;
- a `documentdb_core.bson` column - the `document` column of DocumentDB's
  `documentdb_data.documents_<id>` tables;
- the MongoDB wire protocol, through DocumentDB's gateway, which lands in the
  same BSON column.

DocumentDB is an MIT-licensed open-source project that describes itself as a
MongoDB-compatible document database built on PostgreSQL: an extension for
BSON, an extension for the CRUD API, and a gateway that turns MongoDB API
calls into PostgreSQL queries. YT Cluster does not bundle the gateway.

All three end in the same place: the receiver of a replicated UPDATE - a
member of the write's party, or a node applying it after the commit - turns
the writer's old and new document into the set of changed paths, and both
the patch it applies and the precondition it checks address those paths
only. The `jsonb` merge is **shipped** (YT Cluster 0.18.81, with arrays by
key and word-level text in 1.19.0); BSON columns that replicate and merge
path by path are **shipped** in 1.20.6, with the cargo feature `documentdb`
in the default `ytserv`. What DocumentDB keeps in its own catalog -
collections, indexes, users, scheduled jobs - is not replicated, and the
section on open items is the list.

## Merge is a row in the table's configuration, and a computation at the receiver

The behaviour is per table, in the table's module-`A` row, encoded by
`ytctl --encode-table-cfg` from a spec:

| spec | what merges |
|---|---|
| `merge` | `jsonb` and BSON by path, arrays by position |
| `merge_all_fields` | and every changed number as an increment |
| `merge_inc=col1,col2` | and those columns' numbers as increments; other numbers stay values |
| `merge_text=col1,col2` | and those text columns as a three-way line patch, word by word within a line both sides rewrote |
| `merge_key=<column>[.<key>...]:<field>` | and that array by element identity |
| `merge_async` | committed locally first, checked in after; with `cluster_commit=nodes>=1` |

`merge_all_fields`, `merge_inc`, `merge_text` and `merge_async` each imply
`merge`, and the options combine. `yt_info('a:<table>')`
prints what a node actually loaded; the cluster's merge test asserts it in
band, before any other check, on every node, because every later assertion
would also pass on a lucky arrival order with the feature off
(`yt-cluster-lite/tests`, `topology/96_jsonb_merge.sh`).

Without `merge`, a replicated UPDATE of a document is a compare-and-set of
the whole column: the receiver sets the writer's new document where it still
holds the writer's old one. Two writers of disjoint keys then fail each
other's precondition, and one of the patches is lost on some nodes.

Nothing on the wire changes when `merge` is on. The trigger already sends
the old and new value of every changed column, so the cluster WAL, the relay,
the commit sinks and reconciliation keep receiving whole documents, and every
receiver computes the same paths from the same two images. The merge is a
computation at the receiver, not a new message format.

## What a path is in a `jsonb` document

For each changed `jsonb` column that is not part of the primary key and has
neither image NULL, the receiver walks both images:

- it recurses through objects, and through arrays by position (next
  section);
- a key whose value changed in any other way - a scalar, a type change - is
  one path; a key gone from the new image is a `Remove`, every other path a
  `Set`;
- a change of a scalar root is the path `[]`, the whole value;
- the set is prefix-free and sorted.

The fallback is `[]` too: if either image does not parse, or the two values
are equal although their texts differ, the column is compared as a whole
value. A `json` column (no `=` operator) and any column with a NULL side stay
whole-value compare-and-set, and every other changed column is compared
column by column. So the merge is path-level for `jsonb` and BSON and
column-level for everything else.

The statement is built so that PostgreSQL, not the receiver's code, extracts
every value from the writer's images, and it reads the current document
rather than a literal:

```sql
update s.t set
  doc = (jsonb_set_lax(doc, $p1::text[], ($n::text::jsonb) #> $p1::text[],
                       true, 'raise_exception')
         #- $p2::text[])
where pk = $k
  and jsonb_typeof(doc #> ($p1::text[])[1:cardinality($p1::text[])-1])
      = 'object'
  and (doc #> $p1::text[])
      is not distinct from (($o::text::jsonb) #> $p1::text[])
  and (doc #> $p2::text[])
      is not distinct from (($o::text::jsonb) #> $p2::text[])
```

Each path is set from the new image and checked against the old one. The
parent-is-an-object clause matters: `jsonb_set` silently does nothing when a
concurrent writer removed the parent, and that is an intersection, so the
row must not match. The statement's text depends only on the columns and the
number and kind of paths, never on values or key names, so the apply path can
cache it. The unit tests for each of these rules run in the nightly
(`ycluster::merge::tests` in run `20261204-133615`). **Tested.**

## Arrays merge by position, by append or by key - and the middle insert refuses

Chapter 16 showed why a list is the hard case for commuting patches: a
position moves when something is inserted or removed below it. The merge
handles four array shapes.

- **Same length** in both images: one path per changed index, recursing into
  an element that is an object or a same-length array. The precondition is
  that element only, plus that its parent is still an array (`#>` would read
  `"1"` as an object key). An update of element 1 composes with a different
  element 3 changed elsewhere.
- **A pure append** - the old array is a prefix of the new one: one `Append`
  that adds the new elements to the array the receiver holds, with the
  precondition that the array still has the length the writer read. An
  element update below the end composes with it; a second append does not,
  because two appends landing in each node's arrival order would leave the
  copies in different orders.
- **Anything else** - an insert or removal in the middle, a shrink, a
  prepend, a move, or more than 64 changed elements - is merged three-way at
  the receiver through `diff-doc-rs`, with each distinct value reduced to a
  token. Its rule is chapter 16's: a change at or after an index the other
  side inserted or removed at intersects, so a middle insert over an element
  changed further on is refused.
- **Keyed**: `merge_key=<column>:<field>` names an array whose elements are
  merged by identity, and an array whose elements are all objects with a
  unique scalar `id` is keyed by it without configuration. Elements are
  matched by key, both sides' changes to one element are merged field by
  field, a removal against a change is an intersection, and the order of the
  surviving keys comes from `diff-doc-rs`. Only tokens pass through the
  library, so every number keeps its text.

The limit is stated in the design itself: in an unkeyed array an element's
identity is its index, so a concurrent middle insert that shifted the array
elsewhere is caught only when the value now at that index differs from what
the writer read. A duplicate value at that index composes onto the shifted
element.

`96b_merge_more.sh` stages each shape against a copy changed out of band on
one node, under `cluster_commit=all`. In run `20261204-133615` it passed:
an element update over a diverged index commits and node n4 holds both
changes; an append onto an array that grew elsewhere is refused with
`55409`; an element update over an array that grew elsewhere commits; a
middle insert against a diverged array is refused; a keyed update over an
element put in front elsewhere commits; removing an element changed
elsewhere is refused. Each refusal left no trace on its origin. **Tested.**

## The one same-path write that does not refuse: a number

Everything else in this chapter is read against one exception. Under
`merge_all_fields`, or for the columns named in `merge_inc`, a changed
number merges as a delta:

| kind | SET | precondition |
|---|---|---|
| numeric column (`int2`..`int8`, `float4`, `float8`, `numeric`) | `col = col + ($new - $old)` | none on that column |
| number leaf of a `jsonb` column | `jsonb_set(doc, $p, to_jsonb((doc #>> $p)::numeric + delta))` | the leaf is still a number |

PostgreSQL computes the arithmetic, in `numeric` for integers, `numeric`
columns and `jsonb` leaves, in `float8` for float columns. Concurrent
increments of one counter from different nodes all survive and never refuse.

The design names four limits. Under `merge_all_fields` every changed number
of the table is a counter, so a status code or a foreign key in a numeric
column would have its delta added; a table that also assigns numbers names
its counters in `merge_inc` instead. Floats converge only up to rounding,
because float addition is not associative. An increment is not idempotent: a
physical copy that re-pulls work already in its snapshot applies it twice,
where a compare-and-set would miss. A result out of the column's range is a
database error that aborts the party. The exception applies to `jsonb` leaves
and numeric columns only: for BSON documents the leader compares two changes
with no increments.

`96b_merge_more.sh` (a) passed in run `20261204-133615`: an increment over a
counter that moved elsewhere committed and node n4 added the delta to its own
value, in the column and in the `jsonb` leaf; three nodes racing three rounds
each committed 9 of 9 increments, one after a retry on `40001`, none refused
with `55409`, and all seven nodes held the identical counter row. **Tested.**

## A DocumentDB document merges by its paths too

A `documentdb_core.bson` column is merged as a document, not as a value. The
type's oid belongs to DocumentDB's extension and differs between nodes, so
the trigger sends such a value as `BSONHEX` followed by the document's bytes
in hex, whatever the session's text setting for the type, and `ytserv`
recognises the document by that prefix.

The receiver reads the document it holds (`encode(document::bytea, 'hex')`,
`for update`, and `nowait` inside a party), merges the writer's change - old
to new - onto it with `diff-doc-rs`'s BSON support, and writes
`set document = decode($m, 'hex')` with the value it read as the
precondition. There are three outcomes:

- it holds exactly what the writer had: it writes the writer's own bytes, so
  DocumentDB's field order survives and a member holds the bytes its origin
  does;
- it holds another change at other paths: it writes both, with the keys
  sorted and `_id` first, so every node that applied the same two writes
  holds the same bytes;
- a path both changed: an intersection, refused with `55409` in the party and
  reported as `[merge-miss]` after the commit.

The leader compares the paths of two such changes the way it compares a
`jsonb` document's, through `diff-doc-rs`'s extended-JSON mapping. Without
the `documentdb` feature a BSON column is a whole value. **Shipped** in
1.20.6. The unit tests that a DocumentDB document is recognised by its
`BSONHEX`, merges by its paths and produces its merge statement ran in
nightly `20261204-133615`. **Tested** as a unit; no nightly script stages a
BSON intersection on real nodes.

## Three BSON functions in the extension, and what they refuse

The extension also applies a patch to a BSON document directly, as it does
to `jsonb` with `yt_diff_apply`:

| function | does |
|---|---|
| `yt_diff_apply_bson(doc bytea, diff bytea) returns bytea` | applies a patch (protobuf `diff_doc.Mismatches`) to a BSON document |
| `yt_bson_to_json(doc bytea) returns jsonb` | a BSON document as relaxed extended JSON |
| `yt_bson_from_json(doc jsonb) returns bytea` | extended JSON back to BSON, each value the type it was |

A document is a `bytea` of its BSON bytes; a cast for DocumentDB's own type
is not provided. The C code is `diff-doc-rs`'s `c/bson_doc.c`, built into the
extension with no libbson.

The mapping decides what a patch path looks like. JSON's own types are
themselves; an int32 is a number and a double a number with a fraction or an
exponent. An int64 inside int32's range is `{"$numberLong": "7"}`, so it stays
int64 when written back; the rest are relaxed extended JSON. So a date's
hunk sits at `["at", "$date"]`, such an int64 at `["qty", "$numberLong"]`
and a decimal at `["price", "$numberDecimal"]`. Documents are written back
with keys sorted and the root's `_id` first; the original key order is not
kept. The functions refuse an integer past int64 (`DD-E502`), a root that is
not a document (`DD-E501`), extended JSON that does not read, BSON that does
not parse, a string with a NUL byte, and invalid UTF-8. A patch's decimal
travels as protobuf, because a JSON number would lose the decimal's scale.

The evidence is in three places. The public test file
`yt-cluster-lite/ytpgc/test_bson.sql` holds 19 assertions - the mapping
both ways, two disjoint patches in either order to the same bytes, a patch
applied by an UPDATE, and the errors - and `topology/29j_bson.sh` runs it on
a node: in nightly runs `20261204-133615` and `20261204-050027` the three
functions were present and all 19 assertions were true. The C side passed
45 BSON checks in `diff-doc-rs` CI run `46789997666` (2026-12-02) and again
under AddressSanitizer and UndefinedBehaviorSanitizer in nightly e2e run
`47387410075` (2026-12-04). **Tested.** A memory loop of 200,000 patches in
one backend with flat RSS is recorded in the extension's design notes, with
no run log; it stays **asserted**.

## An intersecting write is refused with 55409, never with class 40

Chapter 16 gave the rule; here is how a document table applies it.

| path | row present | row absent |
|---|---|---|
| party (two-phase commit) | refused: `55409: merge: row ... holds a different value at doc{k} than the writer read - refused, do not retry; review the row`; the party rolls back | committed with a `[cas-miss]` warning; reconciliation's business |
| apply (after the commit) | cannot refuse: reported as divergent, with a `[merge-miss]` warning naming the paths | the same |

The code is class 55, "object not in prerequisite state", because a driver
retries class 40 by itself, and a retry re-reads, re-applies on top of the
other writer's value and discards one of the two intents. The extension puts
the code in the SQLSTATE field. A message from a party member that carries a
SQLSTATE at position 0 is a verdict, not an availability error: the origin
keeps it, tells the whole party to roll back, and raises it, even when the
refusing member was optional. Refusals are counted as `merge_refused` in
`yt_info('E')`.

A refusal is party-scoped. Only a party member can refuse; by the time an
apply arrives, the transaction has committed. Under `half` the node holding
the conflicting value may not be in the party, and it reports a divergence
after the fact. `cluster_commit=all` is what buys strict refusal, which is
why the staged test runs its intersecting write under `all`.

`96_jsonb_merge.sh` stages the case rather than racing it, because the
window in which two writers read the same base is tens of milliseconds. It
changes node n4's copy of key `k` with the trigger off, then sends one
ordinary write. In run `20261204-133615`: a write to another key committed,
n4 kept its own `k` and received the other change; a write to `k` was refused
with `55409`, read from the SQLSTATE field; it left no trace on its origin.
**Tested.** That case is a `jsonb` column; no run read here stages the same
refusal through BSON or through the MongoDB gateway.

## "Neither waits" is a refusal and a retry, not a lock-free write

The project's own summary of this feature says that two writers of different
paths both land on every node and that neither waits on the other. The first
half is what the tests show. The second needs correcting.

Disjoint paths commute, but the row lock does not. Each origin holds its own
row lock from its UPDATE through its two-phase commit, and a party session
takes the row on its member for the same span. Nothing detects a lock cycle
that spans nodes, so two concurrent writers whose parties cross would each
wait on the other until a timeout.

The leader prevents that with a wait-die rule, for merge tables only. At
check-in it records which nodes hold each write's row lock: its origin and
its party. A later write of the same row from another origin, while the
earlier one is in flight, is handled as follows:

- **disjoint paths**, sequential consistency off, holders known: the leader
  picks a party outside the holders where it can; if the party still
  contains one, the write is refused;
- **anything else** - intersecting paths, a whole column, sequential
  consistency on, holders unknown after a failover - refused at once.

The refusal happens before a subterm is issued, so it leaves no hole. It is
`40001 ... retry the transaction` only where a retry merges onto the older
write: increments, text patches, disjoint paths. Anywhere a retry would set a
value over the older write's unseen, it is `55409 ... do not retry; review
the row`. A session whose statements are deltas can say so with
`set yt_cluster.delta = on`, and its `55409` becomes `40001`. Under `half`
and `all` two parties always share a node, so a concurrent writer of the row
is normally refused; only a small `nodes>=N` party can avoid the holders.

So "neither waits" means: the younger writer does not queue; it is refused
at once and its driver retries. In run `20261204-133615`, three nodes writing
their own keys of one row at the same instant all committed, one after a
retry on `40001`, and all seven nodes held the identical merged document.
**Tested.** The older write may still wait briefly on the younger at the
younger's origin, until the refusal aborts it. A cycle across different rows
- A writes r then s, B writes s then r - is not covered and still ends in a
timeout.

## One document, every node writing it: three commit levels measured

The project has one load built for the document surface:
`yt-cluster-lite/tests/mongodb/`. One collection, one document; each node's
pymongo writer increments a counter at a path of its own (`$inc` on
`<path>.n`), four threads per writer, for 120 seconds, against its own node's
gateway, with `retryWrites=false` and its own retry of any refused increment.
After the writes, every node's copy is read until each path holds its
writer's committed count, or about 90 seconds pass.

| condition | value |
|---|---|
| nodes | 4 (two per docker host) or 6 (three per host), two hosts |
| each database node | 2 CPUs, 2 GB (MongoDB 4-node baseline: 3 GB) |
| each writer | 1 CPU, 4 threads, its own node |
| table | the collection's `documents_2`, `merge`, plus the commit rule per phase |
| software | YT Cluster 1.20.6, PostgreSQL 18, DocumentDB `pg18-1.0.0` |
| baseline | MongoDB 7.0 replica set, `w: "majority", j: true`, through the primary |
| network RTT | not recorded |
| capacity index | not computable: the run records CPU limits, not the host CPU |

| phase | 4 nodes, run `20261029-132954` | 6 nodes, run `20261029-130933` |
|---|---|---|
| 2PC, path merge | 30.6 ops/s, p99 9.7-34.7 s per writer, converged 8 s | 35.2 ops/s, p99 7.2-41.6 s, converged 12 s |
| `cluster_commit=nodes>=1` | 114.1 ops/s, p99 0.53-0.64 s, converged 68 s | 120.2 ops/s, p99 0.48-3.2 s, converged 489 s |
| `merge_async` | 793.5 ops/s, p99 87-153 ms, converged 9 s | 980.1 ops/s, p99 79-159 ms, converged 13 s |
| MongoDB baseline | 1870.1 ops/s (run `20261029-024939`) | 1748.3 ops/s (run `20261029-025732`) |

Every YT phase in both runs ended with every node's counters matching every
writer's committed increments. The 2PC phases recorded no retries; the
`nodes>=1` phases recorded 166 and 365 retries, each a gateway error reported
as "Request terminated due to shutdown on the server" (code 91), with no
increment abandoned. Run `20261130-003001` repeats two phases on 4 nodes with
YT Cluster 1.21.8: 2PC at 31.7 ops/s and `merge_async` at 799.0 ops/s,
converging in 8 and 9 seconds. These figures are read from each run's own
log and result file. **Tested**, by a hand-run harness that is not in the
nightly.

Three cautions belong in the same paragraph as the numbers. The MongoDB
baseline was not re-run in the two YT runs, and its 4-node run used 3 GB per
node, so any ratio crosses runs and a memory limit. The 6-node MongoDB result
reports `counters_match_on_every_node: no`, while its node counter lists hold
four of the six paths its writers wrote - `skills` and `projects` are
missing from them; no source explains the mismatch in words. And a replica
set accepts every write at one primary, while each YT node here accepts
writes for its own path, so the comparison is between two different shapes
of the same load, not two implementations of one.

## `merge_async` buys an order of magnitude and asks one writer per path

`merge_async` changes where the write waits. Under `cluster_commit=nodes>=1`,
an UPDATE of a keyed row of such a table is not checked in while its
transaction runs.

- **The origin** sets the write aside and answers at once, holding no row
  lock across a round trip to the leader. The commit hands the transaction's
  writes to the node's single queue; a rollback drops them. The queue's
  worker makes each row's writes one - the first old values, the last new
  ones, and for a document only the paths its own writes changed - and checks
  that in marked committed.
- **The leader** checks the flag against the table's rule and orders the
  write. Another in-flight write of the row does not refuse it, though a
  blocked row does, and it takes no party: the write is already committed at
  its origin. A refused check-in is retried for about a minute
  and then filed as a critical alert; the write stays its origin's own until
  reconciliation.
- **A member** lays the change over the document it holds by path, with no
  precondition. It records each change's paths and values as they arrive, by
  row, and takes each row's waiting changes as one, the newest value of each
  path, so a change that arrives late never lays a stale value.

The unit tests that a row's writes coalesce, that only an update of a
`merge_async` table under `nodes>=1` is set aside, and that a change is laid
over whatever the member holds ran in nightly `20261204-133615`. **Tested**
as units; **shipped** in 1.20.6.

The contract is the limit. `nodes>=1` is safe only with one data source,
and here that means one source per path: each node writes paths of its own,
and the merge joins them. The measured load satisfies it by construction.
Two transactions writing one path under `merge_async` leave no right copy:
the higher subterm's copy wins, the row blocks on the cluster's sync until
the copies agree, and writes of the same term and subterm are resolved by
hand. Nothing in the table's configuration enforces one writer per path;
the application has to.

## A unique index and a merge collection cannot both be had

DocumentDB builds a MongoDB index as a PostgreSQL index on the node that ran
`createIndexes`, and YT Cluster does not replicate that DDL. So an index
exists on one node and the others scan; a unique index on one node only lets
the other nodes accept duplicates that then fail to apply where the index
is.

A unique index on every node is still not safe. DocumentDB builds it as an
exclusion constraint on its own operator, which YT Cluster treats as opaque.
On a merge collection it is not probed: two nodes inserting one value are
both admitted, and each node keeps the row it applied first. On a plain
collection it is probed, and a write that may hold the value gets `40001`.
A merge table with a unique key beside its primary key raises a warning
alert, once per table, saying such tables are better not synced (1.20.7).
**Shipped.**

Refusing a unique index on a merge collection, with a message that names
the reason, is **design**, not built. What an application can do today is
the trade itself: a collection that needs a unique field uses a plain rule,
accepts slower writes and `40001` retries, and gives up path merging; or that
field is written through one node.

## The MongoDB API is a document surface, not a cluster: eight open items

What runs is document data: a document written through any node's gateway
reaches every node, and changes to different paths merge, under 2PC,
`nodes>=1` and `merge_async`. Everything DocumentDB keeps beside the data is
per node, and the project's own list of what is missing has eight items. All
the changes it proposes are **design**; nothing on it is built.

| # | gap | severity |
|---|---|---|
| 1 | a collection exists on one node only: an implicit create by `insert` (or `create`, `$out`, `$merge`) adds the catalog row and tables on that node, the client gets success, nothing warns; drop, rename and `collMod` are local too | severe |
| 2 | a new collection is not synced: its table needs the two sync triggers and a module-`A` row with `merge` on every node, or writes stay local; without `merge` the document is a whole value and two nodes' changes collide | severe |
| 3 | secondary and unique indexes are per node (previous section) | severe |
| 4 | no load, fault or nightly coverage: only the hand-run `mongodb/run.sh`, one document | warning |
| 5 | a retried write can apply twice (below) | warning |
| 6 | users and roles exist on the node that created them; there is no cluster-wide user | warning |
| 7 | DocumentDB's TTL job runs on every node, so expired rows are deleted once per node, each delete a cluster write | warning |
| 8 | no published install, no DocumentDB version check between nodes, no guide | low |

Item 1 has a sharper edge than it looks: a collection's numeric id comes from
each node's own sequence and appears in the table name and in every row's
shard key value, so the ids must match on every node, and the harness stops
if they differ. Item 5 combines two public facts with one internal one. A
`hello` response whose `msg` is `isdbgrid` means, in MongoDB's own
documentation, that it came from a `mongos` router; drivers compatible with
MongoDB 4.2 and later enable retryable writes by default and retry a failed
write once. The gateway answers `hello` with `isdbgrid`, so a driver given
several gateways may retry on another node, and the record that stops a
double apply sits in a per-collection table with no sync trigger. An `$inc`
whose reply was lost then counts twice. The harness avoids it with
`directConnection=true` and `retryWrites=false`, and an application can do
the same or give the driver one gateway.

Not examined at all: change streams, which read each node's own log; a
driver's `writeConcern` and `readConcern` against `cluster_commit`; and
read-your-writes across nodes under `nodes>=1`. The project's own rule is
that nothing is claimed about MongoDB cluster support until items 1 to 4
pass, and this chapter follows it.

## Where the argument fails

- **"Neither waits" is a retry.** Two writers of one row from different
  nodes do not both proceed: the younger is refused with `40001` and its
  driver retries. A driver configured not to retry turns a mergeable write
  into an error.
- **"On every node" holds after convergence.** Only a 2PC party puts the
  change on its members at commit, and only `cluster_commit=all` makes the
  refusal strict. Under `nodes>=1` and `merge_async` the other nodes hold the
  change later: 9 to 13 seconds for `merge_async` in the runs above, 68 and
  489 seconds for `nodes>=1`.
- **No refusal under load.** The measured load gives every path exactly one
  writer, so `55409` is never exercised through DocumentDB under load. The
  only refusal evidence on real nodes is the staged `jsonb` case.
- **No document-level same-path merge.** The only same-path composition is
  numeric, and it does not apply to BSON documents.
- **An index is not an identity.** In an unkeyed array, a shifted duplicate
  value composes onto the wrong element.
- **The comparison crosses runs.** The MongoDB baseline and the YT phases
  come from different runs, one of them at a different memory limit; the
  network RTT and the host CPU are not recorded, so no figure here can be
  normalised.
- **No accounting.** The runs print end-to-end ops/s and latency
  percentiles, nothing about where the time goes. The 2PC phase's p99 of 7
  to 42 seconds per writer is measured and unexplained. Nothing measures what
  turning `merge` on costs a table that never conflicts, or how large a
  document the path merge is practical on.
- **The Mongo surface is document data, not a database.** Collections,
  indexes, users and the TTL job are per node. The supported claim is that a
  document's concurrent edits merge across nodes; nothing more.

## What follows

Chapter 18 asks where a document should live at all - PostgreSQL, ClickHouse,
Mongo or S3 - and the BSON functions above are one of its inputs. Part 2 chapter
08 is the same library on the schema side. Part 1 chapter 23's `diff_data`
remains the tool for two copies that have already diverged, which is what a
`[merge-miss]` after the commit leaves for reconciliation to repair. The one
thing this chapter could not price - how often real concurrent writes intersect
- has no measurement anywhere in the sources yet.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution:

- `yt-cluster-lite/tests` (PolyForm Noncommercial): `topology/96_jsonb_merge.sh`,
  `topology/96b_merge_more.sh`, `topology/29j_bson.sh`; nightly runs
  `20261204-133615` (`topology-1`, `topology-4`, `unit`) and
  `20261204-050027` (`topology-1`, `topology-4`); `mongodb/README.md`,
  `mongodb/run.sh`, `mongodb/writer/doc.py`, `mongodb/results.yaml` and the
  run logs of `20261029-024939`, `20261029-025732`, `20261029-130933`,
  `20261029-132954`, `20261130-003001`; release notes 0.18.81, 1.19.0,
  1.20.2, 1.20.6, 1.20.7.
- `yt-cluster-lite` (MIT): `ytpgc/test_bson.sql`, `ytpgc/yt_cluster--1.21.sql`.
- `diff-doc-rs` (MIT): CI run `46789997666` (2026-12-02) and e2e run
  `47387410075` (2026-12-04), job `c`.
- The project's pillar 28, "Non-blocking concurrent document operations".

Internal, read for mechanism and not reproduced: the server's design of the
per-table merge (paths, arrays, increments, DocumentDB documents,
`merge_async`, refusals, wait-die), the design of BSON apply in the
extension, the gap list for the MongoDB API, and the merge code.

External: MongoDB documentation, "hello", "Retryable Writes" and "Write
Concern" (mongodb.com/docs/manual, read 2026-12-04); DocumentDB project
README (github.com/documentdb/documentdb, read 2026-12-04).

Earlier chapters this one refers to: chapter 16 of this part; Part 1
chapter 23; Part 2 chapter 08.

<!-- nav -->
*[&larr; 4.16 Commuting patches: the row change that blocks nobody](16-commuting-patches-the-row-change-that-blocks-nobody.md) &middot; [up: Part 4](00-part.md) &middot; [4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3 &rarr;](18-data-placement-postgresql-clickhouse-mongo-s3.md)*
<!-- /nav -->
