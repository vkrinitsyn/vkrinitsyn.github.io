# 06-single-transaction - the one opt-out, and what it costs

**Class: Simulated** - `scan.py` is a self-contained program, no database, run
on the authoring machine, and the output below is its real output. It is a port
of one function of sge, so parts 2 to 6 are evidence about the shape of the
rule and never about sge's code. Part 1 is the port checking itself against ten
answers two tests of sge assert, which `cargo test` runs in its CI; those
answers are quoted from the test file. Everything in `each/`, with `run.sh` and
`reset.sql`, needs a PostgreSQL and was **not run**: no output is shown for any
of it, and the last of this chapter's examples can be verified against nothing,
since no test asserts what a half-applied file leaves behind.
**Requires:** Python 3 for `scan.py` - nothing else, no arguments, and it reads
only the files in `each/` beside it. `run.sh` needs `psql`, the `sge` binary, a
database it may create a schema called `tx` in, and the four connection lines
of `sge.cfg`. No cluster, no container runtime.

**Chapter:** 2.06, *Table templates and custom SQL in a schema*
**Supports:** the section *One transaction per file, and what it costs to give
it up* - all of it: the per-file transaction as the default, the two ways a V
file may opt out and the **derived** precedence between them, the three
spellings that fail silently, the marker on line two and the **derived** marker
after a statement, the scanner answering for files the executor never asks
about, and the one written account of what a re-run costs.

## What it shows

**The default is what makes the hatch safe.** Every script file runs with
psql's `--single-transaction`, so a script that fails part way leaves nothing
behind, and the failure is written to the file's history row with psql's own
message in `msg` and `ok` false. **Shipped**, `sge/src/dbm_log.rs`.

**Exactly one kind of file may opt out, in two ways, and one of them wins.**

| the opt-out | how it is read |
|---|---|
| the key `version_transaction` | shipped values `single` and `statement`; compared for **equality** with `single`, so anything else gives the transaction up |
| the comment marker `--single-transaction=false` | read from the file by the scanner |

When the key is set it decides and the marker is not read at all - `Some(t)`
never reaches the scanner. That precedence is **derived** and in no document,
and it has a consequence the documents do not prepare a reader for: a typo in
the key is an opt-out, because any value that is not `single` is treated as
`statement`.

`P`, `S`, `R` and `A` files always get the transaction, whatever they say. The
scanner itself is not restricted: the repository's own `P` fixture carries the
marker, and a unit test asserts the scanner's answer for it (part 1). What
narrows the opt-out is the executor's `if self.source_type == 'V'`, quoted in
part 5. **Shipped**.

**The marker is not where any document puts it.** The article and the
command-line help both say the file's first line; the loop reads any comment
line, and the shipped example `sge/examples/simple/V1_1__sample_ddl.sql` puts
it on line **2**. More than that: a line of SQL abandons that *line* and not
the file, so a marker in a comment *after* the first statement is still
honoured - against the code's own documentation comment, the nearest thing to a
specification for it. **Derived**, and nothing tests the case it covers.

**Three findings in part 3 and part 4 go past what the chapter claims**, and
each is read off the loop rather than guessed:

- **A comment line that merely talks about the marker is a marker.** A script
  cannot document its own transaction behaviour, because the documentation is
  read as the setting. **Derived**; it is why `each/V1_3__spelling-space.sql`
  spells the literal on line 1 and nowhere else.
- **A comment line shorter than 26 characters is never scanned at all.** The
  loop tests `i + 21 + 4 > l.len()` before anything else, so a line is read at
  a position only while 25 of its characters are still to come. That is why
  line 1 of the shipped example - the six characters `--test` - costs nothing.
  **Derived**.
- **There are three silent routes to "keep the transaction"**: the line not
  scanned, the value not fitting in the line, and the value not matching
  `false`. All three are indistinguishable from not having written a marker.
  **Derived**.

**And the cost, which is the part no repository source states.** When a script
fails and is run again it starts at the file's first line, and it may break
*earlier* than the time before, because what ran before the failure stayed
committed. That a failed script runs again is **tested**; what it costs is
written down only in the author's article - whose own example of how to be
re-runnable has the clause backwards, adding `IF NOT EXISTS` to a drop where
PostgreSQL's clause is `IF EXISTS`. `each/V1_5__half.sql` and
`each/V1_6__half-no-tx.sql` are the same three statements with and without the
marker, which is that experiment in two files.

## `scan.py`, as run

