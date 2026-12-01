---
published: false
---

# Part 4 - what it comes to

*Not book content.* What the part comes to, measured against the section 3
floor of 500 K characters of prose, with each chapter outlined independently
from its own sources before the totals were added up. The per-chapter
reasoning is in `CC_outline.md` beside each chapter.

The chapters project **578 K characters across 21 chapters**, averaging 28 K.
Against the 500 K floor the audit's verdict is **short**, and the arithmetic
is below: a projection is not a realisation, and Part 1 realised about 0.71 of
what it planned.

The 21 projections sum to 578,500 characters (average 27,548), which clears
the 500 K floor on paper by 15.7% - but no realisation rate available supports
that number. Part 1 finished at 692 K across 30 chapters, 23.1 K realised
against a 30-35 K plan, a ratio of 0.71; applied to these projections Part 4
lands at 411 K, and even the flat substitution of 23.1 K per chapter gives 485
K, 15 K short. The one hard Part 4 data point is worse: p4/01 is already
written at 15,811 characters against this audit's 29,000 projection (54%) and
shipped 9 content sections where the outline lists 14. The cause is visible in
the audits and is not a writing-effort problem: 20 of the 21 report that no
measurement exists for the thing the chapter is about, so only 4.17 can carry
an R3 conditions table, where Part 1 had cluster-test1/2/3's microsecond
accounting, the Jepsen 51 and 100 topology checks feeding its longest
chapters. Treat 578.5 K as the optimistic ceiling and ~430-480 K as the
expected landing.

## Chapters their sources cannot fill

- 4.08 Key to queue to Python, with no SQL on the way - 24 K and self-declared
  thin. Its contracted thesis word is 'measured' and the measurement does not
  exist in any source (BENCH.md's own first line says the matrix has not been
  run); two of its sections duplicate 4.07, and it cannot keep the promise
  4.01's published prose already made on its behalf.
- 4.12 MPP: DataFusion against a declared topology - 23 K, the lowest
  projection. The placement surface is published-but-unconsumed (the one e2e
  test never reads `P`, runs every partial on the leader), nothing enforces
  the stability window, no measurement exists in either direction, and its
  most interesting narrative is already published as Part 1 ch 19.
- 4.19 Service discovery: DNS - 24 K. No test exists at all (32_dns.sh is in a
  plan and absent from the 73 scripts), so all three timing claims are
  unprintable under R3; three of the source docs' own statements (line count,
  round-robin, CNAME re-pointing) must be refuted rather than reported; and
  the plan's thesis ('what the cluster expects of the network') is broader
  than the two sources, which are about name resolution only.
- 4.21 Measured model quality, and the guardrail - 24 K. Half the title is one
  paragraph in signon/README.md with no schema, interface, test or date; five
  of its sections duplicate 4.20; and one of its two named sources contributes
  two lines about the LLM.
- 4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3 - 24 K across four
  named stores of which one source (osi_watermark.md) contributes zero
  content, the thesis's 'watermark' does not exist in the subject at all,
  Mongo-as-store is unbuilt, and ClickHouse belongs to 4.11. It is a two-store
  chapter wearing a four-store title.
- 4.04 Testing a function, and `test(level)` - 26 K. The contracted word
  'discipline' has no process behind it (nothing gates a failing deploy), its
  own check script has no recorded pass, no timing exists for a check, and the
  chapter's best argument - a regression the feature caught - does not exist
  in any source.
- 4.13 Embedded configuration: SQLite and Turso - 27 K nominal, but its single
  named source is declared replaced or wrong in seven sections by yt-lite.md
  §15, its framing ('embedded configuration') appears in no source, three of
  its mechanisms are also owned by 4.14 and 4.15, and its rig produced no
  recorded run, so R3 cannot be satisfied anywhere in it.
- 4.05 Cadence, circuit breaker, traffic shaper - 27 K, and the one chapter
  whose audit says outright that the projection is below target for want of
  numbers: no latency, throughput or convergence figure for any of the three
  mechanisms, roughly half its status facts rest on an internal document R4
  forbids reproducing, and the plan's source list omits the specification for
  the mechanism in its own title.

## Sections two chapters both claim

