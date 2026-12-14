# 14-gate-vs-check - two instruments on one drift

**Class: Illustrative** - this directory's own scenario, both signals read on
one staged drift, is in **no test anywhere**, so it was not run and **no output
of any kind is shown below**. The two halves are each tested separately and are
cited that way: the gate by `yt-cluster-lite/tests/topology/86_schema_block.sh`, five
numbered assertions in the nightly's third topology group (`topology/run_a.sh`,
`PART_3`), and by `ytserv/src/state/schema_test.rs`, run by `cargo test
--workspace` in the nightly's `unit` suite; the check row by W20, W21 and W25 of
`yt-cluster-lite/tests/topology/38_sge_worker.sh`. **What no test joins is the join**
- there is no assertion anywhere that reads `yt_info('W')` and a check row
against the same difference, which is this chapter's claim and the reason the
class is Illustrative rather than Verified. The authoring machine has no
PostgreSQL, no container runtime and no cluster.
**Requires:** a three-or-more-node lab, `psql` reaching every node, `sb_t` and
`sb_ok` registered for reconciliation with repair on, module `M` configured so
a `yt:dump` check can run, a `pg_dump` of the server's major version or newer on
**every** node, and `NODES`, `LEADER`, `DRIFT`, `PEER` and `YX_DB` in the
environment. `DRIFT` and `PEER` must both be **followers**. `drift.sh` puts one
node out of step with the cluster on purpose and converges again at the end; an
interrupted run leaves one `ALTER TABLE` to undo by hand, and the script says
which.

**Chapter:** 2.14, *Checking state, and recovering a halted roll*
**Supports:** the section *Two signals, not one: the gate as an operator reads
it* - that everything else in the chapter is on demand while the gate runs
continuously, that confusing the two is the commonest way to misread a
cluster's schema state, that the fragment and the ignore set are two ways
forward and neither is applied automatically, where a widening parts company
with a rename, and the defect that makes `W` text to read rather than JSON to
parse.

## What it shows

The two signals on one table, three times: a column only one node has, where
they agree; a column the leader has wider, where they **do not**; and the
convergence, where the gate clears unaided.

### The two are not two views of one thing

|  | the gate | a check row |
|---|---|---|
| when | continuously, before every reconciliation round | once, when a row asks |
| scope | every **synced** table, one verdict per table | every node's whole schema, or a plan, or a snapshot |
| what it compares | columns and the primary key, this node against the **leader's document** | each node's text against each other node's |
| who it compares | this node and the leader | every node |
| the effect | **holds that table out of row comparison** | none at all |
| refused while a roll runs | no - it still answers | **yes** |

Every cell of the left column is **shipped** - `ytserv/src/state/schema.rs`, as
S0 of `yt-cluster/ytserv/frames.md` and as shipped code in
`yt-cluster/topology-todo.md` section 1.4 - and every cell of the right is
**shipped**, `yt-cluster/sge_worker.md` section 7. The bottom row is the one an
operator meets in a mixed window: during a roll the check row is refused,
because the nodes differ by design then, and the gate is the only one of the two
that will speak.

### A correction to the chapter, and it is a correction of the book

The chapter says `yt_schema_diff('<schema.table>')` returns the fragment as
`jsonb` or YAML text with a `suggested_ignore_col` list beside it. **There is no
such function in the shipped source.** `yt_schema_diff` appears in
`yt-cluster/ytserv/frames.md` and nowhere else: not in `ytserv/src`, not in the
extension, not in any test. What ships is the same material delivered as **rows
of `yt_info('W')`** - `ytserv/src/state/stat.rs`, the `SchemaVersion` arm, which
pushes a `<table>.fragment` row and a `<table>.diff` row for each blocked table
beside the summary, with the source comment giving the reason: "The fragment is
long and multi-line, so it is a row per blocked table rather than folded into
the summary above."

So the chapter is right about what an operator gets and wrong about how it is
asked for. `read.sql` here asks the way the code answers.

### What `yt_info('W')` actually returns

