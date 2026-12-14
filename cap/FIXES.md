---
published: false
---

# To fix - working list

*Not book content.* The companion to [the verification queue](VERIFY.md). That
file holds claims whose evidence is unsettled; this one holds **things in the
product that need fixing or finishing**, moved out of the chapters on the
author's instruction of 2026-12-01.

A book chapter says what the mechanism is and how it is built. It is not the
place to argue with the design, and not the place to keep a defect register: a
reader who came for the schema argument should not have to read a list of what
is not done yet. Implementation specifics stay in the chapters, because they
are what an engineer came for. What leaves is the to-fix item and the
disagreement.

Each entry names the chapter it came out of, so the two can be read together
while the work is open.

## Part 2

### 2.01 The industry standard, and what is kept

- [ ] **`S1__snap.sql` is passed over in silence.** The filter claiming `S`
  files accepts only a `.yaml` name, so a file written with the Flyway meaning
  of `S` matches no filter at all and draws no message. Silence is the worse
  of the two failures; a refusal with a line of text would say what happened.
- [ ] **Comparison table names no competitor version, carries no date, and
  prices nothing that is dropped.** The ten-row table on the product page
  names no version of Flyway or Liquibase and carries no date, and the
  author's articles name none either. No startup, memory or install-footprint
  number exists for either competitor to stand beside this tool's "about 10
  MB", so the JVM row remains a packaging fact and not a cost. Date the table
  against a named release of each competitor, or measure a footprint, before
  any row can claim more than assertion.
- [ ] **No Flyway corpus has been run end to end, and an inherited Flyway
  history has no stated path.** Flyway compatibility is tested at the file-
  name parse only; no Flyway project has been applied end to end with this
  tool. The adoption path leaves Flyway's own history table unread, so a
  reader who wants an existing history moved gets no answer from it. Either
  run a Flyway corpus through and record the result, or state plainly whether
  not importing that history is permanent or merely not built yet.
- [ ] **Portability beyond Linux on x86-64 is unstated for the crate.** The
  stated system requirement is Linux on x86-64 with the PostgreSQL client
  installed, and nothing in the estate says whether the crate builds on macOS,
  Windows or arm64. A reader on any of those platforms has no answer, and the
  other engines' binaries and clients are a separate question (chapter 16).
  State the supported platforms, or say that the single binary is Linux-
  on-x86-64 by intent.

### 2.02 Versioned, immutable, repeatable

- [ ] **Duplicate type and version files: one silently wins, and no source
  states a policy.** In the scan, two files of one type at one version are
  held in a map keyed by the parsed version, so the second one read replaces
  the first and only one of them runs. Which one survives depends on the order
  the filesystem returns, and nothing warns. No source states a policy for the
  case - not the code, not the articles, not the help - so decide whether to
  refuse the run, warn, or document the precedence.
- [ ] **A file with no type letter is passed over without a word.** The scan
  skips any file whose first byte is not a type letter, which is right for
  README.md and wrong for v1__orders.sql. Nothing inventories what the scan
  decided, so a script that was never going to run looks exactly like one that
  ran. Either list the skipped files in the migrate or dry-run output, or make
  a near-miss name an error the way Vfirst.sql already is.
- [ ] **Nothing refuses a version inserted below one already applied.** Out-
  of-order insertion works by design, because the already-deployed lookup
  holds no version watermark, but nothing compares version numbers either. So
  the environment migrated before an insertion holds a different set of rows
  from the one migrated after, and that divergence is silent in both the
  output and the history table. Decide whether a warning, a comparison report,
  or an opt-in strict mode belongs here.
- [ ] **--checksum=no skips a changed script and the output never says so.**
  With the check turned off, a script whose bytes differ from the recorded
  checksum is skipped rather than re-run, and nothing in the output says that
  the script it skipped is not the script that ran. An operator who reaches
  for the flag expecting "apply my changed script" gets the opposite with no
  signal. A one-line notice per skipped mismatch would close it.
- [ ] **After scripts: case-sensitive suffix check, and no history row at
  all.** The after scripts are found by a lower-cased key and then checked
  against a case-sensitive suffix, so After_Each.sql is loaded and then never
  run. They also write no history row and carry no checksum, so nothing
  afterwards can establish whether they ran. Match the suffix case-
  insensitively, and consider recording a row for them.
