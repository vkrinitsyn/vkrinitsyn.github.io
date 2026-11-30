# 08-read-as-input - trigger one, applied, and what leaves the node

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** `test.sql` needs any PostgreSQL and one session. `on-the-wire.sql`
needs `wal_level = logical` (a configuration change and a restart) and the
`test_decoding` plugin from contrib. No cluster for either.

**Chapter:** 1.08, *Where eventual consistency stops being fine*
**Supports:** trigger one - "the read is an input to a write" - and the chapter's
claim that the rewritten form "does not turn the change into a delta on the
wire."

## What it shows

**`test.sql`** applies the chapter's mechanical test to eight read/write pairs
and then prints the verdicts. Four are inputs. The four that are not include two
that look exactly like the ones that are, and the four that are include three
the obvious test would miss:

| # | Form | Input? |
|---|---|---|
| 1 | read a balance, write the computed result | **yes** |
| 2 | `UPDATE ... SET balance = balance - 30 WHERE balance >= 30` | no |
| 3 | read a version, write `WHERE version = <it>` | **yes**, and safe |
| 4 | read, choose a report, write nothing | no |
| 5 | read a balance, write it into a ledger note | **yes** |
| 6 | write a record that a read happened | no |
| 7 | read, then an `IF` that chooses whether to write | **yes** |
| 8 | the same rule as 7, as a `CASE` inside the `UPDATE` | no |

Forms 3, 5 and 7 are the useful ones. Each writes no column that was read - 7
writes a value that appears in no statement at all - and all three are inputs,
because the test is whether anything from the read reaches the write, and *a
conditional counts*.

Form 3 also separates two questions the chapter keeps apart: it is an input and
it is safe, because a stale read makes the write match zero rows instead of
writing a wrong number. "Is it an input" and "is it dangerous" are not the same
question.

**`on-the-wire.sql`** checks the chapter's claim about the rewrite on a single
machine, using logical decoding - because PostgreSQL's own write-ahead log has
the property the chapter describes: it carries row images, not statements.

It creates a `test_decoding` slot, runs `UPDATE account SET balance = balance -
30`, and reads the slot back. The decoded line says `balance[bigint]:70`. The
words `balance - 30` are nowhere in it.

Then it runs two subtracting statements in a row - minus 30, minus 10 - and
shows the two images, 40 and 30, with the node at 30. Apply those two images in
the other order and the row ends at 40: ten units gone, no error, nothing in the
stream able to detect it. **Subtracting 30 and subtracting 10 commute. Writing
40 and writing 30 do not.**

## How to run it

```sh
psql -f test.sql                     # the eight forms and the verdicts

# once, as an administrator, for the second file:
#   ALTER SYSTEM SET wal_level = logical;   then restart
psql -f on-the-wire.sql
```

`test.sql` creates and drops a schema it owns. `on-the-wire.sql` creates a
replication slot named `wire_demo`, drops it on its last line, and drops it
first if a previous run left it behind - a slot left in place holds WAL
indefinitely, so the file refuses to be the reason a disk fills up.

## What to look for

- **`balance[bigint]:70`.** That one token is the chapter's claim, confirmed.
  Everything the chapter then derives - that the deciding node must be the one
  holding the current row, that the copies cannot re-derive or repair the value,
  that apply order is load-bearing - follows from the fact that the number is
  already computed when it leaves.
- **The rewrite is still worth doing.** It does not make the write commutative;
  it makes the write *correct at the node that performs it*, by evaluating the
  predicate against the current row under a lock. Those are different wins and
  the chapter claims only the second. What makes the deciding node the right
  node is the per-table setting, and `nodes=0`'s block before writing a stale
  row is what the chapter quotes from chapter 03.
- **Form 7 is the review problem.** Grepping for the column name finds nothing,
  because the read value never appears in a statement - only in an `if`. Any
  audit of trigger one that works by searching for column names will miss this
  shape, which is the honest limit `../08-find-the-inputs/` runs into.
- **Form 5 writes a claim about the world.** "balance was 100" in a ledger note
  is a fact, and a stale read makes it a false one, even though the write
  touches a different table entirely. Inputs are not confined to the row.

## What it cannot show

- No output is included, because neither file was run.
- `test_decoding` is a debugging plugin, not the cluster's own replication. The
  shared property is that both ship row images; everything else about the two is
  different, and nothing here should be read as a description of the cluster's
  wire format.
- It cannot show the failure the property causes. A node computing against a
  smaller world is chapter 09's severe finding, needs more than one node, and is
  reported there rather than demonstrated here.
- The `REPLICA IDENTITY` setting changes what the decoded `UPDATE` line contains
  for the *old* tuple. It does not change the point: the new values are values.

## Source

The eight forms are built from the chapter's own test - "a `WHERE`, a `SET`, a
conditional that chooses whether to write, or a quantity being written" - and
the two code blocks in its §The far side. `pg_create_logical_replication_slot`,
`pg_logical_slot_get_changes`, `test_decoding` and `wal_level` are documented
PostgreSQL. The claim being checked, and the three consequences printed after
it, are the chapter's own, carried from chapter 09.
