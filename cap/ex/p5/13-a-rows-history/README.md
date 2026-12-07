# 13-a-rows-history - how a form finds a row's history table, and the one query it sends

**Class: Illustrative** - read from `src/nocode/sg.rs` and
`src/nocode/runner.rs` at `f1f521f` (`yui` 0.4.1, MIT). The no-code module
is not compiled; no history panel has been shown and no output exists.
**Requires:** a build with the no-code module, a form over a table, and a
history table beside it that something other than `yui` fills.

**Chapter:** 5.13, *Audit in the interface*
**Supports:** the section *In the tree: a row's history, beside its form* -
the three ways the table is found, the read by key, at most 200 rows,
newest first, and that `yui` writes nothing to it.

## What it shows

How the history table is found, in order (`sg.rs`'s module doc):

1. the form's `history` option names it, as `<schema>.<table>`;
2. `auto` and a `schema_guard` YAML given: the table's `history:` key -
   the unit test's YAML says `history: audit.orders_hist` for `orders`;
3. `auto` otherwise: `orders_history`, `orders_hist`, `orders_log` in the
   same schema (the unit test's list for `orders`), the first that holds
   every key column of the table and a timestamp column.

The query `history()` sends, for a table whose key is `id` and whose first
timestamp column is `updated_at`:

```sql
SELECT to_jsonb(t.*) FROM "audit"."orders_hist" t
 WHERE "id" = $1 ORDER BY "updated_at" DESC LIMIT 200
```

The key values are parameters; with no timestamp column there is no
`ORDER BY`. The panel, `HistoryPanel.vue`, puts `changed_at`, `changed_by`
and `op` first when the rows have them.

## What to look for

- **Read only.** Nothing here inserts into the history table. Who changed
  a row is whatever the database's triggers or the application wrote; `yui`
  does not add the person it knows.
- **The order is the form's table's column.** `ORDER BY` uses the first
  timestamp column of the form's own table, which holds when the history
  table repeats it, as a full copy of the row does.

## What it cannot show

- **A history.** No form is routed; no row's history has been read through
  `yui`.
- **Who.** A history table without a `changed_by` column shows no person
  at all, and nothing in `yui` requires one.

## Source

`src/nocode/sg.rs` (the module doc, `HISTORY_SUFFIXES`,
`check_history_table`, and its unit tests), `src/nocode/runner.rs`
(`history`), `web/src/nocode/renderers/HistoryPanel.vue` - `yui`, MIT, at
`f1f521f`.
