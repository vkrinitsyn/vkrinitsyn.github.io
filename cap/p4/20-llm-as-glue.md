---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "20"
order: 420
title: "LLM as glue"
permalink: /cap/4/20-llm-as-glue/
---

# 20. LLM as glue

> `yt_llm()` takes a question in plain language and returns rows. The node
> describes its catalog to a text-to-SQL model, never a row, has the model
> write one read statement, and then decides itself where that statement
> runs: on its own PostgreSQL, through DataFusion, or on ClickHouse. The
> deciding input is where the data lives, and a statement that no engine
> here can answer exactly is refused by name rather than answered from part
> of the rows. The chapter covers what the caller still owns, the three
> lists the node offers the model, how the engine is chosen, the checks a
> statement passes before anything is read, the identity it runs as, the
> cancel that reaches the model, and the model box on the side. The reader
> should finish able to set it up, read an answer and its notes, and say
> which questions it will refuse and why.

## The call, and what the caller still owns

The title needs a narrower reading first. Nothing here glues subsystems
together. The language-model path is read-only: it turns one question into
one read statement and runs it where the rows already are. It moves no data,
writes nothing, configures nothing and orchestrates nothing; the placement
the earlier chapters of this part decide is an input to it, never an output.
What the chapter can promise is that narrower thing, checked.

The surface is two functions of the `yt_cluster` extension.
`yt_llm_query(nl, page, size)` returns JSON. It sends the node's `ytserv`,
over the local socket, the question, the current database, the current role
and the schemas of `search_path`. Without `page` and `size` the answer is the
statement, typed by where it will run: `sql`, `ch` or `df`, the last with the
generated script and a partition plan beside it. With either argument the
answer is `data`: one page of the rows, page 0 first, 10 rows unless a size
is given and at most 10000, with `column_names`, `column_desc`, `total_rows`
and the `engine` that read them. `yt_llm(nl)` returns `SETOF record`: a `sql`
statement it runs itself with `RETURN QUERY EXECUTE`, and `ch` or `df` rows
it pages out of the node 10000 at a time. **Shipped**: the functions, the C
side and the node's side are identical in the published 1.21.7 and the
current source, apart from a copyright line.

Four things stay with the caller. The caller chooses what the model sees,
because only tables on the caller's `search_path` are described. The caller
names the record's columns and types in `AS t(...)`, because the column
names are the model's own: on one night the same question about view
duration came back with a column called `total_view_duration` on two nodes
and `total_duration_ms` on the third, with identical values. The caller
needs `EXECUTE`: `yt_llm_query` is revoked from `PUBLIC`, and a role gets
the model only by a `GRANT`. And the caller owns the time limit, as a later
section explains, because nothing on the path sets one.

## Three lists, one per engine

Before it asks anything the node sorts every table it may offer into one of
three lists, by the engine that can answer for it exactly.

| list | members | answered by |
|---|---|---|
| `sql` | tables on the caller's `search_path` this node holds whole: its own unsynced tables, synced tables with every row here, and read-only mirrors | this node's PostgreSQL |
| `df` | tables named in `llm_df_tables` (`schema.table` or `schema.*`), and synced tables this node does not hold whole | DataFusion, in a subprocess on this node |
| `ch` | the tables of the `databases` named in the `K` row `clickhouse`; a `Distributed` table instead of the local tables it spans, materialized views' inner tables hidden | ClickHouse |

The PostgreSQL side is read on every question: the catalog for the tables
the role may select, and the cluster's placement report, chapter 12's
`yt_info('P')`, for where each synced table's rows are. ClickHouse's catalog
is read through `system.tables` and `system.columns` as the read-only user
and kept for `llm_topology_ttl_sec`, 300 s by default; it is read again at
once after ClickHouse refuses a statement. Hiding the local tables behind a
`Distributed` one is what keeps the model off a single shard of ClickHouse,
the same trap a partial PostgreSQL table would be.

Each list is offered only when its engine is ready. The `df` list needs a
python, `llm_df_python`, that imports the `datafusion` package; without one
a table named for DataFusion goes back to PostgreSQL and a table not whole
here is on no list. The `ch` list needs the `K` row and a catalog that reads.
A name in two lists appears once, in the PostgreSQL list: a table that is
whole here and also fed into ClickHouse is answered by PostgreSQL. ClickHouse's
table of that name is kept aside, for the fallback below. **Shipped**, with
the unit tests on the lists and their order passing in the nightly of
2026-12-04 (**tested** at unit level).

