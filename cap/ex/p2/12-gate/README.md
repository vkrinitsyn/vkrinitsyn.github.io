# 12-gate - one column, one report, and the table beside it left alone

**Class: Verified** - every rule and every verdict quoted below is an assertion
of a test that runs unattended, with the test named. The unit half is
`ytserv/src/state/schema_test.rs`, nineteen tests, run by `cargo test
--workspace` in the nightly's `unit` suite; the cluster half is the five
numbered assertions of `yt-cluster-lite/tests/topology/86_schema_block.sh`, in the
nightly's third topology group (`topology/run_a.sh`, `PART_3`). `drift.sh` and
`tables.sql` here are the same scenario from the command line and **were not
run**: the authoring machine has no PostgreSQL, no container runtime and no
cluster, so **no output is shown in this directory**.
**Requires:** for the quoted half, nothing - it is read out of the two test
files. For `drift.sh`: a three-node lab, `psql` on the node you run it from,
`NODE_LEADER` `NODE_DRIFT` `NODE_PEER` and `YX_DB` in the environment, and
`sb_t` and `sb_ok` registered for reconciliation with repair on. It adds a
column to one node out of band, which puts that node out of step with the
cluster on purpose, and drops it again at the end.

**Chapter:** 2.12, *Why schema is the hard part of high availability*
**Supports:** the section *A table whose nodes disagree is held out of
comparison* - what the gate compares, the three-valued verdict, `Unknown` not
being a block, the report naming a usable `ignore_col`, and the third bullet
that narrows the chapter's thesis: writes are not refused by it. Part 1 chapter
23 has the same gate from the detector's side.

## What it shows

One column added to `sb_t` on one follower, and four readings taken: the gate
names that table, does **not** name `sb_ok` beside it, the leader reports no
discrepancy at all, and a cluster write to the held table still commits. Then
the column is dropped and the gate clears unaided.

Why the scenario is two statements long: DDL does not travel on the replication
path, so **one `ALTER TABLE` on one node is the divergence**. Nothing has to be
staged. A row-level divergence needs trigger juggling; a schema one does not.
**Shipped** - `yt-cluster/sge_worker.md` section 1, and `86_schema_block.sh` says
so where it stages the drift.

### What the gate compares, and what it does not

The cross-node snapshot keeps column names, types and the primary key. **Not**
in it: `NOT NULL` as such beyond what the document encodes, foreign keys,
unique and check constraints, indexes, triggers, functions, views, sequences,
grants and policies. **Shipped**, `ytserv/src/state/schema.rs`, listed as S0 in
the topology status summary of `yt-cluster/topology-todo.md` section 1.4. A
whole-schema compare by `pg_dump` exists on demand - `38_sge_worker.sh` W25 -
so the gap has an answer; the live gate watches columns and the key only.

Three properties of the document itself, each **tested** in
`ytserv/src/state/schema_test.rs`:

| test | what it settles |
|---|---|
| `identical_schemas_produce_no_hunks` | the same columns must not diff |
| `column_order_does_not_matter` | a `HashMap`'s iteration order must not reach the document |
| `a_table_that_does_not_exist_here_is_not_an_empty_table` | a missing table registers as a difference, rather than reading as a coverable column skew |

### The verdict, and the one value that blocks

**Shipped**, `ytserv/src/state/schema.rs`, the `Verdict` enum. Five values, and
**only `Differs` stops the compare** - `permits_compare` is a single
`!matches!(self, Verdict::Differs(_))`:

| verdict | the compare |
|---|---|
| `Clear` | runs |
| `Covered(cols)` | runs; they differ, but every differing column is already in `ignore_col` |
| `Amendable(cols)` | runs; they differ only in ways SchemaGuard would amend under `sg_migration` |
| `Differs(diff)` | **blocked for that table**, with the diff and the suggestion |
| `Unknown(why)` | runs; the leader could not be reached or could not answer |

**Tested**, `only_a_differs_verdict_stops_the_compare`, which asserts exactly
that - `Clear`, `Covered`, `Amendable` and `Unknown` all permit the compare and
`Differs` does not. The comment above the assertion gives the reason for the
`Unknown` row in those words: a gate that failed closed would stop
reconciliation cluster-wide every time the leader restarted.

