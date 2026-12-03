# 10-plan-page - the page a reviewer reads, line by line

**Class: Simulated** - `page.py` is a self-contained program, no database, no
files touched, run on the authoring machine, and the output below is its real
output. It is a port of five functions and one locale file out of sge -
`render`, `group`, `label`, `describe`, `esc`, `code` and `ticket_key` in
`sge/src/dbm_digest.rs`, with the English line of each key in
`sge/locales/digest.yml` - so it is evidence about how a page is assembled and
never about how sge reads SQL. **It does not port the reading.** Every change
value it is handed was lifted from the assertion in the sge test named beside
it, and the program ends by comparing what it rendered against the strings
those tests assert, character for character; where the two disagree, this port
is wrong and is to be corrected against the crate. `src/`, `sge.cfg` and
`run.sh` need a PostgreSQL and **were not run**: they show no output at all.
**Requires:** Python 3 for `page.py` - nothing else, no arguments, no network
(`python page.py` where `python3` is not on the path). For `run.sh`: the `sge`
binary at **2.6.0 or later**, `psql`, a PostgreSQL reachable by `sge.cfg`, and a
user who may create the schemas `page` and `page_aux`. No cluster, no container
runtime, no local PostgreSQL on the authoring machine.

**Chapter:** 2.10, *What a reviewer actually reads on the plan page*
**Supports:** that the wording is fixed and a reviewer learns it once - the
title and the summary, the caveat line when something was left uncounted, the
grouping with `--jira_prefix` and without it, a table's script line in full, the
`other` bucket and an unreadable script - and that nowhere on the page is there
a verdict.

## What it shows

The chapter says a reviewer learns the page's wording once. Here is the whole of
that wording, in seven parts, each checked against the test that fixes it.

**The grammar, in one table.** Every line of a plan page comes from one of these
and from nothing else (**shipped**, `render` and `group`):

| line | from | when |
|---|---|---|
| `## sge plan: <target>` | `digest.title`, through `esc()` | always |
| `tables: N, scripts: M` | `digest.summary` | always; `N` counts distinct non-empty table keys, `M` counts entries whose kind is not `B` |
| the caveat line | `digest.counts` | only if some change has an uncounted statement |
| `### PROJ-1` | the tickets found in the sources' comments, sorted by `ticket_key` | with `--jira_prefix` |
| `### No ticket` | `digest.no_ticket` | with `--jira_prefix`, and only if some entry has no ticket; always last |
| `- **schema.table**` | the change keys, sorted, through `esc()` | per group |
| `  - <label>: <describe>` | `label()` and `describe()` | per entry that changes that table |
| `- **other**` | `digest.other` | if anything belongs to no table, was unread, or could not be read |
| `  - <label>: statements not read: N` | `digest.not_parsed` | per entry with `unread > 0` |
| `  - <label>: not read: <err>` | `digest.not_read`, through `esc()` | per entry the tool could not read at all |

Four consequences a reviewer should have in hand:

- **A script with nothing to show is not on the page and is not counted.**
  `render` filters on `has_any()` first, and `scripts:` counts what is left. A
  `V` script of `SELECT 1;` contributes no line, and its ticket does not get a
  heading either. Part 1 below has exactly that script in it, and `PROJ-3` is
  nowhere on the page.
- **sge's own history table is a table on the page and not a script.** Its
  entry's kind is `B`, so it is excluded from `files` while its key
  `public.sge_history` counts in `tables`. Part 7 shows `tables: 2, scripts: 2`
  with three entries.
- **A table appears once per group it has a ticket in.** `app.orders` is under
  both `PROJ-2` and `PROJ-10` in Part 1, because one script carries both
  tickets. The page is not a partition.
- **The ticket order is numeric within a prefix.** `ticket_key` splits on the
  last hyphen and parses the number, so `PROJ-10` comes after `PROJ-2` where a
  string sort would put it before. `src/V1_3__other.sql` carries `PROJ-12` for
  exactly this.

