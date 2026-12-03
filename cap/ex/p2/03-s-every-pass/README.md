# 03-s-every-pass - the file is applied every time; the row records the outcome

**Class: Simulated** - `pass.py` is a self-contained program, no database and
no sge, run on the authoring machine, and the output below is its real output.
The artefacts beside it are a real run's input: `run.sh` puts the same four
passes past the tool itself, and it was **not run**, so no output is shown for
it.
**Requires:** Python 3 for `pass.py`, and nothing else. `run.sh` needs the
`sge` binary, `psql` and a PostgreSQL to connect to, with a database nobody
minds it creating a schema called `app` in - the authoring machine has none of
the three. Nothing cluster-specific, and no container runtime.

**Chapter:** 2.03, *Non-versioned schema control*
**Supports:** §In sge the version is a filter, and an S file runs on every pass
- that the script half consults the history and the schema half consults
nothing, that the row is written only when something changed and upserted with
a counter when it is, that its checksum is never read back, and that two schema
files whose versions parse equal are one key in the loader's map. And
§Change the file without changing the number, and nothing is left to go back
to, for what the row does not keep.

## What it shows

Four passes of one directory, and three different relationships with one
history table.

**Pass 1.** The file arrives. Two columns are created, something changed, so
the transaction commits and a row is inserted: `S`, version `1.0`, `times` 1,
and a checksum of the file's bytes.

**Pass 2.** The same file, the same database. The file is parsed again, the
catalog is read again, the diff is computed again, and it is empty. The
transaction is **rolled back** and no row is written - not even one saying the
file was looked at. So `executed_on` still says pass 1, and the row records the
last time the file *changed the database* rather than the last time anybody
deployed. The corollary is the one to carry: the absence of a row after a pass
is no evidence either way.

**Pass 3.** The file is edited in place and the number left alone. A column is
added, something changed, the transaction commits, and the row is updated in
place - `times` 2, a new `executed_on`, and the checksum overwritten with the
new file's digest. The old digest is gone, and while it was there nothing ever
compared it with anything.

**Pass 4.** Nothing to do again, and no row again.

At no point in any of the four was the history consulted to decide whether to
apply the file. The already-deployed set exists, the schema path is handed it,
and the schema path does not look at it. **Shipped**, in `deploy_all_schemas`
in `sge/src/lib.rs`: it steps through the file's schemas, the row-access
declarations, the foreign keys and the data load, and ends with one question -
did anything change.

### The same table, read by the other half of the tool

Part 4 of the program puts a `V` file and an `R` file at the same version
through the script path. They are gated by the history: a recorded checksum
that matches the file on disk means the script is not run again, and for an `R`
file a changed body makes it run. That is the rollback-like move the author's
third article grants a repeatable - make the recorded checksum differ and the
body deploys again. A schema file has no equivalent, because nothing is held to
compare.

**So the author's second article is one step off, and the chapter says so.** It
classes `S` as a changeable type that runs if it has not run or if its file
changed. The code applies a schema file on every pass whatever the history
holds; the history records the outcome rather than gating the run.

### Two files, one key

A schema file's key in the loader's map is its parsed version and nothing else:
`SchemaTableMap` is a `BTreeMap<FileVersion, ...>` and `FileVersion`'s
comparison is `self.v == other.v`. So `S1__first.yaml` and `S1_0__second.yaml`
are one key - `1` and `1_0` both parse to `1.0.0` - and the second one read
replaces the first. One of the two is never deployed and nothing reports it.
Which one survives is the order `fs::read_dir` returned, which is not
specified. **Derived** from those two types, and `two-at-one-version/` is the
directory that settles it against a real server.

One further step is **derived** and wants confirming or filing: a `BTreeMap`
replaces the value and keeps the key it already had, so the map ends up holding
the first file's version *string* beside the second file's content - and that
string is what the history row's `version` carries.

## `pass.py`, as run

