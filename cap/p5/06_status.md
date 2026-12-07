---
published: false
---

# 5.06 Basic configuration requirements - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| The four arguments, their defaults and requirements as tabled | **shipped** - `src/main.rs` (`DEFAULT_PK_DIR`/`DEFAULT_PK_FILE` = `~/.ssh/ytcc-rsa.pem`, `DEFAULT_SCHEMA_NAME`, `DEFAULT_TABLE_NAME`, `uuid_gen`, exit codes 3, 4, 7) |
| A row is sealed to its instance; another id does not open it | **shipped** - `config.rs` `ytcc2_open_row` (AAD with the row) |
| Without the key file the row is unreadable | **derived** - `[ytcc2]` keys derive from the file |
| The table is deployed by `schema_guard` from `schema.yaml`; the role must be able to create it | **shipped** - `main.rs` (`load_schema_from_src`, `migrate1`); privilege need **derived** |
| First-start answers stored; no route edits address, port, certificate | **shipped** - `main.rs`; no route **derived** from the route table (`/auth/cert` 501) |
| Windows needs `OPENSSL_DIR`; README claims Windows runs | **shipped** as documentation - `README.md` §[NOTE], head matter; no Windows run in any source - **open** |
| `/c/init` Root only; reads `self`, `nodes`, per-node `host:port` from `yt_info('roei')`+`('t')` on `yui`'s database; config table from `yt_info('r')` `config`, else `yt_config` | **shipped** - `node_api.rs` `init`, `config.rs` `discover`, `db.rs` `info`, `yt_cfg`, `YTC_CFG_TABLE` |
| Without the extension `/c/init` fails with the database's error | **derived** - `db.rs` `info` maps the error to `NoYtExt` |
| Init on the stub and on three live nodes | **tested** - S4 `a1_init_makes_the_cluster_of_the_stub_node`; S13 `a1_init_finds_the_three_nodes` |
| Each node's URL is `yui`'s own with the host swapped; uniform credentials assumed | **shipped** - `url_with_host`, `[init-url]`; read from itself **tested** - S13 `a2_each_node_is_read_from_itself`; the consequence **derived** |
| A second init of an id refused | **tested** - S4 `a2_init_of_an_id_there_already_is_refused` |
| The three setup routes and their behaviour | **shipped** - `node_testing_api.rs` `test_pg_url`, `node_setup_api.rs` `setup_pg_user`, `create_extension` |
| Token before any user, Root after | **shipped** - `first_run_gate`; **tested** - S5 `b1`, `b2`, `c1` |
| URL test: good, wrong password not echoed, unknown host, non-URL | **tested** - S5 `a1`-`a4` |
| pg-user makes a user that connects; ext on `yui`'s database | **tested** - S11 `d1_setup_pg_user_makes_a_user_that_connects`, `d3_setup_ext_on_yuis_database` |
| No wizard page in the application | **derived** - `web/src/router.ts` |
| The node record's fields and purposes; `pg_db` default `postgres` | **shipped** - `config.rs` `NodeConfig`, `Default` |
| Host keys pinned on first use; a changed key refused until an Admin accepts | **tested** - S11 `a1_a_node_is_added_by_its_key_and_its_host_key_pinned`, `b1_a_changed_host_key_is_refused_until_accepted` |
| Cluster key 100+ characters or empty; short refused | **shipped** - `ClusterConfig::set_key`; **tested** - S4 `b1_a_cluster_is_read_renamed_and_its_key_set`; S11 `a2_a_node_is_added_by_the_clusters_key` |
| Secrets screened in reads; stored row has none in clear | **tested** - S4 `c1_a_node_is_added_changed_and_dropped_its_secrets_screened`, `e2_the_stored_config_holds_no_secret_in_clear` |
| No source states the privileges; in practice a superuser URL | **derived** - from the statements the routes run; **open** - least privilege |
| Defaults `yui` supplies, as tabled | **shipped** - `node_exec_api.rs` (`unwrap_or(100)`, `postgres`), `tabl.rs` (`default_timeout`, `default_true`, `ClusterCommit::Half`), `config.rs` (`DEFAULT_*`, 100 days) |
| README says only "needs access to postgres" | **shipped** - `README.md` head matter |

## Notes for the editor

- Scope: the outline is the cluster's minimum configuration (`yt.conf`,
  `--batch`'s rows, `min_cluster_size`, the socket rule,
  `max_prepared_transactions` and the pool, the scope table, `--config-lint`,
  defaults and the off-by-default set) - all `ytserv`/`ytctl`/`yt-cluster`
  internals. Dropped: sections 1-11. Kept: section 12 (the console's own
  configuration), rewritten as "`yui`'s own minimum", and section 13 in part,
  as "the privilege it all assumes" and "no single list". New sections from
  the code: what `/c/init` needs of the node beside `yui`, the setup routes,
  the node record. The chapter is shorter than projected for that reason.
- Outline corrections: "the cluster's config table is not configured at all
  but asked of the node" - confirmed (`yt_cfg`); exit 5 is "key refused" and 6
  "key location or format" in the current `main.rs`.
- Open items: no Windows run; least privilege of a node's role; whether the
  uniform-credentials assumption of discovery is intended.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/06-discovering-a-cluster/` - the stub's answers, the reads, the URL rule | **Verified** example; **tested** - lab run, `target/suites/s4.log` (`a1`, `a2`), `s13.log` (`a1`, `a2`); `tests/fixtures/yt_stub.sql`, `src/ytc/db.rs`, `src/ytc/config.rs` at `f1f521f` |
| `ex/p5/06-a-nodes-record/` - the record, screening, pinning, the cluster key | **Verified** example; **tested** - lab run, `s4.log` (`b1`, `c1`, `e2`, `z1`), `s11.log` (`a1`, `a2`, `b1`) |
| `ex/p5/06-from-a-bare-postgresql/` - the three setup routes | **Verified** example; **tested** - lab run, `s5.log` (9 passed), `s11.log` (`d1`, `d3`); statements from `src/ytc/node_setup_api.rs` |
| Figure 5.06.1 `img/p5-06-discovery.svg` | **tested** - S4 `a1`, `a2`, S13 `a1`, `a2`; the uniform-credentials note **derived** from `url_with_host` |
| Figure 5.06.2 `img/p5-06-node-record.svg` | **shipped** for the fields; the rules and the screening **tested** - S11 `a1`, `b1`, `a2`; S4 `b1`, `c1`, `e2` |

Open (steps 3 and 4):

- A node row's value is read as three `:`-separated parts before its first
  comma, the second taken as the host and the third as the `ytserv` port
  (`src/ytc/config.rs`); the stub's row is `yt:pg:7001,stub`. The chapter
  says only "a row naming its `host:port`"; what the first part is, no
  source read for this book says. Left as written.
