---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "14"
order: 414
title: "The lite node as a leaf AZ"
permalink: /cap/4/14-the-lite-node-as-a-leaf-az/
---

# 14. The lite node as a leaf AZ

> The lite node is the open part of YT Cluster: one node for one database,
> linked to a cluster above it as a leaf, published under the MIT license
> with the protocol it speaks and the PostgreSQL extension that feeds it.
> This chapter takes it from the cluster's side of the link. It retires the
> title's own term first - the node has no az - and then publishes the
> contract: which protos are open and which stay closed, how one copy of the
> link code serves both the leaf and the cluster's server, what a commit on
> the leaf means and what it does not, how two cursors make a lost batch
> cost only a resend, which tables cross and who decides, how the leaf is
> admitted, and the limits, with the ones that are deliberate named as such.
> The reader should finish able to place a leaf under a cluster, say what a
> row written there is worth before it reaches the cluster, and say what has
> been checked.

## A lite node has no az

The plan calls this node a "leaf AZ". The shipped node is a leaf and is not
an az. A YT Cluster places its nodes in azs and relates clusters to each
other by them - which cluster is above, which leader signs in there, which
neighbours it dials (Part 1 chapters 20 and 26). A lite node is none of that.
It is never a leader, has no cluster below it and dials no neighbour, so it
names no az and has no setting for one. **Shipped** - `yt-core/README.md`
section No az, and the head of `yt-core/src/core/store.rs`.

The code says the same thing in the places where a link between clusters
needs an az. The shared link files ask the node for its own az through
`store::my_az`, and the lite node's version returns the empty string. The
cluster above is named by the constant `ABOVE`, also empty, because a lite
node has one cluster above and nothing to choose between. Its sign-in carries
no `target_az`, its fetch leaves `az` empty, and its batches leave
`source_az` empty; the public protos say in each case that the field is not
read from a lite node. **Shipped** - `store.rs`, `signin.rs`,
`yt-core-proto/proto/link.proto`.

What the leaf does get is an az it is told. The cluster node it signs in
through takes it for a node of that node's own az, and the grant says which:
`LinkGrant.az`, empty in a cluster with no azs. The leaf keeps the value to
show it - `yt_info()` reports it as `az`, and the Turso form's
`leaf::Status` as `az` - and nothing on the leaf reads it to decide
anything. The decisions that depend on it are taken on the cluster side.
**Tested**: the end-to-end run of the public CI, `e2e` run `47476676050` of
2026-12-05, asserts that the service-form leaf "is told the az it shares:
top" and "is in no roster"; the in-process test
`a_lite_node_names_no_az_and_is_told_the_one_it_shares` passes in the
`coverage` run `47476676017` of the same commit.

On the cluster's side the same fact has three consequences. No `Z` row names
the leaf, it is in no roster, and it is counted in nothing - not in a
quorum, not in a placement, not in the zone count that tells a flat cluster
from a zoned one. A flat cluster stays flat with leaves on it. **Shipped**,
from the cluster's link module, read for mechanism.

## One database, one node, and nothing below it

The leaf comes in four forms on two stores. Chapter 13 owns the engine
choice and the embedded forms; chapter 15 owns the topology that mixes
engines. This chapter needs only the list.

| Form | Feature | Store |
|---|---|---|
| `yt-lite`, a service beside one PostgreSQL instance | `service`, on by default | that instance's database, through the `yt_cluster` extension |
| the library inside an application | `turso` | the application's Turso database |
| `yt`, the SQLite loadable extension | crate `yt-sqlite` | the SQLite file |
| `yt-lite-mysql`, a service beside one MySQL database | `mysql` | that database |

**Shipped** for the first three - `yt-cluster-lite/README.md`, section Modules,
`yt-core/Cargo.toml` `[features]` and its two `[[bin]]` targets. The MySQL form
is built in the repository and in no release: the published `yt-core` has no
`mysql` feature and the package carries no `yt-lite-mysql` (chapter 15).

All four are one node of one database, and none of them has anything below
it. The second half is enforced where it would matter: the lite node's
`collect`, which the shared relay calls for whatever must go out of a node,
refuses every direction but up with `YT-E032`, "a lite node is a leaf:
nothing goes down from it", and the lite node's `members::after_apply`, the
hook through which a cluster node hands an applied batch to its members, does
nothing. **Shipped** - `core/store.rs` `collect`, `core/members.rs`,
`yt-core/locales/en.yml`.