With no `df` and no `ch` list there is one engine, and the node asks exactly
as the single-engine version does: one prompt, one call, PostgreSQL out.

## The catalog goes to the model, never a row

The prompt is the model's own template in its schema format, M-Schema, one
`[Database schema]` block per non-empty list: `[DB_ID]` is the database's
name for `sql`, `cluster` for `df` and `clickhouse` for `ch`. A PostgreSQL
table is its columns as `(name:TYPE, Primary Key, comment)` and the foreign
keys between the described tables. A ClickHouse column says `Sorting Key`
instead, because a ClickHouse key is not unique and the model must not
assume it is. Table comments and engine notes go under
`[Reference information]`: use `FINAL` for the current row of a replacing or
collapsing table, aggregate a summing table with `sum()`, read an
aggregating table with the `-Merge` functions, a `Distributed` table is the
whole-cluster view.

What is not in it is the point of the section. No sample values: no row of
any table leaves the database in a prompt. Nor any table the extension owns,
and `yt_config`, `yt_stat` and `yt_alert` are excluded by name as well,
because `yt_config` carries module `K`. **Shipped** - the catalog query
describes `pg_class`, `pg_attribute` and `pg_constraint` and touches no user
table.

What does leave is metadata: the names, types and comments of the tables the
caller may read, sent to the model host. That is a disclosure, and the
cluster's answer to it is where the host is - a box of the operator's own,
reached over mutual TLS, described at the end of the chapter. No source
states a rule for sending the catalog to a hosted model.

## The model picks tables; the node picks the engine

Neither the caller nor the model chooses where a statement runs. The model
does what a text-to-SQL model does, picks tables and writes SQL over them.
The node then extracts the tables the statement reads with the `sqlparser`
crate, PostgreSQL's dialect first and ClickHouse's second, leaving out CTE
names and table functions; ClickHouse SQL that `sqlparser` does not take is
parsed by ClickHouse's own `EXPLAIN AST`. It looks each name up in the lists
and decides:

| the statement reads | the node |
|---|---|
| `sql` tables only | runs it on this node's PostgreSQL |
| `df` tables, with or without `sql` tables, every one whole here | runs it through DataFusion |
| `ch` tables only | runs it on ClickHouse |
| `ch` tables with PostgreSQL ones, ClickHouse having all of them | runs it on ClickHouse, and says so in `notes` |
| `ch` tables with PostgreSQL ones otherwise | refuses: no engine here reads both |
| a `df` table not whole here | has the ClickHouse model write it again when ClickHouse has every table, else refuses |
| a name on no list | refuses, naming it |

A model that writes a block's `[DB_ID]` in front of a name, as in
`clickhouse.events`, is read as meaning the name without it, and an
unqualified name resolves when exactly one table has it. A statement the
ClickHouse model wrote is looked up among ClickHouse's own tables, the
shadowed ones included, so a fallback to ClickHouse runs there and is not
mistaken for the PostgreSQL table of the same name. **Shipped**, and the
routing unit tests passed in the nightly of 2026-12-04.

## Never a partial number

One rule governs every edge of that table. When the chosen engine cannot
answer exactly, the node goes to one that can and says so in `notes`; when
none can, it refuses and names the tables and the reason. It never answers
from one node's share of a table's rows.

The refusals are part of the contract, and the public test grades their
text. A question about button clicks, where the clicks table is a pinned
shard ClickHouse does not have, ends with
`YT-E1404 the statement reads shop.clicks (sharded: each holder has only
its own rows) - not whole on this node, and DataFusion on another holder or
over shards is not built yet`, followed by the design reference and
`ClickHouse does not have shop.clicks`. A question about refunds, a
ring-hash shard ClickHouse does not have, ends with `YT-E1403 the statement
reads what no target here answers: shop.refunds`, and the reason in
parentheses after the name: `sharded by RING_HASH: owners follow the live
ring, so no stable split exists`, with a reference to the design note. A
join of ClickHouse tables with PostgreSQL tables that ClickHouse cannot
answer alone is `YT-E1405`. Both shard
refusals are **tested**: the `llm` suite of nightly run `20261204-133615`
asserted them on each of three nodes, 101 checks, 101 passed, and the same
suite passed 101 of 101 in run `20261204-050027`.

