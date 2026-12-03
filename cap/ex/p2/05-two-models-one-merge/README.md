# 05-two-models-one-merge - a column each, and where the clash is caught

**Class: Verified** for case C - `yaml/base.yaml`, `yaml/alise.yaml` and
`yaml/john-end.yaml` are byte copies of `sge/docs/S1_0__schema.yaml`,
`S1_0__schema_alise.yaml` and `S1_0__schema_john.yaml`, which case E2 of
`sge/e2e/run.sh` merges with `git merge-file`, deploys with `sge` and asserts
the column list of, on every push and once a day
(`sge/.github/workflows/e2e.yml`); run `46928947673` of 2026-12-02 passed with
51 assertions and none failed, four of them that case. Cases A, B and D are
**Simulated**: their branch files are variations written here, `merge.sh` is a
self-contained program with no database and no `sge` in it, run on the authoring
machine with `SGE_SRC` set, and the output below is its real output. The merges
it performs are real three-way merges, by `diff3 -m` rather than by git, over
the files in `yaml/`; what they are evidence about is a text merge, never the
product's code.
`sql/`, `run.sh` and the clash at deploy time need a PostgreSQL and were **not
run**: they show no output at all.
**Requires:** `diff` and `diff3` for `merge.sh` - no arguments, nothing else.
`SGE_SRC` pointing at a checkout of `sge` for its two diffs against
`sge/docs/`; without it those two lines say they were skipped. For `run.sh`,
`psql`, the `sge` binary, a database you may create a schema called
`test_schema` in, and the four connection lines of `sge.cfg`. No cluster, no
container runtime.

**Chapter:** 2.05, *Mixing declarative and imperative*
**Supports:** the section *Two developers, one column each* - that the
declarative half's merge argument is a text-merge argument, that the
same-name-different-type clash is visible while the change is being merged and
invisible as two scripts, and the precise form of the claim: what the
declarative half buys is not that the error is caught, it is that it is caught
by a merge rather than by a deployment.

## What it shows

**The repository's own merge case, and three of these files are it.**
`sge/docs/` ships a base `S` file, two developers' changes as two branches of
it, and the same two changes as one `ALTER TABLE ... ADD COLUMN` script each.
Each branch adds one column entry to the base and changes nothing else: alise
`name varchar(60)` after `id`, john `code varchar(3)` after the last column of
the same table.

`yaml/base.yaml`, `yaml/alise.yaml` and `yaml/john-end.yaml` are **byte
copies** of those three, which the run below diffs against `sge/docs/` when
`SGE_SRC` is set. So **case C is the shipped pair**, and case E2 of
`sge/e2e/run.sh` merges those same three files with `git merge-file`, deploys
the merge with `sge` and asserts that `test_table` comes out `id,name,tr,code` -
the column list case C's clean merge produces here. The other branch files are
variations written for this directory: `yaml/john.yaml` moves john's column to
the front, and the two clash files change its name and its type.

**Four merges, and the result does not depend on what was declared.** This is
the part worth running rather than asserting:

| case | the two changes | the merge |
|---|---|---|
| A | a column each, in two different tables | clean |
| B | a column each, same table, both after `id` | conflict |
| C | the same two columns, same table, opposite ends of the list | clean |
| D | the same column name, `varchar(60)` against `text` | conflict |

Cases B and C are **the same two columns**. The only difference is where in the
list each author put theirs, and that decides whether a human is asked
anything. The author's own worked comparison of the two edited files is
labelled a merge conflict, which is case B; case C is the same change arriving
quietly. So the declarative half does not catch a clash because it is
declarative - it catches it when, and only when, both authors edit the same
lines of one file.

And the one of the four that CI asserts is the quiet one. The repository's two
branches put their columns at opposite ends, so the pair case E2 merges and
deploys is case C, not the case B the article's figures show. What is tested is
that a clean merge of one declaration really does deploy with both columns; that
a conflicting merge stops a reviewer is still an argument about text.

**And case D is the chapter's claim, held to its exact shape.** Two authors
declaring the same column name with different types is not admissible. Merged
into one declaration the two entries sit on adjacent lines of one hunk, so the
clash is in front of whoever resolves it, before anything reaches a database.
Written as two scripts there is no text conflict at all - two files, each one
line, neither aware of the other - and the first notice is the second script
failing in a deployment that has already recorded the first.

**What the loader would catch is a different question**, and it is already
answered elsewhere: a merge that puts both entries into one table is a repeated
column name, refused at load with the file, the table and the column's
position. `ex/p2/03-merge-clash/` has that refusal and the three merge
mistakes it does not catch. This directory is about the merge, not the load.

