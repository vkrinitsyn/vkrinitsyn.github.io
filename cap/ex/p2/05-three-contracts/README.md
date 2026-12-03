# 05-three-contracts - one directory, three answers to one question

**Class: Simulated** - `contracts.py` is a self-contained program, no database
and no `sge` in it, run on the authoring machine, and the output below is its
real output. It models six rules read out of the sources and is evidence about
the argument - that one directory holds three mutability contracts, and that
the same edit means three different things - never about the product's code.
Two of the rules it models are **tested** by unit tests that need no database,
and `contract_cases.rs` is a verbatim copy of both. `dir/`, `edits/`, `half/`,
`history.sql` and `run.sh` need a PostgreSQL and were **not run**: they show no
output at all.
**Requires:** Python 3 for `contracts.py` - nothing else, no arguments. A Rust
toolchain and a checkout of `sge` to re-run the two cited tests; they need no
database. For `run.sh`, `psql`, the `sge` binary, a database you may create a
schema called `tc` in, and the four connection lines of `sge.cfg`. No cluster,
no container runtime.

**Chapter:** 2.05, *Mixing declarative and imperative*
**Supports:** the section *Three mutability contracts in one directory* - that a
reviewer reads three kinds of diff in one directory and the same edit means
three different things, and the practice that sits on top of it: write SQL that
is safe to run twice, because a script that opted out of the single transaction
and failed partway is re-executed from the first line of the file.

## What it shows

**Four files, one version, four different answers to "may this be edited after
it ran".** Each rule below is transcribed from a source and each is
**shipped**:

| rule | where |
|---|---|
| The deployed set is the history rows with `ok` true, keyed by `source_type` and `version` | `sge/src/dbm_log.rs`, the select: `where target = $1 and ok and coalesce(msg, '') not like 'yt:%'` |
| A key in that set whose checksum matches is skipped | `dbm_log.rs`, `deploy`: `if self.checksum == *checks { return Ok(0) }` |
| A key in the set with a different checksum: `V` and `P` are an error with `checksum` on and **passed over** with it off; anything else runs | `dbm_log.rs`, the arm testing `self.source_type` for `V` or `P` |
| An `S` file is compared with the database on every run, with no history gate | `sge/src/lib.rs`, `deploy_all_schemas` |
| A `P` or `V` script fails the migration when its file changed after it ran; `--checksum=no` turns that check off | `sge/man/en.h2m` §1, and `--checksum` in `sge/src/i18n/en_clc.yaml` |
| A `V` file runs under `psql --single-transaction` unless its first line says `--single-transaction=false`, or the run overrides it with `--version_transaction` | `dbm_log.rs`, `find_single_transaction` and its one caller, which tests for `V` |

The third rule is the one most easily misread, and the program is worth having
for it alone: **turning the checksum check off does not make an edited `V`
script run.** It makes the edit legal. The statements added to the file are
never executed, because the version is recorded and the file is passed over,
and nothing says so at the time.

The sixth rule carries a boundary the chapter names: the first line is read
**only for `V` files**, so a `P`, `S` or `R` script runs in one transaction
whatever its first line says. On the YAML side the equivalent setting is
`--schema_transaction`, with three values - `file`, `table`, `retry` - against
`--version_transaction`'s two. They are not the matched pair they look like.

**And one practice, which the whole second half of the program is about.** A
script that opted out and failed partway has committed part of its work. Its
history row says `ok = false`; the deployed set is read with `and ok`; so the
file is not recorded as done and the next migration re-executes it **from the
first line**. Where it stops the second time depends on whether its statements
can meet their own output: unguarded, it stops earlier than it did before.

## `contracts.py`, as run

