---
published: false
---

# 4.16 Commuting patches: the row change that blocks nobody - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The law, and the condition that makes it one**
   States the chapter in one line and marks it conditional: `Base + patch_A +
   patch_B = Base + patch_B + patch_A` **if patch_A and patch_B are disjoint**
   - the IMPORTANT block of `diff-doc-rs/README.md`, with the four numbered
   steps below it (produce A, produce B, test for disjoint, apply in ANY order
   on ANY host). Establishes that the mechanism is a published MIT crate,
   `diff_doc` 1.1.0 (`diff-doc-rs/Cargo.toml`, `version.md`), so every claim
   that follows is runnable; and that p1/16 already promised this chapter as
   the theory under its merge path
   (`cap/p1/16-consistency-as-configuration.md` lines 194-211).

2. **Blocking nobody is not a lock held for less time**
   The distinction the chapter exists for. A lock makes the second writer read
   the first's value, so the conflict never arises - and the cluster's own
   test script says exactly that about `cluster_commit=ALL`: every node is in
   every party, the party's row locks serialise two writers on one row, 'a
   better outcome than detecting it' but it would test the row lock rather
   than the commute path (`yt-cluster-lite/tests/topology/96_jsonb_merge.sh` lines
   44-50, with `half` chosen because it is what a real table runs). A
   commuting patch removes the need to serialise; it does not shorten the
   window.

3. **Three-way, because two images cannot tell a merge from an overwrite**
   Why compare-apply against a base rather than last-writer-wins or a lock.
   The README's own framing is 3-way offline compare-apply; the sharpest
   supporting evidence is negative and comes from the consumer: ytserv rejects
   `diff_doc`'s own `txt::Mismatch` for text columns because 'its patch
   applies by line index without checking what the line holds, so it cannot
   tell a clean apply from an overwrite' (`yt-cluster/ytserv/merge.md` §2.3).
   Also states plainly what the library does not provide: `apply_mut` is
   documented as non-transactional with partial updates possible
   (`diff-doc-rs/src/lib.rs`), so 'transactional' is the caller's transaction,
   not the library's.

4. **A patch is hunks: a path, and one of six actions**
   The data structure, before any rule about it. A hunk is `{"p": [...], "v":
   {...}}`; a path element is `{"n": name}` in a map or `{"i": index}` in an
   array; the actions are Remove, Update, UpdateTxt, Insert, Swap, Clone
   (`diff-doc-rs/proto/diff_doc.proto`, `src/generic.rs`). Each action's exact
   effect on maps and arrays is lifted from the hand-written patches of
   `diff-doc-rs/tests/apply/mod.rs` (`map_actions`, `array_actions`,
   `nested_paths`, `text_actions`), including the twelve typed errors each
   with a `DD-Ennn` code.

5. **On a map, disjoint is a test on paths**
   The map half of the rule, with the three reasons that bite there: a node
   changed by one and inside it by the other (`Inside`), one node changed
   differently by both (`SameNode`), and a node taken as a map by one and as
   an array by the other (`NodeKind`) - `diff-doc-rs/src/intersection.rs` for
   the enum, `src/diff.rs::is_intersect`/`is_intersect2` for the rule,
   `tests/json/case8` (a node removed, changed inside) and `case12` (one
   value, two updates) for the worked cases, `tests/json/case4` for keys added
   and removed that do commute.

6. **On a list, disjoint is index arithmetic - and a delete below an update is
   the shape that fails**
   The hard case the plan names, stated as the code states it: a Remove at
   index a intersects anything at b when a < b, and two Removes at different
   indices always intersect; an Insert or Clone at a intersects when a <= b,
   except two identical inserts at one index, which merge; Updates intersect
   only at the same index with different values
   (`diff-doc-rs/src/diff.rs::is_intersect2`). The README's Notice says it in
   one sentence; `tests/json/case11` is the refusal (a swap with an element
   removed between the swapped), `case2` and `case6` are the list changes that
   do commute.

7. **Swap and clone shrink the patch, and cost it an extra path**
   Why the vocabulary goes beyond insert/update/delete: 'to reduce patch
   size', not to add expressiveness (`diff-doc-rs/README.md`), computed by the
   minimum-change search in `src/vec_processor.rs::compute_vec_diff`, where a
   Clone of an element already in place sends no value at all. The price is
   stated too: `touched()` in `src/diff.rs` makes a Swap or Clone read a
   second path, so it intersects with a change to that other element
   (`Reason::OtherElement`, `tests/json/case9`, `case10`); out-of-range or
   self-targeted swaps and clones are no-ops
   (`tests/apply/mod.rs::array_actions`).