**One thing the two shipped `V` scripts do that nothing else here does.**
`sge/docs/V1_0__schema_alise.sql` and `V1_0__schema_john.sql` are both at
version 1.0, and a scanned file is stored under a key that compares on the
semantic version alone: `FileVersion`'s `PartialEq` and `Ord` in
`sge/src/dbm_files.rs` compare `self.v` and nothing else, and the scan does
`schema.versions.insert(FileVersion::new(vv, key), file_name)` into a
`BTreeMap`. So **two `V` files at one version are one entry**, and the second
one scanned replaces the first. That is **derived** from those two impls and
that insert, and no test exercises it. Case E2 does reach this directory, and it
reads the three YAML files only - the two `V` scripts are not in it, and
`sge/docs/` has no `test.sh` of its own, so E1's example sweep does not reach it
either. The scripts in `sql/` here are
at 1.1 and 1.2 for that reason - which is also how the article writes them,
`V1_1__schema_alise.sql` and `V1_2__schema_john.sql`. It belongs on the
chapter's verify-before-publication list: of the four files in `sge/docs/` that
a reader is invited to compare, the two the harness never loads are the two that
collide.

## `merge.sh`, as run

```
========================================================================
The base, which is in the database already
========================================================================

  yaml/base.yaml is a byte copy of sge/docs/S1_0__schema.yaml.
  test_schema.test_table holds id and tr; test_ref_table holds id
  and test. Two developers each want one more column.

========================================================================
THE TWO BRANCHES, CHECKED AGAINST THE REPOSITORY
========================================================================

  sge/docs/ ships the two developer files as two branches: alise
  adds name varchar(60) after id, john adds code varchar(3) at the
  end of the same table. Three files here are byte copies of them -
  yaml/base.yaml of the base, yaml/alise.yaml of alise's branch,
  yaml/john-end.yaml of john's - so CASE C below is the repository's
  own pair, and case E2 of sge/e2e/run.sh merges and applies exactly
  those three files in CI. The other branch files are variations
  written here: john.yaml moves john's column to the front, and the
  two clash files change its name and its type.

    ok: yaml/base.yaml is a byte copy of sge/docs/S1_0__schema.yaml
    ok: yaml/alise.yaml is a byte copy of sge/docs/S1_0__schema_alise.yaml
    ok: yaml/john-end.yaml is a byte copy of sge/docs/S1_0__schema_john.yaml

========================================================================
CASE A - a column each, in two different tables
========================================================================

  Alice edits test_table, John edits test_ref_table.

    alise.yaml adds
                      name: name
                      type: varchar(60)
                  - column:
    john-ref.yaml adds
                  - column:
                      name: test2
                      type: varchar(20)

    diff3 -m yaml/alise.yaml yaml/base.yaml yaml/john-ref.yaml   (exit 0)
    ok: clean, as expected
    the merged column list:
      id
      name
      tr
      id
      test
      test2

========================================================================
CASE B - a column each, in the same table, at the same place
========================================================================

  Both put their column directly after test_table.id - which is what
  anyone does who is adding a column to the front of a list. This is
  the comparison the author's own article labels a merge conflict.

    alise.yaml adds
                      name: name
                      type: varchar(60)
                  - column:
    john.yaml adds
                      name: code
                      type: varchar(3)
                  - column:

    diff3 -m yaml/alise.yaml yaml/base.yaml yaml/john.yaml   (exit 1)
      <<<<<<< yaml/alise.yaml
                      name: name
                      type: varchar(60)
                  - column:
      ||||||| yaml/base.yaml
      =======
                      name: code
                      type: varchar(3)
                  - column:
      >>>>>>> yaml/john.yaml
    ok: conflict, as expected

  yaml/merged.yaml is one resolution of that hunk - alise's column,
  then john's, both after id. Its column list:
    ok: id,name,code,tr - the shipped pair comes out id,name,tr,code
    Same two columns, a different order. The order is the whole of
    what the person resolving the conflict decided.

========================================================================
CASE C - a column each, in the same table, at opposite ends
========================================================================

  The same two columns. Alice's goes after id, John's after the last
  column of the same table. The declarations are the same; only the
  line numbers differ. These two files are the shipped pair.

    alise.yaml adds
                      name: name
                      type: varchar(60)
                  - column:
    john-end.yaml adds
                  - column:
                      name: code
                      type: varchar(3)

    diff3 -m yaml/alise.yaml yaml/base.yaml yaml/john-end.yaml   (exit 0)
    ok: clean, as expected
    the merged column list:
      id
      name
      tr
      code
      id
      test
    ok: test_table is id,name,tr,code - the list case E2 asserts after applying it
    Case E2 of sge/e2e/run.sh merges these same two files with
    git merge-file, deploys the result with sge and asserts that
    column list on a real database. Nothing here deploys anything.

========================================================================
CASE D - the same column name, two different types
========================================================================

  Alice's file is byte-identical to case B's: her change did not
  change. John declares the same name as text.

    alise-clash.yaml adds
                      name: name
                      type: varchar(60)
                  - column:
    john-clash.yaml adds
                      name: name
                      type: text
                  - column:

    diff3 -m yaml/alise-clash.yaml yaml/base.yaml yaml/john-clash.yaml   (exit 1)
      <<<<<<< yaml/alise-clash.yaml
                      name: name
                      type: varchar(60)
                  - column:
      ||||||| yaml/base.yaml
      =======
                      name: name
                      type: text
                  - column:
      >>>>>>> yaml/john-clash.yaml
    ok: conflict, as expected

  Both types are in one hunk, on adjacent lines, in a file nobody can
  commit until somebody chooses. Whether the tool would have caught it
  is a separate question: a merge that put both into one table is a
  repeated column name, which the loader refuses by position -
  ex/p2/03-merge-clash/ has that refusal.

========================================================================
THE SAME TWO CHANGES AS TWO SCRIPTS
========================================================================

  sql/V1_1__schema_alise.sql and sql/V1_2__schema_john.sql:

    sql/V1_1__schema_alise.sql
      alter table test_schema.test_table add column name varchar(60);
    sql/V1_2__schema_john.sql
      alter table test_schema.test_table add column code varchar(3);

  There is no common file, so there is nothing for a three-way merge
  to be three-way about. Each branch adds a file the other does not
  have; a merge takes both and reports nothing.

    diff of the two, which is the whole of what a reviewer can hold
    side by side:
      1c1
      < alter table test_schema.test_table add column name varchar(60);
      ---
      > alter table test_schema.test_table add column code varchar(3);
    ok: two files, no overlap, no conflict possible

  And the clash, written the same way:

    sql/V1_1__schema_alise.sql
      alter table test_schema.test_table add column name varchar(60);
    sql/V1_2__schema_john_clash.sql
      alter table test_schema.test_table add column name text;

    both declare a column called name. As text they do not overlap:
    ok: no text conflict - the clash is invisible until the second script runs

========================================================================
WHAT CAME OUT OF IT
========================================================================

  the declaration, one file:
    - two tables                 merged, silently
    - one table, same place      CONFLICT, resolved by a human
    - one table, opposite ends   merged, silently - the shipped pair
    - the same name twice        CONFLICT, both types in one hunk

  two scripts, two files:
    - every case above           no conflict, ever

  So the declarative half does not catch a clash because it is
  declarative. It catches it because both authors are editing the
  same lines of the same file, and it catches it in a merge rather
  than in a deployment. Where in the file they are editing decides
  whether anything is caught at all - cases B and C are the same two
  columns and only one of them stops.

all 11 checks as expected
```