- [ ] **The history table advertises two things the code never does.**
  scheduled_on is declared in sge/src/hl_table.yaml and written by nothing,
  and the source_type column's own description promises an "A: After-Migrate"
  row that the code never writes. A reader of the table learns two things from
  it that are not so. Either implement them or drop them from the declaration
  and the column description.
- [ ] **No mechanism behind the idempotence obligation on repeatable
  scripts.** The R contract requires the SQL to be safe to run again, and
  nothing checks it: there is no mention of idempotence anywhere in the tool's
  source, README, man page or documentation, no lint, no test, and no example
  of an unsafe repeatable failing. The one obligation the design places on the
  script author is the one with no mechanism behind it. Decide whether this is
  unenforced by design, and say so in the docs, or whether it wants a stated
  rule plus a worked example of the failure.
- [ ] **Nothing inventories what the directory scan passed over.** A
  file whose first byte is not a type letter is passed over without a word,
  which is right for README.md and wrong for v1__orders.sql. Nothing lists
  what the scan decided, so a script that was never going to run looks exactly
  like one that ran. The per-name outcomes stay in the names table of both
  editions; the missing-inventory point is what left the chapter and has no
  home.

### 2.03 Non-versioned schema control

- [ ] **A non-versioned apply leaves no proof of what ran.** The row carries a
  checksum nothing reads, and is written only when something changed, so its
  absence is evidence of neither outcome.
- [ ] **Idempotence: covered on PostgreSQL since 2026-12-02, and the third
  apply still asserted nowhere.** `schema_guard/tests/e2e_evolve.rs`,
  `postgres_made_changed_in_place_then_nothing_to_do`, makes a throwaway
  cluster, applies a declaration, changes it in place and applies it again
  asserting nothing runs - committed in `875956e` with 2.6.0. It runs in
  `ci.yml`, whose two matrix cells and coverage job all install postgresql, and
  in the new `e2e.yml`, which adds `--features slog,sqlite,mysql` and so reaches
  the SQLite and MySQL suites the older note called absent. What is left of the
  original item: no run asserts a *third* apply on any engine, and the test
  returns silently when no PostgreSQL is installed, so a runner without the
  binaries passes it without asserting anything.
- [ ] **A reviewed file can be a false statement of the database.** Every key
  in the declared-on-create table is a way for a file to read as current truth
  without being it, and no run reports the discrepancy.
- [ ] **Two schema files at one version: one is silently lost.** At most one
  schema file per version is read. Two of the sixteen example directories hold
  two each, and the documentation directory has three at version 1.0, so the
  extra files are dropped without a word.
- [ ] **`concurrently: true` is refused by the model it runs in.** A
  concurrent index build cannot run inside a transaction block, and every
  entry point to the declarative path opens one. The declaration is legal,
  passes validation, and fails at the server.
- [ ] **The merge example cannot demonstrate the merge argument.** The two
  paired files kept as the worked example of two developers adding a column
  each are byte-identical and both already carry both columns - the post-merge
  state, not the two inputs. Until they are repaired, chapter 2.05 has no
  artefact for its merge section.
- [ ] **No measurement exists for the declarative apply.** Nothing times it:
  no cost for the catalog read on a large schema, no figure for a no-change
  pass.

### 2.04 What the generator will not do

- [ ] **The article's never-drop rule is absolute; the shipped code is not.**
  The article series states never-drop without qualification, but the
  PostgreSQL path drops a `NOT NULL` unconditionally, takes policies off and
  can disable row-level security under the `lsr` security mode where the table
  has none of its own, drops a table to rebuild it on SQLite, and drops
  indexes, triggers, grants and a primary key under the four guard options.
  Either the published rule needs a qualification or those paths need a guard;
  until that is decided, chapter 2.04 has to carry the exceptions on the
  prose's behalf. Sources: `cap/p4old/` 02 section *Final mix*,
  `schema_guard/src/`.
- [ ] **The cluster schema gate carries a copy of the type rules marked
  version 1.10.2.** `yt-cluster/ytserv/src/state/schema.rs` marks its
  compatibility rules as taken from engine version 1.10.2, while the engine
  now stands at 2.6.0, and nothing re-syncs the two. The drift is visible in
  the source; whether it has ever turned an amendable column difference into a
  blocking one is unobserved. The gate needs either a test run against the
  engine's own rules or a stated policy on which engine version it tracks.
