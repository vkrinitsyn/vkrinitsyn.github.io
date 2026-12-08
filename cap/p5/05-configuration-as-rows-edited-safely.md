---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "05"
order: 505
title: "Configuration as rows, edited safely"
permalink: /cap/5/05-configuration-as-rows-edited-safely/
---

# 05. Configuration as rows, edited safely

> YT Cluster's configuration is rows in a configuration table, and an
> interface over it is safe when what it writes is exactly what the operator
> meant and nothing else. This chapter takes the one kind of configuration row
> `yui` writes today - a table's replication settings - and follows it from
> the list `yui` reads, through the request an Admin sends, to the statement
> that lands on the leader. It then shows where "safely" holds and where it
> does not: `yui` writes a whole value from ten fields, so a save resets what it
> does not show. Last, it describes the typed cell editors of the no-code
> forms - in the tree in 0.4.1, shipped in 0.4.2. The reader should finish able to put a table
> under replication through `yui`, predict the row it writes, and know which
> settings a `yui` save will overwrite.

## What `yui` edits, and what it does not

The cluster's configuration table holds many kinds of rows, by module letter.
`yui` writes one kind: module `A`, a table's replication settings, one row per
table, named `<schema>.<table>`. It also writes `node_run` rows to pause and
resume nodes, which are operations rather than settings and belong to chapter
01's account of writes. No route of `yui` writes any other module: there is no
general editor of the configuration table, no route that sets a cluster or a
node setting, and no route that reads a setting's effective value.
**Derived** from the route table and `src/ytc/tabl.rs`.

`yui`'s own configuration - the encrypted row of clusters, nodes and users -
is a different thing in a different database, and chapter 02 owns it.

## Reading: the table list

`GET /c/tables/{cid}` is what an editor of table settings starts from. It runs
on the cluster's leader - found by asking each node's `yt_info('e')` for its
`leader` row, and the first node if none names one `yui` knows - and returns
every base table outside the system schemas, with:

- its columns: name, type, nullability, default;
- whether a trigger on it calls `yt_synchronize`;
- its module `A` row, decoded by the extension's `yt_ct_decode`, if it has
  one;
- a status: `ok` (trigger and settings), `needs_config` (trigger, no
  settings), `needs_trigger` (settings, no trigger), `not_configured`.

Any reader of the cluster may list. **Tested**: S14
`a1_a_new_table_is_listed_with_its_columns_and_status` and
`e1_a_user_reads_an_oper_does_not_change_an_admin_does`.

The status is the useful part. A table with settings and no trigger is not
replicated, and a table with a trigger and no settings is replicated on
defaults; the list says which, per table, from the leader's own catalog.

*Example: `ex/p5/05-the-table-list/`.*

<figure>
<img src="/cap/img/p5-05-table-status.svg" alt="a two by two grid of trigger and settings giving the four statuses not_configured, needs_trigger, needs_config and ok, beside where each fact is read on the leader">
<figcaption><b>Figure 5.05.1.</b>
The four statuses of the table list as a grid of its two facts, what each
cell means for replication, and where `yui` reads the facts.
</figcaption>
</figure>

## Writing: ten fields and a commit level

An Admin of the cluster writes a table's settings with
`PUT /c/tables/{cid}/config/{schema}/{table}` and a JSON body of these fields:

| field | default | written as |
|---|---|---|
| `timeout_sec` | 8 | the same |
| `aggregate_timeout` | true | the same |
| `sequential_consistency` | false | 0 or 1 |
| `cluster_commit` | `"half"` | `{"at_least": 0, "mode": 1}`; a node count `n` (1 to 65535) is `{"at_least": n - 1, "mode": 2}` |
| `document_merge` | false | a `merge` object of its defaults, or null |
| `on_commit_python`, `on_commit_etcd`, `on_commit_queue` | false | the same |
| `shard`, `az` | false | refused when true |

`shard` and `az` are refused because a flag cannot say them: a shard policy
names its column and an availability-zone rule names its zones, and the
refusal says to set them with `ytctl` instead. **Tested**: S14
`f1_a_shard_or_az_flag_is_refused`.

`yui` turns the fields into the JSON the extension's encoder takes - every
field of a table's configuration, as `yt_ct_decode` prints a stored one - and
writes it on the leader, because the extension takes a configuration row
there only:

```sql
UPDATE <config table> SET value = yt_ct_encode($2)
 WHERE name = $1 AND module = 'A';
-- or, when there is no row yet
INSERT INTO <config table>(name, value, module) VALUES ($1, yt_ct_encode($2), 'A');
```

