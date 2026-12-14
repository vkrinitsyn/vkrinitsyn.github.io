---
published: false
---

# 4.16 Commuting patches: the row change that blocks nobody - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public (`diff-doc-rs` at `093ee16`, 1.2.0): `README.md`,
`release-notes/1.2.0.md`, `Cargo.toml`, `version.md` in full; `src/lib.rs`,
`src/intersection.rs` in full; `src/diff.rs` 1-478; `src/vec_processor.rs`
1-60 and `Range` (187-204); `src/generic.rs` test
`a_numeric_string_stays_a_string`; `proto/diff_doc.proto` 1-90;
`locales/error.yml` grep `intersect`; `tests/json/mod.rs`, case data 2, 4,
6, 7, 8, 9, 11, 12; `tests/commute/mod.rs`, `tests/apply/mod.rs` (1-150),
`tests/explain/mod.rs`, `tests/txt/mod.rs`, `tests/patch_diff/mod.rs` in
full; `tests/formats/mod.rs` (test names and doc comments);
`.github/workflows/ci.yml`, `e2e.yml`. CI logs (`gh run view -R
vkrinitsyn/diff-doc-rs --log`): `ci` `46789997666` (2026-12-02, push of
1.2.0: jobs test x5, c, coverage, all success; commute tests ok in each Rust
job; C `17 passed` / `45 passed`); `e2e` `47387410075` (2026-12-04,
schedule, `COMMUTE_SEED: 4`, `COMMUTE_ROUNDS: 50000`; `e2e: 147 passed, 0
failed (24 cases)`; TOTAL lines 93.67%; C plain and sanitizer runs `17
passed` / `45 passed`). crates.io API (2026-12-04): `diff_doc` max 1.2.0,
created 2026-12-02, features `bson`, `default`, `i18n`, `patch`, `proto`,
`verbose`. `yt-cluster-lite/tests`: `topology/96_jsonb_merge.sh` 1-240, 380-470;
`topology/86_schema_block.sh` 1-40; `nightly/logs/20261204-133615/topology-1.log`
590-705; `nightly/logs/20261204-050027/topology-1.log` (grep: 96 and 96b
PASS); `nightly/logs/20261204-175924/topology-3.log` 80-108; `suites.tsv` of
the four runs; `nightly/logs/20261204-050027/deps.log` (grep: diff-doc-rs
`--lib --bins` only); `release-notes/1.19.0.md`, `1.20.2.md`, `1.20.6.md`,
`1.21.8.md` (grep). Internal, mechanism only: `yt-cluster/ytserv/merge.md`
sections 1-5; `ytserv/src/ycluster/merge.rs` 196-290, 470-510;
`ytserv/src/state/schema.rs` 60-100, 400-460, 540-700; `ytserv/Cargo.toml`
(diff_doc `^1.1`, feature `documentdb`); `Cargo.lock` (diff_doc 1.2.0);
`bson.md` section 1 and head; grep for `40409` (none outside a stale
worktree). External: RFC 6902 sections 3, 4, 5 (rfc-editor.org);
Kleppmann and Beresford, arXiv 1608.03960 abstract and HTML v3 sections
I-III (read through a fetch agent, 2026-12-04; the HAL copy of Shapiro et
al. was not reachable, so CRDT theory is cited from this paper only).

## The law

| Claim | Status |
|---|---|
| `Base + patch_A + patch_B = Base + patch_B + patch_A` if disjoint; four steps; the later intersecting patch rejected | **shipped** - `diff-doc-rs/README.md` IMPORTANT block and steps 1-4 |
| `diff_doc` 1.2.0 is on crates.io under MIT, published 2026-12-02 | **shipped** - crates.io API 2026-12-04; `Cargo.toml` |
| Part 1 ch. 16 promised this chapter; ch. 1.23's `diff_data` reconciles after divergence | **derived** - `cap/p1/16-consistency-as-configuration.md` 194-211; `cap/p1/23-*.md` "The same difference, as a tool" |

## Locks, three-way