```
========================================================================
PART 1 - one directory, one gesture, three meanings
========================================================================

  A directory with four prefixes in it, all of version 1.0, all
  already deployed and recorded ok. Now edit one file and migrate
  again, changing nothing else.

  file                 edited  --checksum=yes   --checksum=no
  -------------------  ------  ---------------  ---------------
  P1_0__fn.sql         yes     SGE-E305         not run again
  V1_0__add.sql        yes     SGE-E305         not run again
  R1_0__code.sql       yes     runs             runs
  S1_0__schema.yaml    yes     runs             runs

  and the same four files with nothing edited:

  P1_0__fn.sql         no      not run again    not run again
  V1_0__add.sql        no      not run again    not run again
  R1_0__code.sql       no      not run again    not run again
  S1_0__schema.yaml    no      runs             runs

  Three contracts, read down the column:

    P and V   immutable. An edit is an error with the check on, and
              with the check off it is not an error and not a
              deployment either - the file is passed over. Turning
              the check off does not make the edit take effect.
    R         re-runnable. The edit IS the deployment: a changed
              checksum is the trigger, an unchanged one is not.
    S         compared every run. Editing it is how it is used at
              all, and it is read again whether it changed or not.

  The fourth line of the second table is the one to keep: an S file
  with nothing edited still runs. There is no history gate on it.

========================================================================
PART 2 - the same diff, three times, in review
========================================================================

  A reviewer opening one commit sees three one-file diffs that look
  alike and mean these three different things:

  a changed V   a mistake, unless the checksum check is off - and
                then it is a line of SQL that will never run
  a changed R   a deployment, now, of whatever the body says
  a changed S   a request whose effect depends on the database it
                meets, and which is re-evaluated on every run

  Nothing in the file name, the diff or the history distinguishes
  the three. The prefix does, and the prefix is one letter.

========================================================================
PART 3 - a script that opted out, and failed partway
========================================================================

  WITHOUT the guards, --single-transaction=false in the first line:
    attempt 1: add a
               stopped at: set not null on b
               the table now has: add a
    attempt 2: nothing
               stopped at: add a
               the table now has: add a

  WITH the guards, --single-transaction=false in the first line:
    attempt 1: add a
               stopped at: set not null on b
               the table now has: add a
    attempt 2: add a (already there, skipped)
               stopped at: set not null on b
               the table now has: add a

  The first attempt is the same either way: one statement
  committed, the file stopped at the second. The difference is the
  SECOND attempt. Unguarded, it stops at statement 1 - EARLIER
  than it stopped before, on work it did itself. Guarded, it
  reaches the same statement 2 it reached last time, which is the
  most a re-run can honestly promise.

  And the same file WITHOUT the opt-out, so psql runs it in one
  transaction - the default:
    attempt 1: stopped at set not null on b, the table has: nothing
    attempt 2: stopped at set not null on b, the table has: nothing

  Nothing is committed, so nothing is half done, so the second
  attempt meets exactly what the first one met. The guards buy
  nothing here. They are the price of the opt-out, not of SQL.

========================================================================
PART 4 - why the script runs again at all
========================================================================

  A failed script is logged with ok = false. The deployed set is
  read from the history with `and ok` in its where clause, so a
  failed row is not in it, so the file is not recorded as done:

  history row                  in deployed set next run
  ---------------------------- -------------- --------
  V1_0__half.sql, ok = true    yes            not run again
  V1_0__half.sql, ok = false   no             runs

  That is the mechanism behind the practice, and it is the same
  mechanism whether the file opted out or not. What the opt-out
  changes is only whether there is committed work for the re-run
  to trip over.

========================================================================
PART 5 - the three contracts and the one practice
========================================================================

  prefix  edited after it ran            re-runnable SQL needed
  ------  -----------------------------  ----------------------
  P       error, or passed over          yes, it can be retried
  V       error, or passed over          yes, it can be retried
  R       runs again, every time         yes, it runs again
  S       compared again, every run      not SQL at all

  One directory, four files, four different answers to the same
  question, and one practice - write SQL that is safe to run
  twice - that the tool asks for and tests nowhere.

all assertions passed
```

## How to run it

```sh
python3 contracts.py               # needs nothing

# the two unit tests, in a checkout of sge; neither needs a database
cargo test --lib a_changed_version_script_is_refused_only_with_checksum_on
cargo test --lib the_single_transaction_comment_is_read_from_the_head_of_a_script

# the live half, which was not run for the book
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # eight runs over one database
psql -c 'drop schema tc cascade'
```

`run.sh` stages `dir/` into a directory called `work/` and edits the files
there, because an edit in place is the gesture under test: the same name, the
same version, a different body. It prints every command before running it,
reads `history.sql` back after each run, and removes `work/` at the end.

Cleaning up is two steps, not one. Dropping the schema leaves the history rows
behind, and a directory whose versions are already recorded behaves nothing
like a fresh one.

## What to look for

- **In part 1, the `--checksum=no` column for `V` and `P`.** It says
  `not run again`, not `runs`. That is the line this directory exists for.
- **In part 1, the second table's last row.** An `S` file with nothing edited
  still runs. Every other prefix is quiet when its file has not changed.
- **In part 3, attempt 2 of the unguarded file.** It stops at statement 1,
  which is a statement that succeeded the first time. A re-run that gets less
  far than the run before it is the failure mode the practice is against.
- **In part 3, the same file without the opt-out.** Both attempts behave
  identically and the table is untouched. The guards buy nothing there: they
  are the price of the opt-out, not of SQL in general.
