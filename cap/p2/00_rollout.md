---
published: false
---

# The rollout chapters - collected source material

*Not book content.* Chapter 13 is being rewritten and **two chapters are
reserved** for the questions that pass turned up: restricting a rollout to the
cluster, checking that nodes and versions are compatible, and what to do when
they are not. Those chapters are being specified in a separate session and are
not written from here. This file is their **source material, collected** - what
the change request decides, what is shipped today, what the author's article
series argues, and which questions nobody has answered - so that session starts
from it instead of finding it again.

Nothing here is a chapter outline. Where a claim is a design position rather
than behaviour, it says so, because the central fact about this subject is that
**almost none of it is built**.

## The authoritative source

**`../../sge/rollout.md`** - *Change request: a schema rollout across nodes*.
The book had not been citing it; it is now in [the plan](../PLAN.md) under
*Where the source material is*. It dates itself **2026-12-01** and settles all
three questions in a table of the owner's own answers. One document for the
whole change, a part per project.

**It is being written while this is being written.** It was 6.7 K when this
file's first draft read it and 9.7 K an hour later, the difference being the
*Built in sge* section below - which moved half this subject from *nothing is
built yet* to *built, tested, not published*. **This file reflects the 9.7 K
version.** Anything here that `rollout.md` now contradicts is this file being
stale, not the change request being wrong, and the chapters are written from
`rollout.md` rather than from here.

Its ten decisions, which are the spine of both reserved chapters:

| # | question | the answer |
|---|---|---|
| 1 | writes: one node or any | **any node writes**; a new column reaches members without it |
| 2 | how compatibility is judged | **not from a script** - from the schema a migration leaves, diffed with the schema before |
| 3 | where the diff comes from | the roll's row (from a CI, tested on staging); else one kept from past rolls; else a **trial** |
| 4 | the diff file | a YAML diff by **diff-doc-rs** of the schema dump before and after, marked with (V version, R tag) |
| 5 | which node is the trial | a **follower, never the leader** - the origin when it is one; no leadership change |
| 6 | which nodes go spare | **the trial node only**; the others migrate while serving, as today |
| 7 | a compatible verdict | the roll goes on in turn; a member not yet migrated **drops the columns the diff names as new, only when the row holds the default or NULL** |
| 8 | an incompatible verdict | **refused unless forced**; forced, the roll runs all at once with writes to the changed tables paused |
| 9 | no node sparable and no diff | as incompatible: refused unless forced; forced **pauses the cluster** - fine on two or three nodes, four or five can spare one |
| 10 | where it is kept | that one document, a part per project |

**The ten decisions above are `design`** - the document says so, and decision 7
onwards is YT Cluster's half, which is still open.

## What sge 2.6.0 has built, and what is open

`rollout.md`'s *Built in sge (2.6.0, 2026-12-01, not published)* section, with
`../../sge/version.md` line 1 as its release note. Status for every item here:
**built and tested, not published.** Not `shipped` - a reader cannot install it
- and not `design` either, which is what the earlier draft of this file said.
A chapter that leans on it says which version it is waiting for.

- **`sge snapshot`** (and the `snapshot_text` the cluster's checks call) now
  writes each column's index - still a schema file: a column carries its
  strictest unique index, fewest columns first, and columns of one name make a
  composite. A YAML snapshot **starts with a mark**, as a comment because a
  schema file has no key for one:
  `# sge-mark: {"version":"1.4","tag":"v1.4"}` - the last `V` version applied
  and the tag the `R` scripts last ran with, taken from sge's history for the
  run's target. No history, no mark; a history that cannot be read is logged
  and the snapshot written anyway.
- **`sge diff --diff_before=<file> --diff_after=<file>`** writes the diff file
  on standard output: `from` and `to` (the two marks), `compatible`,
  `incompatible` a line each in sge's own language, `added` (the columns added
  to tables that existed before, with schema, table, column, default,
  nullable), and `patch` - diff-doc-rs's hunks read by name, so that the
  snapshot before plus the patch is the snapshot after.
- **A library for YT Cluster**: `sge::dbm_rollout::diff(before, after)` over two
  snapshot texts is the `Rollout`; `Rollout::parse` reads a diff file back - a
  CI's or a kept one - and **refuses one whose verdict does not match its own
  lines**; `Rollout::to_yaml` writes one; `Mark::of` reads a snapshot's mark.
- **Tests**: `dbm_rollout_test.rs` covers the types that widen, the mark, each
  rule, the file written and read back, and the patch applied; plus, on a
  database of the test's own, three migrations snapshotted with their marks,
  indexes and verdicts; plus `sge diff` over two files.

