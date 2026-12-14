---
published: false
---

# 4.03 The bindings: `DB`, `CH`, `SECRET`, DataFusion - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 28 K characters across 16 sections; the sources carry more than the
chapter needs.

## The sections

1. **A call runs in one namespace, as a module does**
   What the code actually runs in: rppd builds one dict, injects
   `__builtins__` and `__name__ = "__main__"`, and runs the body with that
   dict as its globals, so the code's own `def`s see `DB` and the rest as its
   statements do; the dict is cleared after the run because its defs hold it
   as their globals. Until rppd 0.2.18 (2026-11-02) the bindings were locals
   and a nested `def` raised NameError on them - the failure `98_mpp_df.py`'s
   header documents at length (an empty sink, no output, no error row).
   `print` is captured only with `fn_logging`, by setting the process-wide
   `sys.stdout`. Sources: `rppd/rppd/src/py.rs` (`invoke`, lines 254-331),
   `yt-cluster-lite/tests/topology/98_mpp_df.py` header,
   `rppd/release-notes/0.2.18.md`.

2. **Every binding, and the condition each one is there under**
   The chapter's reference table: `DB`, `TOPIC`, `TABLE`, `TRIG` always; one
   upper-cased name per trigger column; `KEY` and `VALUE` for a queue message
   (the key is passed as a pseudo-column named `KEY`, and a queue event's
   `TRIG` is 4, `dual` - which the README's kwargs list, stopping at TRUNCATE
   = 3, does not mention); `ETCD` when its client built; `DF` behind a cargo
   feature plus `df_url`; `CH` with `ch_url`; `SECRET` only when
   `secret_names` is non-empty; `TRACE` only when the event carries a
   traceparent. Sources: `rppd/README.md` §variables - kwargs,
   `rppd/rppd/src/py.rs`, `rppd/rppd/src/rd_rpc.rs` (`message`),
   `rppd/rppd-common/src/protogen/rppc.rs` (`Dual = 4`).

3. **A binding that failed to connect is a name that is not there**
   The uniform failure mode, and the discipline it forces: a refused
   connection or a missing package is logged on the node as RPPD-E140 (etcd),
   E141 (DataFusion/Ballista), E142 (ClickHouse) and the binding is simply
   left out, so the function sees a `NameError` and nothing else.
   `98_mpp_df.sh` names the three independent failures behind one empty scope
   - config never loaded, package absent, scheduler silent - and its function
   records whether `DF` was bound before touching it; the README's own `TRACE`
   example uses `'TRACE' in dir()` for the same reason. Sources:
   `rppd/rppd/src/py.rs` (`new_py_context`), `rppd/locales/en.yml`
   (E140-E142), `yt-cluster-lite/tests/topology/98_mpp_df.sh` §"three things that
   have to line up", `rppd/README.md` §Tracing.

4. **`DB`: one connection, reused, and the transaction is yours to end**
   `DB` is a psycopg2 connection to the node's `db_url`, built with the
   context and reused across calls - so a read-only function that never
   commits leaves the backend `idle in transaction` holding ACCESS SHARE,
   enough to block `TRUNCATE` or DDL on that table indefinitely; both shipped
   examples commit after reading. Context count, and with it throughput,
   tracks `rppd_config.max_db_connections`. Sources: `rppd/examples/README.md`
   §"A read-only function must still end its transaction",
   `rppd/examples/fn1_src_to_queue.py`, `rppd/rppd/src/py.rs`.

5. **One database, one role: there is no caller inside a function**
   What `DB`'s reach is bounded by: the rppd instance's own connection URL,
   per database - `25_cross_db.sh` holds a users database with its own
   `yt_config` and rppd configuration and asserts nothing leaks across,
   prepared transactions finishing in their own database. The role is the
   service's, not the committing client's, and the honest limit is the one the
   secret design states for its own file boundary: that OS user is the
   database superuser. Sources: `yt-cluster-lite/tests/topology/README.md`
   (`25_cross_db.sh`), `yt-cluster/ytserv/skv-secrets.md` §"Who may read" (the
   0600 boundary and its limit), `rppd/rppd/src/py.rs`.

