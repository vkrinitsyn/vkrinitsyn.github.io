---
published: false
---

# 4.12 MPP: DataFusion against a declared topology - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 23 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **ytserv supplies the link, not the engine**
   Settles the division of labour before anything else: `SmCfg.datafusion_url`
   -> `RppdConfig.df_url`, mirroring `ch_url` exactly, empty by default so
   rppd never binds `DF`; the cluster runs no query engine at all - no
   `datafusion`, `ballista*` or `arrow*` crate anywhere in `Cargo.lock`.
   Backed by yt-cluster/df-todo.md §0.9 and §1,
   yt-cluster/ytserv/src/rmc.rs:301,941,2302 ([df]), and rppd/README.md
   §DataFusion / Ballista client (requires the `datafusion` cargo feature and
   `pip install ballista`).

2. **Two surfaces, and the field a planner must actually check**
   What the cluster publishes in place of an engine:
   `yt_info('p:<table>[/<n>]')` says how to cut a table, `yt_info('P')` says
   which nodes hold it. Walks the placement row field by field -
   `holds[{node,az,host}]`, `writable_az`,
   `shard{column,strategy,outer,redundancy}`, `disjoint`, `filter`, `ignore`,
   `db_source`, `stable{}`, `complete` - and settles that `complete` is the
   field that must be read: false when a peer has no resolvable address, or a
   routing rule has no placement map behind it. From
   yt-cluster/ytserv/src/state/placement.rs (module doc, `row_json`,
   `placement_report`) and df-todo.md §§0.4, 0.10; the `host` field is there
   because a planner needs somewhere to connect and that lives in the `N`
   rows, not in `az_map`.

3. **Three config fields a provider must honour, or it lies in one of two
   directions**
   Settles that a `TableProvider` cannot read the table and stop there:
   ignoring `filter` over-reports rows the cluster excludes by design,
   ignoring `ignore_col` projects columns the cluster never compares, and
   `db_source` means the rows may not live in the database the config row is
   registered under - `partition_layout` resolves the connection against it,
   not against the key's first segment. df-todo.md §0.5; placement.rs:235-237
   and the unit test
   `filter_and_ignore_travel_so_a_scan_matches_what_replicates`.

4. **Stabilised data only: the window is the repair's, not the planner's**
   The chapter's named contract. The plan header carries `stable_window_sec`,
   and it is the same boundary reconciliation uses to decide what *not* to
   compare - 'how long after its last write a row counts as still moving':
   cluster `recon_stabilize_sec` when set, otherwise the table's (or its
   database's) SQL timeout times ten. Rows inside the window are still
   converging, so two executors scanning at the same instant legitimately
   disagree about them - not wrong rows, an inconsistent cut. placement.rs
   `stabilize_window_for` and its [mpp] comment,
   yt-cluster/ytserv/src/state/recon.rs:104,131 (`DEF_RECON_TIMEOUT_MULT =
   10`), rmc.rs:1054 (`0 = 10x SQL timeout`, Cluster scope), and the closing
   note of *Where Rows Live* Part 08.

5. **The predicate the cluster will not claim**
   Status stated rather than implied: `stable_before` is only expressible when
   a table declares a last-update column, and the one production call site
   passes none (placement.rs:406 renders with `ts_col = ""`), so on a running
   cluster `stable.ts_col` and `stable.stable_before` are always null and the
   window arrives as a number the caller must apply itself. The renderer's two
   branches are exercised only by the unit tests
   `a_planner_is_told_where_stable_data_ends` and
   `without_a_ts_column_the_cut_is_not_claimed`. The cluster can say when a
   cut is safe; it cannot stop a caller ignoring it (*Where Rows Live* Part
   08).

6. **`ring_hash` is named so a planner can refuse to slice on it**
   Part 1 published the two strategies; this settles what the surface does
   about them. `shard_ring()` is built from the live `Good | Leader` peer set,
   so rendezvous hashing's defining virtue - removing a node remaps only the
   keys it owned - is fatal to a planner: the same query planned twice slices
   differently. `az_node_uuid` is plannable because the column value *is* the
   owner; `ring_hash` is not, and the strategy is named in the row for exactly
   that reason. The ring epoch pinned at reshape boundaries is the cheap fix
   and is **not designed**. df-todo.md §0.3 (partition.rs:272, :483),
   placement.rs test
   `ring_hash_is_named_so_a_planner_can_refuse_to_slice_on_it`.

