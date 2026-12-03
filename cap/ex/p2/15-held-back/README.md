# 15-held-back - a gate of exactly this shape, and it is built

**Class: Verified** - the example is
`a_row_of_a_runtime_not_here_is_held_back_with_its_reason`, a test of rppd's
own, which does every step of the chapter's scenario: three rows of three
runtimes, the reason rppd writes beside each, the held-back row absent from the
node's loaded map, the reason cleared when the row loads, and a reason written
by hand into the same column that rppd leaves alone. It exists twice, under one
name. The database half is
`rppd/rppd/src/rd_config_cov_test.rs`, run against a real PostgreSQL by rppd's
e2e workflow - `PG_BIN` is set by the C-extension step and the command is
`cargo test -p rppd --features monty --no-fail-fast`
(`rppd/.github/workflows/e2e.yml`), on every push, every pull request and daily
at 08:20. The no-database half is `rppd/rppd/src/engine.rs`, run by every entry
of `ci.yml`'s feature matrix, including the entry with no runtime built at all.
`held_back_cases.rs` is a verbatim copy of the first and of the whole test
module holding the second, with their line ranges.
**Nothing was re-run here and no transcript is shown.** `hold-back.sql` is the
same sequence as statements on a lab node and was **not run**: it shows no
output either.
**Requires:** for the test, a checkout of rppd and of `vkrinitsyn/etcd` beside
it, cargo, and - for the database half - PostgreSQL server binaries on `PG_BIN`
(`Pg::start` skips silently without them) plus the `monty` worker for the
sandbox branch. For `hold-back.sql`, one node with rppd's tables installed and
the service running, `psql`, the privilege to write `rppd_function` and to
create two small tables, and `serve_rppd` on if the node is a cluster node. No
cluster is needed for either: this gate is per node.

**Chapter:** 2.15, *Server functions and schema version requirements*
**Supports:** the section *A gate of exactly this shape that is built: the
`runtime` column* - and, by contrast, the section before it: that the three
schema-requirement columns have no such gate, although `error`, the column the
contract names, is already written and already safe to write into from outside.

## What it shows

**The shape the contract describes, performed, on the column immediately
below.** `min_schema_version`'s description in `rppd.yaml` is an enforcement
contract in two sentences: the value is checked before install, unmet means not
installed, and the reason goes in `error`. All three are **design** and no code
performs them. One column down, `runtime` has the same three behaviours and
they are **shipped** in rppd 0.2.22, whose release note records them, and
**tested** by the two tests copied here.

**Three rows, three outcomes, and the outcome depends on the build.**

| `runtime` | this build has it | this build does not |
|---|---|---|
| `CPython` | loaded, `error` NULL | held back, `RPPD-E175` |
| `RustSandbox` | loaded, `error` NULL | held back, `RPPD-E175` |
| `Lua` | held back, `RPPD-E176` - there is no such runtime anywhere |

Both codes are asserted. `RPPD-E176` is asserted in both halves, so it is
covered against a real database and with no database at all. `RPPD-E175` is
asserted in the no-database half, under `ci.yml`'s matrix entry that builds no
runtime; in the e2e run `--features monty` is on, so the database half asserts
the *other* branch there - `error` NULL and the row loaded. **The exact
combination "held back for E175, against a real PostgreSQL" is asserted by no
run in either workflow**, which is worth saying plainly rather than reading the
test's name and assuming it.

The messages themselves are **shipped**, `rppd/rppd/locales/en.yml`:

```
RPPD-E175 function <id>: its runtime <runtime> is not built into this rppd
RPPD-E176 function <id>: no runtime <runtime> - rppd_function.runtime is one of <names>
```

**The row is dropped from the node's map, not loaded and disabled.** The test
reads the loader's own map: `fns.contains_key(&1)` tracks the python feature,
`&2` the monty feature, and `&3` is asserted absent outright - "no such
runtime: held back everywhere". That is the difference between a gate and a
flag, and it is the half `hold-back.sql` cannot see: from SQL the only evidence
is that the body never runs, which is step 5 of that file.

