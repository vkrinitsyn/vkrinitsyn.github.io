---
published: false
---

# 4.17 Documents: MongoDB API, `jsonb`, and commuting patches - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 32 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Three ways in, one merge path**
   Settles that the chapter has one mechanism reached three ways - an ordinary
   `jsonb` column written with plain SQL, a `documentdb_core.bson` column, and
   the MongoDB wire protocol through DocumentDB's gateway - and that all three
   end in the same receiver-side path merge in ytserv. Backed by
   `yt-cluster/ytserv/merge.md` §§1 and 2.4, `yt-cluster/bson.md` §1, and
   `yt-cluster/mongo-document.md` §What works today (a document written
   through any node's gateway reaches every node and changes to different
   paths merge). Status in the sentence: jsonb merge shipped and tested
   (release notes `yt-cluster-lite/tests/release-notes/0.18.81.md`), BSON columns
   shipped in 1.20.6 (`release-notes/1.20.6.md`), the MongoDB catalog and DDL
   surface not built.

2. **Merge is a row in the table's configuration, and a computation at the
   receiver**
   Settles where the behaviour is switched on and where it is executed: the
   encoded `CfgTabl` module-`A` row (`merge`, `merge_all_fields`, `merge_inc`,
   `merge_text`, `merge_key`, `merge_async`, each implying `merge`), read back
   through `yt_info('a:<table>')`; and that nothing on the wire changes - the
   trigger already sends the old and new full image of every changed column,
   so cluster WAL, relay, `on_commit_*` sinks and recon keep receiving whole
   documents and every receiver recomputes the same path set. From `merge.md`
   §§1 and the config table at its head, plus `topology/96_jsonb_merge.sh` §0,
   which asserts in band that merge is actually on because every later
   assertion would also pass with the feature off.

3. **What a path is in a `jsonb` document**
   Settles the exact path set: recursion through objects, a prefix-free sorted
   set, a changed key as `Set` and a vanished key as `Remove`, a root scalar
   change as `[]`, and the `[]` fallback to whole-value compare-and-set when
   either image does not parse or the values are equal though the texts
   differ; `json` (oid 114, no `=` operator) and any column with a NULL side
   stay whole-value CAS, so merge is path-level for `jsonb` and column-level
   for everything else. Also the deliberate choice of `serde_json::Value` over
   diff-doc's `GenericValue`, whose untagged numeric variant reads `"1"` and
   `1` alike and would drop a string-to-number change from the set. All from
   `merge.md` §2.

4. **Arrays merge by position, by append or by key - and the middle insert
   refuses**
   Settles the three array shapes and the one that is refused: a same-length
   array gives one `Elem` path per changed index with the element and its
   parent-is-an-array as the precondition; a pure append gives one `Append`
   whose precondition is an array of the length its writer read, because
   landing two appends on whatever was there kept both sets of elements and
   left each node with the other's after its own ([merge-append-order]);
   anything else - a middle insert, a shrink, a prepend, a move, or more than
   64 changed elements - is merged 3-way at the receiver by position through
   diff-doc-rs ([merge-keyed]), and `merge_key=<column>:<field>` merges by
   element identity instead. The honest limit stated in the source: an
   element's identity is its index, so a concurrent middle insert is caught
   only when the value now at that index differs from what the writer read.
   From `merge.md` §§2.1 and 5; e2e cases in
   `yt-cluster-lite/tests/topology/96b_merge_more.sh` (c) with c4 and c5 marked not
   yet run in the script's own header.

5. **The one same-path write that does not refuse: a number**
   Settles the exception to the refusal rule, which the rest of the chapter is
   read against: under `merge_all_fields` or `merge_inc=<cols>` a changed
   number - a numeric column, or a number leaf of a listed `jsonb` column -
   merges as a delta (`col = col + ($new - $old)` with no precondition on that
   column; `jsonb_set(doc, $p, to_jsonb((doc #>> $p)::numeric + delta))` with
   only 'still a number' as the precondition), computed by PostgreSQL in
   `numeric`, so concurrent increments from different origins all survive and
   never refuse. With the four limits the source itself prints: `all_fields`
   turns every changed number of the table into a counter, floats converge
   only up to rounding, an increment is not idempotent so a physical copy
   re-pulling subterms applies it twice ([apply-idem]), and an out-of-range
   result aborts the party. From `merge.md` §2.2 and the statement forms in
   §3; tested by `96b_merge_more.sh` (a).