- [ ] **No test asserts any of the seven refusal codes.** The engine's test
  tree has no case for SG-E044 to SG-E047 or SG-E061 to SG-E063, and commit
  `63721f9`, which fixed the primary-key regression, added none. The only
  verification of the absent-means-unchanged class is one `ADD CONSTRAINT ...
  PRIMARY KEY` line compared by hand between two golden schema dumps. A case
  per code, plus a regression case for the empty `desired_pk`, would put the
  whole guard set under CI.
- [x] **The example suite's workflow is written and not yet committed.** **Closed
  by `sge` 2.6.0**: shipped in the release and passed on its push, e2e run
  `46928947673`; Part 2's chapters now say so. As of 2026-12-02
  `sge/.github/workflows/e2e.yml` and `sge/e2e/run.sh` are staged and uncommitted
  (`git status` reports them added, `run.sh` modified since): the job builds the
  three binaries and runs every example on a fresh PostgreSQL 14, rolls a schema
  across three cluster nodes from the published image, diffs their snapshots, and
  gates coverage at 85 per cent of the lines. Until it is committed, the claim
  that a destructive change fails the build still rests on a job no pipeline has
  run, and the sixteen example directories are still run by hand. Committing it
  closes this item; this entry is then a chapter correction rather than a product
  fix.
- [ ] **No source states what the `security` mode is guarded by.** `security`
  is the eighth `MigrationOptions` field: its `lsr` mode emits `DROP POLICY`
  and can disable row-level security, yet it sits behind none of the seven
  booleans and outside fail-fast, and no document states a policy for it. The
  part as planned also has no chapter for the `security` declaration, which is
  where that answer would belong. One line in the docs saying whether naming
  the mode is itself the opt-in would settle what chapter 2.04 currently has
  to leave open.

### 2.05 Mixing declarative and imperative

- [ ] **No cross-check between a `V` script and an `S` file.** Nothing in the
  toolchain tells an operator that a versioned script contradicts a schema
  file: not that a `NOT NULL` a `V` script added will be dropped by the next
  `S` deploy of a file that declares that column without `nullable: false`,
  and not that an `S` file names an object no script in the directory creates.
  Review of a mixed directory is therefore one person reading two kinds of
  file whose rules differ, unaided by any linter, validator or report. A check
  over one directory would answer both of chapter 2.05's round trips at once,
  and it is the one tool that chapter looks for and does not find.
- [ ] **The two hybrid round trips and the second commit boundary are
  untested.** `sge/examples/sql-and-yaml/` covers happy paths only. Nothing
  runs a `V` script that adds a constraint and then an `S` deploy of a file
  that omits it, nothing runs an SQL drop followed by the `S` file's re-create
  on the next run, and no test exercises a `V` script failing after a
  successful `S` deploy in the same run, which is the mixed run's second
  commit boundary. Each behaviour is documented on its own; the compositions
  chapter 2.05 marks **derived** are demonstrated nowhere.
- [ ] **`sge/docs/` developer YAML files no longer hold a column each.** The
  two developer `S` files beside the base are byte-identical today, both
  already carrying `name` and `code`, which is the merged result rather than
  one new column per developer, while that directory's own README still
  describes them as two developers' changes. The intermediate states of the
  merge case survive only as four figures in `cap/p4old/`, which are
  screenshots of a document diff. Restoring one column per file would make the
  case runnable again, stop the README contradicting the directory, and let
  chapter 2.05's merge example carry real output instead of supplying its own
  middle. The two `V` scripts in the same directory also carry no guard at
  all.
- [ ] **The stage criterion names no trigger, threshold or procedure.** The
  article series' position, declarative while the schema changes often and
  reviewed scripts once the database carries load, is a direction of travel
  rather than a policy. No source names the event or the threshold at which a
  project should move, gives a procedure for moving, or says whether the
  declarative half is ever dropped; nothing in `sge`, `schema_guard` or the
  cluster integration restates the position at all. A reader can agree with it
  and cannot execute it, so a stated policy would turn it into a decision
  procedure.
- [ ] **No source lays out a large hybrid schema.** Nothing written down says
  whether a big schema is one `S` file or many, how several schema files are
  named and ordered, or where the `V` scripts sit beside them. The one
  documented ordering consequence is that a foreign key's referenced primary
  key is read from the YAML run and not from the database, which constrains
  what may be split without advising how to split it. A section in `sge/man`
  or in the README on laying out a directory that has outgrown a single `S`
  file would close this.

