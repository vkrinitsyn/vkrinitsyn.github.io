---
published: false
---

# 5.06 Basic configuration requirements - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Without these a node does not start: one generated file and four rows**
   Assembles the actual required set, which no source states as a list:
   `yt.conf` with `max_prepared_transactions`, `yt.node = '<uuid>'` and
   `shared_preload_libraries` (ytctl/src/actions/utils.rs
   `create_extension_config`, extension_install.rs - the file is fully
   machine-generated and always rewritten, because a stale `yt.node` left a
   node unable to find itself in the roster); the config table, whose absence
   exits 14 after printing the `CREATE` statement, and an unset `yt.node`
   (SQLSTATE 42704) which exits 14 too (ytserv/src/yt_config.rs
   `YtConfig::new`); the C `cluster` row, the node's own N row, and the
   `schema.table` plus database URL carried by the unit (combined-config.md
   §ytctl today).

2. **`--batch` writes the minimum, so the minimum is an argument list**
   The ordered install steps - schema, rppd tables, extension install, `CREATE
   EXTENSION`, the self N row and `--peers` N rows, C `cluster`, C
   `min_cluster_size`, the `yt_join_gate` trigger, the unit, restart, opt-in
   `--config-trigger`, `yt_job` sync - and that nothing after them is required
   of the operator (combined-config.md §ytctl today, §Phase 6; ytctl/README.md
   §Modes, §Batch setup). Tested in the nightly estate:
   yt-cluster-lite/tests/lxc/50_negative.sh L5 (missing database and stopped
   PostgreSQL each exit non-zero, never hang, leave no unit; a re-run on a
   configured node exits 0 and changes nothing unless `--force`) and L3 (the
   self N row carries `:7421`).

3. **The cluster uuid is written once, and a second one stops the install**
   C `cluster` is the one value that is set and then never moved: absent,
   `--batch` writes the given uuid or generates and prints one; present and
   different from `--cluster`, setup refuses (`EC_PARAM_ASC`); present and
   unparseable, it refuses with the row named. The write itself fills only an
   absent or empty row (ytctl/src/actions/server_config.rs `cluster_step`,
   `cluster_write_sql`, `ensure_cluster_uuid`).

4. **`min_cluster_size`: compiled as 3, installed as a majority of the
   roster**
   The compiled default is 3 (ytserv/src/rmc.rs `impl Default for SmCfg`), but
   `--batch` with `--peers` seeds `peers/2 + 1` and only when no row exists,
   so a three-node install carries 2 and a five-node install 3
   (ytctl/src/actions/server_config.rs, the comment naming the cold-start
   election, a pause and a split as what needs that many). What the field
   governs is Part 1 chapter 13's; this section settles only that the
   installed value is not the documented default and why.

5. **The connection has to be a unix socket, or the node is a follower that
   looks like a master**
   `is_single_master` claims the socket only when the database URL is a unix
   socket; over TCP the node takes no events from PostgreSQL and runs as a
   follower rather than a master, with nothing in the configuration marking
   the difference (ytserv/src/yt_config.rs `is_single_master`,
   `is_unix_socket`, `claim_socket`; the unit ytctl writes passes
   `host=/var/run/postgresql`, ytcluster_ui/README.md §Run as a service and
   ytctl/README.md).

6. **`max_prepared_transactions` is a ceiling shared with `max_connections`**
   PostgreSQL's own default of 0 refuses to start with any prepared
   transaction at all (ytctl/src/actions/copy_action.rs `[copy-start]`); ytctl
   writes 100 (ytctl/src/cli.rs, `unwrap_or(100)`); each in-flight subterm
   pins a connection, so the pool was sized to it - and the bench of
   2026-11-09, six synced databases on one node at 100 against
   `max_connections` 100, took every slot including the superuser's reserve
   and the node refused all connections. The fix is the budget formula
   `pool_size` (a fifth or at least 15 reserved, split per database, floor 10,
   never above `max(max_prepared_transactions, 32)`), ytserv/src/yt_config.rs.
   The commented intent to exit when `max_prepared_transactions < 60` was
   never built.

7. **Every setting has exactly one scope, and the scope decides which row
   carries it**
   The scope table assigns one of Cluster, Node, Database, Runtime to every C
   name: 172 names, 104 Cluster, 55 Node, 5 Database, 8 Runtime, with the unit
   test `every_config_name_has_one_scope` (ytserv/src/rmc.rs `SCOPE`,
   `scope_of`, `SCOPE_RUNTIME_PREFIX`). A Node setting takes a per-node form
   `C <name>@<uuid>` written on the leader (`per_node_row`, combined-config.md
   D5); the five Database names are `def_sql_timeout_sec`,
   `def_cluster_commit`, `clickhouse_db`, `sg_ignore`, `ignore_sg`
   (combined-config.md §Phase 3, ytctl/README.md §Users databases); Runtime
   rows are ytserv's own and are not typed by hand.