6. **A DocumentDB document merges by its paths too**
   Settles the BSON surface as it ships: a `documentdb_core.bson` column - the
   `document` of `documentdb_data.documents_<id>` - is sent as `BSONHEX` plus
   the document's bytes in hex whatever the session's text setting, because
   the type's oid is the extension's and differs between nodes; the receiver
   reads the copy it holds (`encode(document::bytea,'hex')`, `for update`,
   `nowait` in the party), merges the writer's old-to-new change onto it with
   diff-doc-rs's BSON, and writes `set document = decode($m,'hex')` with the
   read value as the precondition. Three outcomes are named: it holds what the
   writer had, so the writer's own bytes and DocumentDB's field order survive;
   it holds another change at other paths, so both land, written with keys
   sorted and `_id` first so every node that applied the same two writes holds
   the same bytes; a path both changed is an intersect, 55409 in the party and
   `[merge-miss]` after the commit. From `merge.md` §2.4; shipped in 1.20.6
   with the cargo feature `documentdb` in the default build
   (`release-notes/1.20.6.md`).

7. **Three BSON functions in the extension, and what they refuse**
   Settles the SQL-level surface a reader can run: `yt_diff_apply_bson(bytea,
   bytea)`, `yt_bson_to_json(bytea)` and `yt_bson_from_json(jsonb)`, declared
   in `yt_cluster--1.21.sql`; the extended-JSON mapping and the consequence
   for patch paths (a date's hunk at `["at","$date"]`, an int64 of int32's
   range at `["qty","$numberLong"]`, a decimal at
   `["price","$numberDecimal"]`); what is refused (`DD-E502` past int64,
   `DD-E501` a non-document root, unreadable extended JSON, unparsable BSON, a
   NUL byte, invalid UTF-8); and the rule that a patch's decimal must travel
   as protobuf because serde JSON would change its scale. Evidence:
   `ytpgc/test_bson.sql` 20 assertions, the C side's 45 checks ASan/UBSan
   clean and fuzzed, and the measured memory result - 200,000
   patch-plus-round-trip-plus-two-refusals iterations in one backend left RSS
   at 25.4 to 25.6 MB, about 26,000 patched documents a second. All from
   `yt-cluster/bson.md` §§1-5; the on-node check is
   `yt-cluster-lite/tests/topology/29j_bson.sh`, whose header records it as written
   2026-10-29 without a run.

8. **An intersecting write is refused with 55409, never with class 40**
   Settles the refusal contract and the reasoning behind the code: the
   zero-rows table (party refuses with `55409: merge: row ... holds a
   different value at doc{k} than the writer read - refused, do not retry`;
   the post-commit apply cannot refuse and reports `ApplyResponse::Divergent`
   plus `[merge-miss]`); why class 55 and never class 40 - drivers retry class
   40 automatically, and a retry re-reads, re-applies on top of the other
   writer's value and discards one of the two intents; the verdict rule, where
   a SQLSTATE at position 0 makes even an optional party member's error fatal
   instead of a dropped warning; and that refusal is party-scoped, so
   `cluster_commit=all` is what buys strict refusal while under `half` the
   node holding the conflicting value may simply not be in the party. Counted
   as `merge_refused` in `yt_info('E')`. From `merge.md` §§4, 4.1, 4.2, 4.3;
   the staged e2e proof is `96_jsonb_merge.sh` §3, which creates the
   divergence out of band precisely because racing it is a coin flip.

