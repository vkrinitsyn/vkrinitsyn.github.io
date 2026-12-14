# 15-test-level - the check that detects a mismatch and refuses nothing

**Class: Illustrative** - **not run for the book, so no output of any kind is
shown below.** This directory's own scenario - a test that fails because the
*database* is one column short, read together with the stamp that was written
anyway - is in **no test anywhere**. The halves are tested separately and are
cited that way, all by `yt-cluster-lite/tests/topology/92e_rppd_test.sh`, seven
assertion groups run on a real cluster in the nightly's Python group
(`PY_SCRIPTS` in `topology/run_a.sh`): T1, the test ran on deploy at its level
with no error and its own output; T2, the body did not run and what the test
wrote was rolled back; T3, the stamp; T4, a test returning 5 failed with
`RPPD-E149` and that value in its row; T5, a commit then ran the body as a call,
its log row with `test_level` NULL; T6, a cron test, and a stamped function not
tested again on a restart; T7, `required_version` one character wide and NULL
unless set. **What no test joins is the join** - T3 stamps a test that *passed*
and T4 fails a function that is never stamped, so "failed, and stamped anyway"
is asserted nowhere, and nothing in either repository fails a test on a schema
mismatch at all. That is this chapter's claim and the reason the class is
Illustrative rather than Verified. The authoring machine has no PostgreSQL, no
container runtime and no cluster.
**Requires:** a lab with rppd's tables installed and the service running, at
least one node elected rppd master (a deploy's test runs on the master and
nowhere else), a build with the CPython runtime, `psql` reaching every node, the
privilege to write `rppd_function` and to create and `ALTER` two small tables,
`serve_rppd` on if these are cluster nodes, and `NODES`, `YX_DB`, `FN_ID` and
`LEVEL` in the environment. `test-level.sh expand` runs one `ALTER TABLE`; the
rest writes only this directory's own rows.

**Chapter:** 2.15, *Server functions and schema version requirements*
**Supports:** the section *`test(level)` runs on a deploy, and it refuses
nothing* - its two properties, that the check can see the schema and that it
refuses nothing - and the third step of *The check is a process requirement, and
what it takes to meet one*, that the stamp is the signal to read because nobody
else reads the result.

## What it shows

**One check does fire on a deploy, and it is the only one.** A function's code
may define `def test(level: int = 0) -> int`; with `test_level` set and
`test_timestamp` NULL - a new row, or one deployed with the timestamp nulled, as
the documented one-line statement does - rppd runs the code's **definitions**
only, never its body, then `test(level)`, on the master. Zero returned is
passed, anything else failed, and each run is a `rppd_function_log` row with
`test_level` set. **Shipped**, and **tested** by T1 of the public check.

**It can see the schema, which is the whole reason it is in this chapter.** A
test is handed `DB` and no event - no `TRIG`, keys or `VALUE` - and what it
leaves open in `DB` is rolled back (**shipped**, `rppd/README.md`, *Test a
function*). So a test that selects the columns its body will select fails on a
database that does not have them, without writing anything.
`fn_missing_column.py` is that test beside the body it is a proxy for: `WANTED`
is a literal tuple, so the check's definition pass can read it (literal
constants assigned to plain names, as `ast.literal_eval` reads them), and the
body at the bottom selects exactly the same two columns. `deploy.sql` creates
`tl_t` with `ref_code` and without `settled_at` on purpose: the expand step of
expand / deploy code / contract, with the expand not yet rolled.

**And then it refuses nothing.** For a deploy-triggered run rppd writes
`test_timestamp` after updating the log row, with no reference to the outcome;
the function stays loaded, and the next event runs its body. **Shipped**, read
from `rppd/rppd/src/rd_test.rs`: the stamp's UPDATE is issued when
`by == TestBy::Deploy` and the column exists, and the `outcome` is only logged
afterwards. Step 5 of `deploy.sql` is the commit that proves it from the
outside, and `test-level.sh event` is the same thing with the waits built in.