| Claim | Status |
|---|---|
| Under `ALL` the party's row locks serialise two writers; the test declines it because it would test the lock; `half` is what a real table runs | **asserted** (test comment) - `topology/96_jsonb_merge.sh` lines 44-50 |
| A commuting patch removes the need to order disjoint writes | **derived** - from the law |
| The younger writer of a row is refused at once and retried rather than queued | **tested** - run `20261204-133615` `topology-1`, 96: "all 3 concurrent writers committed (1 retry on 40001)"; mechanism `ytserv/merge.md` 4.5 |
| README frames the library as 3-way offline compare-apply | **shipped** - `README.md` |
| `merge_bson`: base = writer's old, sides = writer's new and receiver's copy; refuse on intersect, else apply writer's patch to the copy | **shipped** - `ytserv/src/ycluster/merge.rs` `merge_bson`; release notes 1.20.6 "DocumentDB ... merge documents path by path (3-way)" |
| `ytserv` does not use `txt::Mismatch` for text: applies by line index without checking the line | **shipped** (behaviour) - `ytserv/merge.md` 2.3; own `merge_text` |
| `apply_mut` non-transactional, partial updates possible; earlier hunks stay applied on fail-fast | **shipped** - `src/lib.rs` doc comment; `src/diff.rs` `apply_mut` loop; `tests/apply/mod.rs::fail_fast_or_collect` |

## Patch structure

| Claim | Status |
|---|---|
| Hunk `{"p","v"}`; path elements `{"n"}` / `{"i"}`; six actions | **shipped** - `proto/diff_doc.proto`; `tests/apply/mod.rs` module doc |
| Each action's effect on map and array (table) | **tested** - `tests/apply/mod.rs` `map_actions`, `array_actions`, `text_actions`; CI `46789997666` |
| Errors `DD-E001`-`DD-E106` (11 codes) for apply | **tested** - `tests/apply/mod.rs::every_error_has_its_code`, `errors`; CI `46789997666` |
| Swap/clone out of range or onto itself does nothing | **tested** - `tests/apply/mod.rs::array_actions`; `src/diff.rs` `copy`, `swap` |
| RFC 6902 has add, remove, replace, move, copy, test; sequential; `test` checks a value; nothing on concurrent patches | **asserted** (RFC text) - RFC 6902 sections 3, 4, 4.6 |

## Disjointness

| Claim | Status |
|---|---|
| Map reasons `Inside`, `SameNode`, `NodeKind` | **shipped** - `src/intersection.rs`; `src/diff.rs` `is_intersect`, `is_intersect2` |
| Case 8 (`Inside` at `/map`), case 12 (`SameNode` at `/version`) | **tested** - `tests/explain/mod.rs::documents`; `tests/json` cases; CI `46789997666` |
| Case 4 commutes with four changes | **tested** - `tests/json/mod.rs::test_case4`; `explain::disjoint_has_none` |
| Identical changes of one map node are not an intersection | **shipped** - `is_intersect2` (`SameNode` only when values differ) |
| README notice on array deletion | **shipped** - `README.md` Notice |
| List rule table (Remove, Insert/Clone, Update/UpdateTxt, Swap) | **shipped** - `src/diff.rs::is_intersect2`; same-index Remove/Remove via the `PathRange` overlap check in `is_intersect` (**derived** from reading the code) |
| `[a,b,c]` delete-index-0 vs update-index-1 gives different results by order | **derived** - from `Hunk::apply` |
| Case 11 (`ArrayShift` at `/list`), cases 2 and 6 commute | **tested** - `tests/explain/mod.rs`; `tests/json/mod.rs`; CI `46789997666` |
| Swap/Clone exist "to reduce patch size"; `compute_vec_diff` finds minimum changes | **shipped** - `README.md`; `src/vec_processor.rs` doc comment |
| No measured size saving | **not built** (no source) |
| `touched()` gives a swap/clone two paths; `OtherElement`; cases 9 (`/list/2`) and 10 (`Inside` at `/nested/1`) | **tested** - `src/diff.rs::touched`; `tests/explain/mod.rs::documents`; CI `46789997666` |

## Refusal

