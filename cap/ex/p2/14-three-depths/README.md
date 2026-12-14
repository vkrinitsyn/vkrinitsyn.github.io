# 14-three-depths - one difference per instrument, and what each cannot see

**Class: Verified** - every difference staged here and every verdict quoted is
an assertion of a test that runs unattended, with the assertion named. The
cluster half is `yt-cluster-lite/tests/topology/38_sge_worker.sh`, in the nightly's
second topology group (`topology/run_a.sh`, `PART_2`): W19 and W20 for the
snapshot, W24 and W24d for the plan, W25 to W25k for the dump. `V97_0__cnt.sql`
and `V97_1__cn.sql` are that test's own two scripts, and every `create`,
`alter` and `drop` in `stage.sql` and `depths.sh` is a statement the test makes.
The unit half is `ytserv/src/state/sge_worker_test.rs`, run by `cargo test
--workspace` in the nightly's `unit` suite. `depths.sh` is the same five
scenarios driven by `psql` instead of the repository's fixture helpers and it
**was not run**: the authoring machine has no PostgreSQL, no container runtime
and no cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the two test
files. For `depths.sh`: a multi-node lab with module `M` configured, `psql`
reaching every node, `sw_t (id int primary key, v text)` on every node, both
`V*.sql` files copied into module `M`'s source on every node, and `NODES`,
`ORIGIN`, `DRIFT` and `YX_DB` in the environment. A `yt:dump` check needs more
than a connection: a `pg_dump` of the server's major version or newer **on every
node**, `ytserv`'s login able to read every table, UTF8, and at most 10 seconds
of waiting for a lock. `depths.sh` puts nodes out of step with each other on
purpose and undoes each difference before staging the next.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the sections *Three depths, and what each one cannot see* and
*What is not compared, and what a reviewer reads* - that what separates the
three kinds is the set of objects a hand-made change can hide in, that a plan
answers a different question from the other two, and that the excluded row
counts were bought by a false alarm while the opposite error was available too.

## What it shows

Five differences, each staged on one node, each run past all three instruments.
The negative results are the example: an index that the snapshot comes back
clean on is the whole point of the directory.

| block | staged on one node | snapshot | dump | plan |
|---|---|---|---|---|
| A | a table only that node has | **names it** | names it | same |
| B | an index | same | **names it** | same |
| C | a changed function body | same | **names it** | same |
| D | the column the script would add | names it | names it | **names it, differently** |
| E | a different row count per node | same | same | **same, and one group** |

Blocks A, B, C and D are **tested** - W20, W25e to W25h, W25i and W24d
respectively. Block E is **tested** by W24, W24b and W24c. The `same` entries in
columns the test does not read are **derived** from what each kind covers, and
the README says so again below.

### A plan: what a migration would do, not whether the databases match

**A plan** is `sge plan` on each node's own connection, with the scripts a roll
would use - the same archive or commit, or the commit the row names
(**shipped**, `sge_worker.md` section 7). The nodes compare the statements and,
from the digest, what each script does to the schema of that node's database and
what could not be read.

That is a different question from the other two, and block D is the case where
the difference shows. `V97_1__cn.sql` is one statement, `alter table sw_t add
column if not exists cn int;`, identical on every node. On a node that already
has `cn` the statement is a no-op, so that node's digest says the script does
nothing to its schema, and **W24d** asserts the row reads `yt:differs <that
node's uuid>`. The statements matched; what the migration would **do** did not.

What a plan leaves out is **shipped**, section 7, and **tested** in
`a_plan_is_compared_without_the_rows_it_counts`:

| left out | the assertion |
|---|---|
| the digest's DML row counts | `plan_key(md(10), ...) == plan_key(md(11), ...)` - "counts and folders aside" |
| a line whose count is 0, and its table with it | a plan with `tables: 0, scripts: 0` keys the same as one counting 3 rows |
| the plan's title, which names a host | `plan_compared(md("/run/a"), ...) == plan_compared(md("10.0.0.2"), ...)` |
| the folder a script was read from | the same assertion, over `/tmp/a` against `/var/b` |

and what it keeps:

| kept | the assertion |
|---|---|
| the statements | another script in the SQL changes the key |
| what each script does to the schema | `ddl alter: add w` changes the key, and `add z` differs from `add w` |
| what could not be read | `statements not read: 1` differs from `: 2` |
| a ticket's heading, but only with a line kept under it | `### PROJ-1` plus a dropped body keys as `### PROJ-1` alone |
| the counts, in the **text** the reader gets | `plan_compared(...)` still contains `insert 10` |

Block E is the floor this buys. Every node is seeded with a different number of
rows in `sw_cnt`, so no two nodes count the same; **W24** asserts the row still
reads `yt:same`, **W24b** asserts every node's text is there and **all of them
differ**, and **W24c** asserts `1:<nodes>:1` - one group, holding every node,
and it is the reference. A count is a property of the moment, not of the schema.

The opposite error was available and was not taken. Comparing statements alone
would have let a node where a versioned script does something else read as the
same, because in a dry run `sge` writes a versioned script as its name only -
so the key is the statements **plus** the schema effect **minus** the counts,
and W24d is the assertion that the schema effect is in it. **Both halves
tested**, in the two adjacent assertion groups.

