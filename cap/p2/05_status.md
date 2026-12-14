---
published: false
---

# 2.05 Mixing declarative and imperative - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Re-verified 2026-12-02 against the repository tree and against GitHub Actions,
after `v2.6.0` was tagged: what is committed, which workflow runs it, and what
that workflow has actually asserted. sge's `e2e.yml` and `e2e/run.sh` are
committed, pushed and released with that tag, and run `46928947673` of
2026-12-02 finished green with 51 assertions and no failures - so the rows below
that used to rest on an example's committed test script alone now rest on an
unattended run as well. Four rows are rewritten against that: the mixed
example's basis, the merge check, the `sge/docs/` pair, and the release row.

Read again the same evening, against the release itself and against the
author's note `cap/sge261.md`. What changed here: 2.6.0 is published, and that
is now an external fact with conditions of its own; 2.6.1 is documentation and
no code, so no behavioural claim in this chapter moves on it; the snapshot mark
2.6.0 added is in the mixed example's committed expectation rather than absent
from it, which this table had the wrong way round; and the `extra` row's line
numbers are that expectation as the release left it. The rest of the table is
read again and left alone. The YT Cluster rollout part the same note describes is
**design** in two rows at the foot, with the code written and in no release.

| Claim | Status |
|---|---|
| The tool combines two ways - declarative with definition, comparison and versioning; imperative with script execution tracking filtered by version and tag | **shipped** - `sge/README.md:64`, in its own words |
| A hybrid schema is one directory: the file name carries the kind, one `migrate` applies what it finds in the order the kinds imply, one history table records it, and no configuration declares a schema hybrid | **shipped** - `sge/man/en.h2m` §1 for the order, `sge/src/hl_table.yaml` for the one table. The letters and the order are chapter 03's subject; this chapter states them only to make its own argument |
| `sge/examples/sql-and-yaml/` runs `P`, two `S`, two `V`, `R` and `after.sql`, then diffs a YAML snapshot and a filtered `pg_dump` against two committed expectations | **tested** - `sge/examples/sql-and-yaml/test.sh`, with `test_result.yaml` and `test_result.sql` in the directory, and case E1 of `sge/e2e/run.sh` runs it on a fresh `postgres:14` under `sge/.github/workflows/e2e.yml`: every push, every pull request, and a daily cron at 07:50 UTC. Green in run `46928947673` of 2026-12-02, one of its 51 assertions |
| `sge/examples/versions/` ends by pointing at both the declarative directory and the mixed one | **shipped** - `sge/examples/versions/README.md`. Corrected against the outline, which also credited `sge/examples/schemas/README.md`: that file links to neither |
| The author's drawing of the mixed directory as one pipeline | **external** - `cap/p4old/img/2-2.png`, a document figure. Not cited in the prose as evidence of anything and not reproduced |
| Declarative early (frequent change, generated SQL, other people's changes read in a structured file, the whole structure in one file); controlled scripts under load (every statement known in advance, checked once on pre-prod rather than dry-run each time) | **design** - the author's own position, `cap/p4old/04-from-pet-project-to-production.md` §Omnitool. Written under the product's older name, repeated in no file of `sge`, `schema_guard` or `yt-cluster` |
| The condition the author puts on generation in production - create and add only, never drop, never an incompatible change | **design** as a condition, same article; whether the shipped generator meets it is chapter 05's, and the chapter says so rather than answering it |
| The stage criterion names no trigger, no threshold and no procedure, and does not say the declarative half is dropped | **derived** - an absence in the same article, and nothing elsewhere supplies one |
| Within a version the kinds run `P`, `S`, `V`, `R`, `after` | **shipped** - `sge/man/en.h2m` §1 |
| `P1_0__sp.sql` creates `set_updated_at()` and the `uuid-ossp` extension; `S1_0__schema.yaml` names the function in `proc:` and `uuid_generate_v4()` as a `defaultValue:`, and the migration succeeds | **tested** - the same example's `test.sh`; the committed `pg_dump` expectation carries the function and the trigger |
| That a `P` file is for stored procedures, functions and extensions used by the YAML beside it | **shipped** - `P1_0__sp.sql`'s own opening comment states it |
| A second pair of the same shape in the article series | **asserted** - `cap/p4old/02-pre-and-post-scripts-and-versioning.md`, its worked script examples. Its SQL is not reproduced: `ADD COLUMN IF NOT EXIST` in article 01 and `CREATE INDEX iemails ON emails;` here are both unrunnable as printed |
| The library parses and does not act on the schema-level `functions`, `procedures`, `views`, `sequences`, and the other entries of that list | **shipped** - `schema_guard/agent.md` trap 8, marked verified in the code, with the keys at `schema_guard/src/schema.yaml:29-48` under `# reserved for future usage - not yet implemented`. Chapter 04 owns the full list |
| The tool around the library does act on `data_file` and on a table's `transaction` key | **shipped** - `sge/man/en.h2m` §12 and `sge/README.md` §Schema files |
| The format was meant to carry a function's body, structured, or a git link to it | **design** - and only that: the author's marginal note in `cap/p4old/03-developing-and-deploying-code-in-the-database.md`. Never printed as a shipped property; nothing acts on the keys |
| `nullable: false` against an existing nullable column produces nothing; a changed `defaultValue` nothing; a changed `sql` suffix nothing; a composite primary key only on create | **shipped** - `schema_guard/agent.md` §What it generates and traps 2, 3, 10, each marked verified in the code; `sge/README.md` §Schema/Table deploy by definition restriction notice. Chapter 04 establishes the set, chapter 05 the refusals |
| Each of those is a `V` script or it is nothing, **and** the `S` file has to be edited in the same change or the next comparison undoes the script | **derived** - both halves are documented separately; their composition is stated in no source, and nothing in `sge` runs it |
| An `R` script's job is `CREATE OR REPLACE FUNCTION`, and in-database code reaches a database no other way | **design position** - `cap/p4old/03`, the author's own, and chapter 03 owns the two-way `R` split that follows from it |
| `sge/examples/sp/` writes an `R` file from one source, migrates, asserts the return value, overwrites it with a second body, migrates again, asserts the new value | **tested** - `sge/examples/sp/test.sh` against `test1_result.txt` and `test2_result.txt` |
| A `P` or `V` script fails the migration when its file changed after it ran, `--checksum=no` off; an `R` runs again whenever its file changes; an `S` file is compared with the database on every run | **shipped** - `sge/man/en.h2m` §§1, 13. Chapter 03 establishes each contract |
| An `S` file edited without changing its number leaves nothing to go back to | **asserted** - the author's marginal note, `cap/p4old/03` |
| Write SQL that is safe to run twice, because a script that opted out of the single transaction and failed partway is re-executed from the first line and can stop earlier than before | **asserted** - `cap/p4old/02` §Full psql support, repeated in `cap/p4old/03`. No test in `sge` exercises it, and nothing in the tool enforces it |
| The format aggregates changes from several committers and tolerates execution order | **asserted** - `schema_guard/yaml.md:9`, a project claim with no test behind it |
| `sge/docs/` holds a base `S` file and the same two changes as one `ALTER TABLE ... ADD COLUMN` script each | **shipped** artefact - `sge/docs/`, `V1_0__schema_alise.sql` and `V1_0__schema_john.sql`, one column each, neither guarded |
| The two developer YAML files in `sge/docs/` hold a column each again, which is what that directory's README describes | **shipped** artefact, re-read 2026-12-02 - `S1_0__schema_alise.yaml` adds `name varchar(60)` and nothing else, md5 `e0f72415...`, 842 bytes; `S1_0__schema_john.yaml` adds `code varchar(3)` and nothing else, md5 `317935d6...`, 841 bytes; both against `S1_0__schema.yaml`, md5 `8b94c0df...`, which has neither. When the chapter was drafted the two were the merged result and byte-identical, md5 `9d40acb6...`, 924 bytes each, and the README contradicted them. The restoration is committed, in `3e24aa9` of 2026-12-02, and released with `v2.6.0`; case E2 of the harness now asserts it on every push. It is one of 2.6.0's own fixes - the release note's *Fixed* list has `docs/`'s two schema files each adding their own column so that their merge shows a merge - and E2 is that fix's regression test |
| Each developer file adds exactly one column, and a three-way merge of the two conflicts nowhere and applies with both columns - `test_table` comes out `id,name,tr,code` | **tested** - case E2 of `sge/e2e/run.sh`, committed in `3e24aa9` and released with `v2.6.0`: it diffs each file against the base, merges the two with `git merge-file` as a three-way merge with no conflict, applies the merge and asserts `test_table` comes out `id,name,tr,code`. Four of the 51 assertions of run `46928947673`, 2026-12-02, which passed with none failed |
| The merge case's intermediate states survive in the repository as well as in four article figures | **shipped** artefact for the restored pair above; **external** for `cap/p4old/img/1-3.png` to `1-6.png`, screenshots of a document diff - illustration, never measurement. Those figures were the only surviving record of the two branches until the pair was restored |
| The cost of a script per ticket | **design position**, `cap/p4old/01`, and **chapter 02's section 4** owns it. One clause here only, for the observation that the repository's two `V` scripts carry no guard |
| Two authors declaring the same column name with different types is inadmissible; in one file the clash is visible at merge and cheap to avoid, as two scripts there is no text conflict and the second script fails when it runs | **design position** - `cap/p4old/01`, its closing two points. Refused on the way in: `cap/p4old/README.md`'s phrasing that the collision 'reaches the database'. It does not; the second script fails. Nothing measures the review benefit |
| A database `NOT NULL` against a file declaring the column nullable produces `ALTER COLUMN ... DROP NOT NULL`, never for a PK column; the same under the cluster's default options | **shipped** - `schema_guard/agent.md` §What it generates and `yt-cluster/sge_worker.md:148`. The unguarded drop itself is chapter 05 section 8's |
| A constraint a `V` script added is removed by the next `S` deploy of a file that omits `nullable: false` | **derived** - the round trip between two documented behaviours. No example and no test in `sge` runs it |
| An `S` file declares an entity, a later SQL script drops it, the next run recreates it; the remedy is to remove it from the `S` file | **asserted** - `cap/p4old/02` §Final mix, with the author's own remedy. Chapter 05 section 11 states the same rule as the contract step for a single database |
| A YAML deploy never drops what the file leaves out | **shipped** - `sge/man/en.h2m` §13, restated in `cap/p4old/02` |
| YAML goes through `schema_guard_tokio` on a driver connection inside a transaction, SQL scripts through `psql` as a separate process, so a mixed run has at least two commit boundaries | **derived** - `sge/agent.md` §What it is, checked against 2.4.0, describes the two paths; no source gives a mixed run one boundary and no test exercises a `V` failing after a successful `S` in the same run |
| The first-line `--single-transaction` opt-out is read only for `V` files, so `P`, `S` and `R` always run in one transaction | **shipped** - `sge/src/dbm_log.rs:380-387` (`self.source_type == 'V'`, else `true`), and `--version_transaction`'s own help names the `(V)ersion file`. This corrects `cap/p4old/02`, which presents the two sides as a matched pair |
| The first-line reader itself | **tested** - the unit test `the_single_transaction_comment_is_read_from_the_head_of_a_script`, `sge/src/dbm_log.rs:1008`, which the committed `sge/.github/workflows/coverage.yml` runs with the whole `cargo test` on every push |
| An edited `P` or `V` file is refused with SGE-E305 under the check and passed over without it; an edited `R` runs either way; an `S` file runs in every case, the unchanged one included | **tested** for the `V` arm - `a_changed_version_script_is_refused_only_with_checksum_on`, `sge/src/dbm_log.rs:973`, which needs no database and runs under `coverage.yml` on every push; **shipped** for the rest - `StatementLog::deploy`, `sge/src/dbm_log.rs:338-349`, where only `V` and `P` consult `checksum` and the `R` arm falls through to the run, with `deploy_all_schemas` in `sge/src/lib.rs` for the `S` files. `--checksum` defaults to `true`, `sge/src/i18n/en_clc.yaml:205-209`. The error text is `locales/log.yml:32` |
| `--version_transaction` takes two values, `--schema_transaction` three (`file`, `table`, `retry`) | **shipped** - `sge/src/i18n/en_clc.yaml:220-242`. The article's `--version_transaction=no` is stale against the code's `single \| statement` |
| A foreign key is added only when the referenced table is in the same YAML run, its PK read from the YAML; otherwise it is skipped with no error | **shipped**, marked verified in the code - `schema_guard/agent.md` trap 6. Demonstrated by no example directory |
| `data` rows are inserted only in a run where that table had a DDL change | **shipped**, marked verified in the code - trap 7. Chapter 08 owns the rows |
| In the mixed example the `V`-added column `extra` stands in the YAML snapshot indistinguishable from the declared columns, and the second `S` file neither mentions nor loses it | **tested** - `test_result.yaml` lines 118-123 against `S2_0__schema.yaml`, diffed by `test.sh`. The line numbers are the expectation as the release left it, ten lines lower than this row used to read |
| The committed YAML expectation carries no trigger and no function while the committed `pg_dump` expectation carries the trigger, the unique constraint, the extension and the function body | **tested** - the same two committed files, both diffed by `test.sh` |
| The uuid column's uniqueness is a column-level unique index in the snapshot and a table constraint in the dump; the dump carries no description at all, and the snapshot's table description is the first schema file's wording | **tested** - `test_result.yaml` (`index: test_table_uuid_key, unique: true`, and `description: Test table`) against `test_result.sql` (`ADD CONSTRAINT test_table_uuid_key UNIQUE`), both diffed by the example's `test.sh`, whose `pg_dump` filter drops every `COMMENT ON`. The second schema file's `Test table description updated` never reaches the database, which is trap 4. That a snapshot writes each column's index at all, strictest unique first, is 2.6.0's *Changed* list and **shipped**; **tested** here for this one column only, by this diff |
| How little a snapshot reads back | **shipped** as a published bound - `sge/README.md` §Schema snapshot restriction notice - but that notice and the committed expectation disagree: the notice excludes `not null`, and `test_result.yaml` carries `nullable: false` and `defaultValue`. Handed to chapter 09, which owns the snapshot, and not resolved here |
| The history table has no column for a script's body | **shipped** - `sge/src/hl_table.yaml`, seventeen columns, none of them a body |
| Marking a function's body with its version and ticket number is the only way to read back which code version a database runs | **asserted** - `cap/p4old/03`, with `sge/examples/sp/sp_first.sql`'s hint comment as the convention. Enforced by nothing; chapter 03 owns the history columns |
| No linter, validator or report cross-checks a `V` script against an `S` file | **derived** - an absence across `sge`, `schema_guard` and `yt-cluster`. The one tool the chapter asks for and does not find |
| Nothing measures whether a hybrid schema is reviewed better than either model used alone | **asserted** absence - the four articles are design position and worked practice, their figures are document screenshots, and no source reports review time, reviewer error or an incident |
| No source lays out a large hybrid schema - one `S` file or many, naming, ordering, where the `V` scripts sit | **derived** - an absence. The one documented ordering consequence is the foreign key's, trap 6 |
| `dry_run*` and `snapshot*` are not part of a roll, so every review artefact here is a single-node one | **shipped** - `yt-cluster/sge_worker.md:132-133` |
| The tool stands at 2.6.0, and 2.6.0 is published | **shipped** for the tag, **external** for the publication - `v2.6.0` of 2026-12-02 on `3e24aa9`, and crates.io carries `schema_guard` 2.6.0 published 2026-12-02T16:53:17Z, not yanked, the crate's newest version, checked against the crates.io API. R3's conditions on the word *published*: the `Publish sge` run `46928949685` succeeded on its third attempt, the crate was there at 16:53:17Z and the Docker image only at 20:09:06Z, three and a quarter hours later, so the release was not atomic, and the cause of the two failed attempts is **asserted** - the author's word in `cap/sge261.md` - not verified. No claim in this chapter rests on the release being atomic |
| 2.6.1 moves no claim about what `sge` does | **derived** from the release note and the repository together - `cap/sge261.md` says 2.6.1 is `rollout.md`'s YT Cluster part and a version line, documentation only, with the command `sge` and the crate `schema_guard` as in 2.6.0, and sge's newest tag is still `v2.6.0`. `sge/version.md` heads its list with the 2.6.1 line, which is what the chapter's Sources now say. Every behavioural claim in this chapter is 2.6.0's and is covered, where it is covered at all, by run `46928947673` |
| A YAML snapshot opens with its mark - the last `V` version applied and the tag its `R` scripts last ran with, from sge's history, and no history means no mark - and the mixed example's expectation begins `# sge-mark: {"version":"2.0"}` | **shipped** in 2.6.0 for the mark itself, `sge/rollout.md` §*Built in sge* and the release note's *Changed* list; **tested** for this expectation carrying it - `sge/examples/sql-and-yaml/test_result.yaml` line 1, which `test.sh` diffs with the rest of the file (`diff -B` ignores blank lines only), one of the sixteen E1 cases of run `46928947673`. The mark names a version, not a file and not a checksum, so neither reviewer question is answered by it. This row replaces the earlier one, which had the mark absent from that expectation |
| The roll's verdict is taken before any node but a trial runs it, from a diff file carried among the roll's own scripts - a CI's `sge diff` of two snapshots on staging - or else from a trial follower paused out of the cluster and migrated alone, its snapshots before and after diffed | **design** - `sge/rollout.md`'s YT Cluster part, the one 2.6.1 documents. The code is written against sge 2.6.0 and is in no release, no public check covers any of it, and `yt-cluster-lite/tests/topology/38b_rollout.sh`, which would, has not run. No run id is cited because none exists. The rollout chapters own the whole of it; this chapter carries it only where it meets the single-node review artefacts |
| While a roll is open, a write on a migrated node that leaves the roll's new column alone commits on every node, where the first node to have that column used to fail every write naming it | **design**, same source and the same limits - specified, code written against 2.6.0, in no release, behind no public check, with `38b_rollout.sh` not run. The gate is the cluster setting `sge_rollout`; its eight YT-E195x refusals, the forced roll's write pause, `min_cluster_size` and the NULL-beside-DEFAULT refinement are the rollout chapters' and are claimed nowhere here |
| The articles predate the current code and name the product by its older name | **external** - `cap/p4old/README.md` §What kind of evidence this is, with its own known-stale list |

## Which workflows are meant

`sge` carries two committed workflows that run tests. `coverage.yml` is a single
`cargo test` - the unit tests and the integration tests, each starting its own
throwaway PostgreSQL - on every push and every pull request. `e2e.yml`, added in
commit `3e24aa9` of 2026-12-02 and released with the `v2.6.0` tag, runs
`cargo test --no-fail-fast`, builds the binaries and then runs `e2e/run.sh`,
with a gate that fails under 85% of lines; it triggers on every push except
`dependabot/**` branches, on every pull request, on `workflow_dispatch` and on a
daily cron at 07:50 UTC. Because it runs `cargo test` too, a citation of
`e2e.yml` for one of the unit tests above is correct as well as a citation of
`coverage.yml`; the rows keep `coverage.yml`, which is the older of the two.

Case E1 of `e2e/run.sh` is what reaches this chapter: a fresh `postgres:14` for
each of the sixteen `examples/` directories, running that directory's own
`test.sh`, which migrates, snapshots, `pg_dump`s and diffs both results against
the expectations committed beside it. Three of the sixteen are cited above -
`sql-and-yaml`, `sp` and `versions` - so every **tested** tag here that cites an
example directory now rests on a committed test script, its committed
expectations **and** an unattended run. Case E2 is the documented merge in
`sge/docs/`. Run `46928947673` of 2026-12-02, workflow `e2e`, branch `main`,
event `push`, finished green in 5m50s, its log ending
`== e2e: 51 passed, 0 failed`, with 94.30% of lines covered against that 85%
gate.

What the run does not reach matters as much, and no row above was widened to
meet it. Nothing in E1 composes a `V`-added constraint with the next `S` deploy
of a file that omits `nullable: false`; nothing runs a `V` script that fails
after a successful `S` deploy in the same run; no case demonstrates either
silent skip; and nothing exercises the run-twice practice. Those stay
**derived**, **asserted** and **shipped** exactly as the rows have them.

Nor does that run, or any public run, reach the rollout part in the two design
rows above: not the diff file, not the trial follower, not the verdict, not the
gate, and not one of its eight refusals. The nearest public assertion is Y1 of
the same harness, which rolls one narrowing under `with_size_cut` across three
nodes with `yt_cluster=true` and asserts a standalone refusing it with
`SG-E044` - a different claim in a different chapter, and it does not reach a
gate, a trial or a diff file. Those rows stay **design**, with the code written
and in no release.

`schema_guard` carries three committed workflows, `audit.yml`, `ci.yml` and
`e2e.yml`, and chapter 05 rests on none of their tests: its library claims come
from `schema_guard/agent.md` and `src/schema.yaml` rather than from a test.
