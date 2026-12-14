# 08-two-databases-one-text - the cross-database compare is a library call

**Class: Verified** - `one.sql` and `two.sql` are lifted verbatim from
`sge/src/lib.rs`, `a_snapshot_text_compares`, which creates those two databases
on a throwaway PostgreSQL it starts itself and asserts the four things quoted
below; it runs in sge's CI under the whole `cargo test`, which both
`sge/.github/workflows/coverage.yml` (with the server binaries installed) and
the `e2e` workflow run - the latter in run `46928947673` of 2026-12-02.
`compare.rs`, `drop_table.py` and `run.sh` here are the same comparison from
outside the test - the library call a caller would write, and the command-line
route that cannot express it - and **were not run**: no output of theirs is
shown. `drop_table.py` alone was exercised, against a committed fixture, and
its header says on what.
**Requires:** for the quoted half, nothing - it is read out of sge's test
suite. For `compare.rs`: a Rust toolchain and the `schema_guard` crate at
2.6.0, plus two databases to point it at. For `run.sh`: `psql`, the `sge`
binary, `python3`, a server you may `CREATE DATABASE` on, and `PGHOST`,
`PGPORT`, `PGUSER` in the environment. No cluster, no container runtime.

**Chapter:** 2.08, *Dump, compare, reverse engineer*
**Supports:** the section *A snapshot compares by its text* - that the
comparison form sorts by name, takes a skip list and leaves the `source:` line
out, that `snapshot_text` and `plan_text` are the entry points, and that
nothing compares two live databases as a command.

## What it shows

Two databases given the same three application tables in opposite orders, each
with one bookkeeping table of its own. One text each, and the texts are equal.

**The decision that makes it possible**, all of it in one function,
`LoadResult::load_schema_of` in `sge/src/dbm_log.rs`, under its `skip`
argument:

```rust
if skip.is_some() {
    input.sort_by(|a, b| a.0.cmp(&b.0));          // schemas by name
}
...
Some(names) => {
    tables.retain(|t| !names.iter().any(|n| *n == format!("{}.{}", schema, t.table_name)));
    tables.sort_by(|a, b| a.table_name.cmp(&b.table_name));
}
None => tables.sort_by_key(|a| a.sort_order),
```

**Shipped.** Three things follow, and they are not equally interesting.

- The **skip list** is what the comparison form really adds. Names are
  schema-qualified, `schema.table`, matched exactly: a bare name matches
  nothing.
- The **`source:` line is left out** of this form - `load_schema_of` returns
  `source: String::new()` and `format` skips an empty one - so two servers of
  different major versions still give texts that can be set side by side. The
  mark is *not* left out: `snapshot_text` calls `marked` like the subcommand
  does, so two databases at different versions differ on their first line even
  when their schemas agree.
- The **sorting is belt and braces.** The default form comes out in the same
  order: `load_info_cc` orders its rows by schema and table name, a table's
  `sort_order` is its first column's, and the schemas are a `BTreeMap` either
  way. So `--snapshot_to` from the command line gives a sorted file too.
  **Derived**, from those three lines; the explicit sort is a guarantee rather
  than a change, and a reader expecting the default form to be in creation
  order will not find it.

**What the test asserts**, all four, on the two files in this directory:

| assertion | what it settles |
|---|---|
| `assert_eq!(a, b, "the same tables, made in another order")` | the two texts are equal, each skipping its own bookkeeping table |
| `assert!(a.contains("tableName: a") && a.contains("tableName: c"))` | the application tables are in the text, `public.a` and `z.c` - the skip list did not take the schema with it |
| `assert!(!a.contains("own_"))` | neither bookkeeping table is anywhere in it |
| `let whole = text("two", vec![]).await; assert!(whole.contains("tableName: own_two")); assert_ne!(whole, a)` | the same database read with no skip list differs - so the equality above is the skip list's doing and not a coincidence |

**Tested**, `sge/src/lib.rs`, `a_snapshot_text_compares`. That is the whole
mechanism of a cross-database compare, and the last row is the one that makes
the first row evidence.

**And it is not a command.** `snapshot_text(cfg, skip, log)` and
`plan_text(cfg, log)` are `pub` in `sge`'s library; no subcommand passes a skip
list, and `sge` has six (`migrate`, `prepare`, `plan`, `snapshot`, `info`,
`diff`), none of which takes two databases. **Shipped**, `sge/src/main.rs`.

