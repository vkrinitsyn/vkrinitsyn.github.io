# 11-classify - eleven changes, three rules, and one human question

**Class: Simulated** - `classify.py` is a self-contained enumeration, no
database, no cluster, no network, standard library only, run on the authoring
machine, and the output below is its real output. `before.yaml`,
`after-compatible.yaml`, `after-breaking.yaml` and `diff.sh` put the same
changes through `sge diff` instead and **were not run**: the authoring machine
has no `sge` binary, so no output of theirs is shown.
**Requires:** Python 3 for `classify.py`, and nothing else - no arguments, no
files read, no network. For `diff.sh` phase 1, the `sge` binary at **2.6.0 or
later** and *nothing else*: `sge diff` reads two files and opens no connection.
For phase 2, a staging PostgreSQL reachable by a config file of your own and a
migration to apply to it. No cluster either way - a verdict is taken from two
files, not from nodes.

**Chapter:** 2.11, *Backward compatibility: the rule that matters*
**Supports:** the sections *Two ways to be safe, and there is no third*, *Five
changes break both halves of the cluster - and a sixth breaks a data file*, and
*The classification is a human obligation, and the tool says so* - that the
classification is a question about application code, that the five shapes are
the ones old code does not survive, and that the one shape a diff cannot see is
the one a person was always going to have to judge.

## What it shows

**Why this is not Verified.** The tool's half of this subject already is:
`ex/p2/08-diff-verdict/` lifts the verdict's rules and three assertions out of
`sge/src/dbm_rollout_test.rs`, which `cargo test` runs in sge's CI. What this
directory adds is the *hand* classification - the questions in the right-hand
column below - and no test anywhere asserts one of them, because none can.
"Does any deployed code still read `app.orders.city`" is not a fact about a
database. That is the chapter's point, so an enumeration of the rule's
consequences is the strongest honest evidence available, and it is evidence
about the rule rather than about the product's code.

### Part 1: the rule, and what it asks of a person

```text
     rule 1             the question a person has to answer
A1   category (1)       none - old code never names a column it does not know
A2   category (1)       none
A3   category (1)       none
A4   category (1)       none for reading - but see part 2 and part 3
A5   category (1)       none - the old call still resolves
B1   not compatible     does any deployed code still read app.orders.city?
B2   not compatible     does any deployed code name either spelling of region?
B3   not compatible     does any channel row hold NULL, or any writer omit it?
B4   not compatible     does any total exceed six digits before the point?
B5   not compatible     does any deployed caller use the old signature?
C1   category (1)       has any CSV data file for app.orders already shipped?
```

Six of eleven are category (1), and the striking column is the right-hand one:
**a category (1) change asks nothing.** The first list is exactly the set of
changes that need no fact about the application, which is why it is worth
having as a list rather than as a principle. The five that are not are the five
named shapes, and each one is a question about code that only a person can
answer. Both lists are **shipped** as stated rules, in the same words, in
`yt-cluster/sge_worker.md` section 6 and in `sge/README.md`.

### Part 2: no deploy order rescues two of the five

The chapter says both halves of the cluster are wrong at once, so no deployment
order rescues an incompatible change. The enumeration makes that precise, and
it turns out to be strictly true of two of the five rather than all of them:

```text
     old on new  new on old  data gate orders that work
A1   yes         yes         no        db first, app first, together
A2   yes         yes         no        db first, app first, together
A3   yes         yes         no        db first, app first, together
A4   yes         no          no        db first
A5   yes         yes         no        db first, app first, together
B1   no          yes         no        app first
B2   no          no          no        NONE
B3   no          yes         yes       app first
B4   no          yes         yes       app first
B5   no          no          no        NONE
C1   yes         yes         no        db first, app first, together
```

Three readings, each of which earns its line:

- **B2 and B5 - a rename in place and a signature changed in place - have no
  surviving order.** Old code names the old spelling and new code the new one,
  so whichever goes first the other half is broken while the window is open.
  These are the two the symmetry argument is exactly about, and the chapter's
  own answer for them is expand and contract with a copy in the middle, which
  is two compatible changes and never a rename.
- **B1, B3 and B4 survive one order: the application first.** That is not a
  loophole, it is the contract step: deploy the code that stops using the
  column, then drop it. `ex/p2/11-three-rolls/` is that sequence.
- **A4, a widening, survives only the database first.** The compatible list has
  a direction too: old code runs fine against the wider column, but new code
  writing a 200-character value does not run against the old one. A change
  being in the first list does not make its order free.