### A snapshot: tables, columns, defaults, keys and owners

**A snapshot** is `sge snapshot`, sorted by name, without the cluster's own
tables (**shipped**, section 7). **Tested**,
`a_snapshot_leaves_out_the_extensions_tables_and_the_history`: the names the
extension owns are excluded, with the history table, its `_check` table and the
`_check_groups` view, and `yt_s3_blob` last. **W19d** asserts on a cluster that
no node's snapshot text mentions `sge_history` or `yt_config`, and **W19c** that
every node's does mention the application's table.

What it covers is what `sge snapshot` shows, and the restriction notice is the
product's own (**shipped**, `sge/README.md`, *Schema snapshot restriction
notice*):

> Only column name and type, pk, will be created, but not null and fk
> constraint

So block A is found - a table on one node alone is a difference, and **W20**
asserts the node is named, **W20b** that its text carries `tableName:
sw_only_one`, and **W20c** that every other node's text does not. Blocks B and C
are not: an index, a constraint, a trigger, a function, a view, a sequence, a
grant and a policy are each outside a snapshot. That limit is chapter 09's at
length and `ex/p2/08-what-a-snapshot-keeps/` is it at its smallest.

One thing narrows it and is **shipped**: `sge/version.md` line 1 is 2.6.0,
published 2026-12-02, where a snapshot writes each column's index - one index a
column, a column in several showing its strictest unique one, and an index's
expression and `WHERE` still not read (**shipped** in that tree,
`sge/README.md`'s notice). Nothing in this directory assumes it.

### A dump: the depth where the other two run out

**A dump** is `pg_dump --schema-only --no-subscriptions` of each node's own
database (**shipped**, section 7), minus the same cluster tables, the
`_check_groups` view and the sequences of their ids. Blocks B and C are its
cases, and both are **tested** on a cluster:

| assertion | what it settles |
|---|---|
| W25, W25b | with nothing staged: `yt:same`, one text from every node |
| W25c | the application's table is in it; `sge_history`'s table, sequence and view are not |
| W25d | no `\restrict` key and no `SET statement_timeout` in any node's text |
| W25e | an index on one node: **that node named** |
| W25f | its own text changed and the others' did not |
| W25g | **two groups**, and the non-reference group's single node's text holds `CREATE INDEX sw_one_ix` |
| W25h | `diff -u` between the groups shows `+CREATE INDEX sw_one_ix` |
| W25i | a function body changed on one node: that node named |
| W25j, W25k | put back and dropped everywhere: `yt:same`, and the md5 is the one from before |

W25k is the quiet one and the most useful: it asserts the comparison is
**stable**, not merely sensitive. A dump text that changed from run to run would
make every check differ for no reason, and `a_dump_is_compared_without_what_each_
run_makes_its_own` is the unit test that keeps it stable. Its assertions are the
exclusion list the chapter gives:

| left out | the assertion |
|---|---|
| `pg_dump`'s comments and the header | `-- Name: t; Type: TABLE` lines are gone from the compared text |
| the session settings at the top | `SET statement_timeout` and `client_encoding` go; `default_tablespace` and `default_table_access_method` stay |
| the `\restrict` key a newer `pg_dump` draws at random | two dumps differing only in the key compare equal |
| what `ytserv` keeps beside the history | `yt_sge_request`, its owner, its comment and the CI role's grant on the history's schema are removed; `GRANT USAGE ON SCHEMA public TO app` stays |
| every option of a user mapping but its user | `odbc_PWD`, `dsn`, `username` - the first two go, `username 'u'` stays |
| any option whose name says it holds a secret | `password`, `sslpassword`, `aws_secret_access_key`, `api_key`, `conn_string` are each `'***'` |

and what stays in, deliberately:

- **a `SET` between objects** - a table's access method and its tablespace. The
  test asserts `= heap` against `= columnar` is a difference.
- **anything inside a quoted string or a function body**, a comment and a `SET`
  among them. That is block C: two bodies differing only in a comment compare
  unequal.
- **a value that is not a secret**, where the name does not say so: `host 'h'`,
  `password_required 'false'`, `"user" 'bob'`, a column `DEFAULT 'k1'::text`,
  and `sslkey '/k/x.key'` - a key's *file* is no secret.

A masked option is therefore **never compared at all**, in either direction: two
nodes with different passwords read as the same, and that is the cost of not
printing one into a history table a CI reads.

The lexer that makes the masking safe is **tested** too, as its own set of
assertions: a doubled quote does not close a value, a backslash in an `E` string
skips the next quote, a `$` inside a quoted value opens no dollar quote, and a
value that runs over several lines is masked to its end with reading resumed
afterwards. Those exist because a single mis-read quote would leak the next
object into a masked value or a secret into the compared text.

And the dump costs more than a connection. Its prerequisites are conditions of
an **answer**, not inputs to a verdict: a busy node is a `failed` entry.
**Tested** as a unit test,
`a_dump_asks_the_database_what_to_leave_out_and_reports_pg_dump_failing` - the
dump asks for `server_version_num` and for what to exclude, then runs `pg_dump`,
and the failure is the answer.

## How to run it

The quoted half needs nothing: it is read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh` and
`ytserv/src/state/sge_worker_test.rs`. To run them:

```sh
cargo test -p ytserv state::sge_worker
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

The lab half, which was not run:

```sh
# once, on every node:
psql -X -h "$n" -d app -c 'create table sw_t (id int primary key, v text)'
# and copy V97_0__cnt.sql and V97_1__cn.sql into module M's source on every node

export NODES="n1 n2 n3" ORIGIN=n1 DRIFT=n2 YX_DB=app
sh depths.sh

# or one difference at a time, reading stage.sql's headers for which node each
# block belongs on:
psql -X -h "$DRIFT" -d app -f stage.sql     # NOT as a whole - see its comments
psql -X -h "$n" -d app -f unstage.sql       # on every node, afterwards
```

`stage.sql` is deliberately not runnable as one file: each block names the node
it belongs on, and running them all everywhere would stage nothing, because a
difference on every node is not a difference. `unstage.sql` is all
`if exists`, so it is safe on a node that was never drifted.

## What to look for when it is run

- **Block B's snapshot saying `yt:same`.** The most instructive line in the
  whole directory. An index exists on one node and the snapshot does not see it.
  A reader who takes a clean snapshot for "the nodes agree" has been told
  something false by a correct instrument.
- **Block A's plan saying `yt:same`.** Likewise: a table only one node has does
  not change what a migration that does not touch it would do.
- **Block D naming the same node in all three rows, for three different
  reasons.** The plan's reason is the one to act on before a roll.
- **Block E's `1 group(s), largest <nodes> nodes` with every text different.**
  One group over N differing texts is the row-count exclusion working. If it
  comes back as N groups, the digest's counts are in the md5 again and every
  cluster under writes will read as `yt:differs`.
- **Block F returning every kind to `yt:same`.** If it does not, a `drop` did
  not take, and the cluster has a real difference left behind by this script.
- **A `failed:` clause on a dump.** Not a verdict. Read the reason: a missing
  `pg_dump`, a login that cannot read a table, or ten seconds of lock patience
  spent on a busy node.

## What it cannot show

- **Nothing here was run**, so no verdict, md5 or text in this README came from
  a cluster. Every assertion is quoted from the test or from the source.
- **The `same` cells of the table are derived, not read.** The tests assert
  that the *right* instrument names the drifted node; they do not, in every
  case, also assert that the other two came back clean on that same staged
  difference. Where this README says a kind says `same`, that is reasoned from
  what each kind covers, and a lab run is what would settle it.
- **No cost at any size.** Not the wall time of a plan, a snapshot or a dump;
  not the bytes a node's text runs to; not what a dump's `pg_dump` costs a node
  under load. No source gives any of it and nothing here measures it.
- **The 2.6.0 snapshot's indexes.** Block B would read differently against
  2.6.0's snapshot, which writes a column's index, and this directory assumes the
  snapshot before it.
- **A difference the normalisation itself misses.** Two nodes can hold one
  schema and produce different text, which is why the normalisation exists, and
  the normalisation is a list that could be incomplete. A difference inside a
  masked option is invisible by design.
- **Any of it ordered against in-flight DML.** A check compares shapes, never
  the position of a change in the cluster's own order. That absence is chapter
  01's and it bounds this whole directory.

## Source

`yt-cluster/sge_worker.md` section 7, *Comparing every node: a plan, a snapshot
and a dump*, for all three kinds, their exclusions, the dump's prerequisites and
the ten seconds of lock patience. Section 12 gaps 3 and 4 for the snapshot seeing
little and for the row counts being a false alarm. `sge/README.md`, *Schema
snapshot restriction notice*, for what a snapshot holds, and `sge/version.md`
line 1 for 2.6.0, published 2026-12-02, that adds a column's index.
`sge/src/dbm_digest.rs` line 611 for the plan's questions, each in a read-only
transaction with `lock_timeout = '10s'` and `statement_timeout = '60s'`.
`ytserv/src/state/sge_worker_test.rs` -
`a_plan_is_compared_without_the_rows_it_counts`,
`a_plan_compares_without_what_is_a_nodes_own`,
`a_dump_is_compared_without_what_each_run_makes_its_own`,
`a_snapshot_leaves_out_the_extensions_tables_and_the_history`,
`a_dump_asks_the_database_what_to_leave_out_and_reports_pg_dump_failing`, and the
`Lex` assertions for the masking lexer.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W19 to W19e for the snapshot, W20
to W20d for a table on one node, W24 to W24d for the counts and the named
outlier, W25 to W25k for the dump, the index and the function body. Its
`group_diff()` helper is the `diff -u` W25h asserts. `ex/p2/14-check-row/` for
the row that asks, `ex/p2/14-groups/` for reading several texts,
`ex/p2/08-what-a-snapshot-keeps/` for the snapshot at its smallest,
`ex/p2/10-plan-text/` and `ex/p2/10-questions/` for the plan's own mechanics, and
`ex/README.md` for the four classes.