**And the one thing that is not there.** No line of the table above records a
compatibility verdict, and there is no field for one: neither
`sge/src/dbm_digest.rs` nor `sge/locales/digest.yml` contains the word
"compatible" in any form (**shipped**, both files read entire). Chapter 12 is
the rule a reviewer holds in their head instead; marking the incompatible
statements on the digest is listed as a later intention in
`yt-cluster/sge_worker.md` section 12, *Later* (**design**), and
`ex/p2/08-diff-verdict/` is where a verdict does exist - in `sge diff`, outside
the artifact anybody approves.

## `page.py`, as run

```
==============================================================================
Part 1 - the whole page, with --jira_prefix
==============================================================================
## sge plan: app@db
tables: 2, scripts: 3

dml: rows counted in the database as it is now; N statements: their rows not counted - on a table the plan creates, or a statement that cannot be counted

### PROJ-2

- **app.orders**
  - `V1_2__orders.sql`: ddl create (id); index o_u (id)
- **app.users**
  - `S1__schema.yaml`: ddl create (id, name)
  - `V1_2__orders.sql`: dml insert 2

### PROJ-10

- **app.orders**
  - `V1_2__orders.sql`: ddl create (id); index o_u (id)
- **app.users**
  - `V1_2__orders.sql`: dml insert 2

### No ticket

- **app.users**
  - `R1__fix.sql`: dml update 1 statement
- **other**
  - `R1__fix.sql`: statements not read: 1

------------------------------------------------------------------------------
  the page, by ticket: as the test asserts
==============================================================================
Part 2 - the same run without --jira_prefix
==============================================================================
## sge plan: app@db
tables: 1, scripts: 1

- **app.users**
  - `S1__schema.yaml`: ddl create (id, name)

------------------------------------------------------------------------------
  ends with the table alone: as the test asserts
  no ticket heading: as the test asserts
  no caveat line: as the test asserts
==============================================================================
Part 3 - a name and a file name with Markdown marks in them
==============================================================================
## sge plan: x
tables: 1, scripts: 1

- **app.My\*Table\|x**
  - `` V1__a`b.sql ``: ddl create (\_c\_)

------------------------------------------------------------------------------
  marks are text: as the test asserts
==============================================================================
Part 4 - what a line is labelled by
==============================================================================
  kind 'V' version '1_2'          file 'V1_2__a.sql'        -> `V1_2__a.sql`
      label: as the test asserts
  kind 'V' version '1.2'          file 'V1_2__a.sql'        -> `V1_2__a.sql`
      label: as the test asserts
  kind 'D' version '3'            file 'data/users.csv'     -> `data/users.csv` 3
      label: as the test asserts
  kind 'B' version ''             file 'baseline'           -> sge's history table
      label: as the test asserts
  kind ' ' version 'after_each'   file 'after_each.sql'     -> `after_each.sql` ×3
      label: as the test asserts
==============================================================================
Part 5 - one script's changes to one table, in words
==============================================================================
  ddl alter: add b; index t_a (a); drop trigger trg | dml insert 1 + 1 statement, update 6, delete 5
    asserted by conditions_hold_and_rows_are_counted
      describe: as the test asserts
  dml delete 1, truncate 7
    asserted by a_truncate_is_its_tables_rows
      describe: as the test asserts
  dml truncate 2
    asserted by a_truncate_is_its_tables_rows
      describe: as the test asserts
  dml truncate 1 statement
    asserted by a_truncate_is_its_tables_rows
      describe: as the test asserts
==============================================================================
Part 6 - the PROJ-7 block of a plan made against a real PostgreSQL
==============================================================================
## sge plan: postgres@/tmp/sge-ask-1
tables: 6, scripts: 1

dml: rows counted in the database as it is now; N statements: their rows not counted - on a table the plan creates, or a statement that cannot be counted

### PROJ-7

- **public.a**
  - `V1_1__smart.sql`: dml update 1
- **public.e**
  - `V1_1__smart.sql`: dml update 1 statement
- **public.k**
  - `V1_1__smart.sql`: dml delete 1, truncate 1
- **public.n**
  - `V1_1__smart.sql`: ddl create (id) | dml update 1 statement, truncate 1 statement
- **public.o**
  - `V1_1__smart.sql`: ddl alter: drop constraint o_chk; drop trigger trg; drop policy pol; index o_id (id); alter: add z