```

==========================================================================
PART 1 - pass one: the file arrives, and the row records it
==========================================================================

    source_dir holds one file, S1_0__schema.yaml, version 1.0
    checksum of its bytes: rrsBTd5X8xVMfOido1Xsyg==

    pass 1
      the already-deployed set exists and says: nothing
      the schema path does not look at it.
      changed: app.orders.id, app.orders.total
      something changed -> COMMIT, and the row is inserted (id 1)

    the history after pass 1:
    id type ver   source             ok times checksum                 crt exe
    1  S    1.0   S1_0__schema.yaml  t  1     rrsBTd5X8xVMfOido1Xsyg== 1   1
    rows in all: 1

    the table:
      app.orders       id, total

==========================================================================
PART 2 - pass two: the same file, and no row at all
==========================================================================

    Nothing about the file or the database has changed. The file is
    parsed again, the catalog is read again, the diff is computed
    again, and it is empty.

    pass 2
      the already-deployed set exists and says: ['S1.0']
      the schema path does not look at it.
      nothing changed -> ROLLBACK, and no row is written

    the history after pass 2 - unchanged, every column of it:
    id type ver   source             ok times checksum                 crt exe
    1  S    1.0   S1_0__schema.yaml  t  1     rrsBTd5X8xVMfOido1Xsyg== 1   1
    rows in all: 1

    executed_on still says pass 1. So the row is the last time the
    file changed the database, and not the last time it was read -
    and the absence of a row after a pass is no evidence either
    way, because a pass that found nothing to do writes none.

==========================================================================
PART 3 - the file edited in place, the number left alone
==========================================================================

    A column is added to S1_0__schema.yaml. The file name does not
    change, so neither does the version.
    checksum of the new bytes: ZuIFF6X7uo8l6IRifQ9WIw==

    pass 3
      the already-deployed set exists and says: ['S1.0']
      the schema path does not look at it.
      changed: app.orders.note
      something changed -> COMMIT, and the row is updated (id 1)

    the history after pass 3:
    id type ver   source             ok times checksum                 crt exe
    1  S    1.0   S1_0__schema.yaml  t  2     ZuIFF6X7uo8l6IRifQ9WIw== 1   2
    rows in all: 1

    One row still. times at 2, executed_on at pass 3, and the
    checksum is the new file's. The old checksum is gone, and it
    was never compared with anything while it was there.

    Now try to answer, from the table above: what did version 1.0
    declare before pass 3? The row keeps a path, a version, a
    digest and an outcome. It does not keep the YAML. Nothing in
    this model holds the earlier declaration, and nothing in the
    product does either.

==========================================================================
PART 4 - the same history, read by the other half of the tool
==========================================================================

    A V file and an R file at version 1.0, through the script path
    this time, with the history as pass 3 left it.

    first run of each:
      V 1.0: run
      R 1.0: run

    the same two files again, unchanged:
      V 1.0: the recorded checksum matches - not run again
      R 1.0: the recorded checksum matches - not run again

    the R file's body edited:
      R 1.0: run

    and the S file, for comparison, with nothing changed in it or
    in the database:
      the already-deployed set exists and says: ['R1.0', 'S1.0', 'V1.0']
      the schema path does not look at it.
      nothing changed -> ROLLBACK, and no row is written

    the history now:
    id type ver   source             ok times checksum                 crt exe
    1  S    1.0   S1_0__schema.yaml  t  2     ZuIFF6X7uo8l6IRifQ9WIw== 1   2
    2  V    1.0   V1_0__index.sql    t  1     9sjNnrmgXhH7hihIEFCdkQ== 3   3
    3  R    1.0   R1_0__view.sql     t  2     6Q+BkEDqk6r0ecDZGGWs8w== 4   5
    rows in all: 3

    Three rows, three different relationships with the history.
    The V row gates its file: matched, not run. The R row gates
    its file too, and a changed body makes it run - which is the
    rollback-like lever the third article grants a repeatable. The
    S row gates nothing: its file was applied on every pass above,
    including the ones that wrote no row, and its checksum has
    never been read back by anything.

==========================================================================
PART 5 - two S files whose versions parse equal are one file
==========================================================================

    A directory with two schema files meant to be different:
      S1__first.yaml       version part '1'   parses as (1, 0, 0)
      S1_0__second.yaml    version part '1_0' parses as (1, 0, 0)
      S2__later.yaml       version part '2'   parses as (2, 0, 0)

    what the loader's map holds:
      key (1, 0, 0)  version string 1      file S1_0__second.yaml
      key (2, 0, 0)  version string 2      file S2__later.yaml

    Two of the three files are one key. The second read replaces
    the first, so S1__first.yaml is never deployed and nothing
    says so - there is no diagnostic for it, and the directory
    order that decided which one survived is fs::read_dir's.

    And the key that survived is the first file's version string,
    because the map keeps the key it already had and replaces only
    the value. So the history row would carry '1' while the file
    deployed is the one named 1_0. That last part is derived from
    the two types and wants confirming as intended or filing.

==========================================================================
what every pass did
==========================================================================

    schema passes:                   4
    of those, applied the file:      4
    of those, wrote a row:           2
    rows for the schema file:        1   (times 2)
    times the S checksum was read:   0

    The file is applied on every pass whatever the history holds.
    The history records the outcome rather than gating the run.

all assertions passed

```

## How to run it

```sh
python3 pass.py                    # needs nothing

# fill the four connection lines in sge.cfg first; it names no host
sh run.sh
```

`run.sh` walks the same four passes against a real database, then the
two-file-one-version directory, and reads `history.sql` after each. Pass 3
copies `edit.yaml` over `scripts/S1_0__schema.yaml`, which is the move the
example is about; the script keeps the original under `$TMPDIR` and puts it
back on exit, so the directory is left as it was found. `plan` is `migrate`'s
dry run and changes nothing; it connects before it reads a file, so it does not
run without a server.

## What to look for

- **Pass 2's rollback line in the tool's own output.** Not a message about
  having nothing to do - a rollback, because the transaction was opened and
  stepped through before the question was asked.
- **`times` after pass 2 and after pass 3.** Still 1, then 2. The counter
  counts the passes that changed something, not the passes.
- **`created_on` against `executed_on`.** `history.sql` prints both and their
  difference. A schema row whose two timestamps are far apart has been
  re-deployed; one whose timestamps are equal has not changed the database
  since the day it first did.