- At-least-once delivery and acknowledgement-as-delete is narrated four times:
  4.01 'Delivery is at least once, and these are the shapes that make it so',
  4.07 'The acknowledgement is a delete, and it belongs after the commit' +
  'Where at least once comes from', 4.08 (inherits it), 4.09 'The
  acknowledgement is the consumer's commit, not its receipt'. Owner: 4.07.
  4.01 keeps one contract line, 4.09 keeps only the contrast with the watch
  edge.
- Memory-only, nothing survives a dispatcher restart: 4.01, 4.06 'The
  key-value store is memory only', 4.07 'What the queue does not keep: memory
  only, no replay, no caps', 4.09 'A stored message waits - in one node's
  memory', 4.10 (derived note), 4.11. Six chapters. Owner: 4.06 for the store,
  4.07 for the queue; the other four cite.
- Leases, locks and cluster sequences: 4.01 'Leases, locks and sequences are
  the one part the cluster lends its leader to' and 4.06 'One node decides
  leases and locks' + 'Cluster sequences without a new service'. Same material
  twice. Owner: 4.06.
- Prefix and zone scoping of replication: 4.01 'Replication is a broadcast,
  and it is scoped by prefix and zone' and 4.06 'A key's reach is
  configuration, not convention'. Owner: 4.06.
- The `/secret/` loopback read-only mirror: 4.03 '`/secret/` cannot be reached
  through `ETCD`, and that is the design' and 4.06 'Two prefixes under which a
  key is not a key'. Owner: 4.03 for the binding and the refusals, 4.06 for
  one line of prefix policy.
- No sandbox / the interpreter is the process: 4.02 'The interpreter is the
  process: no sandbox yet', 4.03 'There is no sandbox: what a function may do
  is what the process may do', and 4.04 on Monty. Owner: 4.02.
- `max_db_connections` and the GIL as the ceiling: 4.02 'The ceiling is
  `max_db_connections`, and the GIL sits under it'; 4.03 flags the same
  accounting as its own gap; 4.05 owns `max_parallel`. Owner: 4.02, with the
  shaper interaction stated once in 4.05.
- rppd mastership is a row, not an election: 4.01 'In the runtime, mastership
  is a row, not an election' and 4.02 'Where it runs: one instance per
  database, and a master that is a row'. Owner: 4.01 states the contract, 4.02
  the handover window only.
- Dispatcher placement / consumer affinity: 4.07 'Consumer affinity: the
  dispatcher belongs at an endpoint' and 4.08 'The dispatcher is an endpoint,
  and co-location is the ordinary case'. These are the same section. Strongest
  argument for merging 07 and 08.
- The 'half wire, half gRPC and the scheduler' split: 4.07 names it as its own
  gap, 4.08 gives it a section. Owner: 4.08 (or 4.07 after a merge) - it must
  be quoted once, as the author's unreproduced measurement.
- ClickHouse write paths: 4.03 '`CH`: rows configure it, and the password is
  not in the URL', 4.11 (the whole chapter), 4.18 'ClickHouse: the placement
  decision is a queue name'. Owner: 4.11; 4.03 binding mechanics only; 4.18 a
  contract summary of three sentences, which its own audit already concedes.
- DataFusion: 4.03 'DataFusion: a feature, a package, a scheduler - and a
  planner inside the function', 4.12 (whole chapter), 4.20 'the DataFusion
  script', 4.21. The Ballista-deployment gap is reported by both 4.03 and
  4.12. Owner: 4.12 for the engine, the scheduler and the deployment story;
  4.03 for the in-function binding only.
- Secrets in configuration URLs and password masking: 4.03 'the password is
  not in the URL', 4.10 'HTTP is the webhook target, and its rules are about
  secrets' + 'TLS trust is the `?ca=` file', 4.11 'Two secrets, and one of
  them used to replicate in plain text'. Owner: 4.03 for the rule, 4.10 and
  4.11 for their own wire's instance.
- Capture as a trigger into an outbox: 4.13 'The plainer shape that replaced
  it: triggers into an outbox', 4.14 'Capture is a trigger into an outbox that
  commits with the row', 4.15 'Capture is a trigger and an outbox everywhere
  except PostgreSQL'. Three chapters, one mechanism. Owner: 4.14.
- One database per node: 4.13 'What a library-embedded node cannot do', 4.14
  'One database, one node, and nothing below it' + 'The limits', 4.15 'One
  database per node, and why that limit is the line to the full version'.
  Three chapters. Owner: 4.15 (it is the boundary chapter); 4.14 states it
  once as a leaf property.