- **public.t**
  - `V1_1__smart.sql`: ddl alter: add email | dml insert 1, update 4, delete 1
- **other**
  - `V1_1__smart.sql`: ddl sequence public.s2; drop function f; drop type ty

------------------------------------------------------------------------------
  the block, as the test asserts it: as the test asserts
==============================================================================
Part 7 - a script that could not be read, and the history table
==============================================================================
## sge plan: app@db
tables: 2, scripts: 2

dml: rows counted in the database as it is now; N statements: their rows not counted - on a table the plan creates, or a statement that cannot be counted

### PROJ-9

- **other**
  - `V2_0__gone.sql`: not read: No such file or directory (os error 2)

### No ticket

- **app.t**
  - `after_each.sql` ×2: dml update 1 statement
- **public.sge_history**
  - sge's history table: ddl create (id, version, source)

------------------------------------------------------------------------------
  sge's history table by its own name: as the test asserts
  the unreadable script, with its reason: as the test asserts
  after_each with the times it runs: as the test asserts
  the history table is not counted as a script: as the test asserts
==============================================================================
every case agrees with the assertion it was taken from
==============================================================================
```

## Reading the seven parts

**Part 1 is the page in full**, and it is
`the_digest_is_grouped_by_ticket_then_table`'s own expected string rendered
rather than quoted. Four entries go in and three come out. `PROJ-2` has two
tables; `app.orders` is in two groups; `R1__fix.sql` has a counted line under a
table *and* a line in the `other` bucket, because its `UPDATE` belongs to
`app.users` while its unreadable statement belongs to nothing. The caveat line
is there because one change has an uncounted statement, and the summary says
three scripts although four were handed in.

**Part 2 is the same run with the flag off.** Same strings, no headings, no
caveat line - because the single entry it keeps has nothing uncounted. The
caveat line is conditional, not decorative: a page without it is a page on which
every number is a real row count.

**Part 3 is escaping.** A table called `My*Table|x` would turn a Markdown
bullet into emphasis and a table cell; `esc()` backslashes `\ * ` | < > [ ]`
and an `_` only where it could start or end emphasis, so `_c_` becomes `\_c\_`
while a `c_d` inside a word would not be touched. A file name with a backtick in
it goes in a fence of more backticks than it holds -
`` `` V1__a`b.sql `` `` - which is `code()`. Both are **tested** by the same
test as Part 1.

**Part 4 is the label**, the left half of every script line, and the five cases
are `a_source_is_its_file`'s five assertions. A `V` file carries its own version
in its name, so the version is not repeated; a data file called `users.csv` does
not, so it gets ` 3` after it; sge's history table is named in words, out of
`digest.history`, not by a file; and an `after_each` script that runs once per
version gets `×N`. The second case is the one to notice: version `1.2` is found
in the file name `V1_2__a.sql` because `label` tries the version with its dots
turned to underscores as well.

**Part 5 is the right half**, and the first of the four is the chapter's own
shape. Read `dml insert 1 + 1 statement, update 6, delete 5` as: one row the
database counted for the inserts and one insert statement whose rows it could
not; six rows for the updates, five for the deletes, and nothing uncounted in
either. A word whose count is zero and whose statement count is zero drops out
of the line entirely, which is why the other three are as short as they are, and
`truncate 1 statement` rather than `truncate 0 + 1 statement`.

**Part 6 is a real page's body.** The seven bullets are the contiguous block
that `plan_asks_the_database` asserts after planning a thirty-statement script
against a PostgreSQL the test starts itself. Three `UPDATE`s on three tables
come out three different ways - `update 1`, `update 1 statement`, and
`update 1 statement` beside `truncate 1 statement` on a table the plan creates -
and `ex/p2/10-questions/` is where each of those three is read back to the
question that produced it. The target in the title is a host, which is why the
cluster's node comparison leaves the title out (`ex/p2/10-cluster-plan/`).

**Part 7 is the two lines a reviewer hopes not to see.**
`not read: No such file or directory (os error 2)` is a script the tool could
not open at all: it is reported in the `other` bucket, with its reason, under
its own ticket - so an unreadable script is visible on the page rather than
absent from it. Beside it, `sge's history table` as a table of the plan's own,
because sge redeploys that table before each run, and the summary counting two
scripts where three entries went in.