9. **"Neither waits" is a refusal and a retry, not a lock-free write**
   Settles the chapter's sharpest correction, against pillar 28's own wording:
   disjoint paths commute but the row lock does not. Each origin holds its row
   lock from its UPDATE through its 2PC and a party session takes the row on
   its member for the same span, nothing detects a lock cycle spanning nodes,
   and the measured outcome was both writers dying of `def_sql_timeout_sec`
   (08006) or `lock_timeout` (55P03) - `96` §2 committed 0 of 3 disjoint
   writers in four runs of six, `96b`'s raced increments 0 of 9. The fix,
   `[wait-die]`: the leader records which nodes hold each write's row lock, a
   later write of the same row from another origin gets a party outside the
   holders where it can, and otherwise is refused at once - `40001 ... retry
   the transaction` only where a retry merges onto the older write
   (increments, text patches, disjoint paths), `55409 ... do not retry; review
   the row` where it would silently overwrite. So both writes land, one of
   them retried by the driver. From `merge.md` §§4.4 and 4.5, `pillars.md` 28,
   and `96_jsonb_merge.sh`'s retry loop.

10. **One document, every node writing it: three commit levels measured**
    Settles the price of the document surface with the project's own numbers,
    on the one load built for it: `yt-cluster-lite/tests/mongodb/`, one collection,
    one document, each node's pymongo writer incrementing a path of its own, 4
    threads each, 120 s, 2 CPUs and 2 GB per node, two docker hosts.
    Authoritative runs `20261029-132954` (4 nodes) and `20261029-130933` (6
    nodes): 2PC 30.6 and 35.2 ops/s converging in 8 and 12 s;
    `cluster_commit=nodes>=1` 114.1 and 120.2 ops/s converging in 68 and 489
    s; `merge_async` 793.5 and 980.1 ops/s converging in 9 and 13 s - every
    one with `counters_match_on_every_node: yes`, every writer's committed
    increments present at its path on every node. Against the MongoDB replica
    set in the same harness at `w=majority, j=true`: 1870.1 ops/s on 4 nodes
    and 1748.3 on 6, through the single primary. Run `20261130-003001` repeats
    2PC at 31.7 and `merge_async` at 799.0 on ytserv 1.21.8. From
    `yt-cluster-lite/tests/mongodb/results.yaml` and `README.md`, with R3's
    conditions carried in the table.

11. **`merge_async` buys an order of magnitude and asks one writer per path**
    Settles the mechanism behind the fastest row of the previous section and
    its precondition. The origin sets the write aside and answers at once with
    no row lock held across a round trip; the commit hands the transaction's
    writes to the node's single queue, whose worker coalesces each row's
    writes into one - first old values, last new ones, and for a document only
    the paths its own writes changed (`chain_bson`) - and checks that in
    marked committed. The leader orders it, refuses it over any other
    in-flight write of the row, and takes no party. Members overlay the change
    by path with no precondition (`overlay_bson`), and `async_seen` /
    `async_back` keep a late or crossed change from laying a stale value. The
    stated limit is the contract: safe only with one data source per path, and
    two transactions writing one path under it leave no right copy - the
    higher subterm's copy wins, the row blocks on the cluster's sync until the
    copies agree, and same-term writes are resolved by hand. Backed by
    `merge.md` §2.5 and by the six `merge_async` runs of 2026-10-29 that
    reported `counters_match_on_every_node: no` before the ones that reported
    yes.

12. **A unique index and a merge collection cannot both be had**
    Settles the cost of choosing path merge on the Mongo surface, which is the
    clearest trade in the chapter. `createIndexes` builds the index and its
    catalog row on one node only, so the other nodes scan; a unique index on
    one node only means the others accept duplicates and the apply fails on
    the node that holds it; and a unique index on every node is still not
    safe, because DocumentDB builds it as an exclusion constraint on its own
    operator, which YT lists as opaque - on a merge collection it is not
    probed, so two nodes inserting one value are both admitted and each keeps
    the row it applied first, while on a plain collection it is probed and a
    write that may hold the value gets 40001. The design is to refuse a unique
    index on a merge collection with a message naming the reason, which is
    Design and not built; the workaround in the source is a plain rule, slower
    writes and 40001 retries, and losing path merging on that collection. From
    `yt-cluster/mongo-document.md` §3.