8. **Three ways to write a row that does nothing, and the three things that
   now say so**
   A misspelt name, a setting written at the wrong scope, and a cluster module
   written into a users database - the third of which used to reconfigure the
   whole cluster from a users database (combined-config.md B4, closed in phase
   3/4). The answers: `ytctl --config-lint`, exit 34 (combined-config.md
   §Phase 6, ytctl/README.md); `yt_info('c')` marking a name `unknown`; and
   the editor's own refusals before the write (ytctl/src/tui/config_table.rs
   `row_scope_problem`, `row_problem` - one-character module, a name at most
   80 characters with no space, an empty value being a delete, and the A/M/Z
   confirm warnings).

9. **No table holds a default: `yt_info('D')` and `('H')` publish them**
   Defaults are compiled into `SmCfg` and never stored, so a config table read
   tells you what was written and not what is in effect; they are answered at
   runtime by the `D` letter with i18n descriptions under `H`, both
   runtime-only and not combinable with other letters
   (ytcluster-types/src/lib.rs `ConfigModule::Defaults`, `::Help`). nocode.md
   §1 records `yt_help_with_defaults`, `yt_info('D')`, `('H')`, `('h')` and
   `yt_config_effective` as built, and the UI's own query list is `select *
   from yt_help_with_defaults` (ytcluster_ui/README.md §TODO). Status, stated:
   the `yt_config_effective` view parses but had not been run, and a 0.5
   install made before it has no such view and no upgrade script
   (combined-config.md §Phase 3).

10. **The defaults that are load-bearing**
    The table of values whose change moves behaviour rather than tuning it,
    each with its compiled value from ytserv/src/rmc.rs: `def_sql_timeout_sec
    = 1`, `tcp_timeout_ms = 100`, `def_cluster_commit = half`, `cluster_wal =
    2` (full, on disk), `parallel_save = 1` (strictly serial), `one_pc = 0`
    (marked experimental, off), `ping_tick_sleep_ms = 1230`, `ping_err_cnt_off
    = 1`, `cold_start_sec = 30`, `term_min_sec = 300`, `term_ttl_hour = 24`,
    `max_queue_size = 10000`, `db_reprobe_sec = 300`, `recon_poll_ms = 500`,
    `auto_demote = false`, `ignore_sg = false`, and `log_level`, which is
    `debug` in a debug build and `info` in a release build.

11. **Everything that guards the cluster is off until it is turned on**
    The off-by-default set and how each is turned on: `skv`, `skv_secrets`,
    `peer_tls`, `skv_ca_root` empty, `labac_key_secret` empty, `schema_map =
    false`, `colenc_proxy` empty, `open_telemetry = false`,
    `health_proactive_failover = false`, `def_cluster_sequence = false`, every
    `serve_*` false, and `meter_report_url` empty so nothing is sent
    (ytserv/src/rmc.rs defaults). The operator paths that flip them are
    `--batch --ca-root`, `--link-lower` / `--link-upper` / `--link-neighbor`,
    `--skv-approve` and the join gate (ytctl/README.md). Said plainly: this
    cluster is secure by configuration, not by default.

12. **The console's own configuration, and the two tables both called config**
    yui needs four things - `--uuid`, `--key`, `--db`, `--config` - and under
    systemd nobody answers its questions, so the first start takes
    127.0.0.1:8083 and HTTPS, makes a self-signed certificate and writes a
    `setup-token` the first-run routes require in `X-Setup-Token`
    (ytcluster_ui/README.md §Run as a service; src/ytc/config.rs
    `DEFAULT_HOST`, `DEFAULT_BIND`, `DEFAULT_PORT`). Its own row lives in
    `public.ytcc_cfg` (src/main.rs `DEFAULT_SCHEMA_NAME`,
    `DEFAULT_TABLE_NAME`), while the cluster's config table is not configured
    at all but asked of the node - `yt_info('r')` `config`, with the compiled
    `yt_config` as fallback (src/ytc/db.rs `yt_cfg`). Startup refusals are
    exit 4 (database), 5 (key format), 6 (key location) and a 32-byte key
    requirement; on Windows `OPENSSL_DIR` must be set (README §NOTE). yui and
    ytctl's TUI share one row and each keeps the other's fields untouched,
    which is why a TUI-made row has no certificate, address or port until
    yui's first start (README §One config with ytctl's TUI).

13. **What the interface still cannot tell an operator about a setting**
    The README's own wish list for the config view is name, value, original,
    default, min, max, description, per node, compared against the cluster's,
    the previous and the default values - and what exists is a description and
    a default. No type, minimum, maximum or choices are carried anywhere,
    stated as such in nocode.md §1; runtime parameters are read-only and only
    for the node itself; and config editing in yui is still TODO, with a
    read-only grid in `ClusterView.vue`, so the only editor shipped is ytctl's
    TUI (ytcluster_ui/README.md §done, §TODO; nocode.md §1; combined-config.md
    §Phase 6 Control TUI).

14. **Where the argument fails**
    Concedes: no source marks any default as dangerous, so the ranking in this
    chapter is derived from what each value feeds rather than documented - the
    only edit warnings that ship are for modules A, M and Z, not for C
    (ytctl/src/tui/config_table.rs `edit_warning`); most of the config surface
    is unit-tested only, with the phase-7 end-to-end checks written and not
    run at the document's own date (combined-config.md §Phase 3, §Phase 7); no
    check in yt-cluster-lite/tests/lxc names `yt.node` or
    `max_prepared_transactions`, so the file ytctl generates is not asserted
    anywhere; and the README's opening key concept (an RSA `.pem` per webapp)
    disagrees with its own later 32-byte key-file format and with the code.

15. **What follows**
    Hands over: the candidates and measures for generating a form from this
    metadata to chapter 07, the phased plan to chapter 08, sign-in and the
    groups that decide who may edit a row to chapters 09 and 12, and the
    roadmap of the config editor to chapter 14 (PLAN.md §4 Part 5; nocode.md
    §§2-4, 6).

## What no source provides

- No source states the minimum an operator must set as a list. It has to be
  assembled from `--batch`'s step order, the `yt.conf` generator, and ytserv's
  startup refusals; there is no first-install checklist anywhere, and no
  document names the required set in one place.
- No per-setting type, range or choices. `yt_info('H')` carries a description
  and `('D')` a default; nocode.md §1 states outright that there is no type,
  minimum, maximum or choices yet, which is exactly what the ytcluster_ui
  README's config view asks for.
- No sizing guidance. Nothing says how `min_cluster_size`, `tcp_timeout_ms`,
  `def_sql_timeout_sec`, `cold_start_sec` or `ping_tick_sleep_ms` should move
  with node count, RTT or load; the values exist, the reasoning behind most of
  them is not written down.
- No measured consequence for changing a default. Only the 2026-11-09 pool
  bench and Part 1's commit-level runs carry numbers; nothing measures
  `ping_tick_sleep_ms`, `cold_start_sec`, `stmt_cache_size`, `recon_poll_ms`
  or `max_queue_size`, so this chapter cannot price any of them.
- No history of a value. The README asks to compare a node's setting against
  the previous value; nothing in the sources stores a previous value, and the
  config table has no history.
- No upgrade path recorded for an install made before `yt_config_effective`
  existed - same extension version, no upgrade script (combined-config.md
  §Phase 3), and no source says what an operator does about it.
- The `yt_help_with_defaults` definition is not in the main yt-cluster tree:
  the only copies read are in an agent worktree's `ytpgc/pg_setup.sql` and a
  `ytpgxt.tbd` directory, and the main `pg_setup.sql` says its contents moved
  to `pg_sql.rs`, which is not in this tree either. The view's existence rests
  on nocode.md's statement and the UI README's query, not on a definition I
  could read.
- No author-blessed safe-to-tune list. The chapter has to derive which
  settings an operator may move in production from scope and from what each
  value feeds.

## In the contract, in no source read

- "defaults that should never be changed casually" as a documented category.
  No source ranks, locks or warns on any C default; the only edit warnings are
  for modules A, M and Z. The chapter's ranking is derivation, tagged as such,
  not something a document says.
- Minimum and maximum per setting, which the ytcluster_ui README's own config
  view lists as columns. Absent from `yt_info('H')` and from
  `yt_help_with_defaults`, and nocode.md §1 confirms their absence.
- "per node, with compare to cluster, previous and defaults values" (README
  §TODO). The per-node comparison has a basis - per-node rows and
  `yt_info('c')` provenance exist - but the comparison against previous values
  has no source at all.
- A refusal when a required value is missing. `yt.node` of the wrong length
  and `max_prepared_transactions` below a floor appear as a commented intent
  in ytserv/src/yt_config.rs and were never built; the only built refusals are
  the two exit-14 paths (no config table, unset GUC).
- Any assertion in the test estate that the generated `yt.conf` is correct.
  yt-cluster-lite/tests/lxc has no check naming `yt.node` or
  `max_prepared_transactions`; the installer negatives that are tested are L3,
  L5 and L6 (roster port, missing database, stopped PostgreSQL, repeat
  install, users databases).

## On the sources

Read in full or in the relevant part: yt-cluster/combined-config.md (89,214
bytes, the real one; the plan's 95 K estimate for Part 5's whole corpus is
separate) - §Terms, §The design in ten lines, §Today (where config is read
from, module letters, how a write travels, 25_cross_db, ytctl today, the
twelve B findings), §Every config path, §Target layout, §The combination rule,
§Three kinds of row, §Participants, §Startup sequence, §Interactions,
§Backward compatibility, §yt_info, §ytctl changes, §Tests, §Phases 0-8. Its
first line is "design", and its own status block says phases 0-8 were built
2026-10-13..16 with the phase-7 e2e checks written and not run - I carried
that distinction into the sections rather than smoothing it.
ytcluster_ui/README.md (7,800 bytes) in full, plus sso.sample.toml, TODO.txt,
nocode.md §1 and version.md. Note on the path: ytcluster_ui is a sibling
repository at ytcluster_ui, not a directory under yt-cluster, which the plan's
bare `ytcluster_ui/README.md` could be read as. Supporting code, read because
the two named sources describe the mechanism but not the values:
ytserv/src/rmc.rs (the `SCOPE` table, counted by hand - 172 names, 104/55/5/8;
`impl Default for SmCfg`; `per_node_row`), ytserv/src/yt_config.rs (startup
order, exit 14, `pool_size`, `PG_MAX_PREPARED`, `is_single_master`),
ytcluster-types/src/lib.rs (`ConfigModule` letters, `Defaults`, `Help`),
ytctl/README.md (10,294 bytes), ytctl/src/actions/server_config.rs
(`cluster_step`, `ensure_cluster_uuid`, `discovery_sql`, the min_cluster_size
seed), ytctl/src/actions/utils.rs and extension_install.rs (yt.conf),
ytctl/src/actions/copy_action.rs (the max_prepared_transactions of 0 note),
ytctl/src/cli.rs (the 100 default), ytctl/src/tui/config_table.rs
(`row_problem`, `row_scope_problem`, `edit_warning`),
ytcluster_ui/src/main.rs, src/ytc/config.rs, src/ytc/db.rs (yui's own
defaults, exit codes, `yt_cfg`), yt-cluster-lite/tests/lxc/50_negative.sh (L3, L5,
L6 headers). Checked and not found: `yt_help_with_defaults` has no definition
in the main yt-cluster tree - see gaps. R4 treatment: yt-cluster/** and the
ytcluster_ui design docs are internal, so the sections describe shipped
behaviour and name public identifiers (config keys, exit codes, `yt_info`
letters, CLI flags, all of which ytctl/README.md and the extension publish)
and reproduce no decision log, owner name or dated deliberation; nocode.md and
TODO.txt are used for status only, not quoted. House style taken from
cap/p1/16-consistency-as-configuration.md (29,938 bytes), which already owns
the read-time resolution chain and the five commit levels, so this chapter
cites rather than restates them under R7 and the sentence-written-once rule;
cap/p4/01-the-glue-moved-into-the-database.md (15,815 bytes) set the
contract-publishing shape, and its Russian counterpart is still a stub, so
Russian register follows ru/p1/16 (реестр, таблица настроек, «X - это Y»).

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Без этого узел не стартует: один сгенерированный файл и четыре строки
2. `--batch` пишет этот минимум сам, поэтому минимум - это список аргументов
3. uuid кластера записывается один раз, второй останавливает установку
4. `min_cluster_size`: в коде 3, при установке - большинство реестра
5. Подключение должно идти через unix-сокет, иначе узел - это follower,
   который выглядит как master
6. `max_prepared_transactions` - это потолок, общий с `max_connections`
7. У каждой настройки ровно одна область, и область решает, какая строка её
   несёт
8. Три способа записать строку, которая ничего не делает, и три средства,
   которые об этом говорят
9. Ни одна таблица не хранит значения по умолчанию: их публикуют
   `yt_info('D')` и `('H')`
10. Значения по умолчанию, которые держат конструкцию
11. Всё, что защищает кластер, выключено, пока его не включат
12. Собственная конфигурация консоли и две таблицы, которые обе называются
    конфигурацией
13. Что интерфейс до сих пор не может сказать оператору о настройке
14. Где довод не работает
15. Что дальше
