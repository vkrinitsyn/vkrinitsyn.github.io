# 17-estates - which gate runs which suite, from the configurations themselves

**Class: Illustrative** - nothing in this directory was run for the book, so no
output of its own is shown anywhere. What it carries instead is the gate map
itself, every row of `gates.csv` cited to the file and the line it was read
from, plus one excerpt of a log the repository already holds. The excerpt is a
**citation of a committed file**, not a transcript of anything run here, and its
header says which file and which lines it is.
**Requires:** `gates.sh` needs `sh`, `grep`, checkouts of `yt-cluster-lite/tests` and
`sge` side by side, and nothing else - no database, no container runtime, no
cluster, no network. It reads text and starts nothing. Set `GIT_ROOT` to the
directory holding both checkouts.

**Chapter:** 2.17, *Verified, and not built*
**Supports:** the section *Four estates of evidence, and the nightly reaches
three* - that the evidence behind Part 2 comes from four places gated four
different ways, that the distribution matters more than any single figure, and
that a suite's check count is not a coverage figure. Also *What this chapter
cannot settle*, first boundary, for what the gates do and do not cover.

## What it shows

One table, derived rather than asserted: for each gate, where it is configured,
what it runs, whether the coverage measurement counts it, and whether a failure
of it stops a publish. The point of deriving it is that the four estates are
not four opinions - each one is a few lines of configuration in a file, and the
lines can be read.

`gates.csv` is that table. `gates.sh` re-derives each of its cells from the
configuration rather than from this README, so the table can be re-checked
after the configurations move - which, as the last section of this file
records, they already have once.

### The estates and their gates

| estate | gate | counted by the coverage measurement | stops a publish |
|---|---|---|---|
| the topology scripts | the nightly, suites `topology-1` to `topology-4` and `topology-py` | yes | yes |
| the package suites | the nightly, suites `lxc` and `migrate` | `lxc` yes, `migrate` no | yes |
| the generator's cargo tests | the nightly's `deps` suite (unit tests, changed projects only); and `sge`'s own CI, workflows `coverage.yml` and `e2e.yml` | `deps` no; the CI's figure is a different measurement | `deps` yes; the CI's workflows gate a push, not a publish |
| the sixteen example directories | `sge/test-all.sh` and `sge/test.sh` by hand - and, since 2026-12-01, `e2e.yml` | no | no |

Every cell above is **shipped** configuration, read from the lines `gates.csv`
names. Two of them need saying in words:

**The suite list is one line.** `nightly/nightly.sh` line 229 holds
`ALL_SUITES`, and line 240 holds `COV_EXEMPT="migrate deps $JEPSEN_PARTS
pgbench-m2m"` - the suites the coverage measurement does not count, with the
reason in the comment above it: `migrate` installs the package the way an
operator does, and no measurement can list what its containers run. So
`migrate`'s 145 checks are not a coverage figure and the file says why.
**Shipped.**

**A roll's own suite is one line too.** `topology/run_a.sh` line 50 holds
`PART_2="38_sge_worker.sh 39_s3_blob.sh"`. The roll's end-to-end script shares
its nightly suite with exactly one other script, so the suite's reported count
is the two scripts together and the roll's own share of it is published
nowhere. **Shipped**, and it is the reason this chapter can give a suite total
and not a per-script one.

## The night a changed generator failed a nightly suite and stopped a publish

The `deps` suite runs the unit tests - `cargo test --workspace --lib --bins`,
no integration test - of each watched project whose code changed since the last
tested run (`nightly.sh` lines 646 to 664). On the run of 2026-12-01 the
changed list held `sge`, so the generator's unit tests ran inside the cluster's
nightly, and one of them failed.

`deps-20261201-sge.txt` is the excerpt, headed with its source path and line
range. It is the repository's own committed log, quoted; **no part of it was
produced for this book.** The two numbers that matter are in it: the library's
150 tests passed, and of the binary's ten, one failed - an assertion about the
banner string, against what the tool prints at 2.6.0. **Shipped** record:
`nightly/results.yaml`, the `20261201-040103` entry, `deps: {passed: 770,
failed: 1, result: fail}`, run totals `{passed: 9474, failed: 1}`,
`published: null`, with the note `not published: a suite failed`.

Two things follow, and they are the section's whole argument:

- a cosmetic assertion in a tool the cluster builds from crates.io stopped the
  cluster's publish, because the gate is per suite and a suite is pass or fail;