**The verdict rules, as built** - compared by name, table by table, column by
column. These supersede the coarser list the change request's design half
carries, and they are the ones a chapter states:

| compatible | not compatible |
|---|---|
| a schema, table or index added | a schema, table or column dropped - **and a rename is a drop and an add** |
| a column added nullable, or with a default (a serial's sequence counts) | a column added NOT NULL with no default |
| a type widened | NOT NULL set |
| NOT NULL dropped | a type narrowed, or changed |
| a default changed | a primary key changed |
| a foreign key or an index dropped | a foreign key given to a column that existed before |
| a unique index on new columns only | a unique index on columns that existed before, or an index made unique |

**Widening** is defined, not left to judgement: a longer length or none, a wider
integer or float, `char` to `varchar` or `text`, and `numeric(p,s)` when neither
its integer digits nor its scale shrink.

**What the verdict does not judge at all**, because a snapshot does not hold
them: **CHECK constraints, functions, triggers, a view's query** (a view is read
as a table, so only its columns), **an index's expression and WHERE clause**,
and a second index on a column that already has a stricter one. This is the
same hole article 03 found from the other side - in-database code is outside
the schema comparison - and the design confirms it rather than closing it. A
compatibility chapter that does not say this is claiming more than the tool
does.

**Open, per the document's own last line:** YT Cluster's part - the trial, the
gate, the forced roll, and the apply's drop at default - and its topology
tests; and publishing sge 2.6.0, which YT Cluster then builds on. So the
mechanism that *judges* a change exists and is tested, while everything that
*acts* on the verdict does not.

## What is shipped today

From `rollout.md`'s own *Today* section, and from the code the article readers
checked. This is the half chapter 13 currently describes, and the only half a
chapter may call shipped.

- **A roll exists.** An operator's row in the history table starts it; each node
  applies the version with an ordinary `sge` run against its own database, one
  node at a time, its origin first and the leader last; the first failure halts
  it everywhere. Nodes serve traffic throughout and none changes its role. An
  all-at-once mode runs every node together.
- **In published sge, nothing classifies a change as backward compatible.**
  `sge --plan` lists statements without a verdict, and in a dry run a `V` or
  `R` script shows as its name only - what SQL it changes is known after it has
  run. This is the gap the change request exists to close, and it is the
  sentence the compatibility chapter starts from - but it has to be said of
  **published** sge, because 2.6.0 closes it and is built. Saying it flatly
  would be wrong by the time the chapter is read.
- **A member never drops a column it does not have** (YT Cluster, decided
  2026-10-12). Once a node has a new column a write there names it, members
  without it refuse, and the write fails on every node until the roll is done.
  Today's remedy is to pause writes to the changing table, or to retry.
- **Spare is a real membership state** - outside the quorum, never a candidate
  or writer, still taking replication; a follower becomes spare by a pause the
  leader grants, refused below quorum unless forced. **The roll does not use
  it.** The trial node of decision 3 is the first thing that would.
- **`logdb*` is on the worker's refuse list.**
  `../../yt-cluster/sge_worker.md`, *What the worker runs sge with*, puts it
  under *Not part of a roll* with `dry_run*`, `snapshot*`, `superset*`,
  `out_format`, `config_file` and `createdb*`; one of these, or a key `sge` does
  not know, is **refused at the statement** when written into `yt_config`
  module M. So a roll's history is local to each node by construction, and the
  external-ledger arrangement article 05 proposes is not available to one.
- **One restriction fails silently instead of being refused**, and it is a
  different kind from the one above: `sge` reads a setting left unset from an
  environment variable of the same name, which is why `sge_worker.md` tells
  operators to keep `LOGDB_NAME` and its like out of `ytserv`'s environment.
  The `yt_config` route refuses the key; the environment route does not, and
  would redirect a node's history out of its own database with nothing saying
  so.
- **There is no standing cluster-wide view of which version each node is at.**
  `db_target` is in `sge_worker.md`'s *Set per node by ytserv* list, so an
  operator cannot label a node's history, and `sge info` answers for **one**
  node. What exists instead is an on-demand check: a `yt:plan`, `yt:snapshot`
  or `yt:dump` row inserted into `public.sge_history`, answered into
  `public.sge_history_check` and `public.sge_history_check_groups`, plus
  `yt_info('E')`'s `sge` row and
  `select distinct script_tag from public.sge_history where ok`. If the
  compatibility chapter says where an operator looks to decide whether the
  nodes agree, that is the inventory.
