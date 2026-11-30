# 11-join-with-a-reload - the connection that outlived the install

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `preflight.sql` runs on **any** PostgreSQL, cluster or not, and
only reads. `held-open.sh` needs a server of your own that is about to become
node 1, a shell with `mkfifo`, and the operator tool to do the install step.

**Chapter:** 1.11, *A node is a PostgreSQL you already have*
**Supports:** §The install that needs no restart, and specifically the claim
that the commit callback is registered "including in connections that were
opened before the extension was installed."

## What it shows

**`preflight.sql`** answers the chapter's three-row table for the server in
front of you: which of `max_prepared_transactions`,
`shared_preload_libraries` and `yt.node` are already set, and therefore whether
joining needs a restart or only a reload. It then says what is needed *later*
and only conditionally - one more restart for the preload, if this application
issues its own `PREPARE TRANSACTION`, at a time when other nodes carry its
traffic.

It also reports whether an include file is already in use, because the settings
go beside `postgresql.conf` rather than into it, and that is how they come out
again. On Debian and Ubuntu the `include_dir` line is on by default; on the PGDG
packages for Enterprise Linux it is commented out and has to be set first.

**`held-open.sh`** is the actual test. A `psql` reading from a fifo stays
connected, so its backend exists *before the extension does*. The script:

1. connects and writes a row - before anything is installed;
2. stops and asks the operator to do the install, in another terminal, with no
   restart and without touching the client;
3. has the **same connection** write again, and prints `pg_backend_pid()` both
   times;
4. asks the cluster whether the second write reached the other nodes.

The install step is a named placeholder rather than a command, because the
install is the operator tool's job and inventing its flags here would be
writing fiction.

## How to run it

```sh
psql -f preflight.sql            # anywhere, read-only

export PGHOST=... PGDATABASE=... PGUSER=... NODE_UUID=...
./held-open.sh                   # on the server about to join
```

## What to look for

- **`this_backend` is the same number before and after.** If it changed, the
  connection was dropped and the test proved nothing. Everything else in the
  output is worthless without this line.
- **The first row reached no peer and the second did.** The first write happened
  before the trigger existed, so it went nowhere else and *nothing sends it
  later*. That is not a defect being exposed - it is why the forward procedure is
  install, back up, carry a dump to the next box, restore, add the node, rather
  than install and hope.
- **`preflight.sql` is the file to run first, and sometimes it ends the test.**
  If `max_prepared_transactions` is at its default 0, the join needs a restart,
  the restart kills the held connection, and `held-open.sh` is not the experiment
  you are running. The chapter's claim is conditional and the script says so
  rather than quietly failing.
- **The second setting is the one most readers expect to be mandatory.** It is
  not. The extension's initialisation claims no shared memory and starts no
  background worker, and the sync trigger is one of its C functions - so the
  first replicated write in a backend loads the library. `preflight.sql` prints
  that reasoning beside the value, because a preload that looks required and is
  not is the difference between a reload and an outage.
- **Creating the trigger conflicts with writers.** That is what makes each
  transaction fall wholly before or wholly after it. The held connection is idle
  at that moment, so it is not the one holding the install up - and a busy
  connection would be.

## What it cannot show

- No output is included: the authoring machine has no cluster, so neither file
  was run for the book.
- It cannot show the restart case, which is the other branch of the chapter's
  table, because a restart ends the connection this test is about.
- It says nothing about *how long* the trigger creation waits behind writers.
  That is a lock wait proportional to the longest open write transaction, and it
  is the one part of "no downtime" that deserves a measurement this example does
  not have.
- The forward procedure as a whole - a running database becoming a cluster one
  node at a time, nightly, against four nodes each writing throughout, compared
  row by row at the end - is the project's own suite. This example checks one
  property of it.

## Source

§The install that needs no restart is the chapter's own, including the
three-row table, the reasoning about the preload, the include-file placement
and the Debian/Enterprise-Linux difference. `max_prepared_transactions`,
`shared_preload_libraries`, `pg_reload_conf`, `pg_backend_pid`, `pg_settings`
and `sourcefile` are documented PostgreSQL. The fifo-held connection and the
preflight queries are written for the book; the install step is deliberately
left to the operator tool.