A fallback is visible too. The pinned-shard question that ClickHouse can
answer comes back with the note
`read from ClickHouse, which has every table of the statement:
shop.web_events (sharded: each holder has only its own rows) - not whole on
this node`, and the suite checks for it. **Tested**, same runs.

## What a shard does to a question

A synced table looks different from each node, and the class decides which
list it is on.

| seen from this node | class | list |
|---|---|---|
| not synced | local | `sql` |
| synced, every row here, or a read-only mirror of a shard | full | `sql` |
| sharded by owner (`AZ_NODE_UUID`), rejecting or pinning outsiders | slice | `df`, marked sharded |
| sharded by ring hash (`RING_HASH`), rejecting or pinning outsiders | unstable slice | none |
| routed to other zones | absent | `df` |

A pinned shard has a computable split, but the engine that would run one
statement over every holder at once is **not built**, and neither is
DataFusion on another holder. So a question over a slice is answered from
ClickHouse when ClickHouse has the whole table, and refused otherwise. A
ring-hash shard has no stable split at all, since the owners follow the
live ring, so it is on no list: if ClickHouse has a table of the same name,
that table answers as a table of its own; a question that needs the
PostgreSQL one is refused. The public suite covers all four cases - pinned
in ClickHouse, pinned not in ClickHouse, ring hash in ClickHouse, ring hash
not - on each node. **Tested** in run `20261204-133615`.

## Two flows, one switch

`llm_model_route` chooses between two ways of asking. With it empty the
node makes one call over every list, each in its own block, with one
instruction line: the PostgreSQL blocks are PostgreSQL and may be joined,
and `clickhouse` is ClickHouse, written over its own tables alone. The
tables the model puts into its SQL are the choice, and the node routes on
them.

With a route model set, and more than one list on offer, the node first
asks it a small question: the lists, each table on one line with its
comment and its column names, and the question. The answer is held to JSON
by a schema in `response_format`: `{"tables": [...]}`, at most eight names,
each one an enum member drawn from the lists, at temperature 0 with at most
128 tokens. The route model never answers an engine; the node derives the
engine from the lists those tables are on. An answer that is not JSON is
asked once more, and then the node falls back to the single call over every
list. The target's model then writes the statement over the target's whole
list while it has at most 30 tables, and otherwise over the tables named
plus those one foreign key away. **Shipped**; the prompt and schema unit
tests passed in the nightly of 2026-12-04.

The two-call flow keeps each call small and in one dialect. The single call
is the same request a one-engine node makes, with more blocks in it.

## One model per purpose, and why ClickHouse needs its own

Every call to the model service has a purpose, and each purpose names a
model from module `C`: `llm_model_route` for the categorize call,
`llm_model_sql` for PostgreSQL, `llm_model_ch` for ClickHouse,
`llm_model_df` for DataFusion. They fall back in a chain: `df` and `ch` to
`sql`, `sql` to `llm_model`, and `llm_model` to the service's default. A
call with a model posts to `/<name>/v1/chat/completions` and puts the name
in the body's `model` field; with none, the path is the plain one, so an
unconfigured cluster asks exactly what a one-model cluster asks. A model
name must be a plain name of letters, digits, dot, dash and underscore, and
the node refuses anything else before it calls. **Shipped**.

The answers differ by purpose. PostgreSQL keeps the text-to-SQL model's own
template and sampling - temperature 0.1, top_p 0.8, at most 1024 tokens -
and ends the prompt inside an open SQL fence the answer closes. ClickHouse
and DataFusion answers are forced into `{"sql": "..."}` by a schema, so what
comes back is a statement and not an explanation of one.

The public test runs three models on the model box, all on the CPU:

| purpose | model | from its publisher's card |
|---|---|---|
| categorize | Qwen3-4B-Instruct-2507 | 4.0B parameters; non-thinking mode only |
| PostgreSQL, DataFusion | XiYanSQL-QwenCoder-7B-2504 | text-to-SQL; names SQLite, PostgreSQL and MySQL as its dialects; recommends M-Schema |
| ClickHouse | Qwen2.5-Coder-7B-Instruct | a code-specific model, 7.61B parameters |

