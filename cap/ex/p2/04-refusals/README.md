# 04-refusals - seven codes, four options, and two holes in the rule

**Class: Simulated** - `codes.py` is a self-contained program, no database, run
on the authoring machine, and the output below is its real output. It is a model
of the refusal set read out of the sources, so it is evidence about the shape of
that set and never about the product's code. `baseline.sql`, `each/*.yaml`,
`reset.sql` and `provoke.sh` need a PostgreSQL and were **not run**: they show no
output at all.
**Requires:** Python 3 for `codes.py` - nothing else, no arguments. `provoke.sh`
needs `psql`, the `sge` binary, a database it may create a schema in, the four
connection lines of `sge.cfg`, and - for its second pass - `SG_MIGRATION` in the
environment, for the reason its header gives. No cluster, no container runtime.

**Chapter:** 2.04, *What the generator will not do*
**Supports:** the section *A refusal is an error carrying the SQL it declined* -
the table of seven numbered codes, what each names, and what `without_failfast`
converts them into; and the section *Eight fields, and the four that guard a
destructive class*, whose correction of the published seven-options summary this
directory recomputes from the source rather than restating.

## What it shows

Seven numbered codes is a list, and a list is easy to nod at. So `codes.py`
writes the chapter's two tables as data - every row transcribed from a cited
source file - and computes what the shape of them is. The interesting result is
not the seven; it is what does not fit in them.

**Two holes, and neither is a code.** The refusal set covers every destructive
change the comparison can reach *except* one, and treats absence as a change on
one path where the rule says it does not:

- **`DROP NOT NULL` has no option and no code.** A column restated without
  `nullable: false` parses as nullable; nullable against a `NOT NULL` column
  emits `ALTER TABLE ... ALTER COLUMN ... DROP NOT NULL`, unconditionally, its
  only exclusion a primary-key column (**shipped**, `table.rs`, the nullability
  check). Fail-fast never sees it, because nothing about it is treated as
  refusable. `ex/p2/04-not-null/` is that one on its own.
- **`SG-E062` fires on a grantee the file never mentions.** Its branch is headed
  in the source "Handle grantees that exist in DB but not in YAML (revoke all)"
  (**shipped**, `grant.rs`). Six of the seven answer an explicitly different
  declaration; this one answers an omission. `with_revoke` defaults off, so what
  arrives is the refusal and not the `REVOKE` - but it means a table with a real
  grant on it and a declaration with no `grant:` block stops the migration by
  default. The columns of a file are incremental; its grants are not.

**And a third finding, about the setting that is supposed to make a refusal
survivable.** `without_failfast` turns each refusal into a comment block -
`-- SKIPPED (with_index_drop=false)` with the statements under it. Each of the
five places that prints such a block does it with an `eprintln!` carrying
`#[cfg(not(feature = "slog"))]`, and **nothing stands in for the print when the
feature is on** (**shipped**, `table.rs` three times, `index.rs`, `grant.rs`).
sge takes `schema_guard_tokio` with `features = ["slog"]` (**shipped**,
`sge/Cargo.toml` line 142). So through sge, `without_failfast` does not hand an
operator a comment block to read: the statements are dropped and nothing is
printed. The migration succeeds, changes nothing it was asked to change, and
says so nowhere. That is sharper than the chapter's "on standard error", and it
is the reason `provoke.sh` checks the database after its second pass rather than
reading the output.

`provoke.sh` is the other side: the seven provoked in turn against a table that
already exists, so a reader can see the real messages against their own driver
instead of a transcription. One file per code, each naming only what it changes,
because absence changes nothing and a file that restated the baseline would
produce several differences at once and stop on the first.

## `codes.py`, as run