13. **The MongoDB API is a document surface, not a cluster: eight open items**
    Settles what a reader may and may not build on, by publishing the
    subsystem's own gap list the way Part 1 published each setting's price.
    `mongo-document.md`'s own opening: all designs in it are proposals and
    nothing is built. The eight, with severity: a collection created by an
    implicit insert exists on one node only and nothing warns (severe); a new
    collection is not synced - without the two sync triggers and the
    module-`A` merge row the writes stay local, and without `merge` the
    document is a whole value and two nodes' changes collide (severe);
    secondary and unique indexes (severe); no load, fault or nightly coverage
    - only `mongodb/run.sh`, by hand, one document, not in the nightly since
    1.20.6 (warning); a retried write can apply twice because the gateway
    answers `hello` with `msg: isdbgrid` and the record that stops a double
    apply is in an unsynced `retry_<id>` (warning); users and roles are per
    node, and a dropped user keeps working elsewhere (warning); the TTL job
    runs on every node, so expired rows are deleted once per node as a cluster
    write (warning); install, version check and docs (low). Plus 'Not looked
    at': change streams, `writeConcern` and `readConcern` against
    `cluster_commit`, read-your-writes under `nodes>=1`. And the project's own
    publishing rule: nothing may be claimed about cluster support until items
    1 to 4 pass. Treated under R4 as mechanism and status, not as a reproduced
    decision log.

14. **Where the argument fails**
    Concedes, from the sources: 'neither waits' is a refusal and a driver
    retry, not an absence of contention, and before `[wait-die]` the measured
    result was zero of three disjoint writers committing; 'on every node'
    holds after convergence, which the measured runs put at 8 to 13 s for 2PC
    and `merge_async` but at 489 s for `nodes>=1` on six nodes; six
    `merge_async` runs of 2026-10-29 did not converge and `results.yaml`
    records the version as 1.20.6 for those and for the runs that did, so the
    change is not identifiable from the file; the MongoDB comparison crosses
    runs and memory limits, since the baseline was measured in
    `20261029-024939` at `mem: 3g` and was not re-run in the two authoritative
    runs; the merge was declared in `cluster.proto`, printed by `yt_info` and
    read by nothing for a period, and the test written to catch that was
    itself structurally incapable of running (`topology/PLAN.md` F3, T3, T4);
    `29j_bson.sh` and `96b`'s keyed-array cases c4 and c5 are recorded as not
    yet run in their own headers; element identity in an unkeyed array is the
    index, so a shifted duplicate value composes onto the wrong element; and
    the whole Mongo catalog, index, user and TTL story is per node, so the
    only shipped Mongo claim is document data, not a database.

15. **What follows**
    Settles the hand-off: chapter 18 is where a document should live at all -
    PostgreSQL, ClickHouse, Mongo or S3, with the watermark and lifecycle
    rules (`s3.md`, `s3_dm.md`, `osi_watermark.md`, `bson.md`); Part 2 chapter
    09 is the schema side of the same diff library; Part 1 chapter 23's
    `diff_data` is the row-level cousin that reconciles two databases after
    the fact rather than keeping two writers from needing it. Also names the
    one thing this chapter could not price and the next place it is priced.

## What no source provides

- No measured refusal rate on the document surface. The `mongodb/` load gives
  every path exactly one writer, so 55409 is never exercised under load
  through DocumentDB; the only refusal evidence is the staged out-of-band case
  in `topology/96_jsonb_merge.sh` §3, which is on a `jsonb` column, not on a
  BSON one. Nothing read here stages the same case through the Mongo gateway.
- No first-run result for the BSON functions on a node.
  `topology/29j_bson.sh`'s own header says it was written 2026-10-29 without a
  run and that its first run is the next nightly; no nightly result read here
  records that run, so the on-node status is shipped plus unit-tested, not
  confirmed e2e.
- No result for the keyed-array cases. `96b_merge_more.sh` marks c4 (a keyed
  update over an element moved elsewhere) and c5 (a removal of an element
  changed elsewhere, refused) as not run yet.
