# 08-the-form-table - where a form's versions live, as `schema_guard` declares it

**Class: Illustrative** - read from `src/nocode/yt_nc.yaml` and
`src/nocode/store.rs` at `f1f521f` (`yui` 0.4.1, MIT). The file is deployed
by the no-code module, which is not compiled; no table was made for this
book and no output is shown.
**Requires:** to make the tables: `schema_guard` (or `sge`) against a
cluster database, with `$SCHEMA` set.

**Chapter:** 5.08, *The no-code plan*
**Supports:** the section *The tables the forms keep themselves in* - a
form version as a row, draft or published, a unique path and version, the
retry on a collision, and no history table for forms.

## What it shows

The form table, trimmed to its columns (the declaration's `constraint`
blocks folded into the right-hand column):

```yaml
database:
  - schema:
    schemaName: $SCHEMA
    tables:
      - table:
          tableName: yt_nc_form
          description: >
            A form version. The composite unique key (path, version) cannot be expressed here
            because schema_guard has no multi-column unique key; store.rs creates the index
            yt_nc_form_path_version itself.
```

| column | type | |
|---|---|---|
| `id` | `uuid` | primary key, `gen_random_uuid()` |
| `path` | `text` | not null - the form's name, e.g. `shop/orders` |
| `version` | `integer` | not null - the version within the path |
| `state` | `text` | not null, `'draft'` - draft or published |
| `base` | `text` | not null - `table:...`, `function:...` or `config:...` |
| `doc` | `text` | not null - the document, YAML |
| `created_by` | `uuid` | the account that saved the version |
| `created_at` | `timestamptz` | not null, `now()` |
| `note` | `text` | an optional note |

The declaration's six tables, and which of them has a history table beside
it:

| table | history table declared |
|---|---|
| `yt_nc_form` | none |
| `yt_nc_flow` | `yt_nc_flow_history` |
| `yt_nc_run` | none |
| `yt_nc_step` | none |
| `yt_nc_signoff` | none |

## What to look for

- **A version is a row.** An edit saves a new draft; publishing changes
  which version forms open; a published row is not changed.
- **The unique key is the code's.** `schema_guard` cannot declare a
  two-column unique key, so `store.rs` makes the index itself, and two saves
  of one path that collide on it retry once with the next version.
- **No history for the documents people edit.** The form table, the one an
  editor writes to, has no history table; the flow table has one.

## What it cannot show

- **The tables existing anywhere.** Nothing deploys them in 0.4.1.
- **A replicated form.** That the tables replicate like any table is the
  plan's statement, with no run behind it.

## Source

`src/nocode/yt_nc.yaml` and `src/nocode/store.rs` (`yui`, MIT, at
`f1f521f`).
