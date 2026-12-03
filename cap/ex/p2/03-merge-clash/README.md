# 03-merge-clash - one clash refused by name, three that are not

**Class: Simulated** - `merge.py` is a self-contained program, no database and
no YAML library, run on the authoring machine, and the output below is its real
output. The seven files in `files/` are its input and are also a real loader's
input: `run.sh` puts each one past the product itself, and it was **not run**,
so no output is shown for it. The class stays Simulated now that the product's
own end-to-end harness has landed, because what that harness asserts is the
clean merge, on the repository's own two files rather than on these seven: the
refusal this directory is named for, and the three collisions beside it, are
asserted by nothing, and the output below is still `merge.py`'s.
**Requires:** Python 3 for `merge.py`, and nothing else. `run.sh` needs the
`sge` binary, `psql` and a PostgreSQL to connect to - the authoring machine has
none of the three. Nothing cluster-specific, and no container runtime.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §The file is checked before anything reaches the database - that
a table's columns go into an ordered map which refuses a name it already holds,
that the table parser turns that refusal into an error naming the file, the
table and the column's position, and that this is the shipped half of the claim
that one declaration makes a same-name clash controllable. And the boundary
stated in the same breath: that is all it catches.

## What it shows

The merge argument and its limit, in one directory. Two authors each add a
column to one table; the declaration is text, so the merge is a text merge in
the version control the team already has, and the merged file is the next
apply's input. That is the author's first article's subject and the argument
chapter 06 works out.

**The clean merge is the whole case.** `files/alice.yaml` adds `name`,
`files/john.yaml` adds `code`, neither touches a line the other touched, and
`files/merged-clean.yaml` is what a text merge produces without a conflict to
resolve. One apply, two columns. No tool read both declarations and reconciled
them; nothing in the product merges anything.

**One kind of clash is refused, exactly and by position.** Both authors
happening to call their column `name` is a repeated key inside one table, and
the table's columns go into an ordered map that will not hold a name twice.
The refusal is at load, before any statement runs:

```
SG-E040 SG-E071 Duplicate name (column 4 of 4) on table: orders, found in file: files/clash.yaml
```

Two codes, because two layers: `SG-E071` is the map's, `SG-E040` is the table
parser's wrapper, and the wrapper is what makes the message usable - the file,
the table, and *column 4 of 4*, which is the line to open. **Shipped**, in
`schema_guard/src/utils.rs` and `src/table.rs`.

**Three other ways the same merge goes wrong produce a correct file.** This is
the section's second half and it is the one worth the directory:

| the file | what the merge did | what the tool says |
|---|---|---|
| `files/intent.yaml` | kept both authors' columns, which mean the same thing under different names | nothing; both are created |
| `files/dropped.yaml` | resolved a conflict by taking one side, losing the other's column | nothing; absence means unchanged |
| `files/wrong-side.yaml` | both edited one line; the resolution kept the narrower widening | nothing; a widening is applied |

Each is accepted by the validator, accepted by the parser, and applied. The
check is on a column's *name*, inside one table, inside one file. Everything
else a merge can get wrong is indistinguishable from a file nobody got wrong.

And one thing the estate does carry now, for the clean merge and for nothing
else: **the merge that works is asserted end to end.** The paired merge files
the product ships for the purpose, `sge/docs/S1_0__schema_alise.yaml` and
`S1_0__schema_john.yaml`, each add one column to `S1_0__schema.yaml` -
`name varchar(60)` and `code varchar(3)` - and case E2 of `sge/e2e/run.sh`
checks that one-column difference on each of them, merges the two with
`git merge-file` as a three-way merge, finds no conflict, applies the merge
with the tool and asserts that `test_table` comes out `id,name,tr,code`. That
much is **tested**: run `46928947673` of 2026-12-02, 51 assertions and none
failed. What no case reaches is the rest of this directory - the same-name
refusal above, and the three collisions beside it that pass unremarked.

## `merge.py`, as run

