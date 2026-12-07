# 12-the-rights-of-a-caller - a form document, two callers, and what each is allowed

**Class: Illustrative** - read from `src/nocode/access.rs` at `f1f521f`
(`yui` 0.4.1, MIT): the fixtures and assertions of its unit tests, and the
row predicate's form from the module's doc. The module is in the tree and
not compiled; no run of its tests was read, so the rights below are what the
tests assert, not output.
**Requires:** to run the tests: a checkout of `yui` with the no-code module
added to the build, and `cargo test`.

**Chapter:** 5.12, *LABAC in the interface*
**Supports:** the sections *An action is a level to reach*, *A row is a
predicate the server adds*, *A field is hidden or read only below a level*
and *The browser hides; the server decides*.

## What it shows

The tests' form document:

```yaml
title: Test
base: table:shop.public.orders
schema: {}
uischema: {}
soft_delete: deleted_at
fields:
  margin: {level: 4, below: hidden}
  secret: {readonly: true}
```

`margin` is hidden from a caller under level 4; `secret` is read only for
everyone. The rights `rights(caller, doc)` gives the two Role callers -
`yui`'s own sign-in, Oper or above writing, below that reading:

| | a Role caller who may write | a Role caller who may only read |
|---|---|---|
| level | 5 | 1 |
| actions | select, insert, update, soft_delete, delete | select |
| `margin` | shown | hidden |
| `secret` | read only | read only |

Without `soft_delete` in the document, the writer's actions are four, no
soft delete. A write naming `secret` and `name` is checked by
`refused_fields`, which returns `["secret"]`: the request is refused whole.

A form with a row rule, `rows: {column: region, kind: region}`, adds no
filter for a Role caller (`row_filter` is `None`). For a LABAC caller the
module's doc gives the predicate's form, appended to the `WHERE` of every
statement the form's runner builds:

```sql
"region" = ANY($n)       -- the person's values as one text-array parameter
FALSE                    -- when they reach none
```

## What to look for

- **The rights are for drawing.** They tell the page which buttons and
  fields to show; the server checks the write again with
  `refused_fields` and the row predicate, whatever the page sent.
- **Role callers are coarse.** Two levels, 5 and 1, from `yui`'s groups;
  a level per resource comes only from a LABAC caller.
- **A Role caller has no row rule.** Row filtering is for LABAC callers
  only.

## What it cannot show

- **A LABAC caller.** No test in `access.rs` builds one with a level from
  `signon`, and the form routes build only the Role caller; the step that
  wires a LABAC caller is not done.
- **The proxy's rows.** The suite that would hold a form's rows to the
  proxy's, person by person, is planned, not written.

## Source

`src/nocode/access.rs` (`rights`, `row_filter`, `refused_fields`,
`may_edit_form`, the module doc, and the tests
`role_writer_gets_five_actions_with_soft_delete`,
`role_writer_gets_four_actions_without_soft_delete`,
`role_reader_gets_select_only`, `field_level_hidden_for_reader_shown_for_writer`,
`readonly_true_is_readonly_for_both`, `refused_fields_lists_readonly_field`,
`row_filter_is_none_for_role_caller`) - `yui`, MIT, at `f1f521f`.