- the generator's *integration* tests were not what ran. `deps` runs `--lib
  --bins` by design - the comment at `nightly.sh` line 646 gives the reason:
  an integration test writes beside the project. The whole `cargo test` runs in
  `sge`'s own CI instead, which is the second gate in the generator's row.

## A correction this directory found

The chapter's *Four estates* section says the sixteen example directories are
gated by nothing, and names six workflows in that repository. As of
`sge/.github/workflows/` on 2026-12-01 there are **seven**, and the seventh
changes that row:

- `e2e.yml`, added 2026-12-01, runs on every push and pull request, on
  `workflow_dispatch`, and daily at 07:50 UTC. Its one test step runs `cargo
  test --no-fail-fast`, builds the binaries with the `sqlite` and `mysql`
  features, and then runs `e2e/run.sh`.
- `e2e/run.sh` asserts `E1` at its lines 66 to 70: **every** one of
  `examples/*/test.sh`, run as `./test.sh` runs one, against a fresh
  `postgres:14`. So the sixteen
  example directories now have a gate.
- The same workflow ends with `cargo llvm-cov report --summary-only
  --fail-under-lines 85`, which is a coverage gate - at 85% of the lines, over
  the unit tests, the integration tests and the end-to-end run together. The
  chapter's statement that the workflow sets no `--fail-under-lines` and says so
  in its own comment remains true of `coverage.yml`, whose comment at lines 7
  and 8 still reads that way; it is not true of `e2e.yml`.

All three are **shipped**, read from the files named. Nothing here says the
chapter was wrong when written - `e2e.yml`'s own timestamp is the same day as
the change request the chapter's last section cites. It says the row has moved,
which is exactly what a derived table is for.

## How to run it

```sh
export GIT_ROOT=/path/to/the/checkouts      # holding yt-cluster-lite/tests and sge
sh gates.sh
```

It prints one line per cell with the file, the line number and the text it
read, and exits non-zero naming any cell it could not find. It writes nothing,
starts nothing and needs no database. Re-run it after any of the four
configurations change; a cell it cannot find is the signal that `gates.csv` and
the tree have parted company.

## What it cannot show

**A gate map is not coverage.** That a suite runs says nothing about what share
of the code it reaches, and the one place the two are joined - `COV_EXEMPT` -
joins them by *excluding* suites. The workspace coverage figure the chapter
quotes is a different measurement again, taken on a different run.

**It reads configuration, not runs.** Whether the nightly actually ran a suite
on a given night is in `results.yaml` and the logs, not in `nightly.sh`. The
one night this directory quotes is quoted from the record for that reason.

**It cannot see a gate that is not in these four places.** A workflow in
another repository, a cron on a developer's machine, or a step added and never
committed would not appear. `gates.sh` reports absence of a known cell, never
the presence of an unknown one.

## Source

`yt-cluster-lite/tests/nightly/nightly.sh` - line 164 `TOPOLOGY_PARTS`, line 165
`JEPSEN_PARTS`, line 229 `ALL_SUITES`, line 232 `SHORT_SUITES`, line 240
`COV_EXEMPT` with the comment above it, lines 646 to 664 `s_deps`, lines 673 to
692 `s_topology` and `s_topology_py`, lines 704 and 739 `s_lxc` and `s_migrate`,
and lines 53 to 60 for the publish condition.
`yt-cluster-lite/tests/topology/run_a.sh` - line 35 `PY_SCRIPTS`, lines 47 to 53
`TOPOLOGY_PARTS` and `PART_1` to `PART_4`, lines 12 to 24 for the seven-node
fixture and the TCP-attached spare.
`yt-cluster-lite/tests/nightly/results.yaml` - the `20261130-040041` and
`20261201-040103` entries. The log
`yt-cluster-lite/tests/nightly/logs/20261201-040103/deps.log` lines 918 and 1209 to
1267, from which `deps-20261201-sge.txt` is excerpted.
`yt-cluster-lite/tests/nightly/coverage.md` lines 5, 8, 9 and 18 for the measurement
and what it leaves out. `yt-cluster-lite/tests/migrate/README.md` and
`yt-cluster-lite/tests/lxc/README.md` for what the two package suites do.
`sge/.github/workflows/` - all seven files; `coverage.yml` lines 3 to 8 and 30,
`e2e.yml` lines 1 to 18 and 46 to 58. `sge/e2e/run.sh` lines 1 to 20 for what it
asserts and lines 63 to 70 for the examples. `sge/test-all.sh` and `sge/test.sh`
lines 44 to 56 for the by-hand route and its `postgres:14`. `sge/examples/` -
sixteen directories, sixteen `test.sh`. `ex/README.md` defines the four classes.