- **The history lock is per target, not per table.** `../../sge/src/dbm_log.rs`,
  `load_all`, takes
  `select version from <schema>.<table> where target = $1 and source_type='S' and source='baseline' for update`
  before reading the history, and the already-deployed lookup filters on
  `target` as well. One history table therefore carries several targets side by
  side, and two migrations serialise only within one target. That row-level,
  per-target lock is the primitive under whatever a rollout's unit turns out to
  be - and it pairs with chapter 13's own recorded gap, that no source says how
  an operator sequences one migration across several databases on one cluster,
  or whether two rolls in two databases may run at once.
- **In-database code is outside the schema comparison.** A history row records
  the checksum of the script file that ran, not the body of the function that is
  installed, and the snapshot path reads no functions, triggers or views at all
  (`../../sge/README.md`, *Schema snapshot restriction*). A node whose function
  was hand-patched, or where an `R` was deployed from a different file, reads as
  matching at every depth except `pg_dump`.
- **`--etl=clean` is the only generated statement in either repository that
  deletes rows from a user table** (`../../sge/src/dbm_etl.rs:890`, checked
  across both). A roll restricted to part of a cluster and run with `clean`
  leaves restricted and unrestricted nodes holding different row sets, with no
  signal.
- **A dictionary's history row is not evidence that two nodes hold the same
  rows.** A `D` row is matched on the file's name alone rather than on
  `(target, source_type, version)`, and an unchanged file is not re-checked
  against the database (`../../sge/src/dbm_etl.rs:518-526`). Nothing else in
  `sge` supplies a per-node statement about reference data either.

## What the article series argues

The seven articles in `../p4old/` are the author's own and **predate the
cluster**. They are `asserted` design positions and worked single-database
practice, never measurement, and they are most useful as the prior statement of
each problem - cite them for the question, not for the answer.

### Restricting a rollout

- **Blue-green, mapped onto database roles** (article 04): the active
  application environment linked to the master, the secondary to a follower,
  the master detachable - migrate the half nobody is routed to, then switch.
  This is the clearest statement of the intent in the series. It needs
  re-grounding, because decision 1 says any node writes; the shape it maps onto
  in the current design is the **trial node** of decisions 3 and 5.
- **The five-step sequence** (article 04): pick the environment, route load off
  it, deploy, smoke-test without load, then switch. It is the only place in the
  series that argues for taking something **out of service** before migrating it
  rather than migrating it while it serves - and decision 6 refuses that for all
  but the trial node. A useful foil rather than a source.
- **The canary** - step 4's partial traffic switch - **has no counterpart
  anywhere in `sge` or `yt-cluster`.** If the restriction chapter wants the idea
  of proving a migration on a subset before committing the rest, this is the
  author's own prior statement of it.
- **The four-slot gate** (article 06): DB, verify DB, app, verify app, with a
  verification between each pair; stated as the reason to keep schema-change
  code out of the application repository. **It overlaps chapter 12's bullet 11,
  which has three slots and no verification steps** - one chapter has to own the
  four-slot form.
- **A rehearsal before any roll** (article 06), offered as the substitute for an
  undo: dump, restore, obfuscate, propagate - a near-prod copy on pre-prod and,
  sampled down, on dev and local databases, plus a stress test with statistics
  compared before and after. If the restriction chapter needs a rule for what
  must have happened before a cluster roll is allowed, this is its source.
- **An `R` re-deploy is itself a roll** (article 03): edit the file, the
  checksum differs, the script runs again - and it fans out node by node like
  any other. So restricting a rollout has to cover a **code-only** roll as well
  as a DDL roll, and say whether the narrower restriction is allowed for one.

### Node and version compatibility

- **Phase-1 verification** (article 04): run the **old** application against the
  **new** database and exercise its main components before deploying new code.
  This is the article's entire operational definition of *compatible*, and it is
  the human procedure an automated check replaces. The chapter should say what
  the check can and cannot see that a human exercising the application could.
- **Compatibility is code as well as catalogs** (article 03): the rule *keep
  backward compatibility in `R` scripts* is the code-side obligation during a
  mixed window, when a function body re-deployed node by node means a period in
  which nodes run different bodies against callers on two releases. The schema
  gate judges catalog differences only; **nothing in any source read judges a
  function-body difference between nodes.**
- **Which code version a node runs cannot be answered from the ledger**
  (article 03, with the code above). The article's only answer is a convention -
  a version and ticket comment inside the function body.
- **The other axis, which is not this chapter's** (article 06): the article's
  compatibility requirement is *application code against schema version* - its
  CI/CD point 5 says tracking script execution is not enough, the deploy must
  also check that the application code matches the database version. If the
  reserved chapter is about node-against-node, that axis belongs to chapter 15,
  and the chapter should say which one it means.

### What to do when they are not compatible

- **Never reverse an applied version; write a new forward script and ship it**
  (article 06 §2). The argument: an UNDO is itself a forward script to a state
  the developer only *believes* preceded the change; a tested forward script is
  often faster anyway; and reversal is categorically not for production. This is
  the author's own answer to the question.