| Claim | Status |
|---|---|
| `intersections()` returns A's index, B's index, reason, place (pointer, line, base lines) | **shipped** - `src/intersection.rs`; `src/diff.rs::intersections` |
| Nine reasons, `DD-I001`-`DD-I009`, six languages | **shipped** - `locales/error.yml` 165-224; `README.md` Features (i18n) |
| Explain test asserts reason and place of every intersecting case; disjoint report none | **tested** - `tests/explain/mod.rs`; CI `46789997666` |
| Kleppmann and Beresford: "no updates are lost"; multi-value register; list elements by identity; surprising merges | **asserted** (paper) - arXiv 1608.03960 abstract, I, I-B, III-A, III-C |
| Refusal surfaces as `55409`, class 55; class 40 would be retried and lose an intent | **tested** - run `20261204-133615` 96: "the intersecting write is refused with 55409"; reasoning `96_jsonb_merge.sh` 449-464, `ytserv/merge.md` 4.1 |

## Text, formats, wire

| Claim | Status |
|---|---|
| Text reasons `SameLine`, `LineMoved`, `BothMoveLines`; txt cases 4-6 commute, 7-9 do not | **tested** - `tests/txt/mod.rs`, `tests/explain/mod.rs::texts`; CI `46789997666` |
| GNU patches via diffy (feature `patch`), `HunksOverlap`; cases 1-4 incl. same change applied once | **tested** - `tests/patch_diff/mod.rs`, `explain::gnu_patches`; CI job `test (--features patch)` and coverage `--features patch,bson` |
| JSON, YAML, TOML, XML, BSON to one generic document; merged per format; BSON keeps ObjectId, decimal, int64 | **tested** - `tests/formats/mod.rs`; BSON in `test (--features bson)`; CI `46789997666` |
| A JSON string stays a string; numbers keep their digits | **tested** - `src/generic.rs::a_numeric_string_stays_a_string`; `release-notes/1.2.0.md`; CI `46789997666` |
| Patch travels as protobuf `Mismatches` or one JSON string | **shipped** - `proto/diff_doc.proto`; `src/lib.rs` `Display for Mismatches` |
| C library applies Rust's patch, BSON included | **tested** - CI `46789997666` job `c` (`make -C c test BSON=1`); e2e `47387410075` with sanitizers |
| Extension builds the C library in; `yt_diff_apply`, `yt_diff_encode`, `yt_diff_apply_bson` | **tested** for `yt_diff_apply`/`yt_diff_encode` - run `20261204-133615` 96 (three primitive checks); `yt_diff_apply_bson` **shipped** - `yt-cluster/bson.md` section 1 |
| Command line `diff`, `apply`, `check`; `check` exits 1 on intersection | **tested** - `src/cli_test.rs` (in CI); e2e `47387410075` "147 passed"; `README.md` Command line |

## Testing

| Claim | Status |
|---|---|
| Case discipline: with `result` no intersection both ways and both orders equal it; without, intersect both ways | **tested** - `tests/json/mod.rs::check`, `tests/txt`, `tests/patch_diff`; `README.md` Tests; CI `46789997666` |
| Commute property test: seeded LCG, one or two edits per side, each patch rebuilds its document, 3000 rounds default, >10% apart and together, Clone in >2% | **tested** - `tests/commute/mod.rs`; CI `46789997666` |
| CI: five feature sets, C with BSON, coverage gate 90% lines | **tested** - `.github/workflows/ci.yml`; run `46789997666` all seven jobs success |
| Nightly e2e: all features, commute 50,000 rounds seeded by run number, CLI on own cases, C under ASan/UBSan; run seed 4, 147 checks over 24 cases, 93.67% lines | **tested** - `.github/workflows/e2e.yml`; run `47387410075` 2026-12-04 |
| No formal proof or model check | **not built** (no source) |

## Cluster uses