All three are Apache-2.0 on their cards. The reason ClickHouse has its own
selector is in the middle row: the text-to-SQL model's publisher lists its
dialects, and ClickHouse is not one of them, while a ClickHouse statement
leans on ClickHouse's own functions. DataFusion runs with its parser in
PostgreSQL mode, so the PostgreSQL model serves it. Which model answers how
well is chapter 21's subject.

## Every statement is checked before a row is read

The model's statement passes a check in the engine that will run it, and
every check reads nothing.

| target | the check |
|---|---|
| `sql` | PostgreSQL plans `SELECT * FROM (<statement>) q` in a read-only transaction, as the caller's role with the caller's `search_path` |
| `ch` | `EXPLAIN AST` must have one `SelectWithUnionQuery` at the root, no table function, every table from the `ch` list; then `EXPLAIN PLAN` |
| `df` | DataFusion plans the statement over the tables registered empty, before a byte is copied |
| `sql`, `df`, in the extension | `yt_llm_query` parses the statement with PostgreSQL's raw parser: exactly one `SELECT`, no row lock, no `WITH` that writes |

A failed check gets one retry: the same model is asked again with the
statement and the engine's error appended. A second failure is a refusal
that carries both statements and both errors. **Shipped**; the planning
check as the caller's role, read-only, and the `EXPLAIN AST` reading both
have unit tests that passed in the nightly of 2026-12-04.

The one-engine path is lighter: its statement passes the extension's parse
and then runs read-only, with no planning check before. **Shipped** - the
`v1` branch of the node's `query`.

DataFusion is the case where code runs, and the model writes none of it. The
script is a fixed template the node fills with the plan and the model's SQL
as a string literal. The model's text is SQL handed to DataFusion, never
Python.

## Who the statement runs as, and where the rows come from

A PostgreSQL page runs on a connection of its own, not one of the pool's, in
a read-only transaction that sets `search_path` and `ROLE` to the caller's
and is rolled back afterwards. The statement is a subquery, so a second
statement or a DML verb is a syntax error; the page is an `OFFSET`/`LIMIT`
over it, and `total_rows` a count. `yt_llm()` runs a `sql` statement itself,
as the caller, with `transaction_read_only` set inside an inner block whose
subtransaction it rolls back on purpose, so the caller's own transaction
stays read-write.

A DataFusion answer copies each table out of PostgreSQL as the caller too:
its role and `search_path`, one read-only `REPEATABLE READ` snapshot, so the
partitions agree with each other. The ranges are chapter 12's
`yt_info('p:')` layout, `llm_df_partitions` of them, default one per core;
a table with no single integer key is read as one partition, and the answer
says so in `notes`. The files go into a directory of the question's own,
mode 0700, under the node's `fs_dir`, removed with the answer. The copy
stops with an error naming the table once it passes `llm_df_max_bytes`,
1 GiB by default. The python subprocess only computes: it has no database
connection, and the app key is removed from its environment. **Shipped**;
the plan, the partition counts and the notes are **tested** in run
`20261204-133615`.

The `script` a `df` statement answer shows is the same template in its
other form, the one that copies the partitions itself so that it can run as
an `rppd` server function. It is not the text the node ran, which had
`ytserv` do the copy. A caller who keeps the script has a portable
equivalent, not a transcript.

A ClickHouse answer reads as the `K` row's `username_ro`, a user with
`SELECT` grants only, with `readonly=1` set on each read and a fresh
`query_id`. `column_desc` is always PostgreSQL types, mapped from
ClickHouse's or from Arrow's, so `yt_llm()` can type the rows.

This is where Part 3's guardrail stands. PostgreSQL's checks for the
caller's role apply to the `sql` and `df` reads, as to any statement of that
role. Nothing adds the LABAC predicate, and every caller with `EXECUTE` sees
ClickHouse through the same read-only user. A model statement running as the
asking subject, with the predicate added and its tables limited to the ones
the subject reaches, is the **design** that chapter 3.01 states as part of
the aim and chapter 3.14 places on the proxy's rewrite. This chapter's code
is consistent with both: it does not build it.

## No time limit, and a cancel that reaches the model

Only connecting has a time limit: 5 s for the extension to reach `ytserv`,
10 s for `ytserv`'s TCP connect and TLS handshake with the model service. A
model on a CPU writes for many seconds and an analytic statement may run for
minutes, so what ends a call is its caller - `pg_cancel_backend`, the
session's `statement_timeout`, or a terminate.