## What went open, and where the line falls

The open part is a public repository, `DBinvent/yt-cluster-lite`, under the
MIT license. It holds the protocol crate `yt-core-proto`, the PostgreSQL
extension `ytpgc` in C with its builds for each supported PostgreSQL version,
the lite node `yt-core`, the SQLite extension `yt-sqlite`, and
`yt-turso-load`, an application on Turso that serves as the Turso example and
as the leaf the end-to-end tests run. The cluster's own daemon `ytserv`, the
operator's tool `ytctl` and the cluster-internal protos - consensus, the WAL,
ping, leader election, the replication group and the secret store - stay in
the closed tree. **Shipped** - `README.md`, `LICENSE`, `COPYRIGHT`; the
closed side from the project's design of the open node, read for mechanism.

The public protos are small: `base.proto` 170 lines, `db.proto` 161,
`link.proto` 160. A fourth file, `diff_doc.proto`, is a copy of
diff-doc-rs's, kept for the extension's C build and under diff-doc-rs's own
MIT license; the Rust side takes those types from the `diff_doc` crate.
**Shipped** - `yt-core-proto/proto/`, `COPYRIGHT`,
`yt-core-proto/README.md`, section Building.

The repository carries its supply-chain checks with it. `cargo audit` checks
the pinned dependencies against the RustSec database and Trivy scans the
repository, on every push and weekly; a CycloneDX 1.5 bill of materials is
made for each project whenever its dependencies change. `yt-lite` itself
ships in the `yt-cluster` deb, at `/usr/local/bin/yt-cluster/yt-lite`.
**Shipped** - `SECURITY.md`, section Dependencies, `SBOM.md`,
`.github/workflows/`. Part 3 chapter 19 takes the supply chain as a whole.

The two Rust crates of the protocol and the node are published on crates.io,
`yt-core-proto` and `yt-core` at 1.21.0, by the project.
The SQLite extension is not a crate; it is installed with sqlpkg from the
repository's `sqlpkg.json` or from a release asset. **Shipped** - crates.io,
read 2026-12-04; `yt-sqlite/README.md`, section Install.

## The proto split: one `Link` service, three calls

The contract between a leaf and the cluster above is one gRPC service of
three calls, the same one a lower cluster uses toward an upper one.

| Call | Direction | What it carries |
|---|---|---|
| `signin (LinkSignIn) returns (LinkGrant)` | leaf to cluster | the leaf's CA, a proof of its key, what it holds of the cluster's roots; the answer: granted or the reason, the next challenge with its expiry, the fingerprint the operator is shown, the countersigned CA, the roots, and the az the leaf is taken to be in |
| `fetch (RelayFetch) returns (RelayBatch)` | down | rows that crossed to the leaf after its cursor, at most `max_items` |
| `deliver (RelayBatch) returns (RelayAck)` | up | what the leaf committed; the answer says where the cluster now is |

The direction of the calls is part of the contract: the leaf always dials,
and the cluster above never dials a lower cluster or a leaf. A position on
the wire, `RelayPos`, is a `(term, subterm)` pair in the source's history
meaning "everything up to and including this has been examined, whether it
crossed or not", so a cursor moves over history that carried nothing for the
receiver. **Shipped** - `link.proto`.

Three fields of a batch make the leaf's lack of an az concrete. A leaf sends
no `source_az`; the node it delivers to sets it to its own az on the way to
its members. The field `lite` names the leaf the rows were committed on, by
uuid, and is set by that receiving node: "what a caller itself sends here is
not read". The positions in a leaf's batch are the leaf's own, so receivers
keep a cursor for that leaf, not for its az. **Shipped** - `link.proto`
`RelayBatch`.

The second public service is `db.LocalGrpc`, which the PostgreSQL extension
calls on the node beside its database over a unix socket: `modify` for each
row a trigger captures, `complete` for commit, prepare and rollback, `info`,
`merge` and `llm`. It is the same service the extension calls under a
cluster node, which is why one extension works under either. The table
configuration a leaf reads is a third, smaller piece: `TableLink` reads field
20 of the cluster's own table configuration, an `AzRouting` of `az`,
`writable_az`, `no_up` and `no_down`, and leaves the cluster's other fields
unread. **Shipped** - `db.proto`, `link.proto`, `yt-core-proto/README.md`
section What is in it.