6. **`ETCD` is the whole key space, and only convention narrows it**
   The binding is a plain `etcd3` client dialling the node's `bind:port`, with
   no account and no prefix scope: etcds' Auth API is `unimplemented` in the
   published surface and `agent.md` records auth as not adopted in the cluster
   build. So `/q/<name>/producer/<n>` is a routing convention a function must
   honour, not a permission it is held to - a key outside `producer/` is
   simply never delivered. Prefix-scoped `ETCD` exists only as the sandbox's
   design. Sources: `etcd/agent.md` §Supported API, §"Auth - not adopted yet";
   `rppd/rppd/src/py.rs`; `rppd/examples/fn1_src_to_queue.py`; `rppd/monty.md`
   §"One Rust API".

7. **`/secret/` cannot be reached through `ETCD`, and that is the design**
   With `skv_secrets` on, `/secret/` is `local_prefix`, `local_only_prefix`
   and `readonly_prefix` at once - each node's own copy, served to a loopback
   caller only, written by ytserv alone - and rppd's client dials the LAN
   `bind` address, so the mirror is refused to it by address. SQL returns no
   value either: `yt_info('X')` lists names, versions and writers. `SECRET` is
   the only path from a function to a value, by construction rather than by
   rule. Sources: `etcd/agent.md` §In YT Cluster ("The secret mirror"),
   `yt-cluster/ytserv/skv-secrets.md` §"Who may read" (and why the `ETCD`
   client is not the path).

8. **`SECRET`: four methods, one column, three refusals**
   `get`, `get_bytes`, `check`, `names`; the allowed names come from
   `rppd_function.secret_names` (split on commas or whitespace, names never
   values), and the refusals are distinct and unit-tested: not listed ->
   `PermissionError` (RPPD-E144), no store in this host -> `RuntimeError`
   (E145), the store's own answer -> `KeyError`, a non-UTF-8 value -> E146
   telling you to use `get_bytes`. The boundary is a GRANT: whoever may write
   `rppd_function` decides which function reads which secret, and that table
   replicates. Sources: `rppd/rppd/src/secret.rs` (policy and its tests),
   `rppd/rppd/src/py.rs` (the `Secrets` class), `rppd/rppd/rppd.yaml`
   (`secret_names`), `rppd/README.md` §Secrets, `yt-cluster/secrets.md` §The
   rule.

9. **Rotation: check a presented value, never compare it**
   While `ytctl --rotate_key` runs, `SECRET.get` hands out the new value and
   `SECRET.check` accepts the old and the new one until the old is discarded -
   so a function that compares a client's token with `SECRET.get` breaks every
   client that still holds the old one. Taking the new value, or matching it,
   is also the signal: the member reports the use in its pings, the leader
   records it, and `--force_new` is refused from that moment; the operator's
   own `--skv get` is not a use. Sources: `rppd/README.md` §Secrets,
   `yt-cluster/ytserv/skv-secrets.md` §"Rotating a secret's value",
   `rppd/release-notes/0.2.17.md`.

10. **What the secret binding was actually measured to do**
    The R2 evidence for this chapter's strongest claims: `36_skv_rppd.sh`
    asserts a function reads the name it lists, is refused any other with
    `PermissionError`, and leaves the plaintext in no table on any node - not
    the sink, not `rppd_function_log`, not the config table - then drives ten
    rotation assertions through `SECRET.check`; green on a four-node fixture
    2026-10-13. `04_consumers.sh` adds the surrounding silence: with
    `log_statement=all`, no value in the PostgreSQL log, `pg_stat_statements`,
    journald or `~/.psql_history`. Status, stated: both are tested and **not
    in the nightly yet**. Sources: `yt-cluster-lite/tests/topology/36_skv_rppd.sh`,
    `yt-cluster-lite/tests/topology/README.md`, `yt-cluster/ytserv/skv-secrets.md`
    §Built.