### 2.06 Table templates and custom SQL in a schema

- [ ] **Templates: the merge's silent omissions are undocumented, and
  `pg_partman` is parsed and never acted on.** No document lists what a
  template does not hand down (`data`, `data_file`, `transaction`,
  `labelAdmin`), none names `security` as merged at all, and none states how a
  list of several templates resolves - the first name listed wins a name
  collision while the last supplies the leading columns. Grants are appended
  from template then child with no deduplication, which is harmless in
  PostgreSQL and so stays unnoticed. Separately, a `pg_partman` block passes
  both the format and the validator's schema and nothing acts on it: the
  crate's trap list already puts it among the keys parsed and not used, so it
  needs either a refusal or a documented no-op.
- [ ] **The per-file transaction opt-out: silently inert outside `V`, and
  nothing records what a half-applied file leaves behind.** The marker scanner
  is not restricted to `V` files and a `P` fixture in the tree carries the
  marker, but only a `V` file's answer is read, so a reader who copies that
  fixture's comment into a `P` or `R` file gets no warning and no effect.
  Either refuse the marker in a file whose letter cannot opt out, or state the
  restriction where the marker is documented. Nothing anywhere - no test, no
  example, no document - shows the state a script that gives up its
  transaction leaves behind when it fails part way, which is the one fact a
  reader taking that opt-out most needs; `ex/p2/06-single-transaction/` is
  specified to show it but can be verified against nothing.

### 2.07 Dictionaries and built-in ETL

- [ ] **ETL: `force` and `clean` silently degrade to `apply`, and a bare table
  name loses its rule.** In `sge/src/dbm_etl.rs` the collection pass sets the
  force flag for every table when `--snapshot_data` is empty, which is what
  the help and the author's ETL article (first matrix) both describe, but the
  statement composer recomputes its own update flag as "forced AND the table
  is in the list"; an empty list contains nothing, so the flag comes out
  false, `ON CONFLICT` emits `DO NOTHING`, and the `clean` delete, gated on
  the same flag, never runs either. The same two sides also disagree about the
  name: the collection pass matches a bare table name against any schema on
  purpose and a tested assertion covers that, while the composer looks the
  table up as `schema.table` (its own unit test uses the qualified form), so a
  table written `items` rather than `app.items` passes the first check, fails
  the second and loads with `apply`. Both are source reads, not runs: decide
  which side is authoritative, make the two agree, and then either fix the
  code or correct the help and the article's matrix.
- [ ] **ETL: `--etl=ignore` on a missing data file abandons the whole pass,
  not the one table.** The rule is documented per table - the log message is
  "table X: no file Y, ignored", singular - and two witnesses require that:
  the article's third case asserts the per-table outcome, and
  `sge/examples/etl` runs its first step with `--etl=ignore` and one of three
  declared CSVs absent, with an expected result that needs the other two
  loaded. The shipped collection loop in `sge/src/dbm_etl.rs` returns from the
  entire ETL pass at the first missing file instead, so nothing loads,
  including the tables whose files were present. Also undocumented and worth
  writing down either way: for every other rule a missing file is a hard error
  raised in the same loop before any statement runs, so one absent file means
  nothing loads rather than a partial load.

### 2.08 Dump, compare, reverse engineer

- [ ] **Snapshot docs: notice contradicts fixtures, drops and refusals
  unlisted.** The README restriction notice still says only column name, type
  and primary key are written, "but not null and fk constraint", while every
  committed fixture with a nullable column carries `nullable` and every one
  with a reference carries `foreignKey` - one of the two has to be corrected.
  No document records the gap between read and kept: triggers and privileges
  are fetched into `PgTable` and then written out empty, and the man page has
  no `diff` section at all. The refusals are also unenumerated - arrays are
  named as unsupported while domains, identity and generated columns and
  inheritance are not mentioned, and the codes a refusal prints live only in
  the message catalogue under `locales/` rather than in a reference.
