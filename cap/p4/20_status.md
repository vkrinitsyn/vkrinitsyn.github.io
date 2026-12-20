---
published: false
---

# 4.20 LLM as glue - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Internal (`yt-cluster` at `bf4978a`): internal code 1-152
and 699-1326 (config, `prompt`, `sql_of`, `page`, `Purpose`, `body`, `ask`,
the kept answers, `Question::route`/`checked_*`/`answer`, `query`);
internal code 1-215 (docs) and 215-382 (`class_of`,
`designated`, `list_for`, `postgres`, `add_clickhouse`, `column_line`,
`engine_note`); internal code 1-260 and 271-345 (`reads`, `decide_written`,
`decide`, `target_tables`, `route_schema`, `route_prompt`, `target_prompt`,
`multi_prompt`); internal code 1-30 plus grep (`read_params`, `catalog`,
`explain`, `plan`, `page`, `KILL QUERY`); internal code 1-40, 146-226,
249-328, 366-472; internal code 326-358, 960-975, 1154-1191,
1584-1654 (`merge_cluster` calls `llm::configure`), internal code 2244
(runtime merge); internal code 43 (`mod llm`, no feature gate);
internal code default features; internal code 331-383,
616-629; an internal note and an internal note in full. Read-only git:
`git diff --stat v1.21.7 -- internal code internal code (one
copyright line per file), `release-notes/1.21.7.md` header (published
2026-11-28). Public: `yt-cluster-lite/ytpgc/src/llm.c` in full,
`yt_cluster--1.21.sql` 425-522, `src/grpc_client.c` 200-230 and 398-431,
`src/yt_cluster.h` 46; `git diff v1.21 --` of `llm.c` and `grpc_client.c`
(copyright line; an unrelated `ycoord` call timeout in `grpc_client.c`);
`yt-cluster-lite/tests/llm/report.md` in full, `README.md` 1-60;
`yt-cluster-lite/tests/nightly/logs/20261204-133615/llm.log` in full,
`unit.log` 1344-1498 (grep `llm::`, 69 `ok`, none failed),
`20261204-050027/llm.log` (header, totals), `suites.tsv` of `20261204-175924`,
`20261204-133615`, `20261204-080407`, `20261204-050027`; `signon/README.md`
§Architecture point 4; `vkrinitsyn.github.io/yt/pillars.md` line 29,
`yt/llm.md` header. External: Hugging Face model cards
`XGenerationLab/XiYanSQL-QwenCoder-7B-2504`, `Qwen/Qwen3-4B-Instruct-2507`,
`Qwen/Qwen2.5-Coder-7B-Instruct`, read 2026-12-05. Book: `cap/p3/00-part.md`
20-25, `cap/p3/01` §The aim the rest of the part is held to, `cap/p3/14`
§A statement a language model writes is filtered like a person's,
`cap/p4/11` 408-432 and 515-522, `cap/p4/12` 40-50, 215-232, 345-395 and its
status, `cap/p4/21` stub.

Run provenance: `suites.tsv` of `20261204-175924` points `llm` at
`../20261204-133615/llm.log` (101 passed, 0 failed, 552 s, pass);
`20261204-080407` points at `../20261204-050027/llm.log` (101, 0, 544 s,
pass). The `llm` suite installs deb `yt-cluster_1.21.11_amd64-pg18.deb` (log
line 4), an unpublished build; the llm module of that build is the published
1.21.7's (diff above). The unit suite is the default build and `mod llm` has
no feature gate, so default-feature results count. The suite does not run any
cancel; end-to-end cancel results exist only in `agent.md` and an internal note.

## The call and the lists

| Claim | Status |
|---|---|
| The path is read-only: one question, one read statement; it moves, writes and configures nothing | **shipped** - an internal note; internal code `query` (no write path); every read in a read-only transaction or as `readonly=1` |
| `yt_llm_query(nl, page, size)` sends question, database, current role, `search_path` schemas over the local socket | **shipped** - `yt-cluster-lite/ytpgc/src/llm.c` `yt_llm_query` |
| Without page/size: `sql`/`ch`/`df` statement, `df` with script and plan; with either: `data`, page 0 first, size 10 default, at most 10000, `column_names`, `column_desc`, `total_rows`, `engine` | **shipped** - `llm.c`; internal code `MAX_PAGE`, `data_json`, `Question::answer` |
| `yt_llm(nl)` runs `sql` with `RETURN QUERY EXECUTE`, pages `ch`/`df` rows 10000 at a time | **shipped** - `yt_cluster--1.21.sql` 485-520 |
| Functions, C side and node side identical in published 1.21.7 and current source but for a copyright line | **shipped** - `git diff --stat v1.21.7` (ytserv); `git diff v1.21` (yt-cluster-lite, `llm.c`) |
| Column names are the model's: `total_view_duration` on yt1 and yt3, `total_duration_ms` on yt2, same values | **tested** - run `20261204-133615` `llm.log` 344-345, 384-385, 424-425 (`C2.data` PASS) |
| `yt_llm_query` revoked from `PUBLIC`; `GRANT EXECUTE` per role | **shipped** - `yt_cluster--1.21.sql` 471 |
| `sql` list: tables on `search_path` the role may select, local, full, or consume mirror | **shipped** - internal code `postgres`, `class_of`, `list_for` |
| `df` list: `llm_df_tables` (`schema.table`, `schema.*`) plus slice and absent | **shipped** - internal code `designated`, `list_for` |
| `ch` list: `databases` of the `K` row; `Distributed` shown, local targets hidden; `.inner` hidden | **shipped** - internal code `catalog`, `distributed_target`; unit test `a_distributed_table_names_its_locals` ok, run `20261204-133615` `unit.log` 1352 (**tested**) |
| PostgreSQL catalog and placement report read on every question | **shipped** - internal code `query` (`placement()`, `catalog::postgres` each call) |
| ClickHouse catalog kept `llm_topology_ttl_sec` (300), read again after a ClickHouse refusal | **shipped** - internal code `ch_tables`, `ch_forget` (called in `checked_ch` and on `Refuse`); internal code 970 |
| `df` list needs a python importing `datafusion`; without it designated tables go back to PostgreSQL and non-whole tables are on no list | **shipped** - internal code `ready`; internal code `without_df` doc; unit test `without_a_df_runner` ok (**tested**) |
| `ch` list needs the `K` row and a catalog that reads | **shipped** - internal code `query` (`ch_cfg`, `Err` -> no ch list) |
| A name in two lists stays with PostgreSQL; ClickHouse's kept aside for fallback | **shipped** - internal code `add_clickhouse`; unit test `a_clickhouse_duplicate_stays_with_postgres` ok (**tested**) |
| List unit tests passed in the nightly of 2026-12-04 | **tested** - `unit.log` 1344-1350, run `20261204-133615` |
| No `df` and no `ch` list: the single-engine prompt and one call | **shipped** - internal code `query` ("v1" branch) |

## The prompt

| Claim | Status |
|---|---|
| M-Schema, one block per list; `[DB_ID]` = database, `cluster`, `clickhouse` | **shipped** - `route.rs` `db_id`, `schema_block`, `multi_prompt` |
| Column line `(name:TYPE, Primary Key, comment)`; `Sorting Key` for ClickHouse; foreign keys | **shipped** - internal code `column_line`; `postgres` FK query |
| Table comments and engine notes in `[Reference information]`: FINAL, `sum()`, `-Merge`, `Distributed` | **shipped** - internal code `engine_note`, `block` |
| No sample values; no row in a prompt | **shipped** - internal code `postgres` (catalog queries only); internal code module doc |
| Extension-owned tables and `yt_config`, `yt_stat`, `yt_alert` excluded; `yt_config` holds `K` | **shipped** - internal code `postgres` (`deptype = 'e'`, name list); `agent.md` step 1 |
| Names, types and comments of readable tables go to the model host | **derived** - internal code `postgres`, `route.rs` `route_prompt` |
| No source states a rule for a hosted model | **derived** - absence in `agent.md`, an internal note, `report.md` |

## Routing and refusals

| Claim | Status |
|---|---|
| Tables extracted with `sqlparser`, PostgreSQL then ClickHouse dialect, CTEs and table functions left out; `EXPLAIN AST` for what `sqlparser` does not take | **shipped** - `route.rs` `reads`; internal code `tables_read` |
| The decision table (sql, df whole, ch, ch mixed in ClickHouse, ch mixed refused, df not whole -> ch rewrite or refuse, unknown refused) | **shipped** - `route.rs` `decide` |
| `[DB_ID]` prefix ignored; unique unqualified name resolves | **shipped** - internal code `Lists::find` doc; unit test `names_the_model_may_write` ok (**tested**) |
| A ClickHouse-written statement is looked up among ClickHouse's tables, shadowed included | **shipped** - `route.rs` `decide_written`; unit tests `a_statement_written_for_clickhouse_runs_there`, `held_elsewhere_but_in_clickhouse_is_rewritten_for_clickhouse` ok (**tested**) |
| Routing unit tests passed in the nightly of 2026-12-04 | **tested** - `unit.log` 1366-1371, run `20261204-133615` |
| Fallback named in `notes`, refusal names tables and reason, never one node's share | **shipped** - `route.rs` `decide`; `en.yml` 623-627 |
| R2 refusal text `YT-E1404 ... ClickHouse does not have shop.clicks` | **tested** - run `20261204-133615` `llm.log` 354, 394, 434 (PASS on yt1-yt3); run `20261204-050027` suite 101/0 |
| R4 refusal text `YT-E1403 ... shop.refunds (sharded by RING_HASH: ...)` | **tested** - same log 359, 399, 439 |
| ClickHouse with PostgreSQL that ClickHouse cannot answer alone is `YT-E1405` | **shipped** - `en.yml` 627 `route-joins-both`; not in the suite |
| Suite: 101 checks, 101 passed, three nodes | **tested** - `llm.log` 440; `suites.tsv` of both runs |
| R1 note `read from ClickHouse, which has every table ...` checked | **tested** - `llm.log` 349-350, 390, 430 (`R1.note` PASS) |

## Shards

| Claim | Status |
|---|---|
| Class table: local, full (incl. consume mirror), slice (`AZ_NODE_UUID`), unstable slice (`RING_HASH`), absent, and their lists | **shipped** - internal code `Class`, `class_of`, `list_for`; unit test `classes_from_the_placement_row` ok (**tested**) |
| DataFusion over every holder at once, and on another holder, not built | **not built** - internal code module doc ("Built so far: P3"); an internal note; refusal text in `llm.log` 354 |
| Slice: ClickHouse when it has the whole table, else refused | **tested** - R1, R2 in run `20261204-133615` |
| Ring hash on no list; ClickHouse's same-named table answers; PostgreSQL one refused | **tested** - R3 (`llm.log` 355), R4 (359), run `20261204-133615`; internal code `postgres` (excluded) |
| A ring version does not exist | **not built** - an internal note; refusal text |
| The four shard cases on each node | **tested** - `llm.log` 348-359, 388-399, 428-439 |

## Two flows and the models

| Claim | Status |
|---|---|
| `llm_model_route` empty: one call over every list with the instruction line (PostgreSQL blocks joinable, clickhouse on its own tables) | **shipped** - internal code `one_call`; `route.rs` `multi_prompt` |
| Categorize only with a route model and more than one list | **shipped** - internal code `route` (`present.len() > 1`) |
| Route prompt: each table with comment and column names | **shipped** - `route.rs` `route_prompt` |
| Schema `{"tables"}`, 1-8 enum names from the lists, temperature 0, `max_tokens` 128 | **shipped** - `route.rs` `route_schema`, `MAX_ROUTE`; internal code `body` |
| The route model never answers an engine; the node derives it | **shipped** - `route.rs` `route_schema` (tables only); internal code `route` (`decide`) |
| Non-JSON asked once more, then one call over every list | **shipped** - internal code `route` (`for _ in 0..2`, `llm-asked-every-list`) |
| Target model sees whole list up to 30 tables, else named plus FK neighbours | **shipped** - `route.rs` `target_tables`, `MAX_WHOLE_LIST`, `with_neighbours` |
| Prompt and schema unit tests passed | **tested** - `unit.log` 1370 (`prompts`), run `20261204-133615` |
| Selectors and fallback chain `df`/`ch` -> `sql` -> `llm_model` -> service default | **shipped** - internal code `configure`; unit test `the_service_settings_are_taken_from_the_config_with_their_fallbacks` ok (**tested**) |
| `/<name>/v1/chat/completions` plus `model`; no selector = plain path | **shipped** - internal code `ask`, `body`; unit test `a_model_selector_names_the_path_and_the_body` ok (**tested**) |
| Model name must match `[A-Za-z0-9._-]`, refused before the call | **shipped** - internal code `selector`; `en.yml` 342 |
| `sql`: temperature 0.1, top_p 0.8, 1024 tokens, open SQL fence; `ch`/`df`: `{"sql"}` schema | **shipped** - internal code `body`, `prompt`; `route.rs` `SQL_SCHEMA`, `target_prompt` |
| The service enforces the JSON schema | **asserted** - internal code `body` doc comment; an internal note; llama.cpp docs not read |
| Three models on the CPU, by purpose | **asserted** - `yt-cluster-lite/tests/llm/README.md` §The model service, `report.md` §The test setup |
| Qwen3-4B-Instruct-2507: 4.0B, non-thinking only, Apache-2.0 | **asserted** (publisher) - Hugging Face card |
| XiYanSQL-QwenCoder-7B-2504: text-to-SQL; SQLite, PostgreSQL, MySQL; M-Schema; Apache-2.0 | **asserted** (publisher) - Hugging Face card |
| Qwen2.5-Coder-7B-Instruct: code-specific, 7.61B, Apache-2.0 | **asserted** (publisher) - Hugging Face card |
| ClickHouse is not among XiYanSQL's listed dialects | **derived** - the card's dialect list |
| DataFusion's parser in PostgreSQL mode | **shipped** - internal code `script` (`datafusion.sql_parser.dialect`) |

## Checks, identity, rows

| Claim | Status |
|---|---|
| `sql` planned as `SELECT * FROM (...) q`, read-only, caller's role and `search_path` | **shipped** - internal code `sql_ok`; unit test `a_statement_is_planned_in_a_read_only_transaction_as_the_callers_role` ok (**tested**) |
| `ch`: `EXPLAIN AST` root `SelectWithUnionQuery`, no table function, tables from the `ch` list, then `EXPLAIN PLAN` | **shipped** - internal code `ch_ok`; internal code `explain`, `plan`; unit test `explain_ast_of_a_read_and_of_a_table_function` ok (**tested**) |
| `df`: planned over empty registered tables before copying | **shipped** - internal code `check`, `script` `Mode::Check` |
| Extension parses `sql`/`df`: one `SELECT`, no row lock, no writing `WITH` | **shipped** - `llm.c` `llm_check_select` |
| One retry with statement and error; then refusal with both | **shipped** - internal code `checked_sql`/`checked_ch`/`checked_df`; `route.rs` `target_prompt` (`failed`); `en.yml` 366, 371, 373 |
| Single-engine statement: extension parse and read-only run, no planning check | **shipped** - internal code `query` (v1 branch skips `checked_sql`) |
| Script is a template filled with plan and SQL as a literal | **shipped** - internal code `script`; unit test `the_script_is_the_template` ok (**tested**) |
| PostgreSQL page: own connection, read-only, `SET LOCAL search_path`/`ROLE`, subquery, OFFSET/LIMIT, count, rollback | **shipped** - internal code `page` |
| `yt_llm()` read-only via a rolled-back inner block | **shipped** - `yt_cluster--1.21.sql` 476-520 |
| `df` copy as caller, read-only `REPEATABLE READ` | **shipped** - internal code `copy_out` |
| Partitions from `yt_info('p:')`, `llm_df_partitions`, default cores; no single integer key -> one partition with a note | **shipped** - internal code `plan`, `partition_count`, `partitions` |
| `df` plan, partition counts and the one-partition note | **tested** - `llm.log` 330, 335-336, 370, 375-376, 410, 415-416, run `20261204-133615` |
| Directory 0700 under `fs_dir`, removed with the answer | **shipped** - internal code `QueryDir`; unit test `a_question_directory_goes_with_it` ok (**tested**) |
| `llm_df_max_bytes` (1 GiB) stops the copy with an error naming the table | **shipped** - internal code `copy_out`; internal code 974; no run read fires it |
| Subprocess has no database connection; `SECRET` removed from its environment | **shipped** - internal code `python` (`env_remove("SECRET")`), `script` non-Rppd mode |
| The statement answer's `script` is the self-copying rppd form, not what ran | **shipped** - internal code `answer` (`Mode::Rppd`); internal code `script`; an internal note |
| ClickHouse as `username_ro`, `readonly=1` per read, fresh `query_id` | **shipped** - internal code `read_params`, `query_id`, `page`; unit test `every_read_is_readonly_and_carries_the_ids_it_is_given` ok (**tested**) |
| `column_desc` always PostgreSQL types | **shipped** - internal code `pg_type`, internal code `pg_type`; unit tests `clickhouse_types_as_postgres_types`, `datafusion_types_as_postgres_types` ok (**tested**) |
| No LABAC predicate added; one shared ClickHouse user for every `EXECUTE` role | **derived** - internal code, internal code (no labac reference; one `K` row user) |
| The subject-level guardrail is design | **design** - `signon/README.md` §Architecture point 4 ("Described here, built later"); `cap/p3/01`, `cap/p3/14` |

## Time, cancel, kept answers

| Claim | Status |
|---|---|
| Connect limits 5 s (extension -> ytserv) and 10 s (ytserv -> model, TCP and TLS) | **shipped** - `yt_cluster.h` 46, `grpc_client.c` 423; internal code `CONNECT_TIMEOUT` |
| Cancel noticed about once a second, HTTP/2 stream reset, SQLSTATE 57014 | **shipped** - `grpc_client.c` `cancel_check` and comment; `llm.c` `CHECK_FOR_INTERRUPTS`; SQLSTATE per `agent.md` |
| Drop hangs up on the model, cancels the page statement on its own connection | **shipped** - internal code `ask` (`Hangup`), `page` (`cancel_token`) |
| ClickHouse: connection closed, `cancel_http_readonly_queries_on_client_close`, `KILL QUERY ... ASYNC` by `query_id` | **shipped** - internal code module doc, `read_params`, `page` |
| `df`: copy cancelled, subprocess killed, directory removed | **shipped** - internal code module doc, `copy_out`, `python` (`kill_on_drop`), `QueryDir` |
| Hang-up unit tests passed | **tested** - `unit.log` 1379 (`a_hang_up_ends_the_wait_for_the_model`), 1401 (`on_drop_runs_unless_defused`), run `20261204-133615` |
| End-to-end cancel results | **asserted** - `agent.md` §Test status; an internal note; not in the nightly suite |
| Statement sampled at temperature 0.1, so a repeat can differ | **derived** - internal code `body` |
| Kept `llm_cache_sec` (600), at most 256, key = generation, lists fingerprint, db, role, `search_path`, question | **shipped** - internal code `answer_key`, `keep`, `MAX_ANSWERS`; internal code 971 |
| Used only while lists unchanged; 0 keeps nothing | **shipped** - internal code `fingerprint` doc; internal code `query` (`cache_ttl.is_zero()`) |
| Kept-answer unit tests passed | **tested** - `unit.log` 1384, 1387, run `20261204-133615` |
| 8.4-17.8 s to statement or refusal; 0.1-0.4 s per page; three docker nodes, PostgreSQL 18, ClickHouse 26.9 three shards, CPU models on one host | **tested** - `llm.log` 321-439 (`type`/`refused` and `data`/`rows` timings), 255-296 (setup), run `20261204-133615` |
| Single-engine path keeps nothing; separate statement and page requests call twice | **derived** - internal code `query` (v1 branch returns before `cached`/`keep`) |

## The model box and the rows

| Claim | Status |
|---|---|
| `llama-server` on loopback behind Caddy `require_and_verify` against the box's CA; one instance per model, `/<name>/` routes | **asserted** - `agent.md` §How it works, §Additional models; `README.md` §The model service |
| No GPU layers; idle unload | **asserted** - `agent.md` §Configuration notes; `README.md` (`-ngl 0`) |
| An answer takes seconds, a long one about 100 s | **asserted** - `README.md` §The model service |
| Each model answers through the proxy; no certificate refused | **tested** - `llm.log` 301-304, run `20261204-133615` |
| Pillar 15 wording | **asserted** - `yt/pillars.md` line 29 |
| `C` rows and defaults (`llm.ca`/`llm.cert`/`llm.key`, 300, 600, `/usr/bin/python3`, 0, 1 GiB) | **shipped** - internal code 326-358, 960-975 |
| `llm_host` https only | **shipped** - `en.yml` 338 `llm-host-https-only`; internal code `target` |
| `K` CA, cert, key encrypted with the app key; key as encrypted PKCS#8; unencrypted key refused | **shipped** - internal code module doc, `open_private_key`; `en.yml` 345; unit test `the_key_must_be_encrypted_and_open_with_the_app_key` ok (**tested**) |
| `K` row `clickhouse` JSON fields | **shipped** - internal code `ChCfg`; unit test `the_k_row` ok (**tested**) |
| `K` read on every question | **shipped** - internal code `load_client`, `ch_cfg` called from `ask`/`query` |
| `C` rows take effect on config merge | **shipped** - internal code `merge_cluster` -> `llm::configure`; internal code 2244 |
| Service certificate verified against the `K` CA; another CA refused | **tested** - `unit.log` 1403 (`a_service_of_another_ca_is_refused_by_its_certificate`), run `20261204-133615` |
| No CRL; drop one client = new CA, reissue, update, replace `K` rows | **asserted** - `agent.md` §Adding a client |

## Where the argument fails

| Claim | Status |
|---|---|
| No tool use, no write, one retry only | **derived** - internal code `route`, `checked_*` |
| No cross-engine join | **shipped** - `route.rs` `decide` |
| No concurrency figure; no catalog-size figure | **derived** - absence in every source read |
| 30-table and 8-name limits | **shipped** - `route.rs` `MAX_WHOLE_LIST`, `MAX_ROUTE` |