The crate also carries the server stubs of both services behind its
`server` feature, on by default, and the error codes `YT-E001` to `YT-E029`.
A code of three digits is YT lite's; YT Cluster's own have four. The cluster's
server compiles these same types, so each message has one definition.
**Shipped** - `yt-core-proto/README.md`.

## The link code has one copy, and the cluster's server compiles it in place

The link logic lives once, in `yt-core/src/core/`, 1,109 lines in nine
files, and falls into two kinds.

- **Shared:** `pos` (a position and its wire form), `route` (az names and
  roles, the dial rules, what crosses a link), `relay` (the two loops of the
  feed and their limits) and `signin` (the bytes each side signs). They
  follow one rule: no `crate::` paths, no logging, nothing but
  `yt-core-proto`, std, tokio and the replaceable files beside them. A relay
  turn returns an `Outcome` and the caller decides what to log.
- **Replaceable:** `store`, `members`, `calls` and `offer`. The shared files
  reach their node only through plain functions of these, by `super::`. The
  files in the public tree are the lite node's versions.

**Shipped** - `core/mod.rs`, the file headers, `yt-core/README.md`, section The
link.

`ytserv` holds a symlink named `core` to that directory of the sibling
checkout and compiles the four shared files in place with `#[path]`
attributes. It compiles none of the lite versions of the replaceable files:
it has its own files under the same names and the signatures the lite
node's give, so `super::store` in a shared file is the cluster's store there
- the cluster log and its apply lane - and the lite node's store here. From
`signin.rs` the cluster takes only the byte layouts; its own sign-in goes
through its register call, which carries more than a leaf's. The locale
files are symlinked the same way, so a message a shared file writes reads
the same, under the same code, on both sides. **Shipped**, from `ytserv`'s
link module, read for mechanism.

There is no trait between the shared files and their node. The contract is a
set of names and signatures, and the check that it holds is `ytserv`'s build:
a change to a shared file that the cluster's replaceable files do not fit
fails there. **Derived** from the layout. What it buys is visible in the
cluster's link module: the table of what the cluster takes from each shared
file is the whole interface, and neither side carries an adapter for the
other.

## Checkin here is local: no party, no broadcast

On a cluster node a commit is an agreement: a position from the
coordinator, a party of members, a broadcast (Part 1 chapters 12 and 14). On
a leaf a commit is local. The leaf is its own sequence: each committed unit
takes the next position, and nothing above takes part.

In the service form a unit is a transaction. At the transaction's prepare,
`yt-lite` writes its rows to `yt_outbox` at the next position, holding the
`last` row of `yt_position` under a row lock until that write commits; the
commit marks the outbox row done, a rollback deletes it, and a transaction
whose end never arrived is settled after two seconds as the database decided
it, through `pg_xact_status`. What goes up is read in position order and
stops at the first undecided transaction, so nothing committed later goes up
before it. A term holds at most 131,070 subterms, `MAX_SUBTERM`, twice
65,535; the next position after the last one opens a new term at subterm 1.
**Shipped** - `yt-core/src/pg.rs` `prepare`, `decide`, `resolve`,
`collect`, `next_pos`; the term rollover is **tested** by
`pg::tests::a_term_holds_its_subterms_then_the_next_term_starts`, `coverage`
run `47476676017`.

In the SQLite-dialect forms the unit is a row: each outbox row is one
position, derived from its id with the same 131,070 per term (chapter 13).
**Shipped** - `lite.rs` `pos_of`.

What this refuses is the whole of Part 1's write path on this node. There is
no party to wait for, no quorum, no second copy at the edge and no failover
for the device. Part 1 chapter 16's consistency levels configure what a
cluster does before it acknowledges a commit; on a leaf the acknowledgement
is the local database's, and a committed row exists on the device alone
until the relay passes it up. What the cluster gives the row begins when it
arrives there. **Derived**, from the commit path above. No source measures
the window between the local commit and the cluster holding the row.

## Capture is a trigger into an outbox that commits with the row