11. **`CH`: rows configure it, and the password is not in the URL**
    `ch_url` - or, in a cluster, node-level `serve_clickhouse` with
    `clickhouse_url` - binds a `clickhouse_connect` client beside `DB`; a bare
    host:port becomes `http://`, the package is PyPI-only so the deb cannot
    declare it, and a missing package or refused connection just leaves `CH`
    unbound. The rule that joins this binding to the previous four: a password
    is never a URL setting, so a `clickhouse_url` carrying one is refused
    where it is used and a function that needs it names
    `clickhouse_password_secret`'s secret in its own `secret_names`. Two
    different mechanisms share the name: ytserv's own `on_commit_clickhouse`
    sink in Rust, and `CH` in a function. Sources: `rppd/README.md`
    §ClickHouse, `rppd/rppd/src/arg_config.rs` (`ch_url`),
    `yt-cluster/ytserv/src/state/url_secret.rs`,
    `yt-cluster/ytserv/src/rmc.rs` (the handoff),
    `yt-cluster-lite/tests/topology/94_clickhouse.sh` header,
    `rppd/examples/fn2_queue_to_clickhouse.py`.

12. **DataFusion: a feature, a package, a scheduler - and a planner inside the
    function**
    `DF` is a `BallistaSessionContext`, which means planning happens in the
    function: `98_mpp_df.sh` has a server function read the cluster's
    partition layout from `yt_info('p:<table>/<n>')`, run one partial per
    partition in parallel, and assert the partials sum to PostgreSQL's
    whole-table aggregate - a layout with an overlap or a gap would silently
    miscount, which is why it compares rather than checks for a number. It
    needs the `datafusion` cargo feature, the `ballista` wheel on every node
    that may run the function, and a scheduler answering `df_url`; a URL with
    a password is refused like ClickHouse's. Sources: `rppd/README.md`
    §DataFusion / Ballista client, `yt-cluster-lite/tests/topology/98_mpp_df.sh`,
    `yt-cluster-lite/tests/topology/98_mpp_df.py`, `yt-cluster/ytserv/src/rmc.rs`,
    `yt-cluster/df-todo.md` §0.

13. **`TRACE`, `RPPD_RUNTIME`, and two columns that reach nothing**
    The small print, stated rather than implied: `TRACE` is the call's W3C
    traceparent and exists only when the event carries one - a queue-driven
    call has none, because etcds' `KeyValue` proto dropped the field, so a
    message's trace is not continued; `RPPD_RUNTIME` in the environment says
    which runtime the code is in and informs rather than gates; and
    `rppd_function.env` is json the extension creates, reserved for a
    read-only pool and a config prefix mapping, read by no code today - `sign`
    likewise waits on code signing. Sources: `rppd/rppd/src/rd_etcd.rs` (the
    otel note), `rppd/rppd/src/py.rs`, `rppd/rppd-pg-c/pg_setup.sql` (`env`
    reserved), `rppd/rppd/src/rd_fn.rs` (`SELECT_FN`: neither column is read),
    `rppd/README.md` §TODO.

14. **There is no sandbox: what a function may do is what the process may do**
    The honest frame for the whole chapter's "must not": on CPython a function
    runs as the rppd process, with the full standard library and whatever is
    installed, and no per-call limit on memory, time or recursion - the
    breaker and shaper count failures and calls, they do not confine. The
    sandbox is rppd's first TODO item: `rppd_function.runtime` (`CPython` |
    `RustSandbox`) and the engine split are in as of 2026-11-30, the Monty
    interpreter, its worker pool and the one Rust API for `SECRET`, `DB`,
    `ETCD`, `CH` and `DF` are not. Sources: `rppd/monty.md` (§Goal, the
    side-by-side table, §Decided), `rppd/TODO.md`, `rppd/version.md`,
    `rppd/rppd/src/monty_svc.rs`.

15. **Where the argument fails**
    Concedes: "what it must not" is enforced in exactly two places -
    `secret_names`, and the loopback-only secret mirror - everything else is
    convention, so a function with `ETCD` is a function with the node's whole
    key space; three of the five bindings depend on a Python package the
    distribution cannot declare, so a correct configuration can still produce
    a silently unbound name; a binding is built with its context and no source
    says what a function sees when a client dies afterwards; and the README's
    kwargs list is incomplete (`KEY`, `VALUE`, `SECRET`, `TRACE`, `TRIG` = 4),
    so the only complete statement of the namespace is the code. Sources: as
    above, plus `rppd/problems.md` treated as mechanisms only per R4.

