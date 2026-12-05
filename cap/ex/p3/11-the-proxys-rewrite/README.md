# 11-the-proxys-rewrite - the conditions, paths, levels and refusals of the lsr rewrite

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features
(`cargo test --workspace --lib --bins`). The proxy's `labac` feature, which
reads `signon`'s tables and the schema map, is not among them; the rewriter
itself is not behind it, and its tests run with a stand-in source of ids and
a stand-in for the schema map's keys. Every test quoted is pure logic: a
statement in, the rewritten text or a refusal out. Nothing was run on the
authoring machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`;
these tests need no database and no `signon`.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the sections *Place three: ytproxy rewrites the parse tree, never
the text* - the condition on a covered read, an update and a delete, the path
as an `EXISTS`, a hop with no key reaching no row, the level comparison, the
soft delete and the checks on writes; *What the lsr rewrite cannot see* - what
it refuses with enforcement on, and what goes on without it; *What rls cannot
do* - a tree's path conditioned once; and *A hidden parent denies in both
modes* - the rewrite's half.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `rewrite::tests::reads_updates_and_deletes_get_the_subjects_predicate` | a covered read with an alias, in a join, in a CTE, a subquery and a union gets the condition on the subject's values for select; an update gets the update values; a delete with no delete values reaches no row; a table not covered, or another schema's table of the same name, is left as it is | **tested** |
| `rewrite::tests::inserts_are_checked_and_enforce_refuses_what_it_cannot_rewrite` | with enforcement, an insert of values the subject may insert passes as it is; another department, no covered column, an insert from a query, a value that is not a literal, a statement that does not parse and names a covered table, and a session with no subject are refused; without enforcement, the insert goes on and a read still gets its condition | **tested** |
| `rewrite::tests::table_and_upserts_of_a_covered_table_are_refused` | `TABLE t` of a covered table and an insert that updates on a conflict are refused; one that does nothing on a conflict is not | **tested** |
| `rewrite::tests::enforce_closes_the_ways_around_the_predicate` | a pattern covers a table's partitions; a `DO` block, a `CREATE` of a function, a view, a materialized view and a trigger, and a statement that does not parse are refused; an update that moves a row out of the subject's reach is refused; without enforcement a `DO` block goes on [further checks cut] | **tested** |
| `rewrite::tests::a_list_assignment_of_the_covered_columns` | an update that marks the soft-delete column needs the soft-delete values; an update of a row the column already marks needs them too | **tested** |
| `rewrite::tests::paths_of_joins_and_the_alias_a_name` | a path of one hop and of two becomes an `EXISTS` joined on each next table's key; an insert through a join, or an update that moves a row along its path, refused; a path through a table with no key, or one the map does not know, reaches no row | **tested** |
| `rewrite::tests::a_tree_path_multi_statements_and_a_broken_path` | a tree's path gets one `EXISTS`; a second statement that hides a read is refused; a `COPY` of a covered table refused [further cases cut] | **tested** |
| `rewrite::tests::levels_in_the_rewrite` | the row's level, an empty one read as 0, no higher than the subject's, on the row's own column or inside the path's `EXISTS`, on every action; a subject with no level reaches no row of a table that declares one, and a table with no level is as it was | **tested** |
| `rewrite::tests::rows_are_not_made_above_the_level` | an insert must name every level column of the table, with a whole number no higher than the subject's; an update may not raise one | **tested** |
| `rewrite::tests::a_hidden_parent_denies` | a task that follows its project gets the project's department and level inside the `EXISTS`, so a task of a project above the subject's level is hidden; through two tables, each one read; a subject with no level of the project's reads no task; a tree not conditioned again; a hop through a table nothing covers adds its own comparison only; a subject with select on every department gets no department comparison, but the path is still read and the project's level still hides its tasks | **tested** |
| `rewrite::tests::an_action_on_every_resource_leaves_the_dml_predicate_out` | the every-resource entry leaves the department comparison out and keeps the levels; with no level on the table, the statement is not rewritten at all; select on every department is not update on every department | **tested** |

Six more tests of the rewriter ran in the same run and are not quoted: the
renames of functions on the tree, a configured table's keys checked, and a
client's alias that looks like the rewrite's own.

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a compiler warning and the build lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test rewrite::tests::a_list_assignment_of_the_covered_columns ... ok
[...]
test rewrite::tests::a_hidden_parent_denies ... ok
test rewrite::tests::a_tree_path_multi_statements_and_a_broken_path ... ok
[...]
test rewrite::tests::an_action_on_every_resource_leaves_the_dml_predicate_out ... ok
test rewrite::tests::enforce_closes_the_ways_around_the_predicate ... ok
test rewrite::tests::inserts_are_checked_and_enforce_refuses_what_it_cannot_rewrite ... ok
test rewrite::tests::paths_of_joins_and_the_alias_a_name ... ok
test rewrite::tests::levels_in_the_rewrite ... ok
test rewrite::tests::reads_updates_and_deletes_get_the_subjects_predicate ... ok
test rewrite::tests::table_and_upserts_of_a_covered_table_are_refused ... ok
[...]
test rewrite::tests::rows_are_not_made_above_the_level ... ok
[...]
test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes.

## What to look for

- **The same shape as the policies.** The `EXISTS` over a path, the level
  read as 0 when empty, the every-resource entry dropping only the
  department: the rewrite writes what Schema Guard's policies say
  (`ex/p3/11-the-policies-text/`).
- **Refused, not guessed.** A hop with no key reaches no row, and with
  enforcement a statement the rewriter cannot make safe is refused rather
  than passed.
- **The path is read whoever asks.** The last check of the hidden-parent test
  is what the chapter's *A hidden parent denies in both modes* states for a
  subject that holds the action on every department.

## What it cannot show

- **A view or a function the statement does not name.** The rewriter sees
  only the statement; no test can show it seeing a view it was not told of.
  The three answers are the documentation's.
- **`signon` and the schema map.** The ids and the join keys are stand-ins;
  the proxy's tests that read `signon`'s tables and the map sit behind its
  `labac` feature and were not in this run, so the re-read on a refresh, a
  statement rewritten again under another token, and the three rounds
  without `signon` stay **shipped**.
- **A login that does not come through the proxy.** Nothing here reaches a
  database.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `ytproxy`'s
`src/rewrite_test.rs` (MIT), and which modules its `labac` feature switches on
from `src/lib.rs` and its manifest.