- No explanation of the `merge_async` convergence change. Six runs on
  2026-10-29 (`042641`, `044502`, `053204`, `055136`, `104628`) report
  `counters_match_on_every_node: no`; every run from `111804` on reports yes
  with `converged_after_s` 9 to 13. `results.yaml` records the version as
  1.20.6 throughout and carries no note, so the chapter can state the before
  and after but not the cause.
- The MongoDB baseline is not in the authoritative runs. It was measured in
  `20261029-024939` (4 nodes, `mem: 3g`) and `20261029-025732` (6 nodes, `mem:
  2g`) and was not re-run in `130933` or `132954`, so any YT-to-Mongo ratio
  crosses runs and one memory limit. The 6-node Mongo phase also reports
  `counters_match_on_every_node: no`, which the node counter lists show to be
  a setup artifact (the writers used `skills` and `projects`, the document
  carried four counters) rather than a MongoDB divergence - but no source says
  so in words.
- No capacity index for this rig. `results.yaml` records per-node CPU *limits*
  (2 CPUs, two docker hosts) and not the host CPU, so R3's `tps per TFLOP`
  column cannot be computed for any number in this chapter, and the chapter
  has to say that rather than normalise.
- No stage-by-stage accounting for a document write. Nothing comparable to
  `cluster-test1/2/3`'s microsecond breakdown exists for the merge path, so
  the chapter can print end-to-end ops/s, average, p95 and p99 and nothing
  about where the time goes.
- No cost figure for the merge computation itself. Nothing measures the
  receiver's path diff against a whole-value compare-and-set on the same row,
  so the chapter cannot say what turning `merge` on costs a table that never
  has a conflict.
- No document-size bound. `merge.md` gives a 4M-cell bound for the text merge
  and a 64-element bound before an array goes 3-way, but no statement of how
  large a `jsonb` or BSON document the path merge is practical on.
- No read side. Change streams are listed as not looked at, and `writeConcern`
  / `readConcern` against `cluster_commit` and read-your-writes under
  `nodes>=1` are explicitly unexamined, so the chapter can say nothing about
  what a Mongo driver's read guarantees mean here.

## In the contract, in no source read

- "neither waiting". The sources say the opposite in the general case: each
  origin holds its row lock through its own 2PC, nothing detects a cross-node
  lock cycle, and the measured result before `[wait-die]` was 0 of 3 disjoint
  writers committing in four runs of six and 0 of 9 raced increments. What is
  supported is "both land, one of them refused at once with 40001 and retried
  by the driver", and the chapter has to deliver that sentence instead. Pillar
  28's own "neither waits on the other" is the wording being corrected.
- "both landing ... on every node" at commit. Under `nodes>=1` and
  `merge_async` the other nodes hold the change only after convergence,
  measured at 8 to 13 s in most runs and 489 s for `nodes>=1` on six nodes.
  Only `cluster_commit=all` or a 2PC party makes the statement true at commit
  time, and only `all` makes the refusal strict (a refusal is party-scoped).
- "MongoDB API" as a usable cluster surface. The thesis's framing implies a
  Mongo-compatible cluster; `mongo-document.md` states in its own first lines
  that all eight designs in it are proposals and nothing is built, and that a
  collection, an index, a user and the TTL job are per node. The chapter can
  publish the document-data claim and the gap list; it cannot publish a
  MongoDB-API cluster.
- pillar 28 as support for the BSON path. The pillar names `jsonb` only. The
  DocumentDB document merge is supported by `merge.md` §2.4, `bson.md` and
  `release-notes/1.20.6.md`, so the chapter must cite those and not lean on
  the pillar for the Mongo surface.
- A same-path write that merges rather than refuses, for documents. The only
  same-path composition in the sources is numeric: `merge_all_fields` /
  `merge_inc` deltas, and `merge.md` §2.4 says the leader compares two
  document changes with "no increments". So the chapter cannot offer a
  document-level same-path merge of any kind.