16. **What follows**
    Chapter 04 takes the same namespace into `test(level)`, where a check gets
    `DB`, `ETCD`, `DF`, `CH`, `SECRET`, `TOPIC` and `TABLE` and no event, and
    whatever it leaves open in `DB` is rolled back; 05 takes the failing
    downstream these bindings reach; 11 and 12 take ClickHouse and DataFusion
    as subsystems rather than as names in a dict; Part 3 takes the question
    this chapter cannot answer - what a function's SQL is allowed to see.
    Sources: `rppd/README.md` §Test a function, `cap/PLAN.md` §4 Part 4.

## What no source provides

- No measured cost for any binding: nothing in the sources times `SECRET.get`
  (an in-process open) against a table read, a `CH.insert` from a function
  against ytserv's own sink, or a DataFusion partial against the PostgreSQL
  aggregate it is compared with. `98_mpp_df.sh` asserts correctness only, so
  R3's conditions-carrying numbers cannot be produced for this chapter at all.
- Nothing states what a function sees when a `CH` or `DF` client dies after
  its context was built. The client is constructed once in `new_py_context`
  and held for the context's life; no source gives a reconnect or invalidation
  policy, so the chapter can describe the first connection and not the second.
- No source says what happens to a live context pool when `secret_names`
  changes - whether a call already holding a `Secrets` object keeps the names
  it was built with until the reload lands, and how that interacts with the
  within-seconds trigger reload and the once-a-minute whole-table reload.
- No public worked example of `SECRET` anywhere: `rppd/examples/` has `DB`,
  `ETCD` and `CH` only, and the single demonstration is inside a test script.
  Chapter examples (step 3) will have to be written rather than adapted.
- Nothing joins a function's SQL to the cluster's access control. Whether a
  function's statements are subject to RLS or LABAC, and under which role, is
  answered by no source read here - it is Part 3's material, and the chapter
  must defer rather than guess.
- No accounting of how `max_db_connections`, the context pool, and the traffic
  shaper's `max_parallel` interact in one number. `examples/README.md` says
  throughput tracks `max_db_connections` and the executor notes explain one
  historical stall, but there is no stated formula or measured curve.
- No source documents the complete queue-event namespace in prose. `KEY`,
  `VALUE` and `TRIG` = 4 (`dual`) were read out of `rd_rpc.rs` and the
  generated proto; the README's kwargs table stops at TRUNCATE = 3.

## In the contract, in no source read

- The thesis's "what it must not" as an enforced capability model. The sources
  support exactly two enforcements - `secret_names` (unit-tested in
  `secret.rs`, e2e in `36_skv_rppd.sh`) and the loopback-only, read-only
  `/secret/` mirror. There is no per-function scope on `DB`, `ETCD`, `CH` or
  `DF`, and no sandbox; a scoped `ETCD` and a role-scoped `DB` exist only as
  `monty.md`'s design. The chapter must publish "must not" as discipline plus
  two enforcements, not as a permission system.
- Pillar 16's "up to 4x faster than Spark" for the DataFusion path. No source
  read here measures DataFusion against Spark, or against anything;
  `98_mpp_df.sh` checks that partials sum correctly and `df-todo.md` is
  analysis. The claim cannot appear in this chapter in any form.
- Pillar 17's "ClickHouse in one click". The sources describe configuration
  rows (`serve_clickhouse`, `clickhouse_url`, `clickhouse_db`), an optional
  PyPI package the distribution cannot declare, and a smoke test; there is no
  one-command setup in them for the `CH` binding.
- A function being able to deny itself, or be denied, a binding other than
  `SECRET`. `DF`, `CH` and `ETCD` are node-level configuration: present for
  every function on that node or for none. Nothing supports a per-function
  grant or withholding of them.
