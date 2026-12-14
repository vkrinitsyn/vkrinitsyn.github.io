# 17-roll-assertions - the twenty-seven groups against the propositions of Part 2

**Class: Simulated** - `map.py` is a self-contained program with no database,
no cluster and no socket: it reads three text files and prints a table. **It was
run for this book and the output below is its real output**, pasted as it came
back. What it reads is the product's own test script, but what it produces is
evidence about *this chapter's bookkeeping* - which of Part 2's propositions has
a named check behind it - and never evidence that the product behaves as the
script says. Only a run of the suite is that, and no run of the suite happened
here.
**Requires:** `python3` 3.8 or later, and a checkout of `yt-cluster-lite/tests` so
that `topology/38_sge_worker.sh` can be read. Nothing else - no PostgreSQL, no
Docker, no cluster, no network, and it writes no file. Pass the script's path as
the one argument, or set `ROLL_SCRIPT`; with neither it looks five directories
up from here, which is where the checkouts sit in the author's tree.

**Chapter:** 2.17, *Verified, and not built*
**Supports:** the sections *A claim is worth checking only if it can fail*,
*W1 to W27: the roll taken apart assertion by assertion* and *One check argues
correctness; the rest catch regressions* - that the part's claims can be written
as propositions a check could falsify, that one of the twenty-seven groups
argues a proposition and the rest guard against regression, and that a count of
assertion labels is a lower bound on a run rather than a coverage figure.

## What it shows

Three columns that are usually kept apart: a test script's groups, the
propositions a book chapter makes, and the join between them. The join is the
only interesting part, and it is the only part that is a judgement rather than a
fact - which is why it lives in `groups.csv` where a reader can disagree with
it cell by cell, instead of inside the program.

- `groups.csv` - the twenty-seven groups, each with the subject the script's own
  header gives it, the proposition it bears on (or `-`), the chapter that owns
  that proposition, and whether it **argues** the proposition or **guards**
  against a regression. **Shipped** for the subjects, which are the header's own
  words; **asserted** by this book for the proposition column and the
  argues/guards column.
- `propositions.csv` - the six propositions of the chapter's first section plus
  the three reserved-chapter questions, each with where its named check lives.
  **Asserted** by this book, with each row's destination sourced in the chapter.
- `map.py` - the join, the counts, and a consistency check of the two files
  against the script.

## The real output of `map.py`

```text
==============================================================================
the roll taken apart: 38_sge_worker.sh, 979 lines
==============================================================================
groups declared in the script's header : 27
groups described in groups.csv         : 27

distinct assertion labels : 155
assertion call sites      : 157
labels used at more than one call site: W27c W27e
  so the two totals differ, and the label count is the smaller one

group  labels  sites  argues/guards  subject
------------------------------------------------------------------------------
W1          2      2  setup          module M set through the sync path: the 
W2          4      4  guards         a bad row of module M refused at the sta
W3          7      7  guards         a roll from a follower: origin first and
W4          8      8  guards         a failure halts it: the node says why; a
W5          3      3  guards         the origin dies mid-roll: the leader tak
W6          4      4  guards         a node away: the others go on; not finis
W7          2      2  guards         the leader as the origin: it starts on t
W8          7      7  guards         all at once: together not in turn; one f
W9          4      4  guards         all at once by table: a roll naming its 
W10         4      4  argues         the nemeses during one roll with writes 
W11        11     11  guards         a zip on the origin alone, carried to ev
W12         4      4  guards         a folder on the origin alone: zipped the
W13         3      3  guards         git on a non-default branch: each node's
W14         7      7  guards         ytserv killed under its psql between two
W15         3      3  guards         abandoned by its operator: no leader fin
W16         4      4  guards         a node that cannot write its row says so
W17         2      2  guards         a node never told a halted roll finished
W18         9      9  guards         a plan every node makes, compared: the s
W19         7      7  guards         a snapshot every node makes: the same on
W20         4      4  guards         a table on one node alone: that node nam
W21         3      3  guards         a node down: no answer never the same
W22         3      3  guards         a check during a roll: refused
W23        10     10  guards         a CI's commit on the rows: a plan and a 
W24         4      4  guards         a script that writes rows: each node cou
W25        11     11  guards         every node's whole schema by pg_dump: th
W26        13     13  guards         the CI's role: a bad name refused, its g
W27        12     14  guards         refused, not left waiting nor marked don

==============================================================================
the propositions of Part 2, against this file's groups
==============================================================================
P1 (chapter 13): 6 group(s), 28 labels - W3 W6 W7 W8 W9 W10
     argues: W10
P2 (chapter 05): NO GROUP IN THIS FILE
     its named check: not in 38_sge_worker.sh; sge's own tests and example directories
P3 (chapter 14): 7 group(s), 39 labels - W4 W5 W14 W15 W16 W17 W27
     argues: none - all of them guard
P4 (chapter 15): NO GROUP IN THIS FILE
     its named check: not in 38_sge_worker.sh; rppd's own repository - and the chapter records the column as stored and read by nothing
P5 (chapter 16): NO GROUP IN THIS FILE
     its named check: not in 38_sge_worker.sh; sge's own repository - and MySQL rests on one live trial with no suite
P6 (chapter 17): NO GROUP IN THIS FILE
     its named check: not in 38_sge_worker.sh; the nightly's migrate suite, 145 checks
R1 (chapter reserved): NO GROUP IN THIS FILE
     its named check: nowhere - design
R2 (chapter reserved): NO GROUP IN THIS FILE
     its named check: nowhere in the cluster - design; the schema half is shipped in sge 2.6.0
R3 (chapter reserved): NO GROUP IN THIS FILE
     its named check: nowhere - not built, and nothing orders it, so there is nothing to assert

groups bearing on none of the propositions: 14
     W1 W2 W11 W12 W13 W18 W19 W20 W21 W22 W23 W24 W25 W26
     88 labels, 88 call sites

==============================================================================
of 27 groups, 1 argues a proposition: W10
the other 26 guard against a regression
a label count is a lower bound on a run and is not a coverage figure
==============================================================================
```