**One correction to the chapter, and it is a correction of the book rather than
of the code.** The chapter calls the verdict "deliberately three-valued -
`Clear`, `Covered` ... and `Differs` - and a fourth answer, `Unknown`". The enum
carries a fifth, `Amendable`, and the test asserts it permits the compare. It is
the verdict that makes the `sg_migration` row load-bearing: a difference
SchemaGuard would amend is not held out. The chapter's three-valued sentence is
not wrong about what blocks, and is incomplete about what the gate can answer.

### SchemaGuard's rules are the gate's rules

A column is judged the way SchemaGuard, applying the leader's definition here
under the cluster's one `sg_migration` row, would apply it. **Tested**,
`the_gate_passes_what_schemaguard_would_amend_and_nothing_else`:

| here | the leader | `with_size_cut` | amended |
|---|---|---|---|
| `varchar(20)` | `varchar(100)` | no | yes - a size extension |
| `varchar(100)` | `varchar(20)` | no | **no** - a cut |
| `varchar(100)` | `varchar(20)` | yes | yes |
| `int8` | `int4` | no | **no** |
| `int4` | `varchar(20)` | yes | **no** - 5 and "5" never checksum alike |
| `text` not null | `text` nullable | no | yes - SG drops a NOT NULL the leader does not have |
| `text` nullable | `text` not null | no | **no** - SG never adds one |
| a primary key column | the same column, not a key | yes | **no** - a key is never amended |

The fifth row is the one worth pausing on. SchemaGuard *could* convert an `int4`
to a `varchar(20)`, and the gate still refuses, because the gate's question is
not "could this be converged" but "would a checksum over `to_jsonb(t.*)` mean
the same thing on both sides". **Tested**, the same test, with that reason in
the assertion's own comment.

And the type reading itself, **tested** by
`type_changes_read_as_schemaguard_reads_them` and
`type_spellings_normalise_and_scales_compare`: `int4` to `int8` compatible,
`int8` to `int4` not; `varchar(20)` to `varchar(100)` a size extension and the
reverse a size reduction; `numeric(10,2)` to `numeric(12,2)` an extension;
`integer` and `int4`, `character varying` and `varchar`, `decimal` and
`numeric`, `timestamp with time zone` and `timestamptz` the same type spelled
twice.

The direction matters, and `32_schema_change.sh` S9 is where it bites on a roll:
with the leader as the target, **a follower that widened a column ahead of the
leader is a size *cut* to SchemaGuard** and is held out by default, and not held
with `with_size_cut`. Either way the gate clears once the roll finishes.
**Tested** there, and that script is held out of the nightly group run since
2026-10-12.

### What the comparison does over two shapes

**Tested**, `rows_of_two_shapes_compare_only_as_schemaguard_would_amend`, over
`shape_conflict`:

| the two shapes | the conflict |
|---|---|
| the same | none |
| `varchar(20)` against `varchar(200)`, either way round | none - a widened column compares |
| a column one side lacks | `note (missing here)` / `note (only here)` |
| the same, with `note` in the ignore set | none |
| `varchar(20)` against `integer` | one, with or without `with_size_cut` |
| `integer` against `bigint` | none - integer widths compare |
| the table absent on one side | one per column, three of three |

### The report, and whether an operator can act on it

The differing non-PK columns **are** the suggested ignore set, and it is never
applied automatically. **Shipped**, `schema.rs`'s module documentation: an auto
transient would silently narrow what is compared, and would split the ignore set
between a config value and an invisible overlay that can disagree with it.

An operator reads it through `yt_info('W')`, which runs the gate over every
synced table before answering rather than reporting what reconciliation has
already cached - **shipped**, `ytserv/src/state/stat.rs`, the `SchemaVersion`
arm, whose comment gives the reason: the gate is lazy, so an operator asking
before any round had happened would otherwise be told "no discrepancy" about a
cluster nothing had looked at. A blocked table contributes three rows: the
summary, a `<table>.fragment` and a `<table>.diff`.

