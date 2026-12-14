# 17-not-built - the inventory of absences, re-checked against the tree

**Class: Simulated** - `recheck.py` is a self-contained program with no
database, no cluster and no socket: it reads a CSV and searches text files.
**It was run for this book and both outputs below are its real output**, pasted
as they came back. It is evidence about *this chapter's bookkeeping* - whether
each row of the inventory still describes the tree - and never evidence that
anything is or is not implemented. A text search cannot establish that; see
*What it cannot show*.
**Requires:** `python3` 3.6 or later, and checkouts of `yt-cluster`,
`yt-cluster-lite/tests`, `sge`, `schema_guard` and `rppd` side by side. Nothing else
- no PostgreSQL, no Docker, no cluster, no network - and it writes no file. Give
the directory holding the checkouts as the one argument or in `GIT_ROOT`; with
neither it looks five directories up from here.

**Chapter:** 2.17, *Verified, and not built*
**Supports:** the section *The inventory, in one table* - all ten of its rows -
with *Not built: nothing orders a migration against in-flight DML*, *Not built:
no way in, and no view out* and *What this chapter cannot settle*, third
boundary, for the version skew.

## What it shows

An inventory nobody re-checks is a liability, so this directory is the re-check.
`inventory.csv` holds one row per probe: the absence, its status, the chapter
whose mechanism it belongs to, a path, a regular expression, and **what the
chapter's claim requires the search to find** - `present`, `absent`, or a file
count. `recheck.py` runs them and names every row where the finding and the
requirement disagree.

Twenty-eight probes over ten absences and seven further claims of the chapter.
The expectation column encodes **the chapter's claim, not the tree's state**,
which is the design decision that makes the whole thing work: a red row means
the chapter has drifted, and there is nothing to adjust in the program.

Two rows are red. Both are the same drift and both are named below.

## The real output of `recheck.py --brief`

```text
==============================================================================
chapter 2.17's inventory of absences, re-checked against the tree
GIT_ROOT = M:\vk-home\git
==============================================================================
id     expect     found   verdict  absence
------------------------------------------------------------------------------
A1     present    1 line(s) ok       An HTTP way in; a roll takes a databas
A1b    present    1 line(s) ok       An HTTP way in
A2     present    1 line(s) ok       A cross-environment read-out of schema
A2b    present    1 line(s) ok       A cross-environment read-out of schema
A3     present    1 line(s) ok       A roll's git credentials in the secret
A3b    present    1 line(s) ok       A roll's git credentials in the secret
A4     present    1 line(s) ok       Schema-level functions: procedures: ro
A4b    present    1 line(s) ok       Schema-level blocks
A5     present    1 line(s) ok       Masking from production into test and 
A5b    present    1 line(s) ok       Masking: the workaround
A6     present    1 line(s) ok       rppd_function.required_version
A7     present    1 line(s) ok       A per-vendor matrix test over the mapp
A8     present    1 line(s) ok       Schema archives deltas and promotion b
A8b    present    1 line(s) ok       Schema archives deltas and promotion
A9     absent     nothing   ok       mutate() RPC declared and removed
A9b    present    1 line(s) ok       mutate() RPC: the record of its remova
A9c    present    1 line(s) ok       mutate() RPC: the version it went in
A10    present    1 line(s) ok       Ordering a migration against in-flight
A10b   absent     nothing   ok       Ordering a migration against in-flight
C1     absent     nothing   ok       The cluster does not read sge's diff f
C1b    absent     nothing   ok       The cluster does not call sge's librar
C1c    absent     nothing   ok       The cluster's documents do not mention
C2     present    1 line(s) ok       sge's version file opens at 2.6.0
C3     present    1 line(s) ok       The worker's status table is older tha
C4     count=16   16 file(s) ok       The sixteen example directories each c
C5     count=6    7 file(s) MISMATCH The workflows in sge's repository
C6     absent     1 line(s) MISMATCH No workflow gates on a coverage ratio
C7     present    2 line(s) ok       A workflow runs the end-to-end script

==============================================================================
28 rows: 26 as the inventory says, 2 mismatched, 0 with no path to search
a mismatch is the inventory drifting from the tree, not this program failing
==============================================================================
```