**So the deploy's own exit code is the only refusal there can be.** The three
schema-requirement columns are set on the same row by `deploy.sql` - and are
read back in step 3 beside the stamp, to make the point that nothing read them.
`error` is still NULL. The chapter's third step is therefore: set `test_level`
and null `test_timestamp` in the UPDATE that deploys the code, then **read the
function's last log row before treating the deploy as done**. The documented
statement already has that form; what it lacks is anybody reading the result.

**Two details of the stamp that a deploy has to know.** Both **shipped**,
`rd_test.rs`:

- **The stamp is of the code that ran.** The UPDATE carries `and code = $2`, so
  a deploy that landed while the test was running leaves the row still due, and
  the next load tests the new code. A deploy that reads the stamp and not the
  checksum can therefore read a stamp belonging to an earlier body.
- **It does not wait for the row.** `for update skip locked` - a writer may hold
  the row for minutes and rppd has one connection. A stamp that did not land is
  read back as still due by the next reload, and the test runs again.

**A failing test is a numbered row, not an exception by default.**
`fn_missing_column.py` returns the count of missing columns, so the log row's
`error_msg` reads `RPPD-E149 test(level) returned 1, not 0` (**shipped**,
`rppd/rppd/locales/en.yml`, `py.test_code`; **tested** by T4 with the value 5). The
raising form - `select ref_code, settled_at from <table> limit 0` straight out -
is in the docstring, because that is the chapter's version of it and its failure
is the exception's text and traceback. Either form writes nothing.

**On a cluster, only one node has tested.** A deploy's test runs on the master.
Where `rppd_function` is a plain local table - as both public cluster checks say
in their own comments - each node has its own copy of the row and its own
`test_timestamp`, so a node that has never been the master has never tested and
will test on deploy the moment it becomes one. T6 of the public check carries
that case explicitly: its second branch is "the leader moved: its own row was
never stamped, so it tested once on deploy". `test-level.sh master` prints which
node that is, because every other step depends on it.

**And the deploy is not seen at once.** In a YT Cluster rppd has no
`rppd_event` trigger, so a deploy is picked up when rppd starts or at its next
whole-table reload a minute later - **tested**, in the header of the public
check. Standalone, the extension's trigger marks the table and the monitor
reloads it within seconds. Every wait in `test-level.sh` is that fact.

## How to run it

```sh
export NODES="n1 n2 n3" YX_DB=app FN_ID=1521 LEVEL=1

sh test-level.sh master     # which node runs a deploy's test
sh test-level.sh deploy     # steps 0 to 4: the table short, the deploy,
                            # the failing row, the stamp, nothing written
sh test-level.sh event       # step 5: the body, on the same database
sh test-level.sh expand      # add the column, re-arm, read it pass
```

`deploy.sql` runs on its own on the master, which is the half worth doing first:

```sh
psql -X -h "$MASTER" -d app -v ON_ERROR_STOP=1 \
     -v fn_id=1521 -v tbl=public.tl_t -v level=1 \
     -c "\set code \`cat fn_missing_column.py\`" -f deploy.sql
```

Read it with its waits taken seriously rather than piping it: steps 2 to 5 only
mean anything after a load. Its last four lines are the cleanup, commented out
on purpose.

## What to look for when it is run

- **`RPPD-E149 test(level) returned 1, not 0` in the log row, and the stamp set
  on the same function.** That pair is the whole directory. One says the schema
  is wrong, the other says rppd has finished thinking about it.
- **`error` still NULL after the failure.** The column the enforcement contract
  names as the place a reason goes is untouched, because the only thing that
  writes it is the runtime gate - `ex/p2/15-held-back/`.
- **Zero rows matching `test wrote` in `tl_sink`.** What a test leaves open in
  `DB` is rolled back, so the insert the test made is gone. T2 of the public
  check asserts the same thing.
- **`took_ms` of `-1` if you read the row too early.** It is -1 while the run is
  going and is replaced by the real time afterwards. A reader that treats -1 as
  a duration has read a row mid-flight.
- **The log rows for the test and for the call side by side.** A test's row has
  `test_level` set; a call's has it NULL. That is the only thing separating them,
  and it is T5's assertion.
- **The three declaration columns in step 3.** Unchanged, unread, and beside a
  test that just reported the exact mismatch they describe.
