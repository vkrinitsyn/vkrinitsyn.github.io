# 18-an-append-only-record-model - who, what and when, no value, and a trigger that refuses whatever the grants say

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server, no database and no network. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models an audit table of eight columns written by a proxy
that knows the person's account, with grants that decide who may try a
statement and two triggers, one per row and one per statement, both calling
one function, that refuse an update, a delete and a truncate. Its table,
roles, accounts, column and values are its own - `hr.public.staff.salary`,
`proxy_audit`, `auditor`, `probe`, `acct-7f3a` - not the extension's, and
its messages are its own words. It is evidence about the argument, not about
the extension or `ytproxy`.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.18, *Audit, and being audit-ready*
**Supports:** the sections *The audit table: one table, eight columns, and
no value in any of them* - the eight columns, and none holding a value;
*Append-only is a trigger in the database, and ytctl checks it is there* -
a role granted update, delete and truncate refused each, and the row still
there; *Why the record never holds the value* - the same write as a
statement would carry its value, and as an audit row does not; *Who writes a
row: ytproxy on the path, ytserv on the job* - the proxy's log first, then
the row, and a batch recorded with the requester as who and the job in the
detail; and *Whose name is in the row: identity has to survive the proxy* -
the node sees a group role or the proxy's login, the row names the account.

## What it shows

1. **Eight columns.** An id, a time, who, through what, the action, the
   subject, the rows and a detail.
2. **The account, not the role.** One person comes in through the proxy in
   the `security=lsr` mode and the node sees a group role; another comes in
   the `security=rls` mode and the node sees the proxy's own login. Each row
   names the account.
3. **Four actions.** A decrypt, an encrypt, a refusal and one batch of an
   apply. The batch runs under the job's own login and the row names the
   person who asked for the job, with the batch's count and range in the
   rows and the job's id in the detail.
4. **No value.** Each value the model read or wrote is looked for in every
   column of every row and found in none. The same write, as a trail of
   statements would keep it, carries the value.
5. **Grants first, then the trigger.** A reader with SELECT alone is refused
   an update by its grants. A role then granted SELECT, UPDATE, DELETE and
   TRUNCATE is refused all three by the trigger, and every row is still
   there, unchanged.
6. **Log first.** The proxy's log holds each record before its row.

## The run

```
$ python -I model.py
== one table, eight columns
   id, at, who, via, action, subject, rows, detail

== the proxy writes the rows, naming the account, not the database role
   acct-7f3a in lsr: the node sees grp_payroll
   acct-19c0 in rls: the node sees proxy_rls
   acct-7f3a reads id=42: the client gets 91500
   acct-19c0 writes id=43
   acct-19c0 reads id=42 below the column's level: refused
   job 1733312345678901, asked for by acct-7f3a, one batch of 500 rows
   run under the job's own login, job_runner; the row names the requester
   at=t1  who=acct-7f3a  via=proxy  action=decrypt  subject=hr.public.staff.salary  rows=id=42
   at=t2  who=acct-19c0  via=proxy  action=encrypt  subject=hr.public.staff.salary  rows=id=43
   at=t3  who=acct-19c0  via=proxy  action=refuse  subject=hr.public.staff.salary  rows=id=42  detail=level below the column's
   at=t4  who=acct-7f3a  via=proxy  action=apply  subject=hr.public.staff.salary  rows=500: 1 .. 500  detail=job 1733312345678901

== no value in any column
   values looked for: 91500, 90250, 88000; found in the audit table: 0
   who names: acct-19c0, acct-7f3a; a database role among them: no
   a trail of statements, for the same write, would keep:
     proxy_rls: update staff set salary = 90250 where id = 43

== append-only: grants decide who may try, the triggers refuse
   auditor update: permission denied: auditor has no UPDATE on the audit table
   grant select, update, delete, truncate to probe
   probe update: refused by the append-only trigger: UPDATE on the audit table
   probe delete: refused by the append-only trigger: DELETE on the audit table
   probe truncate: refused by the append-only trigger: TRUNCATE on the audit table
   rows before 4, after 4; every row unchanged: yes

== the proxy's log, written before each row
   who=acct-7f3a action=decrypt subject=hr.public.staff.salary rows=id=42
   who=acct-19c0 action=encrypt subject=hr.public.staff.salary rows=id=43
   who=acct-19c0 action=refuse subject=hr.public.staff.salary rows=id=42 detail=level below the column's
   who=acct-7f3a action=apply subject=hr.public.staff.salary rows=500: 1 .. 500 detail=job 1733312345678901
```

The output is shown in full; the long lines are the program's own. The id
column is a random value on every run and the model does not print it.

## What to look for

- **"found in the audit table: 0"** beside the statement line that carries
  `90250`. The row records that a value was written, never what it was.
- **"a database role among them: no"**. The node saw `grp_payroll` and
  `proxy_rls`; the rows name `acct-7f3a` and `acct-19c0`.
- **"who=acct-7f3a ... action=apply"** while the batch ran as `job_runner`.
  The job's own login is not who.
- **"permission denied"** for the reader, then **"refused by the
  append-only trigger"** three times for the role granted all three. The
  grant opens the statement; the trigger refuses it.

## What it cannot show

- **The extension's trigger or error.** The model's function raises its own
  message; the chapter's raises the insufficient-privilege error and names
  the operation. The model's grants and triggers are a few lines of Python,
  not PostgreSQL's.
- **`ytctl`'s check.** Making the table where it is missing and counting its
  two triggers are not modelled.
- **The cluster's run.** The cluster-side check that a role granted all
  three is refused each is the topology script's; a nightly run of it is
  quoted in chapter 13's example, `ex/p3/13-the-audit-and-the-approval/`,
  and not repeated here.
- **Replication and the compaction rows.** One table on one node here; the
  three tables across nodes and the leader's read-back are
  `ex/p3/18-three-tables-and-a-job-model/`.

## Source

`model.py` in this directory. The mechanism is the chapter's sections on the
audit table, on append-only, on the value, on the writers and on identity.
