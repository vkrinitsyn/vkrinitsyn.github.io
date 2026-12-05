# 18-three-tables-and-a-job-model - an audit table, a job table and an alert table, and the compaction rows the leader reads

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server, no database and no network. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models four nodes, each with an audit table and a job
table that are replicated and an alert table that is not, and one apply
whose end the leader decides from the compaction rows in the audit table,
compared with the members it knows. Its nodes, logins, ids, ticks and the
reason a node gives for not compacting are its own, not the cluster's. It is
evidence about the argument, not about `ytserv` or the extension.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.18, *Audit, and being audit-ready*
**Supports:** the sections *The one place the audit table decides
something* - an apply done only when every live node has compacted, a live
member not yet spoken keeping the job running, a member that is down named
rather than waited for, and a node that could not compact naming its reason;
and *Three tables, three contracts: audit, job, alert* - the audit table
replicated and never changed, the job table replicated with a state that
moves and a history, the alert table on one node with a resolved time.

## What it shows

1. **The job table.** A person asks by inserting a row; the leader moves it
   to approved and running. The row stays one row, names who asked by their
   login and which leader approved, and keeps a history line per
   transition.
2. **The audit table.** Each batch of the job is one row, written on one
   node and present on all four.
3. **The alert table.** One divergence seen from three nodes is three rows,
   one on each; a refusal seen on one node is a row there alone. A clear
   sets a resolved time and the row stays.
4. **The read-back.** With one node down and one not yet heard from, the
   leader has two compaction rows: the job stays running. When the third
   live node writes its row, every live member has spoken, the job is done,
   and the down node is named, not waited for.
5. **A node that could not compact.** In a second apply, a node writes a row
   that says it did not compact and why, and the leader's report names it
   with that reason.
6. **Side by side.** Read on one node: the audit rows equal on every node,
   one job row with its history, one alert row on that node alone.

## The run

```
$ python -I model.py
== the job table: a person asks by inserting a row; the leader moves it
   on n3: one row, state running, asked by ann_login, approved by leader 6c1e
     t0 requested (ann_login)
     t1 approved (leader 6c1e)
     t2 running (leader 6c1e)

== the audit table: each batch is a row, replicated to every node
   n1 2 rows; n2 2 rows; n3 2 rows; n4 2 rows

== the alert table: node-local; three nodes see one divergence, three rows
   n1 2 rows; n2 1 rows; n3 1 rows; n4 0 rows
   n2 clears it: resolved t6; rows on n2 still 1

== the end of the apply: every node compacts and writes a row; n4 is down
   compacted: n1, n2; not yet spoken: n3; down: n4; could not compact: -
   n3 is live and has not spoken: the job stays running; the leader asks again
   compacted: n1, n2, n3; not yet spoken: -; down: n4; could not compact: -
   every live member has spoken: the job is done; the report names n4 as down, not waited for

== a second apply: a node that could not compact says so in its row
   n4 is back and catches up: 5 audit rows, as n1 has
   compacted: n1, n2, n3; not yet spoken: -; down: -; could not compact: n4 (not compacted: the table is locked by a long transaction)

== three tables, three contracts, read on n2
   audit: n1 9, n2 9, n3 9, n4 9 rows - replicated; a row is never changed
   job:   1 row for job 1733312345678901, state done, 4 history lines
   alert: 1 row on n2 alone, resolved t6
```

The output is shown in full; the long lines and the plurals are the
program's own.

## What to look for

- **"the job stays running"** while n3, live, has not written its row. A
  missing compaction row is a job not done.
- **"down: n4"** in the report that ends the job. The leader neither waits
  for a node that is down nor counts it as compacted.
- **"n1 2 rows; n2 1 rows; n3 1 rows"** for the alerts against **"n1 9, n2
  9, n3 9, n4 9"** for the audit rows. One table is on one node; the other is
  on every node.
- **"one row ... 4 history lines"** for the job. Its row is updated as the
  job moves; the history keeps the moves.

## What it cannot show

- **The leader's retries and timing.** The model asks again by running the
  read-back once more; how often the leader asks and how often a node
  retries a compaction are not modelled.
- **What a job's state becomes when a node could not compact.** The model
  prints the report and nothing more; the chapter says the report names the
  node with its reason.
- **Replication.** Rows are copied to every live node at once, and a node
  that comes back is given the others' rows; the cluster's replication is
  not modelled.
- **The proxy and the triggers.** Who writes a row, the absent value and the
  append-only refusals are `ex/p3/18-an-append-only-record-model/`.

## Source

`model.py` in this directory. The mechanism is the chapter's sections on the
one place the audit table decides something and on the three tables.
