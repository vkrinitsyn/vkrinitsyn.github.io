# 14-groups - two texts to read instead of seven

**Class: Verified** - every column, rule and verdict quoted below is either the
view's own SQL as `ytserv` creates it or an assertion of a test that runs
unattended, with the assertion named. The cluster half is
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, in the nightly's second topology
group (`topology/run_a.sh`, `PART_2`): W24c for one group over differing texts,
W25g for two groups with the outlier's text, W25h for the `diff -u` between
them, and W26d for a CI reading the groups through its own role. The unit half
is `ytserv/src/state/sge_worker_test.rs`, run by `cargo test --workspace` in the
nightly's `unit` suite. `view.sql` is the view as the product writes it, quoted
from source and **not run from this directory at all**; `groups.sql` and
`diff-groups.sh` are the reader's side driven by `psql`, and they **were not
run**: the authoring machine has no PostgreSQL, no container runtime and no
cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the source and
the two test files. For `groups.sql` and `diff-groups.sh`: a check that has
already been answered (`ex/p2/14-check-row/`), `psql` on the node its row was
written on, its `history_id`, and `ORIGIN` and `YX_DB` in the environment.
`diff-groups.sh` also wants `diff` and a writable `TMPDIR`. Both read only.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the section *What is not compared, and what a reviewer reads* -
that the groups view is what a reviewer reads, that seven nodes and two distinct
plans is two texts rather than seven, that the difference between groups is the
reader's `diff -u`, and that the view is deliberately inert. Also *No answer is
never the same*, for where a node that did not answer ends up.

## What it shows

One view, eight columns, and five readings that are not obvious from the
chapter's sentence about it.

### The view, and the five things in its three lines

**Shipped**, `ytserv/src/state/sge_worker.rs`, `check_view_sql`. `view.sql`
holds it verbatim; this is what to read out of it.

| column | from | what it is |
|---|---|---|
| `history_id` | the group key | the check this group belongs to |
| `kind` | the group key | `plan`, `snapshot` or `dump` |
| `md5` | the group key | **what nodes are grouped by** |
| `count` | `count(*)` | how many nodes are in the group |
| `nodes` | `array_agg(node ORDER BY node)` | which ones |
| `reference` | `bool_or(state LIKE 'same%')` | whether this is the text most nodes hold |
| `body` | `max(body)` | the text, once |
| `texts` | `count(DISTINCT body)` | how many distinct texts the one group holds |

**1. The group key is the md5, not the text.** The chapter calls the view "one
row per distinct text", which is right for a snapshot and a dump and not for a
plan. Two nodes whose plan texts differ but whose md5 matches land in **one**
group, because the md5 excludes the digest's row counts and the text does not.
That is what makes block E of `ex/p2/14-three-depths/` come back as one group
over several differing texts.

**2. `texts` exists for exactly that case**, and is **tested** by name:
`a_dump_is_a_check_with_its_groups` asserts the view's SQL contains
`count(DISTINCT body) AS texts`, with the comment "how many texts a group has,
its counts apart". For a snapshot or a dump it is 1; for a plan over N nodes
under writes it can be N.

**3. `body` is `max(body)`, so where `texts` is greater than 1 the text shown is
one of them**, chosen by text order and by nothing meaningful. A reader who
needs the per-node variants reads `sge_history_check` instead. That is a
**derived** reading of the aggregate, not a documented behaviour, and it is the
one place where the view loses information on purpose.

**4. `reference` does not count.** It is `bool_or(state LIKE 'same%')` - the
view reads the state the worker already wrote. The counting happens earlier, in
`check_outcome`, which picks the md5 **most nodes hold** and, on a tie, **the
origin's if the origin is among the leaders** (**shipped**; **tested**,
`a_check_compares_what_nodes_answered`, whose tie assertion is "a tie: the
origin's"). So the chapter's "the text most nodes hold" is right about the
value and places the arithmetic one layer too late.