**Two details of how the reason is written, and they are the ones a version
gate would have to copy.** Both are **shipped** in
`rppd/rppd/src/rd_config.rs` (`held_back_errors`) and the second is **tested**:

- **Only the master writes it, and only when the value changes.** Nodes of
  different builds reading one table would each write their own view, and the
  row's own trigger would bring that write straight back to the next load. The
  test turns the master flag off, reloads, and asserts the row is still held
  back here while *no* reason was written - "its reason is the master's to
  write".
- **rppd clears only its own two reasons.** The UPDATE is scoped
  `and (error is null or error like 'RPPD-E175 %' or error like 'RPPD-E176 %')`,
  and the clear is scoped the same way. So the test writes
  `'the deploy: schema 3.1 missing'` into `error` by hand and asserts it is
  still there afterwards, held back or loaded: "not rppd's to write or clear".

**That second detail is the whole of what the version gate already has.** The
column the design names as the place for a version refusal is already safe to
write into from outside, which is the one part of the contract needing no new
code. What is absent is the refusal: `error` is in neither of the loader's two
column lists - ten columns always, seventeen where the table has them
(**shipped**, `rppd/rppd/src/rd_fn.rs`) - so rppd never selects it, and nothing
it reads can hold a function back for a reason somebody else recorded. Step 6
of `hold-back.sql` is one line saying so, because there is nothing to run.

**And a cluster differs from a single host here, in a way that is listed as
open.** A standalone rppd that lacks a runtime its functions ask for leaves the
master role to a live peer that has it, recording each host's runtimes in
`rppd_config.runtimes`; the no-database half asserts that choice directly
(`the_master_role_goes_to_a_live_peer_with_the_runtimes`, copied here with its
fixture). Embedded in a YT Cluster the master is ytserv's choice, and choosing
it by runtime is listed as **open** work in the sandbox's own notes
(`rppd/monty.md`, *Open*). So on a cluster the write that is "the master's
alone" is the master a different subsystem picked, for different reasons.

## How to run it

The test, which is the example:

```sh
git clone https://github.com/vkrinitsyn/rppd
git clone https://github.com/vkrinitsyn/etcd        # the workspace patches to it

# the no-database half, every build
cargo test --manifest-path rppd/rppd/Cargo.toml \
    a_row_of_a_runtime_not_here_is_held_back_with_its_reason

# the E175 branch: the entry of ci.yml's matrix with no runtime at all
cargo test --manifest-path rppd/rppd/Cargo.toml \
    --no-default-features --features etcd-embeded

# the database half: PG_BIN, else Pg::start skips and the test passes empty
export PG_BIN=/usr/lib/postgresql/16/bin
cargo test --manifest-path rppd/rppd/Cargo.toml --features monty \
    a_row_of_a_runtime_not_here_is_held_back_with_its_reason
```

The same sequence as SQL, on a node that already has rppd running:

```sh
export YX_DB=app
psql -X -h "$NODE1" -d app -v ON_ERROR_STOP=1 -f hold-back.sql
```

`hold-back.sql` is written to be read with its waits taken seriously, not
piped: in a YT Cluster rppd has no `rppd_event` trigger, so a change to
`rppd_function` is picked up when rppd starts or at its next whole-table reload
a minute later. Standalone, the extension's trigger marks the table and the
monitor reloads it within seconds. Its last three lines are the cleanup,
commented out on purpose.

## What to look for when `hold-back.sql` is run

- **`RPPD-E176` on the `Lua` row, on every build.** There is no such runtime
  anywhere, so this one does not depend on how the binary was compiled. If it is
  absent, the node did not reload - wait, or restart it.
- **Whether the `RustSandbox` row is held or loaded**, which says whether this
  binary was built with the `monty` feature. `rppd_config.runtimes` is the other
  place to read it, written by the host itself.
- **`error` on the row you wrote by hand, after two reloads.** Unchanged is the
  correct outcome and the point of the step. If rppd ever overwrites it, the one
  part of the version contract that works today has stopped working.