**Shipped**, `schema_report()` in `ytserv/src/state/schema.rs` plus the two
extra rows from `stat.rs`:

| row name | value | when |
|---|---|---|
| `checked` | `<n> table(s), no schema discrepancy` | **only** when nothing else is reported |
| `<schema.table>` | `schema differs; suggested ignore_col: [<cols>]` | that table is blocked |
| `<schema.table>.fragment` | the SchemaGuard fragment | the same table |
| `<schema.table>.diff` | the diff hunks | the same table |
| `ignore_sg` | the gate is switched off | cluster-wide |
| `ignore_sg (<db>)` | one database overrides it | per database |

The two format strings are **shipped**, `ytserv/locales/en.yml` lines 1131 and
1132, in six languages:

```text
schema differs; suggested ignore_col: [%{cols}]
%{count} table(s), no schema discrepancy
```

**They are format strings as the locale file holds them, not a captured
transcript.** Nothing in this directory was run against a server.

And the report **runs the gate before it answers** rather than reporting what
reconciliation has cached - `schema_check_all()`, whose comment gives the
reason: the gate is lazy, so an operator asking before any round had happened
would otherwise be told "no discrepancy" about a cluster nothing had looked at.

### The verdict has five values, and one of them blocks

**Shipped**, the `Verdict` enum in `ytserv/src/state/schema.rs`, and
`permits_compare` is a single `!matches!(self, Verdict::Differs(_))`:

| verdict | the compare | the gate's answer |
|---|---|---|
| `Clear` | runs | silent |
| `Covered(cols)` | runs | silent - they differ, and every differing column is in `ignore_col` |
| `Amendable(cols)` | runs | silent - they differ only as SchemaGuard would amend under `sg_migration` |
| `Differs(diff)` | **blocked for that table** | the table, the fragment and the hunks |
| `Unknown(why)` | runs | silent - the leader could not be reached or could not answer |

**Tested**, `only_a_differs_verdict_stops_the_compare`. The chapter calls the
verdict "the three-valued verdict" by reference to chapter 01; the enum carries
five, and `Amendable` is the one that makes this directory's phase 2 possible.

### Where a widening parts company with a rename

This is the chapter's paragraph and the reason the two signals can disagree. The
gate judges a difference by the same `C sg_migration` row `sge` applies an `S`
script with, so **a difference SchemaGuard would amend is not held out of
reconciliation at all**. **Tested**,
`the_gate_passes_what_schemaguard_would_amend_and_nothing_else`:

| here | the leader | `with_size_cut` | amended |
|---|---|---|---|
| `varchar(20)` | `varchar(100)` | no | yes - a size extension |
| `varchar(100)` | `varchar(20)` | no | **no** - a cut |
| `varchar(100)` | `varchar(20)` | yes | yes |
| `int8` | `int4` | no | **no** |
| `int4` | `varchar(20)` | yes | **no** - 5 and "5" never checksum alike |
| a primary key column | the same column, not a key | yes | **no** - a key is never amended |

The first row is phase 2 of `drift.sh`: the drifted node holds the **narrower**
column and the leader the wider one, so SchemaGuard applying the leader's
definition here would extend it, the verdict is `Amendable`, and the gate says
nothing - while a snapshot or a dump compares the text and names the node. One
drift, two instruments, two opposite readings, and both correct.

The other direction is the opposite pair, and it is **tested** on a cluster by
`32_schema_change.sh` S9: with the leader as the target, a follower that widened
a column **ahead** of the leader is a size *cut* to SchemaGuard and is held out
by default, and not held with `with_size_cut`. So there the gate blocks and the
check names the node too. That script is **held out of the nightly group run**
on the owner's call of 2026-10-12 and run by hand meanwhile, so the strongest
honest status for that half is tested by hand rather than gated.

A **rename** is neither: it arrives as one column missing on each side, the
disjoint shape `diff-doc-rs` is built for, and it is not a thing to converge,
because its contract step is a versioned script. `ex/p2/12-expand-contract/` is
that sequence.