- **A node that is not the master, after all of it.** Its `test_timestamp` is
  still NULL and its log has no test row. Nothing is wrong; the test has simply
  never run there.
- **`expand` passing where `deploy` failed, with nothing but an `ALTER` and a
  nulled timestamp between them.** That is the one lever a deploy has, and the
  measure of how much of a gate it is.

## What it cannot show

- **A refusal on a schema mismatch.** There is none in the product. The chapter
  says so in its first paragraph and this directory is the demonstration, not an
  exception to it.
- **A test failing a deploy.** Nothing fails a deploy. The UPDATE has already
  committed by the time the test runs, and the test's outcome reaches only the
  log row.
- **Anything about the body being schema-adaptive.** Whether a server
  function's body is expected to cope with both schemas is listed in the
  chapter as a question for the author. `fn_missing_column.py`'s body is not
  adaptive, deliberately: an adaptive body would hide the thing being shown.
- **A function already loaded when a roll changes its table.** The deploy order
  here is code-then-schema within one directory; whether a loaded function is
  meant to be held when a roll moves under it is another of the chapter's open
  questions.
- **The sandbox runtime.** `fn_missing_column.py` is CPython's: it uses only
  `DB`, `TABLE`, `PK` and `os.environ`, which both runtimes are documented to
  hand a function, but nothing here was run on either and the `RPPD_RUNTIME`
  line in its output is there to be read rather than relied on.
- **A cron-driven test.** A `rppd_cron` row with `test_level` set runs the test
  on its schedule instead of the UPDATE that fires the function, and T6 of the
  public check asserts it. Nothing here uses one: the deploy path is this
  chapter's.
- **A measurement.** No timing, no duration, no row count of anything but rows
  this directory inserted.

## Source

`rppd/README.md`, *Test a function: `test(level)`* - what runs on a check and
what does not (the definitions only: top-level imports, defs, classes, and
literal constants assigned to plain names as `ast.literal_eval` reads them),
what the test is given and that what it leaves open in `DB` is rolled back, what
passed and failed mean, that an import under a top-level `if` or `try` is not
made, the four columns' table, one test at a time per rppd on a context of its
own, the 60-second slow notice, and the one-line deploy statement with
`test_level = 1, test_timestamp = null`. *Usage* for the deploy itself.

`rppd/rppd/src/rd_test.rs`, read entire: the module comment for when a test runs
and that rppd writes `test_timestamp` once it ran; `INSERT_TEST` and
`UPDATE_TEST` for the log row with `took_ms` -1 and then its time, output and
error; `STAMP_TEST` for the stamp carrying `and code = $2` and
`for update skip locked`; `TEST_STILL_DUE` for a reload that read the row before
a stamp landing after it; and `test_run`, where the stamp is issued on
`TestBy::Deploy` before the outcome is logged and with no reference to it.
`rppd/rppd/src/rd_fn.rs` for `test_due` - a level set and `test_timestamp` NULL -
and for both test columns being optional together, "or no test", since a level
without a timestamp would be stamped nowhere and tested at every start.
`rppd/rppd/locales/en.yml` for `py.test_code`, `RPPD-E149`.

`rppd/rppd/rppd.yaml` for `test_level` and `test_timestamp`'s own descriptions,
and for the three schema-requirement columns `deploy.sql` sets beside them.

`yt-cluster-lite/tests/topology/92e_rppd_test.sh` - the public check, cited above
assertion by assertion, including its header on rppd having no `rppd_event`
trigger in a YT Cluster so a deploy is a restart or that minute, its comment
that `rppd_function` is a local table there read by the master the restart
elects, and T6's two branches on the stamp being the node's that tested.
`yt-cluster-lite/tests/topology/run_a.sh` for `PY_SCRIPTS`, the group that runs it.
`92_rppd.sh` for the dispatch path a cluster commit uses and for the same
statement about the table being local.

Chapter 2.15 for the argument, chapter 2.12 for expand / deploy code / contract
at full length, and Part 4 chapter 04 for where the test discipline belongs.
`ex/p2/15-declare/` for the declaration this test reports on without reading,
`ex/p2/15-version-check/` for the deploy that would read both, and
`ex/p2/15-held-back/` for the one thing on this table that does hold a row back.