## How to run it

```sh
sh merge.sh                            # needs diff and diff3, nothing else
SGE_SRC=/path/to/sge sh merge.sh       # ...and checks against sge/docs/

# the live half, which was not run for the book
$EDITOR sge.cfg                        # the four connection lines
sh run.sh                              # four runs; it stops twice for input
```

`merge.sh` writes nothing: `diff3 -m` prints the merged text and it is read,
not kept. `run.sh` stages three work directories, prints every command before
running it, and asks you to drop `test_schema` between the halves, because the
two models must not meet the other's leftovers.

## What to look for

- **Case B's hunk against case D's.** They have the same shape. A reviewer
  resolving case B is choosing an order; resolving case D is choosing a type,
  and nothing in the markers says which of the two is in front of them.
- **Case C merged silently.** Two authors, one table, no question asked. The
  merge argument is about lines, not about tables, and this is the line of the
  output that says so. It is also the shipped pair, and the one case with a
  green CI assertion under it.
- **The three `ok:` lines under THE TWO BRANCHES.** They are what makes case C
  the repository's case and not this book's: base, alise and john, byte for
  byte against `sge/docs/`. Without `SGE_SRC` they say they were skipped, and
  then case C is only this directory's claim.
- **Case C's column list against `yaml/merged.yaml`'s.** `id,name,tr,code`
  against `id,name,code,tr`. The same two columns either way; which order a
  database ends up with is decided by a person resolving case B's hunk, and in
  case C by nobody.