**Who calls it.** The cluster's node-by-node check, and it is the only caller
in these repositories:

```rust
match &skip {
    None => sge::plan_text(cfg, &log).await,
    Some(names) => sge::snapshot_text(cfg, names, &log).await,
}
```

`yt-cluster/ytserv/src/state/sge_worker.rs`, `text_on_own_thread` - on a thread
and a runtime of its own, because sge runs `psql` and `git` with a blocking
call. The skip list is built in `sge_check_skip` in the same file: every table,
view, partitioned table and materialised view that belongs to the `yt_cluster`
extension, read from `pg_depend`, plus the history table, its `_check` table,
the `_check_groups` view a CI reads, and `yt_s3_blob`. **Shipped.** So the skip
list is not a test fixture's idea - it is how a running cluster keeps its own
bookkeeping out of a comparison of the application's schema.

What that check then does with the texts is chapter 14's: one row per node in
`<history>_check`, grouped by md5 in `<history>_check_groups`, the row ending
`yt:same` or naming the nodes that differ, **tested** in the public topology
suite at `yt-cluster-lite/tests/topology/38_sge_worker.sh` W19 to W21.

## How to run it

The quoted half needs only sge's test suite:

```sh
cd sge && cargo test a_snapshot_text_compares
```

The test skips itself with a message when no PostgreSQL server binaries are
installed (`PG_BIN`, or `/usr/lib/postgresql`), so a pass on a machine without
them is not evidence. CI installs them.

The library call, as a caller would write it - see `compare.rs`'s header for
the two ways to place one file:

```sh
cp compare.rs <sge>/examples/compare.rs
cd <sge> && cargo run --example compare --features postgres -- \
    "host=localhost port=5432 user=postgres dbname=one" \
    "host=localhost port=5432 user=postgres dbname=two" \
    public.own_one public.own_two
```

The command-line route, which cannot express a skip list:

```sh
export PGHOST=localhost PGPORT=5432 PGUSER=postgres
sh run.sh
psql -d postgres -c 'DROP DATABASE one' -c 'DROP DATABASE two'
rm -rf out
```

`run.sh` creates the two databases with `psql`, runs the two SQL files,
snapshots each with `sge snapshot`, diffs the pair, then cuts each database's
own bookkeeping table out of its file with `drop_table.py` and diffs again.

## What to look for when it is run

- **The first diff shows `own_one` against `own_two` and nothing else.** The
  three application tables are in the same order in both files although they
  were created in opposite orders. That is the sorting, from the default form,
  with no skip list anywhere near it.
- **The mark on the first line of each file.** These two databases were built
  by `psql` and have no `sge_history`, so there should be no mark at all. If
  one has a mark, it has been migrated by sge and the comparison has a second
  variable in it.
- **The `source:` line is in both files and is the same.** One server, so one
  version. The library call leaves that line out entirely, which is what makes
  the same comparison work across two servers of different majors - and
  `run.sh` cannot show that with one server.
- **The second diff is empty.** Same schema, two orders, two bookkeeping
  tables, one text.
- **What it took to get there.** A text filter that knows sge's indentation.
  `drop_table.py` leaves a bare `tables:` where the library leaves
  `tables: []`, so it is not even equivalent to the skip list; it only happens
  to agree here because both files get the same treatment. The library call
  needs no filter and makes no such assumption.

## What it cannot show

- **Nothing in this directory was run against a database.** The four
  assertions are the test's, quoted with its name. `compare.rs` has not been
  compiled.
- **Two servers of different major versions.** The empty `source:` line is the
  reason the comparison form exists in that shape, and showing it needs two
  servers. `run.sh` has one.
- **A plan compared instead of a snapshot.** `plan_text` is the other entry
  point and answers the other question - what a migration *would* do to each
  database rather than what each holds. It needs the same scripts on both
  sides, so it is a different directory's worth of setup;
  `ex/p2/08-diff-verdict/roll/` migrates and snapshots, and chapter 11 owns
  `plan`.