- **The checksum in pass 3's row.** It is the new file's. Nothing anywhere ever
  reads it back for an `S` row, so a changed schema file is not a refusal, not
  a warning and not a question - it is simply the next apply's input.
- **Which of `app.first_only` and `app.second_only` exists after the
  two-at-one-version run, and what the row's `version` says.** Two files, one
  key, no diagnostic.
- **What you would need in order to go back.** Read the row and list what it
  holds. It is a path, a version, a digest and an outcome. The declaration is
  not among them.

## What it cannot show

- **This is not sge.** `pass.py` has no connection, no `psql`, no transaction
  and no YAML parser: it is the four quotations at the head of the file -
  `deploy_all_schemas`'s commit-or-rollback, `StatementLog::deploy`'s history
  check, `persist_into`'s lookup and upsert, and the loader's map type -
  written out in Python. It is evidence about what those four imply together,
  and it is not evidence about the product's code.
- **The diff is modelled by its outcome, not its mechanism.** A real `S` deploy
  parses the YAML, loads the information schema in seven stages and compares
  them; the model keeps a list of column names per table and asks which are
  missing. What is shipped is the outcome - a row written only when something
  changed or the deploy failed. The means are not, and `ex/p2/03-absence/` has
  the repository's own worked diff, which CI asserts.
- **The `S` path's commit-or-rollback has no test.** `ex/p2/02-history/`
  models the same table from the same statements and says the same of them. The
  nearest thing to an assertion is the second run of cases S1 and M1 in
  `sge/e2e/run.sh`, which checks that a second pass over a directory applies
  nothing and that `--plan` after it names no file - the outcome, on SQLite and
  on MySQL, and not the branch: no case reads the history table back to see
  that the transaction rolled back and that no row was written. That it is
  right is read from the code.
- **Part 5 is derived, and its second half doubly so.** That two equal versions
  are one key follows from `FileVersion`'s `PartialEq` and the map's type.
  Which file survives depends on `fs::read_dir`'s order, which no source
  specifies; and that the surviving *key string* is the first file's follows
  from `BTreeMap::insert` keeping the key, which is the standard library's
  behaviour rather than anything the product states. `two-at-one-version/` is
  how to find out, and the answer belongs in the repository's tests rather
  than in a book.
- **No timings, and no `took_sec`.** The row carries one; nothing in any
  source states what it is measured over, so the model leaves it out.
- **The convention that answers all of this is not demonstrated.** Bumping the
  version keeps the earlier declaration addressable as a file. That it reverses
  nothing is **derived** - the generator emits no `DROP` - and what re-applying
  an earlier version with `--target` does once a later one has been applied is
  documented nowhere. The last block of `run.sh` states the move and does not
  pretend to have tested it.

## Source

That the schema half reads no history is `deploy_all_schemas` in
`sge/src/lib.rs`: it is handed the already-deployed set and never queries it,
tracks `do_persist` across the table pass, the row-access pass, the foreign-key
pass and the data load, rolls the transaction back when `do_persist` is false,
and calls `persist` only when it is true - **shipped**. That the script half
does the opposite is `StatementLog::deploy` in `sge/src/dbm_log.rs`, whose
first act is to look the file's `source_type||version` up in that set and
return early when the checksum matches - **shipped**.

The lookup, the update with `checksum = $5 ... times = times + 1`, and the
insert are `StatementLog::persist_into` in `sge/src/dbm_log.rs`, quoted at the
head of `pass.py` - **shipped**. That the checksum is `base64` of the file's
MD5 is `StatementLog::instance` in the same file, with
`a_script_checksum_is_the_base64_md5_of_its_bytes` asserting the encoding -
**tested**; `ex/p2/02-checksum/` cites the pinned digests. That for an `S` row
it is never read back is **derived** from the two paths above: the only reader
of a recorded checksum is `StatementLog::deploy`, and no schema file goes
through it.

That a version part is parsed with `_` read as `.`, that an empty part is
`0.0.0`, and that `--target` drops every file above it are
`FileFilter::parse_type` and `semver_parse` in `sge/src/dbm_files.rs` -
**shipped**, with
`flyway_file_names_parse` and `a_target_and_no_recursion_narrow_what_is_loaded`
asserting them (**tested**; `ex/p2/02-target/` and `ex/p2/02-names/` are those
two). That no example or test in either repository ships a version-less `S`
file is **derived** from a search of `sge/examples/`, `sge/tests/`, `sge/e2e/`
and `sge/docs/`.

That two schema files whose versions parse equal are one key is **derived**
from `SchemaTableMap` and `FileVersion`'s `PartialEq`, `Eq` and `Ord` in
`sge/src/dbm_files.rs`, none of which compares the name. No source states it
and no test covers it.

The second article's classification of `S` as a changeable type is the author's,
in `cap/p4old/02` - **asserted**, and corrected against the code above. The
rollback-like lever for a repeatable, and the margin note that a schema changed
without a number cannot be rolled back, are `cap/p4old/03` - **design
position**, and in no repository source.