## What to read out of it

**155 labels at 157 call sites, and the gap has a cause.** `W27c` and `W27e`
each appear at two call sites. The chapter gives 155 as a count of call sites;
155 is the count of *distinct labels*, and the call sites are 157. The
difference is two lines and no claim rests on it, but a reader who recounts
should get 157 and know why. **Derived** here, from the script's text.

**Only W10 argues.** The other twenty-six, W1's setup included, establish that a
mechanism still does what it did. That is not a complaint about them: a
regression guard is what keeps a green badge meaningful night after night. It is
the distribution that the chapter's section title is about, and one group in
twenty-seven is the whole of it.

**P3 has the most labels and nothing that argues it.** Seven groups and
thirty-nine labels cover a halted roll being readable and finishable from rows
in a table - more than P1 gets - and every one of them is a guard. A halt is
easy to assert about, because the mechanism is rows and a row either says what
it should or does not.

**Four of the six propositions have no group in this file at all,** and they do
not fail for the same reason. P6, the migration in, is covered elsewhere and
well - 145 checks in the `migrate` suite. P5 is covered in another repository
and, by the chapter's own account, rests on a single live MySQL trial with no
suite. P4's column is stored and read by nothing, so there is nothing for a
check to falsify. P2 belongs to the generator's own tests. A reader going to
this file for evidence about any of the four will not find it.

**Fourteen groups bear on no proposition at all, and they are more than half the
labels** - 88 of 155. Sources, plans, snapshots, cross-node compares and the
CI's rights. That is not waste; it is the shape of a file that grew by subject
rather than by claim, and it is why a suite total cannot be divided among the
chapters.

## What it cannot show

**A label is not a check that ran.** The program counts call sites in text. One
call inside a loop fires once per node, so a run reports more than 155 - the
nightly's `topology-2` reported 368 checks for this script and one other
together, and the roll's own share is published nowhere. Nothing here can
divide that 368.

**It cannot tell a strong assertion from a weak one.** W26 carries thirteen
labels and W10 four, and W10 is the one that argues correctness. Counting labels
measures how finely a subject was cut up, not how much it establishes.

**The join is a judgement.** Whether W8 bears on chapter 13's proposition or
merely on the mechanism around it is arguable, and `groups.csv` exists so the
argument can be had over a file rather than over prose. Change a cell and re-run;
the program has no opinion.

**It says nothing about the held-out script.** `32_schema_change.sh` carries nine
numbered assertions over the same proposition P1 and is **held out of the
nightly group run** on the owner's call of 2026-10-12, run by hand meanwhile
(`topology/run_a.sh`, the comment above the `85b_module_rows.sh` loop). This
directory maps one file; the chapter is where the two files are weighed against
each other.

## How to run it

```sh
python3 map.py                                  # the checkouts side by side
python3 map.py /path/to/topology/38_sge_worker.sh
ROLL_SCRIPT=/path/to/38_sge_worker.sh python3 map.py
```

It exits with the number of inconsistencies it found between the script's header
and the two CSV files - a group declared and never asserted, a group in one file
and not the other. Zero is what the output above reports. Re-run it after the
script changes: a non-zero exit is the signal that `groups.csv` has fallen
behind, which is the only maintenance this directory needs.

## Source

`yt-cluster-lite/tests/topology/38_sge_worker.sh` - its header's twenty-seven groups,
lines 8 to 57, and every `ok` and `check` call site in the file; 979 lines at the
time of reading. `yt-cluster-lite/tests/topology/run_a.sh` line 50 for `PART_2`, which
puts this script in the nightly's `topology-2` with one other, and the comment
above the group-3 loop for the hold of 2026-10-12 on `32_schema_change.sh`.
`yt-cluster-lite/tests/nightly/results.yaml`, entry `20261130-040041`, for
`topology-2` at 368 checks and the run's totals.
`yt-cluster-lite/tests/migrate/README.md` for what P6's suite covers. The
propositions themselves are this chapter's first section, which states them as
propositions a check could falsify; the chapters
they belong to are 13, 05, 14, 15, 16 and 17. `ex/README.md` defines the four
classes.