```

  Two authors, one table, a column each. The database holds the
  table as base.yaml declares it:
      app.orders.id     serial
      app.orders.test   varchar(20)

========================================================================
PART 1 - the merge that works, which is the argument
========================================================================

  files/alice.yaml
    Alice's branch: name varchar(60) added
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      name       varchar(60)
    the load is accepted. What the generator would then emit:
      add        name       varchar(60)

  files/john.yaml
    John's branch: code varchar(3) added
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      code       varchar(3)
    the load is accepted. What the generator would then emit:
      add        code       varchar(3)

  files/merged-clean.yaml
    the text merge of the two, no conflict to resolve
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      name       varchar(60)
      code       varchar(3)
    the load is accepted. What the generator would then emit:
      add        name       varchar(60)
      add        code       varchar(3)

    Two authors, two columns, one apply. Nothing merged the
    declarations: the version control they already have merged the
    text, and the merged text is the next apply's input.

========================================================================
PART 2 - the one clash the loader catches
========================================================================

  files/clash.yaml
    both added a column called name, with different types
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      name       varchar(60)
      name       text
    the load is refused, and nothing reaches the database:
      SG-E040 SG-E071 Duplicate name (column 4 of 4) on table: orders, found in file: files/clash.yaml

    The refusal names the file, the table and the column's
    position - 4 of 4 - which is the line to look at. It happens
    when the file is loaded, so no statement runs and the database
    is as it was. This is the shipped half of the claim that one
    declaration makes a same-name clash controllable.

========================================================================
PART 3 - three collisions that pass, and the boundary
========================================================================

  Each of the three below is a correct file. The loader accepts
  it, the validator accepts it, the apply succeeds, and nothing
  anywhere says what the merge lost.

  files/intent.yaml
    collision 1: two names for one quantity - total and amount
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      total      numeric(12,2)
      amount     numeric(12,2)
    the load is accepted. What the generator would then emit:
      add        total      numeric(12,2)
      add        amount     numeric(12,2)
      both created. Nothing relates them, so the table now
      carries two answers to one question.

  files/dropped.yaml
    collision 2: the merge took Alice's side; John's line is gone
    columns, in the order the file gives them:
      id         serial
      test       varchar(20)
      name       varchar(60)
    the load is accepted. What the generator would then emit:
      add        name       varchar(60)
      code is not in the file, so no statement is generated for
      it and no diagnostic mentions it. Absence means unchanged,
      and absence by accident looks exactly the same.

  files/wrong-side.yaml
    collision 3: both widened test; the merge kept the narrower
    columns, in the order the file gives them:
      test       varchar(80)
    the load is accepted. What the generator would then emit:
      alter      test       varchar(20) -> varchar(80)
      untouched  id         serial
      one line, one name, so there is no duplicate to refuse. The
      widening is applied and the database ends at 80. That 120
      was asked for is recorded nowhere. And note `id`: a partial
      declaration is the normal shape, so a one-column file is
      not a claim that the table has one column.

========================================================================
what the one check catches, and what it does not
========================================================================

  files checked:            7
  refused:                  1   (the same name twice)
  applied as written:       6
  of those, wrong:          3   (intent, dropped, wrong-side)

  The check is on the column's name, inside one table, inside one
  file. It is exact and it is narrow. Everything a merge can get
  wrong that is not a repeated name in one table is a correct
  file. Just one merged file is applied and asserted anywhere in
  the estate: the repository's own pair, merged as text and
  applied in case E2 of sge/e2e/run.sh, and that is the merge
  that works. This refusal and these three collisions are
  asserted nowhere.

all assertions passed

```

## How to run it