The table's name and the value are parameters, never spliced into the
statement. `DELETE` of the same route removes the row. **Tested**: S14
`b1_a_tables_config_is_put_and_deleted`, with an Oper refused and an Admin
allowed by `e1`.

From the leader the row travels as any configuration row of the cluster
does; how is the cluster's subject, not `yui`'s. What `yui` adds is that it
picked the node where the write is taken, rather than any node.

## A save writes the whole value

The table above has ten fields. A table's stored settings have more:
`wal`, `recon`, `ignore_col`, `filter`, `db_source`, `az_routing`,
`shard_cfg`, `parallel_apply`, `ts_col`, `blob`, `cluster_sequence`, `asz`
and `on_commit_clickhouse` among them. `yui` writes each of those too, every
time, with its empty or default value. It does not read the stored row
before it writes. **Derived** from `TableConfigRequest::to_db_json`.

So a save through `yui` is not an edit of the fields on its form; it is a
replacement of the table's settings with the form's fields plus defaults. A
table whose shard policy, ignored columns or row filter were set another way
loses them when an Admin changes its timeout in `yui`. Nothing on the request
or in the answer says so.

Nor is there a check that the row is still the one the form was filled from.
`yui`'s own configuration row is saved by compare-and-swap on its checksum
(chapter 02); a table's settings are saved by plain `UPDATE`, and the last
writer wins.

This is the chapter's central finding, and the fix it points to is the
chapter's title: read the stored value, change only the fields the operator
changed, and refuse the write if the stored value moved since it was read.

*Example: `ex/p5/05-a-save-writes-the-whole-value/`.*

<figure>
<img src="/cap/img/p5-05-whole-value.svg" alt="the request's ten fields with one changed, the twenty-one fields yui writes with eleven fixed, a stored value whose fields set another way are struck through as reset, the plain UPDATE, and a dashed panel of what a safe edit would need">
<figcaption><b>Figure 5.05.2.</b>
One save of a table's settings: the request, the value built from it alone,
a stored value with settings set another way and the ones the save resets,
and the statement that lands. The dashed panel is what the chapter's title
asks for and 0.4.1 does not do.
</figcaption>
</figure>

## The same write on every node

Two routes act on every node of the cluster instead of the leader:

| route | what it does on each node |
|---|---|
| `PUT /c/tables/{cid}/config-all/{schema}/{table}` | `INSERT ... ON CONFLICT (name, module) DO UPDATE SET value = yt_ct_encode($2)` |
| `DELETE /c/tables/{cid}/wipe-all/{schema}/{table}` | drops `yui`'s trigger and deletes the row |

Both skip a node they cannot reach, ignore a statement a node refuses, and
answer `true`. **Tested** that both reach every node in the good case: S14
`b3_trigger_all_and_config_all_reach_every_node_then_the_table_is_synced` and
`c1_wipe_drops_the_trigger_and_the_config_wipe_all_on_every_node`.
**Derived** that a partial failure is reported as success. The leader-only
route above exists because the extension takes a configuration row on the
leader only; a write of the same row to every node is a write the followers
may refuse, and `yui` would not say they did.

## Help, defaults, and no types

`POST /c/help` returns the help text of the fields it is asked about, from
`yt_info('h')` of the database `yui` itself runs on - the node beside it, not
a chosen node of a cluster. That and the table list are what `yui` reads about
configuration. Neither carries a field's type, range or choices, because no
source in the cluster publishes them; `yui`'s validation of a table's
settings is the shape of its own request - a timeout that fits in 16 bits, a
commit count from 1 to 65535 - and the extension's encoder after it.
**Derived**.

## The typed cell editors of the no-code forms

The no-code work of chapters 07 and 08 carries the editor this chapter's title
describes. In 0.4.1 it was in the repository and not in the binary: the
module `src/nocode` not compiled, its pages not routed. 0.4.2 ships it. What
it holds for configuration:

- **A form over a configuration module.** A form's base may be a table, a
  function or a configuration module, and a form over a module is generated
  from what the database says of it.
- **Metadata from sources, in order.** A field's default, help, type, range
  and choices come from the form's own `fields`, from one read-only `SELECT`
  whose columns are named `name`, `default_value`, `description`, `type`,
  `min`, `max`, `choices`, and from the columns' comments - the first source
  that gives an attribute wins it. A query of `yt_help_with_defaults` fits as
  it is. This is how types would reach a form while the cluster publishes
  none.