```
======================================================================
PART 1 - the answers sge's own tests assert, through the port
======================================================================

  seven cases from
  the_single_transaction_comment_is_read_from_the_head_of_a_script

   ok   end.sql              no transaction
   ok   mid.sql              no transaction
        only the five characters after = are compared
   ok   short.sql            --single-transaction
        =no is not =false, so the transaction is KEPT
   ok   sql.sql              --single-transaction
   ok   binary.sql           --single-transaction
        a line that is not UTF-8 ends the scan
   ok   none.sql             --single-transaction
   ok   missing.sql          --single-transaction
        a file that cannot be opened

  three repository fixtures from v_test
  (sge/tests/test_scen/case1/, bytes transcribed)

   ok   P1_1__data.sql       no transaction
        a P file carries the marker - the SCANNER is not restricted to V
   ok   V1_1__sample_ddl.sql no transaction
        the marker is on line TWO, not line one
   ok   R1_1__data.sql       --single-transaction
        two markers disagree: the FIRST one found decides

  10 of 10 answers agree with what CI asserts.

======================================================================
PART 2 - every spelling tried, and the five that quietly do nothing
======================================================================

  Each written as the whole of a comment line, on its own line, with
  a statement under it. The match is on the 21 characters
  `--single-transaction=` followed by exactly the five characters
  `false`; everything else means true.

  written                          effect
  ----------------------------------------------------------------
  --single-transaction=false       no transaction
                                     the transaction is given up
  -- single-transaction=false      --single-transaction
                                     no match: the space breaks the literal
  --single-transaction=FALSE       --single-transaction
                                     no match on the value
  --single-transaction=no          --single-transaction
                                     no match on the value
  --single-transaction=off         --single-transaction
                                     no match on the value
  --single-transaction=0           --single-transaction
                                     no match on the value
  --single-transaction=falsely     no transaction
                                     MATCH: the first five are 'false'

  `=no` is the one of these with a test behind it, pinning it to
  true - so the behaviour is TESTED while documented nowhere. And
  the author's own article recommends `--version_transaction=no`,
  which works only because that KEY is compared for equality with
  `single` rather than for inequality with `false`.

======================================================================
PART 3 - where in the file the marker may be, which is not what is written
======================================================================

  line 1                             no transaction
  line 2, line 1 a short comment     no transaction
  line 2, line 1 a long comment      no transaction
  line 4, AFTER a statement          no transaction
  line 40, after many statements     no transaction
  in the middle of a line of SQL     --single-transaction
  no marker anywhere                 --single-transaction
  a comment MENTIONING the marker    no transaction

  The code's own documentation comment says the marker is 'read up
  to the first SQL line', and the command-line help and the article
  both say the FIRST line of the file. The loop says otherwise: a
  line of SQL abandons that LINE and not the file, so the scan runs
  to the end or to the first marker, whichever comes first. The
  shipped example sge/examples/simple/V1_1__sample_ddl.sql puts the
  marker on line 2, so even the documented position is not the one
  in use. All of that is DERIVED from the loop, and nothing tests
  the case it covers.

  One case is the exception that proves the rule: a marker on the
  same line as a statement is NOT read, because the line is
  abandoned at its first alphabetic character, which comes first. It
  has to be a comment line of its own.

  And the last case is the trap that follows from all of the above:
  a comment line that merely TALKS about the marker is a marker. A
  script cannot document its own transaction behaviour, because the
  documentation is read as the setting. The only safe place to
  write about it is outside the file - which is why V1_3 of this
  directory spells the literal on line 1 and nowhere else.

======================================================================
PART 4 - and the line that is too short to be scanned at all
======================================================================

  Before anything else, each character's position i is tested:
    if i + 21 + 4 > l.len() { break }
  21 is the length of `--single-transaction=`, so a line is read at
  position i only while 25 of its characters are still to come. A
  comment line too short for that is passed over whole, in silence.

  the only comment line in the file length  effect
  ------------------------------------------------------------------
  --test                           6       --single-transaction
  -- short                         8       --single-transaction
  --single-transaction=fals        25      --single-transaction
  --single-transaction=false       26      no transaction
    --single-transaction=false     28      no transaction
  -- --single-transaction=false    29      no transaction

  `--single-transaction=false` on its own is 26 characters and it
  works, because the match is tried at position 1 where 25
  characters are still to come - the `+ 4` rather than `+ 5` in that
  test is exactly the slack that allows it. The repository's own P
  fixture is that line and nothing else.

  Cut one character off that line and it stops being scanned at
  all, so a truncated marker on a bare line is not a marker with a
  bad value - it is a line the scanner never looks at. Where the
  line is long enough to be scanned but the value is cut short or
  merely different, the two arms of the comparison answer:

  -- --single-transaction=fal      27      --single-transaction
  -- --single-transaction=falsx    29      --single-transaction

    if x <= l.len() { Some(cm != "false") } else { Some(true) }

  Three routes to the same answer - the line not scanned, the value
  not fitting, the value not matching - and all three are silent.

  Leading spaces, by contrast, are harmless: the search is absolute
  while the test is relative, so the spaces lengthen the line as
  much as they move the dashes. Those are the shapes a reader
  is likely to guess wrong, and nothing in any document or message
  mentions the rule at all.

  It is also why line 1 of the shipped example
  sge/examples/simple/V1_1__sample_ddl.sql - the six characters
  `--test` - costs nothing: it is too short to be read, so the
  marker on line 2 is still the first one found.

======================================================================
PART 5 - what the opt-out costs, which no repository source states
======================================================================

  The scanner answers for any file. The EXECUTOR reads that answer
  for a V file only:

    let single_transaction = if self.source_type == 'V' {
        match cfg.get_opt("version_transaction") {
            Some(t) => t.as_str() == "single",
            None => find_single_transaction(self.source.as_str()),
        }
    } else {
        true
    };

  (sge/src/dbm_log.rs, quoted.) Three readings follow from those
  nine lines, and the first two are in no document:

    1  WHEN THE KEY IS SET IT DECIDES and the marker is not read -
       `Some(t)` never reaches the scanner. Any value other than
       `single` gives up the transaction, so a typo in the key is
       an opt-out. DERIVED.
    2  P, S, R and A files always get the transaction, whatever
       their marker says. The P fixture of part 1 proves the
       scanner answers for one; the executor never asks. SHIPPED.
    3  A failed script runs again from its FIRST line, and it may
       break earlier than the time before, because what ran before
       the failure stayed committed. So a script that gives up its
       transaction has to be re-runnable. That a failed script runs
       again is TESTED; the cost is stated only in the author's
       article, and that article's own example of how to be
       re-runnable has the clause backwards - it adds IF NOT EXISTS
       to a DROP, where PostgreSQL's clause is IF EXISTS.

======================================================================
PART 6 - this directory's own files, scanned
======================================================================

  P1_0__marker-ignored.sql       no transaction
  V1_0__marker.sql               no transaction
  V1_1__line2.sql                no transaction
  V1_2__after-statement.sql      no transaction
  V1_3__spelling-space.sql       --single-transaction
  V1_4__spelling-value.sql       --single-transaction
  V1_5__half.sql                 --single-transaction
  V1_6__half-no-tx.sql           no transaction

  A P file's answer is printed because the scanner gives one.
  The executor ignores it: only a V file's is read. That is the
  narrowing, and it is in the executor rather than the scanner.

all assertions passed
```