### Two ways forward, and neither is automatic

The differing non-PK columns **are** the suggested ignore set, for type
conflicts as well as missing columns, and the set is **never applied
automatically** - **shipped**, `schema.rs`'s module documentation: an automatic
transient would silently narrow what is compared and would split the ignore set
between a config value and an invisible overlay that can disagree with it.

| the column is | take |
|---|---|
| part of the contract | **converge**: run the fragment through SchemaGuard. It is partial by design, since SG only adds and amends, so it reads as "ensure these exist" and leaves the rest of the table alone |
| genuinely node-local, or a contract step is still rolling | **the ignore set**, which makes the verdict `Covered` and lets the compare run |
| one column with two **definitions** | **neither** - that usually means the nodes have been *storing* different things, which converging the definition would hide rather than fix |

The last row is **shipped** in `frames.md`'s own words. The fragment's shape is
**tested** three ways in `schema_test.rs`:
`the_fragment_carries_the_pk_plus_the_differing_columns_only` asserts it holds
`primaryKey: [id]`, the anchor and the differing column and **not** the matching
one; `the_fragment_marks_what_only_the_leader_has` asserts it says "leader has
it, this node does not"; and `a_type_conflict_shows_both_definitions` asserts
both definitions appear. `fragment-as-designed.yaml` here is the example printed
in `frames.md`, copied so a reader can see the shape - and it is labelled in the
file as not a capture, because it is not one.

### Read it on the drifted follower, never on the leader

**Shipped**, `schema.rs`'s module documentation: `schema_check` returns `Clear`
without asking anyone when this node is the leader, because there is no
reference document to fetch - it **is** the reference. A read taken on the
leader shows a clean bill of health on a cluster that has just been broken.
`86_schema_block.sh` writes that reason out at length, because the obvious
version of the test is wrong, and its control assertion is the leader reporting
no discrepancy for either table.

The five assertions of `86_schema_block.sh`, which are the gate half of this
directory:

| # | what it settles |
|---|---|
| 1 | a drifted table **is** named by `yt_info('W')` |
| 2 | the suggestion names the column an operator would put in `ignore_col` |
| 3 | reconciliation does not compare it while it is blocked - the `SCHEMA GATE` log line, and the counters beside it |
| 4 | converging the schema clears the gate on its own |
| 5 | an undrifted table beside it is **not** blocked |

The fifth is the one that keeps the other four honest: without it the whole
check passes against a gate that blocks everything. `drift.sh` reads `sb_ok` at
every phase for the same reason.

### Clearing, and the one thing that is instant

Two **shipped** constants in `schema.rs`:

| constant | value | what it is for |
|---|---|---|
| `VERDICT_TTL` | 900 s | how long any cached verdict lives |
| `DIFFERS_RECHECK` | 30 s | how soon a **block** is asked again |

and each entry is keyed on this node's own column list as well, so **a DDL
statement here voids it at once**. **Tested**,
`a_block_is_asked_again_soon_a_clear_verdict_is_kept`, over three cases: a
`Differs` entry backdated past 30 s is gone, a `Clear` entry keeps its TTL, and
a `Clear` entry looked up under a different local shape is gone.