The cancel travels the whole path. The extension notices it within about a
second, resets the call's HTTP/2 stream and fails the statement as
cancelled, SQLSTATE `57014`. Dropping the call in `ytserv` hangs up on the
model, or sends PostgreSQL a cancel for the page's statement - which can
reach nobody else's, since the page has its own connection - or closes the
ClickHouse connection, which with
`cancel_http_readonly_queries_on_client_close` makes ClickHouse stop the
read, followed by `KILL QUERY ... ASYNC` by `query_id`. For DataFusion it
cancels the copy, kills the subprocess and removes the directory.
**Shipped**; the hang-up has unit tests that passed in the nightly of
2026-12-04. The end-to-end cancel checks live in a lab script outside the
nightly, so their recorded results are **asserted** only.

## The answer is kept, so the rows ask no model

The model is sampled, at temperature 0.1 for the statement, so the same
question can come back as a different statement. `yt_llm()` over a `ch` or
`df` answer asks twice, once for the statement and once for each page, and
two model calls could produce two statements. So every answer of the
multi-engine path is kept for `llm_cache_sec`, 600 s by default, at most
256 answers, under the question as asked: the config generation, the lists,
the database, the role, the `search_path` and the question text. The
statement a caller was shown is the one its rows run. A kept answer is used
only while the lists are the same: a ClickHouse table that came or went, or
a table that changed list, makes the question new. `0` keeps nothing.
**Shipped**, with unit tests on the key and the time to live.

The cost difference is the reason it matters. In run `20261204-133615` a
question took 8.4 to 17.8 s to its statement or refusal, and a page of its
rows afterwards 0.1 to 0.4 s: three docker nodes, PostgreSQL 18, ClickHouse
26.9 over three shards, and the three models on one separate host, CPU only.
**Tested** - the timings are the suite's own output for that run.

The one-engine path keeps nothing. `yt_llm()` costs one model call there,
since it runs the statement itself, but a caller who asks
`yt_llm_query(nl)` and then `yt_llm_query(nl, 0, 10)` makes two calls and
can see two statements. **Derived** from the code.

## The model box, and the cluster's side of it as rows

The model is not on any cluster node. One host serves it: `llama-server`
from llama.cpp, bound to loopback only, behind a Caddy proxy whose TLS
client authentication is `require_and_verify` against the box's own CA.
Each additional model is its own `llama-server` on the next loopback port,
reached as `/<name>/` through the same proxy, the same port and the same
client certificates. The instances run with no layers on the GPU, so the
weights sit in system memory, and an idle model can be unloaded and loaded
back on the next request. The test's notes put an answer at seconds and a
long one at about 100 s on that box. **Asserted** - the scripts and their
notes; the public suite checks only that each model answers through the
proxy and that a connection without a certificate is refused, which is
**tested** in run `20261204-133615`.

That is the meaning of the project's pillar "no GPU on every node - one
model box on the side serves the whole cluster".

The cluster's side is configuration rows.

| module | rows | what |
|---|---|---|
| `C` | `serve_llm`, `llm_host` | the switch, and the box as `host:port`, https only |
| `C` | `llm_ca`, `llm_cert`, `llm_key` | the names of three `K` rows, default `llm.ca`, `llm.cert`, `llm.key` |
| `C` | `llm_model`, `llm_model_route`, `_sql`, `_ch`, `_df` | the model per purpose |
| `C` | `llm_df_python`, `llm_df_tables`, `llm_df_partitions`, `llm_df_max_bytes` | the DataFusion runner |
| `C` | `llm_cache_sec`, `llm_topology_ttl_sec` | kept answers, the ClickHouse catalog's life |
| `K` | the CA, the client certificate, the client key | encrypted with the node's app key; the key as an encrypted PKCS#8 |
| `K` | `clickhouse` | one encrypted JSON object: `url`, `db`, `databases`, `username_ro`, `password_ro` |

`K` holds values only encrypted, and the node refuses a client key that is
not. The `K` rows are read on every question, so a new certificate or a new
ClickHouse user needs no restart; the `C` rows take effect when the node
merges a configuration change. The node verifies the service's certificate
against the `K` CA, and the unit tests that a service of another CA is
refused passed in the nightly. **Shipped**.

Revoking one client has no CRL. The box's notes give the procedure: a new
CA, the certificates of the clients that stay issued again, the service
updated, and on the cluster the `K` rows replaced. **Asserted**.

