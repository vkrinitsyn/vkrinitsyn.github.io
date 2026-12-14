---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "16"
order: 416
title: "Commuting patches: the row change that blocks nobody"
permalink: /cap/4/16-commuting-patches-the-row-change-that-blocks-nobody/
---

# 16. Commuting patches: the row change that blocks nobody

> Two writers change one document at the same moment. A lock makes one of
> them wait; last-writer-wins lets one of them vanish. This chapter is about
> a third answer: compute each change as a patch against the version both
> writers read, test the two patches for disjointness, and apply both, in
> either order, on every copy - or refuse the second when they meet. The
> mechanism is a published MIT library, `diff_doc` (`diff-doc-rs`), so the
> theory is stated against code a reader can run. The chapter states the
> law and its condition, takes disjointness apart on maps, on lists and on
> text, shows why refusal is part of the design, says how the law is tested
> and where the cluster uses it, and closes with what the argument does not
> cover. The reader should finish able to say, for a given pair of changes,
> whether they commute, and why the answer for a list is harder than the
> answer for a map.

## The law, and the condition that makes it one

The library states its promise in one line:

```
Base + patch_A + patch_B = Base + patch_B + patch_A; if patch_A and patch_B are disjoint.
```

The condition is the whole content. Without it the line would claim that
any two edits of one document commute, which is false for the first pair of
edits that touch the same field. With it, the line is a contract with a
procedure behind it, which the README gives in four steps: produce patch A
from host A's change of a base document; produce patch B from host B's change
of the same base; compare the two for disjointness, and if they intersect,
reject whichever goes second; apply both, in any order, on any host, and get
the same document.

`diff_doc` is on crates.io under MIT; the version this chapter reads is
1.2.0, published 2026-12-02. **Shipped.**

Part 1 chapter 16 promised this chapter as the theory under the merge path of
a table whose sequential consistency is off. Part 1 chapter 23 is a different
problem: `diff_data` reconciles two databases after they have diverged. The
law here is meant to keep two writers from diverging in the first place.

## Blocking nobody is not a lock held for less time

A lock solves concurrent writes by preventing them. The second writer waits,
then reads the first writer's value, and the conflict never exists. That is
correct and it is what PostgreSQL does on one node. Making the lock cheaper -
shorter, finer-grained, row instead of table - leaves the second writer
waiting; it only waits less.

The cluster's own merge test states the distinction when it explains why it
does not run under `cluster_commit=ALL`. Under `ALL` every node is in every
party, so the party's row locks serialise two writers of one row and the
second reads the first's value. The test calls that a better outcome than
detecting the conflict, and declines it anyway, because it would test the
row lock rather than the merge, and because `half` is what a real table runs
(`yt-cluster-lite/tests`, `topology/96_jsonb_merge.sh`).

A commuting patch removes the reason to serialise. If A's patch and B's patch
touch disjoint parts of the document, the order in which they land does not
change the result, so nothing has to decide the order. That is a different
property from a short lock: it holds for any interleaving, including one in
which each writer's copy has already moved.

It does not make the row lock disappear inside the database. Chapter 17 takes
up what "neither waits" costs in the cluster, where the younger of two
writers of one row is refused at once and retried rather than queued.

## Three-way, because two images cannot tell a merge from an overwrite

Last-writer-wins compares two values and keeps the newer one. Given only
"what I have" and "what arrives", a receiver cannot tell an edit that builds
on its value from an edit that replaces it. The information is not there.