- [ ] **No test covers the CSV round trip, the dropped index or the stale
  fixtures.** Nothing exercises the `--snapshot_data` loop end to end:
  `examples/etl/test.sh` comes closest, writes `test_schema.out.yaml`, then
  migrates from the committed `S1_0__schema.yaml` instead, so the
  directory-qualified `data_file` that `dump_to` writes is never loaded back
  and the broken relative-path contract goes unexercised. No test asserts the
  index the one-index rule drops when a column sits in two. And five committed
  YAML expectations under `examples/` carry neither the `source:` line a
  snapshot has written since 2.4.0 nor the mark, with nothing in CI running
  them.

### 2.09 Where scripts come from

- [ ] **Script source provenance: three policies no document states (sge 2.3.0
  / yt-cluster).** Three things that ship under section 3 of
  yt-cluster/sge_worker.md carry no stated policy. No source says whether md5
  is the deliberate choice for a script tag, or what the checksum comparison
  across node rows is and is not for, so a reader is free to take an agreeing
  md5 as a trust boundary; archive retention is named as a gap only for the
  designed content-addressed store in rdbm.md, while the shipped zip source
  keeps only the latest under <fs_dir>/sge-zip/<md5>/, so a history row can
  name an archive that exists nowhere in the cluster; and
  source_git_credentials / source_git_ssh_key are documented as "file paths,
  the file on every node" with no owner, no mode (compare the node key stated
  at 0600 in secrets.md), no placement tool, no rotation, and nothing for a
  node that joins the cluster later without the file. Each of the three needs
  a sentence of policy in the material before chapter 2.09 can cite rather
  than concede it.
- [ ] **Fetched script sources: three cases nothing in the public checks
  exercises.** The git and zip sources rest on a subprocess dependency whose
  failure shape is unknown: no public check asserts what a roll does when a
  node is missing psql or git mid-roll, so neither chapter 01 nor 2.09 can say
  what the operator sees. Nothing exercises a fetched source through the other
  two engines either, although the SQLite and MySQL binaries are documented as
  taking a directory argument and the library keeps the script sources without
  a database feature. And not one of the tool's sixteen example directories
  configures a git or a zip source, which is why all five of chapter 2.09's
  examples are derived from the 38_sge_worker.sh W11-W13 groups instead of
  cited from the example estate.

### 2.10 Dry run, plan, approval

- [ ] **Nothing records who approved a plan, on one database or on a
  cluster.** The approval in the shipped pipeline lives entirely in a CI
  environment's required reviewers. No history row, no field in the queue
  message and nothing in yt-cluster/sge_worker.md carries an approver, a
  timestamp or a link to the run, so a cluster keeps no audit record of who
  let a roll proceed. Either the operator row needs an approver field written
  at request time, or the book has to say the audit record is the CI's and not
  the database's.
- [ ] **A plan says nothing about ordering against in-flight DML.** The
  integration lists ordering against in-flight DML among what is not built,
  and the only mitigation on offer is an instruction to operators: do not roll
  a schema change under heavy write load on the tables it touches. A plan
  gives a reviewer no signal that the tables a script touches are under
  writes, so the instruction cannot be checked against the artifact that is
  approved. Decide whether the plan page should carry that signal or the
  instruction should be published as a stated precondition of rolling.

### 2.11 Backward compatibility: the rule that matters

- [ ] **No measured cost for a mixed window (2.11).** Chapter 2.11 rests on
  the strict no-drop rule failing every write that originates on a migrated
  node until a roll finishes, but no source gives how long a mixed window
  lasts on a cluster of a stated size, how many writes fail across one, or
  what a retry loop costs. The trade the chapter asks a reader to accept is
  therefore unpriced, and the failure arrives as outcome text rather than a
  SQL state an application could branch on. Either measure both on the
  container fixture, or keep it on the pre-publication verify list as
  unmeasured.
- [ ] **Nothing records a migration's declared compatibility category (2.11).**
  Every roll has to be declared category (1) backward compatible or category (2)
  schema-adaptive, but no history row, plan digest or config field records which
  was declared, so a contract step reads like any other line in an approved plan.
  Marking the statements that are not backward compatible in the plan digest is
  listed as later work in the integration's own analysis and is not built. The
  `sge diff` verdict built in the 2.6.0 does not close this: it judges the
  schema, not whether application code still reads a column, and a snapshot
  cannot hold a function signature at all.
