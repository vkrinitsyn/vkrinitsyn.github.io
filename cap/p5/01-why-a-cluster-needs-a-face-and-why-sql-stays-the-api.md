---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "01"
order: 501
title: "Why a cluster needs a face, and why SQL stays the API"
permalink: /cap/5/01-why-a-cluster-needs-a-face-and-why-sql-stays-the-api/
---

# 01. Why a cluster needs a face, and why SQL stays the API

> YT Cluster is operated through SQL: a setting is a row, a node's state is
> what `yt_info()` answers, a pause is a row the leader takes. That is a good
> API and a poor interface, and `yui` is the interface. This chapter describes
> what `yui` is from the outside - one binary that speaks PostgreSQL and SSH and
> nothing else to the cluster - and holds it to one rule: the face reads and
> writes the rows the cluster already defines, and does not become a second
> place where an operation is defined. The reader should finish able to say
> what every `yui` route turns into on a node, which of its writes go through
> the cluster's own functions and which re-type them, what `yui` keeps that is
> not a row at all, and how much of the interface a browser actually shows
> today.

## The face is a PostgreSQL client and an SSH client

`yui` is one program. It needs a PostgreSQL database of its own, a 32-byte key
file and an instance id; it serves HTTPS on an address and port of its own; and
it reaches each node of each cluster it manages by two wires: a PostgreSQL URL,
over `tokio-postgres` with a `bb8` pool per node, and an SSH session, over
`russh`. **Shipped** in `yui` 0.4.1.

There is no third wire. A node's record in `yui` carries the port `ytserv`
listens on, and `yui` never connects to it: the port is stored and handed to
the installer as a flag, and that is all. No agent runs on a node for `yui`,
and the cluster has no endpoint that exists for the interface. **Derived** from
`src/ytc/config.rs` and `src/ytc/node_exec_api.rs`: `yt_port` is read in one
place outside the config, the provisioning script's `--bind`.

The two wires divide the work cleanly:

| wire | what `yui` does over it |
|---|---|
| PostgreSQL, to a node | reads `yt_info()` and the statistics views; writes configuration rows and `node_run` rows; creates and drops triggers; runs a job's SQL; creates and drops the extension |
| SSH, to a node's host | installs the `yt-cluster` package; runs the provisioning script, which calls `ytctl --batch`; runs a command an Admin types; purges a node with `ytctl --purge` |
| PostgreSQL, to `yui`'s own database | keeps `yui`'s own configuration row; with `--sso`, `signon`'s tables |

Everything a browser asks of `yui` becomes one of these. The HTTP routes are
`yui`'s own API, to its own pages; the cluster's API stays SQL.

<figure>
<img src="/cap/img/p5-01-two-wires.svg" alt="a browser speaking HTTPS to yui, yui keeping its own PostgreSQL database, and two wires from yui to a node - PostgreSQL to its database and SSH to its host - with a crossed-out third line to ytserv's port">
<figcaption><b>Figure 5.01.1.</b>
The wires of `yui` 0.4.1: HTTPS in from a browser, the two out to a node's
database and host, each labelled with what crosses it, and `yui`'s own
database below it. The dashed line to `ytserv`'s port is the one that is
never dialled.
</figcaption>
</figure>

## What the face reads: `yt_info()` and PostgreSQL's own views

Every read of a node's state is a call to `yt_info()` with a prefix, or a read
of a view PostgreSQL itself keeps. The prefixes `yui` uses:

| call | what `yui` takes from it | where |
|---|---|---|
| `yt_info('e')` | the node's own report: its id, the leader's id, its state, the health monitor's line and alerts, the sample ring | node health, the leader lookup, pause and resume |
| `yt_info('t')` | the extension's version (and so its trigger's) | node health, the runtime tab |
| `yt_info('roei')` | `ytserv`'s build and the rows beside it | node info |
| `yt_info('r')` | the node's runtime rows, the configuration table's name among them | discovering a cluster |
| `yt_info('h')` | the help text of each field | `/c/help` |

Beside those, `pg_stat_database` gives the transaction counter and
`pg_stat_activity` the sessions, which is what the monitoring reads of chapter
04 sample. **Shipped**; the node health, sample and activity reads are
**tested** on three live nodes by suite S13 and against a one-node stub by S6.