## How to run it

```sh
python3 scan.py                    # needs nothing; reads each/ beside it

# the two tests part 1's answers come from, which need only sge
cd sge && cargo test v_test the_single_transaction_comment

# the live half, which was not run for the book
$EDITOR sge.cfg                    # the four connection lines
psql -f reset.sql                  # from a known state, every time
sh run.sh                          # eleven passes; three fail on purpose
psql -f reset.sql                  # and back
```

`run.sh` stages one file at a time into `./one`, because a V file is recorded
once and this directory's whole subject is what a *second* attempt at the same
file does. `reset.sql` drops the schema and the directory's own history rows,
leaving the `baseline` row alone.

## What to look for

- **After `V1_5__half.sql`: no row 20 at all.** Three statements, the second a
  duplicate key, and the transaction took the first one back out. The history
  row should carry psql's own message and `ok` false. That is the default doing
  its whole job.
- **After `V1_6__half-no-tx.sql`: row 30, committed.** Same three statements,
  one marker, and the first one stayed. That single row is the cost of the
  opt-out, and it is the reason the rule beside the marker is right.
- **The second attempt at `V1_6__half-no-tx.sql`, which is the finding.** It
  should fail on its *first* statement, not its second, because row 30 is
  already there. A reader who expects a re-run to resume where it stopped has
  the model exactly backwards.
- **After `V1_3__spelling-space.sql` and `V1_4__spelling-value.sql`: rows 14
  and 15 present, and nothing anywhere saying the marker was not understood.**
  Those two files asked to give up the transaction and did not, in silence. If
  either run reports anything about its marker, this directory is wrong and the
  chapter's table with it - say so.
- **After `V1_2__after-statement.sql`: rows 12 and 13 with no transaction.**
  That is the derived reading of the loop against the real executor. If the
  file runs inside a transaction instead, the code's own documentation comment
  is right and the chapter's paragraph is wrong.
