# 01-flyway-names - the parse, as the test pins it

**Class: Verified** - every line of the table below is an assertion in
`sge/src/dbm_files.rs`, which runs in `cargo test` in the product's CI. The
files in `scripts/` and `refused/` are written to match those assertions, so a
reader with a database can put the same names past the real loader.
`names.sh` was **not run** here and shows no output.
**Requires:** nothing for the table - the tests that pin it need no database.
`names.sh` needs the `sge` binary, `psql` and a PostgreSQL to connect to, which
the authoring machine has none of. To run the tests themselves: a Rust
toolchain and the `sge` repository.

**Chapter:** 2.01, *The industry standard, and what is kept*
**Supports:** §Flyway's file names run unchanged, and where that stops - that
the compatibility claim is tested at the file name and asserted everywhere
else, and that nothing reads Flyway's own history table.

## What it shows

One test, read as a specification. "A full replacement of Flyway" is a large
claim; the part of it with a test behind it is small, exact and worth having on
its own page.

| the name | loads as | status |
|---|---|---|
| `V1_2__init.sql` | version 1.2.0 - the underscore is the separator | **tested** |
| `V3__more.sql` | 3.0.0 - a missing part is zero | **tested** |
| `R__view.sql` | 0.0.0 - no version at all | **tested** |
| `sql/R__view.sql` | 0.0.0, read from the last path segment | **tested** |
| `V1_2__init.sql`, `--target=1.0.0` | not loaded: past the target | **tested** |
| `R__view.sql`, `--target=1.0.0` | 0.0.0, still loaded | **tested** |
| `Vfirst.sql` | the load fails, `SGE-E203`, naming the file | **tested** |
| `Vx_y__bad.sql` | the load fails: `x.y` is an error, not a zero | **tested** |
| `V1_2_3_4__four.sql` | the load fails too | **derived** |
| `S1__schema.yaml` | the declarative schema, version 1.0.0 | **shipped** |
| `S2__snapshot.sql` | matches no filter: not loaded, not refused | **shipped** |

Three of those rows carry the argument.

**The repeatable is version zero, and that is a design decision with a
consequence.** `R__view.sql` has no version in its name, parses as 0.0.0, and
0.0.0 is below every target a reader will ever set - so a `--target` of 1.0.0
holds a versioned script back and lets the repeatable through in the same run.
The test asserts both halves in two adjacent lines, which is the clearest
statement in the repository that the two kinds of file are filtered by one
mechanism and not by two.

**A name that is not a version is refused rather than guessed at.** `x.y` is an
error, not 0.0.0, and a name without the double underscore fails the load
instead of being passed over. The loader's one silent behaviour is reserved for
files that claim no kind at all - `notes.txt` here - and for a file whose first
letter claims a kind whose extension it does not have.

**That last case is the `S` collision, and it is where the letter's history
matters.** `S` has meant the YAML schema in this tool since about 2018, years
before Flyway gave the same letter to an SQL snapshot; the filter claiming `S`
accepts only a `.yaml` name, so `S2__snapshot.sql` in this directory matches no
filter and is neither loaded nor refused. The filter is **shipped**; that the
letter was in use first is **asserted** by the author, and the article's own
line is that the snapshot concept is refused rather than unimplemented.

What the table does not contain is any row about Flyway's history table.
Nothing anywhere reads it, which is why the adoption path is two folders rather
than an import - `ex/p2/01-second-folder/`.

## The test, as the repository holds it

From `sge/src/dbm_files.rs`, test `flyway_file_names_parse`, tagged `[flyway]`:

```rust
let any = FileFilter { filter: None, file_type: ".sql".into() };
assert_eq!(v(&any, "V1_2__init.sql", 0), Some(Version::new(1, 2, 0)));
assert_eq!(v(&any, "V3__more.sql", 0), Some(Version::new(3, 0, 0)));
assert_eq!(v(&any, "R__view.sql", 0), Some(Version::new(0, 0, 0)));
assert_eq!(v(&any, "sql/R__view.sql", 4), Some(Version::new(0, 0, 0)), "in a directory");
let upto = FileFilter { filter: Some(Version::new(1, 0, 0)), file_type: ".sql".into() };
assert_eq!(v(&upto, "V1_2__init.sql", 0), None, "past the target");
assert_eq!(v(&upto, "R__view.sql", 0), Some(Version::new(0, 0, 0)));
assert_eq!(semver_parse("").unwrap(), Version::new(0, 0, 0));
assert!(semver_parse("x.y").is_err(), "a version that is not one is still an error");
```

The sub-directory case is asserted on `sql/R__view.sql`; the tree here puts
`nested/V2__more.sql` in a sub-directory instead, so that the same directory
can also be loaded whole without two files colliding at version 0.

## How to run it

The tests, in a clone of the `sge` repository:

```sh
cargo test flyway_file_names_parse
cargo test a_directory_is_read_by_each_scripts_letter
cargo test a_target_and_no_recursion_narrow_what_is_loaded
cargo test a_script_without_a_version_fails_the_load
```

The same names past the real loader, with a database:

```sh
# fill the four connection lines in sge.cfg first; it names no host
./names.sh
```

`names.sh` runs `plan`, which is `migrate`'s dry run and changes nothing, once
for the whole directory, once with `--target=1.0.0`, once per refused name, and
once with `--source_recur=false`. It prints each command before running it.

## What to look for

- **The two `--target=1.0.0` lines together.** A versioned script held back and
  a repeatable let through, from one filter. Either line alone is unremarkable.
- **`SGE-E203` names the file.** The loader does not report "a bad name
  somewhere in the directory"; the message carries the file, which is what makes
  the two-folder adoption path diagnosable.
- **`S2__snapshot.sql` is silent.** Not an error and not a warning. A reader
  arriving from Flyway with snapshot files will find they have simply not run,
  and this is the file to point at.
- **The two refused versions share one code, and no test says so.** The test
  pins that `x.y` is an error; that the error reaching the operator is
  `SGE-E204 not a version` is **derived**, from the parser and
  `sge/locales/files.yml` together. A four-part version is the same code by the
  same route: the parser pads one or two parts to three and hands anything else
  to `semver`, so a fourth part fails - the one row in the table no test covers
  at all.

## What it cannot show

- **The tests were not run here.** They run in CI, and this example cites them
  rather than claiming their output: nothing on the authoring machine was built.
- **`names.sh` was not run**, so no output is shown for it. Every `sge` command
  connects to the history database before it reads a file, so there is no
  file-name-only invocation to run without a server.
- **The parse is all this covers.** That Flyway's names parse says nothing about
  whether a Flyway project's scripts behave the same when run, and nothing reads
  Flyway's own history, so a second run of an already-applied Flyway script is
  what the second folder exists to prevent - not something this parse catches.
- **No Flyway was involved.** The names are Flyway's documented shape, named
  from industry familiarity; this estate cites no Flyway documentation, so
  nothing here is a statement about what Flyway does today.

## Source

`sge/src/dbm_files.rs`: `flyway_file_names_parse` for the parse and the target,
`a_directory_is_read_by_each_scripts_letter` for the letters and for a
non-script passed over, `a_target_and_no_recursion_narrow_what_is_loaded` for
`source_recur`, `a_script_without_a_version_fails_the_load` for `SGE-E203` -
all **tested**, all run by `cargo test` in `.github/workflows/coverage.yml` and
`.github/workflows/e2e.yml`. The `.yaml`-only filter on `S` is
`FileFilters::new` in the same file - **shipped**. The error texts are
`sge/locales/files.yml`. The four-part refusal is **derived** from
`semver_parse`. The letter's precedence over Flyway's snapshot meaning is
**asserted** by the author; that the snapshot concept is refused rather than
missing is his article *Migrating from Flyway and Liquibase*. The feature line
"full replacement of flyway: its file names as they are" is `sge/README.md` -
**asserted**.
