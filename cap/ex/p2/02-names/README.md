# 02-names - a directory of names, and what the scan makes of each

**Class: Verified** - the grammar is asserted by four test functions in
`sge/src/dbm_files.rs`, which `cargo test` runs on every push
(`sge/.github/workflows/coverage.yml`). `scan_cases.rs` is a verbatim copy of
them for reading beside the table below. Nothing was re-run here, so no pass
or fail transcript is shown; the three rows those tests do not reach are
marked **derived** and carry the line that decides them.
**Requires:** nothing to read. `cargo test --lib dbm_files` in a checkout of
`sge` re-runs the assertions. Half 2 of `run.sh`, which points the tool at the
`names/` directory, needs the `sge` binary and a PostgreSQL - the scan happens
after the connection is made, so even a dry run connects - and was **not
run**.

**Chapter:** 2.02, *Versioned, immutable, repeatable*
**Supports:** §The name is the whole declaration - the eight-row table of
names and outcomes, the claim that `ls` answers what will run and in what
order, and the adoption hazard that follows from a recursive scan claiming
every `P`, `V`, `R` and `S`-plus-`.yaml` file it finds.

## What it shows

`names/` is the chapter's table as files. Nine names, three outcomes, and
nothing inside any of the files is consulted to decide which outcome it gets.

| name | the scan | status |
|---|---|---|
| `scan/read/V1_2__orders.sql` | version 1.2, a versioned script | **tested**, `flyway_file_names_parse` |
| `scan/read/V1__orders.SQL` | version 1: the extension matches case-insensitively | **derived**, `FileFilter::parse_type` lower-cases the whole name before testing the suffix |
| `scan/read/R__view.sql` | version `0.0.0`, repeatable, below every target | **tested**, `flyway_file_names_parse`, including under a target of 1.0.0 |
| `scan/read/S1_0__schema.yaml` | version 1.0, a schema declaration | **tested**, `a_directory_is_read_by_each_scripts_letter` |
| `scan/read/after.sql`, `after_each.sql` | the after scripts, by name, with no version | **tested**, same function, both keys |
| `scan/invisible/S1_0__schema.yml` | no type at all: passed over in silence | **derived**, the schema filter's type is exactly `.yaml` (`FileFilters::new`) |
| `scan/invisible/After_Each.SQL` | passed over in silence | **derived**, the after branch lower-cases the key and then tests `ends_with(".sql")`, case-sensitively |
| `stops/Vfirst.sql` | `SGE-E203`: the scan stops, nothing is deployed | **tested**, `a_script_without_a_version_fails_the_load` |

Three things the layout is doing, besides holding the names.

**The two invisible files are in a sub-directory of the directory that is
scanned.** The scan reads sub-directories by default, so a recursive run
meets them both and still loads six files. `S1_0__schema.yml` is the same
declaration as the `.yaml` beside it, with one comment changed: same type
letter, same version, same parser would accept it, and it is not a schema
file. That is the shape of this whole grammar - a name that is nearly right is
invisible rather than wrong, and nothing prints a warning about it.

**`After_Each.SQL` is not beside `after_each.sql`.** A case-insensitive file
system cannot hold both names in one directory, which is worth knowing before
building a fixture for this: the two tests in the product tree never place
them together either.

**`Vfirst.sql` is alone in `stops/`.** It has to be: a directory containing it
cannot be scanned at all, so there is no arrangement in which it sits beside
the others and the others still load. That is the difference between a file
that is skipped and a run that does not start.

The adoption hazard the chapter draws from this needs no new fixture. Point
the tool at `names/scan` and it claims six files, recursively, including ones
in directories it was not told about - which is what happens to a project that
already keeps files beginning `P`, `V` or `R`.

## How to run it