**The Russian edition prints the same page.** Every string above is one key in
`sge/locales/digest.yml`, and each key carries `en`, `ru`, `fr`, `de`, `zh` and
`ja` (**shipped**). Nothing in `render`, `group`, `label` or `describe` is
language-dependent except through `tr!`, so the structure - the headings, the
order, the bullets, the pipe - is identical in six languages and only the words
change. `ddl`, `dml`, `insert`, `statement` and the table names are not
translated: they are literals in `describe`.

## How to run it

The port, which is what the output above is:

```sh
python3 page.py
```

No database, no arguments, nothing written. It prints the seven parts and then
says whether every case agrees with the assertion it was taken from. The last
line is the one that matters: if it reads `A CASE DIFFERS`, the port has fallen
behind the crate and the crate is right.

The same page from a real database, which was not run for the book:

```sh
$EDITOR sge.cfg            # the four connection lines
sh run.sh
psql -c 'drop schema page cascade; drop schema page_aux cascade'
rm -rf out
```

`run.sh` creates two tables and three rows so that the page has real counts on
it, then plans twice - with `--jira_prefix=PROJ` and without - and diffs the two
pages. Its third step makes an unreadable file in `out/` and plans that
directory, which is how to see the `not read:` line against a real tool rather
than through the port.

The assertions the port is checked against:

```sh
cd sge
cargo test --lib the_digest_is_grouped_by_ticket_then_table
cargo test --lib a_source_is_its_file
cargo test --lib conditions_hold_and_rows_are_counted
cargo test --lib a_truncate_is_its_tables_rows
cargo test --lib plan_asks_the_database     # needs the PostgreSQL server binaries
```

The first four need no database. The fifth starts a throwaway server and, with
none installed, prints "skipped" and passes.

## What to look for when `run.sh` is run

- **`- **page.orders**` with a line like
  `` `V1_2__orders.sql`: ddl alter: add note | dml insert 3 + 2 statements ``.**
  That is the chapter's own example line, and the three parts of it are an
  `ALTER`, three keyed inserts the database counted, and two insert statements
  it could not count - the `INSERT ... SELECT` and the plain `INSERT` with no
  key.
- **`### PROJ-12` after `### PROJ-2`, not before it.** The numeric sort. If the
  order is reversed, `ticket_key` has changed and Part 1 of the port is stale.
- **`### No ticket` last, with `V1_4__noticket.sql` under it.** With
  `--jira_prefix` off, that same line sits under `page.customers` among the
  others, and there are no `###` headings at all.
- **The whole of `V1_3__other.sql` in the `other` bucket**, with
  `statements not read: 1` beside it for the `\echo`. A schema, a sequence, a
  function and a dropped type belong to no table, and the bucket is where they
  go.
- **The caveat line present in run 1 and absent from a run with nothing
  uncounted.** Make the two uncountable inserts in `V1_2__orders.sql` countable
  and the line should disappear. It is the page's own statement that some number
  on it is a statement count rather than a row count.
- **`- **public.sge_history**` on the page, labelled in words.** Every plan has
  it, because sge redeploys its history table before each run; it is the one
  table on the page that the migration did not ask for.
- **No occurrence of "compatible", in either run.** `grep -ci compatible` over
  both pages should be 0. That absence is the chapter's point and the thing a
  reviewer has to supply themselves.

## What it cannot show

- **`page.py` is a port of the rendering, and of nothing else.** The changes it
  renders were handed to it from the assertions named beside each case. It is
  not evidence that sge reads a given SQL file into those changes - the tests
  cited in `ex/p2/10-questions/` are - and if `run.sh` and `page.py` ever
  disagree, `page.py` is wrong.
- **No full plan page from a real schema exists in any source.** The chapter
  says so, and this directory does not change it: Part 6 is a contiguous block
  of one test's assertion, not a recorded page, and the title line in it is this
  port's own formatting of a host that the test builds from a temporary
  directory. `run.sh` is the shortest path to a real one.
