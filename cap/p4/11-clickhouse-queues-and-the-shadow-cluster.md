---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "11"
order: 411
title: "ClickHouse: queues, and the shadow cluster"
permalink: /cap/4/11-clickhouse-queues-and-the-shadow-cluster/
---

# 11. ClickHouse: queues, and the shadow cluster

> ClickHouse enters the cluster by three doors and leaves by none: the node's
> own on-commit sink, an etcd queue whose name is a table, and the `CH`
> client inside a Python function. The first two speak one wire format -
> `INSERT ... FORMAT JSONEachRow`, POSTed to ClickHouse's HTTP interface -
> and keep opposite contracts when ClickHouse cannot take the rows: the sink
> holds a bounded number and drops the oldest, the queue holds everything
> and drops nothing, including a row that will never insert. The chapter's
> second half is the shadow cluster: ClickHouse's own cluster definition
> kept as one configuration row, which every node turns into its own file.
> The reader should finish able to say, for each path, what happens to a row
> when ClickHouse is down, slow or refusing, which node does the insert,
> what one configuration row does and does not set up, and which of it was
> run in the nightly.

## Three paths into ClickHouse, and none of them is a driver

Three mechanisms in this stack write into ClickHouse tables, and none of
them is a ClickHouse client library on the Rust side:

| path | who writes | turned on by | needs |
|---|---|---|---|
| on-commit sink | `ytserv`, Rust, over hyper | the table flag `on_commit_clickhouse`, the node's `serve_clickhouse` | `ytserv-all`, a ClickHouse server |
| `ch:` queue | the `etcds` server, Rust, over hyper | a put on `/q/ch:<table>/p/<key>` | the `clickhouse` build feature, `clickhouse_url` |
| `CH` | a Python function in `rppd` | the node's `serve_clickhouse` | the `clickhouse_connect` package |

The first two put the same request on the wire: a POST to
`/?query=INSERT INTO <db>.<table> FORMAT JSONEachRow`, one JSON object per
line in the body, a `Host` header and, when the URL carries a user, HTTP
Basic authentication. That is ClickHouse's own documented shape for an
insert over HTTP - the beginning of the query in the URL, the data in the
POST body, port 8123 for HTTP. Both use hyper's low-level client directly,
because tonic already compiles hyper in and the HTTP path adds no crate.
**Shipped**, from both modules' code.

The third is chapter 03's: `CH` is a `clickhouse_connect` client bound
beside `DB`, and the function decides what to write. This chapter is about
the first two, which run with no Python and no SQL of the user's on the way.

The sink is part of `ytserv-all`, the build that carries `rppd`; the regular
`ytserv` has the `ch:` queue but no on-commit sink. A table that sets
`on_commit_clickhouse` on a node whose sink is not configured logs a warning
and sends nothing. **Shipped**.

## A producer with an etcd client is the whole pipeline, and the queue's name is the target table

A queue whose name starts with `ch:` or `clickhouse:` is consumed by the
etcd server itself. Its guide, `clickhouse.md` in the `etcds` repository,
puts the claim in one line: a producer with any etcd v3 client is the whole
pipeline. There is no consumer process, no watcher and no database between
the put and the insert; the row is in the table once the insert returns, and
nothing acknowledges it.

```python
import etcd3, json
c = etcd3.client(host="127.0.0.1", port=2379)
c.put("/q/ch:events/producer/1", json.dumps({"id": 1, "source": "etcd"}))
```

The name after the prefix is the target:

| queue | inserts into |
|---|---|
| `/q/ch:events/...` | `` `<clickhouse_db>`.`events` `` |
| `/queue/clickhouse:events/...` | the same |
| `/q/ch:analytics.events/...` | `` `analytics`.`events` ``, whatever `clickhouse_db` says |