7. **The one handler that spawns, and why analytics must never block a
   commit**
   `SMInputRequest::Partitions` is spawned - the only arm of the dispatch that
   is - because with the default `parallel_save <= 1` the state-machine
   consumer is strictly serial and an `ntile` full index scan run inline would
   stall every cluster commit behind it for its duration; the caller still
   waits on its response channel, the state machine does not. The cost is
   published rather than hidden: a planner should cache the layout for the
   life of a query. yt-cluster/ytserv/src/state/mod.rs:1682-1700 ([mpp]) and
   placement.rs §Cost; *Where Rows Live* Part 07 states it as the rule.

8. **The refusals name the fallback**
   Settles that this surface answers a question it cannot serve with a reason
   and an alternative, not with nothing: a table with no single integer
   primary key is refused and handed `abs(hashtext(<pk>::text)) % n = i`, with
   the caveat that `hashtext` is stable only within one PostgreSQL major
   version so a mixed-version cluster would slice inconsistently; an unsynced
   table is refused and pointed at `yt_info('P')`. placement.rs:244-252; both
   refusals are asserted on text, including the presence of the alternative,
   in yt-cluster-lite/tests/topology/95_partition.sh.

9. **Tiling, executed rather than inspected**
   The two live checks, on the easy shape and the hard one. `95_partition.sh`:
   50 deliberately gappy ids (`i*i*7`), four partitions, the predicates
   **run** - sum equals 50 and the set-union equals 50, so a gap and an
   overlap cannot cancel; per-partition counts within one of each other, which
   is what distinguishes `ntile` from equal-width slicing. `97_mpp.sh`: the
   same layout over a table sharded `shard=owner; outer=pin`, 2000 rows,
   `complete:true` asserted, four partials aggregated in parallel and compared
   against the whole-table sum. Both in yt-cluster-lite/tests/topology/, green in
   the 2026-11-30 nightly.

10. **End to end, with the engine standing in the same container**
    `98_mpp_df.sh` with `98_mpp_df.py`: the `ballista` wheel (54.1.0, PyPI
    only) installed on every node, `BallistaScheduler` + `BallistaExecutor`
    started on loopback inside the node container, `datafusion_url` read back
    from the live config rather than the table, `DF` bound inside a server
    function, `yt_info('p:public.mp_t/4')` read from inside that function - a
    server function is a planner too - and four DataFusion partials summing to
    PostgreSQL's whole-table aggregate. The suite's three separate failure
    modes (config never loaded, import failed, scheduler silent) all present
    as `DF` absent, so the function records whether it was bound before using
    it. Nightly 20261130-040041, topology-py 347 passed / 0 failed
    (yt-cluster-lite/tests/nightly/results.yaml).

11. **What that test had to work around is the real design constraint**
    The honest centre of the chapter: `ctx.from_pydict` builds an in-memory
    table Ballista cannot hand to an executor at all - 'Error serializing
    custom table ... LogicalExtensionCodec is not provided' - so each
    partition had to be materialised as a CSV the executors can resolve for
    themselves. A distributed engine needs a source its own executors can
    reach, and nothing in the cluster yet supplies one; that, not a binding
    quirk, is the constraint on the whole design. Alongside it: a
    `datafusion_url` carrying a password is refused and presents as an absent
    binding (rppd never sees it), the deb cannot declare a PyPI dependency,
    and the python client is labelled pre-alpha upstream. 98_mpp_df.py header
    comments, rmc.rs:2303 ([url-secret]), df-todo.md §3 and §8.4.

12. **One catalog, and the second one nobody built**
    Settles what was designed and deliberately abandoned. `PartitionRef`,
    `CfgPartitionGroup`, `PartitionKey`, `HashPartition`, `RangePartition`,
    `ListPartition`, `OwnerPartition`: all absent from `cluster.proto`; what
    exists is `AzShardCfgTabl` + the `asz` oneof, normalised once as
    `ShardPolicy` (partition.rs:86, `ShardPolicy::of` at :111), and 'don't
    build a second catalog - one source of truth, two consumers' survives
    better served by it. Transparent registration via a listener on
    `upgrade_cfg_table_cache` was unachievable on every installed cluster
    because `ytctl --batch` leaves the config trigger out at startup; decided
    2026-09-18 to install it post-start, with the consequence that the catalog
    pauses rather than diverges during a partition and must never read 'no
    rows' as authoritative. Auto-expose against an opt-in flag is still an
    open decision. df-todo.md §§0.2, 0.6, 4, 8.1.