- **No `rppd_function_log` row for the held-back function after the commit.**
  That is the only SQL-visible difference between held back and loaded, and it
  is weaker evidence than the test's own read of the loader's map.
- **Which node says `master = true`.** Only that node writes these reasons. On a
  node that is not the master, a held-back row is held back with no reason
  written, which reads as a silent omission unless you know to look.

## What it cannot show

- **Any version gate.** There is none. This directory is the gate of the same
  shape on the next column, and the contrast is the reason it is in this
  chapter.
- **"Held back for E175 against a real database."** As above: the two workflows
  between them assert the message with no database and the loaded branch with
  one. Running the database half with `--no-default-features --features
  etcd-embeded` and `PG_BIN` set would close it, and no CI job does that today.
- **The sandbox's claim that `min_schema_version` already holds a row back.**
  `rppd/monty.md` says, of a row asking for a runtime the build lacks, that it
  is held back "as an unmet `min_schema_version` is today". The README says rppd
  reads none of those columns, the release note says the flag is stored only,
  and the loader's column lists do not name them. The chapter asserts neither
  reading and neither does this directory; which document is current is a
  question for the author.
- **The embedded master's choice by runtime.** Listed as **open** in
  `monty.md`. Nothing here exercises it, and on a cluster the master is
  ytserv's.
- **Anything about a schema.** No version, no revision, no history row appears
  in this directory. `ex/p2/15-declare/` is the declaration and
  `ex/p2/15-version-check/` is what checking it would take.
- **A measurement.** No timing, no duration, no count of anything but rows this
  directory inserted.

## Source

`rppd/rppd/src/rd_config_cov_test.rs`,
`a_row_of_a_runtime_not_here_is_held_back_with_its_reason` - the example, copied
verbatim into `held_back_cases.rs` with its line range. `rppd/rppd/src/engine.rs`
for the same name with no database, for `the_master_role_goes_to_a_live_peer
_with_the_runtimes`, and for `the_column_names_the_runtime_exactly`, which
asserts that `cpython` in lower case is not a runtime - "the column's own words,
not a guess".

`rppd/rppd/src/rd_config.rs` - `held_back_errors`, its doc comment naming the
master as the one writer and the reason being written only when it changes, and
the two UPDATEs whose WHERE clauses scope both the write and the clear to
`RPPD-E175` and `RPPD-E176`. `rppd/rppd/src/rd_fn.rs` for the loader's ten
always-read columns and seventeen optional ones, which include neither `error`
nor the three schema-requirement columns. `rppd/rppd/locales/en.yml`, `engine.none`
and `engine.unknown`, for the two messages.

`rppd/version.md` line 1 - rppd 0.2.22, recording the hold-back, its two codes,
the clear once the row loads, and a standalone node leaving the master role to a
live peer that has the runtime. `rppd/README.md`, *Runtime: CPython or the
sandbox*, for the column's two values, the per-runtime table of what a function
is handed, and the sentence that a row whose runtime this rppd is not built with
is not loaded with its reason in `error`. `rppd/rppd/rppd.yaml` for `runtime`
and `error`'s own descriptions, and for `rppd_config.runtimes`.
`rppd/rppd-pg-c/pg_setup.sql` for the ALTERs that add `runtime` and `error` to an
install made by the extension.

`rppd/monty.md` - *The runtime per function* for the design and for the sentence
that an unmet `min_schema_version` holds a row back today, which the README and
the loader contradict; *Open* for the embedded master's choice by runtime being
YT Cluster's work.

`rppd/.github/workflows/ci.yml` for the feature matrix and its own note that no
PostgreSQL service is attached, and `rppd/.github/workflows/e2e.yml` for the run
where `PG_BIN` is set and `cargo test -p rppd --features monty` is executed on
push, on pull request and daily.

Chapter 2.15 for the argument. `ex/p2/15-declare/` for the three columns this
gate is a contrast to, `ex/p2/15-version-check/` for what honouring their
contract would take, and `ex/p2/15-test-level/` for the other thing that does
fire on a deploy and also refuses nothing.
