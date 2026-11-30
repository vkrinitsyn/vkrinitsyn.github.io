# 11-purge-back-to-plain - the way out, with the data counted

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a node of your own, `psql`, and the operator tool for steps 2 and
4. `count-before.sql` alone runs on any PostgreSQL and only reads - it is
useful on its own as a before-and-after census for any migration.

**Chapter:** 1.11, *A node is a PostgreSQL you already have*
**Supports:** §The way out, and the sentence the chapter calls "the falsifiable
half of this chapter's claim": *the last node left is a plain PostgreSQL server
with all the data.*

## What it shows

**`count-before.sql`** turns "all the data" into a number, because saying the
data stays without having counted it first is not a check. Per ordinary table in
`public`: the row count and an `md5` digest of the table's contents, ordered by
primary key so it does not depend on physical order. Plus four pieces of
extension state - whether `yt_cluster` is installed, how many sync triggers
exist, how many prepared transactions are outstanding, and what `yt.node` is set
to.

Tables with no primary key are counted but not digested, and labelled as such -
because every synchronized table needs a primary key, so a table without one was
never replicated anyway.

**`purge.sh`** runs the chapter's four steps in order, pausing at the two that
belong to the operator tool, and then runs the *same* census file again and
diffs the two outputs.

| Step | What it does | Who |
|---|---|---|
| 1 | move the application's connections off the node | a pooler, DNS, a load balancer - not the database |
| 2 | delete the node's roster row **on the leader** | the operator tool |
| 3 | `DROP EXTENSION yt_cluster CASCADE` in each database | this script offers to run it |
| 4 | `ytctl --purge` on the node | the operator tool |

Between 3 and 4 it runs the check the chapter says belongs in step 4 rather than
in a footnote, and **exits non-zero if it fails**: `pg_prepared_xacts` must be
empty, because a prepared transaction left with no slot to hold it stops
PostgreSQL from starting.

## How to run it

```sh
export PGHOST=... PGDATABASE=... PGUSER=...
./purge.sh                       # writes before.txt, after.txt, census.diff

psql -f count-before.sql         # the census on its own, anywhere, read-only
```

## What to look for

- **The diff is the example.** Expected differences: the `yt*` tables gone, and
  `yt_cluster_installed`, `sync_triggers` and `yt_node` at 0 or unset. A changed
  row count or a changed digest on an ordinary table is *not* expected, and is
  precisely what this exists to catch.
- **Step 2 is on the leader, and the direction matters.** The cluster is told to
  forget the node before the node is told to forget the cluster. Reversing them
  leaves the other members waiting for a node that has stopped answering, which is
  a different and worse afternoon.
- **The prepared-transaction check is a hard stop, not a warning.** It is the
  one step whose failure is not visible until a restart that may be weeks away,
  and by then the symptom is a server that will not come up. The script prints
  the two statements that resolve one by name, and `../../p1/06-prepared/` is what
  these things are.
- **`CASCADE` is needed, and the data stays.** The triggers depend on the
  extension, so a bare `DROP EXTENSION` is refused. What `CASCADE` takes is the
  triggers and the extension's own tables; the census is how you confirm that is
  all it took.
- **Why an include file.** Step 4 removes it, and PostgreSQL then starts without
  the library at its next restart. That is the whole reason the settings went
  beside `postgresql.conf` rather than into it - the way out is a file deletion
  rather than an edit to a file somebody else's tooling also manages.
- **The caveat at the end is about the data, not the procedure.** On an
  unsharded cluster every node holds everything and the four steps are all there
  is to it. On a sharded one each node holds its own part by design, and going
  back to one server means merging those parts first - the hard part of leaving,
  hard in proportion to how much the sharding was doing.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing was
  run for the book.
- Steps 2 and 4 are placeholders, not commands. A purge is not something to run
  from an invented command line, and inventing the operator tool's flags here
  would be writing fiction.
- It does not show retirement **under load**, which is the harder case and the
  one the project has a suite for. This script's step 1 moves traffic away first,
  which is the recommended order and also the easy one.
- It does not do the sharded merge, and says so rather than letting the census
  imply it would pass.
- The digest catches a changed, added or removed row. It does not catch a change
  that is invisible in a row's text form - a different collation, a dropped index,
  a changed default - and a purge should not touch any of those.

## Source

§The way out is the chapter's own: the four steps, the `pg_prepared_xacts`
check, the sentence about the data staying, the include-file reasoning, and the
sharded caveat. `DROP EXTENSION ... CASCADE`, `pg_prepared_xacts`,
`COMMIT PREPARED`, `pg_constraint`, `pg_trigger` and `md5` are documented
PostgreSQL. The census, the digest method and the diff are written for the book;
`ytctl --purge` is named as the chapter names it and is not invoked.