```sh
export SGE=/path/to/sge                 # a checkout of the sge repository
cd "$SGE" && cargo test --lib dbm_files # the assertions, as CI runs them

export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...   # sge reads these
export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD" \n       PGDATABASE="$DB_NAME"                                # psql reads these
sh run.sh                               # both halves, skipping what it cannot do
```

`run.sh` runs the second half entirely under `--dry_run=true`: it prints the
plan and deploys nothing. The four commands it issues are the recursive scan,
the same scan with `--source_recur=no`, the same scan at `--target=1`, and the
one directory that stops.

## What to look for

- **The recursive run lists six files and the non-recursive one lists none.**
  The top level of `names/scan` holds no script, so `--source_recur=no` is the
  difference between a tree and its root, and the default is the tree.
- **`--target=1` keeps `R__view.sql` and drops `V1_2__orders.sql`.** A
  repeatable with no version in its name is `0.0.0`, and a target never
  filters it out. That is the assertion in `flyway_file_names_parse`'s second
  half, and it is the mechanism behind the chapter's claim that holding the
  schema at 1.1 does not hold the mutable repeatables back.
- **`stops/` fails with `SGE-E203` and a file name in the message.** The error
  names the convention it wanted - "no version in the file name, as in
  `V1_2__name.sql`" (`sge/locales/files.yml`). Nothing is deployed, and the
  failure is of the load rather than of a script.
- **Neither invisible file produces a message of any kind.** Silence is the
  outcome, which is why the directory exists: a reader who has not seen this
  will assume a misnamed file is an error.

## What it cannot show

- **Nothing here was run.** The assertions are the product's and run in its
  CI; the dry runs in `run.sh` need a PostgreSQL this machine does not have.
  No transcript of either appears in this directory.
- **Three rows have no test anywhere** - the uppercase `.SQL`, the `.yml`
  schema file, and `After_Each.SQL` - and the table above says so. Each is
  read off one line of `sge/src/dbm_files.rs`, which is a weaker thing than an
  assertion: a refactor could change any of the three without failing a check.
- **The patch level has no fixture.** The chapter notes that the three-part
  version has one worked example anywhere, in the author's article rather than
  in the code, and that no shipped example directory or test scenario uses
  one. This directory does not invent one: a `V1_0_1__x.sql` here would read
  as evidence that something uses it.
- **The files' bodies are comments and a `select 1;`.** Nothing inside a file
  is consulted to decide its type or version, which is the section's point, so
  the bodies are there to say what the name did and for nothing else.

## Source

The grammar is `sge/src/dbm_files.rs`: `load_dir` dispatches on the byte at
the start of the base name, `FileFilter::parse_type` tests the extension on
the lower-cased name and takes the version between the type letter and the
first `__`, `semver_parse` fills a short version out to a semver and reads an
empty one as `0.0.0`, and the after branch builds a lower-cased key and then
tests `ends_with(".sql")`. All **shipped**. `--source_recur` defaulting to
true is `cfg.get_bool("source_recur", true)` in `load_all` and
`default_value: "true"` in `sge/src/i18n/en_clc.yaml`: **shipped**.

The four test functions `scan_cases.rs` copies are in the same file's `mod
tests`, and `cargo test` runs them on every push
(`sge/.github/workflows/coverage.yml`, and again inside
`sge/.github/workflows/e2e.yml`, whose run `46928947673` of 2026-12-02 passed
51 assertions with none failed): **tested**. None of those 51 feeds the scan an
uppercase `.SQL`, an `S` file written `.yml` or `After_Each.SQL`, so the three
**derived** rows above stay derived.

`SGE-E203` and `SGE-E202` and their wording are `sge/locales/files.yml`:
**shipped**. That Flyway's names are read as Flyway writes them is
`sge/README.md`'s own claim, and no behaviour of Flyway's is described here
from anything else: **external**.

The adoption hazard - a first run claiming a whole tree that already uses
those letters, and a second folder as the working answer - is the author's,
from `cap/p4old/06`: **asserted**, a design position and worked practice.
