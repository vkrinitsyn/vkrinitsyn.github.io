# 05-a-save-writes-the-whole-value - a timeout changed, and six fields of the stored value with it

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no database and no `yui`. It models one function of
`yui` 0.4.1, `TableConfigRequest::to_db_json` in `src/ytc/tabl.rs` at
`f1f521f`, field for field, and compares what it builds with a stored value
the program makes up. It was run on the authoring machine on 2026-12-06,
and the output shown is its real output. It is evidence about the
chapter's argument, not about the code: the function itself is `yui`'s, and
its unit test `the_table_config_is_the_extensions_cfgtabl` has no run this
book read.
**Requires:** Python 3 and its standard library. Run here with Python
3.11.4 on Windows.

**Chapter:** 5.05, *Configuration as rows, edited safely*
**Supports:** the sections *Writing: ten fields and a commit level* - how
the request's fields become the encoder's JSON - and *A save writes the
whole value* - that every field is written on every save, from the form or
from its default, and the stored value is not read first.

## What it shows

1. The JSON `yui` would pass as `$2` to `yt_ct_encode($2)` for the body
   `{"timeout_sec": 30}`: 21 fields, ten from the form with their defaults
   and eleven fixed to empty.
2. A stored value set another way - a commit of at least three nodes, an
   ignored column, a row filter, a timestamp column, parallel apply - and the
   six fields that same save changes. The stored value is this program's
   invention; the names `updated_at` and `region` are made up.
3. The three bodies refused before any SQL. In `yui` the first two are a 400
   with the text shown; the third is refused when the body is read, before
   the handler runs, by the deserializer whose message the model copies.

## The run

```
$ python model.py
1. the request body: {"timeout_sec": 30}
   fields written: 21
{"value": {"Table": {"timeout_sec": 30, "cluster_commit": {"at_least": 0, "mode": 1}, "wal": null, "merge": null, "sequential_consistency": 0, "aggregate_timeout": true, "on_commit_python": false, "on_commit_etcd": false, "on_commit_queue": false, "on_commit_clickhouse": false, "recon": null, "ignore_col": [], "filter": "", "db_source": "", "az_routing": null, "shard_cfg": null, "parallel_apply": false, "ts_col": "", "blob": [], "cluster_sequence": false, "asz": null}}}
2. a stored value, set another way: nodes>=3, and four fields the form does not show
   fields the save changes: 6
   cluster_commit   {"at_least": 2, "mode": 2} -> {"at_least": 0, "mode": 1}
   filter           "region = 'eu'"        -> ""
   ignore_col       ["updated_at"]         -> []
   parallel_apply   true                   -> false
   timeout_sec      8                      -> 30
   ts_col           "updated_at"           -> ""
3. refused before any SQL:
   {"shard": true}          shard and az need a column or zones, not a flag: set them with ytctl --encode-table-cfg
   {"az": true}             shard and az need a column or zones, not a flag: set them with ytctl --encode-table-cfg
   {"cluster_commit": 0}    node count must be between 1 and 65535
```

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **One field asked for, six changed.** The operator sent a timeout. The
  commit level went back to `half` because the form's default is `half`,
  and the four fields the form has no place for went back to empty.
- **No read before the write.** The model, like the function, builds the
  value from the request alone; nothing in it could keep a stored field.
- **The SQL is a plain `UPDATE`.** The statement `yui` sends with this value
  is in `ex/p5/01-a-table-under-replication/`; it has no `WHERE` on the old
  value, so the last writer wins.

## What it cannot show

- **The extension's encoder.** What `yt_ct_encode` stores, and whether it
  accepts every value, is the cluster's; the model stops at the JSON.
- **A real stored row.** No table's settings were read from a cluster.
- **`yui`'s function running.** The model is a copy in another language;
  the chapter's tag for the behaviour is **derived** from the source.

## Source

`src/ytc/tabl.rs` (`TableConfigRequest`, its `Default`, `ClusterCommit`'s
deserializer, `to_db_json`, `upsert_table_config`) - `yui`, MIT, at
`f1f521f`. The program and its output are this directory's own.