```

==========================================================================
PART 1 - the refusal set, as the sources carry it
==========================================================================

  code      option guarding it   the change
  SG-E044   with_size_cut       a type change reducing size
  SG-E045   with_size_cut       an incompatible type change
  SG-E046   with_trigger_drop   a changed trigger
  SG-E047   with_index_drop     a changed primary key
  SG-E061   with_revoke         a grant changed
  SG-E062   with_revoke         a grant removed
  SG-E063   with_index_drop     a changed index
  -         -                   a NOT NULL the declaration does not restate

  8 destructive outcomes the column and object comparison can
  reach on the PostgreSQL path. 7 carry a numbered refusal,
  1 carries none, and 4 distinct options guard the 7:
    with_index_drop, with_revoke, with_size_cut, with_trigger_drop.

  Counted as outcomes, not as statements. The chapter's table
  counts six distinct destructive STATEMENTS: a type change is one
  statement under two codes, a REVOKE likewise, and the security
  mode's DROP POLICY is installed by the mode rather than found by
  the comparison, so it has no row here.

==========================================================================
PART 2 - the eight fields, and which of them guard anything
==========================================================================

  with_size_cut      destructive  SG-E044, SG-E045
  with_index_drop    destructive  SG-E047, SG-E063
  with_trigger_drop  destructive  SG-E046
  with_revoke        destructive  SG-E061, SG-E062
  without_failfast   -            no code
  exclude_triggers   -            no code
  with_ddl_retry     -            no code
  security           destructive  no code - Lsr takes policies off

  8 fields, 7 of them booleans.
  4 of the booleans guard a destructive class; 3 guard none.
  So the published summary - seven options, every one of them
  guarding a destructive class - is wrong twice: the count is
  8, and 3 of the seven guard nothing destructive.

==========================================================================
PART 3 - what without_failfast turns each refusal into
==========================================================================

  SG-E044 -> Skipped column type changes:
      -- SKIPPED (with_size_cut=false): <sql>;
  SG-E045 -> Skipped column type changes:
      -- SKIPPED (with_size_cut=false): <sql>;
  SG-E046 -> Skipped trigger changes:
      -- SKIPPED (with_trigger_drop=false):
  SG-E047 -> Skipped primary key changes:
      -- SKIPPED (with_index_drop=false): Primary key change from ... to ...
  SG-E061 -> Skipped grant changes:
      -- SKIPPED (with_revoke=false): <revoke>
  SG-E062 -> Skipped grant changes:
      -- SKIPPED (with_revoke=false): <revoke>
  SG-E063 -> Skipped index changes:
      -- SKIPPED (with_index_drop=false):

  And where that block is printed:
    library, default features      standard error
    library, features = ["slog"]   nowhere
    sge (Cargo.toml line 142)      nowhere

  Each of the five eprintln! calls is under
  #[cfg(not(feature = "slog"))] and nothing replaces it when the
  feature is on. sge enables it. So through sge, without_failfast
  does not convert a refusal into a comment block an operator can
  read: the statements are dropped and NOTHING is printed. The
  migration succeeds, changes nothing it was asked to change, and
  says so nowhere.

==========================================================================
PART 4 - the hole, which is the chapter's asymmetry
==========================================================================

  change:    a NOT NULL the declaration does not restate
  statement: ALTER TABLE ... ALTER COLUMN ... DROP NOT NULL
  option:    none
  code:      none
  fail-fast: never reached - nothing about it is refusable
  source:    table.rs, the nullability check

  Four counts that do not line up, and that is the finding:
    destructive outcomes on this path         8
    numbered refusals                         7
    options that guard one                    4
    changes with no option and no code        1

  A reader who learns the seven codes has learned the whole
  refusable set and not the whole destructive set. The one change
  outside it is the one reachable by writing LESS in the file: a
  column restated without nullable: false parses as nullable, and
  nullable against a NOT NULL column is a DROP NOT NULL. The
  reverse never happens - no SET NOT NULL is generated anywhere -
  so a declaration cannot put back what one took off.

==========================================================================
PART 5 - and the one path where absence IS a change
==========================================================================

  Six of the seven codes answer an explicitly DIFFERENT
  declaration: a narrower type, another key, another index, a
  changed trigger, fewer privileges for a grantee the file names.
  SG-E062 does not. Its branch is headed, in the source,
  "Handle grantees that exist in DB but not in YAML (revoke all)":
  a grantee the declaration never mentions. Absence, on that one
  path, reads as removal.

  a column not mentioned       nothing - no DROP COLUMN exists on this path
  a primary key not restated   nothing - the !desired_pk.is_empty() clause
  an index not mentioned       nothing - only a declared index is compared
  a trigger not mentioned      nothing - only a declared trigger is compared
  a NOT NULL not restated      DROPPED - the parse default is nullable
  a grantee not mentioned      REVOKE, refused as SG-E062 by default

  Two things keep it from being a data-loss class. with_revoke
  defaults off, so what arrives is the refusal and not the REVOKE.
  And the catalogue read excludes the owner's own implicit
  privileges - the query carries AND grantor != grantee - so only
  a grant actually made to another role is in the comparison at
  all. What it does mean is plain: a table with a real GRANT on it
  and a declaration with no grant: block is a table whose
  migration stops, by default, on SG-E062. An incremental file
  that is incremental about columns is not incremental about
  grants.

all assertions passed

```

## How to run it

```sh
python3 codes.py                   # needs nothing

# the live half, which was not run for the book
$EDITOR sge.cfg                    # the four connection lines
psql -f baseline.sql
sh provoke.sh                      # fourteen runs: seven refusals, seven passes
psql -f reset.sql                  # then psql -f baseline.sql to start again
```

To take one code on its own, put its file alone in a directory and migrate that
directory - which is what `provoke.sh` does per code, because sge records a
version once and seven files at one version in one folder is a different
question (`ex/p2/03-s-every-pass/`).

## What to look for

- **In pass 1, the statement in each message.** A refusal is not "cannot
  proceed": it carries the table, the from and to values where there are two,
  and the SQL that was not run - for the primary key, both the `DROP CONSTRAINT`
  and the `ADD PRIMARY KEY` it would have been paired with (**shipped**,
  `locales/table.yml`, keys `table.size_cut` through `index.changed`). That
  statement is the thing to paste into a versioned script, which is the whole
  reason it is in the message.
