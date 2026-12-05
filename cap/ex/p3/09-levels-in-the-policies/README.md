# 09-levels-in-the-policies - the department list and the level comparison, side by side

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for Schema Guard's crate, trimmed where marked. The suite
runs the crate's library and binary tests with its default features, on the
crate's tree at 2.6.1. The levels in a table's declaration first appear in the
crate's 2.6.0 release notes, which say that release is not published yet,
though crates.io lists `schema_guard_tokio` 2.6.0, published 2026-11-29; which
release carries them is chapter 12's question. Both tests quoted are pure
logic: they read a schema file from a string and build the policies' text, and
touch no database. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate and
`cargo`; these tests need no database.

**Chapter:** 3.09, *LABAC defined*
**Supports:** the sections *An attribute says which rows; a level says how far
up* - both halves ANDed, and a table that declares a level alone; *Named
levels: the security access level, and any other name a table declares* - a
level's name is letters, digits and underscores, and a row with no level
counts as 0; and *What a level buys over plain ABAC: one comparison instead of
a list of ids* - the department condition against a list, the level a single
comparison, and a level reached through a join inside an existence check.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::levels_in_the_policies_and_the_registry` | from a schema with three tables - one with a department and the security access level of its own, one that reaches both through its project and has a review level of its own, one with a level alone - the policy for each action is the department condition AND each level's comparison: the person's level at least 1 and the row's level, an empty one read as 0, at most the person's; the department condition is `labac.any_id(...)` OR the row's department in `labac.ids(...)`; a level through a join sits inside an `EXISTS` over the joined table; the table of a level alone gets four policies, none with a department condition; under the mode where the proxy rewrites, the levels are registered and no policy is made | **tested** |
| `security::tests::levels_are_read_and_checked` | a declaration names its paths in one map, `dml` for the department and every other name a level; several levels, and a level alone, are read; a level's name that is not letters, digits and underscores is refused, as is a path to a column the table does not have | **tested** |

## The run

```
== schema_guard: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling schema_guard_tokio v2.6.1 [path cut]
[...]
running 208 tests
[...]
test security::tests::levels_are_read_and_checked ... ok
test security::tests::levels_in_the_policies_and_the_registry ... ok
[...]
test result: ok. 208 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.35s
```

## What to look for

- **The list and the comparison are different shapes.** The department
  condition reads a list of ids the session was given for the action; the
  level condition reads one number per name and the row's own column. The
  first is as long as the person's reach; the second is the same text for
  every person.
- **`any_id` comes first.** When a subject has the action on every
  department, the department condition is true without the list, and only
  the comparison is left - the entry on `*` of the chapter's section 9.
- **A level alone.** The table with no department gets the comparison and no
  department condition at all.
- **0 is the floor.** The comparison asks for a person's level of at least 1,
  and reads a row's empty level as 0: a person with no level reaches no row,
  and an unlabelled row is the lowest.

## What it cannot show

- **A decision of `signon`'s.** These tests build the policies' text; what
  `labac.ids`, `labac.any_id` and `labac.level` answer for a person is
  `signon`'s evaluator, whose tests were not in this run (see
  `ex/p3/09-the-crates-labac-tests/`).
- **A database applying them.** No policy here is installed or evaluated by
  PostgreSQL. Where a row is actually filtered is chapters 11 and 12.
- **The proxy's rewrite.** Under the proxy's mode the test checks only that
  the levels are registered; the rewrite is `ytproxy`'s and chapter 11's.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from Schema Guard's
`src/labac_test.rs` (MIT), the test module of `src/security.rs`. Which
features the suite builds is read from the nightly's script.