- **The order of entries within a table's bullet.** `group` iterates the
  entries in the order the collector added them, which is the order the run
  deployed them - so a page's script lines are in run order, not alphabetical.
  The port preserves that, and nothing here asserts what the run order is: that
  is chapter 2.02's subject.
- **A column list longer than twelve.** `COLUMNS: usize = 12` in
  `sge/src/dbm_digest.rs` caps the names in a `create (...)` and counts the
  rest (**shipped**, asserted by `more_statements_on_their_tables` with a
  fourteen-column table). No case here is that wide, and `src/` has no such
  table.
- **The page in the other five languages.** Every string has `ru`, `fr`, `de`,
  `zh` and `ja` beside its `en` in `sge/locales/digest.yml`, and the port
  carries the `en` line only. Nothing here renders the Russian page the Russian
  edition prints.
- **What a reviewer does with it.** The page is read, approved in an
  environment, and then compared with a second page before the migration runs.
  That pipeline is `ex/p2/10-double-check/`, and what the comparison cannot
  catch follows from `ex/p2/10-plan-text/`.
- **A verdict.** There is none. `ex/p2/08-diff-verdict/` is the verdict `sge
  diff` computes over two snapshots, which is **shipped** in `sge` 2.6.0,
  published 2026-12-02, and which sits outside this page entirely.

## Source

`sge/src/dbm_digest.rs`, the rendering half, read entire: `render` for the
title, the summary with its two counts, the conditional caveat line, the ticket
loop and the `No ticket` group last; `group` for the sorted table keys, the
per-entry script lines and the `other` bucket with its three kinds of part;
`label` for the five cases of Part 4; `describe` for the `ddl`/`dml` split, the
five DML words in their fixed order, the zero that drops a word and the
`N + M statement(s)` form; `esc` for the Markdown marks and the `_` edge rule;
`code` for the backtick fence; `ticket_key` for the numeric sort; `const OTHER:
&str = ""` and `const COLUMNS: usize = 12`. The `Change` and `Entry` structs for
the fields the port carries, and `Entry::has_any` for the filter that drops an
empty script. The tests in the same file:
`the_digest_is_grouped_by_ticket_then_table`, whose expected string Part 1
reproduces and whose marks case is Part 3; `a_source_is_its_file`, whose five
assertions are Part 4; `conditions_hold_and_rows_are_counted` and
`a_truncate_is_its_tables_rows`, whose `describe` assertions are Part 5;
`the_collector_keeps_what_it_is_handed` for `ticket_key("plain")`, for a source
met again with new tickets, and for a `$1` parameter not being a tag;
`a_run_writes_its_digest` for the history table's entry, a data file's line
after its schema file's, and an `after_each` counted twice;
`more_statements_on_their_tables` for the twelve-column cap.

`sge/locales/digest.yml`, read entire: the seven keys the port carries, each in
six languages. Neither this file nor `dbm_digest.rs` contains the word
"compatible".

`sge/src/lib.rs`, the test `plan_asks_the_database`, for Part 6's block and for
the fourteen strings that test asserts are *not* on the page;
`plan_says_what_migrate_would_change` for a schema file's and a data file's
lines under one ticket and for an `after.sql` line, against a real server.
`sge/.github/workflows/coverage.yml` for the `cargo test` run with the
PostgreSQL server installed that makes the server-backed ones **tested**.

`sge/README.md`, the *GitHub Actions* sample workflow, for `--jira_prefix`
described in the tool's own documentation - "groups the plan by the tickets in
the scripts' comments (`PROJ-123`); without it, by table" - and for the page
going onto `$GITHUB_STEP_SUMMARY`. `yt-cluster/sge_worker.md` section 12,
*Later*, for marks on the digest as an intention (**design**), and its *Gaps*
row 7 for the classification left to the reviewer.

Chapter 2.10 for the argument. `ex/p2/10-plan-text/` for the SQL file this same
run writes, `ex/p2/10-questions/` for where each number on the page came from,
`ex/p2/10-double-check/` for what is done with the page, and
`ex/p2/10-cluster-plan/` for the page as a row on every node.
