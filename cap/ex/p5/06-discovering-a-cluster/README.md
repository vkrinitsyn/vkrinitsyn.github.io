# 06-discovering-a-cluster - the least a node must answer, and the cluster `yui` builds from it

**Class: Verified** - the test lines below are suites S4 (against the stub,
2026-12-06 23:51 UTC) and S13 (three live `dbinvent/yt` 1.21.11 nodes,
23:58 UTC) in the lab run of `yui`'s suites, read in `target/suites/s4.log`
and `s13.log` under the `yui` tree on lab3. The tree run was `8a808fd` with
uncommitted changes, committed as `263e232`; the published 0.4.1
(`f1f521f`) differs from it only in a workflow file. The stub is
`tests/fixtures/yt_stub.sql` at `f1f521f`, the parsing `src/ytc/config.rs`
and `src/ytc/db.rs`. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s4 s13` on a docker
host; S13 needs the `dbinvent/yt` image.

**Chapter:** 5.06, *Basic configuration requirements*
**Supports:** the section *What the node beside `yui` must answer* - the
reads `PUT /c/init` makes, the uniform-credentials consequence of how
`yui` builds every node's URL from its own, and the refusal of a second
`init` of the same id.

## What it shows

The suites' group 1 has no YT Cluster: a plain PostgreSQL 16 carries a
stand-in `yt_info(text)`, and the stand-in is therefore the shortest
statement in the repository of what `yui` needs a node to answer. Its two
answers that discovery reads, trimmed to them:

```sql
CREATE OR REPLACE FUNCTION yt_info(flags text) RETURNS json LANGUAGE sql STABLE AS $$
SELECT CASE flags
  WHEN 'roei' THEN '[
    {"name": "self", "value": "11111111-1111-4111-8111-111111111111"},
    {"name": "nodes", "value": "11111111-1111-4111-8111-111111111111"},
    {"name": "11111111-1111-4111-8111-111111111111", "value": "yt:pg:7001,stub"},
    {"name": "version", "value": "stub-1.0"},
    {"name": "config", "value": "public.yt_config"}
  ]'::json
  WHEN 't' THEN '[]'::json
  WHEN 'r' THEN '[{"name": "config", "value": "public.yt_config"}]'::json
  ...
END
$$;
```

(the `h` and `e` answers and the no-code view after it are cut). How
`/c/init` reads it, on `yui`'s own database:

```sql
select yt_info::text from yt_info('roei') union all select yt_info::text from yt_info('t')
select yt_info::text from yt_info('r')
```

- `self` is this node's id; `nodes` is the roster, comma-separated.
- Each id in `nodes` must have a row whose value, before its first comma,
  is three parts separated by `:` - the second is the node's host, the
  third its `ytserv` port. Anything else is refused as `unexpected
  format`.
- `config` from `yt_info('r')` names the cluster's configuration table,
  `yt_config` when there is no such row.
- The node named by `self` gets `yui`'s own database URL; every other node
  gets the same URL with only the host replaced. `url_with_host`'s unit
  test gives the rule by example:

| `yui`'s URL | roster host | the node's URL |
|---|---|---|
| `postgres://u@localhost/app?sslmode=disable` | `n2` | `postgres://u@n2/app?sslmode=disable` |
| `postgresql://n1:6432` | `n3` | `postgresql://n3:6432` |
| `postgresql://u:p%40x@h:5432/db` | `n2` | `postgresql://u:p%40x@n2:5432/db` |

The request (Root only) and its refusal the second time:

```
PUT /c/init   {"uuid": "<a new cluster id>", "name": "<name>"}    -> 200
PUT /c/init   the same uuid again                                 -> refused
```

## The run

```
running 9 tests
test a1_init_makes_the_cluster_of_the_stub_node ... ok
test a2_init_of_an_id_there_already_is_refused ... ok
[...]
test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 1 filtered out; finished in 0.50s
```

```
running 7 tests
test a1_init_finds_the_three_nodes ... ok
test a2_each_node_is_read_from_itself ... ok
test a3_the_tree_has_one_self_node_every_node_connected ... ok
[...]
test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.43s
```

S4 first, S13 second, each trimmed to the tests this example reads.

## What to look for

- **The stub is the requirement.** Three answers, five names: a node that
  gives `self`, `nodes`, a row per node and `config` can be discovered.
- **One set of credentials.** Only the host changes between nodes' URLs. A
  node that needs another password, port or database gets a URL that does
  not connect, and its record is corrected by hand afterwards.
- **Read from itself.** S13 `a2` checks that each node's reads come from
  that node, which is the defect `[init-url]` the suites found: before the
  fix, every node was given `yui`'s own URL and every read was one server.

## What it cannot show

- **A cluster with mixed credentials.** No suite tries one.
- **A node without the extension.** The stub always answers; the error a
  bare PostgreSQL gives is read from the code (`NoYtExt`).

## Source

`tests/fixtures/yt_stub.sql`, `tests/clusters_config_test.rs`,
`tests/monitor_test.rs`; `src/ytc/db.rs` (`info`, `yt_cfg`) and
`src/ytc/config.rs` (the discovery loop, `url_with_host` and its unit test)
- `yui`, MIT, at `f1f521f`; `tests/SUITES.md` for `[init-url]`; the lab
run's `target/suites/s4.log` and `s13.log`.