The table part is trimmed and quoted with backticks, an embedded backtick
doubled; `ch:` alone, with no table, is an ordinary queue. An empty
`clickhouse_db` means `default`. The producer key is chapter 07's,
`/q/{name}/p/{key}`, with `{key}` a message id for the producer's own logs.
**Tested**: the crate's unit tests for the name forms, the target, the URL
forms and the Basic header, and its in-process queue tests - a put landing
in its table and leaving the queue, `db.table` in the name winning over the
configured database - passed in the public CI run 47381468400 of
2026-12-04, built with all features.

The value is one JSON object whose fields are the table's columns, read the
way `JSONEachRow` reads them. ClickHouse's format documentation states that
fields with unknown names are skipped when
`input_format_skip_unknown_fields` is set to 1; with it off they are
refused, for the user the URL names. A column the object leaves out takes
its default - **asserted** from the guide; the ClickHouse format page read
for this chapter does not say it.

The feature is off by default in the crate and on in YT Cluster: `ytserv`'s
default build turns on its own `clickhouse` feature, which turns on the
`etcds` one. `etcds` 0.25.2, the version the CI run above built, is on
crates.io with the feature. **Shipped**.

## The node that inserts is the first producer's, until it goes away

Chapter 07 gave every queue one dispatcher, claimed through the replicated
key `/q/{name}`: a node hosting a consumer claims at once, a node with only
a producer claims only a queue no one holds. A `ch:` queue has no consumer to
pull the dispatcher towards it. Its dispatcher is therefore the node of the
first producer that found the queue unclaimed, and it moves only when that
node goes away - at the next put from somewhere else. Only that node holds
the queue's messages and inserts them; every other node forwards its
producers' puts and keeps nothing. **Shipped**, from the guide.

The consequence for configuration: `clickhouse_url` and `clickhouse_db`
belong on every node that may become the dispatcher, not only on the one
that is today. Both are read at every insert, so a reconfigure takes effect
at the next batch. A reconfigure with an empty `clickhouse_url` keeps the
previous endpoint, so the queues stay on until the node restarts. With no
endpoint at all, a `ch:` queue drops nothing: its messages stay queued and
each wake-up logs a warning that the queue targets ClickHouse with no
`clickhouse_url` set. **Tested**: `without_a_url_the_messages_wait` and
`a_reconfigure_sets_the_endpoint_and_an_empty_one_keeps_it`, run
47381468400.

In YT Cluster the node hands its embedded `etcds` the URL only when
`serve_clickhouse` is on, with any password filled in from the secret store,
and it needs the node's etcd served. Taken with the rule above, turning
`serve_clickhouse` off sends an empty URL, which keeps the old one: the node
keeps inserting its `ch:` queues until it restarts. **Derived** from the
`etcds` guide and the code that builds the reconfigure; no test covers the
pair.

## The `ch:` queue holds everything, including the message that will never insert

On each wake-up - a put, a delete, a watcher registration - the dispatcher
sends every message it holds for the queue as one request. A 2xx removes
that batch; a message put while the request was in flight waits for the
next one. Connection refused, no answer within 30 s of sending, or any
non-2xx removes nothing, and the warning carries ClickHouse's own reason
from the response body. One fresh connection per batch, no keep-alive.

What to rely on, in the guide's terms:

| property | the `ch:` queue |
|---|---|
| order | oldest first within a batch; across producers on different nodes, the order the dispatcher received them |
| delivery | at least once while the dispatcher lives: a batch written whose answer was lost is sent again |
| a put while the dispatcher is unreachable | broadcast; every node keeps a copy, and every node with `clickhouse_url` set inserts it |
| durability | memory only; a restart of the dispatcher loses the queue |
| retry | no timer: a failed batch goes again at the next wake-up, which is the next put |
| a row that does not parse or fit | ClickHouse refuses the whole request, the batch keeps every message, and every later batch carries the bad line again |
| an empty value | never sent and never removed |
| size | no limit: after a long outage the batch is everything queued, in one request |