```sh
python3 merge.py                   # needs nothing

# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

`run.sh` stages one file at a time into a directory called `one/` as
`S1__orders.yaml`, because one repeated column name refuses the whole run - so
the six files that pass have to be loaded away from the one that does not. It
prints every command before running it, and removes `one/` at the end. `plan`
is `migrate`'s dry run and changes nothing; it connects before it reads a file,
so it does not run without a server.

The two branches as the product ships them, for comparison:

```sh
cat sge/docs/S1_0__schema_alise.yaml sge/docs/S1_0__schema_john.yaml
diff sge/docs/S1_0__schema_alise.yaml sge/docs/S1_0__schema_john.yaml
```

## What to look for

- **The two codes in one message.** `SG-E071` says what went wrong,
  `SG-E040` says where. A tool that printed only the first would be telling you
  that a column is repeated in a file you have not identified.
- **Column 4 of 4, not column 3.** The position is the *second* occurrence, the
  one the map refused - the line to delete, not the line to keep. Which of the
  two the author wanted is not a question the tool has an opinion on.
- **`files/dropped.yaml` produces one statement and no warning.** Hold it
  beside `files/merged-clean.yaml` and the difference is one block of four
  lines. Nothing in either run would tell you which one you applied.
- **`files/wrong-side.yaml` declares one column and the table keeps three.**
  That is absence meaning unchanged, working exactly as it should, and it is
  also what hides the lost widening.
- **The counts at the end.** Seven files, one refusal. The refusal is real and
  it is narrow, and the chapter claims no more for it than that.

## What it cannot show

- **This is not schema_guard.** `merge.py` has no YAML parser, no validator and
  no database in it: it is a line reader over seven files of one fixed shape,
  the ordered map's `append` and the table parser's message template written
  out in Python, and the smallest diff those files need. It is evidence about
  what one declaration per table implies for a text merge. It is not evidence
  about the product's code, and the `Source` section below says which of the
  cited lines a test covers.
- **The diff model is far narrower than the real one.** It handles a column
  added, a `varchar` widened, a `varchar` narrowed and a column not named. The
  real comparison is `analyze_type_change` in `schema_guard/src/table.rs`, with
  compatible, size-extension, size-reduction and incompatible cases and the
  options that gate them; chapter 05 is where that belongs.
- **The validator was not run on any file.** A real load validates the document
  against `src/schema.yaml` before the table parser sees it, so a file this
  model accepts and that validator would refuse is outside the model. The
  unknown-key refusal is `ex/p2/01-liquibase-keys/`.
- **No merge was performed.** The seven files are written as a merge would
  leave them. No `git merge` ran here, and no tool merged declarations - that
  is the point, but it does mean `files/merged-clean.yaml` is an assertion
  about what a text merge does to those two files, not a transcript of one.
- **The three collisions are a choice, not a survey.** They are the three the
  chapter names. Nothing says they are the only three, or the most likely.
- **The refusal has no test.** Not in `schema_guard`, not in `sge`, and not in
  sge's end-to-end harness either: case E2 merges two files that do not clash
  and applies the result, and asserts nothing about a refusal. The code path is
  shipped and read; no assertion anywhere exercises it.

## Source

The ordered map that refuses a repeated name is `OrderedHashMap::append` in
`schema_guard/src/utils.rs`, and its message `utils.duplicate` -
`"SG-E071 Duplicate %{name}"` - is `schema_guard/locales/table.yml`. The
wrapper is `Table::new` in `schema_guard/src/table.rs`, message `table.column`
- `"SG-E040 %{err} (column %{index} of %{count}) on table: %{table}%{in_file}"`
- with `table.in_file`, `", found in file: %{file}"`, in the same locale file;
the file named is the one the scan carries, passed down from `Schema::append`
in `src/schema.rs`. All **shipped**. The index is the counter that function
keeps over the column list, incremented after each entry that carries a name,
so the position reported is the second occurrence. No test in either
repository asserts this message or this refusal, which is why this example is
Simulated and not Verified.

That absence means unchanged, so a column a merge dropped produces no statement
and no diagnostic, is the first of the crate's two rules -
`schema_guard/agent.md` §What it is - and the diff loop in
`schema_guard/src/table.rs` - **shipped**; `ex/p2/03-absence/` has the
repository's own worked case, which CI asserts. That a widened `varchar` is
applied without an option, and a narrowed one refused without `with_size_cut`,
is `analyze_type_change` and the `TypeChange` arms around it in the same file -
**shipped**.

That one declaration makes a same-name clash controllable, and that a text
merge in existing version control is the answer to two authors changing one
schema, is the author's first article in `cap/p4old/` - **design position**,
with the refusal above as its shipped half. The two branch files the product
ships for it are `sge/docs/S1_0__schema_alise.yaml` and
`S1_0__schema_john.yaml` with `sge/docs/README.md`; that each adds one column to
the base declaration, `name varchar(60)` against `code varchar(3)`, is
**tested** - case E2 of `sge/e2e/run.sh` under
`sge/.github/workflows/e2e.yml`, run `46928947673` of 2026-12-02. The directory
still has no `test.sh`, so case E1's example sweep does not reach it; E2 reads
it directly instead. That no test suite in either repository exercises a merged
file is **derived** from a search of `sge/examples/`, `sge/tests/` and
`schema_guard/tests/`, and E2 is the one place a merged file is applied at all.
