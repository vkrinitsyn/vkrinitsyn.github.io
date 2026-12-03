# 06-template-refusals - two coded refusals, two tested ones, and the gap

**Class: Verified** - the two row-security cases are lifted from two named
tests of the crate, `cargo test` runs them in CI under both of its feature
sets, and the assertions quoted below are theirs, copied from the test file.
The two coded refusals, **SG-E032** and **SG-E033**, have **no test** in either
repository and were **not run** here: what is shown for them is the message
template out of the locale file, which is a quotation from a source file and
not a transcript. `run.sh` shows no output at all.
**Requires:** `run.sh` needs `psql`, the `sge` binary, a database it may create
the schema `tmplx` in and two tables in `public`, and the four connection lines
of `sge.cfg`. No cluster, no container runtime, no Python. Reading the two
tested cases needs nothing but the crate: `cargo test a_templates_` in
`schema_guard/`.

**Chapter:** 2.06, *Table templates and custom SQL in a schema*
**Supports:** the section *Templates do not nest, and do not cross a file* -
the two coded refusals and that neither has a test; the section *One
declaration for many children: templates and row security* - the two alias
checks, that they are tested, and that they do not run under `sge`; and the
section *Status: one worked sample, and what actually covers it*, whose
2026-11-19 defect this directory reproduces and then fixes.

## What it shows

Four files, four answers, and the interesting part is that they do not all come
from the same place.

**`S1_0__e032.yaml` and `S1_0__e033.yaml` are the coded pair.** Both are
**shipped** and both fail the parse before a statement is generated, so nothing
of either file reaches the database - including, in the E033 case, the
`base_table` and the `users` that are entirely correct. Their message templates,
quoted from `schema_guard/locales/schema.yml` (keys `schema.not_a_template` and
`schema.no_template`, each translated into six languages):

```
SG-E032 Table %{table} references '%{template}' as template, but it is not marked as template: true
SG-E033 Table %{table} references template '%{template}' which does not exist
```

`%{table}` is written `"{schema}.{table}"` and `%{template}` is the reference
exactly as the file wrote it (**shipped**, `schema_guard/src/schema.rs`,
`resolve_templates`). Neither code is asserted anywhere: searching both trees
for `E032` and `E033` finds them raised in `locales/` and `src/` and in no test.

**`S1_0__e033.yaml` is not a contrived file.** It is the repository's own sample
as it stood until 2026-11-19: `schema_guard/tests/example_template.yaml`'s
`orders` named `audit_template` and the file defined only `base_table`, so the
only worked template sample in either repository did not parse - SG-E033 against
the documentation's own example. The crate's README prints that same declaration
and links the file at `test/example_template.yaml`, a path the repository does
not have; the directory is `tests/`. `S1_0__e033-fixed.yaml` is the sample as it
reads now, with the second template defined.

Two details of the refusal are worth more than the code. The loop collects every
reference of the list **before** merging any, so `public.base_table` resolving
buys nothing - the refusal names the second name. And the refusal fails the whole
document, not the one table.

**Chaining is impossible by the format rather than by a check.** There is no
cycle to detect and nothing in this directory can provoke one: `template` is
parsed as a boolean **or** as a list of names, never both
(**shipped**, `schema_guard/src/table.rs`, the `template` field's three-way
parse), and the validator's own schema says the same with a `oneOf`
(**shipped**, `schema_guard/src/schema.yaml`). A table that is a template cannot
name templates.

**`S1_0__outside-path.yaml` and `S1_0__alias-clash.yaml` are the tested pair,
and they are a matched pair.** Both are lifted from
`schema_guard/src/labac_test.rs`:

| file | test it is lifted from | what the test asserts |
|---|---|---|
| `S1_0__outside-path.yaml` | `a_templates_path_naming_its_table` | `"public.orders_t is a template, not a table"` |
| `S1_0__alias-clash.yaml` | `a_templates_children_are_one_definition` | `"alias dept names public.orders_2025.dept and public.orders_2026.dept"` |

The first is a path from a table that is no child, ending at the template. The
second is the same document with the templates taken out and the declaration
copied into both children by hand. The first case's two children link cleanly
and the second case's two tables do not - which is the argument of that section
in one line. A template is not a saving in typing here: the children of one
template count as **one** definition, because each child has its own copy of the
template's column, while two tables that each declare the column are two
entities fighting over one alias.

**And the gap, which is why `run.sh` runs those two last.** Both checks sit under
`if strict` in `link` (**shipped**, `schema_guard/src/security.rs`, three
`if strict` blocks), and `sge` calls `link(&mut schemas, false)` (**shipped**,
`sge/src/dbm_files.rs` line 192), its schema being spread over several files and
no one file carrying the whole traversal. So the library's tests refuse these two
documents and `sge` accepts them. Under `sge`, a path naming a template is
**not** refused at parse time.