- **The `P` file's pass.** Its marker says `false` and the executor never asks,
  so its failure should take its first insert with it. A row 1 surviving would
  mean the narrowing is not where part 5 reads it.
- **The last pass, with `--version_transaction=single`.** The marker in
  `V1_0__marker.sql` should not be read at all. Try `=statement`, and then try
  a misspelling such as `=signle`: both of the latter should give the
  transaction up, which is the precedence finding in one command.

## What it cannot show

- **`scan.py` does not call the product.** There is no psql, no subprocess and
  no history row in it. Part 1 is the only part with an authority behind it,
  and that authority is sge's test file rather than this program: if part 1
  printed `BAD` on any line, the port would be wrong and parts 2 to 6
  worthless. It was run on 2026-12-01 against sge 2.6.0.
- **The port is not faithful on non-ASCII lines.** `find_single_transaction`
  mixes a character index from `chars().enumerate()` with byte lengths from
  `l.len()` and byte slices from `l.find(..)` (**shipped**,
  `sge/src/dbm_log.rs`); this model indexes by character throughout. The two
  agree on any ASCII line, which is every line of both tests and of every file
  in `each/`. What a comment line with multibyte characters does to the length
  test is **derived** from reading those lines and is not settled here.
- **Nothing about the failure halves was run, and nothing could be.** No test
  in either repository asserts what a half-applied file leaves behind - the
  chapter says so, and this is the example that confirms it by having nothing
  to cite. `each/V1_5__half.sql` and `each/V1_6__half-no-tx.sql` show no output
  because there is none to show.
- **The history row is written on the tool's connection, which this directory
  cannot demonstrate.** The script runs on psql's own connection and the row
  describing its outcome is written after the subprocess exits (**shipped**,
  `sge/src/dbm_log.rs`), so nothing in the script's transaction can see or
  affect that row. Reading `sge_history` after a failed pass shows the row; it
  does not show that the script could not have seen it.
- **It says nothing about the declarative switch.** `transaction:` on a table
  is a different mechanism - the library parses it without acting on it and sge
  acts on it by committing after each changed table - and it belongs with the
  lock levels in the chapter the part's outline records as unowned. The one
  connection is that an index declared `concurrently: true` always fails inside
  the library's migration, which runs in a transaction, so a V file with the
  marker is the only place it can run. **Derived**, and not exercised here.
- **No cluster, and the per-node roll is not this.** The same `psql` runs on
  every node in chapter 13, and nothing in this directory is more than one
  node.

## Source

`sge/src/dbm_log.rs` for the whole of it: `find_single_transaction`, the
function parts 1 to 4 port, with its doc comment that part 3 contradicts; the
executor's nine lines quoted in part 5, with the `if self.source_type == 'V'`
narrowing and the `t.as_str() == "single"` comparison; the
`psql -X -v ON_ERROR_STOP=1 -f` invocation and the `-1` it adds; and the two
tests part 1's answers are copied from -
`the_single_transaction_comment_is_read_from_the_head_of_a_script`, seven cases
on files it writes itself, and `v_test`, three cases on repository fixtures.
`sge/tests/test_scen/case1/P1_1__data.sql`, `V1_1__sample_ddl.sql` and
`R1_1__data.sql` are those fixtures, whose bytes part 1 transcribes.
`sge/.github/workflows/e2e.yml` and `coverage.yml` for `cargo test` running
both tests in CI, which is what makes part 1's answers quotable: `e2e.yml` runs
`cargo test --no-fail-fast` before its own checks, and its run `46928947673` of
2026-12-02 passed. None of that run's 51 end-to-end assertions touches a
transaction boundary, which is why this directory stays **Simulated**.
`sge/examples/simple/V1_1__sample_ddl.sql` for the marker on line 2 in a
shipped example. `sge/src/i18n/en_clc.yaml` for the `version_transaction` help,
which states the first line of the file and the two values.
`cap/p4old/02-pre-and-post-scripts-and-versioning.md` for the author's own
article: the two ways to give up the transaction, the recommendation of
`--version_transaction=no`, and the one written account of what a re-run costs,
with the `IF NOT EXISTS` slip. PostgreSQL's documentation for `IF EXISTS` on a
drop, where that advice is corrected, and for `CREATE INDEX CONCURRENTLY`
inside a transaction. Chapter 2.06 for the argument; `ex/p2/06-comment-cut/`
for the other, unrelated, `--` rule - a value's, not a line's - and
`ex/p2/03-s-every-pass/` for why each pass here is staged alone.