8. **Refusing is the design: the pair, the reason, and a SQL state that says
   do not retry**
   Two halves. The library's: `intersections()` returns every non-commuting
   pair with A's hunk index, B's, the reason and the place as a JSON pointer,
   a line, or a GNU patch's base lines - nine reasons, nine stable `DD-Innn`
   codes in six languages (`diff-doc-rs/src/intersection.rs`,
   `locales/error.yml` 165-224, `tests/explain/mod.rs` asserting the exact
   reason and path of each intersecting case). The cluster's: the refusal
   surfaces as SQLSTATE **55409** and not **40409**, because class 40 tells
   every driver to retry and a retry re-reads and discards one of the two
   edits - the one action that cannot converge
   (`yt-cluster-lite/tests/topology/96_jsonb_merge.sh` lines 440-470; p1/16's
   SQL-state table for 40409's ordinary meaning).

9. **The same law over text, GNU patches and five other formats - and the wire
   that carries it**
   One law, three arithmetics, seven document types. Lines, with
   `BothMoveLines`/`LineMoved`/`SameLine` (`diff-doc-rs/tests/txt/mod.rs`
   cases 4-9); GNU hunks through diffy, with `HunksOverlap` and the two
   identical patches that apply once (`tests/patch_diff/mod.rs` cases 1-4);
   and JSON, YAML, TOML, XML and BSON reaching the same generic document, each
   merged and round-tripped in `tests/formats/mod.rs`. The patch travels as
   `proto/diff_doc.proto`'s `Mismatches` or as one JSON string
   (`tests/apply/mod.rs::mismatches_display_as_json`), and `diff-doc-rs/c/`
   applies in C what Rust produced, which is how the PostgreSQL extension gets
   `yt_diff_apply` and `yt_diff_apply_bson` (`yt-cluster/bson.md` §§1-4).

10. **How the law is tested: paired cases, 3000 seeded rounds, and a 90%
    gate**
    The test discipline, which is also the chapter's evidence class: a case
    with a `result` must not intersect and must give that result in both
    orders; a case without one must intersect - stated in
    `diff-doc-rs/README.md` §Tests and enforced by `tests/json/mod.rs::check`,
    `tests/txt`, `tests/patch_diff`. `tests/commute/mod.rs` does it on random
    changes from a seeded LCG, 3000 rounds by default, and asserts the
    population is non-trivial in both directions and that Clone appears in at
    least 2% of patches. CI runs five feature sets plus the C library with
    BSON, and fails under 90% line coverage (`.github/workflows/ci.yml`).
    Status: **tested** as a property, not proved and not measured.

11. **Use one, shipped: the schema gate compares a node's schema with the
    leader's**
    The first in-cluster use, and the one that is shipped (S0,
    `yt-cluster/topology-todo.md`; `rdbm.md` line 43).
    `ytserv/src/state/schema.rs` builds each table's schema as a generic
    document, takes `Mismatch::new(leader, mine)`, returns Clear on length
    zero, and otherwise reads the differing column names off the serialised
    hunks (`columns_in_diff`, deliberately off the wire shape rather than the
    typed struct), with a verdict TTL and the rule that a column SchemaGuard
    would amend is no block. Note honestly: this use needs the diff and its
    paths, not the commutation test - before any data is compared
    (`diff-doc-rs/README.md` NOTE, `sge_worker.md` §§5, 7).

12. **Use two: documents - and the three places the cluster merges in its own
    code instead**
    The corrected version of the plan's second use. `ytserv/merge.md` is
    explicit that the jsonb path diff is computed on `serde_json::Value`,
    **not** diff_doc's `GenericValue`, whose untagged `Numeric` reads `"1"`
    and `1` alike and would drop a string-to-number change (§2); that
    `merge_text` is **not** `txt::Mismatch` (§2.3); and that diff-doc-rs is
    what runs for the array case that is neither same-length nor a pure append
    (§2.1, `[merge-keyed]`) and for DocumentDB's BSON documents, where both
    nodes write keys sorted with `_id` first so they hold identical bytes
    (§2.4). Pillar 28 (`yt/pillars.md`) is the claim; this section is the
    division of labour behind it.

13. **Proven on real nodes, and what the first run found**
    The integration evidence, with its history, from
    `yt-cluster-lite/tests/topology/96_jsonb_merge.sh`: the first run failed for
    the right reason - `ClusterCommitMerge` was declared in `cluster.proto`,
    surfaced by `yt_info`, and read by nothing, so the apply was a
    whole-column compare-and-set; two writers on disjoint keys failed each
    other's precondition, the later matched zero rows, logged `[cas-miss]` and
    committed anyway, and seven nodes kept two or three keys each. And the one
    deterministic assertion the change exists for, which needs no race: n4,
    holding its own divergent `k`, still takes n1's patch to `other` - the
    patch composed with a value its origin never saw. Plus the test's own
    confession that it sat committed and structurally incapable of running.

14. **Where the argument fails**
    Concedes what the sources concede: the law is a property test over 3000
    seeded rounds, not a proof, and no source states a complexity bound or a
    patch-size limit for `intersections`, which compares every hunk of A
    against every hunk of B (`src/diff.rs`); the library's apply is
    non-transactional and can partially apply (`src/lib.rs`), so
    transactionality is borrowed from the caller; an element's identity in a
    list is its index, so a concurrent middle insert is caught only when the
    value now at that index differs (`ytserv/merge.md` §2.1); whether a write
    commutes is a fact about the schema's shape and only its owner knows,
    which is why p1/16 keeps the merge opt-in and narrow; and no source says
    how often real patches intersect, nor what a producer should do with a
    refused one beyond surfacing it to whoever can decide.

15. **What follows**
    Chapter 4.17 is the surface built on this theory - the MongoDB API and
    `jsonb` documents, two writers on different paths both landing; chapter
    2.08 is the schema side of the same diff; chapter 1.23's `diff_data` is
    the row-level cousin and a different problem, reconciling two databases
    after the fact where this keeps two writers from needing reconciliation at
    all (`cap/p1/23-divergence-and-how-a-copy-is-repaired.md`,
    `cap/p4/16_status.md` stub contract).

## What no source provides

- No cost figure anywhere for the mechanism itself: no benchmark of diff,
  apply or intersection against document size or hunk count, and
  `96_jsonb_merge.sh` asserts outcomes rather than timing. A chapter that
  claims a row change 'blocks nobody' should be able to price the patch
  computation, and nothing in the sources does.
- No complexity bound or patch-size limit is stated for `intersections`. The
  O(|A|x|B|) hunk-pair loop is visible in `src/diff.rs`, but deriving a bound
  from reading the loop is the chapter's own work, not a source's. The only
  bounds that exist (64 changed elements, 4M text cells) are ytserv's for its
  own merge, not diff_doc's.
- No proof, no model check, no formal statement of the commutation law. The
  evidence is paired cases plus a seeded random property test; the chapter
  must say so rather than imply a theorem.
- No source positions the library against the literature. CRDTs, operational
  transformation, JSON Patch (RFC 6902), diff3 and git's merge are the frame a
  working engineer will reach for, and the chapter has to bring that in from
  outside the named sources.
- No guidance on what a producer does with a refused patch. The sources say
  the refusal is 55409 and 'surfaces to whoever can actually decide'; no retry
  policy, merge UI, operator procedure or reconciliation path is documented
  anywhere.
- No population statistics. The only apart/together split is the synthetic one
  `tests/commute/mod.rs` asserts; nothing says how often production writes
  intersect, so the chapter cannot say whether the opt-in merge pays.
- No source documents diff_doc's own equivalent of ytserv's word-level merge
  or the diff3/git touching rule, so the comparison in the 'three-way' section
  is one-directional: the chapter can say why ytserv declined `txt::Mismatch`,
  but not what diff_doc would do instead.
- The `swap`/`clone` minimisation has no stated metric: `compute_vec_diff` is
  documented as finding 'minimum changes', but no source gives the size saving
  on any real patch, so the 'shrink the patch' claim can be shown in a case
  and not quantified.

## In the contract, in no source read

- `cap.md` §3.3 'merge rule', the plan's third named source, does not exist.
  §3.3 of `vkrinitsyn.github.io/cap.md` is Programmable Synchronization Rules
  - write quorum, read level, partition behaviour per table - and the word
  merge appears nowhere in that file except 'no forked or patched Postgres'.
  The merge framing the chapter actually inherits is in the written chapter
  `cap/p1/16-consistency-as-configuration.md` (lines 186-211) and in
  `yt-cluster/ytserv/merge.md`. The plan row should be corrected to name
  those.
- 'Two writers on one `jsonb` document' as a use of this library is only
  partly true. `ytserv/merge.md` §2 says the jsonb path diff is computed on
  `serde_json::Value` and **not** on diff_doc's `GenericValue`, for a stated
  reason (its untagged `Numeric` reads "1" and 1 alike and would drop a
  string-to-number change), and §2.3 says `merge_text` is **not**
  `txt::Mismatch`. diff-doc-rs runs for the awkward array case (§2.1), for
  DocumentDB BSON documents (§2.4), and for the schema gate. The thesis
  survives only in that corrected form, which section 12 of this skeleton
  states.
- 'Transactional' is not a property any source attributes to the library.
  `src/lib.rs` documents `apply_mut` as 'non-transactional behavioral, partial
  updates possible either on fail_fast!'. The transaction is the caller's -
  ytserv's 2PC or the party's session - so the chapter cannot claim the
  library provides it.
- The schema gate is described in the plan and the README as the place where
  the law is used; the code uses `Mismatch::new` and `len() == 0` plus the
  hunks' paths, and never calls `is_intersect` or `intersections`
  (`ytserv/src/state/schema.rs`). It is a use of the diff, not of the
  commutation test, and the chapter must not present it as the latter.
- Nothing supports an implied claim that most real writes commute or that
  refusals are rare. p1/16 says the opposite in spirit: whether a write
  commutes is a fact about the write's shape and only the schema's owner
  knows, which is why the merge is opt-in and narrow.

## On the sources

Read in full: diff-doc-rs/README.md (6.9K, the law, the four steps, the Notice
on array deletion, the nine intersection reasons, the format list, the
features, the test discipline);
diff-doc-rs/tests/{json,txt,patch_diff,commute,apply,explain,formats}/mod.rs
plus integration_test.rs and lang.rs (~32K of Rust, all with doc comments that
name what each case settles); tests/json/case{6,7,8,11,12} data files;
diff-doc-rs/src/{lib.rs,intersection.rs}; src/diff.rs lines 167-400 (the
is_intersect / is_intersect2 rules, PathRange, touched, pointer) and its head
(Hunk::apply); src/vec_processor.rs head (compute_vec_diff, the minimisation
and the Clone-already-in-place case); Cargo.toml, version.md,
proto/diff_doc.proto, c/Makefile, locales/error.yml lines 165-224,
.github/workflows/{ci.yml,audit.yml}. Cluster side: yt-cluster/ytserv/merge.md
(25.7K, read §§1, 2, 2.1, 2.2, 2.3, 2.4, 2.5); yt-cluster/bson.md §§1-5;
yt-cluster/ytserv/src/state/schema.rs (the diff_doc call sites and their
surrounding comments); greps confirming the consumer set in
ytserv/ytpgc/ytcluster-types; topology-todo.md and rdbm.md for the S0 shipped
status. Tests: yt-cluster-lite/tests/topology/96_jsonb_merge.sh (25K; read the
130-line header, the section map and the 'THE merge property' block with the
55409/40409 argument); 96b_merge_more.sh exists (22K) and was not read in
detail - it covers increments, text and arrays and is worth a pass before
writing section 13. Book: cap/PLAN.md §4 Part 4 row 16 and §'Where the source
material is'; cap/p1/16-consistency-as-configuration.md (29.9K, the model, and
its lines 186-211 which hand this chapter its contract); cap/p4/00-part.md;
cap/p4/01-the-glue-moved-into-the-database.md (15.8K, the contract-publishing
discipline this chapter inherits); yt/pillars.md pillar 28;
cap/p4/16-commuting-patches-*.md and 16_status.md, which already exist as
step-1 stubs carrying the contract. Two notes on provenance: cap.md §3.3 is
not a merge-rule source (see unsupported); and yt-cluster/diff-doc-rs/ is a
byte-identical sibling checkout of the library at the same 1.1.0 - the plan's
diff-doc-rs/ is the one to cite. Nothing the plan's row names was missing
except the cap.md section.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Закон - и условие, при котором он закон
2. Не блокировать никого - это не то же, что держать блокировку меньше
3. Три версии, потому что по двум не отличить слияние от перезаписи
4. Патч - это список правок: путь и одно из шести действий
5. В словаре «не пересекаются» - это проверка путей
6. В списке «не пересекаются» - это арифметика индексов: удаление ниже
   обновления не коммутирует
7. swap и clone сокращают патч и добавляют ему ещё один путь
8. Отказ - это замысел: какая пара, почему, и почему 55409, а не 40409
9. Тот же закон над текстом, GNU-патчем и ещё пятью форматами - и провод, по
   которому едет патч
10. Как закон проверяют: парные случаи, 3000 посеянных раундов и порог 90%
11. Применение первое, в проде: шлюз схемы сравнивает схему узла со схемой
    лидера
12. Применение второе: документы - и три места, где кластер сливает своим
    кодом
13. Проверено на живых узлах - и что нашёл первый прогон
14. Где аргумент не работает
15. Что дальше