- The engine choice and Turso's maturity: 4.13 'Turso's maturity is part of
  the choice' + 'The engine table, need by need' and 4.15 'Four forms of one
  node, one store trait' + the sqlite.md §9.2 recommendation both audits flag
  as superseded. Owner: 4.13.
- Type and schema mapping across the boundary: 4.13 'The type question: a
  fixed subset, then the column's own PostgreSQL type' and 4.15 'Types cross
  as PostgreSQL's, declared in the foreign engine's DDL' + 'One schema, mapped
  at apply'. Owner: 4.15.
- No conflict handling across a link / one writing az per table: 4.14 'A table
  crosses only when both sides say so' + its U3 gap and 4.15 'What no engine
  boundary carries: conflicts, a second hop, a read-only guard'. Owner: 4.15.
- The 55409 refusal and 'do not retry': 4.16 'Refusing is the design: the
  pair, the reason, and a SQL state that says do not retry' and 4.17 'An
  intersecting write is refused with 55409, never with class 40'. Owner: 4.16
  for the law and the state, 4.17 for the measured document case.
- List/array index arithmetic as the hard case: 4.16 'On a list, disjoint is
  index arithmetic - and a delete below an update is the shape that fails' and
  4.17 'Arrays merge by position, by append or by key - and the middle insert
  refuses'. Owner: 4.16 for the theory, 4.17 strictly for the jsonb/BSON
  configuration.
- The statement check before a row is read: 4.20 'Every statement is checked
  before a row is read' and 4.21 'The guardrail that ships is a statement
  check, engine by engine'. Same material.