**Tested** for the refusal kept and resent oldest first with the next put
(`a_refused_batch_is_kept_and_retried_on_the_next_put`) and for the empty
value (`an_empty_value_is_neither_sent_nor_dropped`), run 47381468400. The
broadcast duplicates, the lost-answer resend and the unbounded batch are
**shipped** as the guide states them; no test read exercises them.

Two of these rows decide how the queue is used. If producers stop while
ClickHouse is down, the rows wait until something is put again. And one bad
row stops the queue for good: nothing removes it, and every batch after it
fails on the same line. The guide offers two ways out - validate before the
put, or let ClickHouse skip bad lines with `input_format_allow_errors_num` or
`input_format_allow_errors_ratio` for the URL's user - and for duplicates, a
message id in the row and a `ReplacingMergeTree` ordered by it. ClickHouse's
own documentation for that engine says deduplication happens only during a
merge, at a time that cannot be planned, and that the engine does not
guarantee the absence of duplicates; a query that must not count a row twice
still has to deduplicate itself.

## The sink drops rather than grows: `clickhouse_queue` is a ceiling, not a target

The on-commit sink is the bounded half of the plan's contract. A committed
row reaches it on the node's internal loop - the same loop that drives
elections - and is handed to a batching task with a non-blocking
`try_send`, so the commit path never waits on ClickHouse. The code's
comment states the trade: a full queue means ClickHouse cannot keep up, and
dropping analytics rows is preferred to stalling the cluster. Nothing is
propagated back either: a sink error never fails a transaction that has
already committed. **Shipped**.

`clickhouse_queue`, default 10,000, bounds the rows in two places, and each
drops differently:

| where | full means | what goes |
|---|---|---|
| the hand-off channel, `clickhouse_queue` rows | the batching task is busy, inside an insert | the new row |
| the held rows, `clickhouse_queue` rows | rows waiting for their insert or for a retry | the oldest row of the table the new row is for, or else of the fullest table |

Both drops are counted as "dropped on a full queue". The node reports the
sink's counters in one line of `yt_info('E')`, row `clickhouse`: rows
inserted, dropped on a full queue, lost with a failed insert, held for a
retry, and inserts tried again. **Shipped**; the eviction rule is
**tested** by `held_rows_keep_their_order_and_their_cap`, and the
non-blocking hand-off by `batcher_groups_by_target_and_flushes_on_deadline`,
both in nightly run 20261204-050027, suite `unit`. That the two places
together can hold up to twice `clickhouse_queue` rows is **derived** from
the code; no source states it.

## Retried, lost, dropped: the sink's three failures, and thirty seconds to insert

Every failed insert is sorted into one of two kinds by its cause:

| failure | the rows |
|---|---|
| connection refused, TLS or handshake failure, no answer in 30 s, a 5xx, a 408 or a 429 | held, in order, ahead of what came after them; tried again after 1 s, doubling to 60 s |
| any other 4xx - 400, 401, 403, 404, 413 among them | not retried, counted lost |
| any failure while the sink is stopping | counted lost |

The reasoning in the code is that a 4xx means a row or the table itself is
wrong, so the same body would be refused again. While rows are held for a
retry, new rows join them and the whole set goes as one insert when the
wait is up. The first failure logs a warning naming the table, the row count
and the next attempt; repeats log at debug; the first success after them
logs how many attempts failed. **Tested**: `a_client_error_is_not_retried`
for the classification, and
`a_failed_insert_is_tried_again_and_its_rows_arrive_in_order` - a 503, then
the held rows and one that arrived during the wait landing in one body, in
order - nightly run 20261204-050027, suite `unit`.

One insert gets 30 s from the connect to the end of the reply. A ClickHouse
that accepts the connection and never answers would otherwise hold the
batching task, the channel would fill, and every later row would be
dropped. A timed-out insert is treated as retryable: its rows are held, not
lost. **Tested**: `post_gives_up_on_a_clickhouse_that_never_answers`, same
run, asserts the timeout's message and that it is marked for retry. The
module's comment above that constant says a timed-out insert's rows are
lost; the code holds them, and this chapter follows the code.

