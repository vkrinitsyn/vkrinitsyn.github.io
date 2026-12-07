# 14-the-suite-run - the runner's own record of the run this part relies on

**Class: Verified** - the lines below are `target/suites/state` under the
`yui` tree on lab3, the runner's record of the run of 2026-12-06 23:50 to
2026-12-07 00:03 UTC, read with
`ssh lab3 "bash -lc 'cat .../target/suites/state'"`. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. Nothing was run
on the authoring machine, and the suites were not run again for the book.
**Requires:** to read: nothing. To make the same file: `tests/run.sh` from
a checkout of `yui` on a docker host with the `dbinvent/yt` image.

**Chapter:** 5.14, *Status and roadmap*
**Supports:** the section *What the suites showed* - the seventeen suites,
sixteen passing and one failing, one run on one tree.

## What it shows

The runner writes one line per suite: its name, PASS or FAIL, its time,
the commit and whether the tree was dirty (`+`), and when it ended.
`tests/run.sh --failed` reads this file to run only the suites that failed.

## The run

```
login PASS 16s 8a808fd+ 2026-12-06T23:50:47Z
s1 PASS 15s 8a808fd+ 2026-12-06T23:51:02Z
s2 PASS 13s 8a808fd+ 2026-12-06T23:51:15Z
s3 PASS 14s 8a808fd+ 2026-12-06T23:51:29Z
s4 PASS 14s 8a808fd+ 2026-12-06T23:51:43Z
s5 PASS 19s 8a808fd+ 2026-12-06T23:52:02Z
s6 PASS 20s 8a808fd+ 2026-12-06T23:52:22Z
s7a FAIL 12s 8a808fd+ 2026-12-06T23:52:34Z
s8 PASS 13s 8a808fd+ 2026-12-06T23:52:47Z
s9 PASS 21s 8a808fd+ 2026-12-06T23:53:08Z
s10 PASS 18s 8a808fd+ 2026-12-06T23:53:26Z
s11 PASS 278s 8a808fd+ 2026-12-06T23:58:04Z
s12 PASS 22s 8a808fd+ 2026-12-06T23:58:26Z
s13 PASS 25s 8a808fd+ 2026-12-06T23:58:51Z
s14 PASS 20s 8a808fd+ 2026-12-06T23:59:11Z
s15 PASS 39s 8a808fd+ 2026-12-06T23:59:50Z
s16 PASS 224s 8a808fd+ 2026-12-07T00:03:34Z
```

Each suite's own log, `target/suites/<suite>.log`, is quoted where a
chapter uses it: S1 in 03, S2 in 10, S3 in 12, S4 and S5 in 06, S6 and S13
in 04, S7a in 08 and 13, S9 in 01, S10 in 09, S11 in 02 and 06, S12 in 12,
S14 in 01 and 05, S16 in 02.

## What to look for

- **The `+`.** Every line says the tree was dirty: the run was of
  uncommitted work, committed afterwards. That is why the part names two
  commits for one run.
- **One run, in sequence.** The suites ran one after another in about
  thirteen minutes; the two that install packages over a network, S11 and
  S16, took most of it. The times are of one run on one host and are not
  measurements of `yui`.
- **The failure is expected.** `s7a FAIL` is the no-code suite against a
  build without the no-code routes (chapter 08).

## What it cannot show

- **CI.** These suites are not in a workflow; GitHub runs the four login
  tests only (the next example).
- **A second run.** Nothing here was repeated.
- **The unit tests.** `cargo test`'s own tests are not in this file and no
  run of them was read.

## Source

`target/suites/state` of the lab run; `tests/run.sh` and `tests/SUITES.md`
(`yui`, MIT, at `f1f521f`) for the file's format and the runner.
