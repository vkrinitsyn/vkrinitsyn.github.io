---
published: false
---

# 4.20 LLM as glue - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 29 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The call, and what the caller still owns**
   Settles the published surface: `yt_llm_query(nl, page, size) → json` in C
   and `yt_llm(nl) → SETOF record` in plpgsql, both keeping their v1
   signatures; the answer's `type` is `sql`|`ch`|`df`|`data`; the record's
   shape is named by the caller (`AS t(country text, orders bigint)`) because
   the column names are the model's; neither function is PUBLIC and EXECUTE is
   granted per role. Backed by `yt-cluster/llm/agent.md` §In the database:
   yt_llm() (the two-function table and the three worked calls) and
   `yt-cluster/llm/llm2.md` §2.3.

2. **Three lists, one per engine**
   Settles what the node knows before it asks anything: `sql` = tables this
   node holds whole, `df` = tables named in `llm_df_tables` plus synced tables
   not whole here, `ch` = ClickHouse's own catalog with Distributed tables
   shown and their local targets hidden; refresh is the PostgreSQL catalog on
   every question, placement class on a Z/A/N config change, ClickHouse every
   `llm_topology_ttl_sec`; the df list is offered only when a python with
   `datafusion` imports and the ch list only when module K row `clickhouse`
   answers; a name in two lists appears once, in the order sql → df → ch.
   Backed by `llm2.md` §1.5 (the list table), §3.1 (the two
   `system.tables`/`system.columns` queries and the hide rule), §9
   (`llm/catalog.rs`), and the `list` table in
   `yt-cluster-lite/tests/llm/report.md` §How a node answers a question.

3. **The catalog goes to the model, never a row**
   Settles the prompt's exact contents and its hard exclusion: tables on the
   caller's `search_path` that the caller's role may read, their columns as
   (name:Type, key, comment), the foreign keys, table comments as [Reference
   information], in M-Schema format with one `[DB_ID]` block per non-empty
   list and one instruction line fixing the block's dialect - and no sample
   values, so no row leaves the database in a prompt, and never an extension
   table, because `yt_config` holds module K. Measured prompt size ~330 tokens
   without sample values against ~630 with. Backed by `agent.md` §In the
   database steps 1-2 and the lab run of 2026-09-29, `llm2.md` §2.1 and §3.2
   (the ClickHouse block, Sorting Key not Primary Key).

4. **The model picks tables; the node picks the engine**
   Settles the chapter's load-bearing separation: neither the caller nor the
   model chooses where a statement runs. The node extracts the statement's
   table references with `sqlparser` (PostgreSQL dialect then ClickHouse; CTEs
   and table functions left out) and reads which list those names are in -
   sql-only → sql, df plus sql → df, ch-only → ch, ch mixed with the others →
   no engine joins across. Backed by `llm2.md` §2.2 (the routing table), §6
   decision 1, §9 (`llm/route.rs`, sqlparser 0.63), and `report.md` step 3:
   "The model picks tables; it never picks where a statement runs."