Everything here is memory only. The held rows go with the process when
`ytserv` stops.

## Insert-only, and the table the sink will not create

The sink sends inserts and nothing else. A `DELETE` has no row to insert and
a `TRUNCATE` is not a row event, so neither is sent; removing rows from the
ClickHouse side is that table's own retention, a TTL, not the sink's job. An
`UPDATE` lands as a new row, so a reader who wants the latest version per
key chooses a `ReplacingMergeTree` and its caveat above. **Shipped**.

The JSON keys are the PostgreSQL column names, the whole row: the key
columns and the rest are read from the two halves the commit carries, and
values are JSON values, not SQL literals, so a string is not quoted twice.
The target is `<clickhouse_db>.<table>`; an empty `clickhouse_db` falls back
to the PostgreSQL schema name, so `public.t` lands as `public.t`.
`clickhouse_db` is a database-scoped setting, so a users database may name
its own ClickHouse database, and an override set empty means the schema
again. **Tested**: `empty_db_mirrors_the_postgres_schema` and
`values_are_json_not_sql`, nightly run 20261204-050027, suite `unit`.

The sink issues no DDL. ClickHouse must already hold a table whose columns
match, and a missing or mismatched table is a 4xx, which the previous
section counts as lost. The topology test `94_clickhouse.sh` in
`yt-cluster-lite/tests` states it as a heading - the sink does not create the
table - and creates `ch_t` in ClickHouse before it points the cluster at it.

The nightly shows insert-only from outside. The test commits three rows and
waits for at least three in ClickHouse; the log of each run read counts four:
"all 3 committed rows reached ClickHouse (4)". Before those three, the
fixture's writability probe inserts a row with a negative id into the same
table and deletes it again. The insert reached ClickHouse; the delete was
not sent. **Derived** from the script, its fixture and the logs of runs
20261204-175924, 20261204-080407 and 20261204-050027.

## Batching is the only performance knob, and the real limit is fan-in

Three settings shape the sink's traffic, all cluster-scoped:

| setting | default | meaning |
|---|---|---|
| `clickhouse_batch_rows` | 1000 | flush once this many rows are held |
| `clickhouse_batch_ms` | 200 | or this long after the first row of a batch, whichever comes first |
| `clickhouse_queue` | 10,000 | the bound of the previous sections |

A flush sends one POST per target table, however many rows it holds, on a
fresh connection with no keep-alive. The code gives the reason for
batching: a POST per row costs a TCP connect and an HTTP handshake each
time, and `JSONEachRow` takes any number of rows in one body. The sink and
its batching task are built once, when the node starts, so a change to these
settings, to `clickhouse_url` or to `serve_clickhouse` takes effect at the
next restart of the node. **Shipped**, from the code; the topology test
writes the settings and restarts every node before it checks the sink. These
settings appear in no prose document of the product.

ClickHouse's insert guidance gives the other side of the trade: each insert
creates a storage part on disk, the recommendation is batches of at least
1,000 rows and ideally 10,000 to 100,000, and many small synchronous inserts
lead to poor query performance and "too many parts" errors. The sink's
1000 rows meet the lower bound only when a table is busy enough to fill a
batch inside 200 ms; a quiet table flushes whatever 200 ms gathered.

The scaling concern is fan-in, not fan-out. The sink has no peer graph: each
node posts to `clickhouse_url` on its own. For a table that fills fewer than
1000 rows in 200 ms, a node flushes at most about five times a second, so a
thousand such nodes send about 5000 inserts a second, which is a thousand
independent streams of parts for the merge tree to reconcile. **Derived**
arithmetic; no measurement of the sink's throughput, latency or part count
exists in any source read. Making fewer, larger parts is left on the
ClickHouse side, where its documentation offers asynchronous inserts that
move batching into the server.

