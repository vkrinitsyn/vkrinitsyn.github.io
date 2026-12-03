# 01-checksum-clear - clearing a checksum, and the type it does nothing for

**Class: Simulated** - `checksum.py` is a self-contained program, no database,
run on the authoring machine, and the output below is its real output.
`clear.sql` needs a PostgreSQL with a history table in it, was **not run**, and
shows no output.
**Requires:** Python 3 for `checksum.py`. `clear.sql` needs the `sge` binary,
`psql`, a PostgreSQL to connect to, and one `migrate` already behind it so the
history has rows - none of which the authoring machine has.

**Chapter:** 2.01, *The industry standard, and what is kept*
**Supports:** the second refusal - no UNDO, and clearing a checksum instead -
and the sharpest fact in the chapter's own summary: the product page calls a
changed checksum a hard stop, and on the PostgreSQL path that refusal is off
unless it is turned on.

## What it shows

Two claims travel together in the sources and are true of different things.

The **property**: a script's checksum is the base64 of its MD5, recorded on that
script's history row, and immutability is enforced - a version already applied
under a different checksum is "a hard stop, not a warning". The digest is
**tested**, against the digests of known byte strings; the hard stop is the
product page's, **asserted** there without a setting beside it.

The **practice**: when a function's body has to go back to what it was, clear
the checksum on its history row and the next `migrate` re-deploys whatever the
file now holds. That is the author's, and it is what answers Flyway's `repair`
and Liquibase's `clearCheckSums` - there is no `repair` subcommand here.

`checksum.py` writes the deciding function out as a table and the two claims
come apart in it. Part 1 recomputes the four digests the product's own test
pins, from Python's `hashlib`, which is what that test says it is pinned to.
Part 2 runs the same four history states past three script types with the
setting off and on. Part 3 applies the practice.

The finding is the row that is the same in both columns and the cell that is
not. Clearing a checksum works on a repeatable script - a moved digest is
exactly its trigger. On a versioned or pre-deploy script the digest is not what
decides anything: with the setting off the script is passed over in silence,
with it on the run stops, and clearing the row's checksum moves neither. For
those two the row has to be removed, which is a different act - it drops the
record that the script ever ran. That difference is **derived** from
`StatementLog::deploy`, not stated in any source.

The other cell worth the stare is the default. `V` or `P`, bytes changed,
`checksum=false`: nothing run, nothing said, and the history still carrying the
old digest. Both halves are **tested**, by one test asserting the refusal with
the setting on and the silent pass with it off.

## `checksum.py`, as run

```

==========================================================================
PART 1 - the digest, against the four values the test pins
==========================================================================

  file                          bytes  base64 of its MD5          pinned
--------------------------------------------------------------------------
  an empty file                     0  1B2M2Y8AsgTpgAmY7PhCfg==   ok
  select 1; and a newline          10  BkL3/eWtxebpRk2UNMGIew==   ok
  exactly two 1 KiB buffers      2048  FXapTWyzNN0SbLHCfxng8g==   ok
  two buffers and a part         2304  E2ZUZ2tK7X7V3//4rVjvNg==   ok
--------------------------------------------------------------------------

  Four for four. The digest is not the product's own invention and
  not a CRC: it is MD5, base64-encoded, over the file's bytes, so
  any language with an md5 can compute what a history row should
  hold. The test says it is pinned to Python's hashlib precisely so
  that a change of MD5 crate cannot make every applied script read
  as modified.

==========================================================================
PART 2 - the same four states, per script type
==========================================================================

  the history row            type           checksum=false           checksum=true
----------------------------------------------------------------------------------------------
  no row at all              R  repeatable  run again                run again
                             V  versioned   run again                run again
                             P  pre-deploy  run again                run again
----------------------------------------------------------------------------------------------
  row, ok, same checksum     R  repeatable  skipped, nothing run     skipped, nothing run
                             V  versioned   skipped, nothing run     skipped, nothing run
                             P  pre-deploy  skipped, nothing run     skipped, nothing run
----------------------------------------------------------------------------------------------
  row, ok, checksum differs  R  repeatable  run again                run again
                             V  versioned   skipped, nothing run     SGE-E305, the run stops
                             P  pre-deploy  skipped, nothing run     SGE-E305, the run stops
----------------------------------------------------------------------------------------------
  row, ok, checksum cleared  R  repeatable  run again                run again
                             V  versioned   skipped, nothing run     SGE-E305, the run stops
                             P  pre-deploy  skipped, nothing run     SGE-E305, the run stops
----------------------------------------------------------------------------------------------
  row, the run failed        R  repeatable  run again                run again
                             V  versioned   run again                run again
                             P  pre-deploy  run again                run again
----------------------------------------------------------------------------------------------

  Read the last column down. The setting changes one thing only:
  whether a changed immutable script stops the run or is passed
  over in silence. It changes nothing about a repeatable script,
  which re-runs on a moved checksum by design, and nothing about a
  row whose run failed, which is not read at all.

  The silent cell is the one worth staring at: V or P, the bytes
  changed, the setting off - nothing run, nothing said, and the
  history still carries the old digest. That is the default.

==========================================================================
PART 3 - clear the checksum, and the type it does nothing for
==========================================================================

  The practice: a function's body has to go back to what it was, so
  the operator clears the checksum on its history row and lets the
  next migrate deploy whatever the file now holds.

  R repeatable  checksum=false
      before clearing:  run again
      after clearing:   run again                (mutable: a moved checksum is the trigger)
      the practice:     works

  V versioned   checksum=false
      before clearing:  skipped, nothing run
      after clearing:   skipped, nothing run     (immutable, and the setting is off)
      the practice:     does nothing the clearing caused

  V versioned   checksum=true
      before clearing:  SGE-E305, the run stops
      after clearing:   SGE-E305, the run stops  (immutable, and the bytes changed)
      the practice:     does nothing the clearing caused

  P pre-deploy  checksum=false
      before clearing:  skipped, nothing run
      after clearing:   skipped, nothing run     (immutable, and the setting is off)
      the practice:     does nothing the clearing caused

  So the sentence 'clear the checksum and it re-deploys' is true of
  a repeatable script and false of a versioned or pre-deploy one.
  For those two the clearing is not a smaller version of the same
  thing: the row has to be removed, because what the row's presence
  decides is not its digest.

  Not covered: S, the declarative schema. By deploy()'s own branch
  every type that is not V or P falls through and is deployed, but
  whether a schema row reaches that branch at all is one of the
  chapter's open questions, so this file does not answer it.

all assertions passed

```