The reads are copies. `src/api/yt_info.rs` and `src/api/sampler.rs` say in
their first lines that they are `ytctl`'s own reads, taken into `yui` so that
`yui` does not build the whole of `ytctl` for them. That makes the two faces
read a node the same way, and it also means a change to what `yt_info('e')`
prints has two readers to update.

## What the face writes, and through what

The writes are where the rule is tested, because a write is where an interface
can quietly become a second definition of an operation. `yui`'s writes to a
cluster fall into three kinds.

**Through the cluster's own functions.** A table's replication settings are a
row of module `A` in the cluster's configuration table, and `yui` writes it as
`yt_ct_encode($2)` - the extension's own encoder, given the full JSON of a
table's configuration - on the leader, because the extension takes a
configuration row on the leader only. A node is paused by writing the
replicated row `node_run` through `yt_complete`, the same path the operator's
command takes, and the node's own state is read back from `yt_info('e')`
rather than assumed. In both cases `yui` supplies a value and the cluster's
code does the work. **Tested**: S14 puts and deletes a table's configuration
and writes it to every node; S16 writes a node's and a cluster's pause row.

**By its own statements.** A table is put under replication by a trigger, and
here `yui` writes the DDL itself:

```sql
CREATE TRIGGER "yt_sync_<table>" AFTER INSERT OR UPDATE OR DELETE
  ON "<schema>"."<table>" FOR EACH ROW EXECUTE FUNCTION yt_synchronize()
```

It quotes the identifiers, it names the trigger by its own convention, and it
makes exactly that one trigger. Whatever else the extension's own table
set-up would do, this route does not do: it is `yui`'s own description of
what putting a table under replication means. **Tested** that the trigger is
made and dropped (S14 `b2`, `b3`); **derived** from `src/ytc/tabl.rs` that it
is the only statement.

**Arbitrary SQL.** A job runs the SQL an operator gives it on the nodes the
operator names; `/c/exec/{cid}/{node}/sql` runs one statement on one node. These
are not operations `yui` defines at all - they are the SQL API handed through.
**Tested** by S12 and S15.

The first kind is the face the title argues for. The third is honest: it is
SQL, labelled as SQL. The second is the one this chapter's rule is about.

*Example: `ex/p5/01-a-table-under-replication/`.*

## Re-typing an operation is how a view becomes a control plane

The trigger statement is short, and that is the trap. An operation whose
definition lives in two places - the extension's set-up and `yui`'s route -
has two definitions, and they can differ without anyone deciding that they
should. When they differ, a table put under replication from `yui` is not in
the same state as one put under replication any other way, and nothing on the
screen says so.

The rule this part holds `yui` to follows: **the face calls the function that
does an operation, and does not write out what the function does.** Where no
function exists, the honest fix is in the cluster - a function to call - not a
better copy in the interface. The rule is the book's, derived from reading the
routes; no document in the repository states it as policy.

The same pattern has a quieter form in the routes that act on every node. The
route that makes the trigger on all nodes reports each node that refused it
and answers with an error. The route that writes a table's configuration to
every node, and the one that wipes a table's trigger and configuration on
every node, skip a node they cannot reach and ignore a statement that fails,
and answer `true` either way. **Derived** from `src/ytc/tabl.rs`
(`add_config_all_nodes`, `wipe_table_all_nodes`). An interface that answers
success for a partial write is defining the operation too: it has decided that
partial is good enough, and the operator did not.

<figure>
<img src="/cap/img/p5-01-three-writes.svg" alt="three columns of writes - through the cluster's functions, by yui's own trigger statement, arbitrary SQL - and below them the all-nodes routes, trigger-all naming a refusing node and config-all and wipe-all answering true">
<figcaption><b>Figure 5.01.2.</b>
`yui`'s writes to a cluster sorted by who defines the operation, each with
the statement or call it sends and its tag; below, the three routes that act
on every node and what each answers when a node does not take the write.
</figcaption>
</figure>

## What the face keeps that is not a row

Three things `yui` holds are not rows of the cluster.