Three-way compare-apply adds the missing image: the base both writers started
from. The README frames the library as exactly that, a "3-way offline
compare-apply": `Mismatch::new(base, a)` is A's change, `Mismatch::new(base,
b)` is B's, and the two patches can be compared because they are expressed
against the same base.

The cluster uses the same frame at a receiver with one twist: the third image
is not a second patch from another writer but the copy the receiver already
holds. Its DocumentDB merge (`merge_bson` in `ytserv`) takes the writer's old
document as the base, the writer's new document as one side, and the
receiver's current copy as the other; it computes both patches against the
base, refuses if they intersect, and otherwise applies the writer's patch to
the current copy. **Shipped** in the release notes of YT Cluster 1.20.6.

The negative case makes the same point. `ytserv` does not use the library's
plain-text patch (`txt::Mismatch`) for text columns, because that patch
applies by line index without checking what the line holds, so on a copy
that has moved it cannot tell a clean apply from an overwrite. The receiver
merges text with its own three-way line merge instead.

"Transactional" is the caller's word, not the library's. `apply_mut` is
documented as non-transactional, with partial updates possible: a failing
hunk stops the apply in fail-fast mode, and the hunks before it stay applied
(`src/lib.rs`, `src/diff.rs`). The transaction around a merge is the party's
or the apply's PostgreSQL transaction.

## A patch is hunks: a path, and one of six actions

A document patch is a list of hunks. Each hunk is a path and an action,
serialised as `{"p": [...], "v": ...}`. A path element is `{"n": name}` in a
map or `{"i": index}` in an array, so a path is a walk from the root.

| action | on a map key | on an array index |
|---|---|---|
| `Remove` | deletes the key | removes the element; the ones after it shift left |
| `Update(v)` | sets the key | replaces the element |
| `UpdateTxt(ops)` | applies a line patch to the string there | the same, to a string element |
| `Insert(v)` | sets the key | inserts; the ones from there shift right |
| `Swap(other)` | exchanges two keys' values; a missing target moves the value | exchanges two elements |
| `Clone(other)` | copies the other key's value in | inserts a copy of the other element |

The effects are the ones the hand-written patches of `tests/apply/mod.rs`
assert, case by case. The same file pins the error side: a path that is not
there, a text change of a number, a map addressed by index or an array by
name, and the line errors of a text patch, each with a stable code from
`DD-E001` to `DD-E106`. A swap or clone out of range, or onto itself, does
nothing. The same structure has a protobuf form, `proto/diff_doc.proto`,
whose `HunkAction` is a `oneof` of the six.

The vocabulary is close to JSON Patch (RFC 6902, Bryan and Nottingham, 2013),
which has `add`, `remove`, `replace`, `move`, `copy` and `test`. The
difference is in what each is for. JSON Patch applies operations
sequentially to one document, and its `test` operation lets a patch check
the value at a location; the RFC says nothing about two concurrent patches.
`diff_doc` patches are produced by a diff and come with a test between two
of them.

## On a map, disjoint is a test on paths

`is_intersect` answers whether two patches commute; `intersections` answers
where they do not. The rule on a map is a rule on paths, and three reasons
can fire there (`src/intersection.rs`, `src/diff.rs`):

- `Inside`: one patch changes a node and the other changes something inside
  it. Removing `/map` and removing `/map/n` do not commute: applied one way
  the second hunk finds no parent. Test case 8 is this pair.
- `SameNode`: both change one node, to different values. Case 12 updates
  `version` to `1.1` on one side and `2.0` on the other.
- `NodeKind`: one patch walks a node as a map and the other as an array.

Everything else on a map commutes. Case 4 removes one key and adds another on
one side, and on the other changes a number into a string and flips a
boolean; the merged result holds all four changes. Two hunks whose paths
diverge at some map key never meet. Two identical changes of one node are not
an intersection either: `SameNode` requires the values to differ.

## On a list, disjoint is index arithmetic - and a delete below an update is the shape that fails

A map key is a name, and a name does not move when another key is added. An
array index is a position, and a position moves whenever something is removed
or inserted below it. That is why lists are the hard case, and why the
README carries a notice about them: an array deletion must not be at an index
less than another patch's array update, and two deletions at different
indices do not commute either.

The code states the rule pair by pair (`is_intersect2` in `src/diff.rs`):

| A's hunk at index a | intersects B's hunk at index b when |
|---|---|
| `Remove` | B is another `Remove` in the same array, or anything else with a < b |
| `Insert` or `Clone` | b >= a |
| `Update` or `UpdateTxt` | the same index with a different change; or B removes, inserts or clones below it (a > b) |
| `Swap` | B changes either swapped element, or removes, inserts or clones below the higher of the two |

The reason reported for a shift is `ArrayShift`, and its place is the array
rather than the element. Read as arithmetic, the rule is simple: a hunk that
changes the length of an array invalidates every index at or above its own in
the other patch, because the other patch's indices were computed against the
base and the base no longer has that shape.

The delete-below-update shape is the canonical failure. Base `[a, b, c]`; A
removes index 0, B updates index 1 to `x`. Applied B then A, the result is
`[x, c]`. Applied A then B, the array is `[b, c]` when B arrives, B's index 1
now holds `c`, and the result is `[b, x]`. The library refuses the pair rather
than let the outcome depend on order. Case 11 is a variant: a swap of indices 4
and 6 on one side, a removal of index 5 on the other.

What commutes on a list is the shape where nothing moves under anything
else. Case 2 updates two different elements of one array. Case 6 swaps two
elements on one side and changes a map elsewhere in the document on the
other.

## Swap and clone shrink the patch, and cost it an extra path

`Swap` and `Clone` do not add expressiveness: every swap is a pair of updates
and every clone an insert of a value already present. The README says they
exist "to reduce patch size", and `compute_vec_diff` in `src/vec_processor.rs`
is the search that uses them, described in its doc comment as identifying the
minimum changes from old to new with remove, swap, clone, update and insert.
A `Clone` names the element to copy by index and carries no value. No source
measures the saving on real documents, so the chapter can show it in a case
but not quantify it.

The price is paid in the intersection test. A swap or a clone reads a second
element as well as writing its own, so `touched()` gives it two paths, and
either path can meet the other patch. The reason is `OtherElement`. Case 9
swaps elements 0 and 2 on one side and updates element 2 on the other; the
update is to an element the swap reads, and the pair intersects at `/list/2`.
Case 10 swaps two elements on one side and changes something inside one of
them on the other.

So a smaller patch is a patch with more ways to intersect. That is a
deliberate trade: two updates in place of a swap would also intersect with
an update of either element, so the extra path describes a dependency that
was there anyway.

## Refusing is the design: the pair, the reason, and a SQL state that says do not retry

When two patches intersect, the library does not choose a winner. It reports.
`intersections()` returns every non-commuting pair: the position of A's hunk,
the position of B's, the reason, and the place - a JSON pointer for a
document, a line number for a text, a range of base lines for a GNU patch. A
pair prints with a stable code that does not depend on language:

```
DD-I001 change 1 of A and change 1 of B: one changes the node /map, the other inside it
```

There are nine reasons and nine codes, `DD-I001` to `DD-I009`, each message in
six languages (`locales/error.yml`). `tests/explain/mod.rs` asserts the exact
reason and place for every intersecting case of the suite, and that the
disjoint cases report nothing.

Why refuse rather than resolve? Because the alternatives each lose
information the system cannot get back. Last-writer-wins discards one intent
silently. Applying both in some order produces a document that depends on
arrival order, so two copies that received the patches in different orders
differ. A CRDT avoids refusal by a different construction: Kleppmann and
Beresford's JSON datatype (arXiv 1608.03960) resolves concurrent edits "such
that no updates are lost", keeps both values of a concurrently written
register for the application to resolve, and identifies list elements by
identity rather than index. That works because its operations are built to
commute; the paper also shows the cost, a merged result that can surprise
the application. `diff_doc` works on plain documents with positional
indices, where not every pair can commute, and it makes the pair that cannot
into an error someone can act on.

In the cluster, the refusal reaches the client as SQLSTATE `55409`, class 55,
"object not in prerequisite state": the row is not in the state the write
assumed, and repeating the write will not change that. Part 1 chapter 11 gives
the rule, and it matters most here. A class 40 code would be retried by every
driver, and a retry re-reads the row, re-applies over the other writer's value
and discards one of the two intents - the one action that cannot converge.
The merge test asserts the code from the SQLSTATE field and fails if it is a
class 40 code (`96_jsonb_merge.sh`).

## The same law over text, GNU patches and five other formats - and the wire that carries it

The law is stated once and implemented three times, because three kinds of
patch need three arithmetics.

- **Lines.** `txt::Mismatch` is a list of line operations: remove, insert,
  update, append within a line. A line number is an index, so the list rule
  carries over: `SameLine` for one line changed differently, `LineMoved` for
  a line removed or inserted below the other's line, `BothMoveLines` when
  both insert or remove. `tests/txt` cases 4 to 6 commute (different lines;
  lines added and removed after the lines the other updates; an append to one
  line and an update of another), 7 to 9 do not.
- **GNU patches.** With feature `patch`, the library wraps `diffy` and treats
  two hunks that read the same base lines, context included, as
  `HunksOverlap`. `tests/patch_diff` has changes beyond each other's context,
  the same change in both applied once, and changes within each other's
  context, which intersect.
- **Documents.** JSON, YAML, TOML, XML and BSON all read into one generic
  document, so one rule covers all five. `tests/formats/mod.rs` merges a
  change from each side in each format; the BSON case keeps an ObjectId, a
  decimal and an int64 as the types they were. A JSON string stays a string
  however it reads, and a number keeps its digits.

A patch travels as the protobuf `Mismatches` of `proto/diff_doc.proto` or as
one JSON string, which is how `Mismatches` prints. The C library in `c/`
applies in C a patch the Rust side produced, BSON included; the cluster's
extension builds it in, and exposes `yt_diff_apply`, `yt_diff_encode` and
`yt_diff_apply_bson` (chapter 17). Release 1.2.0 adds a command line,
`diff_doc diff`, `apply` and `check`; `check` exits 1 when two differences
intersect and says where.

## How the law is tested: paired cases, 3000 seeded rounds, and a 90% gate

The test discipline is the evidence class of this chapter, so it is worth
stating exactly. Each case in `tests/json`, `tests/txt` and `tests/patch_diff`
is a base and two changed versions. A case with a `result` file must not
intersect in either direction, and Base + A + B and Base + B + A must both
equal the result. A case without one must intersect in both directions.

`tests/commute/mod.rs` runs the same promise on random changes. A small seeded
generator makes one or two random edits per side to a document with a list,
a map, nested arrays of maps and multi-line strings; the test checks that
each patch alone rebuilds its document, and that every disjoint pair applies
in both orders to the same result. It runs 3000 rounds by default, and it
also checks the population: more than a tenth of rounds must be disjoint and
more than a tenth intersecting, and `Clone` must appear in more than one
patch in fifty, so a generator that drifted into trivial cases fails the
test. The same check runs for lines and for GNU patches.

The crate's CI runs the tests under five feature sets, the C library with
BSON, and a coverage job that fails under 90% of lines. Run `46789997666` on
2026-12-02, the 1.2.0 commit, passed all seven jobs, and the commute test
passed in every Rust job. The nightly `e2e` workflow runs every feature with
the commute test at 50,000 rounds seeded by the run number, the command line
on the crate's own cases, and the C library under AddressSanitizer and
UndefinedBehaviorSanitizer. Run `47387410075` on 2026-12-04, seed 4, passed:
147 command-line checks over 24 cases, 93.67% line coverage. **Tested.**

What this is: a property checked on a large seeded sample. What it is not: a
proof. No source states the law formally or model-checks it.

## Use one, shipped: the schema gate compares a node's schema with the leader's

The first place the cluster uses the library is not a merge. Before
reconciliation compares any rows, each node builds a document of a table's
schema - its columns and primary key - fetches the leader's, and takes
`Mismatch::new(leader, mine)`. An empty patch is a clear verdict; otherwise
the gate reads the differing column names off the patch's paths and decides
whether the difference blocks the table. Part 2 chapters 01 and 14 describe
the gate as an operator meets it.

What matters here is which part of the library it uses: the diff and its
paths, not the commutation test. `ytserv` never calls `is_intersect` on
schemas. It reads the column names from the serialised hunks rather than the
typed structure, so the gate depends on the patch's wire shape, the same JSON
the hunks are printed in. The nightly topology suite shows that shape: in run
`20261204-175924`, `86_schema_block.sh` added a column on one node and
`yt_info('W')` reported the diff as a hunk at `columns/drift`, named the
column, held the table out of comparison, and cleared the block once the
column was dropped. **Tested.**

## Use two: documents - and the places the cluster merges in its own code

The README names a second use: two writers changing the same list in a
replicated `jsonb` document. The cluster's division of labour is narrower
than that sentence and worth stating exactly, because chapter 17 builds on
it.

- **`jsonb` paths** are computed by `ytserv`'s own code over the writer's old
  and new images, and the merge runs as SQL: each changed path is set, and the
  precondition is that path's old value. Disjoint paths commute; an
  intersecting path does not match. This follows the library's law without
  calling it.
- **Array changes that are neither element updates nor a pure append** - a
  middle insert or removal, a move - go through `diff_doc`: base, the writer's
  new array and the receiver's copy, with each distinct element reduced to a
  token, merged three-way and refused on intersection.
- **DocumentDB documents** (BSON) go through `diff_doc` whole, as the
  three-way merge described above; both nodes write keys sorted with `_id`
  first, so copies that applied the same two writes hold the same bytes.
- **Text columns** use `ytserv`'s own line and word merge, not the library's.
- **Numbers listed as increments** merge as deltas in SQL and never refuse.

So the law runs through the whole merge path, and the library runs where
positions and BSON make a hand-written rule hard. **Shipped** - YT Cluster
release notes 1.19.0 (array merge, word merge, `55409`) and 1.20.6
(DocumentDB merge).

## Proven on real nodes

The unit tests check the library; the topology suite checks the merge on
seven nodes and a replicated row. In nightly run `20261204-133615` (suite
`topology-1`, also the run the later `20261204-175924` reused),
`96_jsonb_merge.sh` passed 28 checks:

- the extension's `yt_diff_apply` gives the same document for two disjoint
  patches in either order, and an update of an absent key creates it;
- three nodes patching their own keys of one row at the same instant all
  committed, one of them after a retry on `40001`, and all seven nodes held
  the identical merged document;
- with node n4 holding its own value at key `k`, a write by n1 to another key
  committed, and n4 kept its `k` and received n1's change - the patch composed
  with a value its origin never saw;
- a write by n1 to `k` was refused with `55409`, left no trace on n1, and the
  disjoint write survived.

The third check is the property itself, and it needs no race: it fails
deterministically under a whole-value compare-and-set and passes under a
per-path merge. `96b_merge_more.sh` passed 50 checks in the same run, the
array cases among them: an element update over an array that grew elsewhere
commits, a middle insert against a diverged array is refused with `55409`,
and a keyed update over an element put in front elsewhere commits. Both
scripts also passed in run `20261204-050027`. **Tested.**

## Where the argument fails

- **A property, not a theorem.** The law rests on paired cases and on seeded
  random rounds. Nothing proves that the rule in `is_intersect2` is complete,
  that every pair it calls disjoint really commutes for every document.
- **No price.** `intersections` compares every hunk of A with every hunk of
  B, so its work grows with the product of the two patch sizes; that is read
  from the loop, not measured. No source benchmarks diff, apply or the
  intersection test against document size.
- **Not transactional on its own.** A failing hunk leaves the earlier hunks
  applied. A caller that needs all or nothing applies to a copy, as the
  cluster's merges do, or inside its own transaction.
- **An index is not an identity.** On a list, the rule protects positions, so
  a change at or above another patch's insert or removal is refused even
  when a human would see no conflict. Where the cluster merges arrays by
  position in its own code, a concurrent middle insert is caught only when the
  value now at the index differs from what the writer read.
- **Commuting is about the schema, not the cluster.** Whether a table's
  writes commute depends on what its documents mean, which only the schema's
  owner knows. That is why Part 1 chapter 16 keeps the merge opt-in per table.
- **No population figures.** The only split between disjoint and
  intersecting pairs is the synthetic one the commute test asserts. Nothing
  says how often real writes intersect, so nothing says yet whether the
  merge pays on a given workload.
- **The refusal has no procedure.** `55409` says *review the row*. No source
  documents a merge interface, an operator procedure or a reconciliation
  path for the refused write beyond that.

## What follows

Chapter 17 is the surface built on this theory: the `jsonb` and DocumentDB
documents of the cluster, the MongoDB API in front of them, what "neither
waits" costs when two writers share a row lock, and the measured price of
each commit level. Part 2 chapter 08 is the same library on the schema side,
as the patch between two schema snapshots. Part 1 chapter 23's `diff_data`
remains the tool for the other problem, two copies that have already
diverged.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (`diff-doc-rs`, MIT, `diff_doc` 1.2.0):

- `README.md` - the law and its four steps, the notice on array deletion,
  where patches intersect, formats, command line, features, tests;
  `release-notes/1.2.0.md`; `Cargo.toml`.
- `src/lib.rs`, `src/diff.rs` (`apply_mut`, `Hunk::apply`, `intersections`,
  `is_intersect`, `is_intersect2`, `touched`), `src/intersection.rs`,
  `src/vec_processor.rs` (`compute_vec_diff`), `proto/diff_doc.proto`,
  `locales/error.yml` (`DD-I001` to `DD-I009`).
- `tests/json`, `tests/txt`, `tests/patch_diff`, `tests/commute`,
  `tests/apply`, `tests/explain`, `tests/formats`.
- `.github/workflows/ci.yml`, `e2e.yml`; CI runs `ci` `46789997666`
  (2026-12-02) and `e2e` `47387410075` (2026-12-04).
- crates.io, `diff_doc` versions and features (read 2026-12-04).

Public (`yt-cluster-lite/tests`, PolyForm Noncommercial):
`topology/96_jsonb_merge.sh`, `topology/86_schema_block.sh`; nightly runs
`20261204-133615` (`topology-1`), `20261204-050027` (`topology-1`),
`20261204-175924` (`topology-3`); release notes 1.19.0, 1.20.6.

Internal, read for mechanism and not reproduced: the server's design of the
per-table `jsonb` merge, its merge and schema-gate code, and the design of
BSON apply in the extension.

External: P. Bryan, M. Nottingham (eds.), RFC 6902, "JavaScript Object
Notation (JSON) Patch", April 2013. M. Kleppmann, A. R. Beresford, "A
Conflict-Free Replicated JSON Datatype", arXiv 1608.03960 (v3, 2017).

Earlier chapters this one refers to: Part 1 chapters 11, 16 and 23; Part 2
chapters 01, 08 and 14; chapter 17 of this part.

<!-- nav -->
*[&larr; 4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite](15-hybrid-clusters-postgresql-mysql-sqlite.md) &middot; [up: Part 4](00-part.md) &middot; [4.17 Documents: MongoDB API, `jsonb`, and commuting patches &rarr;](17-documents-mongodb-api-jsonb-and-commuting-patches.md)*
<!-- /nav -->