Every form captures at the row and keeps the captured rows in a table of
the same database, so a capture commits and rolls back with the write it
records. The forms differ in who does the capturing and in how an apply
keeps its own rows from going back up.

| Form | Capture | What goes up | Loop guard on apply |
|---|---|---|---|
| `yt-lite` | the `yt_cluster` extension's row triggers and transaction callbacks, sent over the unix socket `.s.YT.<port>` | committed transactions from `yt_outbox`, whole | the apply's session sets `yt.node = 'local'`, and the extension captures nothing in it |
| Turso, `yt` | three triggers per table writing JSON into `yt_outbox` | outbox rows in id order, read on the node's own connection | the apply deletes the outbox rows its own statements wrote, inside its transaction |
| `yt-lite-mysql` | the same three triggers in MySQL | as Turso | the apply sets `@yt_apply` on its session, and the triggers write nothing then |

**Shipped** - `yt-core/README.md`, sections yt-lite, Inside an application,
Beside MySQL; `agent.md` on `yt.node`; `pg.rs`; `lite.rs`. Chapter 13 takes the
trigger capture apart, with its edge cases: a schema change it does not
follow, and `INSERT OR REPLACE`, which goes up as an insert. Part 1 chapter
11 takes the extension.

Two service-form details belong to the leaf rather than to the engine. A pid
file beside the socket keeps a second `yt-lite` off it, so one instance has
one leaf. And the extension is the cluster's own: the same C code and the
same `LocalGrpc` calls, and the extension of 1.20 or 1.21 works under a node
of either. **Shipped** - `yt-core/README.md`, sections yt-lite and Versions,
`ytpgc/README.md`.

## Self-healing is two cursors, and a batch sent twice costs only the transfer

The feed is driven from below. Once a second the leaf runs a turn: it signs
in if it needs to, then runs `relay::down` and `relay::up` against one host
of `upper`. **Shipped** - `yt-core/src/main.rs` `link`,
`yt-core/src/leaf.rs` `run_until`.

**Down** fetches from the leaf's own cursor, at most `BATCH_ROWS`, 500 rows,
per call, applies the batch, and moves the cursor to the batch's `upto`. In
every store the apply and the cursor write are one transaction. Rows at or
below the cursor are skipped, so a batch applied twice changes nothing. A
turn moves at most `MAX_ROUNDS`, 20 batches, and stops early when the source
has nothing newer.

**Up** starts by asking: it delivers an empty batch, and the answer's `at`
says where the cluster is. Everything through that position is marked as
passed on the leaf; then the leaf collects from there - whole units, up to
500 rows - and delivers. The cluster's answer moves the leaf's view
forward. If the answer does not move, the turn ends as `Stalled` and tries
again next second. Passed rows are kept a day before deletion, because a
cluster restored from a backup asks for them again.

