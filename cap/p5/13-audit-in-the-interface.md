---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "13"
order: 513
title: "Audit in the interface"
permalink: /cap/5/13-audit-in-the-interface/
---

# 13. Audit in the interface

> An interface has two duties toward an audit trail: to leave a record of
> what it was asked to do and by whom, and to let a person read records back.
> `yui` can run SQL and shell commands on every node of a cluster, change a
> table's replication, pause and purge nodes. This chapter sets out, from the
> code, what `yui` records of those acts today - log lines, none of which name
> the person - what it keeps that looks like a record and is not, and what the
> no-code tree adds: a history panel that reads a row's history table, and a
> sign-off table that would hold a hash of what was approved. The reader
> should finish able to say, for any operation `yui` performs, whether
> anything durable records who did it, and what an operator must put around
> `yui` today to have an audit trail at all.

## What an audit record needs

A record is useful for audit when it answers five questions and can be
trusted to keep answering them: who acted, what they did, on what, when, and
with what result - kept somewhere the actor cannot quietly change, for as long
as someone may ask. An interface is in a good position to write such records,
because every request it serves has an authenticated caller. That is the
standard this chapter holds `yui` to; it is the book's statement, not a
document of the project.

## What `yui` records of its own acts: log lines

`yui` writes text to its standard output and standard error, which a service
manager or a container runtime keeps as its log. Of the operations it
performs, these leave a line:

| operation | the line | names the person |
|---|---|---|
| sign-in, token refresh | `registered login: <login>` / `registered refresh: <login>` | yes, the login |
| a table's settings written on the leader | the statement and the JSON value | no |
| pause, resume | `[pause] <node> in <cluster>: node_run <value>` and the like | no |
| purge | `[purge] <node> in <cluster>: purged` or `a step failed` | no |
| a cluster made by `/c/init` | `init: <name>` | no |
| a node added, or changed | `add node at cluster: <cluster>` / `update node at cluster: <cluster>/<node>` | no |
| a host key pinned, or a changed one accepted | `[node <node>] SSH host key pinned: <fingerprint>` / `... accepted by an Admin: <fingerprint>` | no |
| `yui`'s configuration saved | `stored to db [<bytes>]` | no |
| a proof refused | the reason, with the login | yes |

These, and the following, leave none: a job's SQL on several nodes, a single
statement through `/c/exec/.../sql`, a shell command through
`/c/exec/.../cmd` or `/c/exec/{cid}/ssh`, provisioning a node, a trigger made
or dropped, a node removed, a user made or given a group.
**Derived** from the `println!` and `eprintln!` calls in `src/ytc/`.

So the operations with the widest reach - arbitrary SQL and arbitrary shell
on a node - are the ones `yui` records least. The person who ran them is
known to `yui` at the moment of the request and written nowhere.

The log is also the wrong place for the record even where it exists. It is
plain text in `yui`'s environment, rotated or not as the host decides, and
writable by whoever runs the service.

*Example: `ex/p5/13-what-the-log-says/`.*

<figure>
<img src="/cap/img/p5-13-who-is-recorded.svg" alt="yui's operations in three groups - a log line naming the person, a line naming no one, no line at all - beside where a line goes, with a dashed band of what the no-code tree adds">
<figcaption><b>Figure 5.13.1.</b>
Every operation of `yui` 0.4.1 sorted by what it leaves: a line that names
the person, a line that does not, or nothing; where a line goes; and, dashed,
the two records the tree declares.
</figcaption>
</figure>

## What looks like a record and is not

**The configuration row's version.** `yui`'s own row carries a version that
each save raises, and an older copy is refused once a newer one has been
read. That protects against a rollback of the row; it records nothing about
what changed or who changed it, and there is no history table beside the row.

**Jobs and diffs.** Their results are the nearest thing `yui` has to a report
of what was run, and they live in memory: the newest 200 finished jobs per
cluster, until the next restart (chapter 01).

**Pinned host keys.** A node's SSH fingerprint is recorded at its first login,
and a change is refused until an Admin accepts it. The accept leaves a log
line with the new fingerprint and not the Admin who accepted it.

**The activity view.** `POST /api/v1/cluster/activity` shows every node's
sessions and longest statements now. It is monitoring: it answers what is
running, not what ran.

**Shipped**, all four; their not being records is **derived**.

## What `yui` reads back: nothing, today

No route of `yui` 0.4.1 reads an audit table of the cluster, and no page shows
one. Whatever the cluster records of the changes made through `yui` - as rows
replicated like any other change - is read with SQL, not through the face.
**Derived** from the route table and the reads of chapter 01.

## In the tree: a row's history, beside its form

The no-code forms carry the first reader of a record, for the data a form
edits. A form over a table can show a row's history - who changed it, when,
and how - from the table's history table. **In the tree**, not compiled.

How the history table is found:

