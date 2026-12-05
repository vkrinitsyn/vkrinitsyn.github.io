# 11-the-policies-text - the deploy's mode, the policies and what is refused, as Schema Guard writes them

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for Schema Guard's crate, trimmed where marked. The suite
runs the crate's library and binary tests with its default features, on the
crate's tree at 2.6.1. Every test quoted is pure logic: it reads a declaration
or a schema from a string, or is handed what a database is said to have, and
builds the SQL a deploy would run. None of them connects to a database, so
none of them shows PostgreSQL applying a policy. Nothing was run on the
authoring machine.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate and
`cargo`; these tests need no database.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the sections *Enforcement is a deploy-time choice, not a property
of LABAC* - the deploy's mode, off by default, any other text off, the rewrite
mode registering with no policy and taking off the policies an earlier deploy
made; *Place two: policies in SQL, and what Schema Guard installs to make them
work* - enabled and forced, a policy per action, a path as an `EXISTS` whose
keys come from the catalog, the levels ANDed, the every-resource entry; *No
key in the database: nothing on the rls path is signed* - the SQL part reading
the claims the lock holds, with no key and no token function in it; and *What
rls cannot do* - a path back to its own table refused under the row-level
security mode and resolved for the rewrite.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::the_deploys_mode_over_the_declaration` | the default mode is off, and under it a declaration gives nothing; the row-level security mode marks the table for policies, the rewrite mode never does; the words are read without case or spaces around them, and any other text - `off`, empty, `both`, a misspelling, `on` - is off | **tested** |
| `security::tests::the_sql_is_what_the_database_lacks` | on a database that lacks it: the SQL part first, the table's row in the registry, row-level security enabled and forced, and one policy each for select, insert, update and delete, the update one also needing the soft-delete ids for a row the column marks; on a database that has all of it, nothing; under the rewrite mode the registry's row and no policy and no row-level security at all | **tested** |
| `security::tests::a_changed_mark_and_rls_off` | a table that had the policies, deployed under the rewrite mode: each of them dropped, row-level security no longer forced and disabled - unless the table has policies of its own, which keep it on; a table that never had them, nothing; and the SQL part reads the claims the lock holds, with no key and no token function [further checks cut] | **tested** |
| `security::tests::a_path_of_joins_and_the_alias_a_name` | a path of one hop and of two becomes an `EXISTS` over the joins, each joined on the next table's primary key from the catalog; the registry keeps the path as written and its end, and nothing resolved is stored; the condition stays inside the `EXISTS`, so the path is read whoever asks, a subject of every department too | **tested** |
| `security::tests::a_tree_path_and_the_first_steps_schema` | a tree, a table whose path runs through its own parent rows, is resolved for the rewrite and found to read itself under the row-level security mode | **tested** |
| `security::tests::policies_recurse_through_another_table` | two tables whose paths read each other are found, from the file or from the registry's rows; not when the other table has no policy, or is declared for the rewrite; a parent that reads only itself is no loop | **tested** |
| `security::tests::no_role_is_granted_an_enter_function` | the SQL a fresh deploy makes grants a table's roles no function of the SQL part, and still makes the policies | **tested** |
| `security::tests::levels_in_the_policies_and_the_registry` | each level's comparison ANDed with the department condition, through a join inside the `EXISTS`; a table of a level alone; the every-resource entry before the list - chapter 09's example `ex/p3/09-levels-in-the-policies/` | **tested** |

## The run

```
== schema_guard: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling schema_guard_tokio v2.6.1 [path cut]
[...]
running 208 tests
[...]
test security::tests::a_changed_mark_and_rls_off ... ok
[...]
test security::tests::a_path_of_joins_and_the_alias_a_name ... ok
[...]
test security::tests::a_tree_path_and_the_first_steps_schema ... ok
[...]
test security::tests::levels_in_the_policies_and_the_registry ... ok
test security::tests::no_role_is_granted_an_enter_function ... ok
test security::tests::policies_recurse_through_another_table ... ok
test security::tests::the_deploys_mode_over_the_declaration ... ok
[...]
test security::tests::the_sql_is_what_the_database_lacks ... ok
[...]
test result: ok. 208 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.35s
```

## What to look for

- **The table does not say its mode.** The first test reads one declaration
  three ways, and only the deploy's mode decides whether policies follow.
- **A rewrite deploy undoes the policies.** The two SQL-side places are not
  stacked on one table: the third test drops what an earlier deploy made,
  and leaves alone a table's own policies.
- **The path is always read.** In the fourth test the department condition
  sits inside the `EXISTS`, so a subject that holds the action on every
  department skips the list, not the joined row.

## What it cannot show

- **PostgreSQL applying them.** These tests build the text. That a forced
  policy filters a read, or that a table's policies apply to a policy that
  reads it, is PostgreSQL's behaviour, and the public fixture that would show
  it has no recorded run (`ex/p3/11-both-modes/`).
- **The refusal at deploy itself.** The tests find the loop; that the deploy
  then refuses the schema is read from the README and stays **shipped**.
- **What the claims hold for a person.** The functions the policies call read
  what the lock was given; who gives it is the proxy
  (`ex/p3/11-the-proxys-entry/`) and, on `signon`'s side, design.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from Schema Guard's
`src/labac_test.rs` (MIT), the test module of `src/security.rs`. The names of
the SQL part's functions and of the lock's setting, which the tests use, are
described in words, as the chapter describes them.