- **The weaker comparer in the same crate.** `sge::dbm_compare` is the only
  reference-against-target comparer in the tool - `Match`, `TargetSuperset`
  with the extra columns named, `Excluded`, or `Mismatch` with the reason -
  and it reads columns and types only, ignoring defaults, keys, owners,
  comments and indexes, which makes it weaker than the text diff this
  directory runs. It is a public module reachable from no subcommand and named
  in no README, and its purpose is to feed `diff_data`'s row compare. Nothing
  here exercises it. One correction to the chapter, which has it covered by
  unit tests over hand-built `PgTable` values and nothing that has met a
  database: `two_databases_compare_by_their_catalogs` in the same file creates
  two databases on a throwaway PostgreSQL, gives them four tables and three,
  and asserts `TargetSuperset { extra_columns: ["extra"] }`, `Match`, a
  `Mismatch` beginning "columns of another type: id: " and a `Mismatch` naming
  the table the target lacks. **Tested**, `sge/src/dbm_compare.rs`. What has
  no run behind it is the module being *called* by anything: no subcommand and
  no other crate reaches it.
- **What a comparison costs.** Two snapshots of a production catalog, each in
  a transaction. No timing and no lock profile appears in any source read for
  the chapter.
- **Two instances rather than two databases on one.** This directory compares
  two databases on one server, which is what the test does. The nearest public
  check of two *instances* is assertion Y2 of sge's `e2e` run: after a roll
  across three nodes it snapshots two of them and asserts each is md5-identical
  to the first node's snapshot, comment lines dropped first - run
  `46928947673` of 2026-12-02. It uses the command line's whole snapshot and no
  skip list, and the dropped comments put the mark outside what it asserts, so
  it is a neighbour of this directory's mechanism and not an assertion of it.
- **The operator-facing command that does not exist.** The author's position,
  from the article series, is to point every environment's run at one log
  database and read that single ledger rather than compare two catalogs, with
  a web application over it. The ledger is shipped and is chapter 03's; the
  application is **design** and is in no repository. This directory shows what
  does exist: a library call with two connections.

## Source

`sge/src/lib.rs`: `snapshot_text` for the comparison form, its transaction and
its `marked` call; `plan_text` for the other entry point; the test
`a_snapshot_text_compares` for the two SQL files this directory lifts and for
the four assertions quoted above; `tests::Pg::start` for why that test skips
itself without PostgreSQL server binaries. `sge/src/dbm_log.rs`:
`LoadResult::load_schema_of` for the sort, the `retain` and the empty
`source`; `LoadResult::format` for the key skipped when `source` is empty.
`schema_guard/src/loader.rs`: `InfoSchemaType` as a `BTreeMap` of schemas, and
`load_info_cc`'s `ORDER BY 1,2,3, c.ordinal_position` with the `sort_order`
counter, which is why the default form is sorted too. `sge/src/main.rs` for the
six subcommands and for the absence of any skip option; `sge/src/dbm_cfg.rs`
`a_connection_url_fills_the_keys_it_names` for the `db_url` form `compare.rs`
uses. `sge/Cargo.toml` for the crate `schema_guard`, its library named `sge`,
and the note that a library user takes it with `default-features = false`.
`sge/src/dbm_compare.rs` for the comparer with no subcommand, and
`diff-data/README.md` for the data half it feeds.

`yt-cluster/ytserv/src/state/sge_worker.rs`: `text_on_own_thread` for the one
call site of `snapshot_text` and `plan_text`, and `sge_check_skip` for the skip
list a running cluster builds - `pg_depend` on the `yt_cluster` extension, the
history table, `_check`, `_check_groups`, `yt_s3_blob`.
`yt-cluster/sge_worker.md` section 7, *Comparing every node: a plan, a snapshot
and a dump*, for the same list in prose, and for the sentence that is now
stale: it says a snapshot "covers what `sge snapshot` shows: tables and
columns, their defaults, keys and owners", written before 2.6.0 added the
indexes. `yt-cluster-lite/tests/topology/38_sge_worker.sh` W19 to W21 for the
snapshot check across nodes, **tested**: one text from every node, the
application's table in it, the cluster's own tables not, a table on one node
alone naming that node, a node that does not answer never the same.

`sge/.github/workflows/coverage.yml` for the whole `cargo test` with the
server binaries, on every push and pull request, and
`sge/.github/workflows/e2e.yml` with `sge/e2e/run.sh` Y2 for the same tests and
the cross-node snapshot compare - run `46928947673` of 2026-12-02, 51
assertions and none failed - which is what makes this directory's quoted
answers quotable. Chapter 2.08 for the argument, chapter 03
for the one-ledger position, chapter 11 for `plan`, chapter 14 for the
per-node check.
