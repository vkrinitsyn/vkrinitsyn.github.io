# 10-cluster-plan - a plan is a row, and the commit ties it to the roll

**Class: Illustrative** - not run for the book, so no output is shown. The
authoring machine has no cluster, no container runtime and no PostgreSQL. Every
statement, column name, message string and refusal below is read out of
`yt-cluster/sge_worker.md` and out of the assertions of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`, cited by section and by check
number, and the four SQL files and `review.sh` are those readings written so
that running them on a lab is a matter of having the lab rather than of writing
anything new.
**Requires:** a YT Cluster of three or more nodes with the sge worker
configured - module `M` naming a git source, and the `C` row `sge_role` naming
the role a CI connects as - plus `psql`, `diff` and `bash` on the machine that
drives it, and the host of **one** node rather than the cluster's DNS alias.
`review.sh` reads only and writes nothing anywhere; the two `yt_sge_request`
calls in `01-request.sql` and `04-roll.sql` each add one row, and the roll in
`04-roll.sql` applies a migration to every node, so run that one knowingly.
The cluster's own test harness is the reference for bringing such a lab up:
`yt-cluster-lite/tests/topology/10_up.sh` and `15_setup.sh`, with
`38_sge_worker.sh` as the script that exercises all of this nightly.

**Chapter:** 2.10, *On a cluster the plan is a row, and the commit ties it to
the roll* and *What the nodes are compared on, and how a plan that differs is
approved*
**Supports:** that a cluster's plan is one operator row, never applied, whose
answer names the nodes that differ; that the tie between a plan and the roll
that follows is the commit named twice and nothing else; that the comparison
basis was got wrong twice before it was got right; and that a plan which
differs is approved as it is.

## What it shows

**One row in, one answer out.** A plan on a cluster is not a command, it is a
request:

```sql
select public.yt_sge_request('yt:plan', '1.4', '3fa9c1e...');
```

That adds one operator row - no target, never applied - and returns its id.
Each node then runs an ordinary `sge plan` against its own connection, with the
scripts a roll would use. The row ends `yt:same`, or
`yt:differs <nodes>; no answer: <nodes>; failed: <node> <why>`, naming the nodes
that differ from most of them and, on a tie, from the origin; a node that does
not answer within thirty seconds is "no answer", never the same. Nothing is
applied and `ok` stays false, so the check is not a version in anybody's
history and sge counts none of these rows. This **works** per the integration's
own status table, and the public topology suite asserts each half of it:

| the assertion | what it fixes |
|---|---|
| `W18` row ends `yt:same` | every node makes the same plan |
| `W18b` every node's text is there, containing both the script's name and `add pc` | the texts are kept per node, and they are the plan's own text |
| `W18c` no text contains `sge-tmp` | a node's own temporary directory is not in the text it is compared on |
| `W18d` no node has the column the script adds, and no node has a row of its own for the version | nothing was applied anywhere |
| `W18e` the row's `ok` is `f` | a check is not a version |
| `W18f` the version it planned still rolls | planning does not consume the version |
| `W18h` after the roll, the same plan has nothing left to do | the plan is of the database as it is, not of the scripts in the abstract |
| `W18i` from a node that lacks the script folder: `yt:failed`, saying why | a refusal, not a wait |
| `W21` a node down: `yt:differs no answer: <uuid>` | an absent node is never counted as agreeing |
| `W22` a check asked for during a roll: `yt:failed ... in progress`, recorded as `refused`, and the roll undisturbed | the nodes differ by design during a roll |

**Tested**, `yt-cluster-lite/tests/topology/38_sge_worker.sh`, W18 to W22, in the
nightly.

**The commit is the whole of the tie.** A `yt:plan` and a `yt:roll` row may each
carry a whole commit in `script_tag`, and the worker then plans, or rolls, that
commit instead of resolving the configured git reference. Naming the same commit
twice makes both steps read the same scripts even when the branch moves between
them, and the public check stages exactly that:

| the assertion | what it fixes |
|---|---|
| `W23` a plan of commit `c1` while the branch has moved on to `c2`: `yt:same` | the row's commit wins over the branch |
| `W23b` the row keeps `c1` in `script_tag` | what was planned is on the record |
| `W23c` every node's plan holds `V95_0__ci.sql` and none holds `V95_1__ci.sql` | the planned commit's scripts, not the branch's newest |
| `W23d`, `W23e`, `W23g` the roll of `c1` finishes, that commit's column alone is there, and every node's row carries `c1` | the roll read what the plan read |
| `W23h` a plan with no commit records `c2`, the branch's head | a plan given none records what it resolved, not a promise |
| `W23i` `script_tag` of `main`: `yt:failed ... not a whole commit` | a branch name is refused |
| `W23j` a commit with a folder as the source: `yt:failed ... not git` | a commit needs a git source |

**Tested**, W23. Each constraint has its refusal, and the one that is easy to
miss is in the prose rather than in an assertion: a commit must be on a branch
of the configured repository, because a node fetches it by hash and then every
branch, so **a pull request's head from a fork is not found** (**shipped**, per
section 5). Which commits reach a row at all is the CI's own branch rules;
nothing here checks that one was merged, and that was decided rather than
overlooked (section 12, *Decided* row 2).

**The comparison basis, which was got wrong twice.** The md5 a node is compared
on is taken from the plan's statements plus, out of the digest, what each script
does to that node's schema and what could not be read. Three things are left out
deliberately:

- **the DML row counts**, because a plan counts rows in the database as it is
  now and under writes no two nodes count the same - and a count of zero drops
  its line from the digest entirely;
- **the plan's title**, which names a host;
- **the folder** a script was read from.

The text kept on the node has all of it, and only the comparison is narrowed.
The two earlier definitions are the instructive part (**shipped**, with the
reviews dated in section 12, *Design* point 3):

| built on | what went wrong |
|---|---|
| the statements alone | in a dry run sge writes a versioned script as its name only, so a node on which that script does something else read as **the same** - the include line of `ex/p2/10-plan-text/` doing exactly the damage it promises |
| the statements plus the whole digest | differing row counts read as a schema difference, raising a false alarm on any table under writes |

And the suite asserts each half of what survived:

| the assertion | what it fixes |
|---|---|
| `W24` a table with a different number of rows on every node still makes one plan | the counts are out of the md5 |
| `W24b` every node's text is there and every one of them is distinct | the counts are in the text |
| `W24c` one group, holding every node, and it is the reference | one md5 across nodes that counted differently |
| `W24d` a node already given the column the script adds: `yt:differs <that node>` | a node whose database makes the script do otherwise is named |

**Tested**, W24. Read `W24b` and `W24c` together: one group, as many distinct
texts as there are nodes. That is why `<history>_check_groups` carries a `texts`
column at all, and why `review.sh` prints every node's own text when it is not
1.

**What a reviewer gets.** One row per distinct plan, with the nodes that have
it, whether it is the reference - the one most nodes have - and its text once:

```sql
select md5, nodes, count, reference, texts
  from public.sge_history_check_groups
 where history_id = :id;