- `mongo-document.md` as a source for a measured Mongo-API throughput claim.
  Its "what works today" section is explicit that "read" means read from
  source and not run, that the setup was done by hand on each node on one
  collection with one document, and that the comparison script
  `mongodb/run.sh` stays a hand-run speed comparison outside the nightly.

## On the sources

Named sources, all read in full unless noted. (1)
`yt-cluster/mongo-document.md`, 18,516 bytes - exists, and is the chapter's
spine for the gap list. Note the plan names it bare; it lives in
`yt-cluster/`, not in a sibling repo, so R4's internal treatment applies: it
is a dated design-and-decision document with blockers B1-B8 and owner
questions Q1-Q10, and the chapter should carry mechanism and status, not
reproduce the question list or attribute decisions to a person. (2)
`diff-doc-rs/README.md`, 6,941 bytes, plus the `tests/` layout (`json`, `txt`,
`patch_diff`, `commute`, `apply`, `explain`, `formats`) - read, but most of it
is chapter 4.16's material; 4.17 uses only its BSON feature, the
`is_intersect` / `intersections` surface and the commute test harness. (3)
pillar 28 in `vkrinitsyn.github.io/yt/pillars.md` - read; it is the claim this
chapter both delivers and corrects.  Sources the plan does not name but which
the thesis cannot be written without, all found and read:
`yt-cluster/ytserv/merge.md` (25,698 bytes) - the whole merge design and the
only statement of §2.4 DocumentDB documents, §2.5 `merge_async`, §3 the
statements, §4 the refusals, §4.5 `[wait-die]`, §5 keyed arrays;
`yt-cluster/bson.md` (5,996 bytes) - the three SQL functions, the
extended-JSON mapping, the test files and the memory measurement;
`yt-cluster-lite/tests/mongodb/README.md` (4,619) and `results.yaml` (57,715, 22
runs) - the only measured numbers for this chapter, including a run dated
20261130-003001 on ytserv 1.21.8, i.e. today, so the figures should be re-read
when the chapter is written; `yt-cluster-lite/tests/topology/96_jsonb_merge.sh` and
`96b_merge_more.sh` - the e2e proof and its defect history, with unusually
long explanatory headers; `29j_bson.sh`; `topology/README.md` and
`topology/PLAN.md` (F3 and T3-T5, the "declared, surfaced, read by nothing"
finding and the subterm-hole coin flip); `release-notes/0.18.81.md`,
`1.19.0.md` and `1.20.6.md` for shipped-version status.  Checked and found not
to overlap: Part 1 chapter 16 names the `merge` field and defers the mechanism
to chapter 23, and Part 1 chapter 23 does not in fact describe it (its subject
is frames, checksums and repair), so `merge.md` arrives essentially
unconsumed. Part 4 chapter 16 is still a stub and carries the diff-doc-rs
theory, so this chapter should assume the commute law and the refusal rule and
spend its length on the surface, the measurements and the gaps. `cap.md` §3.3,
cited by the plan for chapter 16, is about programmable synchronisation rules
and contains no merge rule; it is not a source for 17.
`yt-cluster/diff-doc-rs/` is a vendored copy - `diff-doc-rs/` is the one to
cite.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три входа, один путь слияния
2. Слияние - это строка в настройках таблицы и вычисление у получателя
3. Что такое путь в документе `jsonb`
4. Массивы сливаются по позиции, добавлением или по ключу - а вставка в
   середину отвергается
5. Единственная запись в тот же путь, которая не отвергается: число
6. Документ DocumentDB тоже сливается по путям
7. Три BSON-функции в расширении и то, что они отвергают
8. Пересекающаяся запись отвергается кодом 55409, но никогда классом 40
9. «Никто не ждёт» - это отказ и повтор, а не запись без блокировки
10. Один документ, пишут все узлы: три уровня фиксации в измерениях
11. `merge_async` даёт порядок по скорости и требует одного писателя на путь
12. Уникальный индекс и коллекция со слиянием несовместимы
13. API MongoDB - это поверхность документа, а не кластер: восемь открытых
    пунктов
14. Где довод не работает
15. Что дальше
