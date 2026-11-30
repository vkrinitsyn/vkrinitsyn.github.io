# 11-savepoint-refusal - 0A000, and the three cases that are not it

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `exception-is-a-savepoint.sql` runs on **any** PostgreSQL 13 or
later (it uses `pg_current_xact_id`). `the-refusal.sql` needs a cluster, and its
fourth case needs a second node.

**Chapter:** 1.11, *A node is a PostgreSQL you already have*
**Supports:** §What the boundary refuses to touch - "These are the refusals, and
the first is the one to read twice."

## What it shows

**`exception-is-a-savepoint.sql`** establishes the fact the refusal depends on,
and the one most developers do not know: **a PL/pgSQL `EXCEPTION` block is a
savepoint.** The chapter's warning - "which is extremely common in existing
code" - is only alarming once that is believed, and nothing about a cluster is
needed to show it.

Three steps and an audit:

1. an explicit `SAVEPOINT` / `ROLLBACK TO` around a deliberate `23505`, and the
   transaction survives;
2. the same outcome from a function containing no `SAVEPOINT` keyword anywhere;
3. `pg_current_xact_id()` printed inside and outside an `EXCEPTION` block - the
   top-level id is unchanged, which is the point: the block is not a new
   transaction, it is a **sub**transaction of this one;
4. a catalogue query listing every PL/pgSQL function in the database that
   contains an exception handler.

**`the-refusal.sql`** then runs the refusal and its boundaries on a cluster:

| What the savepoint spans | Outcome |
|---|---|
| a replicated write that was sent | **refused at commit, `0A000`** |
| a replicated write that the cluster **refused** | **refused at commit, `0A000`** |
| nothing replicated yet - a duplicate key caught first | commits |
| only tables the configuration ignores | commits |

## How to run it

```sh
psql -f exception-is-a-savepoint.sql          # anywhere

psql -v two="$CFG_TWO" -f the-refusal.sql     # on a cluster node
```

`exception-is-a-savepoint.sql` creates and drops a schema it owns, and turns
`ON_ERROR_STOP` off only around the statements that must fail.

## What to look for

- **The error is at the `COMMIT`, not at the rollback.** The rollback succeeds.
  A party member holds a transaction's rows and commits or rolls back *all* of
  them, so nothing undoes one write there - and the disagreement only becomes
  visible when the commit is attempted. Code that handles errors
  statement-by-statement will not see this coming.
- **After case 1 the table is empty.** Not partially written on this node: the
  transaction is on no node, including the one it was issued on.
- **Case 4 is the trap, and the intuition is exactly backwards.** A write the
  cluster *refused* still counts as sent, because it may have reached some
  members. "It failed, so it does not count" is the reasoning that catches
  retry-and-handle code: the handler fires, the savepoint rolls back over a
  refused replicated write, and the commit is refused. The case is written out as
  a two-node procedure rather than a script, because it needs a conflicting row
  on another node.
- **`55409` in case 4 is its own lesson** - *do not retry; review the row* -
  because a plain `UPDATE` run again would overwrite another writer's change
  unseen. A session whose statements are deltas declares that
  (`yt_cluster.delta = on`, off by default) and then gets `40001`, which drivers
  retry. That is chapter 14's subject statement by statement.
- **The audit query over-reports and says so.** It is a word count, not a parse:
  `RAISE EXCEPTION` and a comment both match. It is a list to read, not a verdict
  - the same honest limit as `../08-find-the-inputs/`.
- **The fix is not a workaround.** Either the `EXCEPTION` block goes, or the
  replicated write moves out of it. The chapter presents this as a boundary, and a
  boundary that is real has places where it says no.

## What it cannot show

- No output is included, because neither file was run for the book.
- Case 4 was not run at all: it needs two nodes writing the same key.
- It covers one of the chapter's six refusals. The others - `PREPARE
  TRANSACTION` while holding a cluster lock, `READ COMMITTED` on the apply, a
  primary key on every synchronized table, colliding keys across nodes, and the
  conflicting-row refusal - are listed in the chapter and not demonstrated here.
- Step 3 proves the top-level id is stable, which establishes that the block is
  a subtransaction rather than a new transaction. It does not expose the
  subtransaction counter itself, and the behaviour in steps 1 and 2 is the real
  evidence.

## Source

§What the boundary refuses to touch is the chapter's own, including `0A000`,
`55409`, the three exceptions, the note that a refused write still counts, and
the `yt_cluster.delta` setting. `SAVEPOINT`, `ROLLBACK TO SAVEPOINT`, PL/pgSQL
`EXCEPTION` blocks being implemented as subtransactions, `pg_current_xact_id`
and `pg_proc.prosrc` are documented PostgreSQL. The four cases, the probe and
the audit query are written for the book.
