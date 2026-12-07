"""What a yui save of a table's settings writes, beside what was stored.

A model of `TableConfigRequest::to_db_json` in yui's `src/ytc/tabl.rs` at
f1f521f (yui 0.4.1, MIT), written for the book. No database, no yui: it
builds the JSON yui hands to the extension's `yt_ct_encode($2)` for a
request body, and compares it with a stored value that had settings the
form does not show. The stored value is this program's own invention, made
to show which fields a save resets; it is not a row read from a cluster.
"""
import json

# The ten fields of the request and their defaults (TableConfigRequest::default)
DEFAULTS = {
    "on_commit_python": False, "on_commit_etcd": False, "on_commit_queue": False,
    "shard": False, "az": False, "timeout_sec": 8, "aggregate_timeout": True,
    "sequential_consistency": False, "document_merge": False, "cluster_commit": "half",
}


def to_db_json(body):
    """The request body, defaults filled in, as the extension's encoder takes it."""
    r = dict(DEFAULTS, **body)
    if r["shard"] or r["az"]:
        raise ValueError("shard and az need a column or zones, not a flag: "
                         "set them with ytctl --encode-table-cfg")
    cc = r["cluster_commit"]
    if cc == "half":
        cluster_commit = {"at_least": 0, "mode": 1}
    else:
        n = int(cc)
        if not 1 <= n <= 65535:
            raise ValueError("node count must be between 1 and 65535")
        cluster_commit = {"at_least": max(n - 1, 0), "mode": 2}
    merge = ({"all_fields": False, "text_col": [], "inc_col": [], "merge_key": [],
              "async_commit": False} if r["document_merge"] else None)
    table = {
        "timeout_sec": r["timeout_sec"], "cluster_commit": cluster_commit, "wal": None,
        "merge": merge, "sequential_consistency": 1 if r["sequential_consistency"] else 0,
        "aggregate_timeout": r["aggregate_timeout"], "on_commit_python": r["on_commit_python"],
        "on_commit_etcd": r["on_commit_etcd"], "on_commit_queue": r["on_commit_queue"],
        "on_commit_clickhouse": False, "recon": None, "ignore_col": [], "filter": "",
        "db_source": "", "az_routing": None, "shard_cfg": None, "parallel_apply": False,
        "ts_col": "", "blob": [], "cluster_sequence": False, "asz": None,
    }
    return {"value": {"Table": table}}


def main():
    body = {"timeout_sec": 30}
    written = to_db_json(body)["value"]["Table"]
    print("1. the request body:", json.dumps(body))
    print("   fields written:", len(written))
    print(json.dumps({"value": {"Table": written}}, indent=None, separators=(", ", ": ")))

    # A stored value with settings the form has no field for - this program's invention
    stored = to_db_json({"cluster_commit": 3})["value"]["Table"]
    stored.update({"ignore_col": ["updated_at"], "filter": "region = 'eu'",
                   "ts_col": "updated_at", "parallel_apply": True})
    print("2. a stored value, set another way: nodes>=3, and four fields the form does not show")
    changed = sorted(k for k in written if written[k] != stored[k])
    print("   fields the save changes:", len(changed))
    for k in changed:
        print("   %-16s %-22s -> %s" % (k, json.dumps(stored[k]), json.dumps(written[k])))

    print("3. refused before any SQL:")
    for b in ({"shard": True}, {"az": True}, {"cluster_commit": 0}):
        try:
            to_db_json(b)
        except ValueError as e:
            print("   %-24s %s" % (json.dumps(b), e))


if __name__ == "__main__":
    main()