- [ ] **`32_schema_change.sh` is still held out of the nightly group run
  (2.11).** The only public script that exercises writes across a mixed window
  from both sides, nine assertions including the gate and the contract step,
  is held out of the automated group run on the owner's call of 2026-10-12,
  until a TCP-attached spare node stops missing rows committed during a roll.
  The central behaviour of chapter 2.11 is therefore gated by no build, for a
  reason unrelated to that behaviour, and the strongest honest status for the
  three-roll sequence is tested by hand on a running fixture. Resolve the
  spare-node issue and return the script to the nightly, or record that the
  hold stands.

### 2.12 Why schema is the hard part of high availability

- [ ] **Nothing tracks drift between an sge plan and the apply that follows
  it.** A CI run can name one commit on both the plan row and the apply row,
  so the same scripts run on every node, but no history row, digest or config
  field records the database state the plan was produced against. A database
  changed between the two is not detected, so a reviewer approves what each
  node said it would do rather than the state it would do it to. Decide
  whether the plan should carry a schema or snapshot digest that the apply
  re-checks, and record the verdict in the sge worker document; chapter 2.12
  claims nothing about this now.
- [ ] **Two rolls started at once, and one migration across several databases
  of a cluster, are undocumented.** The worker refuses to start a roll while
  another is in progress or abandoned, but two rolls inserted in the same
  moment are left as the operator's to avoid, with no stated mechanism that
  resolves the race. Separately, no source answers how a single migration is
  sequenced across several databases belonging to one cluster. Both need a
  stated policy in the sge worker document before the rollout chapters are
  written, since the roll's only interface is a row insert that any node
  accepts.

### 2.13 Rolling across the cluster

- [ ] **Nothing watches the roll interface: no HTTP way in, no metric, no
  alert.** There is no HTTP entry point to a roll, which the subsystem lists
  among what it has not built, and no dashboard or alert either - the topology
  suite's OpenTelemetry check exports no `sge` metric. The alerting work that
  would add one puts `sge` outside the single sink that exists today, as the
  fourth item of its own order of work, and that work is itself a design with
  nothing built (`yt-cluster/alerts.md`, "Nothing here is built"). An operator
  who polls nothing learns of a halt from the etcd bridge, or not at all, so
  either export one `sge` metric to the existing sink or state that the rows
  and the notify message are the only intended signal.
- [ ] **No archives, no deltas and no promotion exist for a roll, and
  `mutate()` was withdrawn.** The deeper integration design
  (`yt-cluster/rdbm.md`) specifies archives, deltas and promotion, and none of
  it exists; a roll carrying a script archive is not that. The in-process
  `mutate()` RPC was declared, never implemented, and removed after a peer
  calling it crashed the node. Decide whether that path is still intended work
  or should be struck from the design document, so a reader of `rdbm.md` is
  not left reading a surface that was withdrawn.
- [ ] **Several databases of one cluster, and a roll beside other cluster
  jobs, have no stated policy.** A roll is of the database the row was written
  in, and no source says how one migration is sequenced across several
  databases of one cluster, or whether two rolls in two databases may run at
  once. Beside a roll, only the refusal of a cross-node check during one is
  documented: what a roll does against a concurrent reshape, a stage job or a
  reconciliation repair is stated nowhere. State a policy for both cases, or
  say plainly that one roll per cluster at a time is the intended constraint
  and that the other jobs are the operator's to keep clear.
- [ ] **The cluster-side rollout controls are specified and not built, and their
  topology tests are not written.** The change request of 2026-12-01
  (`sge/rollout.md`) settles, as the owner's own decisions, a compatibility
  verdict taken from the schema a migration leaves rather than from its scripts,
  a diff carried on the roll's row or produced by a trial on a follower paused to
  spare, a refusal when no node can be spared, and a forced all-at-once roll with
  writes to the changed tables paused. Its closing section records the `sge` half
  as built and tested in 2.6.0, published 2026-12-02; the cluster half - the
  trial, the verdict before any other node changes, the forced roll, and the
  apply's drop of a new column at its default - is open, and no topology test
  covers any of it. Two chapters are reserved for the feature, so the open items
  need an owner and a test plan before either chapter can be written.

### 2.14 Checking state, and recovering a halted roll

- [ ] **2.14: no guidance for a drift that has reached a majority.** A check
  names the nodes that differ from most of them, with the origin breaking a
  tie, so a drift present on a majority of nodes has the correct nodes
  reported as the different ones. No source read for 2.14 discusses that case
  or says what an operator should do with it, so the inversion is derived
  rather than documented. Either state a rule (a nominated reference node, or
  a warning when the named set is the smaller side of a close split) or record
  that the majority is taken as correct by design.