13. **Where the argument fails**
    Concedes the real things: the layout is cut by integer primary-key range
    and nowhere by placement, so 'planning against placement' means the
    planner is *told* the placement and must join the two surfaces itself -
    df-todo.md §0.7's step 'slice by `AZ_NODE_UUID`' is not implemented;
    nothing in any source shows DataFusion reading `yt_info('P')` or applying
    `stable_window_sec`, and 97_mpp.sh runs every partial on the leader rather
    than on the holders; there is no measurement of the MPP path anywhere -
    the tests assert that the partials sum correctly, never that they are
    faster than one node; the only working DataFusion source is a CSV the
    function writes; no DB role or RLS story exists for the provider path
    (df-todo.md §8.3); and the `hashtext` fallback the refusal offers is
    suggested and never tested.

14. **What follows**
    Hands off: chapter 13 and 14 take the engine choice at the edge (SQLite,
    Turso, the lite node) where there is no second engine to plan against at
    all; Part 2 owns the schema the provider reads; Part 3 owns the
    access-control question this chapter leaves open. Names the ordering
    df-todo.md §0.9 settles - link (done), package `ballista`, placement
    catalog (done), slice by az, physical MPP - and records that the embedded
    local `SessionContext` of §6's Phase 1 is off the path because it was
    never about MPP.

## What no source provides

- No measurement of the MPP path at all. 95_partition.sh, 97_mpp.sh and
  98_mpp_df.sh assert correctness only - that the partials sum to the
  whole-table aggregate. Nothing anywhere gives a latency, a throughput, or a
  speedup against a single-node scan, so the chapter cannot make a performance
  claim about MPP in either direction.
- No cost figure for the layout call itself. placement.rs asserts the `ntile`
  ordered split 'on a large table is seconds' and that a planner should cache
  it; no source measures it, and no source measures its effect on concurrent
  commits even though the spawn exists precisely because of that effect.
- No DataFusion `TableProvider` over the cluster's PostgreSQL. The only source
  Ballista could execute against in the live test was a CSV the server
  function wrote with `copy_expert`, and the cost of that extract is not
  measured or even estimated.
- No az-dimension slicing. The layout surface cuts only by integer primary-key
  range; df-todo.md §0.7's step 3 (slice by `AZ_NODE_UUID`, the dimension that
  is actually stable) has no implementation and no test, so there is no worked
  example of a plan cut along placement.
- No ring epoch. The fix that would make `RING_HASH` plannable is described in
  one paragraph as 'cheap, not yet designed' - there is no design to document,
  only the refusal.
- No operator-facing path to a scheduler. `ballista` is PyPI-only and the deb
  cannot declare it; the only standing-up procedure in any source is a test
  fixture that pip-installs a 58 MB wheel on each node and runs scheduler and
  executor on loopback. Nothing describes a supported deployment.
- No security or role story for the provider path. df-todo.md §8.3 (dedicated
  read-only role against reusing the sync trigger's role; no RLS story) is an
  open question with no decision and no LABAC coverage in Part 3's sources.
- No composite-key or non-integer-key partitioning. The refusal names a
  `hashtext` expression as the fallback and no source tests it; the
  major-version instability caveat is asserted, not demonstrated.
- No figure or worked example of a planner joining the two surfaces. Both are
  published; no source shows the join, so the chapter must describe the
  contract rather than show its use.

## In the contract, in no source read

- 'Planning against placement' in its strong reading - a plan whose partitions
  are routed to the nodes that hold them. The sources support only that
  placement is *published* next to a key-range layout and that a planner must
  join them itself. The one end-to-end test reads `p:` and never reads `P`,
  and runs every partial on the leader.
- Any claim that DataFusion consumes the declared topology. `98_mpp_df.py`
  reads only the layout's `where` predicates; it ignores `sharded`,
  `stable_window_sec`, `filter` and `ignore`, and never calls `yt_info('P')`.
  The placement surface is published-but-unconsumed in every source available.
- Any claim that the stability window is enforced. It is rendered in both
  surfaces and applied by nothing: no caller in any source filters by it, and
  the `stable_before` predicate is never populated on a live cluster at all.
- 'MPP' as parallel *scan* across nodes. Every parallel execution in the
  sources is parallelism over partitions of one node's copy (97_mpp.sh runs
  the partials on the leader; 98_mpp_df.py over CSVs in one container).
  Nothing fans a scan out to distinct holders.