## How to run it

```sh
python3 checksum.py                 # needs nothing
```

The other half, against a database, in four steps:

```sh
# fill the four connection lines in sge.cfg first; it names no host
sge -c sge.cfg migrate                      # R1 and V1 applied, two history rows
# edit scripts/R1__fn.sql and scripts/V1__a.sql - any byte will do
sge -c sge.cfg migrate                      # R1 re-deployed, V1 passed over
sge -c sge.cfg --checksum=true migrate      # now V1 stops the run instead
psql -v hist=sge_history -f clear.sql       # the practice, and its limit
sge -c sge.cfg migrate                      # R1 again; V1 still untouched
```

Every command here connects before it reads a file - `migrate` opens the history
database first - so none of the five runs on a machine with no PostgreSQL.

## What to look for

- **The `row, ok, checksum differs` block in part 2, read across.** One type
  re-runs, two do not, and the setting moves only the two. A reader who carries
  Flyway's validate-on-migrate across, or who takes the product page's hard stop
  as unconditional, is wrong about this block until `checksum=true` is set.
- **The two `V versioned` blocks in part 3 are identical before and after.**
  That is the whole limit: the clearing is accepted, and nothing it did changes
  what the run does.
- **Against a database, watch `times` and `checksum` on the R row.** The re-run
  updates the row in place - the digest is written back and `times` goes up by
  one - rather than inserting a second row. **Shipped**, in the history write.
- **A row whose run failed is not read at all**, so a script that failed once
  runs again whatever its digest says. The history is read `where target = $1
  and ok`. **Shipped**.
- **`clear.sql`'s last statement is commented out on purpose.** Deleting a
  history row is the thing that re-runs a versioned script, and it is not a
  tidier version of clearing a checksum.

## What it cannot show

- **Nothing here exercises the product.** `checksum.py` has no connection, no
  `psql` and no history table in it: the rules in part 2 are transcribed from
  `StatementLog::deploy` by hand, and if that function changes this file does
  not notice. What the product does is the two tests cited below, and they are
  the evidence - this file is evidence about the argument.
- **Part 1 is the one place the two meet.** The digests are the product's own
  pinned values, recomputed from the standard library of the language that test
  pins them to, and all four match. That is a real cross-check and it is the
  only one here.
- **`clear.sql` was not run.** No output is shown for it.
- **`S`, the declarative schema, is left out.** `deploy()`'s branch names `V`
  and `P`, so every other type falls through and is deployed - but whether a
  schema row reaches that branch at all is one of the chapter's own open
  questions, and this example does not settle it.
- **The practice's own margin is not modelled**: a schema file changed without a
  new number leaves nothing to go back to. That is the article's limit, and it
  is about the file rather than about the row.

## Source

The digest and its four pinned values are
`sge/src/dbm_log.rs`, test `a_script_checksum_is_the_base64_md5_of_its_bytes`,
which runs in `cargo test` in the product's CI (`.github/workflows/coverage.yml`
and `e2e.yml`) - **tested**. The refusal and the silent pass are the same file's
`a_changed_version_script_is_refused_only_with_checksum_on`, which needs no
database - **tested**; `SGE-E305` is its message, in `sge/locales/log.yml`. The
branch written out in part 2 is `StatementLog::deploy`, and the `where target =
$1 and ok` read is `StatementLog::load_all`, both in `sge/src/dbm_log.rs` -
**shipped**, with the per-type table **derived** from them. Immutability
enforced and the hard stop are the product page,
`dbinvent/scripts/content/sge.mjs` - **asserted**. The practice, and the margin
about a schema file with no new number, are the author's article *Code in the
database* - **asserted**. That clearing does not work on a versioned or
pre-deploy row is **derived** here and stated nowhere in the sources.