## The shadow cluster is a row: `cluster.xml` inside `yt_config`

ClickHouse defines its clusters in its server configuration, under
`<remote_servers>`, and its documentation says that definition cannot be
given dynamically: it has to be in a config file. YT Cluster keeps that file
as one configuration row and writes it out on every node:

| what | where |
|---|---|
| the cluster, verbatim | module `C` row `clickhouse_cluster`: the drop-in as ClickHouse reads it, `<secret/>` left empty |
| its inter-server secret | module `K` row `clickhouse`, field `cluster_secret`, encrypted like every `K` value |
| the file each node writes | `clickhouse_cluster_file`, default `/etc/yt-cluster/clickhouse/yt-cluster.xml`, mode 0640 |
| what ClickHouse reads | `/etc/clickhouse-server/config.d/yt-cluster.xml`, a link to that file |
| the outcome on a node | `yt_info('E')`, row `clickhouse_cluster`: `written`, `unchanged`, `refused: ...` or `off` |

At start, and whenever `clickhouse_cluster`, `clickhouse_cluster_file` or
the `K` row changes, the node:

1. **parses the XML.** A root other than `<clickhouse>` (or `<yandex>`), no
   `<remote_servers>`, no cluster in it, an empty `<secret/>` with no
   `cluster_secret` to fill it, or text that is not well-formed - a comment
   holding `--` is enough - is refused and logged, and the last good file
   stays;
2. **fills each empty `<secret/>`** from the `K` row; a secret written in
   the row itself is kept;
3. **adds this node's `<macros>`**: the cluster, the shard - the position of
   the first shard, in the first cluster, whose `<host>` is this node's
   address or host name - and the replica. A row with its own `<macros>`
   gets none added;
4. **writes the file** only when its text changed, through a temporary file
   and a rename, so ClickHouse never reads half of it.

The row's own text, comments and layout included, is kept byte for byte;
the edits are made in place. **Tested**: `ch_cluster::tests` - the secret
filled and the macros this node's, a node in no shard getting none, a
broken row refused, the file written only on a change and at 0640 - five
tests in nightly run 20261204-050027, suite `unit`.

The secret is what ClickHouse's `Distributed` engine uses between servers:
its documentation describes it as an inter-server per-cluster secret, with
which distributed queries are validated on the shards, and without which no
authentication is performed.

ClickHouse's documentation says the server tracks its config files and
reloads users and clusters on the fly, without a restart. The product's
own documentation says the same of `macros`; the ClickHouse page read here
names only users and clusters, so the `macros` half is **asserted**. Keeper
membership and listen addresses - `keeper.xml`, `zookeeper.xml`,
`listen.xml` - stay per-node files.

The edit is made on the leader; a follower refuses it with "This
configuration update require call from cluster leader". Whether the row then
reaches every node depends on the next section.

## What a synced `yt_config` requires

The row reaches every node only because `yt_config` is itself a synced
table: a sync trigger and an `A` row for `public.yt_config`, installed by
`ytctl --config-trigger`, which is off by default. A configuration table
replicated by the same machinery as user tables has requirements a user
table does not, and the product keeps each of them:

| requirement | how it is kept |
|---|---|
| the node's runtime rows (`term`, `single`, `leader_uuid`, `least`, `reshape_run`) stay local | written with `session_replication_role = replica`, so a follower's write is not refused as a leader-only change and the leader's backup position does not land everywhere |
| recon does not compare those rows | the `A` row carries a filter that excludes them |
| an edited row takes effect | an `UPDATE` sends its key and changed columns only, so the origin adds `name` and `module` from the row |
| a row that arrives by apply takes effect | a node outside the commit's party applies the setting, not only the row |
| a change of several rows arrives whole | an apply reads one answer per row from the database side |
| the same ids on every node | the key is a local `serial`, so the rows carry the same ids everywhere and each node's sequence has its own range, `INCREMENT BY 10` from 100 plus the node |