Beside the keying there is an event trigger. **Shipped**, built 2026-10-16 at
`ytserv` 1.1.99 in the 0.5 extension script: `yt_ddl_end`, `ON ddl_command_end
WHEN TAG IN ('ALTER TABLE')`, plpgsql and no `.so` change. For each table
`pg_event_trigger_ddl_commands()` names, it calls
`yt_info('W-:<db>.<object_identity>')` and `ytserv` drops that table's verdict
through `SchemaGate::invalidate_table`. A failing call is swallowed: the DDL
never fails for `ytserv`. So **only another node's DDL waits for the TTL**,
which is the chapter's sentence, and `the_gate_lists_its_blocks_and_forgets_a_
table` is the unit test of the listing and forgetting side.

Two escapes are the operator's, both **shipped** and both named in the report:
`ignore_sg`, which skips the gate entirely, and `sg_ignore`, an ignored-tables
list. The chapter calls the second "an ignored-tables list"; its configuration
name is `sg_ignore`.

### The defect that makes `W` text rather than JSON

`yt_cluster_info_response_to_json` in `ytpgc/src/yt_cluster.c` spliced `name`,
`value` and `module` into JSON with a bare `%s`, so any value containing a
quote, a backslash, a newline or a control character produced output no JSON
parser accepts. `W`'s own values are diff hunks that are themselves JSON plus a
YAML fragment full of newlines, so **`W` had been emitting invalid JSON since
the gate was built**. **Shipped** and recorded in
`yt-cluster/df-todo.md`, *Found while verifying*, which also says it was
invisible to the Rust tests twice over: `row_json` produces valid JSON and is
tested for it, the corruption happened one layer up, and that layer is C.

The fix is an RFC 8259 escaper applied to all three fields and it needs a
rebuilt extension library (`FORCE=1 bash ytpgc/build-all-ytpgc.sh 18`). Until
that is deployed the report is **text to read rather than JSON to parse**, which
is why `drift.sh` has a `w_rows()` helper that selects `yt_info('W')` whole, and
why its parsing helper is there only for a cluster where the fix has landed.
Whether it has shipped in a rebuilt library is on the chapter's list to verify.

## How to run it

The two halves that **are** tested, neither of which is this directory's
scenario:

```sh
cargo test -p ytserv state::schema                            # the gate
cargo test -p ytserv state::sge_worker                        # the check row
cd yt-cluster-lite/tests/topology && ./run_a.sh 86_schema_block.sh # the gate, lab
cd yt-cluster-lite/tests/topology && ./run_a.sh 38_sge_worker.sh   # the check, lab
```

This directory, which was not run:

```sh
# once: register sb_t and sb_ok for recon with repair on, on every node, and
# configure module M so a yt:dump check can run. drift.sh does neither.

export NODES="n1 n2 n3" LEADER=n1 DRIFT=n2 PEER=n3 YX_DB=app
sh drift.sh

