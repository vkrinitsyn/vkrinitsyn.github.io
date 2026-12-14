# 17-writer-oracle - the oracle shown failing, not only passing

**Class: Simulated** - the program run here is self-contained, has no database,
no cluster and no socket, and **it was run for this book: both outputs below are
its real output**, pasted as they came back. One departure from the usual
Simulated case has to be stated, because it cuts both ways: the program is not a
model of the oracle, it is the migration suite's own `verify.py`, copied byte for
byte - `sha256
bdaf64cddce3b5ec20303460ed43c865957e01222c7f4f5468ff4b6be7bd35f5`, the same for
`yt-cluster-lite/tests/migrate/verify.py` and for the copy here. What that buys is
that the judgement shown is the product's judgement and not an imitation of it.
What it does **not** buy is any evidence about a migration: the rows and the logs
below were written by hand for this directory, no cluster produced them, and the
class stays **Simulated** because every line of output here came off the
authoring machine.
**Requires:** `python3` 3.6 or later and these files. Nothing else - no
PostgreSQL, no LXD, no network - and it is deterministic. The suite that
*produces* real inputs needs a host with LXD and a `.deb`, and was not run here.

**Chapter:** 2.17, *Verified, and not built*
**Supports:** the sections *The migration in: 145 checks, 31 minutes, on the real
package* and *The writers' own logs are the oracle, and a copy has to catch up* -
that the expected answer comes from the client rather than from the system under
test, that the judgement names three distinct failures rather than one, and that
this is an oracle in the sense testing uses the word.

## What it shows

An oracle is only worth the name if it fails when it should. The suite's own
runs show it passing - 145 checks, 0 failed, 23 runs from 2026-11-14 onward,
green in every one. Green tells a reader nothing about whether the judge can
see. So this directory feeds the same judge a set of rows and logs with **one
lost row, one phantom row and one foreign row injected on purpose**, plus a
fifth node's rows that no writer accounts for, and shows it naming each one.

Four writers, twelve writes each, and the four faults placed one per writer so
that each failing line is unambiguous:

| writer | its log says | the rows hold | the fault |
|---|---|---|---|
| `1111...` | 11 `OK`, 1 `UNK` (seq 11) | all 12, seq 11 among them | none - the clean case, with the fourth outcome demonstrated |
| `2222...` | 12 `OK` | 11: seq 7 missing | **lost** - told it committed, not there |
| `3333...` | 10 `OK`, 1 `ERR` (seq 5), 1 `NOC` (seq 9) | 11: seq 5 present, seq 9 absent | **phantom** - told it did not commit, there anyway |
| `4444...` | 12 `OK` | 13: a seq 99 nobody sent | **foreign** - a sequence number no writer sent |
| `5555...` | no writer at all | 2 rows | **foreign** - rows of an origin no writer has |

The three names are the suite's own, from `verify.py`'s docstring: **lost**,
**phantom**, **foreign**. **Shipped**, `yt-cluster-lite/tests/migrate/verify.py`
lines 9 to 12.

### The point a digest would miss

`rows.txt` is *one node's* rows, and `50_compare.sh` establishes before calling
`verify.py` that every node holds the same ones - count and an md5 over every
row's values, for `mig_seq`, `mig_hot` and `mig_local` in turn. So in this
fixture the cross-node comparison is **green by construction**: all four nodes
agree, exactly, about every row. Every one of the four faults survives that
agreement untouched, because none of them is a disagreement between nodes. They
are disagreements between the cluster and the client.

That is the whole argument for having an oracle at all, and it is the sentence
to take away: **a cluster that has lost a write can be perfectly consistent
about having lost it.**

## The real output, on the faulted fixture