The two strings are **shipped** format strings, `ytserv/locales/en.yml` lines
1131 and 1132, in six languages:

```text
schema differs; suggested ignore_col: [%{cols}]
%{count} table(s), no schema discrepancy
```

**They are format strings as the locale file holds them, not a captured
transcript.** Nothing in this directory was run against a server.

That the fragment and the suggestion are usable is **tested** three ways:
`a_missing_column_is_named_in_the_diff` and `a_type_conflict_is_named_in_the_
diff` assert the column list is exactly the differing column;
`the_fragment_carries_the_pk_plus_the_differing_columns_only` asserts the
fragment holds `primaryKey: [id]`, the anchor column and the differing column
and *not* the matching one, because matching columns are noise;
`the_fragment_marks_what_only_the_leader_has` asserts the fragment says `leader
has it, this node does not`; and `a_type_conflict_shows_both_definitions`
asserts both sides appear, `type: bigint` here and `leader: numeric` there.
That answers the question `ex/p1/23-schema-gate/` raised from the detector's
side and could not settle: the report does name the column, and names which
side has it.

### Where the report has to be read

**On the drifted follower, never on the leader.** `schema_check` returns `Clear`
without asking anyone when this node is the leader: there is no reference
document to fetch, because it *is* the reference. A check that altered the
leader's copy and then read `yt_info('W')` on the leader would see a clean bill
of health on a cluster it had just broken. **Shipped**, `schema.rs`'s module
documentation - "the leader is the reference document, not an authority to
converge anyone", and there is deliberately no leader-wins here. The reason
`86_schema_block.sh` writes that reason out at length is that the obvious
version of the test is wrong.

### Clearing

Two mechanisms, both **shipped** constants in `schema.rs`:

| constant | value | what it is for |
|---|---|---|
| `VERDICT_TTL` | 900 s | how long any cached verdict lives |
| `DIFFERS_RECHECK` | 30 s | how soon a **block** is asked again |

and each entry is keyed on this node's own column list as well, so a DDL *here*
voids it at once. **Tested**, `a_block_is_asked_again_soon_a_clear_verdict_is_
kept`: a `Differs` entry backdated past `DIFFERS_RECHECK` is gone and asked
again, a `Clear` entry keeps its TTL, and a `Clear` entry looked up under a
different local shape is gone. The first of those three is the roll's last step:
the leader migrates, nothing changed *here*, and the block still has to go.

`the_gate_lists_its_blocks_and_forgets_a_table` asserts the listing side: two
entries, one blocked, `invalidate_table` returning true then false, and
`invalidate` emptying it.

### Writes are not refused by it

This is the third bullet of the chapter's section and the one that narrows the
thesis. Reconciliation neither compares nor repairs a held table; a peer of the
other shape answers `shape_differs` rather than checksums and is left out of the
round. Writes keep going. **Tested** - `32_schema_change.sh` S5 and S7 assert
across a roll under writes that rounds did leave a node of the other shape out,
that no table was left held afterwards, and that the per-node counters show no
row blocked for writes at any point. The log lines those assertions grep for are
**shipped**, `ytserv/src/state/recon.rs`:

```text
[recon] <table> SCHEMA GATE: schemas differ, compare skipped. Converge through
SchemaGuard, or set ignore_col to [...]. yt_info('W') has the fragment.
[recon] <table> <peer> has another shape (...) - left out of the comparison
```

So what a cluster loses while its nodes disagree about a column is the *check*,
not the data path. Step 6 of `drift.sh` offers that write, for a reader who
wants to see it rather than read it.

## How to run it

The quoted half needs nothing: it is read out of
`ytserv/src/state/schema_test.rs` and
`yt-cluster-lite/tests/topology/86_schema_block.sh`. To run the unit half yourself,
from the `yt-cluster` tree:

```sh
cargo test -p ytserv state::schema
```

The lab half, which was not run:

```sh
psql -f tables.sql                      # on every node
# register public.sb_t and public.sb_ok for recon with repair on
export NODE_LEADER=... NODE_DRIFT=... NODE_PEER=...
export YX_DB=app
sh drift.sh
```

