# 12-against-a-real-server - declarations deployed into PostgreSQL, and the rows each person reaches

**Class: Verified** - the lines quoted below are the log of Schema Guard's own
`ci` workflow on GitHub, run `46926610278` (2026-12-02 16:33 UTC, a push to
`main` at the commit tagged `v2.6.1`), its job `test`, which runs `cargo test`
with the default features after installing PostgreSQL 18 from the runner's
packages. The file `tests/labac_rls.rs` starts a throwaway PostgreSQL server
of its own for each test, on a unix socket, and drops it after; without the
server binaries a test says so and passes, and this job installs them first.
The same file ran with the same result in the job's other two legs, with the
`slog` feature and under coverage. Trimmed where marked. Nothing was run on
the authoring machine. The nightly's `deps` suite does not run this file: it
runs library and binary tests only.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate,
`cargo`, and PostgreSQL's server binaries on the machine (`initdb` under
`/usr/lib/postgresql/<version>/bin`, or the directory named by `PG_BIN`).

**Chapter:** 3.12, *Declaring levels in the schema*
**Supports:** the sections *The alias is said once, by the table that owns the
column* - taken across files from the registry, contradicted and refused in one
file, a new alias carried; *A level is ANDed with the department, 0 reaches
nothing, and no row goes in above the writer*; *A hidden parent denies*; *The
mode belongs to the deploy, not to the table* - off, the rewrite and
row-level security, and a table's `data` rows; *What the deploy refuses
outright* - two tables reading each other, and an alias against its
entity's; and *The registry is the contract the rest of the cluster reads* -
the levels as a map, policies not made again, an older registry read as it
is.

## What it shows

Each test deploys schema text with Schema Guard's one-call deploy, under the
mode the test names, then reads PostgreSQL's catalog and the rows a staff role
sees with a person's claims entered for one transaction.

| test | what it checks | the chapter's status |
|---|---|---|
| `rows_by_the_users_level` | projects with a department and a level of their own, documents with both through their project and a review level of their own, notices with a level alone: the levels stored in the registry as a map of name to path; a table of levels alone with no path and no alias; twelve policies, and the same twelve after a second deploy of the file. A member of sales at level 2 with review level 1 sees the projects at 2 or below and the one with no level; of the documents, those whose project is reachable and whose review level is not above 1. With no level, nothing of any of the three tables; with a top security level and no review level, no document. A reviewer with select on every department, cleared below the top, sees every project but the top one, and no document of no project. A task, which declares no level, is seen only when its project is: the member sees the task of the project at 2 and not of the one at 3, the reviewer not the task of the top project nor the task of no project, and the person with no level no task. Inserts at or below the writer's level go in; above it, or into another department, are refused; an update may not raise a row above the writer's level nor lower one above it. A level whose column is text is refused by name - which level, which table, which column - before any SQL. Under the rewrite mode the same file is registered with its levels and no policy is left | **tested** |
| `rows_follow_a_path_and_the_alias_is_a_name` | the registry holds each path as written, the entity's alias and the entity, and nothing resolved; an order item is seen through its order's department, a document through its folder's project code; ids given under the column's name instead of the alias reach nothing; moving an item to an order the person cannot reach is refused; a mode key on the table is refused under every mode, off included | **tested** |
| `the_deploys_options_decide` | off by default, off when said and off for any other text: nothing installed; row-level security: four policies; off again: the table left as it was; the rewrite mode, checked or not: the policies taken off, row-level security off, the table registered for the rewrite | **tested** |
| `an_alias_is_the_entitys_across_files` | a file whose path leaves it is refused by the file's checks before anything changes; without them the database is asked, and the entity's table is not there yet; the defining file deployed first, the other file takes the registered alias, one saying another alias is refused, and a new alias of the defining table is carried to the other's registry row and policy; both files again make nothing new | **tested** |
| `an_alias_against_its_entitys_in_one_file` | an item table saying an alias against its order table's, in one file, is refused under row-level security, under the unchecked rewrite variant and by the file's checks; said once, by the defining table, both policies compare with it | **tested** |
| `two_tables_reading_each_other` | two tables whose paths read each other are refused under row-level security, with the advice to deploy them under the rewrite, and are registered under it | **tested** |
| `data_rows_when_rls_is_taken_off` | a table's `data` rows go in while its row-level security is forced: under a rewrite deploy that takes the policies off after the rows, under a deploy with the mode off, which leaves the table as it was, and under the unchecked rewrite variant | **tested** |
| `a_registry_of_an_older_version` | a database whose SQL part and registry rows an older Schema Guard left: a table reaching an entity still takes its registered alias, and a defining table's new alias still reaches it; a registered table whose path no longer resolves stops the carry with nothing half done; a stale row is passed by | **tested** |

## The run

```
##[group]Run cargo test
[... install, build and other test binaries cut ...]
Setting up postgresql (18+290ubuntu1) ...
[...]
     Running tests/labac_rls.rs [path cut]

running 9 tests
test an_alias_against_its_entitys_in_one_file ... ok
test data_rows_when_rls_is_taken_off ... ok
test a_registry_of_an_older_version ... ok
test an_alias_is_the_entitys_across_files ... ok
[one line cut]
test the_deploys_options_decide ... ok
test rows_follow_a_path_and_the_alias_is_a_name ... ok
test rows_by_the_users_level ... ok
test two_tables_reading_each_other ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.78s
```

The line cut is the ninth test, of the policies' first shape and the way the
test enters claims; it is not cited by this chapter. The `Setting up` line is
from the job's package step, before the tests; the timestamps the log carries
on every line are cut.

## What to look for

- **The hidden parent is PostgreSQL's.** The task table declares no level,
  and the member at 2 still does not see the task of the project at 3: the
  task's policy reads the project, and the project's own policy applies.
- **Level 0 is a denial.** The person with ids in sales and no level sees no
  row of any table that declares a level, and so no task either.
- **Nothing made twice.** The policies after a second deploy are the same
  objects, not new ones with the same text.
- **The refusals come first.** The across-files test counts the tables after
  the refusal and finds none: nothing was changed by a deploy that was
  refused.

## What it cannot show

- **The rewrite enforcing.** Under the rewrite mode the tests show what the
  database holds - a registry row, no policy. What the proxy then writes into
  a statement is chapter 11's (`ex/p3/11-the-proxys-rewrite/`).
- **A person's real claims.** The claims are written by the test; who makes
  them for a person is `signon`'s, and what enters them on a node is the lock
  of chapter 11.
- **A cluster.** One throwaway server per test; no node, no roll, no proxy.
  The public fixture that runs one declared file under both modes has no
  recorded run (`ex/p3/11-both-modes/`).

## Source

The run is GitHub Actions run `46926610278` of the `ci` workflow of Schema
Guard's public repository, read with `gh run view --log`; what each test
checks is read from the crate's `tests/labac_rls.rs` (MIT). The names of the
SQL part's functions and registry, the level name the tests use for the
security access level, and the keys refused by name are described in words,
as the chapter describes them.