- **In part 4, the two history rows.** `ok` is the whole of what decides
  whether the file runs again. No other column is consulted.
- **In `run.sh` run 3, whether `tc.job` holds a row called `second`.** It
  should not. If it does, the file was not passed over, and that is a more
  interesting finding than anything in this directory.
- **In `run.sh` runs 4 and 5, `history.sql` query 4 against query 3.** Query 3
  is what the record says about the installed function: a checksum. Query 4 is
  the body the database actually holds. Only the comment inside the body ties
  one to the other.

## What it cannot show

- **`contracts.py` is not the product.** No parse, no catalogue read, no
  generated statement, no `psql`, no transaction. Six rules and a dictionary
  standing in for a table. What it tests is how the rules compose, which is
  the part a reviewer gets wrong; a rule transcribed wrongly would make its
  whole part wrong at once, which is what the assertions are for.
- **The failure in part 3 is a modelled failure.** `SET NOT NULL` on a column
  holding nulls is refused by PostgreSQL, and nothing here asked PostgreSQL.
  Which statement a real run stops at, and what it prints, is `run.sh`'s to
  answer and `run.sh` has not been run.
- **No `SGE-E305` message text is shown**, only the code the unit test asserts
  the error starts with. The rest of that message is in the locale file and is
  not reprinted here.
- **The `P` contract is modelled and not exercised.** `dir/P1_0__fn.sql` is
  never edited by `run.sh`; the code path is the same one the `V` edit takes,
  as the cited arm shows, and no example in this book edits a `P` file.
- **`--version_transaction` is never passed.** The opt-out demonstrated is the
  first-line one. That a run can override a file is in the help and is not
  tried here, and the interaction - a file saying `false` under a run saying
  `single` - is read off neither source.
- **Nothing measures the practice.** How often a half-applied script is met in
  the field, and what the guards save when it is, is counted nowhere in the
  sources. The practice is **asserted** by the author, twice, and exercised by
  no test in the tool.

## Source

The three contracts are `sge/man/en.h2m` §1: `P` pre-deploy SQL run once, `V`
versioned SQL run once, `R` re-runnable SQL run again whenever its file
changes, `S` compared with the database and the difference applied - with the
sentence that a `P` or `V` script fails the migration when its file changed
after it ran, and that `--checksum=no` turns that check off. **Shipped**, and
chapter 2.03 with `ex/p2/02-checksum/` and `ex/p2/03-twice/` establishes each
one on its own.

The decision itself is `deploy` in `sge/src/dbm_log.rs`: the checksum compare,
the `V`-or-`P` arm, `cfg.get_bool("checksum", false)` and the `SGE-E305` error;
the deployed set is the select above it, with `and ok` in its where clause.
`find_single_transaction` in the same file reads the first line up to the first
SQL line, and its one caller applies it only for a `V` file. An `S` file goes
through `deploy_all_schemas` in `sge/src/lib.rs`, which applies the version's
schema files with no history gate - the reading `ex/p2/04-contract-two-edits/`
cites for the same claim. All **shipped**.

Both unit tests are in `sge/src/dbm_log.rs` and need no database:
`a_changed_version_script_is_refused_only_with_checksum_on` asserts all three
outcomes of an edited `V` file, and
`the_single_transaction_comment_is_read_from_the_head_of_a_script` asserts the
opt-out reader over six bodies and a missing file. `cargo test` runs them on
every push (`sge/.github/workflows/coverage.yml`): **tested**.
`contract_cases.rs` here is a verbatim copy of both, with the `scratch` helper
they call.

The two transaction options and their values - `--schema_transaction` with
`file`, `table` and `retry`, `--version_transaction` with `single` and
`statement` - are `sge/src/i18n/en_clc.yaml`. **Shipped.** The article writes
the second as `--version_transaction=no`, which is not one of its values: a
stale spelling, like the binary's old name throughout that series.

The practice is the author's, stated twice: `cap/p4old/02` - that a failed
script re-runs from the beginning of the file and may stop earlier than it did
before, so use SQL that is safe to run twice and add `IF NOT EXISTS` - and
`cap/p4old/03`, which asks for SQL in a form that is safe to re-run in the same
breath as marking a function body with its version and ticket number.
**Asserted**: no test in the tool exercises it. That `ADD COLUMN IF NOT EXISTS`
exists while no `IF EXISTS` form of `ALTER COLUMN` does is the PostgreSQL
`ALTER TABLE` documentation - **external** - and the article states it too.

That an `S` file edited without changing its number leaves nothing to go back
to is the author's marginal note in `cap/p4old/03`. **Asserted**, by one
sentence, and `edits/S1_0__schema.yaml` is written to be exactly that case.
