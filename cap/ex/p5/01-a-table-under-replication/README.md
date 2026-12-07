# 01-a-table-under-replication - three requests, and the SQL each becomes on a node

**Class: Verified** - the test lines below are suite S14's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:59 UTC, three
`dbinvent/yt` 1.21.11 nodes in docker), read in `target/suites/s14.log`
under the `yui` tree on lab3. The tree run was `8a808fd` with uncommitted
changes, committed as `263e232`; the published 0.4.1 (`f1f521f`) differs
from it only in a workflow file. The SQL is quoted from `src/ytc/tabl.rs`
at `f1f521f` (`yui`, MIT). Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: the lab's docker host, the
`dbinvent/yt` image, and `tests/run.sh s14` from a checkout of `yui`.

**Chapter:** 5.01, *Why a cluster needs a face, and why SQL stays the API*
**Supports:** the section *What the face writes, and through what* - a
table's settings written through the extension's encoder on the leader, the
trigger written out by `yui` itself; and *Re-typing an operation is how a
view becomes a control plane* - the all-nodes routes, one of which reports a
node that refused and one of which does not.

## What it shows

Four of `yui`'s table routes and the statement each sends. `{cfg}` is the
cluster's configuration table, whose name `yui` learned from `yt_info('r')`
when the cluster was discovered; the names are quoted by `quote_ident`,
which doubles a quote inside.

| request | where | statement |
|---|---|---|
| `PUT /c/tables/{cid}/config/{schema}/{table}` | the leader | `UPDATE {cfg} SET value = yt_ct_encode($2) WHERE name = $1 AND module = 'A'`, or the `INSERT` of the same when no row is there |
| `PUT /c/tables/{cid}/config-all/{schema}/{table}` | every node | `INSERT INTO {cfg}(name, value, module) VALUES ($1, yt_ct_encode($2), 'A') ON CONFLICT (name, module) DO UPDATE SET value = yt_ct_encode($2)` |
| `POST /c/tables/{cid}/trigger` | the leader | `CREATE TRIGGER "yt_sync_<table>" AFTER INSERT OR UPDATE OR DELETE ON "<schema>"."<table>" FOR EACH ROW EXECUTE FUNCTION yt_synchronize()` |
| `POST /c/tables/{cid}/trigger-all` | every node | the same, as `CREATE OR REPLACE TRIGGER` |

`$1` is `<schema>.<table>`, `$2` the table's settings as the JSON the
extension's encoder takes (chapter 05 prints one). The first two hand a
value to the cluster's function; the last two are `yui`'s own statement of
what putting a table under replication means.

The suite's requests, as the test source writes them, against a table it
made on every node first:

```
POST /c/tables/{cid}/trigger      {"schema": "public", "table_name": "<t>"}
DELETE /c/tables/{cid}/trigger/public/<t>
POST /c/tables/{cid}/trigger-all  {"schema": "public", "table_name": "<t>"}
PUT  /c/tables/{cid}/config-all/public/<t>   {}
```

An empty body is the default settings: `half`, an 8-second timeout. After
each, the test asks the node itself, not `yui`:

```sql
SELECT 1 FROM pg_trigger
 WHERE tgrelid = 'public.<t>'::regclass AND tgname = 'yt_sync_<t>'
   AND NOT tgisinternal
```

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

The fixture line before it (`== 23:59:02 [s14] nodes n1 n2 n3 up (cluster
<uuid>)`) is cut.

## What to look for

- **One node, then every node.** `b2` makes the trigger through the
  one-node route and finds it on exactly one of the three nodes; `b3` makes
  it through `trigger-all` and finds it on all three, and only then does the
  table list say `ok`.
- **The two all-nodes routes disagree.** `f2` makes a table on one node
  only and asks `trigger-all` for it: the answer is an error naming the
  nodes it was "not made on". The configuration route has no such test, and
  its code skips a node it cannot reach and drops a failed statement's
  error (`let _ = conn.execute(...)`), then answers `true`.
- **A name stays a name.** `e2` sends a table name carrying a quote, a `;`
  and a `DROP TABLE`; the request fails as a table that does not exist, and
  the table is still on every node.
- **A flag the encoder cannot hold.** `f1`: `shard` or `az` as a bare flag
  is refused with 400 and nothing is stored; a shard needs a column and a
  zone rule needs zones, which the extension's own encoder takes from
  `ytctl --encode-table-cfg`.

## What it cannot show

- **What the extension's own set-up of a table does.** That is the
  comparison the chapter's rule is about, and no test makes it: the suite
  checks that `yui`'s trigger exists, not that a table put under replication
  by `yui` is in the same state as one put there any other way.
- **A partial `config-all`.** No test takes a node away mid-request.
- **A page.** These routes are reached by the suite over HTTP; no page of
  0.4.1 calls them.

## Source

`tests/tables_test.rs` and `tests/suites/s14.sh` (`yui`, MIT, at
`f1f521f`) for the requests and the checks; `src/ytc/tabl.rs` for the
statements (`upsert_table_config`, `add_config_all_nodes`,
`create_table_trigger`, `create_trigger_all_nodes`, `quote_ident`); the lab
run's `target/suites/s14.log` for the result.