`NODE_DRIFT` and `NODE_PEER` must both be followers, and `NODE_PEER` is the
control: the gate must name `sb_t` on `NODE_DRIFT` and must not name `sb_ok`.
`drift.sh` drops the column it added at the end, so an interrupted run leaves
one `ALTER TABLE ... drop column drift` behind to undo by hand.

## What to look for when `drift.sh` is run

- **One row for `sb_t`, none for `sb_ok`.** Both halves, in that order. The
  second is assertion 5 of `86_schema_block.sh` and the one that keeps the
  other four honest: without it the whole check passes against a gate that
  blocks everything.
- **The suggestion naming `drift`.** A refusal an operator cannot act on has
  solved the cost problem and not the attention problem - the same argument
  `ex/p1/22-split-and-combine/` makes about a refused split having to name the
  table.
- **The `checked` row on the leader.** If the leader lists a blocked table, it
  is comparing against something it should not have.
- **The `SCHEMA GATE` line on the drifted node, and the counters beside it.**
  A gate that logs and then compares anyway satisfies the line and nothing
  else, which is why step 5 reads the `recon` row too.
- **The write in step 6 committing.** An `ERROR` there would contradict the
  chapter's narrow claim and would be the most interesting result in this
  directory.
- **No row for `sb_t` after the drop.** A verdict still there means it is cached
  and nothing invalidated it.

## What it cannot show

**Nothing here was run against a server**, so no number in this README came
from a cluster. The unit tests' assertions are quoted from their source; the
`yt_info('W')` strings are quoted from the locale file.

**The gate's narrowness is stated, not exercised.** `drift.sh` adds a column,
which is the easiest difference to create and to reverse. A changed default, a
`NOT NULL`, a foreign key, a unique constraint, an index, a trigger, a function
or a view differing between nodes are all things the snapshot does not hold, and
none of them is staged here. That gap is the chapter's point, not a defect of
the script, but a reader should not conclude from a clean run that two nodes
agree about anything beyond columns and the key.

**It does not read the gate during a roll.** The mixed window seen from the
gate's side is `32_schema_change.sh` S3 - the migrated follower reporting the
table and naming the new column - and that script is held out of the nightly
group run since 2026-10-12. `drift.sh` stages the drift by hand instead, which
is the same state arrived at differently.

**`Covered` and `Amendable` are not exercised here.** Both have unit tests and
neither has a line in `drift.sh`: seeing `Covered` needs an `ignore_col` value
set on the table's configuration row, and seeing `Amendable` needs a widening
in the direction SchemaGuard would amend, which is `32_schema_change.sh` S9a
and S9b.

## Source

`ytserv/src/state/schema.rs` - the module documentation for what the gate is
and why there is no leader-wins, the `Verdict` enum, `VERDICT_TTL` and
`DIFFERS_RECHECK`, and `schema_report`.
`ytserv/src/state/schema_test.rs` - every test named above.
`ytserv/src/state/stat.rs`, the `SchemaVersion` arm, for `yt_info('W')` running
the gate before answering and for the fragment and diff rows.
`ytserv/src/state/recon.rs` for the two log lines and for a peer of another
shape being left out.
`ytserv/locales/en.yml` lines 1131 and 1132 for the two format strings.
`yt-cluster-lite/tests/topology/86_schema_block.sh` - the five numbered assertions,
the reason the drift has to be on a follower, and the control table;
`topology/PLAN.md` for its ten checks in the run record; `topology/run_a.sh`
`PART_3` for its nightly membership.
`yt-cluster-lite/tests/topology/32_schema_change.sh` S3, S5, S7 and S9 for the gate
across a roll, and `topology/run_a.sh` lines 145 to 147 for the hold of
2026-10-12.
`yt-cluster/topology-todo.md` section 1.4 and its summary row for the gate as S0.
`yt-cluster/sge_worker.md` section 1 for DDL not being replicated, and section 2
for `C sg_migration`.
`ex/p1/23-schema-gate/` is the same gate from the detector's side, and
`ex/README.md` defines the four classes.