B3 and B4 carry a third flag, the data gate: the statement itself can fail on
the rows already there, whatever order the code goes in. Backfilling first is
the answer, and it is the step the chapter records as having no source behind
it. The reading rule is **shipped**; reducing it to the four pairs of schema
and code that exist at once is **derived** here and stated by no source.

### Part 3: the cluster's own rule does not care what the code does

```text
     rule 1             a write from a migrated node, mid-roll
A1   category (1)       refused (shipped)
A2   category (1)       no source
A3   category (1)       commits (derived)
A4   category (1)       no source
A5   category (1)       no source
B1   not compatible     commits (shipped, 1.18.86)
B2   not compatible     refused (shipped)
B3   not compatible     commits (derived)
B4   not compatible     no source
B5   not compatible     no source
C1   category (1)       commits (derived)
```

**A1 is the whole chapter in one row.** Adding a nullable column is the first
item of the first list, asks nobody anything, and still has its writes refused
for the length of the roll, because a member never drops a column it does not
have - decided 2026-10-12, strict, **shipped**. Rule 2 is indifferent to the
classification that rule 1 produces.

**B1 is the mirror.** Dropping a column is not compatible for readers and is
fine for the write path - *now*. Before the fix published 2026-10-13 it was the
reverse: the dropped column stayed in the tuple descriptor and the trigger sent
it, so no write to that table committed anywhere. The parenthesis in that row
is a release number, not a hedge.

Four rows say **no source**, and that is the honest answer rather than a gap in
the program. Nothing read for this chapter says what a write from a migrated
node does when the change was a new *table*, or a *widened* column whose value
no longer fits the un-migrated member's. Those are the rows a lab would settle.

### Part 4: the one shape no diff can see

```text
Invisible to any diff of two snapshots: A5, B5.
```

A snapshot holds no function, so a signature changed in place - one of the five
- is outside anything a diff can judge, and so is the compatible function
change beside it. **Shipped**, as the *Not judged* list of `sge/rollout.md`:
CHECK constraints, functions, triggers, a view's query, an index's expression
and WHERE. `after-breaking.yaml` therefore carries four of the five shapes and
not five, and that absence is the artifact.

### Part 5: three rules say yes and the data is still wrong

C1 - dropping a `NOT NULL` - is category (1), survives every deploy order, and
commits its writes. It also changes what an already shipped CSV file means: the
NULL escaping that lets a file tell an absent string from an empty one is
applied only to a nullable text column, so the word `NULL` that loaded as a
literal before the change loads as SQL NULL after it. And a data file's history
row is keyed by the file's name and skipped on an unchanged checksum, so the
file is never loaded again and two nodes that loaded it either side of the flip
keep different values. **Derived**: the conversion table is the author's
(`cap/p4old/07` section 1.1) and `sge/src/dbm_etl.rs` shows the escapability
still computed per column from the live catalog and the YAML at load time, but
no test covers the pair, and the ETL path is chapter 08's.

The last part of the output is five self-checks, which is how the program says
that the tables above are the rule's consequences and not a transcription:

```text
  ok   rule 1 picks out exactly the five named shapes
  ok   a rename and a signature change are the shapes no order rescues
  ok   a snapshot sees neither function change
  ok   the sixth case is rescued by every order and still wrong
  ok   rule 2 refuses a write for a change rule 1 calls safe
```

## How to run it

The half that was run:

```sh
python3 classify.py
```

No arguments, no files, no network, and it prints 116 lines ending in `all
checks passed`. A `FAIL` line would mean the rule as encoded no longer has the
consequence the chapter claims, and is worth more than anything else here.

The half that was not:

```sh
sge --diff_before=before.yaml --diff_after=after-compatible.yaml diff
sge --diff_before=before.yaml --diff_after=after-breaking.yaml diff
sh diff.sh                       # the same two, plus the staging sequence
SRC=../path/to/migration CFG=staging.cfg sh diff.sh
```

Phase 1 of `diff.sh` needs no database at all. Phase 2 is the four commands of
`sge/README.md`, *A migration's diff file (2.6)* - snapshot, migrate, snapshot,
diff - against a staging database, which is where `sge/rollout.md` says a
roll's diff file comes from.

## What to look for when `diff.sh` is run

- **`compatible: true` for `after-compatible.yaml`**, with `added` naming
  `city_id` and nothing else. A1 is a column added to a table that was there
  before; `cities`' own columns are not listed as added, because the table is
  new.
- **`compatible: false` for `after-breaking.yaml`, with four lines and not
  three.** The drop, the rename read as a drop and an add, the `NOT NULL` set
  and the narrowed type. If the rename produces one line rather than two, the
  verdict's own statement that a rename is a drop and an add has changed.