- **Why reversal breaks a cluster-and-application pair** (article 06), which is
  the concrete failure the chapter has to show: the application version deployed
  after the schema needs the new column, so rolling the schema back does not
  make the application slow, it **breaks** it - and rows written into the new
  column since the roll are destroyed by the reverse script. Plus the
  manual-reversal hazard: a mistyped version boundary dropping tables that hold
  data.
- **The author's options, ranked as he ranks them** (article 03): first, do not
  get there - honour backward compatibility, because dropping the added tables
  and columns on production can be worse than the mismatch; second, for code
  only, put the previous function body back by clearing its recorded checksum so
  the repeatable re-deploys; last, backup, deploy, restore, **practised in
  advance**. Explicitly not on the list: a schema rollback. His two reasons
  against one - an operator typing `10` for `1.0` and deleting everything, and a
  rollback script needing the same testing as the deploy script including the
  judgement only production can make - are also the argument for the
  restriction chapter: they are reasons to refuse hand operations against a
  cluster rather than to document them.
- **A sanctioned degraded mode** (article 06): when a change cannot be made
  compatible at all, stop the application, or put it into maintenance
  (read-only) mode **without** closing the application or its database
  connections. Framed as *ordinary changes without a stop, but a stop is always
  available if the change requires it*. Neither `sge` nor the worker offers
  this; it is a restriction on the rollout rather than a property of the schema.
- **The case with no option left** (article 03): a schema changed in place
  without a version bump - stated as a hard limit, since no earlier declaration
  remains addressable anywhere. If the compatibility chapters define a version a
  node can be checked against, they should say what that version means for an
  `S` file that runs on every pass and is recorded only when it changed.
- **Two cases with nothing to reverse** (article 06), which bound the chapter's
  scope: a deploy that refused because the object already existed, and a deploy
  interrupted while running slowly. Neither is a rollback problem, and both
  overlap chapter 14's halted-roll material.
- **The vocabulary gap.** The articles have two outcomes only - it works, or it
  breaks - with no notion of a verdict, a forced roll or a refusal. The
  three-way decision is already drafted in `rollout.md` (decisions 7, 8, 9).
  Cite the articles as the prior statement of the problem, never of the answer.

## What is explicitly not rollout material

Recorded so it is not mistaken for this subject later.

- **Article 01** (parallel backend development) is single-database and
  pre-cluster throughout: one table, two developers, no nodes. It carries one
  **caution**, though: its merge argument ends in *the apply tolerates the
  order*, which is a property of one declaration applied to one database and is
  tempting to read as convergence across nodes. It is not. Chapter 4's outline
  already records that no source states that re-applying one declaration on
  every node of a multi-master cluster lands the same schema on each, and `sge`
  connects to no peer (`../../sge/README.md`, *YT Cluster*). An
  order-independence claim needs its own source.
- **Article 02**'s version grammar - the semver parsed out of a script's file
  name - and its ordering rule belong to chapter 3. A chapter on node and
  version compatibility is about node software and schema versions agreeing
  across a cluster; that article's *версионность* is only the number in a file
  name.
- **Article 07** (ETL) has nothing: single-database from start to finish. The
  two cluster consequences listed under *What is shipped today* were derived
  from it plus the code, and are offered as derivations rather than as the
  article's material.
- **The halted roll** is chapter 14's, and chapter 13 sections 7 and 8 already
  own the failure that halts everywhere and the leader taking over a dead
  worker. Article 03 adds nothing to the halted case - its subject is the roll
  that succeeded and was wrong.

## Rulings the reserved chapters need

1. **Node-against-node, or application-against-schema?** Both axes are called
   compatibility in the sources. Chapter 15 owns the second one.
2. **Which chapter owns the four-slot gate** - the reserved restriction chapter,
   or chapter 12, whose bullet 11 has three slots and no verification step?
3. **Does a code-only roll get a narrower restriction than a DDL roll?**
4. **Is "what to do when a node is mid-script" the incompatibility chapter's
   question or chapter 14's?** Article 02 is the only written statement that a
   `V` script which opted out of the single transaction and failed partway is
   re-executed **from the first line of the file** on the next attempt, with its
   earlier statements already committed. The sentence and its citation go
   wherever that question lands.
5. **Does the reserved chapter claim halt handling at all,** or does it stay
   with chapter 14 and the two no-op cases with it?
6. **What is a rollout's unit?** The per-target history lock is the primitive;
   chapter 13's recorded gap is that no source says how one migration is
   sequenced across several databases on one cluster, or whether two rolls in
   two databases may run at once.