**Shipped**, from the product's document on the row; the one requirement
with a unit test read is the `UPDATE` without its id taken as a
configuration change
(`yt_config::tests::a_value_update_without_its_id_is_a_config_change`,
nightly run 20261204-050027, suite `unit`).

One property is not a requirement but the nature of the thing: a mirrored table has
no per-node rows. With `yt_config` synced, a row written for one node - a
`serve_rppd`, a function registration - is every node's.

## What the lab actually runs, and what "one click" covers

The product's list of pillars has one for this chapter: "ClickHouse in one
click", one command that sets ClickHouse up as a shadow cluster for
analytics data. What the command does is `ytctl --clickhouse`:

| step | what it does |
|---|---|
| install | ClickHouse from its signed apt repository, pinned to the machine's architecture, with `CLICKHOUSE_SKIP_USER_SETUP=1` because the server package's postinst asks for a password on its own prompt and hangs a non-interactive apt run; the service started |
| node list | a `zookeeper.xml` drop-in listing every node of the cluster, byte-identical whoever writes it; the ensemble side - `<keeper_server>`, server ids, raft ports - is left to the operator |
| cluster file | the directory `ytserv` writes into and the `config.d` link to it, with an empty drop-in first so the link never dangles |

An existing ClickHouse is not reinstalled, an operator's own files are kept
unless forced, and `--purge` does not remove ClickHouse or its data.
**Tested** as code: the `actions::clickhouse` unit tests - the repository
line signed and pinned, the node list, a dry run touching nothing, the
manual steps covering every automated one - passed in nightly run
20261204-050027, suite `unit`; no run of the install on a host was read.

The project's three-node lab runs more than the command makes. Its
ClickHouse is a cluster `yt` of three shards, one per node, with an embedded
Keeper ensemble on all three. Each table is `<name>_local`, a `MergeTree`,
on every node, plus `<name>`, a `Distributed` table over them sharded by a
hash of its sorting key - so the sink, the etcd queue and `rppd` keep
writing to the names they already had, and ClickHouse splits the rows. The
drop-ins `listen.xml`, `keeper.xml` and `zookeeper.xml` beside
`yt-cluster.xml` are per-node files. The language model of chapter 20 reads
it through a user with `SELECT` grants only, each node from its own server,
and a read of a `Distributed` table fans out to all three. **Asserted**,
from the product's notes on the lab; no run log of that layout was read.

So one command installs ClickHouse and wires it to the configuration row;
the row then distributes `remote_servers`. The Keeper ensemble, the listen
addresses and the `Distributed` tables are the operator's. No source shows
one command producing a sharded, replicated ClickHouse.

## Two secrets, and neither is a setting

Two credentials touch ClickHouse, and both live outside the replicated
settings.

The inter-server secret is the field `cluster_secret` of the `K` row
`clickhouse`: a JSON object encrypted with the app key, like every `K`
value, that also holds the language model's read-only ClickHouse user. Each
node opens it to fill the `<secret/>` of its own file, which is why that
file is mode 0640, group `clickhouse`.

The sink's and the queue's login is `clickhouse_url`, which carries the user
only. A password written into it is refused where it is used: the node logs
the refusal, raises an alert once, and does not use ClickHouse.
`clickhouse_password_secret` names a secret-store entry, and the node puts
that password into the URL in memory as the `ch:` queues and the sink log
in. `rppd` gets `clickhouse_url` without a password, as chapter 03 showed.
**Tested**: `url_secret::tests` - `clickhouse_takes_its_password_from_the_store`
and the userinfo checks - nightly run 20261204-050027, suite `unit`. Part 3
chapter 05 has the rule for every URL setting.

