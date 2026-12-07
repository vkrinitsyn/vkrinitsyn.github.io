# 05-the-table-list - what an editor of table settings starts from, read on the leader

**Class: Verified** - the test lines below are suite S14's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:59 UTC, three
`dbinvent/yt` 1.21.11 nodes), read in `target/suites/s14.log` under the
`yui` tree on lab3. The tree run was `8a808fd` with uncommitted changes,
committed as `263e232`; the published 0.4.1 (`f1f521f`) differs from it
only in a workflow file. The answer's shape and the SQL are read from
`src/ytc/tabl.rs` at `f1f521f`. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s14` on the lab's
docker host.

**Chapter:** 5.05, *Configuration as rows, edited safely*
**Supports:** the sections *Reading: the table list* and *Writing: ten
fields and a commit level* - the list's entries and statuses, a put and a
delete of a table's settings, and who may do which.

## What it shows

`GET /c/tables/{cid}` answers an array, one entry per base table outside
`pg_catalog` and `information_schema`, read on the cluster's leader. An
entry's shape, with placeholder values:

```json
{"schema": "public", "name": "<t>", "full_name": "public.<t>",
 "columns": [{"name": "id",   "data_type": "integer", "is_nullable": false, "column_default": null},
             {"name": "note", "data_type": "text",    "is_nullable": true,  "column_default": null}],
 "has_yt_trigger": false, "has_config": false, "config": null,
 "status": "not_configured"}
```

The columns and triggers come from `information_schema`; `config` is the
table's module `A` row as `yt_ct_decode(value)::text` prints it, from

```sql
SELECT name, yt_ct_decode(value)::text as value FROM <config table> WHERE module = 'A'
```

and `status` is the pair of booleans:

| `has_yt_trigger` | `has_config` | `status` |
|---|---|---|
| true | true | `ok` |
| true | false | `needs_config` |
| false | true | `needs_trigger` |
| false | false | `not_configured` |

What S14 asserts of it: a new table `public.<t> (id int PRIMARY KEY, note
text)` is listed with the columns `id` and `note`, no trigger, no settings,
and a status that is not `ok` (`a1`); after
`PUT /c/tables/{cid}/config/public/<t>` with `{"timeout_sec": 30}` it has
settings and a `config`, and after `DELETE` of the same path it has none
(`b1`); a User and an Oper of the cluster read the list and get 403 on every
write, an Admin's put is 200, and a Guest's read is 403 (`e1`); `shard` or
`az` as a flag is 400 and nothing is stored (`f1`).

## The run

```
running 10 tests
test a1_a_new_table_is_listed_with_its_columns_and_status ... ok
test b1_a_tables_config_is_put_and_deleted ... ok
test b2_a_tables_trigger_is_made_and_dropped ... ok
test b3_trigger_all_and_config_all_reach_every_node_then_the_table_is_synced ... ok
test c1_wipe_drops_the_trigger_and_the_config_wipe_all_on_every_node ... ok
test d1_compare_names_a_table_missing_on_a_node ... ok
test e1_a_user_reads_an_oper_does_not_change_an_admin_does ... ok
test e2_a_hostile_table_name_changes_nothing ... ok
test f1_a_shard_or_az_flag_is_refused ... ok
test f2_trigger_all_on_a_missing_table_fails ... ok

test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.92s
```

The same run as `ex/p5/01-a-table-under-replication/`; this example reads
`a1`, `b1`, `e1` and `f1` from it.

## What to look for

- **Status is the useful field.** `needs_trigger` is a table with settings
  that is not replicated; `needs_config` is one replicated on defaults.
- **The leader's catalog.** The list reads the node the one-node routes
  write to, so a table listed is a table those routes can change.
- **No types.** `data_type` is the column's; nothing in the answer says a
  setting's type, range or choices.

## What it cannot show

- **A save keeping a field.** `b1` puts a timeout and checks that settings
  exist, not what the stored value holds; the next example models that.
- **A page.** No routed page calls the list.

## Source

`tests/tables_test.rs`; `src/ytc/tabl.rs` (`TableTreeData`, `ColumnInfo`,
`get_tables`, `leader_of`) - `yui`, MIT, at `f1f521f`; the lab run's
`target/suites/s14.log`.
