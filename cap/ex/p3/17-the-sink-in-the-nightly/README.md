# 17-the-sink-in-the-nightly - a blocked row filed, and the sink's own tests

**Class: Verified** - two extracts from one nightly run of the test
repository, run `20261204-050027` (2026-12-04, started 05:00 UTC, a forced
run on build 1.21.11). The first is the log of
`yt-cluster-lite/tests/topology/85_alert.sh`, a public script (PolyForm
Noncommercial) in the first part of the nightly's regular topology group
(`topology/run_a.sh`, `PART_1`), from the suite `topology-1`, which passed
308 checks with none failed; the script passed 16 with none failed. The
second is the `unit` suite of the same run, `cargo test --workspace` over the
cluster's workspace, which passed 2715 with none failed; in it, `ytserv`'s
own unit tests passed 1896, none failed, 4 ignored, and the sink's tests are
among them. Both logs are trimmed where marked, names the chapter keeps in
words are cut and marked `[name cut]`, and an error code is cut and marked
`[code cut]`. Nothing was run on the authoring machine. The run passed these
two suites and did not publish, because other suites failed.
**Requires:** to read: nothing. To run the script: the `yt-cluster-lite/tests`
repository, a Docker host able to bring up the seven-node topology fixture,
and the cluster's package built for it. The unit tests are in the cluster's
own workspace, which is not public.

**Chapter:** 3.17, *Notifications*
**Supports:** the sections *Three statuses in one chapter* - the sink, run;
*What files, and what cannot: six sources and a node that is down* - recon
filing a row no majority decides, at critical, and the two classes on the
health monitor's scale; and *Filing deduplicates; it does not deliver* - one
key, one window, the key separating rows and sources, a clear that re-arms,
and `yt_info` showing the row open.

## What it shows

The script makes the one alert it can make on purpose. It seeds a table on
every node, splits one row three against three across six nodes out of band,
leaving the seventh out so that the vote cannot tie, and makes the table due
for recon. Recon finds no majority, blocks the row and files it.

| check | what it asserts | the chapter's status |
|---|---|---|
| the script: an alert row was filed on n1 | recon filed a row into the alert table of the node | **tested** |
| the script: it is CRITICAL (class 3) | the class is critical, the health monitor's 3 | **tested** |
| the script: it names the table | the row's subject is the table | **tested** |
| the script: it is unresolved | the row has no resolved time | **tested** |
| the script: `yt_info` shows it open | the error view lists it among the open alerts | **tested** |
| `a_class_orders_the_way_an_operator_reads_it` | critical above warning, 3 and 2, the health monitor's numbers | **tested** |
| `the_same_alert_is_filed_once_then_suppressed` | the first occurrence of a key files, a repeat inside the window does not, another row of the table is not a repeat | **tested** |
| `the_dedup_key_separates_rows_of_the_same_table` | two rows of one table are two keys, and the table alone a third | **tested** |
| `the_dedup_key_separates_the_sources` | recon and health about one table are two keys | **tested** |
| `clearing_re_arms_immediately` | after a clear the next occurrence files at once | **tested** |
| `every_alert_source_has_its_own_name` | recon, health, config, meter and apply each by its name; the sixth, split, is not in the test | **shipped** for the six |

## The run, as the nightly logged it

From `topology-1.log` of the run:

```
───────── 85_alert.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== alert: an unrepairable row is blocked and filed to [name cut] ==
  seeding 10 rows, one transaction each...
  OK   seed reached n1
  [... 6 lines trimmed: the seed reached n2 to n7, each OK ...]
  splitting row 3 3-vs-3 across 6 node(s), out of band
  (n7 left out of the vote: an odd cluster cannot tie)
  OK   n4 holds the B value
  OK   n1 holds the A value
  making the table due...
  OK   an alert row was filed on n1
  alert:
     3 recon yxtopo.public.al_t pk=3 [code cut] row is critical and now BLOCKED for writes - 3 distinct value(s) across 7 node(s), no majority
  OK   it is CRITICAL (class 3)
  OK   it names the table
  OK   it is unresolved
  OK   yt_info([name cut]) shows it open
  checking the SQLSTATE a client gets for the blocked row...
  OK   the blocked row is refused with SQLSTATE 55000, not 08006
  OK   the message text is clean of the prefix
  ---- 16 passed, 0 failed ----
── 85_alert.sh: PASS (54 s)
[... 238 lines trimmed: the scripts after it ...]
---- topology: 308 passed, 0 failed ----
```

From `unit.log` of the same run:

```
     Running unittests src/main.rs [path cut]

running 1900 tests
[... 248 lines trimmed: other tests and their log lines ...]
test state::alert::tests::a_class_orders_the_way_an_operator_reads_it ... ok
test state::alert::tests::clearing_re_arms_immediately ... ok
test state::alert::tests::every_alert_source_has_its_own_name ... ok
test state::alert::tests::the_database_is_taken_from_the_url_when_cfg_db_is_empty ... ok
test state::alert::tests::the_dedup_key_separates_rows_of_the_same_table ... ok
test state::alert::tests::the_dedup_key_separates_the_sources ... ok
test state::alert::tests::[name cut] ... ok
test state::alert::tests::the_same_alert_is_filed_once_then_suppressed ... ok
[... the crate's other tests and their log lines, trimmed ...]

test result: ok. 1896 passed; 0 failed; 4 ignored; 0 measured; 0 filtered out; finished in 69.10s
```

The line of the alert row is the script's own print of the row it read
back: class, source, subject, row key and detail.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`:

```sh
YX_GROUP=regular YX_PART=1 ./run_a.sh
```

That is the nightly's first part: it brings the fixture up and runs the alert
script among the others of `PART_1`, each from a restarted cluster.

## What to look for

- **"it is unresolved"** beside **"`yt_info` shows it open"**. The row and
  the operator's view agree, and nothing has resolved it.
- **The class, 3.** The alert table and the health monitor read on one scale,
  and the unit test of the classes pins the numbers.
- **"a repeat inside the window does not"** is the unit test's own message:
  the window is what keeps a row blocked on every recon round from filing on
  every round.

## What it cannot show

- **Anything sent.** Neither suite sends a message: filing is the whole of
  what the cluster does, and delivery is **design**.
- **The window's length.** The unit test checks that a repeat inside the
  window is held back, not how long the window is; the five minutes are
  **shipped**.
- **The resolved time.** The clear tested is the key's: forgotten, so the
  next occurrence files. That a clear sets a resolved time on the open rows,
  and that a first pass closes what it no longer finds, is **shipped**.
- **The other sources live.** Only recon is driven into the table here; the
  health, configuration, billing ledger, apply and split sources file through
  the same function, **shipped**.
- **A row that cannot be written.** No test is named for the second log line
  that replaces a row the database refuses; it is **shipped**.

## Source

`yt-cluster-lite/tests/topology/85_alert.sh` and `topology/run_a.sh`, `PART_1`;
the nightly's record of run `20261204-050027`, `nightly/results.yaml`
(`topology-1` 308 passed, `unit` 2715 passed) and its logs `topology-1.log`
and `unit.log`, as chapter 3.19 reads them. What each unit test checks is read
from the sink's source in `ytserv`, which is not reproduced.