```text
  ....  11111111: sent 12, OK 11, ERR+NOC 0, UNK 1; 12 rows on every node (1 of the UNK)
  OK    11111111: every OK row is on every node
  OK    11111111: no refused row is anywhere
  OK    11111111: no row its writer did not send
  OK    11111111: its writer committed rows
  ....  22222222: sent 12, OK 12, ERR+NOC 0, UNK 0; 11 rows on every node (0 of the UNK)
  FAIL  22222222: every OK row is on every node - 1 missing: 7
  OK    22222222: no refused row is anywhere
  OK    22222222: no row its writer did not send
  OK    22222222: its writer committed rows
  ....  33333333: sent 12, OK 10, ERR+NOC 2, UNK 0; 11 rows on every node (0 of the UNK)
  OK    33333333: every OK row is on every node
  FAIL  33333333: no refused row is anywhere - 1 present: 5
  OK    33333333: no row its writer did not send
  OK    33333333: its writer committed rows
  ....  44444444: sent 12, OK 12, ERR+NOC 0, UNK 0; 13 rows on every node (0 of the UNK)
  OK    44444444: every OK row is on every node
  OK    44444444: no refused row is anywhere
  FAIL  44444444: no row its writer did not send - 99
  OK    44444444: its writer committed rows
  FAIL  no row of a node without a writer: ['55555555-5555-4555-8555-555555555555']
```

`verify.py` exited **4** - its exit code is the number of checks that failed,
and `50_compare.sh` counts the `OK` and `FAIL` lines into the suite's totals
rather than reading the code.

## The real output, on the same logs and correct rows

```text
  ....  11111111: sent 12, OK 11, ERR+NOC 0, UNK 1; 12 rows on every node (1 of the UNK)
  OK    11111111: every OK row is on every node
  OK    11111111: no refused row is anywhere
  OK    11111111: no row its writer did not send
  OK    11111111: its writer committed rows
  ....  22222222: sent 12, OK 12, ERR+NOC 0, UNK 0; 12 rows on every node (0 of the UNK)
  OK    22222222: every OK row is on every node
  OK    22222222: no refused row is anywhere
  OK    22222222: no row its writer did not send
  OK    22222222: its writer committed rows
  ....  33333333: sent 12, OK 10, ERR+NOC 2, UNK 0; 10 rows on every node (0 of the UNK)
  OK    33333333: every OK row is on every node
  OK    33333333: no refused row is anywhere
  OK    33333333: no row its writer did not send
  OK    33333333: its writer committed rows
  ....  44444444: sent 12, OK 12, ERR+NOC 0, UNK 0; 12 rows on every node (0 of the UNK)
  OK    44444444: every OK row is on every node
  OK    44444444: no refused row is anywhere
  OK    44444444: no row its writer did not send
  OK    44444444: its writer committed rows
  OK    no row of a node without a writer
```

`verify.py` exited **0**. Only the rows changed between the two runs; the four
writer logs are the same files. Writer `3333...`'s `ERR` and `NOC` rows are
absent in this one, which is what correct looks like for a refused write.

## The fourth outcome, which is not judged

`writer.sh` records four outcomes, and only three of them can be judged.
**Shipped**, `yt-cluster-lite/tests/migrate/writer.sh` lines 11 to 22:

- `OK` - the commit returned success. Must be on every node.
- `ERR` - a clean SQL error: nothing committed. Must be nowhere.
- `NOC` - no connection: nothing was sent. Must be nowhere.
- `UNK` - the connection broke or a timeout hit mid-transaction. **Either
  outcome is correct, so long as it is the same on every node.**

`UNK` is the honest part. A client whose connection died mid-commit does not
know what happened, and a test that pretended to know would be asserting
something no application can rely on. So `verify.py` counts the `UNK` rows and
reports how many of them landed - the `(1 of the UNK)` in writer `1111...`'s
line above - and asserts nothing about them. What makes `UNK` safe is that the
cross-node comparison runs first: whatever the cluster decided about an `UNK`
write, every node has to have decided the same.

The ordering inside `writer.sh` matters for the same reason and is commented as
such: a broken connection is classed `UNK` **before** it can be classed `ERR`,
because "a row that did commit counted as one that must not exist" would turn a
correct cluster into a phantom report. **Shipped**, with the reason in the file.

## How to run it

```sh
sh run.sh            # the faulted fixture: four failures, exit 4
sh run.sh clean      # the same logs, correct rows: exit 0
```

Or the judge directly, in the shape `migrate/50_compare.sh` calls it:

```sh
python3 verify.py fixtures/rows.txt \
  11111111-1111-4111-8111-111111111111=fixtures/writer.n1.log \
  22222222-2222-4222-8222-222222222222=fixtures/writer.n2.log \
  33333333-3333-4333-8333-333333333333=fixtures/writer.n3.log \
  44444444-4444-4444-8444-444444444444=fixtures/writer.n4.log
```

Set `PYTHON` if `python3` is not the name on your path. Nothing is written and
nothing is started; edit a fixture and run it again.

To change a fault, edit `fixtures/rows.txt` - adding a seq to a writer's node
makes a phantom if its log refused it and a foreign row if the log never
mentions it; removing one that the log marks `OK` makes a lost row. The logs
are the oracle, so editing those changes the question rather than the answer.

## What it cannot show

**Nothing here is a migration.** It says the judge can see; it says nothing
about what the judge saw on any real run. The suite's own record - 145 checks, 0
failed, 31 to 36 minutes, 23 runs from the run of 2026-11-14 onward, green in
every one - is the chapter's to quote, and `migrate` is **exempt from the
coverage measurement by name**, so those 145 checks establish that the procedure
worked and not what share of the code they exercised.

One qualification on that unbroken green, **derived** from the record: 145 is
the suite's current shape, and the shape is what the 23 runs share. Earlier
shapes of the same suite are in the same file at 107 and 108 checks, and among
them is a failed run - `migrate: {passed: 107, failed: 1}` on the run of
2026-11-04 - and one far worse, 37 passed and 30 failed. A suite that grew from
107 checks to 145 and has been green since it reached 145 is a different
sentence from a suite that has never failed, and the honest form is the first.

**It cannot show the hard half of the suite.** The physical copy by
`pg_basebackup` is the sharper case, because a backup is taken over an interval
and the cluster commits during it: while node 5 is added, a second load updates
one shared row and one of its own out of 20,000 as fast as the leader commits,
and the checks are that the copy follows, is in every roster, has a recorded
backup end holding at least one of those writes, keeps its divergence count at
0, loses its copy rows once it holds records of its own, and ends on the same
hot table as everybody else. None of that passes through `verify.py`, and none
of it can be shown without the lab. **Shipped** and **tested**,
`yt-cluster-lite/tests/migrate/35_copy.sh` with `hot.sh`.

**Four writers and twelve writes is not 1500 a node.** The real suite sends
`MIG_LOOP` rows, 1500 by default, one a second, from every node, through a
genuine PostgreSQL restart on the first node and through four joins and a copy.
A twelve-row fixture exercises the judge's arithmetic and nothing else.

**The restart path is the only install path tested at all.** The suite's first
server starts with `max_prepared_transactions` at 0, so it exercises the restart;
the install that needs no restart because the setting is already high enough is
**not in a suite yet**, and neither is Enterprise Linux or the PGDG packaging.
**Shipped** statement of its own holes, `yt-cluster/migration.md`.

## Source

`yt-cluster-lite/tests/migrate/verify.py` - copied verbatim; its docstring lines 9 to
12 name lost, phantom and foreign, and its exit code is the number of failed
checks. `yt-cluster-lite/tests/migrate/writer.sh` lines 1 to 22 for the four outcomes
and lines 44 to 51 for the classification order and its stated reason.
`yt-cluster-lite/tests/migrate/50_compare.sh` for the order of the checks - the
cross-node digests of `mig_seq`, `mig_hot` and `mig_local`, the rosters, the one
term, and only then `verify.py` - and for the shape of the arguments it is
called with. `yt-cluster-lite/tests/migrate/README.md` for the procedure, the
conditions, the load and the settings table; `35_copy.sh` and `hot.sh` for the
physical copy's own checks. `yt-cluster-lite/tests/nightly/results.yaml` for the
`migrate` suite at 145 checks, 0 failed, 31 minutes on the runs of 2026-11-30
and 2026-12-01; `yt-cluster-lite/tests/nightly/nightly.sh` line 240 for `migrate`
being named in `COV_EXEMPT`, with the reason in the comment above it.
`yt-cluster/migration.md` for the paths the suite does not cover.
`ex/README.md` defines the four classes.