5. **Never a partial number**
   Settles the single rule that governs every edge: when the chosen target
   cannot answer exactly the node falls back to one that can and says so in
   `notes`; when none can, it refuses and names the tables and the reason. A
   table in no list - invented, or ring-hash - is refused by name. The refusal
   text itself is the deliverable, quoted from the test: R2's "not whole on
   this node, and DataFusion on another holder or over shards is not built
   yet" and R4's "no stable split exists". Backed by `llm2.md` §2.2
   Fallback-else-refuse and §6 decision 4, `report.md` ("One rule runs through
   all of it: never a partial number" and the two verbatim refusals).

6. **What a shard does to a question**
   Settles how placement class decides answerability: FULL / SLICE
   (`AZ_NODE_UUID`) / SLICE_UNSTABLE (`RING_HASH`) / ABSENT / LOCAL as seen
   from one node; a pinned shard goes on the df list marked sharded and is
   answered from ClickHouse when ClickHouse has it whole (the answer saying
   so) and refused otherwise; a ring-hash table is on no list at all because
   owners follow the live ring, so ClickHouse's same-named table answers as a
   table of its own and a question needing the PostgreSQL one is refused.
   Backed by `llm2.md` §1.2 (the class table) and §1.5,
   `yt-cluster/df-todo.md` §0.3 (no stable query-time predicate; the ring
   epoch is a cheap fix, not yet designed), `report.md` §What shards change.

7. **Two flows, one switch**
   Settles that `llm_model_route` chooses between a two-call flow - categorize
   over table names only, then generate over one list in one dialect - and
   v1's single call over every list, where the table choice inside the SQL
   *is* the categorization; the route model answers tables, never a target,
   and its JSON is forced by `response_format` with an enum of the lists' own
   names, at most 8, `max_tokens` 128. Backed by `llm2.md` §2 (the flow
   diagram), §2.4, §9.1 (the categorize call: the enum schema, the final
   prompt line added after 3 of ~40 answers came back as whitespace, the one
   retry then the fallback to the single call).

8. **One model per purpose, and why ClickHouse needs its own**
   Settles the per-purpose selector (`route`, `sql`, `ch`, `df`) with its
   fallback chain down to the server's default, carried as a path prefix plus
   a `model` field so an unconfigured cluster behaves exactly as v1; and
   settles why `ch` is a separate model with evidence, not preference: without
   one, XiYanSQL named the ClickHouse table wrong in both tries and the node
   refused, while Qwen2.5-Coder-7B got it right; and `{"sql": …}` as
   `response_format` turned 243 tokens and 68 s of prose into 45 tokens and 14
   s. Backed by `llm2.md` §2.4, §2.5 (the six-call table), §9.2, and
   `agent.md` §Additional models (the recommended set with parameters, RAM and
   the reason for each).

9. **Every statement is checked before a row is read**
   Settles the guard per engine, all of them reading nothing: PostgreSQL plans
   the statement as the caller, read-only; `llm_check_select` requires exactly
   one SELECT with no `FOR UPDATE` and no writing `WITH`; ClickHouse's
   `EXPLAIN AST` root must be one `SelectWithUnionQuery`, so no INSERT, ALTER,
   SYSTEM or SET; DataFusion plans over empty tables before a byte is copied;
   and the df script is a fixed template the node fills with the model's SQL,
   so the model never writes code that runs. One retry with the error text
   appended, then a refusal carrying both statements. Backed by `agent.md`
   §Checks on the generated statement and its closing §Model quality warning,
   `llm2.md` §3.4, §4.5, §9.1 (sql answers checked too in llm2 mode).

10. **Who the statement runs as, and where the rows come from**
    Settles the identity and the read path for each engine: PostgreSQL and the
    df partition COPY run as the caller's role, read-only, the COPY in one
    `REPEATABLE READ` snapshot so the partitions agree with each other;
    ClickHouse runs as a dedicated `SELECT`-only user with `readonly=1` set
    per read; a page is a subquery of at most 10000 rows with `total_rows`, on
    a connection of its own, not one of the pool's; df partition files live in
    a per-question 0700 directory removed after the answer, capped by
    `llm_df_max_bytes`; `column_desc` is always PostgreSQL types, mapped from
    ClickHouse's and from Arrow's. Backed by `agent.md` §In the database step
    4 and the read-only-role note, `llm2.md` §3.5 (the type map), §4.4 (the
    script template and the Arrow map), §4.5, §9.1.

11. **No time limit, and a cancel that reaches the model**
    Settles the deliberate absence of a timeout anywhere except connecting (5
    s extension→ytserv, 10 s ytserv→model service) and the chain a cancel
    travels instead: `statement_timeout` or `pg_cancel_backend` → the
    extension resets the HTTP/2 stream within about a second and the statement
    fails SQLSTATE 57014 → tonic drops the `llm` call → ytserv hangs up on the
    model, or closes the ClickHouse connection and sends `KILL QUERY … ASYNC`
    by `query_id`, or cancels the COPY and SIGKILLs the python subprocess and
    removes its directory. Measured: the model wait ended at 1.0 s, a blocked
    page cancelled 0.2 s after its caller. Backed by `agent.md` §No time
    limits, but a cancel goes all the way (the four numbered steps and the
    logged messages) and its cluster test entries, `llm2.md` §3.5, §4.5, §9.1.

12. **The answer is kept, so the rows ask no model**
    Settles why a question costs one model call and not two: every llm2 answer
    is kept for `llm_cache_sec` (600 s) per (db, role, search_path, question,
    cache version), so the statement a caller was shown is the one its rows
    run - and settles why that is correctness rather than caching, because the
    model is not deterministic: asked the same question three times it wrote a
    different statement the third time. A kept answer is reused only while the
    lists are unchanged; a ClickHouse table that came or went makes the
    question new. Paging after the statement took 0.1-0.4 s against 9-19 s for
    the statement. Backed by `llm2.md` §2.3, §9.1, and `report.md` §Time.

13. **The model box, and the cluster's side of it as rows**
    Settles the deployment that makes pillar 15's "no GPU on every node" true:
    one model host behind Caddy with `require_and_verify` against its own CA,
    llama-server bound to loopback only, every instance at `-ngl 0` so
    dedicated GPU memory stays nearly free (+69 MB idle, +225 MB peak) at the
    cost of 95-110 s for a long answer, and `LLM_SLEEP_IDLE` unloading an idle
    model. The cluster's side is rows: module C for `serve_llm`, `llm_host`,
    the model selectors and the df and cache settings, module K for the client
    CA, certificate and key and for the whole ClickHouse connection as one
    JSON object, all encrypted with the node's app key and K read on every
    question so a change needs no restart. Backed by `agent.md` §How it works,
    §Configuration notes, the two config tables and the `openssl`/`CREATE
    USER` recipes; `llm2.md` §3.3, §7; `vkrinitsyn.github.io/yt/pillars.md`
    pillar 15.

14. **Where the argument fails**
    Concedes, from the sources: the title's "glue" is not a glue - llm2 is
    read-only and translates one question into one read statement, nothing
    orchestrates, writes or configures (`llm2.md` §0); no engine joins across,
    so a question spanning PostgreSQL and ClickHouse is refused rather than
    answered (§2.2); P4 and P5 are not built, so "answered where the data
    lives" fails precisely when the data does not live whole anywhere
    reachable (§9.1, §4.6, blocked on Ballista wheels needing glibc ≥ 2.39 and
    on a ring epoch); the ClickHouse fallback was designed, reviewed and
    documented yet broken on every path that took it until ytserv 0.19.7,
    because no test had a table that reached it (`report.md` §What the test
    found, `llm2.md` §9.1); a seconds-to-a-minute answer on CPU is not an
    interactive surface (`agent.md` §Additional models); revocation has no
    CRL, so dropping one client means a new CA and re-issuing every
    certificate (`agent.md` §Adding a client); and the model is still a model
    - `agent.md` §Model quality shows a sample answer that used a reserved
    word as an alias, named a column that does not exist and counted the wrong
    thing.

15. **What follows**
    Hands the measurement over: chapter 21 takes the graded run (101 of 101
    checks on three nodes, the per-question engine and timing table, the route
    model's 2-of-6 flip between identical calls, the three runs of the day)
    from `yt-cluster-lite/tests/llm/results.md`, and the LABAC guardrail for
    ClickHouse and DataFusion that `yt-cluster/arch1_22.md` records as
    described in signon's README and built later - Design, not code. Also
    points back to chapter 11 for ClickHouse as a shadow cluster and chapter
    12 for DataFusion against a declared topology, which this chapter uses as
    given.

## What no source provides

- No accuracy figure on any question set larger than ten questions. `agent.md`
  §Model quality says outright that `response.sql` is "one sample, not a
  benchmark", and `llm2.md` §2.4 defers model choice to "an evaluation, not a
  decision made here". The chapter can describe the mechanism's guards but
  cannot say how often the mechanism produces a right answer; even chapter
  21's source is one run of ten questions.
- Nothing on scale of the catalog. `llm2.md` §9.1 notes the target's model
  sees the whole list "while that list has at most 30 tables" and the route
  enum caps at 8 names, but no source says what the prompt, the latency or the
  accuracy do at 300 tables or a wide `search_path`. A reader with a real
  schema has no number to plan with.
- No concurrency or capacity figure. No source says how many simultaneous
  `yt_llm` calls one model box serves, what queuing looks like at
  llama-server, or what a second caller sees while a 100 s answer is being
  written. With `-ngl 0` and 4-6 tokens/s this is the first operational
  question and it is unanswered.
- No treatment of the prompt as an attack surface. Table and column comments
  go into the prompt verbatim (`agent.md` step 1), and no source considers a
  hostile comment steering the model, nor whether `[Reference information]` is
  escaped. The "no row leaves the database" rule is stated; the names, types
  and comments that do leave are never discussed as a disclosure.
- No stated position on sending schema metadata off the database host at all.
  The cluster's answer is "the box is yours, on your LAN, behind mutual TLS",
  which is strong, but no source states the rule for a hosted model, and an
  enterprise reader will ask.
- No cost of the checks themselves. Planning as the caller, `EXPLAIN AST` and
  DataFusion's empty-table plan are each asserted to read nothing; none is
  timed, and no source says what the guard adds to the 9-19 s.
- No explain surface for the routing decision beyond `notes`. A caller who
  disagrees with the engine chosen, or with the tables the route model picked,
  has no documented way to see the lists the node used.
- Nothing on questions in any language other than English, although
  `llm/locales` and the book's own mirrored Russian edition make it an obvious
  question.
- No measured case of `llm_df_max_bytes` firing, and no stated behaviour when
  it does: `llm2.md` §4.5 calls it "a disk limit, not a timeout" and stops
  there.
- No procedure for CA replacement on a live multi-node cluster. `agent.md`
  gives the single-host recipe (delete `ssl/`, re-run `prepare`, re-issue,
  `service update`) but nothing covers the K rows on every node during the
  window in which the old CA is already gone.

## In the contract, in no source read

- "LLM as glue" - the chapter's own title. No source supports the model gluing
  subsystems, orchestrating anything, or writing anything. `llm2.md` §0 opens
  with "llm2 is **read-only**" and is explicit that yt has already dispatched
  the data and llm2 changes neither the placement nor the pipelines. The
  supported claim is narrower and should be the chapter's: plain language in,
  one checked read statement out, run where the data is. If the title stands
  it needs a first paragraph that refuses the reading, the way 4.01 refuses
  "therefore the queue is consistent".
- "chosen by where the data lives" holds only where the data lives *whole*
  somewhere the asked node can reach. P4 (DataFusion on another holder) and P5
  (DataFusion across shards) are not built (`llm2.md` §5, §9.1), so for a
  pinned shard the choice is ClickHouse-or-refusal and for a ring-hash shard
  the PostgreSQL table is simply unanswerable. The thesis as written promises
  a routing decision; two of the five placement classes get a refusal instead.
- The thesis's "a DataFusion script" is supported as an artifact but not as a
  portable one. `llm2.md` §4.4 says the `script` in a statement answer is the
  template that copies for itself so it can run as an rppd server function,
  while §9.1 says the built path has ytserv copy the partitions and the
  subprocess only compute. So the script a caller is shown and the code the
  node actually ran are not the same text. The chapter must say that, or the
  thesis overstates what the caller receives.
- Nothing supports a multi-step or agentic use of the model: no source has the
  model calling a tool, reading its own result, correcting itself beyond the
  single documented retry with the error text, or joining across engines
  (explicitly refused, `llm2.md` §2.2).
- No source supports a claim that the mechanism is suitable for an end user
  rather than an engineer. Column names are the model's own and vary between
  runs (`results.md`), the caller must declare the record's types, and the
  caller must hold EXECUTE. That is an engineer's surface, and the plan's
  thesis does not claim otherwise - but the part annotation's "a local
  language model that answers in whichever dialect of SQL the data's location
  demands" reads as more than the sources give.

## On the sources

All four named sources exist and were read in full. Paths, corrected against
the plan's shorthand: `llm/agent.md` is yt-cluster/llm/agent.md (35,068 bytes,
read whole) and `llm/llm2.md` is yt-cluster/llm/llm2.md (40,879 bytes, read
whole) - both under yt-cluster, not in a repo of their own.
`yt-cluster-lite/tests/llm/report.md` is yt-cluster-lite/tests/llm/report.md (13,387
bytes, read whole). `yt/llm.md` is vkrinitsyn.github.io/yt/llm.md (13,780
bytes, read whole) and is the published variant of report.md - near-identical,
differing only in renaming yaxaha/yt-pgxt to "YT Cluster" and cutting the
references to internal design notes from the two refusal quotes; it adds
nothing report.md lacks, so citations should go to report.md with yt/llm.md as
the public link.  Also read, as context rather than as sources:
yt-cluster-lite/tests/llm/results.md and yt-cluster-lite/tests/llm/README.md, to fix the
boundary with chapter 21 - results.md owns the per-question grading table, the
three runs of 2026-09-30 and the anatomy of the shadowing bug, so this chapter
should quote the two refusal texts and the 9-19 s range and leave the
measurement to 21. yt-cluster/df-todo.md §0.3 for the ring-epoch claim
RING_HASH rests on. vkrinitsyn.github.io/yt/pillars.md pillar 15 ("Natural
language to SQL, available today. No GPU on every node - one model box on the
side serves the whole cluster"), the only pillar this chapter answers to;
pillar 16 (MPP) and 17 (ClickHouse) belong to chapters 11 and 12.
yt-cluster/arch1_22.md was grepped: it mentions the LLM guardrail three times,
all saying it is described in signon's README and built later - that is
chapter 21's Design admission and there is nothing else in it for chapter 20.
cap/p4/01-the-glue-moved-into-the-database.md and
cap/p1/16-consistency-as-configuration.md read for house style and section
shape; cap/ru/p1/16 for the register of the Russian titles.  Dating and status
discipline the chapter must carry. `llm2.md` is two documents in one file:
§0-§8 is the plan of 2026-09-28 and §9 is what was built on 2026-09-29, with
§9.1 enumerating where the build differs from the plan. Several §1-§4
statements are superseded and must not be quoted as current: §1.3 describes
ClickHouse as lab12 only, 26.8.4.11, one shard, which §9.3 replaces with three
shards and Keeper on all three; §1.4's "no test fanned out" and "packaging:
none" predate the build; §4.3's `ts_col` is left empty by `placement_report`
and §9.1 says it was not needed on this node. Claims marked *(code reading)*
in `llm2.md` §8 have not been run and are outside this chapter anyway. Version
numbers: the fallback fix is `route::decide_written`, shipped as yt-cluster
0.16.7 / ytserv 0.19.7; `llm2.md` §9.1 once writes "never ran until ytserv
0.19.7" and once "0.19.7", consistent with results.md, but `agent.md`'s lab
section tracks the package number (0.16.7) - use both numbers together or the
reader cannot match the two documents. Status by the book's ladder: P1-P3
**shipped and tested** (164 PASS on three lab nodes 2026-09-29; 101 of 101 in
docker 2026-09-30), the latencies and GPU-memory figures **measured**, the
per-engine guards **shipped**, P4 and P5 **not built**, the LABAC guardrail
**design**. One small unresolved detail: §3.4 specifies `EXPLAIN AST` as the
ClickHouse check while §9's file table credits `llm/ch.rs` with "EXPLAIN AST
and EXPLAIN PLAN" - say "parses and plans it", as report.md does, rather than
naming one statement.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Вызов, и что остаётся за вызывающим
2. Три списка таблиц - по одному на движок
3. Модель получает каталог, но ни одной строки
4. Таблицы выбирает модель, движок выбирает узел
5. Никогда - неполное число
6. Что шардирование делает с вопросом
7. Два сценария и один переключатель
8. По модели на задачу, и почему ClickHouse нужна своя
9. Запрос проверяют прежде, чем прочитана первая строка
10. От чьего имени выполняется запрос и откуда берутся строки
11. Таймаутов нет, а отмена доходит до модели
12. Ответ сохраняется, и за строками модель не спрашивают
13. Модель живёт на отдельной машине, а на стороне кластера - строки
14. Где довод не работает
15. Что дальше