## How to run it

```sh
# the two tested cases, which need only the crate
cd schema_guard && cargo test a_templates_

# the live half, which was not run for the book
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # six passes: two refusals, one apply, three plans
```

`run.sh` stages one file at a time into `./one` and runs `plan` on it, because
`sge` records a version once and five files at one version in one folder is a
different question (`ex/p2/03-s-every-pass/`). Only the fixed sample is migrated,
and only so that the accepted case can be read out of the catalog.

## What to look for

- **Which name SG-E033 reports.** It should be `audit_template`, the second
  entry of `template: [tmplx.base_table, audit_template]`, not the list and not
  the first entry. A refusal naming the whole list would mean the lookup is not
  per reference.
- **That `tmplx` is empty after the E033 pass.** `users` is a correct
  declaration in that file and it is not created. The refusal is the document's,
  not the table's.
- **In the E032 pass, that `base_table` is not created either.** It is an
  ordinary, valid table. Its only crime is being named by `users`.
- **A clean plan on the last two passes.** That is the finding of this
  directory, not a failure of the script: `sge` has the file-traversal checks
  off. If `sge` refuses either, `link` is being called with `strict` true
  somewhere this README has not found, and the chapter's paragraph on the limit
  is wrong - say so.
- **The column order of `tmplx.orders` after the migrate.** `changed_by` at
  position 1, from a template named second. That is
  `ex/p2/06-template-merge/`'s part 3 against a real catalog.

## What it cannot show

- **No output for E032 or E033.** This machine has no PostgreSQL, so neither
  refusal was provoked. The two message templates above are the locale file's
  text with its placeholders, not a transcript of a run, and the exact wrapping
  and prefix `sge` puts around a parse error is not reproduced here. `sge`
  appends the file name to it (**shipped**, `sge/src/dbm_files.rs`, the
  `format!("{e} ({file_name})")` on the `link` call), and whether the generator's
  own refusal is wrapped the same way is not read.
- **The two tested cases were not run here either.** They are quoted from the
  test file; `cargo test` was not run on this machine. What makes them
  **Verified** is that the crate's CI runs them on every push, under the default
  features and under `--features slog`
  (**shipped**, `schema_guard/.github/workflows/ci.yml`, the two-entry feature
  matrix), and that the files here are the documents those tests build inline.
- **Nothing here reaches PostgreSQL's own row security.** The two cases are
  about the *declaration* being consistent, which is a parse-time question. What
  a `security:` declaration deploys, and in which of its modes, is not this
  chapter's and not this directory's.
- **The six languages are not exercised.** Both codes are translated into six
  languages and the code to search for is the same in each
  (**shipped**, `schema_guard/locales/schema.yml`); only the English is shown,
  and no run sets `LANG`.
- **The sample's end-to-end cover is still missing.** Two integration tests take
  every YAML file in `schema_guard/tests/` as a sample and assert every
  non-template table's columns against a real catalog after a deploy - which is
  the merge checked against a catalog rather than against itself - but they sit
  behind the `sqlite` and `mysql` features and the CI matrix builds neither
  (**shipped**, `schema_guard/Cargo.toml`, the `[[test]]` `required-features`
  entries against `.github/workflows/ci.yml`). So the fixed sample parses in CI
  and is deployed in none of it.

## Source

`schema_guard/locales/schema.yml`, keys `schema.not_a_template` and
`schema.no_template`, for the two message templates and their six languages;
`schema_guard/src/schema.rs` `resolve_templates` for where they are raised, for
the collect-then-merge order, and for the lookup over one parsed document.
`schema_guard/src/table.rs` for the boolean-or-list parse of `template` and
`schema_guard/src/schema.yaml` for the validator's `oneOf`, which together are
why chaining has no check.
`schema_guard/src/labac_test.rs` for the two tested cases -
`a_templates_path_naming_its_table` and
`a_templates_children_are_one_definition`, both with review marks dated
2026-11-22 - and `schema_guard/src/security.rs`
`link` for the three `if strict` blocks they exercise and `of_child` for the path
rewrite they depend on. `sge/src/dbm_files.rs` line 192 for `link(..., false)`,
which is the gap. `schema_guard/tests/example_template.yaml` for the sample and
its own comment recording the 2026-11-19 failure to parse;
`schema_guard/README.md` for the declaration it prints and the
`test/example_template.yaml` link. `schema_guard/.github/workflows/ci.yml` and
`Cargo.toml` for what CI builds and what it does not. Chapter 2.06 for the
argument; `ex/p2/06-template-merge/` for what the fixed sample's list order makes
of the columns.