The wire under the login differs by path. The `etcds` queue uses only the
host and port of its URL and connects in plain HTTP; userinfo becomes HTTP
Basic authentication on that connection. The sink accepts `https://`: TLS,
the system's CA store, the host name checked, port 8443 by default.
**Tested** for the sink's URL forms (`an_https_url_is_tls`, nightly run
20261204-050027, suite `unit`) and the queue's (`url_forms_and_basic_auth`,
run 47381468400); no run read connects either over TLS to a real server.

## What is tested here, and what the tests do not claim

| check | covers | run read | status |
|---|---|---|---|
| `topology/94_clickhouse.sh` | ClickHouse answers from a node; three committed rows reach the table with a value intact; a Python function writes through `CH` | nightly 20261204-175924, -080407 and -050027, suite `topology-py`: 11 passed, 0 failed each | **tested** |
| `etcds` `clickhouse::tests`, `queue_tests` | the queue: name forms, target, URL forms, Basic header, request shape, refusal kept and resent, empty value, no URL, reconfigure | e2e run 47381468400, all features: 15 passed | **tested** |
| `ytserv` `state::clickhouse` tests | the sink: URL forms, target, JSON values, retry classes, eviction, timeout, retry order | nightly 20261204-050027, suite `unit`: 13 passed, 1 ignored | **tested** |
| `ytserv` `ch_cluster` tests | the configuration row rendered and written | same run: 5 passed | **tested** |
| `pipeline/etcd_ch_queue_test.py` | 200 messages through a `ch:` queue counted in the table | recorded in the pipeline README, no log read | **asserted** |

Three limits come with the table. The topology script declares itself a
smoke test: whether the path is wired, not whether any analytic is correct,
with three rows. The `etcds` queue tests run only with the crate's
`clickhouse` feature, which is not a default, so the nightly `deps` suite,
built with default features, does not run them; the public CI run does.
And the sink's ignored test is the only one written against a live
ClickHouse; nothing read here inserts through the sink under load, fills
`clickhouse_queue`, or times out against a real server.

The `CH` binding cannot be a package dependency: `clickhouse_connect` is on
PyPI only, not in the Ubuntu archive, so the topology test installs it with
`pip3` before the Python half, and the product documents `CH` as optional.

## Where the argument fails

**"ClickHouse integration" is not one guarantee.** The two Rust paths keep
opposite overflow contracts. The sink drops rows - the newest at a full
channel, the oldest at a full hold - and counts them; the queue drops
nothing and will instead carry one bad line forever. The plan's "bounded
queue that drops rather than grows" is true of the sink and false of the
`ch:` queue, whose guide says twice that it has no size limit and drops
nothing.

**Neither path is durable.** Both hold rows in memory: the sink's go with
the process, the queue's with the dispatcher. At least once is the queue's
ceiling, and the sink's a retried insert whose answer was lost after
ClickHouse wrote it lands twice. Exactly once is claimed nowhere.

**The retry classes rest on a status ClickHouse may not send.** The sink
treats any 4xx other than 408 and 429 as a bad row, not retried, and any 5xx
as retryable. ClickHouse's HTTP documentation says an error returns the 500
response code with the description in the body. If a malformed row comes
back as a 500, the sink holds and retries it until the cap evicts it; no
run read records which status a refused row actually gets. The same
documentation warns that an HTTP 200 does not by itself guarantee that a
query succeeded, and both paths take a 2xx as a landed batch.

**Nothing reconciles the shadow with its primary.** No source offers a row
count check between a PostgreSQL table and its ClickHouse copy, a staleness
bound between a commit and its ClickHouse row, or a migration story when a
PostgreSQL column is added and the ClickHouse table is not: the insert then
fails with a 4xx and its rows are counted lost. The mechanism is documented;
a shadow-cluster contract is not, and this chapter does not supply one.

**The knobs are documented only in code.** `serve_clickhouse`,
`clickhouse_batch_rows`, `clickhouse_batch_ms` and `clickhouse_queue` appear
in no prose page of the product, and a change to them waits for a restart.