```

The diff between groups is the reader's, `diff -u`, in a CI or at a `psql`
prompt. With seven nodes and two distinct plans a reviewer reads two texts and
not seven, which is the gap that view was added to close (section 12, *Gaps*
row 5).

**And a plan that differs is approved as it is.** Each node applies its own
plan, which is what it was shown to do. That is the normal case for a
declarative schema file on nodes that have drifted: each node's plan is what it
lacks. It is a decision, recorded as one (section 12, *Design* point 4).

**The CI's rights are the right to ask, not the right to change.** A `C`
configuration row names the role, and the cluster's daemon grants it, on every
node and on a node that joins later, execute on `yt_sge_request` and
`yt_sge_rows` and `SELECT` on the check table and its groups - and **nothing on
the history table**, because sge redeploys that table before each run and would
fail on a grant its definition does not carry, while a view over it would keep
sge from changing a column. Hence functions:

| the assertion | what it fixes |
|---|---|
| `W26` a role name with a space in it: refused at the statement | the setting is checked, not just stored |
| `W26a` the two functions and the check table reachable on every node | granted everywhere, not on one |
| `W26b` no `SELECT`, `INSERT`, `UPDATE` or `DELETE` on the history on any node | nothing on sge's own table |
| `W26c`, `W26d` the role adds a check, it runs, and the role reads its groups | the right to ask |
| `W26e`, `W26f`, `W26g` its plan and its roll of a named commit both finish, on every node | sge still deploys its history while the role exists |
| `W26h` `yt_sge_request('yt:done', ...)`: "not a row a CI may add" | a worker's row is not a CI's |
| `W26i` no version: refused | an empty request is refused at the statement |
| `W26j` four direct statements on the history and the checks: `permission denied` | the right to ask and no more |
| `W26k` nothing it was refused is in the table | a refusal leaves no row |
| `W26l` the setting emptied: its rights gone on every node | the grant follows the setting |

**Shipped**, **tested** down to the refusals, W26.

**Every request gets a definite answer, because a CI that waits forever is worse
than one that fails.** The refusals, with their reasons on the row, are in
`sql/04-roll.sql` in full; `W27` asserts eight of them, including the one case
where a request succeeds by doing nothing - a version already done on every node
at the commit it is done at, marked `yt:done` - and the row that waits beside a
halted roll and is neither halted with it nor finished with it. A refused row,
and a row marked done because nothing was left to run, put nothing on the notify
queue, so a CI polls the row it wrote. A check ends within ten minutes by its
own limit; a roll has no deadline, so the only limit is the job's. And a GitHub
workflow cannot be woken by the cluster's message bridge at all, because the
event it would have to post wants its own payload shape (section 12, *Gaps* row
8).

**What the cluster does not have is the double check.** A CI rolls the commit it
planned and a reviewer approves what each node said it would do, but a database
changed in between is not detected: the roll applies to it as any roll does and
halts at the first failure. The alternative was specified and rejected - a roll
naming `plan:<id>` rather than a version, with a double check on each node at
its turn (section 12, *Decided* row 1) - so this is a decision and not an
oversight. An approval on a cluster is a statement about a commit, and not about
the databases it will land on. `ex/p2/10-double-check/` is the single-database
gate that does exist, and six rows of what it catches.

## How to run it

On a lab, from a machine that reaches **one** node:

```sh
export PGHOST=node1.db.example.com     # one node's host, not the DNS alias
export PGUSER=ci                       # the role the C row sge_role names
export PGDATABASE=app
export VERSION=1.4
export COMMIT=$(git -C /path/to/db rev-parse HEAD)
bash review.sh
```

`review.sh` is the review half of the sample workflow in
`yt-cluster/sge_worker.md` section 5, reduced to one script: it checks whether
the version is already done, makes the request, polls the row, prints what it
planned, prints each distinct plan with its nodes and a `diff -u` against the
reference, prints every node's own text where one group holds several, and then
says what to do next. It reads only and adds exactly one row.

The four SQL files are the same steps to run by hand at a `psql` prompt, and
each carries its own reading of the mechanism in its comments:

```sh
psql -f sql/01-request.sql              # the two ways in, and the refusals
psql -v id=42 -f sql/02-answer.sql      # the row, each node's part, what is kept
psql -v id=42 -f sql/03-groups.sql      # each distinct plan, its nodes, its texts
psql -f sql/04-roll.sql                 # the roll of the same commit, and every refusal
```

`sql/04-roll.sql` applies a migration to every node. Read it before running it.

To see the whole of it exercised rather than performed, there is the nightly:

```sh
cd yt-cluster-lite/tests && topology/38_sge_worker.sh
```

W18 to W27 are this directory's subject; the rest of that file is the roll
itself, with nodes killed, paused and cut off during it.

## What to look for when it is run

- **`yt:same` on the row, and one group holding every node.** The normal
  outcome. If the version is one every node is already at, the plan has nothing
  in it and step 5 says so: nothing to approve, nothing to roll.
- **`script_tag` on the row carrying the commit.** With `COMMIT` set it is the
  commit given; with `COMMIT` empty it is the one the worker resolved, which is
  the branch's head at that moment. The second is a record, not a promise: ask
  for the roll with the value the row kept, not with the branch name.
- **`texts` greater than 1 in a group.** One plan, several texts: the nodes
  counted different numbers of rows. That is the intended behaviour and not a
  fault, and `review.sh` prints each node's own text when it happens.
- **A `yt:differs` whose diff shows one node lacking a column the others
  have.** The declarative case: each node's plan is what it lacks, and the
  approval is of all of them as they are.
- **A `yt:differs` whose diff shows the same include line on both sides.** Then
  the difference is in the digest's reading of a script against two different
  schemas, not in the list of scripts. Read the `ddl` part of each line: the
  statements are the same text on every node, which is why the digest's reading
  is in the md5 at all.
- **`yt:failed ... in progress` from a check asked for during a roll.** Refused,
  recorded as `refused` in the check table, and the roll is not disturbed. The
  nodes differ by design during a roll, so a comparison then would be noise.
- **The host in each node's plan title.** It differs between nodes and is not in
  the md5. If two nodes' texts differ only there, the comparison is right and
  the texts are honest.
- **`select yt_info('E')` while it runs.** The `sge` row says `off`, `idle`,
  `rolling <db> version <v>: <n> of <m> nodes` on the node whose worker holds
  it, or `halted ...`.

## What it cannot show

- **Nothing in this directory was run, here or anywhere, for the book.** Every
  statement, column, message and refusal is read out of
  `yt-cluster/sge_worker.md` sections 5, 7, 10 and 12 and out of
  `yt-cluster-lite/tests/topology/38_sge_worker.sh`'s assertions, cited above by
  section and check number. No transcript, no row count, no timing and no
  cluster output appears below or above.
- **No body of a cluster check is recorded in any source.** The chapter says
  so. What a node's plan text looks like in full - the Markdown plus whatever
  the statements section holds - is visible only through the `like` patterns the
  suite matches it with (`'%V90_0__pc.sql%add pc%'`,
  `'%-- the statements%'`), and this directory reproduces those patterns rather
  than inventing a body for them to match.
- **How long a plan takes across a cluster.** The check's limit is ten minutes
  and a node's silence is thirty seconds, and both are limits rather than
  timings. No source gives a duration, on one node or across a cluster.
- **A roll under write load on the changing tables.** The integration's own
  *Not built* section says it plainly: there is no ordering against in-flight
  DML, and a schema change should not be rolled through a cluster under heavy
  write load on the tables the migration touches. Part 1 chapter 01's mixed
  window is what this plans against, and `32_schema_change.sh` in the same suite
  rolls a change by hand under writes to the changing table.
- **The schema rollout that would make a roll not fail.** A diff carried on the
  roll's own row, a trial on a follower paused to spare, a verdict before any
  other node changes, an incompatible roll refused or forced all at once with
  writes paused: all **design** as this is written (`sge/rollout.md`, and
  section 12's *Later* of 2026-12-01). Nothing is built, and nothing here
  stands in for it.
- **A deeper comparison than a plan.** `yt:snapshot` compares what
  `sge snapshot` keeps, which is shallow enough that a hand-made index or
  trigger on one node hides in it, and `yt:dump` was added for exactly that
  (`W25`). Both are chapter 14's instrument rather than this chapter's gate, and
  `ex/p2/08-what-a-snapshot-keeps/` is where the shallowness is read out of the
  loader and the writer.
- **Whether a commit was merged.** Nothing in sge or in the cluster checks it.
  That is the CI's branch rules and its environments' deployment branches, and
  it was decided that way.
- **A verdict.** No line of any node's plan says a change is backward
  compatible or is not; section 12's *Gaps* row 7 records the absence as a gap
  and its *Later* records marks on the digest as an intention. Chapter 12 is the
  rule the reviewer holds instead.

## Source

`yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04, the sections this
directory is made of:

- **5**, *A CI's plan, review and roll*: the commit on the row and the four
  constraints on it; `yt_sge_request(kind, version, script_tag, source)` and
  `yt_sge_rows()` with the columns they return; the role's grants and the
  reason they are functions rather than table grants; every refusal with its
  reason; "one node for a run" and the ten-minute check limit; and the sample
  GitHub workflow that `review.sh` reduces, with its `PGHOST`, its
  `concurrency` group, its polling loops, its `<history>_check_groups` reads and
  its `diff -u`.
- **7**, *Checking state* and *Comparing every node: a plan, a snapshot and a
  dump*: the three insert statements `01-request.sql` follows; the `msg` table
  of row meanings; what the row ends as; the texts kept per node and the last
  twenty; the groups view with `nodes`, `reference`, `body` and `texts`; what a
  plan is compared on and the three things left out; refused while a roll runs,
  halted or pending; "it stops nothing"; and the notify message's fields.
- **10**, *Not built*, for no HTTP way in, no ordering against in-flight DML,
  and the warning against rolling under heavy write load; its *Tested*
  paragraph for what the nightly covers.
- **12**, *A CI's plan, review and apply on the cluster - analysis*, of
  2026-11-06: *What it builds on* for the pieces and where each lives; *Gaps*
  rows 1 to 8, of which 4 is the row counts, 5 the reviewer reading seven texts,
  6 the CI's access and 7 the missing classification; *Design* points 1 to 8,
  of which 3 carries the two earlier comparison bases with their review dates
  and 4 the approval of a plan that differs; *The flow*; *Changes*, whose last
  row names W23 to W27; *Later*; and *Decided* rows 1 to 4.

