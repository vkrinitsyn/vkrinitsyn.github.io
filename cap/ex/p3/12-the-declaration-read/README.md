# 12-the-declaration-read - a table's `security` key read, linked and checked

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for Schema Guard's crate, trimmed where marked. The suite
runs the crate's library and binary tests with its default features, on the
crate's tree at 2.6.1. Every test quoted is pure logic: it reads a declaration
from a YAML string, or parses and links a whole schema file as a deploy does,
and checks what comes back. None of them connects to a database. Nothing was
run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate and
`cargo`; these tests need no database.

**Chapter:** 3.12, *Declaring levels in the schema*
**Supports:** the sections *A row's clearance is a column, and the schema says
which one* - the key and what it holds; *`schemaPath` is a path of joins, not a
predicate* - steps, hops on one-column keys, the entity; *The alias is said
once, by the table that owns the column* - defined once, taken by the tables
that reach it whatever their order, the last column's name when nobody says
it; *Levels are named paths beside `dml`* - the map, the list as its short
form, levels alone; *What the file is checked for before any DDL runs*; and
*What the deploy refuses outright* - the refusals made when the file is read
or linked.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::a_declaration_is_read_and_checked` | a declaration of a path, an alias and a soft-delete column is read, and says nothing of a mode; a mode key on the table is refused by that name, not dropped; one step written as a string is the list of one; the alias left out is the column's name, and for a path of joins the last column's; a step that is not a column, a soft-delete column that is not one, a step that is no plain name, a first step in another table, and a path with no step are each a problem by name | **tested** |
| `security::tests::levels_are_read_and_checked` | the map of named paths: `dml` and each level beside it; one step as a string; a table of levels alone, with no alias and no soft-delete column then; a level given anywhere but in `schemaPath` refused by name; a name with no step, a map with no name, a name that is no plain name, `dml` in another case used as a level, refused; the map with `dml` alone and the list read as one declaration | **tested** |
| `security::tests::a_step_that_is_no_string_is_refused` | a step that is a number or a list, in the `dml` path or a level's, is refused and not dropped - one step fewer would end at another entity; a `schemaPath` that is neither a list nor a map of paths, the same | **tested** |
| `security::tests::a_schema_yaml_builds_the_proper_paths` | a schema file validated, parsed and linked as a deploy does: the defining table's alias; a table declared above its entity's table, saying no alias, taking the entity's; a path of two hops joined on each next table's own key; a projects table whose column is `code` defining the attribute `project`; the path registered as written; every declared table taken under either SQL-side mode and none when the mode is off | **tested** |
| `security::tests::the_files_checks` | the checked rewrite variant: a step in a table the file does not define, a column the table lacks, a hop's table with no one-column primary key, a hop against the foreign key the file declares, an alias said against its entity's, and one alias on two entities - each refused with what is wrong; an entity nobody defines taking the last column's name; with the checks off none of these refused, and the alias still linked | **tested** |
| `security::tests::a_levels_path_in_the_files_checks_and_recursion` | a level's path checked as the `dml` path is - a table outside the file, a missing column, a hop against its foreign key, each naming the level; not checked without the file's checks; a tree's level, a row's level read through its own parent, found to read its own table, and a level in the row's own column not | **tested** |

## The run

```
== schema_guard: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
running 208 tests
[...]
test security::tests::a_declaration_is_read_and_checked ... ok
[...]
test security::tests::a_levels_path_in_the_files_checks_and_recursion ... ok
[...]
test security::tests::a_schema_yaml_builds_the_proper_paths ... ok
test security::tests::a_step_that_is_no_string_is_refused ... ok
[...]
test security::tests::levels_are_read_and_checked ... ok
[...]
test security::tests::the_files_checks ... ok
[...]
test result: ok. 208 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.35s
```

## What to look for

- **No mode on a table.** The first test reads a declaration and finds no
  mode in it, and refuses one written there by name. What a deploy makes of
  the table is the deploy's, which is the chapter's section on the mode.
- **Refused, not dropped.** A step that is not a string is an error, because
  a path one step shorter is a path to another value; a misspelled key is an
  error for the same reason. Nothing the file says is silently left out.
- **Order does not matter.** In the schema file the item table comes before
  the orders table it reaches, and still takes the orders table's alias.
- **The checks are a variant.** The same broken files that the checked
  rewrite variant refuses link without complaint when the checks are off,
  which is what a deploy of several files needs.

## What it cannot show

- **A database.** These tests read and link; what PostgreSQL then does with
  the policies, and the refusals that consult the registry of earlier
  deploys, are the real-server tests' (`ex/p3/12-against-a-real-server/`).
- **The deploy refusing.** A tree found to read its own table is found here;
  the deploy refusing it under row-level security is shown against a real
  server for two tables reading each other.
- **Templates.** The children of a template counted as one definition are
  Part 2's example `ex/p2/06-template-refusals/`.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from Schema Guard's
`src/labac_test.rs` (MIT), the test module of `src/security.rs`. The keys the
tests refuse by name, and the level name the tests use for the security access
level, are described in words, as the chapter describes them.