- **The table's cluster settings beside its form.** A form over a table reads
  the table's replication settings and shows notes - not synced, columns not
  synced, filtered, merged, needs every node, sharded, read only, no key - and
  refuses a write the first blocking note forbids.
- **Cell renderers.** A JSON cell as a table of its paths, an encrypted cell
  shown masked and revealed only by a level that reaches its `reveal` action,
  decrypted on `yui`'s server, and a binary cell shown by what its first bytes
  say it is. A JSON column the form says nothing of is drawn as the table of
  its paths.
- **A cell drawn by another form** (0.4.2). A JSON value whose field names a
  form is shown and edited through that form - one object, or a table of
  rows - so a value nested in another is edited with its own fields, labels
  and checks, and the server checks it against that form on every save.

**Shipped** in 0.4.2, and **tested** by one run each: S7a opens the
generated form of a table, a function and a configuration module through the
API (18 passed); S7e edits a table's rows through a form in a browser, with
the table's cluster-settings note, a JSON cell drawn by another form and a
JSON column as the table of its paths. The encrypted and binary cells have
no suite yet (S7d is a plan). In 0.4.1 S7a failed 11 of its 13 tests because
the module was not mounted; chapter 08 owns its state.

## Where the argument fails

**A save resets what the form does not show.** The central finding, above.

**Last write wins on a table's settings.** No compare, no version.

**All-nodes routes answer success for a partial write.**

**One module only.** An operator who needs to change any cluster or node
setting uses SQL or `ytctl`; `yui` neither writes nor reads it.

**No types from the cluster.** The forms of 0.4.2 take a field's type from
a table's columns, from the form or from a metadata query; for a
configuration module the cluster publishes none, so there a type is only as
good as the query an author writes per form.

**Nothing is measured.** No source counts how often an operator edits a
table's settings, or what a wrong one cost.

## What follows

Chapter 06 is what `yui` needs from a node before any of this works - the
extension, the configuration table, a leader that answers - and what it needs
of its own configuration to start. Chapters 07 and 08 are the no-code forms
the cell editors belong to.

## Examples

One is **verified**: suite S14's tests of the table list and of a put and a
delete, as the lab run logged them. One is **simulated**: a program run on
the machine this book was written on, modelling the function that builds a
save's value, and its real output. `ex/README.md` defines the classes.

- `ex/p5/05-the-table-list/` - the list's entry with its fields, the query
  that decodes the settings, the four statuses, and what S14 asserts: a new
  table listed with its columns, a put and a delete of its settings, who may
  read and who may write, and a bare `shard` flag refused. It marks that no
  test checks what a save keeps.
- `ex/p5/05-a-save-writes-the-whole-value/` - the JSON a save of one
  changed timeout builds, all 21 fields of it, set beside a stored value
  with settings made another way: six fields change, five of them not asked
  for. It marks that the stored value is the program's invention and the
  extension's encoder is not modelled.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `src/ytc/tabl.rs` - `leader_of`, `get_tables` (the query, `yt_ct_decode`,
  the four statuses), `ClusterCommit`, `TableConfigRequest` and its defaults,
  `to_db_json` (every field, `shard`/`az` refused), `upsert_table_config`,
  `delete_table_config`, `add_config_all_nodes`, `wipe_table_all_nodes`,
  `router`, the `[cfgtabl]` unit test.
- `src/ytc/node_api.rs` - `help_info` (`/c/help`); `src/ytc/db.rs` -
  `yt_info('h')`, `store_config` (the compare-and-swap of `yui`'s own row).
- `src/nocode/meta.rs` (metadata sources), `src/nocode/tblcfg.rs` (the
  table's cluster settings and the notes), `src/nocode/cells.rs`,
  `src/nocode/model.rs` (the bases); `web/src/nocode/ClusterConfigNote.vue`,
  `web/src/nocode/renderers/` (`JsonTable.vue`, `EncryptedCell.vue`,
  `BlobCell.vue`); `src/main.rs` (no `mod nocode`).
- `tests/SUITES.md` - S7a, S14, the `[cfgtabl]` and `[leader]` rows; the lab
  run (`target/suites/s14.log`, `s7a.log`).

External: none.

<!-- nav -->
*[&larr; 5.04 The dashboard](04-the-dashboard.md) &middot; [up: Part 5](00-part.md) &middot; [5.06 Basic configuration requirements &rarr;](06-basic-configuration-requirements.md)*
<!-- /nav -->
