# 12-sges-deploy - the mode as `sge` reads it, and a schema file's declarations deployed

**Class: Verified** - the lines quoted below are the log of `sge`'s own `e2e`
workflow on GitHub, run `47284153669` (2026-12-04 06:48 UTC, its daily
schedule, at a commit of its 2.6.1 line), whose one
step runs `cargo test` after installing PostgreSQL 16 from the runner's
packages. The deploy test starts a throwaway PostgreSQL server of its own on
a unix socket and drops it after; without the server binaries it says so and
passes, and this job installs them first. Both tests also passed in the
nightly's `deps` run `20261204-050027`, which does not record whether a server
was there, so the server half rests on the workflow run. Trimmed where marked.
Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `sge`, `cargo`, and
PostgreSQL's server binaries on the machine for the second test.

**Chapter:** 3.12, *Declaring levels in the schema*
**Supports:** the sections *The alias is said once, by the table that owns the
column* - through `sge`, a table declared above its entity takes the entity's
alias; *The mode belongs to the deploy, not to the table* - the two words in
`sge`'s migration options, in any case, off unless said, a word that is no
mode taken as off; and *What the file is checked for before any DDL runs* -
`sge` reads several schema files, so its rewrite mode leaves the file's
checks out, and a program that deploys table by table deploys the
declarations after its tables.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `tests::migration_options_security` | nothing said: off; `security=rls` among other options: row-level security; `Security = OFF`: off; `security=lsr` and `SECURITY = Lsr`, wherever they stand among the options: the rewrite mode without the file's checks; a misspelled word, an empty one or one with a space in it: off, and the word handed back to be said in the log; `off`, `RLS` and `lsr` are no unknown word | **tested** |
| `tests::a_schema_files_security_is_deployed` | one schema file of two tables - an item table first, following its order to the order's department and to a level of the order's own, saying no alias, and the order table after it, defining the department under the alias `department` and carrying one data row - deployed under `security=rls` twice, once in the file's one transaction and once with a commit after each table: both tables registered under the alias `department` with the order's department as their entity, row-level security enabled and forced on both, eight policies, both select policies comparing with `department`, the levels registered as a map and compared in all eight policies, and the data row in; under `security=lsr` both tables registered with their levels and no policy; with the mode not said, `off` or a word that is no mode, none of it, the tables and the row as ever | **tested** |

## The run

```
     Running unittests src/lib.rs [path cut]

running 150 tests
[...]
test tests::migration_options_security ... ok
[...]
test tests::a_schema_files_security_is_deployed ... ok
[...]
test result: ok. 150 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.12s
```

From the job's package step, before the tests:

```
Setting up postgresql (16+257build1.1) ...
```

The timestamps the log carries on every line are cut.

## What to look for

- **The item table comes first.** It is declared above the table it
  reaches, says no alias, and its policy still compares with the order
  table's `department` - the alias said once, by the table that owns the
  column.
- **A commit after each table.** The second database deploys table by table,
  the declarations after the tables, and ends in the same state as the first.
- **A wrong word does nothing.** A misspelled mode is off, not an error, and
  the word is kept for the log line that says so.

## What it cannot show

- **A cluster.** The options here are given to `sge` directly. That on a YT
  cluster they are one row of `yt_config` is read from `sge`'s README and
  stays **shipped**; the log line itself is not asserted.
- **Several files.** The test deploys one file. The rule for several - the
  defining file first, or the alias said - is Schema Guard's across-files
  test (`ex/p3/12-against-a-real-server/`) and `sge`'s release note.

## Source

The run is GitHub Actions run `47284153669` of the `e2e` workflow of `sge`'s
public repository, read with `gh run view --log`, and the nightly's `deps`
log of the run `20261204-050027`; what each test checks is read from `sge`'s
`src/lib.rs` (MIT). The level name the test gives the order's own level, the
names of the SQL part's registry and functions, and the cluster's option row
are described in words, as the chapter describes them.