# or the two reads by hand, ON THE DRIFTED FOLLOWER:
psql -X -h n2 -d app -v id=42 -f read.sql
```

`read.sql` and `drift.sh` are both run on the drifted follower and never on the
leader, for the reason above. `drift.sh` registers nothing: registration is a
cluster-wide change and it will not make one silently.

## What to look for when it is run

- **Phase 1: both instruments naming the same node.** The easy case, and the
  baseline for phase 2. If they do not agree here, something simpler is wrong.
- **Phase 1: `sb_ok` not named.** The control. A gate that names both tables
  blocks everything, and the other readings mean nothing.
- **Phase 1: `checked` on the leader.** If the leader lists a blocked table, it
  is comparing against something it should not have.
- **Phase 2: the gate silent and the dump check naming the node.** The finding
  this directory exists for. A clean gate is not a clean schema.
- **Phase 2's note, staged by hand: the gate blocking and the check naming the
  node.** The opposite pair, from the opposite direction of the same widening.
- **Phase 3: no row for `sb_t`, and a `checked` row instead.** A verdict still
  there after a local DDL means the event trigger did not fire or the key did
  not include the local shape, and the cluster is waiting out a 15-minute TTL
  it should not be.
- **Writes still committing throughout.** The gate holds the table out of row
  comparison and nothing else. `ex/p2/12-gate/` offers that write explicitly.
- **`select yt_info('W')` parsing at all.** If a JSON parser accepts it, the
  escaper has shipped in the rebuilt extension library, which answers one of
  the chapter's open questions.

## What it cannot show

- **Nothing here was run**, so no report, fragment, verdict or diff in this
  README came from a cluster. Every rule is quoted from a test or from the
  source, and the two format strings are quoted from the locale file.
- **The join is the gap.** No test anywhere reads both signals against one
  staged difference. The claim that they can disagree is **derived** from what
  each one compares plus the `Amendable` verdict's own test, and `drift.sh`
  phase 2 is written to settle it rather than to demonstrate a settled thing.
- **`Covered` is not exercised.** Seeing it needs an `ignore_col` value on the
  table's configuration row, which `drift.sh` does not set because the ignore
  set is never applied automatically and a script that applied one would be
  making exactly the mistake the design refuses.
- **`Unknown` is not exercised either.** It needs the leader unreachable, which
  this script has no way to arrange.
- **The gate during a roll.** The mixed window seen from the gate's side is
  `32_schema_change.sh` S3, and that script is held out of the nightly group run
  since 2026-10-12. `drift.sh` stages the drift by hand instead, which is the
  same state arrived at differently - and it means the bottom row of the first
  table above, a check refused while a roll runs, is quoted and not shown.
- **What to do when a drift has reached a majority.** The reference rule leaves
  it open, the chapter says so, and nothing here resolves it: the gate compares
  against the leader's document, whatever most nodes hold.
- **Recording an accepted per-node difference.** No option, column or practice
  provides for one, in either signal, which is what a reader wants at exactly
  the moment one of them names a node.

## Source

`yt-cluster/ytserv/frames.md`, section *S0 - the schema gate*, for the gate as
designed: the compare against the leader as reference document, the absence of
any leader-wins, the fragment carrying the PK plus the differing columns, the
`suggested_ignore_col` list never applied automatically, the verdict table, the
two escapes, and the `yt_schema_diff` name this README corrects. Its section on
what was built 2026-10-16 at `ytserv` 1.1.99 for the `yt_ddl_end` event trigger.
`yt-cluster/topology-todo.md` section 1.4 for the same gate as shipped code.
`ytserv/src/state/schema.rs` - the module documentation for why there is no
leader-wins, for `schema_check` returning `Clear` on the leader and for the
automatic transient that is refused; the `Verdict` enum and `permits_compare`;
`VERDICT_TTL` and `DIFFERS_RECHECK`; `schema_report()` for the report's rows and
`schema_check_all()` for the gate running before it answers;
`ignore_sg` and `sg_ignore` for the two escapes.
`ytserv/src/state/stat.rs`, the `SchemaVersion` arm, for the `<table>.fragment`
and `<table>.diff` rows and for the comment explaining why they are rows.
`ytserv/src/state/schema_test.rs` - `only_a_differs_verdict_stops_the_compare`,
`the_gate_passes_what_schemaguard_would_amend_and_nothing_else`,
`the_fragment_carries_the_pk_plus_the_differing_columns_only`,
`the_fragment_marks_what_only_the_leader_has`,
`a_type_conflict_shows_both_definitions`,
`a_block_is_asked_again_soon_a_clear_verdict_is_kept` and
`the_gate_lists_its_blocks_and_forgets_a_table`.
`ytserv/locales/en.yml` lines 1131 and 1132 for the two format strings.
`yt-cluster-lite/tests/topology/86_schema_block.sh` for the five assertions, for why
the drift has to be on a follower and for the control table.
`yt-cluster-lite/tests/topology/32_schema_change.sh` S3 and S9 for the gate across a
roll and for the widening in the other direction, and `topology/run_a.sh` for
the hold of 2026-10-12.
`yt-cluster-lite/tests/topology/38_sge_worker.sh` W20, W21 and W25 for the check-row
half: a difference named, a node that did not answer, and the whole schema by
`pg_dump`.
`yt-cluster/sge_worker.md` section 7 for the check row, its refusal while a roll
runs and the three depths; section 1 for DDL not being replicated, which is why
one `ALTER TABLE` on one node is the whole drift; section 2 for `C sg_migration`.
`yt-cluster/df-todo.md`, *Found while verifying*, for `yt_info`'s invalid JSON,
the RFC 8259 escaper and the rebuilt library it needs.
`ex/p2/12-gate/` is the gate on its own from chapter 12,
`ex/p1/23-schema-gate/` is it from the detector's side,
`ex/p2/14-three-depths/` is the check row's three depths, and `ex/README.md`
defines the four classes.
