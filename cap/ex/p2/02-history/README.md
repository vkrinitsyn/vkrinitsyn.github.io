# 02-history - one row per target, type and version

**Class: Simulated** - `history.py` is a self-contained program, no database,
run on the authoring machine, and the output below is its real output.
`read_back.sql` and `second_label.sh` need a real database, were **not run**,
and show no output.
**Requires:** Python 3 for `history.py`, and nothing else. `read_back.sql`
needs `psql` and a database that holds an `sge_history`. `second_label.sh`
needs `psql`, the `sge` binary and two databases nobody minds it migrating.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §One row per target, type and version - the seventeen columns,
the key triple, `times` counting runs rather than the table growing, the
out-of-order promise, and the labels that nothing verifies - together with
§The baseline row is the lock, for the two derived properties of a lock taken
per `target`.

## What it shows

Five claims about one key, in the order the chapter makes them.

**The key is `target`, `source_type`, `version`** - by `source` for a `D` row
- and a run looks it up, updates the row in place if it is there and inserts
it if it is not. Everything else in the section follows from that one
statement, and the program is that statement plus the two queries around it,
with a scripted sequence of migrations run through them.

**`times` counts runs; the table does not grow.** Ten migrations leave
thirteen rows accounting for sixteen runs. A re-deploy of an unchanged
directory writes nothing at all - not even a row saying it looked - so an `S`
row records the last time the file *changed the database*, and not the last
time it was read.

**A failed row is retried, because the already-deployed query selects on
`ok`.** The failing script's row is there with `ok` false, it is absent from
the set the next run reads, it runs again, and the row is updated in place
with `times` at 2. One script, one row, however many attempts.

**A version below the top runs.** The lookup holds no watermark, so there is
nothing for 1.0.5 to be below when 1.0 and 1.1 are already applied: it is
found absent and it runs. The chapter's point about the framing is visible
here as an absence - there is no setting in the lookup to turn off, because
the behaviour is not a default but the mechanism.

**Two labels do not collide, and nothing says which database either is
about.** The lock select carries `target`, so two runs under different labels
against one table serialise on nothing; a label that matches no baseline row
matches nothing and still succeeds, which is the second derived property.
Then the hazard: run 8 is the `dev` label pointed somewhere else, and it is
*indistinguishable in the output* from run 7 repeated. That is not a
limitation of the model. It is the finding - there is no column among the
seventeen for the database a run connected to, so the model cannot represent
the difference for exactly the reason the real table cannot.

And one thing the chapter does not carry, **derived** from the shipped
lookup: the `D` branch is `source_type = 'D' and source = $4`, with no
`target` in it, and the update's set list does not include `target`. So a CSV
deployed under a second label does not get a row of its own - it updates the
first label's row, in place, leaving that row's `target` untouched - and
because the already-deployed set is filtered by `target`, that CSV is absent
under the second label on every run and is loaded again on every run. Part 5
is that, and it wants confirming as intended or filing.

## `history.py`, as run

