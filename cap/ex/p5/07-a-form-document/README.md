# 07-a-form-document - a form over a table, as YAML, and the thirteen checks before it is saved

**Class: Illustrative** - the document and the failing cases below are the
fixtures of the unit tests in `src/nocode/validate.rs` at `f1f521f` (`yui`
0.4.1, MIT). The no-code module is in the tree and not compiled into the
binary, and no run of these tests was read, so no output is shown: what a
case produces is stated as the test asserts it.
**Requires:** to run the tests: a checkout of `yui` with the no-code
module added to the build, and `cargo test`; the module is not part of the
default build at `f1f521f`.

**Chapter:** 5.07, *No-code forms and flows: choosing a base*
**Supports:** the sections *Forms: JSON Schema, a UI schema, and JSON
Forms* - a form is a document with a base and parts - and *A form drafted
by a model, checked like any other* - the validator's thirteen rules.

## What it shows

The tests' table: `shop.public.orders`, with the columns `id` (the key),
`photo` (`bytea`), `doc` (`jsonb`) and `customer_id` (`integer`, a
reference to `public.customers(id)` labelled by `name`). A document over
it that has no problem:

```yaml
title: Test
base: table:shop.public.orders
schema:
  type: object
uischema:
  type: VerticalLayout
  elements:
    - type: Control
      scope: "#/properties/id"
fields:
  photo:
    view: image
  doc:
    view: json
  customer_id:
    label_col: name
access:
  select: 1
  insert: 2
```

`base` names what the form edits; `schema` is merged over the JSON Schema
generated from the table; `uischema` is a JSON Forms UI schema; `fields`
gives a cell's view and a reference's label column; `access` gives the
level each action needs. A field the document does not name keeps its
generated form.

The thirteen rules, as the validator's own comment lists them, with the
place a problem is reported at in the tests that break them:

| # | rule | a test's case, and the problem's place |
|---|---|---|
| 1 | it parses as a form document | `not: valid: yaml: [[[` - at the top |
| 2 | a later version keeps the stored base | the same document over `table:other.public.orders` - `base` |
| 3 | every `fields` key is a field of the generated form | `nonexistent` - `fields.nonexistent` |
| 4 | a view fits its column's type | `id` as `image` - `fields.id.view` |
| 5 | `encrypted` has `scheme: kcrypt` and a `key`; `reveal` is an action | `photo` as `encrypted` alone - `fields.photo.scheme`, `fields.photo.key` |
| 6 | a nested `form:` is a known form and not this one | `unknown/form`, or the document's own path - `fields.doc.form` |
| 7 | `label_col` only on a column with a reference | - |
| 8 | `level` 1 to 6; `min <= max` | - |
| 9 | UI schema types are JSON Forms'; a Control's scope is a field | - |
| 10 | `access` keys are actions, levels 0 to 6 | - |
| 11 | a `{query: ...}` metadata source is one `SELECT` | - |
| 12 | `rows.column` and `soft_delete` are fields | - |
| 13 | `schema` is a JSON object | - |

A dash is a rule this README did not pair with a test's case; the file has
tests for them too. The actions `access` may name are `select`, `insert`,
`update`, `soft_delete`, `delete` and `ddl`.

## What to look for

- **The document says only what the catalog does not.** No column is
  declared; the table's columns, types and key are read from the database
  and the document overrides.
- **Every problem has a place.** A failure is a dotted path into the
  document and a text, so a page can mark the field.
- **The same check for any author.** The validator's first line: every
  document is checked before it is saved, "whoever wrote it - a person or
  the model service".

## What it cannot show

- **A form on a screen.** `FormView.vue` would render this through JSON
  Forms; it is not routed.
- **A run.** No result of these tests was read, and the suite over the
  forms' API, S7a, failed in the lab run because the routes are not
  mounted (chapter 08).

## Source

`src/nocode/validate.rs` (`validate`, `ACTIONS`, `UI_TYPES`, and the tests
`valid_document_no_problems`, `rule1_parse_error` to `rule6_form_is_own_path`)
and `src/nocode/model.rs` (`Base`) - `yui`, MIT, at `f1f521f`.