It exited **2** - the number of mismatched rows. `GIT_ROOT` is printed because
a negative finding is worthless without knowing what was searched.

## The two red rows, in the full output's own words

```text
C5    The workflows in sge's repository
      status: shipped  |  mechanism: here
      path  : sge/.github/workflows/*.yml  (7 file(s))
      expect: exactly 6 file(s)
      found : 7
      verdict: MISMATCH - THE CHAPTER'S FIGURE. A mismatch here is the chapter drifting, not the probe failing - read the README

C6    No workflow gates on a coverage ratio
      status: shipped  |  mechanism: here
      path  : sge/.github/workflows/*.yml  (7 file(s))
      probe : /--fail-under-lines [0-9]/   expect: absent
      found : e2e.yml:58  cargo llvm-cov report --summary-only --fail-under-lines 85 | t
      verdict: MISMATCH - THE CHAPTER'S CLAIM, true of coverage.yml and asserted of all of them - read the README
```

Both are one change: `e2e.yml`, added to `sge/.github/workflows/` on
2026-12-01. It runs on every push and pull request, on `workflow_dispatch` and
daily at 07:50 UTC; its test step runs `cargo test --no-fail-fast`, builds the
binaries with the `sqlite` and `mysql` features, and then runs `e2e/run.sh`,
whose first assertion `E1` is **every** `examples/*/test.sh` against a fresh
`postgres:14`. It ends with `--fail-under-lines 85` over the unit tests, the
integration tests and the end-to-end run together.

So two sentences of the chapter need the correction, and nothing else does:

- the sixteen example directories are **no longer gated by nothing**; `C7` above
  is the probe that finds the gate, and it is green;
- `coverage.yml` still sets no `--fail-under-lines` and still says so in its own
  comment at lines 7 and 8 - that half stands - but it is no longer true of the
  repository's workflows taken together.

**Shipped**, all of it, read from the files. `ex/p2/17-estates/` carries the same
finding in its gate map; this directory is where it goes red on its own.

## What the green rows establish, and in what words

The twenty-six green rows are not all the same kind of statement, and the
difference is the point.

**Twenty-one of them find a sentence.** A1 to A8b, A9b, A9c, A10, C2 and C3 all
locate the project's own words saying that a thing is absent, or absent for a
stated reason. That is the strongest evidence a tree can give about an absence,
because it is the authors recording it rather than a reader failing to find it.
Three are worth naming:

- **A3's reason, not just its status.** `source_git_credentials` and
  `source_git_ssh_key` stay file paths *because the row replicates*, and
  `db_password` is never in a row at all. **Shipped**, `sge_worker.md` lines 126
  and 127. The chapter calls this a deliberate choice with a stated reason, and
  the stated reason is what the probe finds.
- **A2's shape.** The `logdb*` keys sit under *Not part of a roll* in the
  refused-key list, so the external copy of the deploy history that the
  cross-environment view is designed over is unavailable to a roll **by
  construction**, not by omission. **Shipped**, `sge_worker.md` lines 132 and
  133.