```

==========================================================================
PART 1 - one row per target, type and version
==========================================================================

  Three runs of one directory. The second changes nothing; the third
  edits the repeatable's bytes.

    run 1, four types at version 1.0
      ran       P 1.0   P1_0__prepare.sql
      ran       S 1.0   S1_0__schema.yaml
      ran       V 1.0   V1_0__orders.sql
      ran       R 1.0   R1_0__sp.sql

    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   1
    rows in all: 5

    run 2, the same four files, unchanged
      skipped   P 1.0   P1_0__prepare.sql
      compared  S 1.0   S1_0__schema.yaml
      skipped   V 1.0   V1_0__orders.sql
      skipped   R 1.0   R1_0__sp.sql

  nothing was written. The schema file was parsed and compared, as it
  is on every run, and wrote no row because it changed nothing:
    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   1
    rows in all: 5

    run 3, the repeatable's bytes changed
      skipped   P 1.0   P1_0__prepare.sql
      compared  S 1.0   S1_0__schema.yaml
      skipped   V 1.0   V1_0__orders.sql
      ran       R 1.0   R1_0__sp.sql

  one row updated in place, times climbing:
    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   2
    rows in all: 5


==========================================================================
PART 2 - a failed row is retried, and updated in place
==========================================================================

    run 4, a versioned script at 1.1 that fails
      failed    V 1.1   V1_1__index.sql

    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   2
    6   ''      V    1.1       V1_1__index.sql       f   1
    rows in all: 6

    the already-deployed set the next run reads:
      P1.0, R1.0, S1.0, Sbaseline, V1.0
    V1.1 is not in it: the query selects on ok.

    run 5, the same script, fixed
      ran       V 1.1   V1_1__index.sql

  one row for V1.1 still, ok now true and times at 2:
    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   2
    6   ''      V    1.1       V1_1__index.sql       t   2
    rows in all: 6


==========================================================================
PART 3 - a version below the top is found absent, and runs
==========================================================================

  1.0 and 1.1 are applied. 1.0.5 arrives between them.

    run 6
      ran       V 1.0.5 V1_0_5__backfill.sql

    id  target  type version   source                ok  times
    1   ''      S    baseline  baseline              t   1
    2   ''      P    1.0       P1_0__prepare.sql     t   1
    3   ''      S    1.0       S1_0__schema.yaml     t   1
    4   ''      V    1.0       V1_0__orders.sql      t   1
    5   ''      R    1.0       R1_0__sp.sql          t   2
    6   ''      V    1.1       V1_1__index.sql       t   2
    7   ''      V    1.0.5     V1_0_5__backfill.sql  t   1
    rows in all: 7

  The lookup is target, type and version. It holds no maximum, so
  there is nothing for an out-of-order version to be below. The
  behaviour is unconditional: no setting turns it off, and none
  turns it on.


==========================================================================
PART 4 - two labels in one table, and one of them wrong
==========================================================================

  The same scripts, run again under --db_target=dev. The lookup has
  target in it, so nothing is found and everything runs again.

    run 7, --db_target=dev
      ran       P 1.0   P1_0__prepare.sql
      ran       S 1.0   S1_0__schema.yaml
      ran       V 1.0   V1_0__orders.sql
      ran       R 1.0   R1_0__sp.sql

    rows where target = 'dev':
    id  target  type version   source                ok  times
    8   dev     S    baseline  baseline              t   1
    9   dev     P    1.0       P1_0__prepare.sql     t   1
    10  dev     S    1.0       S1_0__schema.yaml     t   1
    11  dev     V    1.0       V1_0__orders.sql      t   1
    12  dev     R    1.0       R1_0__sp.sql          t   1
    rows shown: 5, rows in all: 12

  Two independent sets of rows, and two independent locks: the lock
  select carries target, so these two runs would not have waited for
  one another even against the same database.
      rows the lock matches for target '':    1
      rows the lock matches for target 'dev': 1
      rows the lock matches for target 'qa':  0  <- no row, no lock

  And the label is a label. There is no column here for the database
  a run connected to - not in the seventeen - which is why run 8 is
  indistinguishable from run 7 repeated. It is the dev label pointed
  at a different database, and this model cannot represent that
  difference for the same reason the real table cannot: nothing in
  the key, and nothing in the row, is the database.

    run 8, --db_target=dev, pointed somewhere else
      skipped   P 1.0   P1_0__prepare.sql
      compared  S 1.0   S1_0__schema.yaml
      skipped   V 1.0   V1_0__orders.sql
      skipped   R 1.0   R1_0__sp.sql

  no row was added and nothing changed, and on the face of it nothing
  is amiss. The dev rows describe two databases and name neither:
    rows where target = 'dev':
    id  target  type version   source                ok  times
    8   dev     S    baseline  baseline              t   1
    9   dev     P    1.0       P1_0__prepare.sql     t   1
    10  dev     S    1.0       S1_0__schema.yaml     t   1
    11  dev     V    1.0       V1_0__orders.sql      t   1
    12  dev     R    1.0       R1_0__sp.sql          t   1
    rows shown: 5, rows in all: 12


==========================================================================
PART 5 - a D row is keyed by its file name, and by nothing else
==========================================================================

  The CSV first, under the empty label.

    run 9, target ''
      ran       D 1     D1__orders.csv

    rows where source_type = 'D':
    id  target  type version   source                ok  times
    13  ''      D    1         D1__orders.csv        t   1
    rows shown: 1, rows in all: 13

    run 10, the same CSV under target 'dev'
      ran       D 1     D1__orders.csv

  no second row, and the one row still says target '':
    rows where source_type = 'D':
    id  target  type version   source                ok  times
    13  ''      D    1         D1__orders.csv        t   2
    rows shown: 1, rows in all: 13

  The D branch of the lookup is `source_type = 'D' and source = $4`,
  with no target in it, and the update does not set target. So the
  dev label has no D row of its own, and never will: the set the dev
  run reads back is filtered by target, so the CSV is absent there
  every time and loaded again every time, while the row it updates
  belongs to the other label.

      the dev run's already-deployed set:
        P1.0, R1.0, S1.0, Sbaseline, V1.0
      D1__orders.csv in it: False


==========================================================================
what the table was asked, and what it answered
==========================================================================

  migrations run:                   10
  rows written in all:              13
  runs those rows account for:      16

  The third number is the second plus every re-run, which is what
  `times` is for. One script keeps one row for the life of a target,
  and the table is a statement of where the target is rather than a
  journal of how it got there. The one thing it is not is a record of
  which database each label was pointed at.

all assertions passed

```

## How to run it

```sh
python3 history.py                 # needs nothing

psql -f read_back.sql              # on the database holding sge_history

export DB_HOST=... DB_USER=... DB_PASSWORD=...        # sge reads these
export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD"
export DB_A=sge_demo_a DB_B=sge_demo_b
export SRC=./v1 SRC2=./v11         # two scripts directories of your own
sh second_label.sh
```

`read_back.sql` takes the history's schema and table from two `\set` lines at
its head, because `--schema` and `--table` move them;
`sge/examples/tag/test.cfg` is the shipped instance that moves both.
`second_label.sh` prints every command before running it and writes nothing
outside the two databases it is given.

## What to look for