**5. `WHERE md5 IS NOT NULL` drops every node that produced no text.** The
insert writes the md5 as `nullif($5, '')` and leaves it empty for `no answer`,
`failed: <why>` and `refused` (**shipped**, `sge_check_finish`). So **a node
that did not answer is in the check table and in no group at all**, and a
reviewer who works only from the groups view will not see it. The verdict row
does name it, in its own `no answer:` clause, and `groups.sql` query 3 reads it
back explicitly for that reason.

### The reduction, and its two assertions

**W24c** is the one-group case: `1:<nodes>:1` - one group, holding every node,
and it is the reference - over a check where **W24b** has already asserted that
every node's text is different. N texts, one group, one read.

**W25g** is the two-group case: after an index is made on one node, `2:1` - two
groups, and exactly one of them is a non-reference group whose `nodes` array is
that one node's uuid alone and whose body contains `CREATE INDEX sw_one_ix`. The
assertion reads the `nodes` array as an equality against a one-element array, so
it also establishes that the outlier is alone.

So the chapter's "seven nodes and two distinct plans is two texts to read rather
than seven" is the shape W25g asserts at three nodes. Nothing anywhere asserts
it at seven, and no source gives the reading cost at any stated cluster size.

### The diff is the reader's, and that is a design position

Nothing in `ytserv` or `sge` diffs one group against another. The view is
**replaced in place, made again only where it must be, and never a reason a roll
or a check stops** (**shipped**, `sge_worker.md` section 7). **W25h** closes the
loop by doing the diff in the test itself: `group_diff()` selects the reference
body, selects each non-reference body, and runs `diff -u` between them, and the
assertion is that the output contains `+CREATE INDEX sw_one_ix`.
`diff-groups.sh` here is that helper with the node addresses taken from the
environment instead of from the fixture.

Three properties of the view's own lifecycle, all **shipped** in
`check_view_sql` and **tested** in `a_dump_is_a_check_with_its_groups`:

| property | the assertion |
|---|---|
| it is a view, not a table | `check_table_sql` does not contain `VIEW` - "the table alone: the view never stops it" |
| it is replaced in place | the SQL begins `CREATE OR REPLACE VIEW ops.hist_check_groups` |
| it can be dropped and remade | with `anew`, the SQL begins `DROP VIEW IF EXISTS ...;\nCREATE OR REPLACE VIEW` |
| it groups by all three keys | the SQL contains `GROUP BY history_id, kind, md5` |

The first of those is the inertness made structural: a check writes its rows
into the table and a failure to create the view stops nothing. `ytserv` logs it
and goes on - `[sge-ci] <db>: the view <schema>.<table>_check_groups not made`
(**shipped**) - and `sge_worker_test.rs` asserts the grant statements are
written with `IF to_regclass('ops.hist_check_groups') IS NOT NULL THEN` for the
same reason: "a view not made stops none of it".

### A CI reads the groups and nothing else

**Shipped**: the role named in `C sge_role` is granted `SELECT` on
`<history>_check` and on `<history>_check_groups`, and nothing on the history
table itself. **Tested** twice - `the_ci_role_adds_an_operators_row_and_reads`
asserts the grant statements for both, and on a cluster **W26d** asserts the
role reads `count(*) from <history>_check_groups` for the check it asked for,
while **W26b** asserts it has no right on `sge_history` at all. So the groups
view is the reviewer's interface in the literal sense: it is the surface the
reviewing account is given.

### And a difference stops nothing

This is the part the view cannot help with. A row saying `yt:differs` does not
hold back a later `yt:roll`, and no option, setting or documented practice makes
it do so (**shipped**, section 7, "It stops nothing"). The evidence is also
shallower than it looks: the texts live on the node the row was written on,
which is why a CI names one node's host rather than a DNS alias, and only the
last 20 checks are kept. What a group hands a reader is a question, and that no
column or practice records an accepted per-node difference is **asserted** by
the chapter and confirmed here only as an absence: `CI_ROWS`, the check table's
columns and the view's columns between them have nowhere to put one.

## How to run it

The quoted half needs nothing: it is read out of
`ytserv/src/state/sge_worker.rs`, `ytserv/src/state/sge_worker_test.rs` and
`yt-cluster-lite/tests/topology/38_sge_worker.sh`. To run them:

```sh
cargo test -p ytserv state::sge_worker
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh
```