**Its own configuration.** The clusters, their nodes, the URLs and SSH keys
that reach them, and `yui`'s users are one JSON document, sealed with
AES-256-GCM and stored as one `bytea` in one row of `yui`'s own table
(`public.ytcc_cfg` by default, keyed by the instance id). It is a row, and it
is not readable as one: SQL sees ciphertext. **Shipped**. Chapter 02 owns this
row, because `ytctl`'s console writes the same one.

**Its jobs and diffs.** A job - SQL run on several nodes - and a data diff
across nodes live in maps in `yui`'s memory: at most four running jobs per
cluster, the newest 200 finished ones kept. They are not written anywhere, so
a restart of `yui` loses every job, running or finished, and its results.
**Derived** from `src/ytc/job.rs` (`JOBS`, `MAX_RUNNING_JOBS`,
`MAX_KEPT_JOBS`) and `src/ytc/diff.rs`. A job in this face is therefore none
of the things a row would make it: it does not replicate, it does not survive
a restart, and the record of what it did is gone with the process.

**Sessions, DPoP keys, failed-login counters, the setup token.** Process
memory, by design, and the subject of chapters 03 and 10.

## What a browser shows today

The interface the routes could support is wider than the one that is drawn.
The server mounts 60 route paths under `/auth`, `/health`, `/c` and
`/api/v1`. The Vue application routes ten pages:

| page | what it is |
|---|---|
| `/login`, `/register` | `yui`'s own sign-in, and the first Root |
| five `/sso/...` pages | `signon`'s sign-in pages: confirm, register, verify, forgot, reset |
| `/` | the list of clusters the caller may read |
| `clusters/:cid` | one cluster's nodes, as configured |
| `clusters/:cid/runtime` | the same nodes, connected or not, with their versions |

Seven of the ten are doors. The three behind them read: the routed
application calls `/c/cfg`, `/c/stat/{cid}`, `/c/cfg/{cid}` and
`/c/tree/{cid}`, and no route that writes to a cluster. **Tested**: S9 drives
these pages in a browser - the list, the cluster page and its runtime tab, the
language switch, logout, a Guest who sees no cluster - and passed.

The rest is in the tree and not on screen. A Monitor view, a Jobs view and a
Diff view exist as files with no route to reach them, and the no-code module
is neither compiled into the server nor routed in the application. Chapter 14
keeps that register; for this chapter it settles one thing. Every write
described above is reached today through the HTTP API - by the test suites, by
a script - and not through a page. The face, as a person sees it, is
read-only.

*Example: `ex/p5/01-the-pages-a-browser-reaches/`.*

<figure>
<img src="/cap/img/p5-01-ten-pages.svg" alt="the ten routed pages - seven doors and three pages behind a session - joined to the four GET routes they read, beside a dashed box of the Monitor, Jobs and Diff views and the no-code module, which no route reaches">
<figcaption><b>Figure 5.01.3.</b>
The Vue application's routes at `f1f521f`: the seven doors, the shell and its
three pages, the reads each page calls, and the views in the tree that no
route reaches. A map drawn from `web/src/router.ts` and the views' calls, not
a picture of the screens.
</figcaption>
</figure>

## Where the argument fails

**SQL-shaped is not SQL-readable.** The rule keeps operations in rows, and
two of the rows that matter here cannot be read in SQL: a table's settings are
stored encoded, written and read through the extension's encode and decode
functions, and `yui`'s own configuration is ciphertext. "Operated through SQL"
does not mean "inspectable with `psql`".

**The connection is the authority.** `yui` holds, in its own row, a
PostgreSQL URL with a password for every node and an SSH key or password for
every host. Its own access groups decide what a user may ask `yui` to do; on
the node, the request runs as whatever role the URL names. The repository's
README says it plainly among its cons: one node reached is potentially
everything reached. No source states the least privilege a node's role needs
for `yui`'s reads, so this chapter cannot bound it.

**Not every write calls the cluster's function.** The trigger route is the
standing exception, and the all-nodes routes that answer success for a partial
write are the second. Both are named above; neither is fixed in 0.4.1.

**Jobs are not rows.** The one kind of work `yui` runs for a long time is the
one it keeps least durably.

**Nothing here is measured.** No source times an operator's task in `yui`
against the same task in `psql`, and no source records an operator using
either. That a cluster needs a face is argued from what SQL is like to read,
not shown.