- That the `CH` binding carries credentials of any kind. The handoff refuses a
  `clickhouse_url` with a password, so a function authenticating to ClickHouse
  has to go through `SECRET` - and no source shows a worked example of that
  combination, so the chapter states the rule and the mechanism without
  demonstrating the pattern.

## On the sources

Read in full: rppd/README.md (20.6K - the real one; the 4.2K copy at
vkrinitsyn.github.io/rppd/README.md was not used, as PLAN.md §\"Where the
source material is\" directs), rppd/examples/README.md and all three example
functions, rppd/monty.md, rppd/TODO.md, rppd/version.md,
rppd/release-notes/0.2.16-0.2.19.md. The plan's named sources (README
§§ClickHouse, Secrets, DataFusion) are about a third of what this chapter
needs, so the binding surface was read from code: rppd/rppd/src/py.rs
(`new_py_context`, `invoke`, the `Secrets` pyclass), secret.rs (the
runtime-neutral policy and its unit tests), rd_rpc.rs (`KEY`,
`DbAction::Dual`), rd_etcd.rs, rd_fn.rs (`SELECT_FN`), arg_config.rs
(`ch_url`/`df_url` normalisation), monty_svc.rs, rppd/rppd.yaml,
rppd-pg-c/pg_setup.sql, locales/en.yml (RPPD-E140-E147). The namespace change
was dated by `git log -S` on py.rs: commit 0ce6ba3, 2026-11-02, shipped in
0.2.18 and not called out in that version's notes. Evidence from
yt-cluster-lite/tests (public, PolyForm Noncommercial - quoted with attribution per
R4): topology/36_skv_rppd.sh, 98_mpp_df.sh, 98_mpp_df.py, 94_clickhouse.sh
headers, topology/README.md, topology/PLAN.md (92_rppd 9/9 PASS). Internal
sources handled under R4: yt-cluster/ytserv/skv-secrets.md (97K, internal) was
used for shipped mechanism only - §\"Who may read\", §\"Rotating a secret's
value\", §Built - and no decision log, owner name or dated deliberation is
carried into the skeleton; yt-cluster/secrets.md was read for §The rule and
the roots table only, and its §Findings (V-numbered weaknesses and their
severities) are deliberately excluded, as are the app-key-in-environment items
under its P0 list, which the chapter must not publish even though the fix is
recorded as merged - the mechanism (a password is never a URL setting; a URL
with one is refused; `*_secret` names the store value instead) is described
from yt-cluster/ytserv/src/state/url_secret.rs and rmc.rs, which is what R4
permits. etcd/agent.md was read for §Supported API, §\"Auth - not adopted
yet\" and the §In YT Cluster secret-mirror and ClickHouse-queue notes. Every
source named in the plan's row for this chapter exists; nothing was missing.
One documentation defect found and worth a correction outside this chapter:
rppd/README.md §variables - kwargs omits `KEY`, `VALUE`, `SECRET` and `TRACE`,
and its `TRIG` list stops at TRUNCATE = 3 although a queue message dispatches
with `dual` = 4.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Вызов исполняется в одном пространстве имён - как модуль
2. Полный список привязок - и условие, при котором появляется каждая
3. Привязка, которая не подключилась, - это просто отсутствующее имя
4. `DB`: одно соединение, переиспользуемое, и транзакцию закрывать вам
5. Одна база, одна роль: внутри функции нет вызывающего
6. `ETCD` - это всё пространство ключей, и сужает его только договорённость
7. До `/secret/` через `ETCD` не добраться - и так задумано
8. `SECRET`: четыре метода, один столбец, три отказа
9. Ротация: предъявленное значение проверяют, а не сравнивают
10. Что у привязки к секретам действительно проверено
11. `CH`: настраивается строками, и пароля в URL нет
12. DataFusion: фича сборки, пакет, диспетчер - и планировщик внутри функции
13. `TRACE`, `RPPD_RUNTIME` и два столбца, которые никуда не ведут
14. Песочницы нет: функции доступно всё, что доступно процессу
15. Где довод не работает
16. Что дальше