On the cluster's side the receiver applies the same rule: it keeps one
cursor per leaf, under the leaf's uuid, and skips what is at or below it.
**Shipped** - `core/relay.rs` (its header: "a batch may be sent again at no
cost but the transfer"), `core/store.rs` `apply` and `passed`,
`core/members.rs` `start`, `pg.rs` `passed`; the cluster's per-leaf cursor
from its link module, read for mechanism, and `link.proto`.

Failure is handled by the same two cursors and nothing else. A call that
fails moves the leaf to the next host of `upper`, and a new host is signed in
to before anything else is asked of it, because the cluster admits a leaf on
the node it signed in through. A call may take `CALL_TIMEOUT`, 60 seconds,
because it carries applies on the far side; a dial that does not connect is
left after five. An apply that fails leaves the cursor where it was and the
batch comes again next turn. **Shipped** - `core/calls.rs`, `relay.rs`.

**Tested**: `a_lite_node_relays_down_once_and_up_from_where_the_node_above_is`
in `yt-core/tests/link.rs`, against a node above served in the same
process, asserts the second fetch idle, a resent batch skipped, the outbox
emptied once the node above holds it, and the next unit sent from where
that node is; it passes in `coverage` run `47476676017`. Against a real
three-node cluster, `e2e` run `47476676050` asserts that a committed row
"left its outbox", that the next row arrived after the one before was
passed, and, with the cluster's leader stopped, that rows cross both ways
through the nodes left and the stopped node catches up on return.

## A table crosses only when both sides say so

A row crosses the link only if the cluster's rule lets it and the leaf's
configuration takes it.

**On the cluster**, a table crosses only if it is routed - it has an az
rule. An unrouted table, the config table first of all, is the cluster's own
and never leaves it. Of the routed tables, the leaf is sent those the az of
its node holds, unless `no_down`, and its own rows are taken for those that
az may write, unless `no_up`. In a cluster with no azs a rule excludes
nobody: every routed table crosses both ways but for its flags. A rule that
names the cluster by its uuid names every member, whatever zone each is in.
The decisions are two pure functions in the shared `route.rs`,
`crosses_lite` and `accepts_lite`, over `role_for`, the same function that
decides an az's role inside a cluster (Part 1 chapter 20). **Shipped**; the
unit tests `a_lite_node_takes_what_the_az_of_its_node_holds`,
`a_lite_node_of_a_cluster_with_no_azs_takes_every_routed_table` and
`a_lite_node_s_row_is_applied_where_the_table_is_held` are **tested**,
`coverage` run `47476676017`.

On arrival the cluster checks every row of a leaf's batch against
`accepts_lite`. A row of a table that is not routed, not held there, or not
written in the az the leaf is taken for is dropped with a warning naming
the leaf, and the cursor moves past it. **Shipped**, from the cluster's link
module, read for mechanism.

**On the leaf**, a table syncs when the leaf's own config table has an A row
for it, named `schema.table` as the cluster names it. The row's value is the
cluster's own encoding; `no_up` keeps the table's writes local, `no_down`
keeps what comes down off it, and an empty value is both ways. A table with
no A row syncs neither way. The service form reads a change of the A rows
within two seconds; chapter 13 has the embedded forms. **Shipped** -
`yt-core/README.md`, section Tables.

Three counters in `yt_info()` show where rows stopped.

| Counter | Rows that |
|---|---|
| `rows_not_synced_here` | belong to a table that does not sync that way here: no A row, or `no_up`/`no_down` in it |
| `rows_not_held_here` | came down for a table this database does not have |
| `rows_missed_here` | came down and found nothing to change |

**Shipped** - `yt-core/README.md`, section yt_info(). **Tested** in `e2e` run
`47476676050`: a routed table's row reaches the leaf and an unrouted
table's does not; a row of a routed table the leaf does not have is skipped
and counted and is no error; the leaf's row of an unrouted table is taken
on no node; and a table with no A row takes nothing, is counted in
`rows_not_synced_here`, and takes the next row once its A row is written.

The leaf filters only by its own A rows. It does not evaluate the az's
`writable_az` before it sends; a row of a table its az may not write goes
up, is dropped above, and is passed like any other. **Derived** from the
leaf's `collect` and the cluster's apply.

## Admission is one approved CA, renewed every minute

The cluster needs no entry for the leaf: no az, no roster row. It needs its
own secret store and TLS between its nodes, and an operator's approval of
the leaf's CA. Part 3 chapter 04 takes the cluster's CA and the
countersigning; for the leaf the steps are these.

1. On the cluster, `ytctl --skv-status` prints its CA, `SHA256:` and the
   base64 of the hash. That value goes into the leaf's `upper_root`.
2. At its first start the leaf makes a CA of its own in `key_dir` and logs
   its fingerprint with the line to run. The cluster refuses its sign-in
   until that CA is approved.
3. On the cluster's leader, `ytctl --skv-approve <uuid> --fingerprint <fp>`.
4. The cluster countersigns the CA. The leaf keeps the countersigned CA and
   the cluster's roots beside its key, so a restart needs no new approval,
   and from then on its calls are TLS 1.3.

**Shipped** - `yt-core/README.md`, section Linking it to a cluster;
`yt-sqlite/README.md`, section Linking, for the extension, where `yt_link`
returns the fingerprint.

The sign-in proves possession of the key. `signin.rs` holds only the bytes
both sides sign, so they cannot disagree about them: each field framed by
its length as a big-endian `u32`, and each message led by a domain string -
`PROOF_DOMAIN`, `yt-cluster-skv-ca-proof/1`, for the proof over the cluster's
challenge and the CA's fingerprint, and `CONT_DOMAIN`,
`yt-cluster-skv-ca-continuity/1`, for a rotated CA's signature by the
previous key. Where a lower cluster's proof binds its az, the leaf's binds
its own uuid, which is what the cluster knows it by. The sign-in also lists
every CA key of the leaf still live, and an approved key no longer listed is
revoked on the cluster. **Shipped** - `core/signin.rs`, `core/offer.rs`,
`link.proto` `LinkSignIn`; the framing and the domains are **tested** by
`a_field_is_framed_by_its_length` and
`each_signed_message_starts_with_its_domain`, `coverage` run `47476676017`.

The sign-in is the one call the cluster takes before TLS is in place. What
its answer hands over for TLS is taken only when it chains to the root
pinned in `upper_root`, and fetch and deliver run over TLS. **Shipped** -
`core/calls.rs` `signin`. **Tested**: `e2e` run `47476676050` asserts the
leaf refused until approved and told the line to run, an approval naming
another key refused with nothing approved, the CA countersigned and the
calls TLS after approval, a plaintext `fetch` to a cluster node refused, and
a restart keeping the CA with rows crossing again and no approval asked.

On the cluster the admission is held in memory, not in a roster. The leader
admits a sign-in that presents no az as a leaf's only when it comes as a
sign-in to the cluster above, when its uuid is not a member's, when the
cluster runs on the secret store and TLS, and when the CA is approved under
the leaf's uuid. An admitted leaf is served for 300 seconds,
`LITE_ADMITTED`, from its last sign-in. A granted leaf signs in again every
60 seconds, so a leaf that stops, or whose CA is no longer approved, is
served nothing five minutes later. A leaf not granted tries again on its
next turn. **Shipped** - `main.rs` and `leaf.rs` (the condition of the
sign-in); the admission from the cluster's register and az modules, read for
mechanism.

A cluster mid-upgrade from 1.20 is handled by the leaf. A 1.20 node has no
`Link` service; the leaf says so with `YT-E077`, naming the host, and signs
in through the next one. A 1.20 leader refuses a sign-in with no az in its
own words; the leaf says what that means with `YT-E078`. **Shipped** -
`yt-core/README.md`, section Versions; **tested** by
`a_node_with_no_link_service_is_said_and_the_next_host_signs_in` and the two
`core::calls` unit tests, `coverage` run `47476676017`.

## What the leaf must declare before a row can cross

The leaf owns its schema and its column types; the cluster rolls no schema
to it. The `migrate` setting names a directory of sge's files, applied at
the start as sge applies them: `S<version>__name.yaml` schemas through
`schema_guard_tokio`, `V<version>__name.sql` scripts once, `R__name.sql`
again when changed, each kept in `yt_migrations` with its MD5, and a script
that changed after it ran is refused as sge refuses it. Then every table the
schemas name with a primary key is set up to sync; one without a key is said
and not synced. The Turso and MySQL forms map the cluster's PostgreSQL
schema for their engine first, leave its custom SQL out, and keep each
column's PostgreSQL type in `yt_columns`. The SQLite extension does the same
through `yt_migrate(dir)`. **Shipped** - `yt-core/README.md`, section
Migrate, then sync; `yt-core/src/migrate.rs` header; feature `lite-migrate`.

That declaration is what lets a value cross both ways as the cluster's own.
Up, a value travels with its PostgreSQL type id, so the cluster binds it as
one of its types. Down, the service form casts each value to the local
column's type, and the embedded forms read it as the column's declared type;
a value that does not read as its type refuses the whole batch with
`YT-E081`, and the batch comes again. **Shipped** - `yt-core/README.md`
sections yt-lite, Inside an application. Chapter 13 has the type rules of the
embedded forms; Part 2 chapter 16 owns the mapping from one declaration to
several engines.

## The limits, and which of them are deliberate

| Limit | Kind |
|---|---|
| One database per instance. A write from another database of the instance is refused with SQLSTATE `0A000`, and the message names the full version | deliberate: refused at the statement, never skipped |
| A leaf: nothing goes further down from it | deliberate: refused with `YT-E032` |
| One hop: rows the cluster itself received over a link, from a cluster above or from another leaf, are not passed on to a leaf | deliberate |
| A schema change is not followed by itself: `migrate` runs again, or `yt_setup` | a property of the capture |
| A local write to a table that comes down is not refused | **not built**: there is no read-only guard |

**Shipped**, each, from `yt-core/README.md`, section Limits; the one-database
refusal is `pg.rs` `one_database`, and its `0A000` prefix is asserted by
`pg::tests::a_row_that_does_not_fit_here_is_refused`, **tested** in
`coverage` run `47476676017`.

The one-database limit is real only for the service form, where an instance
has several databases and one `yt-lite` serves one of them. An embedded
leaf has one database by construction. The refusal is the design's
position: a statement from the second database fails with the reason, so
nothing goes unsynced in silence. Chapter 15 owns the boundary.

The one-hop rule is what makes a leaf's rows a copy and not a source of
further copies. A leaf's rows reach every node of the cluster it is linked
to, which applies them outside the log leaves are fed from, so they never
reach another leaf. `87_load.sh` compares its dumps on exactly that
expectation. **Shipped** - `yt-core/README.md`, section Limits;
`yt-cluster-lite/tests/hier/87_load.sh` header.

The rest of the cluster is absent by construction. `yt-core`'s features are
`service`, `tls`, `turso`, `lite`, `lite-migrate` and `mysql`; none of them
brings server functions, the etcd bridge, the ClickHouse sink, documents or
the language model of the other chapters of this part. **Derived** from
`yt-core/Cargo.toml`.

## Checked: a leaf on a cluster, three engines, and a cluster mid-upgrade

Two sets of public checks exist, and they stand differently.

The repository's own CI runs on every push. On commit `90679c2`, all green
on 2026-12-05 (UTC):

| Check | Run | Result |
|---|---|---|
| `e2e/run.sh` against three nodes of the published `dbinvent/yt:1.21` image: L1 admission and the told az, L2 plaintext refused, L3 down and the routing, L4 up, L5 restart, L6 the cluster's leader stopped, L7 the A row gate; S1 the SQLite file; T1 the Turso application | `e2e` run `47476676050` | 54 passed, 0 failed |
| `yt-core` unit tests of the shared link files: 8 in `core::route`, 3 in `core::signin`, 2 in `core::pos`, 2 in `core::calls` | `coverage` run `47476676017` | all passed |
| `tests/link.rs`: the relay loops, the told az, a host that does not answer, a host with no `Link` service | same run | 4 passed |

**Tested**, each, in the run named. The cluster's side of these runs is the
published image, not a build from the closed tree.

The larger rig is in `yt-cluster-lite/tests`. `hier/85_lite.sh` puts a
service-form leaf under the hierarchical fixture's upper cluster and asserts
L1 to L9: no `Z` row names it, refusal until approval, approval by the
logged fingerprint and refusal of another key, the countersigned CA and the
told az, a plaintext call refused, rows down and up with the routing, a
restart keeping the CA, and the A row gate. `86_mixed.sh` runs that leaf on
a cluster with 1.20 and 1.21 pieces side by side, M1 to M4, including the
leaf signing in past a 1.20 node with `YT-E077`. `87_load.sh` joins three
leaves one by one to a three-node cluster under `pgbench` load - pg, Turso
or SQLite leaves by `YX_LOAD_LEAF`, seven schemas, a common table of 1 M
rows - and compares every node's dumps, P1 to P6. `88_converge.sh` runs
`diff_data` across the cluster nodes afterwards.

These scripts are **shipped** and in no run read for this chapter. The
nightly's `hier` suite runs `hier/run_all.sh`, whose sequence ends at
`80_skv_link_tls.sh`; the hier log of run `20261204-133615` ends "hier: 111
passed, 0 failed" over the scripts from 10 to 80 alone. The release note of
`yt-cluster-lite/tests` 1.21.8 records the SQLite leaf of `87_load.sh` at "98
checks, as the pg and Turso leaves" - **asserted**, with no log behind it
here.

## Where the argument fails

**Nothing on the lite path is measured.** No relay-turn latency, no
throughput for a leaf, no catch-up time for a leaf that joins a loaded
cluster, no figure for how many leaves one upper node can hold. Each leaf
costs the cluster a cursor and an admission, and nobody has priced either at
scale. The rig that could, `87_load.sh`, has no recorded run read here, so
this chapter prints no number for the leaf at all.

**Two leaves writing one table is undefined.** The cluster's check on
arrival is per table: a row is taken if its table is routed, held and
written in the leaf's az. Two leaves of one az may both write a table that
az may write, and nothing compares their rows; a per-row check on arrival is
**not built**. `87_load.sh` gives every leaf a schema of its own and so
does not exercise the case.

**A leaf's row of a table it may not write is lost above.** The leaf sends
it, the cluster drops it with a log line, and the leaf passes it. The only
trace on the device is that the row is still there and the cluster does not
have it.

**A leaf that was away too long has no stated fate.** The relay is
cursor-driven and a resend is free, but no source gives how much history the
cluster keeps for a leaf's cursor, or what a device that was offline longer
than that receives.

**No public document says how to withdraw an approval.** The sign-in can
revoke a leaf's own rotated keys, and a leaf whose CA is no longer approved
is served nothing after five minutes; the operator's step for a lost device
is not described in the public repository.

**A local write to a table that comes down is accepted.** There is no guard,
so an application can change a row it only receives, and the next row from
above for that key overwrites it. The guard is **not built**.

**The rig's checks are run on demand.** The lite scripts in
`yt-cluster-lite/tests` are outside the nightly's hier sequence. The CI of the
open repository is the evidence for the leaf; its cluster is three nodes of
one image, with no zones beyond `top` and no lower clusters.

## What follows

Chapter 15 takes the same leaf across engines - PostgreSQL, MySQL and SQLite
in one topology - and what each boundary gives up, with the one-database
limit as its own subject. Part 2 chapter 16 is the one-schema-several-engines
claim that the `migrate` setting leans on. Part 1 chapter 26 has the links
between clusters that this one reuses, and Part 3 chapter 04 the CA that
admits both.

What this chapter does not claim is part of it. A leaf is not an az, not a
member and not a cluster of one: it is a database whose committed rows reach
the cluster when its relay runs, and receive what its node's az holds. No
conflict handling across the link, no per-row check on arrival, no guard on
tables that only come down, and no measurement of any of it exist today.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (`yt-cluster-lite`, MIT, at commit
`90679c2`):

- `README.md`, `LICENSE`, `COPYRIGHT`, `SECURITY.md`, `SBOM.md`, `agent.md`.
- `yt-core/README.md` - No az, yt-lite, Settings, Linking it to a cluster,
  Tables, `yt_info()`, Versions, Limits, Migrate then sync, Beside MySQL,
  Inside an application, The link; `yt-core/Cargo.toml`.
- `yt-core/src/core/` - `mod.rs`, `store.rs`, `members.rs`, `relay.rs`,
  `route.rs`, `signin.rs`, `pos.rs`, `calls.rs`, `offer.rs`;
  `yt-core/src/main.rs`, `leaf.rs`, `pg.rs`, `migrate.rs`;
  `yt-core/locales/en.yml`; `yt-core/tests/link.rs`.
- `yt-core-proto/README.md`, `proto/link.proto`, `db.proto`, `base.proto`.
- `yt-sqlite/README.md` - Install, Linking, Limits.
- `e2e/run.sh` and its run; `.github/workflows/`; CI runs `e2e`
  `47476676050` and `coverage` `47476676017`, 2026-12-05.
- crates.io, `yt-core` and `yt-core-proto` (read 2026-12-04).

Public (`yt-cluster-lite/tests`, PolyForm Noncommercial): `hier/85_lite.sh`,
`86_mixed.sh`, `87_load.sh`, `88_converge.sh` headers, `hier/run_all.sh`;
`nightly/logs/20261204-133615/hier.log`; `release-notes/1.21.8.md`.

Internal, read for mechanism and not reproduced: `ytserv`'s link module, its
lite admission and its apply of a leaf's batch; the project's design of the
open lite node.

Earlier chapters this one refers to: Part 1 chapters 11 (the extension), 12
(terms and subterms), 14 (the write path), 16 (consistency levels), 20 (az
rules) and 26 (links between clusters); Part 2 chapter 16; Part 3 chapters
04 and 19; chapter 13 of this part.

<!-- nav -->
*[&larr; 4.13 Embedded configuration: SQLite and Turso](13-embedded-configuration-sqlite-and-turso.md) &middot; [up: Part 4](00-part.md) &middot; [4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite &rarr;](15-hybrid-clusters-postgresql-mysql-sqlite.md)*
<!-- /nav -->
