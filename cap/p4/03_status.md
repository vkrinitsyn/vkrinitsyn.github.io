---
published: false
---

# 4.03 The bindings: `DB`, `CH`, `SECRET`, DataFusion - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Per call rppd builds one dict, adds `__builtins__`, sets `__name__ = "__main__"`, runs the code with it as globals; a `def` sees the bindings | **shipped** - `rppd/rppd/src/py.rs` `PyContext::invoke` (comment "one namespace, as a module's", `py.run(code, Some(&locals), None)` - the dict is passed as globals) |
| The dict is cleared after the run because the code's defs hold it as globals | **shipped** - `py.rs` `invoke`, comment above `clear(&locals)` |
| An imported module stays loaded between calls, with what is stored on it | **derived** - one interpreter per process (`rppd/monty.md` side-by-side table, Concurrency row) and CPython's `sys.modules` |
| With `fn_logging`, rppd sets the process's `sys.stdout` to a capture object and does not restore it; concurrent logged calls share it; a non-logging call's output goes where the last capture left it | **derived** - `py.rs` `invoke` (`sys.setattr("stdout", ...)`, no restore); concurrency from ch. 02's `max_db_connections` ceiling |
| `test(level)` prints to its own buffer, "not sys.stdout, which every call of the process shares" | **shipped** - `py.rs` comment on `TEST_RUNNER` (quoted) |
| `DB` = `psycopg2.connect(db_url)`; `ETCD` = `etcd3.client(host, port)`; `CH` = `clickhouse_connect.get_client(dsn=ch_url)`; `DF` = `ballista.BallistaSessionContext(df_url)` behind feature `datafusion`; `SECRET` from `secret_names` | **shipped** - `py.rs` `new_py_context`, `invoke`; `rppd/rppd/Cargo.toml` `datafusion = ["python"]` |
| Without `psycopg2` or `etcd3` no context is built and no call runs | **derived** - `py.rs` `new_py_context` (`PyModule::import(POSTGRES_PY)?`, `PyModule::import(ETCD_PY)?` with `?`, no fallback) |
| Contexts are pooled by runtime, not by function; so `DB`, `ETCD`, `CH`, `DF` are the node's, the same for every function, not grantable per function; `SECRET` built per call from the called function's row | **derived** - `rppd/rppd/src/engine.rs` `pop_context(rt)` (matches `runtime()` only); `py.rs` `invoke` builds `Secrets { names }` from `fc.secret_names` |
| A queue message gives `KEY` (the key, as a pseudo-column named KEY, string), `VALUE` (bytes), `TRIG` = 4 (`dual`) | **shipped** - `rppd/rppd/src/rd_rpc.rs` `message` (`PkColumn "KEY"`, `DbAction::Dual`); `rppd/rppd-common/src/protogen/rppc.rs` `Dual = 4`; `rppd/rppd/src/rd_fn.rs` `RpFnLog.value: Option<Vec<u8>>`; `rppd/examples/fn2_queue_to_clickhouse.py` (decodes VALUE) |
| README lists `TRIG` only to TRUNCATE = 3 and omits `KEY`, `VALUE`, `SECRET`, `TRACE` from its names list | **shipped** - `rppd/README.md` §variables - kwargs (documentation defect, to report upstream) |
| On failure to build the etcd client, DataFusion session or ClickHouse client rppd logs RPPD-E140 / E141 / E142 and builds the context without the name; the call runs; the function sees NameError | **shipped** - `py.rs` `new_py_context` (error arms -> None / Err, logged with `py.etcd`, `py.df`, `py.clickhouse`); `rppd/rppd/locales/en.yml` E140-E142; `rppd/README.md` §ClickHouse client ("simply leaves CH unbound"), §DataFusion ("simply not injected") |
| A unit test builds a context with `ballista` and `clickhouse_connect` absent and etcd refusing, and a call runs | **shipped** - `rppd/rppd/src/py_cov_test.rs` `a_context_without_its_optional_clients_and_etcd_still_runs`; needs a database (`cov_node` returns early without one), so its pass in a CI run is not counted as evidence |
| The deb declares `psycopg2` and `etcd3` but cannot declare `clickhouse_connect` (PyPI only), so `CH` is documented optional | **shipped** - `yt-cluster-lite/tests/topology/94_clickhouse.sh` header ("unlike psycopg2 and etcd3 the deb cannot declare it") |
| `ballista` needed on every node that may run the function | **shipped** - `yt-cluster-lite/tests/topology/98_mpp_df.sh` §1 comment and its check message ("PyPI only; the deb cannot declare it") |
| Three independent failures behind an absent `DF`: the URL setting not reaching the node, the import, the scheduler; the last two logged; the function records whether `DF` is bound first (code quoted) | **shipped** - `98_mpp_df.sh` header §"The three things that have to line up"; `yt-cluster-lite/tests/topology/98_mpp_df.py` (quoted try/except) |
| README tests `TRACE` with `'TRACE' in dir()` | **shipped** - `rppd/README.md` §Tracing |
| Testing for the name first and saying which was missing | **derived** - recommendation from the rows above |
| `DB` connects with the URL's user and password | **shipped** - `rppd/release-notes/0.2.23.md` §Fixed ("A connection URL's user and password are the connection's"); `rppd/rppd/src/arg_config.rs` `url_userinfo` |
| In YT Cluster ytserv hands rppd its own database connection URL, so `DB` is ytserv's role | **derived** - `yt-cluster/ytserv/src/rmc.rs` `impl From<SmCfg> for RppdConfig` (`url_userinfo(&val.cfg_db_url)`), internal, mechanism only |
| Session state (`SET`, temp table, prepared statement, open transaction) left by one function's call is on the connection the next call of any function gets | **derived** - `engine.rs` `pop_context` (shared by runtime) with `py.rs` (no reset between calls). Not run |
| A context idle over a second is retired when the executor finds its queue empty or the pool full; the next call builds new clients | **derived** - `rppd/rppd/src/rd_config.rs` `TIMEOUT_MS = 1000`, `PyContext::alive`, `reap_contexts` called from `execute` (empty queue) and at a full pool |
| The sandbox's `DB` returns the connection reset after each call, uncommitted work rolled back | **shipped** - `rppd/monty.md` §The services in the sandbox (`DB`) |
| `DB` reaches the one database its instance serves; one instance per database, cross-database isolation asserted | **tested** - by reference to ch. 02 (`25_cross_db.sh`, nightly `20261204-175924`, suite `topology-py`, 185 passed, 0 failed - `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`) |
| The event carries table, operation, columns and trace, not the committing role; a function cannot act as the writer | **derived** - ch. 02 status (`ytserv` `send_to_rppd`, `DbEventRequest` fields); `rd_rpc.rs` (no role in the request) |
| Whether a function's SQL meets the cluster's access control is answered by no source read | **not built** as documentation - gap from `03_outline.md` §What no source provides; deferred to Part 3 |
| `ETCD` is a plain etcd3 client on the node's etcd host and port, no account, no prefix | **shipped** - `py.rs` `new_py_context` (`client(host, port)`); `rmc.rs` (`bind: val.host`), internal |
| `etcds` Auth: feature `auth` with signon's accounts, otherwise `unimplemented`; the cluster build does not turn it on | **shipped** - `etcd/agent.md` §Supported API (Auth row), §Auth - not adopted yet |
| A function can read, write and delete any key the node's etcd serves to a caller at its address | **derived** - from the two rows above |
| `/q/<name>/producer/<n>` is delivered; a key not under `producer/` is not delivered | **shipped** - `rppd/examples/fn1_src_to_queue.py` comment |
| Prefix-limited `ETCD` is the first open item; no prefix rule exists; the sandbox's `ETCD` reaches what CPython's does | **not built** - `rppd/TODO.md` item 1.1; `rppd/monty.md` §Open |
| `/secret/` local, local-only, read-only; mirror holds ciphertext | **shipped** - by reference to `cap/p3/05-secretkv-on-the-etcd-kv.md` §"`/secret/` is local, read-only, and never broadcast" and its status; `etcd/agent.md` §In YT Cluster ("The secret mirror") |
| `ETCD` dials the node's own address; where it is a LAN address the mirror refuses it; where it reaches the mirror it reads envelopes it cannot open | **derived** - `rmc.rs` (`bind: val.host`) and `yt-cluster/ytserv/skv-secrets.md` §Who may read (closing paragraph), internal, mechanism only; ciphertext per p3/05 |
| SQL returns names and versions, never a value | **shipped** - by reference to p3/05 §What the operator sees |
| `SECRET` only when `secret_names` lists a name; split on commas and whitespace; names not values | **shipped** - `py.rs` `invoke`; `rppd/rppd/src/secret.rs` `secret_names`; `rppd/README.md` §Secrets `SECRET` |
| Four methods `get` (str), `get_bytes` (bytes), `check` (bool, str or bytes), `names` | **shipped** - `py.rs` `Secrets` pymethods; `rppd/README.md` §Secrets |
| Refusals: not listed -> PermissionError E144; no store -> RuntimeError E145; store's answer -> KeyError; non-UTF-8 get -> ValueError E146; check of non-str/bytes -> TypeError E147 | **shipped** - `py.rs` `py_err`, `get`, `check`; `secret.rs` `SecretError`; `locales/en.yml` `py.not_listed`, `py.no_store`, `py.not_text`, `py.check_type` |
| The first three are the policy's, runtime-neutral; the list check runs before the store is asked | **shipped** - `secret.rs` module doc and `open`/`check` (`listed(...)?` first) |
| Unit tests of the policy and of the Python class (listing, not listed, no store, store answer, messages, `get`/`get_bytes`/`check` from Python, PermissionError and TypeError) passed | **tested** - `rppd` `ci` workflow run 46928313824, 2026-12-02, job `test (--features datafusion)` and `coverage`: `secret::tests::*` (4) and `py::skv_tests::a_function_*`, `secret_names_split_on_commas_and_spaces` ok; `test result: ok. 178 passed; 0 failed` (`gh run view 46928313824 -R vkrinitsyn/rppd --log`) |
| Who decides is whoever may write `rppd_function` (GRANTs) | **shipped** - by reference to p3/05 §A function's list of secret names is its grant; `rppd/README.md` §Secrets |
| `secret_names` is read from the row as loaded at call start; a change applies at reload | **derived** - `py.rs` `invoke` (per call from `fc`); reload schedule from ch. 02 status (`rppd/README.md` §Test a function) |
| During `ytctl --rotate_key`, `get` returns the new value, `check` accepts old and new until discard; check presented keys with `check` | **shipped** - `rppd/README.md` §Secrets; `rppd/release-notes/0.2.17.md` §New |
| Taking the new value with `get` or a matching `check` is a use, and the first use starts the discard clock | **shipped** - `rppd/README.md` §Secrets ("Taking the new value, or a match of it, is what tells ytserv"); p3/05 §Rotating a value |
| A function calling `get` on every call marks the new value used at its first call after the start, so the old value goes a fixed interval later regardless of clients | **derived** - from the row above and p3/05's discard interval |
| `36_skv_rppd.sh` asserts R1-R10 as listed (read listed, refused unlisted, plaintext in no table on any node, rotation through `check`) | **shipped** - `yt-cluster-lite/tests/topology/36_skv_rppd.sh` header and checks; `yt-cluster-lite/tests/topology/README.md` ("Not in the nightly yet"); no log of it found under `yt-cluster-lite/tests/nightly/logs/` |
| Standalone `ch_url` (argument or key), bare `host:port` becomes `http://` | **shipped** - `rppd/rppd/src/arg_config.rs` `ch_url()`, `try_parse_cfg(..., "http://", CH)`; unit test `ch_url_normalize_test` |
| `ch_url_normalize_test`, `df_url_normalize_test` passed | **tested** - `rppd` `ci` run 46928313824, 2026-12-02 (log lines `arg_config::tests::ch_url_normalize_test ... ok`, `df_url_normalize_test ... ok`) |
| In YT Cluster `CH` comes from node-level `serve_clickhouse` and `clickhouse_url`; the URL is handed over only with `serve_clickhouse` on | **shipped** - `rppd/README.md` §ClickHouse client; `rmc.rs` `From<SmCfg>` (`ch_url` only if `serve_clickhouse` and no password), internal; `rmc.rs` scope table (`serve_clickhouse` Node) |
| A password in a URL setting is refused where used; the password is in the store under a name another setting holds | **shipped** - by reference to p3/05 §A secret named is not a secret set and its status |
| A `clickhouse_url` with a password is not handed to rppd, so `CH` is not bound | **shipped** - `rmc.rs` `From<SmCfg>` (`!has_password(...)`), internal, mechanism only |
| A URL with only a user binds a client that logs in as that user with no password | **derived** - from what is handed over |
| A function needing the password lists the secret in its `secret_names` and makes its own client; no worked example | **shipped** as mechanism - `rmc.rs` comment at `ch_url` ("a function that needs the password names ... in its secret_names"), internal; no example in `rppd/examples/` or `yt-cluster-lite/tests` (gap from `03_outline.md`) |
| `on_commit_clickhouse` is ytserv posting `JSONEachRow` from Rust; `CH` is a Python client | **shipped** - `94_clickhouse.sh` header table |
| 94: ClickHouse up, the sink checked, `clickhouse_connect` installed on the leader, a function writes through `CH` | **tested** - `94_clickhouse.sh`; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`: `a python function wrote to ClickHouse through CH - rppd+ch is wired`, 11 passed, 0 failed |
| `DF` is a `BallistaSessionContext`; DataFusion planning on the client | **shipped** - `py.rs` (`DATAFUSION_PY`, `BallistaSessionContext`); `rppd/monty.md` §DF ("DataFusion planning on the client") |
| The YT Cluster build that carries rppd turns on `datafusion` (and `tracer`) | **shipped** - `yt-cluster/ytserv/Cargo.toml` feature `rppd = ["dep:rppd", "rppd/tracer", "rppd/datafusion", ...]`, internal |
| `df_url` normalised to `df://`; YT Cluster sets it through `datafusion_url`, not handed over with a password | **shipped** - `arg_config.rs` `df_url()`; `rmc.rs` `From<SmCfg>` (`df_url` None if `has_password`), internal; `datafusion_url` named in public `98_mpp_df.sh` |
| 98: layout from `yt_info('p:<table>/<n>')`, partitions extracted to CSV and registered, partials in parallel on a thread pool, sum compared with PostgreSQL's whole-table aggregate | **shipped** - `98_mpp_df.py` |
| In-memory table cannot be handed to Ballista executors | **shipped** - `98_mpp_df.py` comment ("NOT `ctx.from_pydict`...") |
| In the fixture the scheduler and an executor run in each node's container beside the function | **shipped** - `98_mpp_df.sh` header §"Why this is possible after all"; log line `starting a Ballista scheduler + executor on 7 nodes` |
| 98 run: four partitions of 500 rows, partials 125250, 375250, 625250, 875250, sum 2001000 = pg_whole; 14 passed | **tested** - nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log` (`df_sink:` block; `the DataFusion partials sum to PostgreSQL's whole-table aggregate`), YT Cluster 1.21.11 for PostgreSQL 18, seven-node docker fixture |
| 98 asserts correctness and times nothing | **derived** - absence of any timing assertion in `98_mpp_df.sh` |
| `TRACE`: with a tracer, the call's own span, child of the event's trace or a root; without a tracer, the event's traceparent | **shipped** - `rppd/rppd/src/rd_config.rs` (span per call, `traceparent_of(s).or(f.traceparent)`); `rppd/rppd/src/trace.rs` `pp_span` |
| A queue message carries no trace (etcds' KeyValue has no field), so a queue call never continues its producer's trace | **shipped** - `rppd/rppd/src/rd_etcd.rs` comment at both consumers (`traceparent: String::new()`) |
| Parent-and-root unit test passed | **tested** - `trace::tests::a_call_continues_the_event_trace ... ok` in `rppd` `ci` run 46928313824, 2026-12-02 (`coverage` job) |
| `RPPD_RUNTIME` is `CPython` / `RustSandbox`; informs, does not gate | **shipped** - `py.rs` `new_py_context`; `rppd/monty.md` §Decided (2026-11-30 item) |
| `env` json reserved for a read-only pool and a config-name mapping; `sign` json reserved for approving a signature; rppd reads neither | **not built** - `rppd/rppd-pg-c/pg_setup.sql` column comments; `rd_fn.rs` `SELECT_FN` and `OPTIONAL_FN_COLUMNS` (neither column); `rppd/README.md` §TODO (multiple DB, code sign) |
| A CPython function runs as the rppd process (`ytserv-all` embedded), no per-call limit | **shipped** - by reference to ch. 02 status (`rppd/monty.md` side-by-side table) |
| The bindings are conveniences, not boundaries; code can import its own client (README's `requests` example) | **derived** - from the above; `rppd/README.md` §Tracing (example) |
| Sandbox: `DB` node's database and role reset per call; `ETCD` common calls, same reach; `CH` `http://` only; `DF` same host only; other host calls refused | **shipped** - `rppd/monty.md` §The services in the sandbox, §The sandbox at run time, §Open |
| Not in the YT Cluster build | **derived** - by reference to ch. 02 status (`ytserv` Cargo.toml without `monty`) |
| Enforcement is in two places: `secret_names` and the local-only mirror | **derived** - from the rows above; `03_outline.md` §In the contract, in no source read |
| No reconnect or invalidation policy for a client whose server went away | **not built** as documentation - gap; no such code in `py.rs` or `rd_config.rs`; only `reap_contexts` retirement |
| No source times a binding | **derived** - absence across `98_mpp_df.sh`, `94_clickhouse.sh`, `36_skv_rppd.sh`, `rppd` tests |
| Hand-offs to 04 (`test(level)` namespace, rollback), 05, 11, 12, Part 3 | **shipped** for the 04 facts - `py.rs` `PyContext::test` doc and code (rollback); the rest **derived** - `cap/PLAN.md` §4 Part 4 |

## Notes for the editor

- `03_outline.md` is stale against the source in these places, and the chapter
  follows the source: (1) the outline dates the module-namespace change and
  calls the bindings "locals until 0.2.18" - history, dropped; (2)
  `yt-cluster-lite/tests/topology/98_mpp_df.py`'s header still says rppd runs the
  body with globals `None` and a separate locals dict, so a nested `def` raises
  `NameError`; current `py.rs` passes the dict as globals - the test's header
  is out of date (its default-argument workaround still works); (3) a missing
  `etcd3` package does not leave `ETCD` unbound, it fails the context - only a
  client that cannot be built does; (4) a queue-driven call can have `TRACE`
  (a root span of its own) when a tracer is configured; (5) `04_consumers.sh`,
  cited for the PostgreSQL-log and `~/.psql_history` checks, is not in
  `yt-cluster-lite/tests`, so that claim was dropped; (6) the outline's "green on a
  four-node fixture 2026-10-13" for `36_skv_rppd.sh` comes from an internal
  design document, not a run log, so it is not used; (7) the sandbox is built
  (`rppd` 0.2.22), so section 14 states it as shipped and refers to ch. 02.
- `ytserv`'s `url_secret.rs` was not opened (file name rule); the URL rule is
  taken from `rmc.rs` comments and Part 3 chapter 05.
- Upstream documentation defect: `rppd/README.md` §variables - kwargs.