- **A8's own disclaimer.** `yt-cluster/rdbm.md` line 3 reads `Analysis only -
  nothing here is implemented. Written 2026-09-19.` A design document that dates
  and disclaims itself is the easiest row in the inventory to keep honest.

**Five of them find nothing, and that is the finding.** A9, A10b, C1, C1b and
C1c are negative probes, each over a narrow path on purpose:

- **A9**: no `rpc mutate` in the cluster's service definition. A9b then finds
  the comment standing in its place at `rg.proto` line 83, which records the
  removal in the proto's own voice. Worth noting that the two records differ in
  emphasis: the proto says the RPC "was never built and nothing called it", and
  `sge_worker.md` line 789 says it was declared but `todo!()` so that a peer
  calling it crashed the node. Both are the project's words, in two files, and
  the chapter follows the second.
- **A10b**: no topology script of the seventy-three names in-flight DML. This is
  the chapter's hardest claim and the cleanest negative: there is no assertion
  about ordering a migration against concurrent writes, not because nobody wrote
  one but because nothing orders it, so there is nothing to assert.
- **C1, C1b, C1c**: neither the test suite's seventy-three scripts, nor the
  worker's own hundred-and-one source files, nor any of the cluster's forty-two
  documents names `sge diff`'s options or the library entry point
  `sge::dbm_rollout::diff`. The tool's half is shipped in 2.6.0; the cluster's
  half is design.

**Two of them count files.** C4 finds sixteen example directories with sixteen
`test.sh`. C5 counts workflows and is one of the two red rows.

## How to run it

```sh
python3 recheck.py --brief          # one line a row, as the output above
python3 recheck.py                  # every row with its path, probe and the lines found
python3 recheck.py /path/to/checkouts
GIT_ROOT=/path/to/checkouts python3 recheck.py
```

The exit code is the number of mismatched rows, so it drops straight into a
pre-publication check. `MISSING PATH` on a row means there was nothing to
search, which is neither a pass nor a fail and is reported separately: a probe
over a file that is not there says nothing at all, and counting it as a pass
would be the one way this directory could lie.

To add a row, add a line to `inventory.csv`. The `expect` column must say what
*the chapter claims*, not what the tree currently holds, or the re-check becomes
a tautology.

## What it cannot show

**A text search cannot establish that a feature is absent.** It establishes that
a spelling does not occur in the files searched. A feature under another name, in
a repository this inventory does not name, or in a binary rather than a source
file, would pass every negative probe here. That is why each `absent` row names a
narrow path: a wide search that finds nothing is a *weaker* statement than a
narrow one, because it is far likelier to have looked in the wrong place.

**It cannot distinguish design from intention.** A2 and A8 are **design** because
their files say so. Nothing here could tell a design document that is actively
being worked towards from one that has been abandoned, and the chapter's dates
are the only handle on that: `rdbm.md` is dated 2026-09-19, `rollout.md`
2026-12-01.

**It cannot date the skew it reports.** C3 finds the worker's status header -
2026-11-04 at `sge` 2.3.0 and `ytserv` 1.20 - while C2 finds the version file at
2.6.0 and the nightly published 1.21.9 on 2026-11-30. The probe proves the skew
exists; which of the statuses carried from that table are stale is a question
only re-reading them one by one can answer, and the chapter says so.

**It says nothing about whether an absence matters.** Ten rows, and the chapter's
own last section says exactly one of them is the problem that matters. A
re-check treats them all alike, which is its virtue as a check and its limit as
a judgement.

## Source

`yt-cluster/sge_worker.md` - line 11 (the status header), lines 126 and 127 (the
credentials and the password), lines 132 and 133 (the refused-key list and
`logdb*`), lines 779 to 790 (section 10, *Not built*: the four items, the
ordering instruction and the `mutate()` removal), and section 11 for the
boundary against ordering writes. `yt-cluster/rdbm.md` line 3, the file's own
disclaimer. `yt-cluster/ytcluster-types/protos/rg.proto` lines 81 to 85, the
comment where the RPC was. `yt-cluster/ytserv/src/state/` and `yt-cluster/*.md`,
searched for the diff options and the library entry point.
`yt-cluster-lite/tests/topology/*.sh`, seventy-three scripts, searched for the same
and for in-flight DML. `schema_guard/src/schema.yaml` lines 29 to 49 - the
comment and the five reserved blocks. `rppd/release-notes/0.2.19.md` line 7 -
the column stored only; `rppd/README.md` lines 318 to 321 for what it would mean.
`sge/TODO.md` lines 12 to 31 (the engines and the matrix test) and lines 47 to 51
(masking, and the masked view as the workaround). `sge/version.md` line 1.
`sge/.github/workflows/`, all seven files, with `coverage.yml` lines 7 and 8 and
`e2e.yml` lines 12 to 18 and 46 to 58. `sge/e2e/run.sh` lines 11 and 63 to 70.
`sge/examples/`, sixteen directories. `ex/p2/17-estates/` carries the same
workflow finding as part of its gate map. `ex/README.md` defines the four
classes.