1. the form's `history` option names it;
2. or, `auto`, the table's `schema_guard` YAML has a `history:` key;
3. or, by convention, `<table>_history`, `<table>_hist` or `<table>_log` in
   the same schema, holding every key column of the table and a column of a
   timestamp type - the first found.

The read is by the row's key values, as parameters, at most 200 rows, newest
first by a timestamp column. The panel puts `changed_at`, `changed_by` and
`op` first when the history table has columns of those names, then the rest.
**In the tree**: `src/nocode/sg.rs`, `runner.rs` `history`,
`web/src/nocode/renderers/HistoryPanel.vue`.

Two properties of this design matter for audit. `yui` only reads the history
table: it writes none of its rows, so the record is whatever the database's
own triggers or the application put there, and `yui` neither adds the acting
person nor checks that anyone does. And the newest-first order uses the first
timestamp column of the form's own table, so it holds where the history table
repeats that column, as a copy of the row does. **Derived** from `history`.

*Example: `ex/p5/13-a-rows-history/`.*

## In the tree: the forms' and flows' own records

The no-code tables are declared with some of their own records:

| table | record |
|---|---|
| `yt_nc_form` | every version of a form kept: a published version is never changed, an edit is a new draft; `created_by` and `created_at` per version |
| `yt_nc_flow`, `yt_nc_flow_history` | the same for flows, and a history table |
| `yt_nc_signoff` | each approval or veto: the run, the step, the account, the action, the reason, the time, and a hash of what was signed |

The form table has no history table of its own, though the plan says each of
these tables gets one; its never-changed published versions do some of that
work. The sign-off's hash is the one place in `yui`'s tree where a record is
tied to the exact content it is about. **Design**, with the declarations **in
the tree**; chapter 11 has the approval model the sign-offs belong to.

## What an operator puts around `yui` today

Read from the above, an operator who needs an audit trail of what was done
through `yui` has to build it outside `yui`:

- the cluster's own records of row changes, read with SQL;
- PostgreSQL's own logging on each node for the statements `yui` runs, which
  attributes them to the role in the node's URL, not to the person;
- the host's shell history and `sudo` log for commands `yui` runs over SSH,
  attributed to the SSH user;
- `yui`'s log, for sign-ins and the few operations that print a line.

None of these joins a node-side act to the `yui` user who asked for it. That
join is the record `yui` alone could write. **Derived**; the book's reading,
not a project document.

## Where the argument fails

**No user on an operation.** Every record `yui` writes of an operation lacks
the one field it alone knows.

**The widest operations are silent.** SQL and shell through `yui` leave no line
at all.

**The log is not a store.** No table, no retention, no protection from the
service's own account.

**Nothing is read back.** No page or route shows a record.

**The design reads, it does not write.** The history panel trusts whatever
fills the history table, and the plan has no step in which `yui` writes the
acting person into it.

**No tests.** No suite checks a record of any kind.

## What follows

Chapter 14 collects the state of everything in this part - the screens, the
routes, the no-code tree - and the findings, including this chapter's, in one
register.

## Examples

One is **verified**: `yui`'s own log, as the lab run kept it in a failing
suite's log. One is **illustrative**: the history lookup and its query, read
from the no-code source with no output. `ex/README.md` defines the classes.

- `ex/p5/13-what-the-log-says/` - the first lines `yui` printed while a
  suite set itself up, each read for the act it records and whether it
  names who did it: a sign-in does; a node added, a cluster made and the
  configuration saved do not. It marks that the run kept no line of the
  operations that suite does not make.
- `ex/p5/13-a-rows-history/` - the three ways a form finds a row's history
  table, with the unit tests' names for a table `orders`, and the one
  `SELECT` the panel's read sends. It marks that nothing in `yui` writes the
  history and nothing requires it to say who.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `src/ytc/auth.rs` (`new_token`, the DPoP refusals), `src/ytc/tabl.rs`
  (`upsert_table_config`), `src/ytc/purge_api.rs`, `src/ytc/config.rs`
  (`discover`, `[ytcc2]` version), `src/ytc/db.rs` (`store_config`) - the log
  lines; `src/ytc/job.rs`, `src/ytc/node_exec_api.rs`,
  `src/ytc/node_api.rs` - the operations with none.
- `src/ytc/node.rs` - the host-key pinning; `src/api/cluster.rs` - the
  activity read.
- `src/nocode/sg.rs` (history table discovery), `src/nocode/runner.rs`
  (`history`), `web/src/nocode/renderers/HistoryPanel.vue`;
  `src/nocode/yt_nc.yaml`, `src/nocode/store.rs`.
- `nocode.md` §5 R3, §6.1; `TODO.md` [flows] (the sign-off with its hash).
- `tests/SUITES.md` - no suite of records.

External: none. Part 3 covers the cluster's own audit records.

<!-- nav -->
*[&larr; 5.12 LABAC in the interface](12-labac-in-the-interface.md) &middot; [up: Part 5](00-part.md) &middot; [5.14 Status and roadmap &rarr;](14-status-and-roadmap.md)*
<!-- /nav -->