## Where the argument fails

**It is not glue.** One question, one read statement. No source has the
model calling a tool, reading its own result, writing, or correcting itself
beyond the single retry with the engine's error.

**No engine joins across.** A question spanning PostgreSQL and ClickHouse is
answered only when ClickHouse has every table; otherwise it is refused.

**"Where the data lives" holds only where it lives whole.** DataFusion on
another holder and DataFusion across the shards of one table are **not
built**, and a ring-hash shard needs a ring version that does not exist. For
two of the five placement classes the routing decision is ClickHouse or a
refusal.

**The script is not the run.** The `script` in a `df` answer is the
template that copies for itself, not the code the node executed.

**It is not interactive.** The tested range is 8.4 to 17.8 s per question on
a CPU model box, and a long answer is longer. No source says how many
concurrent questions one box serves, or what a second caller sees while a
first answer is being written.

**The catalog has no size figure.** The target model sees a whole list up to
30 tables and the route model eight names at most; no source measures the
prompt, the time or the accuracy at hundreds of tables.

**The guard is a statement check.** Each engine refuses anything but one
read, and PostgreSQL applies the caller's role. ClickHouse is one shared
read-only user, and the subject-level guardrail of Part 3 is **design**.

**Comments travel.** Table and column comments go to the model as written,
along with names and types. No row leaves; the metadata does.

**One-engine answers are not kept and not planned first.** The statement of
the one-engine path is parsed and run read-only, not planned in advance, and
asking for the statement and then its rows asks the model twice.

**The model is still a model.** Every check above decides whether a
statement may run, not whether it answers the question.

## What follows

Chapter 21 takes the measurement: what the 101 checks of the public suite
assert and what they cannot, model quality question by question, and the
guardrail in the title of that chapter, which this one leaves as Part 3's
**design**. This chapter used two earlier ones as given: chapter 11 for
ClickHouse as a shadow of the cluster, its `Distributed` tables and the `K`
row it shares with this path, and chapter 12 for the placement report and
partition layout the `df` target reads. Chapters 3.01 and 3.14 hold the
guardrail this path is designed to be one more client of.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution:

- `yt-cluster-lite/tests` (PolyForm Noncommercial): nightly run
  `20261204-133615`, suite `llm` (101 passed, 0 failed, deb 1.21.11) - the
  model-service checks, the questions S1 to R4 on three nodes, the two
  refusals, the ClickHouse note, the `df` plans and notes, the timings;
  `unit.log` of the same run, the `llm::` tests, all `ok`; run
  `20261204-050027`, suite `llm` (101 passed, 0 failed); `suites.tsv` of runs
  `20261204-175924` and `20261204-080407`, which carry those two logs.
- `yt-cluster-lite/tests/llm/report.md` and `README.md` - the test, the data, the
  three models, the model box and its access.
- `yt-cluster-lite/ytpgc` (MIT): `src/llm.c` (`yt_llm_query`,
  `llm_check_select`), the `[llm]` block of `yt_cluster--1.21.sql`
  (`yt_llm`, the `REVOKE`), `src/grpc_client.c` (`cancel_check`) and the
  connect timeout in `src/yt_cluster.h`.
- The published test report, `yt/llm.md` on this site; the project's pillar
  15, `yt/pillars.md`.
- `signon/README.md` §Architecture, point 4, through chapters 3.01 and 3.14.

Internal, read for mechanism and not reproduced: the node's language-model
module and its catalog, routing, ClickHouse and DataFusion parts; the
configuration defaults and scope list; the error catalogue; the model box's
scripts and notes; the design note of the multi-engine path. The module is
the same at tag `v1.21.7` (published 2026-11-28) as in the current source.

External: the Hugging Face model cards of
`XGenerationLab/XiYanSQL-QwenCoder-7B-2504`, `Qwen/Qwen3-4B-Instruct-2507`
and `Qwen/Qwen2.5-Coder-7B-Instruct`, read 2026-12-05.

Earlier chapters this one refers to: 3.01, 3.14, 4.11, 4.12.

<!-- nav -->
*[&larr; 4.19 Service discovery: DNS](19-service-discovery-dns.md) &middot; [up: Part 4](00-part.md) &middot; [4.21 Measured model quality, and the guardrail &rarr;](21-measured-model-quality-and-the-guardrail.md)*
<!-- /nav -->