- [ ] **2.14: lock contention on a cluster has no documented remedy.** The
  pre-cluster article's lock remedies are killing the blocking backend and
  restarting the application fast, and neither transfers: on a cluster the
  application is ytserv, a node's ytserv is its membership, and the only kill
  the sources document (pg_terminate_backend on application_name = 'sge-roll')
  ends the roll. Nothing says what restarting ytserv does to a roll in flight,
  or how an operator finds the blocking backend on another node.
  with_ddl_retry is off by default and covers only the ALTER statements
  SchemaGuard generates for an S script, so a V or P script blocked on a lock
  has nothing behind it at all.

### 2.15 Server functions and schema version requirements

- [ ] **A schema version refusal has no error code and no check.** The
  enforcement contract in rppd.yaml says an unmet requirement means not
  installed with the reason in `error`, but rppd/locales/en.yml reserves none
  of its 95 numbered codes for a schema requirement - only two for a row held
  back by its `runtime` and one for a test returning other than zero - so the
  text a refusal would write is as unspecified as the refusal. The only public
  assertion touching the three columns, the last in
  yt-cluster-lite/tests/topology/92e_rppd_test.sh, checks that `required_version`
  exists, is one character wide and is NULL; there is no comparison to
  exercise. Reserving a code with its message, and adding a check that
  compares a declaration against a node's deployed version, are the two pieces
  that would make the contract testable.
- [ ] **No policy for who runs the version check, or for a function already
  loaded.** The contract says the value is checked against what the whole
  cluster has deployed before install, but no source in rppd or yt-cluster
  says which process owns that check: rppd's master is whichever instance
  succeeded in marking itself master and is not the cluster's leader, while a
  roll is driven by the worker on the node the operator wrote the row on, and
  the two are chosen by different rules. The contract is also install-time
  only, so nothing describes a function that passed its check and is serving
  events when a roll changes its table underneath it, nor what its body should
  do on meeting the old shape. Both need a stated policy before a gate can be
  written: an owner for the check, and whether a server function's body is
  expected to be schema-adaptive in the sense the roll's own compatibility
  rule uses, and with what idiom.

### 2.16 One schema, several engines

- [ ] **No operator's view of a refusal list or of a mapped --plan is
  published.** The conversion's notes and its collected refusal list exist
  only in schema_guard/src/mapping.rs; no document or recorded run shows the
  text an operator actually reads, so chapter 2.16 has to describe what a
  refusal contains and print none. Capture the real output of a refused
  cross-vendor apply and of `--plan` on a mapped schema, run through sge-mysql
  or sge-sqlite, and put it somewhere the chapter and the ex/p2/16-refusals
  example can quote.
- [ ] **Nothing describes the cross-engine schema discipline a team needs.**
  No published document says how a team keeps one declaration honest across
  three engines over time: which vendor the canonical YAML is written for, how
  a review catches a refusal that only one target will raise, or what to do
  when one is found after the schema is already in production on another
  engine. The mechanism is documented and the practice around it is not, so
  chapter 2.16 had nothing to cite. A short section in schema_guard/yaml.md or
  sge/README.md would close it.

### 2.17 Verified, and not built

- [ ] **No coverage figure for the schema worker's own file.** The daemon's
  coverage measurement publishes by crate and by suite (93.6% of 73,941 lines,
  run of 2026-11-28 at ytserv 1.21.7) and reports no figure for the schema
  worker's own source file, so no number says what share of the roll's code
  any suite exercises. Either add a per-file line for it to
  nightly/coverage.md from coverage.yaml, or state in the coverage policy in
  yt-cluster-lite/tests/README.md that per-file figures are not published. Chapter
  2.17 cites the workspace figure and cannot narrow it to the worker.
- [ ] **Nothing in CI runs the sixteen sge example directories.** All sixteen
  sge/examples/ directories carry a test.sh that asserts by diff against a
  committed fixture, and test-all.sh runs them in turn, but none of the six
  workflows in that repository (apt, audit, coverage, sbom, scout, trivy)
  invokes either script, so an example is checked only on the day a person
  runs it. Part 2 calls those examples tested, which currently means a
  committed expected output rather than a gate. Wiring test-all.sh into a
  workflow would need a Docker postgres:14 per example, which test.sh already
  starts.