| Claim | Status |
|---|---|
| Schema gate: table schema as document, `Mismatch::new(leader, mine)`, empty = clear, column names read off serialised hunks | **shipped** - `ytserv/src/state/schema.rs` `schema_verdict`, `columns_in_diff`; schema gate in release notes 1.18.86 / 1.19.0 |
| Gate never calls `is_intersect` | **derived** - `schema.rs` (no call); grep |
| 86: drift on one node reported with a hunk at `columns/drift`, column named, round stopped, cleared after drop | **tested** - run `20261204-175924` `topology-3`, `86_schema_block.sh` 10 passed |
| `jsonb` paths computed by `ytserv`'s own code; per-path SET with old-value precondition | **shipped** - `ytserv/src/ycluster/merge.rs::diff`; `ytserv/merge.md` 2, 3 |
| Middle insert/removal/move arrays merged by `diff_doc` over tokens (`merge_order`) | **shipped** - `merge.rs::merge_order`; release notes 1.19.0 "keyed and positional JSON array merge" |
| DocumentDB BSON via `diff_doc`; keys sorted, `_id` first, identical bytes | **shipped** - `merge.rs::merge_bson`; `diff-doc-rs/README.md` Features; release notes 1.20.6 |
| Text columns: own line and word merge | **shipped** - `ytserv/merge.md` 2.3; release notes 1.19.0 |
| Increments merge as deltas and never refuse | **tested** - run `20261204-133615` 96b "no increment was refused as an intersect (55409)"; `merge.md` 2.2 |
| 96: 28 checks passed - primitive, 3 concurrent writers all committed and 7 identical copies, composed patch on n4, `55409` with no trace | **tested** - run `20261204-133615` `topology-1` (reused by `20261204-175924`); also PASS in `20261204-050027` |
| 96b: 50 checks passed incl. array cases (update over grown array, middle insert refused, keyed update) | **tested** - same runs |

## Where it fails

| Claim | Status |
|---|---|
| `intersections` is a loop over every hunk pair; work grows with the product of sizes | **derived** - `src/diff.rs::intersections` |
| No benchmark of diff, apply or intersection | **not built** (no source) |
| Cluster's positional array merge catches a concurrent middle insert only when the value at the index differs | **shipped** (behaviour) - `ytserv/merge.md` 2.1 |
| Whether writes commute is the schema owner's knowledge; merge opt-in per table | **derived** - `cap/p1/16-*.md` 203-211 |
| No population statistics; no documented procedure after `55409` beyond review | **not built** (no source) |

## Outline points dropped or changed

- Version: the outline's 1.1.0 is 1.2.0 (published 2026-12-02) - followed
  the source.
- Section 12: the outline repeats `merge.md`'s reason for not using
  `GenericValue` ("1" and 1 read alike); `diff_doc` 1.2.0 fixed that (a JSON
  string stays a string). The reason is stale against the library, so the
  chapter states only that `jsonb` paths are computed by `ytserv`'s own code.
  The same stale reason sits in a `merge.rs` comment (`merge_order`).
- Section 13: retitled "Proven on real nodes"; the first-run history and the
  "committed and could not run" confession dropped (current behaviour only).
- Section 6: the outline's exception "two identical inserts at one index
  merge" (from `is_intersect2`) is not stated - the `PathRange` overlap check
  in `is_intersect` appears to catch any two hunks at the same array path,
  and no test settles it.
- Section 11: `topology-todo.md` / S0 status not used; status from release
  notes and the run. Gate described briefly with a pointer to Part 2
  chapters 01 and 14.
- Section 12: kept short and pointed at chapter 17, which owns the surface.
- Literature: RFC 6902 and Kleppmann/Beresford added; Shapiro et al. not
  reachable.

## Earlier chapters: sentences the code contradicts

- (corrected in the English edition 2026-12-05) `cap/p1/16-consistency-as-configuration.md` lines 173, 190, 201, 275:
  `40409` as the conflict code. Current code has no `40409`: a merge
  refusal is `55409`, a retryable one `40001` (`ytserv/merge.md` 4.1, 4.5;
  `ytserv/src`). Line 201 says `40409` is what the merge's refusal looks
  like from SQL; the run shows `55409`.
- (corrected in the English edition 2026-12-05) `cap/p1/16-consistency-as-configuration.md` lines 194-201: "The merge's
  mechanism is a published library" - for `jsonb` paths the server computes
  the paths in its own code; `diff_doc` runs for positional array changes,
  BSON documents and the schema gate.
- `cap/p2/14-checking-state-and-recovering-a-halted-roll.md` line 394:
  "three-valued verdict" - `schema.rs::Verdict` has five variants (`Clear`,
  `Covered`, `Differs`, `Amendable`, `Unknown`); defensible only if
  `Amendable` and `Unknown` are read as non-blocking.