- 'Never a partial number': a section title in 4.20 and in 4.21 ('A refusal is
  the contract: never a partial number'). Same material.
- What a shard does to a question: 4.20 'What a shard does to a question' and
  4.21 'Two kinds of shard, two different refusals'. Same material.
- No row leaves the database in a prompt: 4.20 'The catalog goes to the model,
  never a row' and 4.21 'No row leaves the database in a prompt - and nothing
  checks that'. Same material; 4.21 only adds that nothing checks it.
- The model box, mutual TLS and the CA: 4.20 'The model box, and the cluster's
  side of it as rows' + its CA-replacement gap and 4.21's certificate-refusal
  check. Owner: 4.20.
- The etcd error-code and language rule: 4.06 'Every error carries a code;
  only its text has a language'; 4.09 (ETCD-E085) and 4.10 (ETCD-E110) each
  re-introduce it. Owner: 4.06.
- Part 1 ch 19's 'a table with no placement rule is the easy case' is already
  published prose; 4.12's audit correctly refuses to re-tell it, but 4.18's
  'What Part 1 settled, and what a placement decision still needs' risks the
  same re-telling. Keep it a cross-reference in both.

## In the author's outline, carried by nobody

- The author's bullet says 'KeyVault etcd as cache and message queue'. The
  queue half has four chapters; the CACHE half has none. No chapter covers
  lease/TTL expiry as eviction, watch as invalidation, read-through or
  write-through use, `local_prefix` as a cache scope, or what a cache miss
  means in a store that is memory-only and empty after a restart - which is
  exactly the unanswered question 4.06 reports ('nothing describes what an
  operator does after a full-cluster restart leaves the store empty').
- 'KeyVault' itself has no owning chapter. The secret surface is split across
  4.03 (the `SECRET` binding and its four methods), 4.06 (the `/secret/`
  prefix), 4.14 (`ytctl --skv-approve` admission) and 4.10 (a bridge's login),
  and nobody owns rotation end to end, revocation, or the vault as a subsystem
  with a contract - while 4.03 reports there is no public worked example of
  `SECRET` anywhere.
- No inbound bridge. 4.10's audit states nothing consumes from a broker into
  the cluster, yet the part page announces 'Bridges to Kafka, JMS, MQTT, HTTP
  and CloudEvents', which a reader reads as bidirectional. Either a chapter
  owns the refusal as a stated boundary, or the annotation is narrowed to
  'egress'.
- 'Hybrid clusters with MySQL' - the author's bullet - is not deliverable as
  written. 4.15 can only publish MySQL as a leaf; MySQL under a regular node
  is a dated unbuilt TODO. Nothing in the part covers the bullet's actual
  subject.
- 'data placement: Mongo vs Clickhouse vs S3' is asked as a three-way
  comparison and 4.18 can only give two: Mongo as a store you place data in
  has no built mechanism, and ClickHouse is owned by 4.11. Nor does any
  chapter compare `jsonb` against BSON as the placement choice for a new
  table, which 4.18 flags as its own gap.
- 'llm for glue them' has no chapter that can deliver its premise. Both 4.20
  and 4.21 refuse 'glue' - llm2 is read-only, orchestrates nothing, changes
  neither placement nor pipelines. The bullet's subject (a model wiring
  subsystems together) is unbuilt and unowned; only the narrower read path is
  covered.
- 'any language with an etcd client is already a client' (part page, pillar
  12) is covered by nobody. One Rust client is run; no chapter surveys
  python-etcd3, jetcd, a Go client or etcdctl against this surface, and no
  chapter states a version-skew position for clients generated against older
  etcd protos. This is the part's own headline interoperability claim.
- 'change streams' in the part annotation has no owner for the document
  surface: 4.09 covers etcd watch, and 4.17 reports Mongo change streams as
  'not looked at'.
- Python dependency management across nodes is reported as a gap by both 4.02
  and 4.04 and owned by neither: the interpreter is the system-wide one, a
  missing package is only logged, and nothing says how a cluster keeps
  packages in step or what a node with a missing import does to a function
  registered everywhere.
- No 'choosing a value' chapter anywhere in the part. Part 1 ch 17 was
  'Choosing a level per table'; 4.05 reports that no source gives a suggested
  value for `breaker_fails`, `breaker_open_sec`, `max_parallel` or
  `max_backlog`, 4.18 reports no size or age at which a blob should go to S3,
  and 4.11 reports no choice rule among three write paths. The part defines
  many knobs and recommends none.
- No timeout on a Python function call exists in any source (4.05): a call
  that hangs rather than raising is covered by no mechanism in the part, and
  no chapter owns saying so.
- Nothing states what a failing server function does to the transaction that
  fired it (4.02's gap). The answer follows from the post-commit dispatch, but
  no chapter is assigned the sentence a reader will look for first.
- Standards and prior-art background that the subject requires and the named
  sources cannot supply: CRDTs, operational transformation, RFC 6902 JSON
  Patch and diff3 for 4.16; etcd v3's own MVCC, revisions and
  watch-from-revision semantics - the things this server refuses - for 4.06;
  AMQP 1.0, JMS 2.0, MQTT 5 and Kafka delivery semantics plus the CloudEvents
  spec for 4.10; PostgreSQL LISTEN/NOTIFY's documented payload and queue
  limits for 4.09; SQLite's session extension and WAL for 4.13. Four audits
  name this as needed from outside their source list; the plan assigns it to
  no chapter.

## What to do about it

Do not pad; the honest moves are consolidation, correction, background, and
four cheap measurements. (1) MERGE 4.07 + 4.08 into one chapter, 'Queues:
order, delivery, and the cost of the path' (~40 K). It removes the duplicated
dispatcher-placement and at-least-once sections, and it stops 4.08 contracting
a measurement that does not exist; p4/01's published line 'deferred to chapter
08 where it can be measured rather than asserted' must be corrected in the
same edit. (2) MERGE 4.20 + 4.21 into one chapter (~40 K), or re-cut the
boundary so 4.20 is mechanism-only and 4.21 is only the suite's 101 assertions
plus the two shipped refusals; as outlined they share five sections. (3)
RE-CUT 4.13/4.14/4.15 as TWO chapters, not three: 'The engine choice and the
embedded forms' (4.13 plus 4.15's store-trait and type-mapping material, ~35
K) and 'The lite node as a leaf' (4.14 plus the boundary table, ~35 K). Give
the outbox capture, the one-database limit, the type mapping and the
no-conflict rule exactly one owner each; today each is told three times. (4)
KEEP 4.12 and 4.18 but widen them from their own gap lists rather than
merging: 4.12 absorbs the Ballista deployment story and the az-dimension
refusal now sitting in 4.03's gaps; 4.18 drops osi_watermark.md and the Mongo
store, and becomes PostgreSQL-versus-S3 with a one-page ClickHouse contract
cited from 4.11. (5) KEEP 4.19 as a short argument chapter (20-25 K, Part 1's
ten-argument-chapter mould) and make its subject the refutation it actually
has: three published claims the code contradicts, and a service with no test.
(6) BRING IN STANDARDS BACKGROUND where the subject demands it and the sources
cannot supply it - CRDTs, operational transformation, RFC 6902 and diff3 for
4.16; etcd v3's MVCC and revision semantics for 4.06; AMQP 1.0/JMS 2.0/MQTT
5/Kafka delivery semantics and the CloudEvents spec for 4.10; LISTEN/NOTIFY's
documented limits for 4.09; SQLite's session extension and WAL for 4.13. That
is content a senior reader needs in order to judge the refusals, not filler,
and it is worth 4-6 K per chapter where it applies. (7) RUN FOUR MEASUREMENTS,
each a rig session rather than new code, each converting a 'no number exists'
paragraph into a priced section: the pipeline/ run with took_ms against the
producer's clock (4.07+4.08); hier/87_load.sh recorded as a lite-test note
across the three engines (4.13/4.14/4.15); a diff/apply/intersection benchmark
against document size and hunk count (4.16); and a clickhouse_queue fill to
see eviction in yt_info('E') (4.11). (8) CORRECT the PLAN rows the audits
found wrong before writing, as row 01 was corrected on 2026-11-30: the trigger
mechanism in 02, the source lists in 05, 06, 13 and 21, the bounded-queue
claim in 11, cap.md §3.3 in 16, 'the watermark' in 18, the thesis in 19; and
three titles - 'leaf AZ' in 14 (the node has no az), 'LLM as glue' in 20 (llm2
is read-only), 'Embedded configuration' in 13. (9) ADD ONE CHAPTER the
author's own bullet asks for and nobody owns: the etcd store as a CACHE -
lease and TTL expiry as eviction, watch as invalidation, prefix scope as cache
scope, and the empty store after a full-cluster restart (~25 K). Net effect:
21 chapters become 19 (07+08, 20+21, 13/14/15 to two, plus the cache chapter),
the duplicated sections stop being written three and four times, and the
remaining chapters get the length back from background and measurement instead
of repetition. Expect ~470-520 K. If, after that, the part still lands near
480 K, ACCEPT A SHORTER PART and say so in PLAN.md §3: Part 4 is a part where
20 of 21 subjects have no published measurement, and a 480 K part that prices
what it can is worth more than a 500 K part that asserts.

## Chapter by chapter

| ch | chapter | K | sections | sources |
|---|---|---:|---:|---|
| 01 | The glue moved into the database | 29 | 14 | abundant |
| 02 | Server functions: Python next to the data | 32 | 14 | abundant |
| 03 | The bindings: `DB`, `CH`, `SECRET`, DataFusion | 28 | 16 | abundant |
| 04 | Testing a function, and `test(level)` | 26 | 14 | sufficient |
| 05 | Cadence, circuit breaker, traffic shaper | 27 | 15 | sufficient |
| 06 | etcd API v3 as the cluster's key-value store | 28 | 15 | abundant |
| 07 | Queues with order and delivery guarantee | 32 | 14 | abundant |
| 08 | Key to queue to Python, with no SQL on the way | 24 | 14 | thin |
| 09 | Notification or stored message? | 25 | 15 | sufficient |
| 10 | The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents | 35 | 15 | abundant |
| 11 | ClickHouse: queues, and the shadow cluster | 26 | 15 | sufficient |
| 12 | MPP: DataFusion against a declared topology | 23 | 14 | sufficient |
| 13 | Embedded configuration: SQLite and Turso | 27 | 15 | abundant |
| 14 | The lite node as a leaf AZ | 30 | 15 | abundant |
| 15 | Hybrid clusters: PostgreSQL, MySQL, SQLite | 27 | 15 | sufficient |
| 16 | Commuting patches: the row change that blocks nobody | 27 | 15 | abundant |
| 17 | Documents: MongoDB API, `jsonb`, and commuting patches | 32 | 15 | abundant |
| 18 | Data placement: PostgreSQL, ClickHouse, Mongo, S3 | 24 | 14 | sufficient |
| 19 | Service discovery: DNS | 24 | 14 | sufficient |
| 20 | LLM as glue | 29 | 15 | abundant |
| 21 | Measured model quality, and the guardrail | 24 | 15 | sufficient |