- **Part 1, run 2: `rows in all: 5` twice over, and every `times` still 1.**
  A migration that found nothing to do wrote nothing. That is the whole
  difference between this table and a change log, and it is why an `S` row's
  `executed_on` is not the last time anybody deployed.
- **Part 2: six rows, not seven, after a failure and a retry.** The row is
  updated in place and `times` reaches 2. A history that grew per attempt
  would be easier to read and would not support the key.
- **Part 3: 1.0.5 sits between 1.0 and 1.1 in the table and after them in
  `id`.** The insertion order is the order the scripts arrived; the version
  order is the order they will be read back in. Nothing reconciles the two,
  and nothing has to.
- **Part 4: the lock counts.** `'qa'` matches no baseline row, and matching no
  row is not an error - it is a select that succeeds and takes no lock. A
  history table made by hand, or one whose baseline row was deleted, migrates
  just the same, unserialised.
- **Part 4: runs 7 and 8 differ in nothing.** Read the two blocks and try to
  find the column that would tell them apart. There isn't one, and that is
  the claim.
- **Part 5: one `D` row, `times` at 2, `target` still `''`.** The row the
  second label's run updated is the first label's row.

## What it cannot show

- **This is not sge.** There is no connection, no `psql`, no transaction and
  no YAML parser in `history.py`: it is the two statements quoted at the head
  of the file and the branch in `deploy()` around them, written out in
  Python. It is evidence about what that key implies, and it is not evidence
  about the product's code. For the code, the `Source` section below names the
  tests that run it.
- **The checksum here is `base64(md5(bytes))` from Python's own library**, so
  that "changed bytes" and "the same bytes" mean something in the model. That
  it is the same encoding the tool stores is `ex/p2/02-checksum`'s, which
  cites the pinned digests.
- **No timings, no row counts and no sizes.** `took_sec`, `size` and
  `scheduled_on` are carried as columns and left at their defaults, because
  nothing in any source states what they are measured over. `scheduled_on` is
  written by nothing at all.
- **The S path is modelled by its outcome, not its mechanism.** A real `S`
  deploy parses the YAML, loads the information schema and compares them; the
  model compares the file's bytes to the recorded checksum and calls that
  "changed". The outcome - a row written only when something changed or the
  deploy failed - is the shipped behaviour; the means are not, and the
  checksum is explicitly *not* what the real `S` path consults.
- **Ten migrations chosen to cover the key**, not a sample of anything. The
  counts are properties of that choice; the relations between them - one row
  per key however many runs, a failed row retried, a middle version accepted,
  two labels independent, one `D` row across labels - are what is claimed.
- **Part 4's hazard is not demonstrated end to end.** `second_label.sh` is
  the script that would demonstrate it against two real databases, and it was
  not run. Nothing in `sge/examples/` or `sge/tests/` demonstrates it either.

## Source

The seventeen columns are `sge/src/hl_table.yaml`, the declaration compiled
into the binary, and the same list is read back out of a live database by the
test scenarios' golden files - `sge/tests/test_scen/case1/test.result` and
`case2/test.result`, compared by `sge/tests/integration-test.rs`, which starts
a PostgreSQL of its own and runs on every push
(`sge/.github/workflows/coverage.yml`). All **shipped** and **tested**.

The lookup, the update with `times = times + 1`, the insert, and the
already-deployed query with its `ok` and its `msg not like 'yt:%'` are
`StatementLog::persist_into` and `StatementLog::load_all` in
`sge/src/dbm_log.rs`, quoted at the head of `history.py`: **shipped**. The
baseline row and the `for update` on it are `baseline_deploy` in
`sge/src/lib.rs`. That the `S` path writes its row directly, only when
something changed or the deploy failed, is `deploy_all_schemas` in the same
file: **shipped**.

That the lock is taken per `target`, and that a select matching no row takes
no lock while still succeeding, are **derived** from that one statement - no
source states either, and no test covers them. So is the `D` keying of part 5;
the ETL side of it is `Etl::deploy_all` in `sge/src/dbm_etl.rs`, which looks a
`D` row up by file name in the same target-filtered set.

`target` and `catalog` being free-text labels is **shipped**, in their own
help text: `sge/src/i18n/en_clc.yaml`, `--db_target` "a database name ... OR
environment(dev|prod)+host(node)+database for orchestration" and
`--db_catalog` "a set of DB schemas / modules / microservices".
`sge/examples/tag/` is the one worked instance with both set, and its golden
file `test_result.txt` is the read-out keyed by both, diffed in CI as step E1
of `sge/e2e/run.sh` (`sge/.github/workflows/e2e.yml`) on every push and on a
daily cron - run `46928947673` of 2026-12-02, 51 assertions and none failed:
**tested**. What that read-out shows is one label pair against one database,
so nothing in it reaches part 4's hazard. That nothing verifies either label
against the database connected to is **derived**: there is no such check
anywhere on the migrate path.

The out-of-order promise, and the chapter's correction to its framing, are
the author's article, `cap/p4old/06`, against the lookup above: the promise is
**shipped** behaviour, the "default that is on" is not a setting that exists.