- **`SG-E044` against `SG-E045`, same option, different code.** Narrowing and
  incompatible are two branches of one comparison and both want
  `with_size_cut`. A reader who greps for one code and not the other has half
  the type story.
- **In pass 2, the database and not the output.** Seven runs that report success
  with `name` still `varchar(20)`, `note` still `varchar(50)`, the key still
  `(id)`, `t_ref_idx` still not unique and `rf_report` still holding `SELECT`
  and `INSERT`. That is `without_failfast` doing exactly what it says and it is
  the setting's whole cost.
- **Whether pass 2 prints anything at all.** If the skipped blocks appear, the
  `slog` reading in part 3 is wrong for this build and the chapter's "on
  standard error" stands - say so. If they do not, a successful migration that
  changed nothing left no record of what it skipped outside `sge_history`'s own
  row.
- **`SG-E062` from a file with no `grant:` block.** Delete the three grant lines
  from `each/S1_0__e062.yaml` and run it: the refusal should be the same.
  Nothing in the chapter prepares a reader for a declaration refusing because of
  something it did not say.

## What it cannot show

- **`codes.py` does not call the product.** There is no connection, no
  transaction and no generated statement in it. Every row is a transcription,
  and a transcription can be stale: it was read on 2026-12-01 against crate
  version 2.6.0. The assertions at the bottom are what a later reader should run
  first - they fail on a count that has moved, not on a message that has been
  reworded.
- **Six of the seven are asserted by no test.** Searching the whole
  schema_guard tree for the seven keys finds them raised in `src/` and asserted
  nowhere; `tests/pg_errors.rs` is about a statement *PostgreSQL* refuses - an
  undefined type, `42704` - and not about a guard. The exception is `SG-E044`,
  which has a run behind it outside that tree: step Y1 of `sge/e2e/run.sh`
  refuses a narrowing with it on a standalone PostgreSQL, run `46928947673` of
  2026-12-02, 51 assertions and none failed. Y1 is there as the regression test
  for a 2.6.0 fix - `yt_cluster` and `yt_config_table` became sge options,
  where before sge took them for unknown keys, never looked for the cluster's
  `sg_migration` row, and refused a column narrowed under `with_size_cut` with
  this very code. The MySQL path has its own check on its own message
  (`src/mysql_test.rs`, `set with_size_cut`) and shares no code with these.
- **It says nothing about the `security` mode.** `Lsr` takes policies off and no
  numbered refusal belongs to it; which chapter answers for a `security`
  declaration at all is one of the chapter's own open questions, and nothing
  here settles it.
- **`provoke.sh`'s way of setting the options is derived, not documented.**
  `sg_migration` is absent from `src/i18n/en_clc.yaml`'s args, so it is not an
  sge option; the environment fallback in `ConfigMap::get_opt` is read from the
  code. On a cluster the value comes from the `C sg_migration` row and this
  question does not arise. If a run shows the defaults in force with
  `SG_MIGRATION` set, pass 2 proves nothing and the reading is wrong.
- **The six languages are not exercised.** All seven messages are translated
  into six languages and the code to search for is the same in each
  (**shipped**, `locales/table.yml`); only the English is shown here, and no run
  sets `LANG`.

## Source

`schema_guard/locales/table.yml` for the seven message templates and their
languages: keys `table.size_cut`, `table.type_change`, `table.trigger_changed`,
`table.pk_changed`, `grant.changed`, `grant.removed`, `index.changed`.
`schema_guard/src/table.rs` for the type and trigger branches, the primary-key
branch with its `!desired_pk.is_empty() &&` clause, the unconditional
`DROP NOT NULL`, and three of the five `SKIPPED` blocks;
`schema_guard/src/index.rs` and `schema_guard/src/grant.rs` for the other two
and for the grantee-not-in-YAML branch; `schema_guard/src/loader.rs` for the
grant query's `AND grantor != grantee`; `schema_guard/src/lib.rs` for
`MigrationOptions`' eight fields, the builder, and the two tests that assert the
defaults (`test_schema_opt`, `the_builder_sets_each_option`) - which do run in
`schema_guard/.github/workflows/ci.yml`, and which is why the eight-field count
is **tested** even though no code is. `sge/Cargo.toml` line 142 for the `slog`
feature; `sge/src/dbm_cfg.rs` and `sge/src/i18n/en_clc.yaml` for how
`sg_migration` can and cannot be set. *Where Rows Live* Part 09 is the source of
the seven-options summary part 2 corrects. Chapter 2.04 for the argument;
`ex/p2/04-not-null/` for the hole part 4 names, and
`ex/p2/04-absent-means-unchanged/` for the primary-key case this directory's
`SG-E047` file deliberately is not.