`view.sql` is not run from here at all, by choice: `ytserv` owns that view and a
hand-made copy that drifted from the product's would be worse than none.

The reader's half, which was not run:

```sh
export ORIGIN=n1 YX_DB=app

# first get a check answered - ex/p2/14-check-row/ does it:
psql -X -h n1 -d app -c "insert into public.sge_history \
  (source, source_type, version, msg) \
  values ('check', 'Y', '0', 'yt:dump') returning id"

psql -X -h n1 -d app -v id=42 -f groups.sql
sh diff-groups.sh 42
```

Both are run on the **origin** and nowhere else: the texts stay on the node the
row was written on. `diff-groups.sh` says so and stops early when there is one
group or none, rather than printing an empty diff.

## What to look for when it is run

- **One group, and `texts` greater than 1.** A plan over nodes under writes.
  Not a difference: the md5 matched and the counts did not. Reading the one
  `body` the view shows is reading one node's text, picked by `max()`.
- **Two groups with `texts = 1` each.** A real difference, and the `diff -u`
  between the bodies is the whole finding.
- **A non-reference group holding more than one node.** Two or more nodes agree
  with each other and not with the majority. That is a different story from one
  node drifting and worth saying out loud in a report.
- **Query 3 of `groups.sql` returning rows.** Nodes that are in no group. A
  reviewer working from the groups view alone would have counted them as
  agreeing, and the verdict row is the only place they are named.
- **`texts_without_the_view` against `groups_to_read` in query 4.** That ratio
  is the only measurement of the reduction anyone here can make, and it is the
  reader's own, at the reader's own cluster size.
- **`reference` false on every group.** Should be impossible: the worker marks
  the reference nodes `same`. If it happens, the state strings and the view have
  parted company.

## What it cannot show

- **Nothing here was run**, so no md5, group count, byte count or diff in this
  README came from a cluster. Every assertion is quoted from the test or from
  the view's own SQL.
- **The reduction at any real size.** The chapter's seven nodes and two plans
  are an illustration; W25g is three nodes and two groups. No source gives the
  number of texts a reviewer reads at a stated cluster size, and nothing here
  counts one.
- **What `max(body)` picked.** Where `texts` is greater than 1, which node's
  text the view shows is text order and nothing else. This directory states
  that; it does not demonstrate it, and no test asserts it.
- **Whether two bodies with one md5 are really equivalent.** That is the
  normalisation's claim, not the view's, and `ex/p2/14-three-depths/` is where
  the normalisation's own limits are.
- **A difference being acted on.** The view ends at a question. No column here
  records a decision, an exception or an accepted difference, which is exactly
  what a reader wants at the moment a group names a node.

## Source

`ytserv/src/state/sge_worker.rs` - `check_view_sql` for the view's eight
columns, its `WHERE md5 IS NOT NULL` and its `GROUP BY`; `check_table_sql` for
the check table it reads; `sge_check_finish` for the `nullif($5, '')` that
leaves a textless node's md5 NULL and for the grant statements' `to_regclass`
guard; `check_outcome` and `CheckOutcome::msg()` for the reference being the
majority md5 and, on a tie, the origin's.
`ytserv/src/state/sge_worker_test.rs` -
`a_dump_is_a_check_with_its_groups` for every property of the view's SQL,
`a_check_compares_what_nodes_answered` for the reference and the tie, and
`the_ci_role_adds_an_operators_row_and_reads` for the two grants.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` - W24b and W24c for one group over
differing texts, W25g for two groups and the outlier's own text, W25h and its
`group_diff()` helper for the `diff -u`, W26b and W26d for what the CI's role
may read.
`yt-cluster/sge_worker.md` section 7 for the groups being replaced in place and
never a reason a roll or a check stops, for the texts staying on the origin, for
the last 20 checks, and for a difference stopping nothing. Section 12 gap 5 for
the reviewer reading seven texts to find two, which is the gap this view closes.
`ex/p2/14-check-row/` for getting a check answered, `ex/p2/14-three-depths/` for
what a matching group does and does not mean, `ex/p2/14-node-answers/` for the
twenty-check window, and `ex/README.md` for the four classes.