`yt-cluster-lite/tests/topology/38_sge_worker.sh`, read for its header and for W18 to
W27: the header's own summary of each check, and the bodies for the exact
assertions quoted in the tables above - `check_row`, `check_wait`,
`check_states`, `ci_row`, `group_diff` and `dump_md5` as the helpers, and the
`like` patterns a plan's body is matched with. W1 to W17 are the roll itself and
chapter 13's; W25 is `yt:dump` and chapter 14's. The suite runs in the nightly.

`sge/src/dbm_log.rs`, `dry_write`, for the include line that made the first
comparison basis wrong, with its test in `ex/p2/10-plan-text/`.
`sge/src/dbm_digest.rs` and `sge/locales/digest.yml` for the digest a node's
md5 is taken from and for the DML lines left out of it, read line by line in
`ex/p2/10-plan-page/`. `sge/rollout.md` for the schema rollout that is design,
and for the statement that nothing classifies a change as backward compatible.

Chapter 2.10 for the argument; Part 2 chapter 01 for the mixed window this plans
against. `ex/p2/10-double-check/` for the gate a single database has and a
cluster does not, `ex/p2/10-plan-text/` for the include line,
`ex/p2/10-plan-page/` for the digest, `ex/p2/10-questions/` for the row counts
that are deliberately not compared, and
`ex/p2/08-what-a-snapshot-keeps/` for why a snapshot was too shallow to compare
nodes on.
