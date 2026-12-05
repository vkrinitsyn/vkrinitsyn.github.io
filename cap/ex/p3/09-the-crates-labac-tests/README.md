# 09-the-crates-labac-tests - what signon's LABAC tests check, and why no run of them was read

**Class: Illustrative** - no run of these tests was read for this book, so no
output is shown. The nightly's `deps` suite, in the run `20261204-050027`,
builds `signon` from its tree at 1.2.0 (the release published on crates.io on
2026-11-29) with its default features only. LABAC is behind
the feature `labac`, which is not among the defaults, and its tests are in the
module that feature switches on: none of them is compiled in that run, whose
87 tests are the rest of the crate. No other run of the crate was read. The
1.1.0 release notes record 197 tests passing with every feature; that is the
release's statement, read as **shipped**, not a run read here.
**Requires:** to run: a checkout of `signon` and `cargo`, built with the
feature, for example `cargo test --features labac,opa`. The tests marked
"database" below also need a scratch PostgreSQL the crate's test helper can
reach; without one they return early and pass having checked nothing.

**Chapter:** 3.09, *LABAC defined*
**Supports:** the sections *The subject is what LABAC knows of a person*, *The
action scale is cumulative; the ceiling caps it and no named level*, *Named
levels: the security access level, and any other name a table declares*, *A
level asked for is never above your own*, *The evaluator takes the highest
matching entry, then caps it*, *An entry on `*` crosses every department, and
the level still holds*, *The same six numbers read as what people decide* and
*OPA answers a named level when clearance lives elsewhere* - each claim the
chapter tags **shipped** with a test of its own in the crate.

## What it shows

| test (module `labac`) | what it checks | needs |
|---|---|---|
| `levels_come_from_the_resource_and_its_shared_parents` | one small tree: an entry of 5 capped to 3 by the label it matched through; a private table a shared parent entry does not reach; a literal label condition, with a label at level 0 capping nothing; an entry that is not shared stopping at its own resource; a ceiling of 4 cutting 6, with the reason saying so; a loop of parents ending; a resource that does not exist at 0 | nothing |
| `actions_reach_and_predicate` | a level of 3 allows update and not delete; an action with no level is refused until the kind's own map gives it one; the ids a subject may select, and the SQL condition over them; a subject with none gets a condition that is false; the scale's six actions at 1 to 6 | nothing |
| `rules_and_a_persons_row_give_named_levels` | a capture `L5` gives 5; the highest matched rule counts; a negative value, a word and a bad name give nothing; a rule's ceiling of 1 leaves a named level of 5 at 5; a per-person row stands over the rules, lower or higher, and moves the version; the same again moves nothing; a name is letters, digits and underscores | nothing |
| `the_levels_a_call_asks` | nothing asked is no top; a level at or below the person's own is taken; above it, a name the person holds none of, or a negative one is refused [further cases cut] | nothing |
| `tokens_and_levels` | a token minted for a level carries it as its top; one minted with none has no top | nothing |
| `the_token_page_and_the_levels_asked` | the token page mints a token for a level at or below the person's own, and refuses one above it or of a name not held | nothing |
| `a_shared_label_entry_is_judged_by_the_childs_label` | a label entry shared down from a parent is judged by the child's label | nothing |
| `a_persons_entry_and_the_roles_the_rules_give` | an entry for one person matches that person only while in the entry's group | nothing |
| `an_entry_on_every_resource` | an entry on `*` reaches every resource of its kind, the private one too, and is the reason given; an entry on one resource is no entry on all; a ceiling caps it; an entry whose condition reads the resource's own label gives nothing for every resource; a person's own entry on `*` | nothing |
| `the_approval_scale` | view 1 to override 6; no name on both scales; no action that takes an approval back; to approve is not to veto; a kind's own level for approve; a ceiling of 3 stopping a veto | nothing |
| `opa_gives_the_levels_of_its_kinds` | a policy server's level raising and lowering `signon`'s for the resources it names; asked once per version, again when the version or the kind's resources change; the ceiling over it; a kind it is not set for; an error or an empty answer granting nothing | the `opa` feature; a stand-in server the test starts |
| `levels_in_the_database` | a rule with a level stored; a per-person row set and removed, each moving the version at once; a resource with the id `*`, or a parent `*`, refused | database |

Two further groups are in the same module and are other chapters' subject:
the mapping rules and the subject's version (chapter 10) and what the SQL half
reads (chapter 11).

## What to look for

- **One function, many answers.** The evaluator's test, the actions' test,
  the `*` test and the approval test all go through the same level and the
  same "allowed when above 0 and at least the action's".
- **Two scales kept apart.** The named-level test is where the ceiling is
  shown not to touch a named level; the evaluator's test is where it cuts an
  entry's level.

## What it cannot show

- **That they pass.** No log of them was read. Running them takes a build
  with the feature; the database ones take a scratch PostgreSQL too.
- **The named-level answer of a policy server.** No test is aimed at it; the
  chapter tags it **shipped** in the crate.
- **Enforcement.** Every test here decides; none filters a row. The policies
  built from a level are `ex/p3/09-levels-in-the-policies/`.

## Source

The test names, their module and what each checks are read from `signon`'s
LABAC tests and source, which are internal and are not reproduced; the
feature gate from the crate's manifest and the module's declaration. The
nightly's `deps` log of the run `20261204-050027` for their absence from the
87 tests it ran, and `signon/release-notes/1.1.0.md` for the 197.