## What follows

Chapter 02 is `ytctl` as `yui` meets it: the installer `yui` runs over SSH,
and the console that shares `yui`'s configuration row. Chapter 03 is the
binary itself - the Vue application inside it, how it starts, how it runs as
a service. Chapter 04 is the monitoring reads named above. Chapters 05 and 06
are the configuration rows `yui` reads and writes and the minimum it needs to
start. Chapters 07, 08 and 11 are the no-code work, which is in the tree and
not in the binary. Chapters 09, 10, 12 and 13 are sign-in, the session's
proof, levels and the record. Chapter 14 is the state of all of it.

## Examples

Both are **verified**: suites of `yui`'s own, as the lab run logged them,
with the requests and statements read from the published source beside
them. `ex/README.md` defines the classes.

- `ex/p5/01-a-table-under-replication/` - the four table routes and the
  statement each sends: two through the extension's encoder, two that are
  `yui`'s own trigger DDL, one-node and all-nodes. Suite S14's run shows the
  trigger on one node and then on every node, a hostile table name changing
  nothing, a bare `shard` flag refused, and `trigger-all` naming the node it
  could not reach. It marks that no test compares `yui`'s trigger with the
  extension's own set-up of a table, and none takes a node away from
  `config-all`.
- `ex/p5/01-the-pages-a-browser-reaches/` - the application's route table
  with each page's guard, and suite S9 driving Chrome through sign-in, the
  clusters list, a cluster's page and its runtime tab, the language switch,
  logout and a Guest's empty list. It marks that no test writes through a
  page, because no routed page writes.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `README.md` - the head matter (needs PostgreSQL; pros and cons of the key
  concept), §Run as a service, §One config with ytctl's TUI.
- `src/ytc/mod.rs` - `app_with` (the modules mounted, `/api/v1`, the web
  mount); `src/ytc/*.rs` and `src/api/mod.rs` - the `.route(...)` tables.
- `src/ytc/config.rs` - `InstanceConfig`, `NodeConfig` (`yt_port`), the
  `[ytcc2]` format; `src/main.rs` - `DEFAULT_TABLE_NAME`; `src/schema.yaml`.
- `src/ytc/db.rs`, `src/ytc/node.rs`, `src/api/yt_info.rs`,
  `src/api/health.rs`, `src/api/sampler.rs` - the `yt_info()` prefixes and the
  statistics reads; the module docs that name them as `ytctl`'s reads.
- `src/ytc/tabl.rs` - `upsert_table_config` (`yt_ct_encode`, the leader),
  `create_table_trigger`, `create_trigger_all_nodes`, `add_config_all_nodes`,
  `wipe_table_all_nodes`.
- `src/ytc/purge_api.rs` - the module doc (`node_run` through `yt_complete`,
  `ytctl --purge`, `DROP EXTENSION`).
- `src/ytc/job.rs` - `JOBS`, `MAX_RUNNING_JOBS`, `MAX_KEPT_JOBS`, the write
  check; `src/ytc/diff.rs`; `src/ytc/node_exec_api.rs` - `provision`,
  `exec_cmd`, `exec_sql`, `bind_arg`; the `ROOT` of each module (`/c`,
  `/c/exec`, `/c/setup`, `/c/test`).
- `web/src/router.ts`, `web/src/api.ts`, `web/src/views/` (the unrouted
  `MonitorView.vue`, `JobsView.vue`, `DiffView.vue`),
  `web/src/nocode/routes.ts`;
  `src/main.rs` (no `mod nocode`).
- `tests/SUITES.md`; suites S6, S9, S12, S13, S14, S15, S16 - the lab run of
  2026-12-06 23:50 to 2026-12-07 00:03 UTC, `target/suites/state` and
  `target/suites/<suite>.log`.
- Release: `yui` 0.4.1, published 2026-12-07 by the `Publish yui` workflow.

Earlier chapters this one refers to: Part 1's chapter on operating the cluster
with SQL, for the surface itself.

External: none.

<!-- nav -->
*[up: Part 5](00-part.md) &middot; [5.02 `ytctl`: the console installer and operator &rarr;](02-ytctl-the-console-installer-and-operator.md)*
<!-- /nav -->