- **Nothing anywhere about a function.** Both files are silent on A5 and B5.
  That silence is the finding, not an omission to be fixed.
- **The verdict on standard error as well as in the document.** A CI reads the
  file, a person reads the log; `ex/p2/08-diff-verdict/` is where that split is
  asserted.
- **Disagreement with part 1 of `classify.py`.** The checklist and the tool
  should agree on the eight shapes both can see. A disagreement means one of
  the two is out of date, and the sources named below say which.

## What it cannot show

- **Nothing in this directory is a cluster, and nothing in it is a measurement.**
  `classify.py` models the rule as three sentences from the sources; it runs no
  product code, opens nothing, and times nothing. Its tables are consequences
  of the rule, and a lab would be needed to find the rule wrong.
- **It cannot answer its own right-hand column.** Every question in part 1 is
  about deployed application code. No program in this book answers one, and
  `sge` does not either: the documentation says so in those words, because
  whether a column is still read is a fact about application code and not about
  the database.
- **Four rows of part 3 say `no source`.** The write behaviour of an added
  table, a widened column and a function change during a window is not written
  down anywhere read for this chapter. The chapter lists the magnitude of the
  window - how many writes fail, for how long - among what has to be verified
  before publication, and nothing here supplies it.
- **It does not reach the plan.** No verdict appears on the plan-review-apply
  path today: compatibility is left to the reviewer and a contract step reads
  like any other statement, which is a recorded gap (`sge_worker.md` section
  12, gap 7) and **not built**. `ex/p2/10-plan-page/` is the artifact a
  reviewer actually gets.
- **`before.yaml` and the two after files were written for the book.** They are
  in the shape `sge snapshot` writes - the mark comment first, then `source`,
  then the schemas - but they were not taken off a database. The snapshots that
  *were* produced by a real run and diffed in CI are `sge/e2e/roll/`, step D1 of
  `sge/e2e/run.sh`, and `ex/p2/08-diff-verdict/` carries them verbatim.
- **The sixth case is not exercised.** Part 5 is read off the loader's source
  and the author's table; no CSV is loaded here, either side of a flip.
  `ex/p2/07-null-spellings/` is the escaping itself.

## Source

`yt-cluster/sge_worker.md` section 0 for the one rule and section 6 for its
long version: both categories in the words part 1 uses, the five shapes, the
statement that `sge` cannot make the classification, expand and contract, and
the write rule of part 3 with its refusal text. Section 9 for the agent's
invariant that a migration is never assumed compatible and for the
classification stated in the report before a roll. Section 12, gap 7, for
nothing on the plan path carrying the verdict.

`sge/README.md`, the *Migrations rolled this way must be backward compatible*
notice, for the same two categories and four of the five shapes in the tool's own
voice, and *A migration's diff file (2.6)* for the four commands `diff.sh` phase
2 runs. `sge/rollout.md`, *Built in sge (2.6.0, 2026-12-01, published
2026-12-02)*, for the verdict's rules, for widening as the rules define it, and
for the *Not judged* list that part 4 rests on; `sge/version.md` line 1 for the
version. `schema_guard/agent.md` for the generator's mirror of two of the five
- a narrowed type refused unless `with_size_cut`, `NOT NULL` never added to an
existing column.

`yt-cluster-lite/tests/release-notes/1.18.86.md`, published 2026-10-13, for the
strict no-drop decision of 2026-10-12 under *Changed* and for the
dropped-column defect under *Fixed*, whose code is
`yt-cluster-lite/ytpgc/src/yt_cluster.c` - the comment there records the failure
mode part 3's B1 row cites.

`cap/p4old/04` for backward compatibility as the absence of incompatible
changes on a single database, with renames and string-to-number conversions
excluded by name and widening called acceptable, and `cap/p4old/07` section 1.1
for the NULL conversion table of part 5. `sge/src/dbm_etl.rs`
(`is_str_escapable`, `unesc_null`, and the column sets built from both the live
catalog and the YAML) for that table still describing the current build.

Chapter 2.11 for the argument. `ex/p2/08-diff-verdict/` for the tool's verdict
as a CI-run test asserts it, `ex/p2/08-what-a-snapshot-keeps/` for the list part
4 depends on, `ex/p2/11-three-rolls/` for the way out of B1, B3 and B4,
`ex/p2/11-write-asymmetry/` for part 3 at its smallest on a real cluster, and
`ex/p2/07-null-spellings/` for the escaping of part 5.