**Nothing is measured.** No source gives the sink's throughput or latency,
a `ch:` queue's memory under an outage, the largest batch it has sent, or
the request size at which ClickHouse would refuse it.

## What follows

Chapter 12 plans against the declared topology with DataFusion instead of
inserting into it. Chapter 18 decides where data should live between PostgreSQL,
ClickHouse, Mongo and S3, and what each store keeps and for how long; this
chapter's insert-only sink leaves that to a TTL. Chapters 20 and 21 are the
language model writing ClickHouse SQL against the tables this chapter's shadow
holds, through the read-only user in the same `K` row as the cluster's secret.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (the `etcds` repository, version 0.25.2,
commit `9cffb8e`; crates.io lists 0.25.2 with the `clickhouse` feature):

- `etcd/clickhouse.md` - In short, The queue name is the target,
  Configuration, How a batch goes out, Delivery: what to rely on, Which node
  inserts, Tests.
- `etcd/src/clickhouse.rs` - the request, the 30 s limit, the URL forms;
  `clickhouse::tests` and `clickhouse::queue_tests`.
- `etcd/Cargo.toml` - the `clickhouse` feature, not in `default`.
- CI: e2e run 47381468400 of 2026-12-04, `cargo test --all-features`
  (`gh run view 47381468400 -R vkrinitsyn/etcd --log`) - the 15
  `clickhouse::` tests passed.

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/94_clickhouse.sh` - the header's table, The sink does not create
  the table, the three-row and `CH` checks; `topology/env.sh`
  `wait_writable`.
- Nightly runs `20261204-175924`, `20261204-080407` and `20261204-050027`,
  suite `topology-py` - `94_clickhouse.sh` 11 passed, 0 failed, four rows
  counted for three committed.
- Nightly run `20261204-050027`, suite `unit` - the sink's, the
  configuration row's, the URL secret's and `ytctl`'s ClickHouse unit tests.
- `pipeline/README.md` - Direct route: etcd queue straight into ClickHouse.

Public: `vkrinitsyn.github.io/yt/pillars.md`, pillar 17.

Internal, read for mechanism and not reproduced: `ytserv`'s on-commit sink,
its configuration rows and scopes, its URL secret handling, its feature
report and its writer of the cluster file; `ytctl`'s ClickHouse install
action; the product's document on `cluster.xml` in `yt_config`; its notes
on the lab's ClickHouse and the language model's `K` row; its scaling notes
on fan-in; its configuration reference on `clickhouse_db`.

Earlier chapters this one refers to: chapter 03 (`CH`, the URL handed to
`rppd`), 05 (no breaker or shaper outside `rppd` functions), 07 (the
dispatcher, the producer key, memory only), Part 3 chapter 05 (a password
is never a URL setting).

External, each from ClickHouse's own public documentation, read
2026-12-04:

- Interfaces, HTTP - ports 8123 and 8443, an insert as a POST with the query
  in the URL, HTTP Basic authentication, 500 with the reason in the body, a
  200 that does not guarantee success.
- Formats, `JSONEachRow` - unknown fields and
  `input_format_skip_unknown_fields`.
- Best practices, Selecting an insert strategy - a part per insert, batches
  of at least 1,000 rows, "too many parts", asynchronous inserts.
- Configuration files - `config.d` merged, users and clusters reloaded
  without a restart.
- Table engines, `Distributed` - stores no data, the sharding key, the
  inter-server secret, clusters only in the server config.
- Table engines, `ReplacingMergeTree` - deduplication only during merges,
  no guarantee of no duplicates.

<!-- nav -->
*[&larr; 4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents](10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents.md) &middot; [up: Part 4](00-part.md) &middot; [4.12 MPP: DataFusion against a declared topology &rarr;](12-mpp-datafusion-against-a-declared-topology.md)*
<!-- /nav -->