- **The `diff` under THE SAME TWO CHANGES AS TWO SCRIPTS.** It is a diff of two
  files that are not versions of each other, which is the only comparison the
  imperative half offers a reviewer. Nothing in it is a conflict, in either
  the clean case or the clash.
- **In `run.sh` run 3, which script is recorded `ok`.** `V1_0` and `V1_1`
  succeed and `V1_2` fails, so the database is left holding half the change,
  and the next migration will try `V1_2` again. The merge model has no such
  state: the conflict happened before anything ran.

## What it cannot show

- **No `git merge` was run.** The merges are `diff3 -m`, the classic three-way
  merge. git's own merge driver is xdiff-based and usually agrees on cases
  this small, but it is not the same program, and nothing here ran it. Neither
  did anything run git at all.
- **The files are written as a merge would leave them, except where they are
  not.** `yaml/base.yaml` is a byte copy of the shipped base. The six branch
  files are generated from it by inserting one column entry each, so each
  branch really does touch one place - which is what makes the merges
  meaningful. They are still this book's files and not two developers'.
- **Four cases are a choice, not a survey.** Same table or not, same place or
  not, same name or not. Nothing says these are the only four or the most
  likely ones, and the three merge mistakes that produce a *correct* file are
  `ex/p2/03-merge-clash/`'s.
- **The clash at deploy time is not shown.** What PostgreSQL says when the
  second script adds a column that is already there, and what `sge` records
  for it, is `run.sh`'s to answer, and `run.sh` has not been run. No message
  text appears here.
- **The cost of a script per ticket is not weighed here.** Three files against
  one is visible in `sql/` against `yaml/`, and the argument is chapter 2.02's.
- **No measurement of either model.** Nothing counts conflicts resolved,
  mistakes caught in review, or deployments failed, in this book or in the
  sources. The review argument for a hybrid leaning declarative is a **design
  position** and stays one.

## Source

`sge/docs/` is the merge case as the repository ships it:
`S1_0__schema.yaml` the base, `S1_0__schema_alise.yaml` and
`S1_0__schema_john.yaml` the two files its README calls two developers'
changes, a column each, and `V1_0__schema_alise.sql` and
`V1_0__schema_john.sql` the same two changes as versioned SQL - which that
README calls the reviewed, signed-off way. That each of the two YAML files adds
one column entry to the base and changes nothing else is read off the three
files themselves, by `diff`: alise adds `name varchar(60)` (md5
`e0f72415...`, 842 bytes), john adds `code varchar(3)` (md5 `317935d6...`, 841
bytes), and the base (md5 `8b94c0df...`) has neither. **Shipped** as an
artefact, and the three `ok:` lines of the run above are this directory's
copies checked against it. The pair reads that way because of the release: the
2.6.0 note's *Fixed* list has `docs/`'s two schema files each adding their own
column to `S1_0__schema.yaml` so that their merge shows a merge, and case E2 is
that fix's regression test. `yaml/merged.yaml` is this directory's own file,
one resolution of case B's hunk - `id,name,code,tr` - and not a copy of
anything shipped. The directory has no `test.sh`, so E1's example sweep does
not reach it; E2 does.

That the format aggregates changes from multiple committers and tolerates the
order they execute in is `schema_guard/yaml.md`. **Asserted** there, with the
merge itself belonging to whatever version control the team already has.

The worked case is the author's first article, `cap/p4old/01`: the base file,
Alice adding `name`, John adding `code`, the comparison of the two edited files
labelled **merge conflict**, and the merged result - four figures, which are
screenshots of a document diff. The same article states that columns with the
same name and different types are not admissible, that this is easy to control
when all the changes are merged into one YAML file and harder with several SQL
files, and that `ADD COLUMN IF NOT EXISTS` exists while no `IF EXISTS` form of
`ALTER COLUMN` does. **Design position and worked practice**, undated,
predating the current code, with no measurement anywhere in it. The PostgreSQL
`ALTER TABLE` documentation is the **external** source for the last point.

That a repeated column name inside one table is refused at load, with the file,
the table and the column's position, is `schema_guard/src/utils.rs`
(`OrderedHashMap::append`) and `src/table.rs` (`Table::new`) - **shipped**, and
`ex/p2/03-merge-clash/` is where it is read off, together with the three
collisions that pass.

The version-key reading is `sge/src/dbm_files.rs`: `FileVersion`'s `PartialEq`
compares `self.v == other.v`, its `Ord` compares `self.v.cmp(&other.v)`, and
`load_dir` inserts each scanned file into a `BTreeMap` under
`FileVersion::new(vv, key)`. **Derived**, covered by no test. Chapter 2.02 and
`ex/p2/02-names/` own the file-name grammar this rests on.