- df-todo.md §0.1's blocker - 'placement needs the `Copy{table, lo, hi,
  snapshot}` stream, which is not built' - cannot be stated as current. It is
  dated 2026-09-18 and the shipped reshape (`ytserv/src/state/reshape.rs`) and
  stage job, with `70_reshape.sh` green in the 2026-11-30 nightly, contradict
  it. The chapter should not repeat it without re-checking.
- The 'inversion' narrative as this chapter's own. *Where Rows Live* Part 07's
  correction of df-todo.md §6 (full redundancy makes parallelism free rather
  than pointless; the sharded table is the hard case) is already published as
  Part 1 chapter 19's section 'Why a table with no placement rule is the easy
  case'. It is available as a one-line cross-reference, not as material for a
  section here.

## On the sources

Both named sources exist and were read in full. `df-todo.md` is
yt-cluster/df-todo.md, 26.8 K; identical copies sit in yt-cluster-next/, and
yt-pgxt-mvp4/ and yt-pgxt-skv/ differ by ~100 bytes. It carries its own
supersession notice: §§1-8 are the 2026-07-21 record, §0 (2026-09-18)
overrides their load-bearing premise, so §§2 and 6 must be cited as superseded
analysis and never as current state. *Where Rows Live* Part 07 ('The payoff -
query', with its closing constraint in Part 08) has no copy in the site repo;
it is dbinvent.github.io/where-rows-live.md, lines 314-400.  Neither named
source is where most of this chapter's substance lives, so four unnamed
sources were read and carry it: yt-cluster/ytserv/src/state/placement.rs (639
lines, the implementation of both surfaces, with a module doc that states the
contract and 18 unit tests that fix it);
yt-cluster-lite/tests/topology/95_partition.sh, 97_mpp.sh, 98_mpp_df.sh and
98_mpp_df.py (the three live checks, with long explanatory headers recording
what previously passed while measuring nothing); yt-cluster/ytserv/src/rmc.rs
([df] markers: `datafusion_url` default empty, Cluster scope, a URL with a
password refused) and ytserv/src/state/mod.rs:1682-1700 (the spawned arm); and
yt-cluster/ytserv/src/state/recon.rs:104,131 for the stability window the
planner shares with the repair. The nightly status is
yt-cluster-lite/tests/nightly/results.yaml, run 20261130-040041: topology-py 347/0,
every suite green, so 95, 97 and 98_mpp_df can be cited as tested rather than
written.  rppd/README.md was read at the real path (rppd/README.md, 20.6 K)
and contributes only its short §DataFusion / Ballista client - the `DF`
variable, the cargo feature, `pip install ballista`, `df_url`. The etcd/* docs
and pillars are not relevant to this chapter. `recon_stabilize_sec` is
documented nowhere in any .md; its rule had to be taken from code, which is
worth saying in the chapter's status file rather than presenting the default
as documented.  Overlap control: Part 1 chapter 19
(p1/19-virtual-dynamic-partitioning.md, 25.6 K) has already published the
layout surface's format, its four tiling decisions, its refusals, its cost and
the redundancy inversion; chapter 21 published the two shard strategies and
the live-ring problem; chapter 28 published the two-surfaces handoff and the
`complete` flag's argument. This chapter's distinct job is therefore the Part
2 one: publish the *contract* each piece actually offers - the engine the
cluster does not run, the field-by-field placement row, the stability window
that is a number and not a predicate, and the end-to-end test's workaround
that is really a design constraint. Nothing about Ballista, `datafusion_url`,
the ring epoch or the invalid-JSON escaper fix appears anywhere in the written
chapters yet. One note not used: df-todo.md §0.10 records that `yt_info`
emitted invalid JSON for every module and that `W` had done so since the
schema gate was built, fixed with an RFC 8259 escaper. It is good material but
belongs to Part 1 chapter 29 or Part 2's gate chapter, not here; it is left
out of the skeleton deliberately.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. ytserv даёт ссылку, а не движок
2. Две поверхности и поле, которое планировщик обязан проверить
3. Три поля конфигурации, без которых провайдер врёт - в одну сторону или в
   другую
4. Только устоявшиеся данные: окно взято у сверки, а не у планировщика
5. Предикат, который кластер не берётся обещать
6. `ring_hash` назван прямо, чтобы планировщик мог отказаться по нему резать
7. Единственный обработчик, который уходит в отдельную задачу
8. Отказ называет замену
9. Разбиение проверено исполнением, а не чтением JSON
10. От начала до конца: движок в том же контейнере
11. То, что тест обошёл, и есть настоящее ограничение
12. Один каталог - и второй, которого никто не построил
13. Где довод не работает
14. Что дальше
