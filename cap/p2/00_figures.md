---
published: false
---

# Part 2, step 4: the figure plan

*Not book content.* One entry per figure, returned by the examples pass of
2026-12-02 and not yet drawn. The house form is Part 1's: a `<figure>` holding an
`<img src="/cap/img/p2-NN-slug.svg">` with alt text and a numbered `<figcaption>`,
and the drawing itself 720 wide with a title, a desc and the dark-mode palette of
`img/p1-05-three-groups.svg`.

## 2.01

### Figure 2.01.1 - `img/p2-01-four-properties.svg`

- **alt:** the four kept properties as blocks, with two of them feeding the
  fourth
- **caption:** The four properties kept from the industry standard, each
  holdable or droppable on its own - and the one dependency between them:
  promotion as the replay of an artifact holds only because the checksum
  identifies the file and the history is per target.
- **shows:** Four labelled blocks in a row or square: an ordered immutable set
  of files (version from the name, order from the version); a checksum per file
  (has this run is a question about bytes); the history in the target database
  (a select, not a file on a laptop); promotion moves an artifact that already
  ran. Two arrows, from blocks 2 and 3 into block 4, carrying the reason - the
  history row's target column, and the digest that identifies the bytes. Each
  block carries its own status mark, and block 4's is visibly weaker than the
  other three's. A thin band under the drawing names what the competitors do by
  the author's own reading - track script execution, to stop a script running
  twice - so the reader sees the first block alone against all four.
- **rests on:** The four properties and the per-environment checksum history
  are the product page, dbinvent/scripts/content/sge.mjs - asserted. The
  history table's target column, and the run reading only the rows naming its
  own target, are sge/src/hl_table.yaml, sge/examples/baseline/test_result.sql
  and StatementLog::load_all in sge/src/dbm_log.rs - shipped. Promotion as
  replay of an artifact that already ran is the vendor's framing - asserted,
  with nothing in the repository exercising an environment chain. That both
  competitors amount to script-execution tracking is the author's own reading -
  asserted.

### Figure 2.01.2 - `img/p2-01-chain-vs-declaration.svg`

- **alt:** a chain of changesets against one declaration edited in place
- **caption:** The structure that is refused, against the one that replaces it:
  a chain of changesets, each a link identified by an id and an author, where
  the state of a table is read by reading all of them - against one mutable
  declaration with no version at all, where the third ticket edits the file
  rather than appending to it.
- **shows:** Left: three or four changeset links in a chain, each stamped with
  an id and an author, each holding a fragment of one table's state (create,
  add column, alter), with the table's current shape reachable only by reading
  the whole chain. Right: one file, one declaration of the same table, with the
  same three tickets having landed inside it; no version number anywhere on it.
  Between them, the three keys that have no counterpart - id, author, and the
  chain's order itself - struck through or greyed. Under the left side, the SQL
  reason the chain is argued from: ADD COLUMN IF NOT EXISTS exists, ALTER
  COLUMN ... IF EXISTS does not, so an alteration cannot be written safe to
  re-run and the file count grows per ticket. Under the right side, one clause
  pointing forward to chapter 06: two developers declaring the same column with
  different types meet in one merged declaration, where a reviewer resolves
  them.
- **rests on:** No changeset as a predefined linked list, no unique version or
  order required on a schema file, one file easy to handle with diff and merge:
  the declarative feature list on the product page,
  dbinvent/scripts/content/sge.mjs - asserted. The key mapping, including id
  and author unused, is the author's article Migrating from Flyway and
  Liquibase - asserted - re-checked against schema_guard/src/schema.yaml and
  derived as still exact. The missing ALTER COLUMN ... IF EXISTS, the guard in
  every file touching the column, and the file-per-ticket growth are the
  author's article Parallel backend development - asserted, with nothing
  measured; the missing clause is a property of SQL rather than of a migrator.
  The merge case is chapter 06's.

### Figure 2.01.3 - `img/p2-01-checksum-default.svg`

- **alt:** one changed script down three paths: hard stop, silent pass, and
  re-deploy
- **caption:** The sharpest fact in the chapter, drawn: one script whose bytes
  changed after it ran, sent down the three paths the sources describe - the
  product page's unconditional hard stop, the PostgreSQL path with the setting
  off, and the same path with it on - beside the repeatable script, for which a
  moved checksum is the trigger rather than the offence.
- **shows:** A single script box at the top, its digest shown before and after
  an edit, and three or four lanes below it. Lane A, the product page's claim:
  a version already applied under a different checksum is a hard stop, not a
  warning. Lane B, the PostgreSQL path with checksum=false, the default:
  nothing run, nothing said, the history still holding the old digest - this
  lane must be the visually loudest thing in the figure, because it is the
  default. Lane C, the same path with checksum=true: SGE-E305, the run stops.
  Lane D, a repeatable script: the moved digest is what makes it re-deploy.
  Each lane labelled with the script types it applies to (V and P for A to C, R
  for D) and with its status mark, so the reader can see that the claim and the
  default differ in which lane they describe and not in degree.
- **rests on:** The refusal with the setting on and the silent pass with it off
  are one test, a_changed_version_script_is_refused_only_with_checksum_on in
  sge/src/dbm_log.rs - tested; the branch itself is StatementLog::deploy, same
  file - shipped; SGE-E305 is sge/locales/log.yml. The digest being the base64
  of the file's MD5 is the same file's
  a_script_checksum_is_the_base64_md5_of_its_bytes - tested, and reproduced in
  ex/p2/01-checksum-clear. Enforced immutability and the unconditional hard
  stop are the product page, dbinvent/scripts/content/sge.mjs - asserted. That
  the newer per-engine path has no such setting is sge/src/xdb.rs - shipped.

### Figure 2.01.4 - `img/p2-01-transparent-pipeline.svg`

- **alt:** a driver layer against three engine clients, with the schema above
  both
- **caption:** The row the published table does not have: how the SQL reaches
  the server. A driver layer that reinterprets a script on the way, against the
  engine's own client handed the script unchanged - and above both, the one
  YAML declaration that is converted for whichever of the three engines is
  being applied to.
- **shows:** Two columns. Left: many engines behind one JDBC driver layer, with
  the script passing through that layer before it reaches a server - the
  breadth is the point, and it is the longer list. Right: three engines only -
  PostgreSQL, MySQL, SQLite - each reached by its own client, psql, mysql,
  sqlite3, with the script handed over unaltered so the client's own syntax
  works. Above the right column, one YAML schema declaration with three
  conversion arrows down to the three engines. Below the right column, the two
  things the trade costs, drawn as costs and not as footnotes: the client must
  be installed beside the binary, and the two newer binaries leave out sge's
  config file, its data files, compare, digest and the git and zip script
  sources. A status mark on each side, the left one external and undated.
- **rests on:** Three engines, the engine's own client rather than a driver,
  the same YAML schema on all three converted on apply, and what the two newer
  binaries leave out are sge/README.md and sge/src/xdb.rs - shipped, the tool
  listing the gaps itself. psql required beside the binary, and the image
  carrying psql and deliberately not sqlite3 or mariadb-client, are
  sge/README.md and sge/Dockerfile - shipped. The breadth of Flyway's support
  is the vendor's claim - external, and as undated as the rest of the table.
  That the narrower coverage is worth the pass-through, and the phrase
  transparent pipeline, are the author's - asserted. The conversion itself, its
  refusals and what a target loses are chapter 16's; the fourth engine on the
  not-built list is chapter 16's too.

## 2.02

### Figure 2.01.5 - `img/p2-01-two-folders.svg`

- **alt:** two script folders, two histories, one database
- **caption:** Taking over a database that already runs: the inherited folder
  and the other tool's history left exactly where they stand, the new folder
  and a history that begins at the baseline row, and the parallel period that
  ends when the last script the old tool created is in production.
- **shows:** One target database at the bottom. Above it, two folders side by
  side with their own histories: the inherited folder, its scripts already
  applied, pointing at the other tool's history table, drawn whole and
  untouched - no arrow of any kind from the new tool to it, which is the point
  of the figure. The new folder, pointing at a history table the configuration
  names and places (a schema and a table name of its own), whose first row is
  the baseline and carries no checksum. A time axis across the top marks the
  parallel period: new scripts go to the new folder from day one, the old tool
  keeps running until its last script is in production, and only then does the
  left half stop. One callout on the new folder: a file whose version is below
  one already applied still runs, because the history is keyed by type and
  version rather than kept as a high-water mark.
- **rests on:** prepare creating the history table under the configured name
  and schema, and creating that table, its sequence and its primary key and
  nothing more, is sge/examples/baseline/ and its CI-diffed test_result.sql,
  run in sge/e2e/run.sh case E1 - tested. The baseline row's type and empty
  checksum are BASELINE in sge/src/lib.rs and StatementLog::instance in
  sge/src/dbm_log.rs - shipped. The two folders, the parallel Flyway run, and
  the choice of YAML or SQL from there are the author's article Migrating from
  Flyway and Liquibase - asserted. Out-of-order insertion accepted by
  construction is derived from the history read in StatementLog::load_all; the
  article's claim that it is a setting on by default names a setting that does
  not exist. That nothing reads Flyway's own history table is the absence of
  any such code in sge/src/ - derived, and one of the chapter's open questions.

### Figure 2.02.1 - `img/p2-02-five-types.svg`

- **alt:** six script codes in the order they run, with Flyway's two marked off
  from the three additions
- **caption:** The six codes in the order one version applies them, each with
  the promise it makes about how often it runs and whether it is recorded.
  Flyway's `V` and `R` are marked off from the three slots this tool adds
  around them, and the after script sits outside the recorded region entirely.
- **shows:** A left-to-right band P, S, V, R with D inside the S step and the
  after script hanging off the end. Each code carries its extension and two
  short rows, `runs` and `recorded`, in the chapter's own words - once; every
  run, difference applied; once; again when the bytes change; with the S file
  of its version; every run and it cannot fail the migration. Flyway's two are
  grouped by one fill, the three additions by a second, and the after script is
  drawn dashed and outside the recorded region with `no row, no checksum` on
  it. Worth having only if the three groupings and the two property rows are
  all legible at once: the figure's job is that the five types are five
  different promises rather than five flavours of one thing.
- **rests on:** The order is shipped: `migrate_all_versions`,
  `deploy_pre_files`, `deploy_all_schemas` and `deploy_all_files` in
  sge/src/lib.rs, and the help's one line `(P)->(S)->(V)->(R)->(after)` in
  sge/src/i18n/en_clc.yaml. Each type's runs and recorded columns are shipped,
  from the same help and from `StatementLog::deploy`; D being recorded inside
  the S step is shipped, from `Etl::deploy_all` in sge/src/dbm_etl.rs. That P,
  S and D are the additions to Flyway's set is derived, by comparing the two
  sets, Flyway's being sge/README.md's own claim and external. That nothing
  writes the `A: After-Migrate` row the history table's column description
  promises (sge/src/hl_table.yaml) is derived: `after()` calls deploy with
  persist false.

### Figure 2.02.2 - `img/p2-02-one-version-chain.svg`

- **alt:** four scripts at one version, each needing what the one before it did
- **caption:** One version from `sge/examples/sql-and-yaml/`: the `P` file's
  function and extension, the `S` file's trigger and column default that need
  them, the `V` file's alter and insert that need the table, and the `R` file's
  update that needs the row. No other order runs at all, which is why the
  example is worth more than the table.
- **shows:** Four boxes in the order P, S, V, R, with the dependency named on
  each arrow rather than left implicit - `set_updated_at()` and `uuid-ossp`,
  then `test_schema.test_table`, then `the row with id = 1`. `after_each` at
  the end, with a second dashed arrow returning into the same version to show
  the extra run when a P file ran there, labelled derived. Worth having only if
  a reader can trace one arrow backwards and see immediately what would be
  missing: the point is that the order is a contract enforced by the schema and
  not by the tool's preference.
- **rests on:** The four shipped files and their contents -
  sge/examples/sql-and-yaml/P1_0__sp.sql, S1_0__schema.yaml, V1_0__table.sql,
  R1_0__table.sql - and the directory is run in CI on a fresh PostgreSQL 14 as
  step E1 of sge/e2e/run.sh (sge/.github/workflows/e2e.yml), so shipped and
  tested. The second `after_each` run is derived from the two call sites in
  sge/src/lib.rs and is covered by no test; the help does not mention it.

### Figure 2.02.3 - `img/p2-02-target-gates.svg`

- **alt:** one directory, four phase filters, and what reaches the run
- **caption:** `--target` is applied while the directory is read, not while it
  runs. Each phase has its own filter, defaulting to `--target`, so a file past
  its filter is absent from the plan rather than skipped in it - and an
  unversioned repeatable, which is `0.0.0`, passes every filter there is.
- **shows:** The directory's files on the left with their versions beside them;
  four labelled gates - `--pre_deploy`, `--schema_deploy`, `--version_deploy`,
  `--rr_deploy` - each with its own cut drawn at its own height; the loaded set
  on the right. The files past a cut are drawn outside the frame rather than
  greyed inside it, because absent and skipped are the distinction the figure
  exists for. `R__view.sql` at `0.0.0` is drawn passing all four, and one pair
  of unequal cuts - the schema at 2.0 with versioned scripts at 1.4 - is drawn
  as a single run. Worth having only if a reader sees that the right-hand set
  is the whole of what the run will walk.
- **rests on:** `FileFilters::new` and `FileFilter::parse_type` in
  sge/src/dbm_files.rs are shipped, and tested by
  `a_target_and_no_recursion_narrow_what_is_loaded` and
  `flyway_file_names_parse`, both run by cargo test on every push.
  `semver_parse("")` being 0.0.0 is shipped and tested in the same function.
  The four defaults, and `--target`'s own `*`, are shipped
  (sge/src/i18n/en_clc.yaml). Deploying two phases to two different versions in
  one command is derived from the four independent filters: no test covers the
  combination and no shipped example uses it, and that it is useful is
  asserted.

## 2.03

### Figure 2.02.4 - `img/p2-02-checksum-fork.svg`

- **alt:** one comparison, two outcomes, forking by script type
- **caption:** The whole of what immutable means here: one comparison between
  the recorded checksum and the file now. The branch is identical for every
  type until the point where `P` and `V` leave it, a cleared checksum rejoins
  the same branch as a changed file, and the schema path never reaches the
  comparison at all.
- **shows:** A single decision point with four inputs on the left - no row,
  checksum equal, checksum differs, recorded checksum cleared - where cleared
  merges into differs before the decision, so the drawing says they are one
  branch and not two. Two exits labelled by type: the R exit goes straight to
  `runs`; the P and V exit splits once more on `--checksum`, into `the
  migration fails (SGE-E305)` and `skipped`, with `the default is on` on the
  first and `does not mean apply my changed script` on the second. A separate
  line carries the S path around the whole diagram to `row written when
  something changed, or the deploy failed`, labelled `checksum never
  consulted`. Worth having only if the merge of the cleared input and the
  bypass of the S path are both unmistakable: those are the two things the
  table in prose cannot show.
- **rests on:** `StatementLog::deploy` in sge/src/dbm_log.rs is shipped, and
  three of the cells are tested by
  `a_changed_version_script_is_refused_only_with_checksum_on` in that file, run
  by cargo test on every push. `--checksum` defaulting to true is shipped
  (sge/src/i18n/en_clc.yaml); SGE-E305's wording is shipped
  (sge/locales/log.yml). The S bypass is shipped, from `deploy_all_schemas` in
  sge/src/lib.rs. That a cleared row takes the same branch as a changed file is
  derived - no source states it, no test covers it - and the whole R column has
  no test anywhere.

### Figure 2.02.5 - `img/p2-02-history-key.svg`

- **alt:** one history row with the key boxed, and the two statements that
  touch it
- **caption:** Seventeen columns, three of them the key. A run looks that
  triple up, updates the row in place with `times + 1` if it is there and
  inserts it if it is not - which is why `times` counts runs and the table does
  not grow with re-deploys - and reads back only `source_type || version`, for
  the rows where `ok` is true.
- **shows:** The seventeen column names laid out as one row, with `target`,
  `source_type`, `version` boxed as the key and `source` boxed in a second
  colour as the key a `D` row uses instead. The lookup on the left; on the
  right the projection a run reads back, with `ok` and `msg not like 'yt:%'`
  drawn as two small gates on the way out. Underneath, the columns an update
  sets marked off from the three it never sets - `target`, `version`,
  `created_on` - because that is what makes the D row of part 5 behave as it
  does. Worth having only if a reader can answer, from the drawing alone, why
  two labels do not collide and why a D file does not get a row per label.
- **rests on:** The seventeen columns are shipped (sge/src/hl_table.yaml) and
  tested: read back out of a live database by
  sge/tests/test_scen/case1/test.result and case2/test.result, compared by
  sge/tests/integration-test.rs on every push. Both statements, their
  predicates and the update's set list are shipped, from `persist_into` and
  `load_all` in sge/src/dbm_log.rs. That the D branch carries no `target` and
  that the update never moves a row to another label is derived, and
  ex/p2/02-history is the only thing that shows it.

### Figure 2.03.1 - `img/p2-03-two-inputs.svg`

- **alt:** one YAML file and a seven-stage catalog read meeting in a diff that
  emits only the difference
- **caption:** Figure 2.03.1. The two inputs of a declarative apply, and
  nothing else: one YAML file saying what must exist, and the catalog read at
  the start of the run in seven stages, meeting in a diff that emits the
  difference alone - with the slot a versioned tool would keep its chain in
  left visibly empty.
- **shows:** The file on one side as a partial table definition. On the other,
  the seven stages stacked in the generator's order - columns, primary keys,
  indexes, foreign keys, triggers, grants, row-access registry - each marked
  "whole database, filtered after" rather than per-table. The diff between
  them, one arrow out carrying the statements, and an outlined empty box where
  a chain, a version number or a recorded checksum would sit, labelled so a
  reader sees the absence is the claim. No numbers anywhere, because no
  published figure times an apply.
- **rests on:** The seven calls of load_info_schema in
  schema_guard/src/loader.rs - shipped. migrate1 as connect, one transaction,
  default options, commit, count of tables changed, schema_guard/src/lib.rs
  with the API table of schema_guard/agent.md - shipped. That the library path
  writes no history row and has no file name at all - shipped. That the model
  is declarative and append-only - shipped, agent.md's two rules and pillar 20
  of yt/pillars.md. No timing is sourced anywhere, so the figure carries none.

### Figure 2.03.2 - `img/p2-03-eleven-fields.svg`

- **alt:** the eleven fields of the Changes type with a twelfth slot drawn as
  absent
- **caption:** Figure 2.03.2. The whole vocabulary of a declarative apply:
  eleven fields of one type, handed back per table touched, with the field a
  drop would need drawn as absent rather than as switched off - and a table
  that matches reporting no changes at all rather than eleven empty ones.
- **shows:** Eleven labelled cells in the order changes.rs declares them, each
  with its one-line meaning. A twelfth cell as an empty outline, captioned that
  there is no field for a drop, so a caller cannot report one even by mistake.
  Beside them the two things a callback is actually handed: Some(Changes{...})
  for the changed table and None for the unchanged one, with the SQL-parts
  count the same in both, so that "nothing changed" and "no statements were
  prepared" are visibly different claims.
- **rests on:** The Changes struct, its eleven fields and their field comments
  in schema_guard/src/changes.rs - shipped. Changes::some() returning None when
  is_empty(), with its unit test changes_are_some_only_when_there_are_any -
  tested, no database. The assertion seen[2] == (Some("public.same"), None, 5)
  in schema_guard/tests/plan.rs, on a throwaway cluster, run by ci.yml and
  e2e.yml - tested. That the tool's plan digest is built from these fields
  rather than from the SQL, sge/src/lib.rs passing dbm_digest::changes -
  shipped.

### Figure 2.03.3 - `img/p2-03-read-once.svg`

- **alt:** five declaration keys split between a column being created and a
  column that already exists
- **caption:** Figure 2.03.3. Five keys, read on the way in and never again:
  against a column being created every one is honoured, against a column that
  already exists each produces nothing - while the table's own comment, the
  exception in the other direction, is written whenever anything about the
  table changed.
- **shows:** Two parallel tracks over the same five rows - defaultValue,
  nullable: false, a column description, a changed sql suffix, a composite
  primary key. The create track honours all five; the existing track is blank
  for the first four, and the fifth is marked not as silence but as a refusal
  under default options, with a pointer to chapter 05 and a note that
  with_index_drop turns it into a drop and re-add. A line crossing both tracks
  for the table comment, honoured on both. The one function that assembles a
  column definition drawn once, with its two call sites and no third.
- **rests on:** PgColumnDfn::def in schema_guard/src/loader.rs, reached only
  from the CREATE TABLE branch and the ADD COLUMN branch of
  Table::deploy_plan_pg in src/table.rs - shipped. The existing-column branch
  comparing the type and dropping NOT NULL in one direction only,
  !existing_nullable && desired_nullable - shipped. Table::comments called from
  the create branch alone, and changes.comment set inside the if exec branch -
  shipped. The three lines of sge/README.md's Schema/Table deploy by definition
  restriction notice - asserted. The desired_pk != existing_pk guard with
  table.pk_changed and the ABSENT MEANS UNCHANGED comment above it - shipped.
  That with_index_drop is unreachable from an sge config file - derived from
  CONFIG_APP and ConfigMap::load.

### Figure 2.03.4 - `img/p2-03-two-halves.svg`

- **alt:** one history table read by the script half of the tool and not by the
  schema half
- **caption:** Figure 2.03.4. One history table, two halves of one tool: a P, V
  or R file whose recorded checksum matches the file on disk is not run again,
  while a schema file is applied on every pass whatever the table holds - the
  row recording the outcome, written when something changed and absent when
  nothing did.
- **shows:** The history table in the middle. On the left the script path: an
  arrow in from the already-deployed lookup, a gate that stops a matching file,
  and a row written after the run. On the right the schema path: no arrow in at
  all, the whole file stepped through, then one question - did anything change
  - with a rollback branch that writes nothing and a commit branch that upserts
  with times + 1. The checksum column singled out and labelled "written by both
  halves, read by one". A small third lane for the author's second article's
  claim, struck through where the code differs from it.
- **rests on:** StatementLog::deploy in sge/src/dbm_log.rs returning early on a
  matching checksum, and refusing or passing over a changed V or P by the
  checksum option - shipped. deploy_all_schemas in sge/src/lib.rs: handed the
  already-deployed set, never querying it, tracking do_persist, rolling back
  when it is false and persisting only when it is true - shipped.
  persist_into's lookup, its times = times + 1 update and its insert - shipped.
  That an S row's checksum is never read back - derived, the only reader being
  StatementLog::deploy. The second article's classification of S as a
  changeable type - asserted, cap/p4old/02, corrected against the code.

### Figure 2.03.5 - `img/p2-03-nothing-held.svg`

- **alt:** a schema file edited in place beside the four things its history row
  keeps
- **caption:** Figure 2.03.5. What is left after a schema file changes without
  a number: a row holding a path, a version, a digest and an outcome, and no
  copy of either declaration anywhere - set against the bumped version beside
  it, which keeps the earlier file addressable and still reverses nothing.
- **shows:** Two tracks. Above: one file name, two successive bodies, one
  history row whose digest is overwritten by the second - the first body greyed
  and with no arrow reaching it from anything in the database. The row's four
  kept fields labelled, and a fifth slot for the YAML drawn as absent. Below:
  two file names at two versions, both bodies kept by version control, and an
  arrow from re-applying the earlier one that produces no DROP, with the later
  columns left in place. One honest gap marked on the lower track where nothing
  documents what re-running an earlier target does.
- **rests on:** The row's columns, sge/src/hl_table.yaml - shipped. The upsert
  setting checksum = $5 and times = times + 1, sge/src/dbm_log.rs - shipped.
  That for a schema file the digest is never compared - derived. The margin
  note that a schema changed without a number cannot be rolled back, and the
  convention of bumping the version and shipping the whole declaration or only
  the delta - design position, cap/p4old/03, in no repository source. That
  bumping reverses nothing because the generator emits no DROP - derived from
  the append-only rule. What re-applying an earlier version with --target does
  once a later one has been applied is documented nowhere, so the figure marks
  it as unknown and must not assert it.

## 2.04

### Figure 2.04.1 - `img/p2-04-absence-six-paths.svg`

- **alt:** six comparison paths and what each does with an entity the
  declaration never mentions
- **caption:** What absence means, path by path: a column, a primary key, an
  index and a trigger the file never names are left exactly where they are,
  while a NOT NULL not restated is dropped unguarded and a grantee not named is
  a REVOKE held back only by a default. Four paths and two exceptions, from one
  rule.
- **shows:** Six horizontal lanes, one per comparison path, each labelled with
  the entity kind and the source that governs it. Four lanes end in a closed
  gate marked "nothing generated"; the NOT NULL lane runs straight through an
  open gap with no gate drawn at all and ends in ALTER ... DROP NOT NULL; the
  grantee lane ends at a gate labelled with_revoke that is shut, with the
  refused REVOKE and SG-E062 behind it. The two exceptional lanes need to read
  differently from the four - no gate versus a shut gate - because that
  difference is the whole figure.
- **rests on:** The ABSENT MEANS UNCHANGED block and the absence of any DROP
  COLUMN on the PostgreSQL path, schema_guard/src/table.rs - shipped. The
  !desired_pk.is_empty() clause, same file, commit 63721f9 - shipped. The index
  loop over self.index_groups (src/index.rs) and the trigger loop over
  self.triggers.list (src/table.rs), both iterating declared objects only -
  shipped. The nullability check and its parse default nullable: true
  (src/table.rs, src/column.rs) - shipped, and tested by
  tests/plan.rs::each_table_comes_with_its_changes. The grantee-not-in-YAML
  branch, src/grant.rs, with the loader's AND grantor != grantee, src/loader.rs
  - shipped, untested.

### Figure 2.04.2 - `img/p2-04-guard-matrix.svg`

- **alt:** eight MigrationOptions fields against seven refusal codes, with the
  three that guard nothing and the one outcome with no code
- **caption:** The eight fields against the seven codes. Four booleans carry
  every numbered refusal between them, three carry none, the security mode
  carries a destructive class with no code of its own, and one destructive
  outcome sits outside the grid entirely. The published summary - seven
  options, each guarding a destructive class - is wrong twice over.
- **shows:** A grid: eight field rows against seven code columns, cells marked
  where a field guards a code. with_size_cut takes two, with_index_drop two,
  with_revoke two, with_trigger_drop one; without_failfast, exclude_triggers
  and with_ddl_retry are visibly empty rows; security is marked destructive
  with an empty row and a side note for DROP POLICY under Lsr. Below the grid,
  detached from it, one row for the unguarded DROP NOT NULL with both axes
  blank. The empty rows and the detached row are the content - a reader should
  be able to count 8, 7, 4 and 1 off the drawing.
- **rests on:** MigrationOptions' eight fields and their doc comments,
  schema_guard/src/lib.rs - shipped, with the defaults tested by
  test_schema_opt and the_builder_sets_each_option (both in CI via
  schema_guard/.github/workflows/ci.yml). The seven message keys and their
  stated conditions, schema_guard/locales/table.yml - shipped. Each guard site:
  src/table.rs (size cut, incompatible, trigger, primary key), src/index.rs,
  src/grant.rs - shipped. The unguarded DROP NOT NULL, src/table.rs - shipped
  and tested. The seven-options summary being corrected is Where Rows Live Part
  09's; the correction itself is derived.

### Figure 2.04.3 - `img/p2-04-refusal-anatomy.svg`

- **alt:** one refusal message pulled apart into its slots, beside the same
  situation under without_failfast and under the slog build
- **caption:** SG-E047 taken apart: the table, the key it has, the key the file
  asked for, and both statements it declined - the DROP CONSTRAINT and the ADD
  PRIMARY KEY it would have been paired with. Beside it, the same refusal under
  without_failfast, which is a comment block in the library's default build and
  nothing at all in the build sge ships.
- **shows:** Three panels of the same event. Left: the SG-E047 message with its
  five interpolation slots labelled and filled, the two declined statements set
  out so a reader can see they are paste-ready. Middle: the same situation with
  without_failfast on, showing the eprintln! header and the -- SKIPPED
  (with_index_drop=false) block under it, going to standard error. Right: the
  identical code path with the slog feature on, with the print site struck out
  and nothing arriving anywhere, under a line naming sge/Cargo.toml as the
  build that does that. The three panels must be the same event three times,
  not three events.
- **rests on:** table.pk_changed's template with its table, from, to, drop and
  add placeholders, schema_guard/locales/table.yml - shipped. The primary-key
  branch building drop_pk_sql and add_pk_sql and the SKIPPED template,
  schema_guard/src/table.rs - shipped. The five print sites, each an eprintln!
  under #[cfg(not(feature = "slog"))] with nothing standing in for it:
  src/table.rs three times, src/index.rs, src/grant.rs - shipped. sge taking
  schema_guard_tokio with features = ["slog"], sge/Cargo.toml line 142 -
  shipped. That the skipped block therefore reaches nobody through sge is
  derived from those two and is NOT what the chapter currently says; see notes.

### Figure 2.04.4 - `img/p2-04-two-edits.svg`

- **alt:** two timelines over three runs, the declaration re-read each time
  against the script recorded once
- **caption:** Why a contract step is two edits. The declaration is compared
  against the catalogue on every run; a versioned script runs once and is
  recorded. Over three runs the one-edit lane loses the column and gets it
  back, and nothing in the history looks wrong - each half did exactly what it
  is specified to do.
- **shows:** Two parallel timelines, three runs each, the schema order P-S-V
  marked inside every run. Upper lane, one edit: run 1 creates the column and
  drops it, run 2 creates it again while the script is skipped as recorded, run
  3 the same, ending with the column present. Lower lane, both edits at once:
  the column dropped on run 1 and nothing to do thereafter. A third short lane
  or inset for the late fix - the column already back, the file edited, and the
  column staying put with the script recorded - since that is the case the
  article's one line does not cover.
- **rests on:** migrate_all_versions' order, and deploy_all_schemas applying
  files.schemas.get(ver) with no history gate, sge/src/lib.rs - shipped. V
  scripts run once and recorded, sge/README.md and the history table's
  source_type and version, sge/src/hl_table.yaml - shipped. S files as the
  mutable type against immutable V, sge/examples/versions/README.md - shipped.
  ABSENT MEANS UNCHANGED, schema_guard/src/table.rs - shipped. The scenario and
  the one-line fix, cap/p4old/02-pre-and-post-scripts-and-versioning.md section
  Final mix - the author's design position, undated, no measurement. The
  late-fix consequence is derived and is modelled in
  ex/p2/04-contract-two-edits/recreate.py, which was run.

### Figure 2.04.5 - `img/p2-04-one-row-two-readers.svg`

- **alt:** one configuration row read by the migration's options and by the
  cluster's schema gate, the gate consulting one field of eight
- **caption:** One row, two readers. The cluster's C sg_migration row becomes
  SchemaGuard's MigrationOptions for every node's run, and the same row is what
  the reconciliation gate judges a column difference by - so the generator's
  refusal set is the cluster's rule set by construction. The gate reads one
  field of the eight and carries the rest of the rules in its own code.
- **shows:** A single row at the centre feeding two arrows. Left: sge's migrate
  reading it once and cloning the options into every node's run, with the cost
  marked - one row, every node, no per-node and no per-archive override. Right:
  ytserv's gate reading the same row but drawing only with_size_cut from it,
  with its primary-key and NOT NULL rules shown as written-in copies rather
  than as reads. Below the gate, the two verdicts - a difference the engine
  would amend lets the comparison run, one it would refuse holds the table out
  of comparison and repair - and the dead end where convergence would be,
  marked as a brake and not a repair.
- **rests on:** migration_options reading cfg's sg_migration field by field and
  dbm_yt::sg_migration reading the row once per migrate, sge/src/lib.rs and
  src/dbm_yt.rs - shipped, with
  migration_options_follow_the_clusters_sg_migration and
  migration_options_security asserting both halves in CI. The field names the
  row accepts and the contract-step instruction, yt-cluster/sge_worker.md
  section 2 - shipped. The gate's verdict table, its single sg_flag(...,
  "with_size_cut") call and its own copies of the NOT NULL and primary-key
  rules, yt-cluster/ytserv/src/state/schema.rs - shipped. That no background
  path may set a destructive option, yt-cluster/rdbm.md section 6 - design,
  headed analysis with nothing implemented. No example directory covers this
  section, which is why it needs a figure.

## 2.05

### Figure 2.05.1 - `img/p2-05-one-directory-two-paths.svg`

- **alt:** one directory of six files, the order they run in, and the two
  different routes each half takes to the database
- **caption:** <b>Figure 2.05.1.</b> One directory, six files, two routes: the
  schema file goes through the library on a driver connection inside one
  transaction, the SQL scripts go through psql as a separate process, and the
  run has at least two commit boundaries rather than one.
- **shows:** The six files of the shipped mixed directory as one column in run
  order (P1_0__sp.sql, S1_0__schema.yaml, V1_0__table.sql, R1_0__table.sql,
  then version 2.0's S and V, then after.sql), with an arrow from each into one
  of two lanes: the YAML lane through schema_guard_tokio on a driver
  connection, drawn inside a single transaction box; the SQL lane through a
  psql process, each file in a transaction box of its own. The commit
  boundaries must be visible as separate closures, with the failure case marked
  on the V lane - a V script failing after a successful S deploy in the same
  run leaves the schema change committed and its own work rolled back. The
  after script hangs off the end outside both, with no history row. One history
  table sits under both lanes, to make the point that the two routes are one
  record.
- **rests on:** The two ways the tool combines and the within-version order:
  sge/README.md, sge/man/en.h2m section 1, sge/src/i18n/en_clc.yaml
  ((P)->(S)->(V)->(R)->(after)) - shipped. The two routes and the two commit
  boundaries: sge/agent.md for 2.4.0, the YAML through schema_guard_tokio on a
  driver connection inside a transaction and SQL scripts through psql - shipped
  for the architecture, derived for the claim that a mixed run therefore has at
  least two boundaries, and no test exercises the mid-run failure. The six
  files and the fact that after scripts write no history row:
  sge/examples/sql-and-yaml/ with sge/man/en.h2m section 1 - tested, CI runs
  the directory as step E1 of sge/e2e/run.sh. The per-file transaction
  defaults: sge/src/i18n/en_clc.yaml, --schema_transaction=file and
  --version_transaction=single - shipped. Example: ex/p2/05-one-directory/.

### Figure 2.05.2 - `img/p2-05-three-contracts.svg`

- **alt:** four script prefixes against what an edit to the file means after it
  has run
- **caption:** <b>Figure 2.05.2.</b> Four prefixes in one directory and four
  answers to one question: what an edit to a file means after that file has
  already run - with the column that catches readers out, where turning the
  checksum check off makes the edit legal and still not effective.
- **shows:** Four rows, one per prefix (P, V, R, S), against three columns: the
  file unchanged, the file edited with --checksum=yes, the file edited with
  --checksum=no. The cells carry only three outcomes - refused with SGE-E305,
  passed over, runs - so the reader sees that P and V share a row shape, that
  R's edit is its deployment, and that S runs in every cell including the
  unchanged one. The emphasis belongs on two cells: V edited with the check
  off, which is passed over rather than run, and S unchanged, which runs anyway
  because no history gate stands in front of it. A band under the table carries
  the review consequence: one commit, three one-file diffs that look alike.
- **rests on:** The contracts: sge/man/en.h2m section 1 - a P or V script fails
  the migration when its file changed after it ran, --checksum=no turns that
  check off, R runs again whenever its file changes, S is compared with the
  database - shipped. The decision itself: deploy in sge/src/dbm_log.rs, the
  checksum compare and the V-or-P arm, with the deployed set read from the
  history with and ok in its where clause - shipped. All three outcomes of an
  edited V file: the unit test
  a_changed_version_script_is_refused_only_with_checksum_on in
  sge/src/dbm_log.rs, which needs no database - tested, cargo test on every
  push. No history gate on an S file: deploy_all_schemas in sge/src/lib.rs -
  shipped. Example: ex/p2/05-three-contracts/, whose run output is the figure's
  content.

### Figure 2.05.3 - `img/p2-05-two-round-trips.svg`

- **alt:** two timelines, one for each direction in which the two halves undo
  each other
- **caption:** <b>Figure 2.05.3.</b> Both hazards, one timeline each: the
  constraint a script added and the next comparison drops, and the table a
  script dropped and the next comparison recreates empty - with the remedy
  under each, two edits rather than one.
- **shows:** Two parallel timelines of two runs each. Top: run 1 applies the S
  file then the V script, ending with the NOT NULL in place; run 2 changes
  nothing on disk, the S file is read again, the database has a NOT NULL the
  YAML does not have, DROP NOT NULL is emitted, the V script is recorded and
  silent. Bottom: run 1 creates both tables then drops one; run 2 recreates it
  empty while the V script stays recorded. Under each timeline the remedy as
  two edits that travel together, with the asymmetry marked that makes them
  necessary - the declaration is re-read every run, the script is not. One
  marker must say that the first remedy stops the next drop and does not
  restore the constraint already lost, because NOT NULL is never added to an
  existing column. A small note: neither hazard can occur in a directory with
  one prefix in it.
- **rests on:** Database NOT NULL with YAML nullable gives ALTER COLUMN ...
  DROP NOT NULL, never for a PK column; database nullable with YAML nullable:
  false gives nothing: schema_guard/agent.md, What it generates, with trap 2
  marked verified in the code - shipped. The cluster restating the first under
  its defaults: yt-cluster/sge_worker.md, status 2026-11-04 - shipped. A schema
  file drops nothing it leaves out: sge/man/en.h2m section 13 - shipped. The
  second hazard and its one-line remedy in the author's own words:
  cap/p4old/02, Final mix - design position. A recorded V does not run again:
  sge/man/en.h2m section 1 with the deployed-set select in sge/src/dbm_log.rs -
  shipped. The round trip between the two, in both directions, is derived: no
  source composes them and no test runs a V and then an S in one directory.
  Examples: ex/p2/05-round-trip/, with ex/p2/04-contract-two-edits/ for the
  column case and ex/p2/04-not-null/ for the unguarded drop.

### Figure 2.05.4 - `img/p2-05-where-a-change-goes.svg`

- **alt:** a change entering a mixed directory and the four places it can end
  up, with two dead ends
- **caption:** <b>Figure 2.05.5.</b> The routing this chapter settles: what a
  declaration can carry, what has to be a versioned script, what has to be a
  repeatable one - and the two places a hybrid goes quiet, where the
  declaration needs something a script made and the migration reports success
  anyway.
- **shows:** A change enters at the left and fans out to four destinations: the
  S file, a P script, a V script, an R script. Each edge is labelled with the
  kind of change that takes it - a new table or column to the declaration; a
  function, procedure, view, sequence or extension to P or R, because the
  format parses those keys and does nothing with them; a NOT NULL on an
  existing column, a changed default, a changed sql suffix or a composite
  primary key to a V script, because the comparison cannot see them; code in
  the database to an R script, whose job is CREATE OR REPLACE FUNCTION. The V
  edge must carry its second half, that the S file is edited in the same change
  or the next comparison undoes the script. Two edges end in dead ends rather
  than at a destination: a foreign key to a table only a script created, and
  data rows in a table whose shape did not move - both skipped, with the
  migration reported successful. The dead ends are the only marked-silent paths
  in the drawing.
- **rests on:** Parsed and not acted on - data_file, the table transaction key,
  pg_partman, and the schema-level roles, functions, procedures, views and
  sequences - is trap 8 of schema_guard/agent.md, each trap marked verified in
  the code, with the keys reserved under a comment in
  schema_guard/src/schema.yaml; two of those entries are the library's boundary
  and not the product's, since the tool does act on data_file and on a table's
  transaction key - shipped. The changes an existing object never sees: the
  same file's generation table and traps 2, 4 and 10, with chapter 2.04 and
  ex/p2/04-absent-means-unchanged/ owning the set - shipped. That the V script
  alone is not enough and the S file has to be edited with it: derived, both
  behaviours documented, their composition not. An R script's job as CREATE OR
  REPLACE FUNCTION: cap/p4old/03, with sge/examples/sp/ as the tested round
  trip. The two silent skips: traps 6 and 7 of schema_guard/agent.md, marked
  verified in the code and demonstrated by no example directory - shipped.
  Examples: ex/p2/05-one-directory/ for the licence and ex/p2/05-round-trip/
  for the undo.

## 2.06

### Figure 2.05.5 - `img/p2-05-what-each-record-keeps.svg`

- **alt:** the objects of one mixed run against the three records of it, with
  the gaps marked
- **caption:** <b>Figure 2.05.4.</b> One mixed run and three records of it:
  what the snapshot keeps, what only a filtered pg_dump keeps, and what the
  history row carries - with the two questions a reviewer asks first, which
  none of the three answers.
- **shows:** A grid: rows are the objects of the shipped mixed run (the four
  declared columns, the column a V script added, the primary key, the
  uniqueness of uuid, the trigger, the trigger function and its body, the
  uuid-ossp extension, the two sequences, the table description, the sql:
  suffixes that produced them), columns are the YAML snapshot, the filtered
  pg_dump and the history row. Cells are present, absent, or present in a
  different vocabulary - the uniqueness being a column-level unique index in
  one and a table constraint in the other. Two rows at the foot are the
  questions, blank across all three columns: which half of the directory made
  this column, and which version of this body is installed. The point the
  layout must carry is that no column of the grid is a superset of another.
- **rests on:** Read off the two committed expectations of
  sge/examples/sql-and-yaml/ - test_result.yaml and test_result.sql - which
  that example's test.sh diffs a real run against; CI runs it as step E1 of
  sge/e2e/run.sh: tested. The snapshot carries the V-added extra column with
  its default and NOT NULL and has no mention of a trigger, a function or an
  extension in 124 lines; the dump carries the extension, the function's whole
  body, the trigger, the unique constraint and the two sequences, and no
  COMMENT ON at all because test.sh filters it out; the description in the
  snapshot is the first schema file's wording, which follows from trap 4 in
  schema_guard/agent.md, marked verified in the code - derived, by reading the
  two shipped S files against the expectation. The history's seventeen columns
  and the absence of one for a body: sge/src/hl_table.yaml - shipped. The
  practice that fills that gap, a version and a ticket number inside the body:
  sge/examples/sp/sp_first.sql's own hint comment, tested as a round trip, and
  cap/p4old/03 - asserted. Example: ex/p2/05-what-the-record-says/.

### Figure 2.06.1 - `img/p2-06-template-not-a-table.svg`

- **alt:** three table blocks in one file, one stepped over by every deploy
  path, and a catalog holding two rows
- **caption:** A template is a construct that exists only while the file is
  parsed: three tables declared, one flag, and five deploy paths that each
  check for it and step over. The catalog on the right has two rows and no
  column that could say either of them came from a template.
- **shows:** Left: one YAML file as three stacked table blocks, the first
  marked `template: true` and drawn dashed. Centre: five labelled lanes leaving
  the file - the PostgreSQL table plan, the foreign-key plan, the MySQL plan,
  the SQLite plan, the row-security deploy and the Superset bundle - each with
  the dashed block's lane terminated by a small stop mark at the same
  predicate. Right: a catalog listing with exactly two table rows. A
  caption-level note that this is not CREATE TABLE ... LIKE, not inheritance
  and not a partition parent, so there is nothing to look for.
- **rests on:** Shipped: the one-line `is_template` predicate defaulting to
  false (schema_guard/src/table.rs) and the six skip sites it guards -
  src/schema.rs twice for the table and foreign-key plans, src/mysql.rs,
  src/sqlite.rs, src/security.rs and src/superset.rs. Derived, and stated as
  such in the chapter: that nothing in the database can say a table was built
  from a template. The two-tables-of-three count is the model run in
  ex/p2/06-template-merge/, part 1.

### Figure 2.06.2 - `img/p2-06-list-order.svg`

- **alt:** two arrows running opposite ways over a list of three templates, one
  for precedence and one for column order
- **caption:** A list of templates is applied in order and each merge puts the
  incoming template's columns in front, so precedence and column order run
  opposite ways: the name written first wins a collision, the name written last
  supplies the leading columns. Reading the list left to right gets one of the
  two right.
- **shows:** A `template: [a_t, b_t, c_t]` line across the top. Beneath it,
  three merge steps as snapshots of one growing column list, so a reader can
  watch `c_t`'s column arrive in front of `b_t`'s and `b_t`'s in front of
  `a_t`'s. Two arrows spanning the whole figure in opposite directions, one
  labelled for collisions and one for order, with the resulting list at the
  bottom and the colliding column `k` marked with which template it came from.
  The repository's own `template: [public.base_table, audit_template]` named as
  the case this makes read `changed_by` first.
- **rests on:** Derived, and marked derived in the chapter:
  schema_guard/src/schema.rs resolve_templates applying the list in order, over
  schema_guard/src/table.rs merge_from putting the template's columns first and
  letting what is already there win a name collision. The step-by-step column
  lists and the three-template collision case are the real output of merge.py
  in ex/p2/06-template-merge/, parts 3 and 4. No test covers a list, and no
  document mentions one.

### Figure 2.06.3 - `img/p2-06-write-once.svg`

- **alt:** a custom SQL fragment passing one way into a CREATE statement, with
  three return paths blocked
- **caption:** Custom SQL is write-once and therefore undiffable. A fragment
  goes into the statement that creates its object and never into an ALTER,
  never back out through a snapshot, and never across a vendor change - so
  there is no state to compare, and no drift to detect.
- **shows:** A single `sql:` value entering from the left and reaching a CREATE
  TABLE, with the fragment visible in its place in the statement. Three return
  paths drawn back toward the declaration, each blocked and labelled with what
  blocks it: no ALTER TABLE on an object the database already has (with the
  foreign key marked as the one exception, and its own sql still excluded), a
  snapshot that writes names, types and the primary key and nothing else, and
  the cross-vendor mapping that leaves the fragment out and reports the
  omission. One fragment drawn passing the vendor gate - `UNIQUE`, converted
  into the schema's own fields - to show why the worked example writes exactly
  that.
- **rests on:** Shipped: sge/README.md's two restriction notices, the deploy
  one and the snapshot one. Shipped: the cross-vendor omissions reported rather
  than dropped, and the conversion of UNIQUE, NOT NULL, NULL and PRIMARY KEY
  into the schema's own fields (chapter 16's subject at length). The statement
  each slot lands in is Verified, from sge/examples/sql-and-yaml/ and its
  expected test_result.sql, which sge's e2e workflow diffs - see
  ex/p2/06-sql-slots/.

### Figure 2.06.4 - `img/p2-06-value-cut.svg`

- **alt:** one declaration's values fanning into three lanes: cut at a double
  dash, truncated at a separator, or untouched
- **caption:** Every SQL-bearing field passes through one of two functions, and
  the two behave differently enough that knowing one is worse than knowing
  neither: a value is cut at its first unquoted double dash, a name is
  truncated at its first separator, and a description goes through untouched.
- **shows:** Three lanes from one table declaration. Lane one, as_esc: four
  values arriving and leaving, one kept whole because its double dash is inside
  each of the three quoting forms, one cut at the dash, and one that begins
  with `--` leaving as an empty string. Lane two, safe_sql_name: `order id`
  arriving and `order` leaving, with the five separators listed on the gate and
  the resulting statement shown as valid SQL for a different column. Lane
  three, description: arriving and leaving unchanged into a COMMENT. A marked
  box showing the documentation's own four placeholder slots all emptying into
  lane one.
- **rests on:** Tested, which is this chapter's strongest evidence:
  schema_guard/src/utils.rs, the two named unit tests
  a_double_dash_inside_a_quoted_text_is_kept (15 pairs, including all three
  quoting forms) and safe_test (7 pairs), both run by cargo test in the crate's
  CI under the default features and under --features slog. Shipped: which
  fields reach which function, from the as_str_esc and safe_sql_name call sites
  in src/column.rs and src/table.rs, and description read with as_str. The four
  emptied documentation slots are the real output of cut.py in
  ex/p2/06-comment-cut/, part 2.

### Figure 2.06.5 - `img/p2-06-marker-where.svg`

- **alt:** a script's lines as a strip, with the documented marker position
  against the positions that actually work
- **caption:** The one opt-out from a per-file transaction is a comment the
  documents place on the first line. The scanner reads any comment line, the
  shipped example puts it on the second, a marker after the first statement
  still counts - and three spellings of it fail without a word.
- **shows:** A script drawn as a numbered strip of lines. Markers at three
  positions: line 1 where the article and the command-line help put it; line 2
  where the shipped example actually puts it, with line 1's six-character
  comment shown as too short to be scanned; and a line after the first
  statement, still honoured. One marker drawn on the same line as a statement
  and struck out, because the line is abandoned at its first letter. Beside the
  strip, the three-row spellings table from the chapter, with the two rows that
  silently keep the transaction shaded, and above everything the key
  `version_transaction` drawn overriding the whole strip.
- **rests on:** Shipped: the single-transaction default, the psql -X -v
  ON_ERROR_STOP=1 -f invocation and the executor's V-only condition
  (sge/src/dbm_log.rs). Tested, by two CI tests of sge:
  the_single_transaction_comment_is_read_from_the_head_of_a_script, which pins
  =no to true, and v_test, which asserts the scanner's answer for the P, V and
  R fixtures in sge/tests/test_scen/case1/ - the V fixture being the line-2
  case. Shipped: sge/examples/simple/V1_1__sample_ddl.sql with its marker on
  line 2. Derived, and marked derived in the chapter: that a marker after a
  statement is read, and that the key overrides the marker. The positions, the
  spellings and the line-length rule are the real output of scan.py in
  ex/p2/06-single-transaction/, parts 2 to 4.

## 2.07

### Figure 2.07.1 - `img/p2-07-inside-the-deploy.svg`

- **alt:** a dictionary's rows arriving inside the migration rather than after
  it
- **caption:** <b>Figure 2.07.1.</b> The category claim the chapter's title
  makes: one YAML file's declaration and its CSV inside one transaction, one
  history table and one checksum, against the loader that runs afterwards with
  a version, a transaction and a record of its own.
- **shows:** Two bands over the same timeline. The upper band is this
  subsystem: a schema file whose table declaration carries `data_file`, the DDL
  pass and then the data pass for that file, both inside one transaction
  boundary drawn around them, with one history table underneath taking an S row
  and a D row from the same run and one checksum deciding whether the next run
  opens the file at all. The lower band is the alternative the claim is
  against: the same DDL, a commit, then a separate loader with its own
  transaction, its own version and no row in that history. The transaction
  boundary must be drawn as breakable, labelled with the two things that break
  it - `schema_transaction=table` and a retry run - because the chapter says
  the pass sits inside it unless those hold. The D row must carry the file's
  name where the S row carries a version, because that is the next figure but
  one's subject and the asymmetry starts here.
- **rests on:** The declaration's one line and its placement beside the column
  list: shipped (schema_guard/src/table.rs, src/schema.yaml). The pass at the
  end of each YAML file's migration, inside the version's schema deploy and
  before that version's scripts: shipped (sge/src/lib.rs, deploy_all_schemas
  then deploy_all_files). The two things that break the transaction,
  `schema_transaction=table` and a retry run: shipped (sge/src/dbm_etl.rs,
  Etl::from's table_tr). One history row per data file with its checksum and
  the skip on an unchanged file: shipped (sge/src/dbm_log.rs, the etl.unchanged
  branch); the row's existence end to end: tested
  (sge/tests/integration-test4.rs). The feature list's own words, "simple ETL
  for extraction on snapshot and load data on migration": shipped
  (sge/README.md). No measurement anywhere, so the figure carries no time axis
  with numbers on it.

### Figure 2.07.2 - `img/p2-07-where-the-loader-looks.svg`

- **alt:** the four branches that decide a data file's directory, in order,
  with the YAML file's own directory outside them
- **caption:** <b>Figure 2.07.2.</b> Four branches in order, and the one that
  surprises people is the second: a `--snapshot_to` naming a file silently
  makes that file's directory the data directory. The directory of the schema
  file is never consulted.
- **shows:** A decision ladder read top to bottom, four rungs: `--snapshot_to`
  when it names a directory; the directory of the file `--snapshot_to` names,
  when it does not; `--source_dir` when `--snapshot_to` is unset; `./` when
  neither is. Each rung carries one worked spelling and the directory it
  yields, including the two the CI test asserts - `out/` for
  `--snapshot_to=out/snap.yaml` and `./` for `--snapshot_to=snap.yaml`. To one
  side, outside the ladder and struck through, the directory of the YAML file
  itself, with the one-line consequence: move a schema file into src/ and leave
  its CSVs where they were and the load fails although nothing in the YAML
  changed. The fourth rung needs its corner marked: a `--snapshot_to` that is
  not a directory and has no slash in it resolves to `./`, and the name given
  is dropped.
- **rests on:** All four branches and their order: shipped (sge/src/dbm_etl.rs,
  Etl::from). Two of the four asserted by name: tested
  (the_tables_and_where_their_data_goes_read_from_the_configuration, same file,
  run by cargo test under coverage.yml and e2e.yml). The help text documenting
  only two of them: shipped (sge/src/i18n/en_clc.yaml). That the YAML file's
  own directory is never one of them, and the dropped-name corner of the fourth
  branch: derived, from the same function read entire; recorded with its
  reasoning in ex/p2/07-five-rules/. The author's three-layout matrix that
  exercises three of the branches: design
  (cap/p4old/07-etl-extract-transform-load.md section 5), and two of its cells
  are contradicted by the code, so the figure must take the branches from the
  code and not from the matrix.

### Figure 2.07.3 - `img/p2-07-two-statements.svg`

- **alt:** one CSV header with a key column and one without, each becoming a
  different statement
- **caption:** <b>Figure 2.07.3.</b> The header decides, and nothing else does.
  A key column in it and each row is an upsert with a sequence set after the
  file; none, and each row is an insert guarded by a comparison on every column
  the header carries.
- **shows:** Two columns, one question above them: is any header name a
  primary-key column of the table? On the left, a header with a key: the
  upsert, with `DO UPDATE SET` and `DO NOTHING` shown as the one place the rule
  enters, the assignment list covering the non-key columns of the header only,
  and the `setval` to coalesce(max(pk), 0) hanging below the file rather than
  below a row, because it runs once after the rows and only if one loaded. On
  the right, a header with no key: the guarded insert, with the guard opened
  out so the full-row comparison is visible as the reason a row somebody edited
  is inserted beside rather than over. Along the bottom, spanning both, the
  column list with its source marked - the header, and the database's catalogue
  for which of those names is a key and which is nullable - and the sharp edge
  on the same line: a NOT NULL column with no default that the header leaves
  out is absent from the INSERT, and PostgreSQL refuses the statement.
- **rests on:** Both statement templates and the branch between them: shipped
  (sge/src/dbm_etl.rs, insert_statement_pk, insert_statement_nopk,
  hidx_pks_clmn). The exact statement text on a two-column key, the key column
  list, and the sequence statement: tested
  (the_databases_columns_shape_the_statements, same file), and reproduced
  independently by ex/p2/07-clean/'s port, fourteen cross-checks matching. The
  column list built from the header and from nothing else, and the key and
  nullability taken from the catalogue and the declaration together: shipped
  (EtlComposer::new). The sequence read from the declaration for a serial and
  from the database otherwise: shipped (add_sequence, build_sequence). That the
  keyless path is what leaves key generation to PostgreSQL, worked: tested end
  to end for one file (sge/tests/integration-test4.rs with test_scen/case2,
  whose second CSV has no key column), and shipped in sge/examples/s1etl. The
  NOT NULL hazard: derived - the article states it and the code read agrees,
  and no test covers it.

### Figure 2.07.4 - `img/p2-07-null-ladder.svg`

- **alt:** three escape rungs with the extract direction going up and the load
  direction coming down
- **caption:** <b>Figure 2.07.4.</b> The ambiguity is real in one place only -
  a nullable text column - and the answer is a ladder climbed in both
  directions. The empty field beside it takes two different meanings, decided
  by the column's type.
- **shows:** A ladder of three rungs in the middle - the word NULL, a backslash
  and the word, two backslashes and the word - with arrows up the left side for
  extract and down the right for load, so the mirror is visible as a mirror.
  Above the top rung, the missing one: a value already two backslashes deep
  goes up unchanged and comes down one shorter, drawn as the arrow that does
  not return to where it started. To the left of the ladder, outside it, the
  empty field with its two destinations - the empty string in a nullable text
  column, SQL NULL in any other nullable column - and to the right, the NOT
  NULL text column where no rung applies at all and the bare word is the word.
  One small panel underneath for the types the quoting test gets wrong: a date
  and a timestamptz as the extract writes them, appended with no quotes, drawn
  as values leaving a snapshot correct and arriving at a statement broken.
- **rests on:** What a snapshot writes for eleven column types, nullable and
  not, including the escaped text NULL and the empty fields: tested verbatim
  against a live PostgreSQL (sge/tests/integration-test6.rs, snapshot_types,
  run by cargo test under coverage.yml and e2e.yml). The three constants and
  both directions: shipped (sge/src/dbm_etl.rs, NULL/NULL1/NULL2, unesc_null,
  as_string). The substring type test that decides quoting, and the four
  branches a field takes into a statement: shipped (is_str_escapable, build,
  escp_append). Two of the spellings surviving a real two-version migration:
  tested (the case2 fixtures ex/p2/07-load-end-to-end/ quotes). That a date and
  a timestamptz go in bare and break, and that the ladder's missing rung loses
  a backslash: derived, read in ex/p2/07-null-spellings/ with the lines cited;
  the function that would have decided quoting from the PostgreSQL type exists,
  is tested and is called by nothing (is_quoted,
  numbers_are_written_bare_and_the_rest_quoted), and the project's own `# todo
  add extended CSV format` marks the spot.

### Figure 2.07.5 - `img/p2-07-clean-is-subtraction.svg`

- **alt:** a table's rows with the file's keys kept and everything else shaded
  for deletion
- **caption:** <b>Figure 2.07.5.</b> The one generated statement that deletes
  rows does not compute what to remove: it computes what the file keeps and
  removes the complement. The row an operator added by hand is never named
  anywhere in the generated SQL.
- **shows:** A table of rows on the left and the data file on the right, with
  the file's keys drawn as a set over the table: the rows inside it kept,
  everything outside it shaded, and the hand-added row sitting in the shaded
  part with a note that it appears in no statement the loader writes - only in
  the complement of a NOT IN list. Beside it, small, the second fate a hand
  edit can meet: a row whose key the file does carry, with the file's value
  written over it by DO UPDATE SET, so the two outcomes of one run are visible
  together. Then a second panel for the same file's keyless table: no key list
  to accumulate, so no DELETE at all and a warning instead, and the warning
  drawn inside the row loop rather than beside the table, because it is logged
  once per row. The two bracketings must be shown as they are generated - a
  single-column key bare, a composite key parenthesised on both sides - since
  that is the only visible difference in the statement text.
- **rests on:** The DELETE template, its conditional bracketing, and the key
  list accumulated row by row as the file is read: shipped (sge/src/dbm_etl.rs,
  the clean branch of EtlComposer::deploy with values_inpk). The key list on a
  two-column key, asserted with the comment "the keys a clean keeps": tested
  (the_databases_columns_shape_the_statements). What a dry run's plan counts
  for the delete, including the uncounted case where the database did not
  answer: tested (sge/src/dbm_digest.rs, a_data_files_rows_are_counted_by_key).
  No DELETE and etl.clean_no_pk where the header carries no key: shipped (same
  deploy loop, sge/locales/etl.yml for the message). The author's own warning
  that this is the only command in the tool generating SQL that can delete
  data: design (cap/p4old/07-etl-extract-transform-load.md section 3). What is
  NOT sourced and must not be drawn: a row count. No test in either repository
  runs clean or force against a database, and ex/p2/07-clean/ says so; the
  figure shows a set difference, not an outcome measured anywhere. The caption
  must also not repeat the chapter's current claim that an empty
  --snapshot_data gives every table the rule - see notes.

## 2.08

### Figure 2.08.1 - `img/p2-08-read-versus-kept.svg`

- **alt:** the catalog passes, what one model holds, and the fields the
  snapshot writes out empty
- **caption:** <b>Figure 2.08.1.</b> One catalog read behind four outputs, and
  the drop between what it holds and what a snapshot keeps: seven passes fill
  one model, four outputs come out of it, and five of the model's fields are
  written out empty.
- **shows:** Three bands left to right. Left: the seven catalog passes as
  labelled arrows - columns with comments (information_schema.columns joined on
  relkind IN ('r','v','m','p')), the primary key (pg_constraint contype='p'),
  the indexes (pg_index, primary-key indexes skipped), the foreign keys
  (information_schema.table_constraints), the triggers (pg_trigger NOT
  tgisinternal), the privileges (information_schema.table_privileges), and the
  row-access registry where labac.tables exists. Middle: one box, PgTable,
  holding all of it at once. Right: the four outputs that come out of the one
  model - the diff a deploy applies, the document plan reasons over, the file
  snapshot writes, the input sge diff takes - with the snapshot branch alone
  drawn through a filter that strikes out five field names (triggers, grant,
  sql, constraint, label_admin) and two column fields (partition_by,
  encrypted). Underneath, a thin band of what no pass fetches at all:
  sequences, functions, CHECK constraints, table-level unique constraints,
  policies as objects, an index's expression and WHERE. The drawing is worth
  having only if the eye can see that the triggers and privileges passes run
  and their results are then thrown away - that is the one thing no document in
  either repository states.
- **rests on:** schema_guard/src/loader.rs load_info_schema and its seven
  passes with their exact queries - shipped. sge/src/dbm_log.rs load_schema_of,
  the five emptied fields and the two unset ones, and
  load_schema/load_schema_of/load as the one reader behind the four outputs -
  shipped. The never-read list from the same two files plus
  sge/release-notes/2.6.0.md 'Not judged by diff' - shipped. The asymmetry
  itself is tested: sge/examples/sql-and-yaml/test_result.sql line 148 holds
  CREATE TRIGGER and test_result.yaml holds no trigger key, both diffed by that
  directory's test.sh in one CI run (sge/e2e/run.sh E1,
  .github/workflows/e2e.yml).

### Figure 2.08.2 - `img/p2-08-one-index-per-column.svg`

- **alt:** three indexes over one column and the single one a snapshot keeps
- **caption:** <b>Figure 2.08.2.</b> A column carries one index, the strictest
  it is in - unique first, then the fewest columns, then by name - so two of
  these three are not in the file at all, and what the file does not hold sge
  diff cannot judge.
- **shows:** One table's columns down the left: id, code, region, tag, state,
  touched_at. The indexes over them drawn as spans: a primary key on id, a
  non-unique everything_region_ix on region, a composite unique
  everything_code_region_uq over code and region, a single-column unique
  everything_region_uq on region, a unique constraint's backing index on tag, a
  partial index on state, a hash index on touched_at. Then the sort, shown as
  the three keys in order, and the surviving index written beside each column:
  id gets none (its primaryKey carries it), code gets the composite, region
  gets the single-column unique, tag gets the name PostgreSQL chose, state gets
  a plain index with its WHERE gone, touched_at gets using: hash. The two
  indexes that vanish must be visibly greyed, and the composite's name must
  appear on only one of its two columns - that half-missing name is the point
  of the drawing.
- **rests on:** sge/src/dbm_log.rs column_index: the sort is is_unique
  descending, then columns.len() ascending, then index_name, and what travels
  is unique, a non-btree using, DESC, a non-default nulls and a collation that
  is not the column's own - shipped, with its own doc comment.
  schema_guard/src/loader.rs load_info_idx skipping indisprimary indexes and
  joining information_schema.tables - shipped. Tested for four of the cases by
  sge/src/dbm_rollout_test.rs two_migrations_snapshotted_and_compared: column a
  and column b both carry t_ab_ix, email carries unique: true, and id carries
  no index. The partial, expression and hash cases are derived from the same
  two files and are what ex/p2/08-what-a-snapshot-keeps/ exists to settle.

### Figure 2.08.3 - `img/p2-08-info-against-snapshot.svg`

- **alt:** two instruments reading two different places about one database
- **caption:** <b>Figure 2.08.3.</b> info answers from sge's history and a
  snapshot answers from the catalog, so the two can disagree - and only
  comparing them shows a database somebody changed by hand.
- **shows:** One database drawn twice over as two stores: its history table on
  one side, its catalog on the other. Two instruments above: sge info, with its
  arrow going to the history on the LOG connection - and the target connection
  opened and unread, which has to be drawn or the figure says nothing new - and
  sge snapshot, with its arrow going to the catalog inside one transaction.
  Below, the same pair after a hand-made ALTER: the version info prints has not
  moved and the shape the snapshot prints has. To the right, greyed, the
  author's alternative: every environment's run pointed at one log database,
  one ledger keyed by target, with a web application over it - labelled design,
  because no such application exists in any repository. Worth drawing only if
  the unread target connection and the unmoved version appear together: that
  pairing is the chapter's finding.
- **rests on:** sge/src/lib.rs load(dump=false) resolving to
  StatementLog::load_formatted against the log client while also opening the
  target - shipped; sge/src/dbm_log.rs for what info prints per --db_target and
  --db_catalog and the JSON form under --snapshot_format=json - shipped; the
  --info_format option its own help points at and the tool does not define -
  shipped, and listed in the chapter as unsettled. The snapshot side:
  LoadResult::load inside one transaction with its source: line - shipped. The
  one-ledger alternative: cap/p4old/05-microservices-devops-and-monitoring.md -
  design, a position with no measurement, and the ledger mechanism itself
  shipped and chapter 03's.

### Figure 2.08.4 - `img/p2-08-verdict-both-ways.svg`

- **alt:** the same schema change read in both directions, with opposite
  verdicts
- **caption:** <b>Figure 2.08.4.</b> The backward-compatibility verdict has a
  direction: the same pair of snapshots read the other way round is the
  opposite answer, and what the snapshot does not hold is not judged at all.
- **shows:** Two snapshot files side by side with an arrow each way between
  them. Along the forward arrow the changes the rules refuse, each as the line
  sge prints: a column dropped (a rename is a drop and an add), a type
  narrowed, NOT NULL set, a column added NOT NULL without a default, a primary
  key changed, a foreign key added on a column there before, a unique index
  added on columns there before. Along the return arrow the mirror of each, all
  compatible: a column added nullable or with a default, a type widened, NOT
  NULL dropped, a default changed, a foreign key or an index dropped, an index
  made not unique, a schema or table or index added. Beneath both arrows a band
  labelled not judged, holding CHECK constraints, functions, a view's query,
  triggers, an index's expression and WHERE - so that compatible: true is read
  as compatible as far as the file goes. The drawing earns its place only if
  the mirror pairs line up across the two arrows; a single list of rules is the
  release note's table and needs no picture.
- **rests on:** sge/src/dbm_rollout.rs module doc comment and judge_table for
  the rules, with sge/locales/rollout.yml for the printed lines - shipped.
  Tested: each_incompatible_change_is_a_line asserts nine of those lines
  verbatim and a count of ten;
  the_same_schema_is_no_change_and_a_unique_index_made_or_moved_is asserts the
  return direction (made not unique is compatible, a foreign key and a NOT NULL
  and a default dropped are compatible); a_type_widens_or_not asserts 34 type
  pairs; a_compatible_change_and_its_added_columns asserts the added list. The
  not-judged band is published in sge/release-notes/2.6.0.md under 'Not judged
  by diff' - shipped.

### Figure 2.08.5 - `img/p2-08-data-file-twice.svg`

- **alt:** a snapshot's CSV name, and the directory that ends up in the path
  twice
- **caption:** <b>Figure 2.08.5.</b> The contract says a data file is a
  relative name resolved against the data directory; the code writes the
  directory into the name and the next migration prepends it again, which is
  harmless only while that directory is the default.
- **shows:** Two lanes. Upper lane, as stated: --snapshot_to=out/ writes
  out/D1__app_t.csv and records the bare name D1__app_t.csv, and the load opens
  out/D1__app_t.csv. Lower lane, as shipped: the same snapshot records
  out/D1__app_t.csv and the load opens out/out/D1__app_t.csv, ending in
  SGE-E412 - with the duplicated segment marked. Beside the lower lane, the
  committed string that proves it is the shipped spelling: data_file:
  ./tests/test_scen/case2/D2__test_schema_test_ref_table.csv, and beside the
  upper lane the hand-written data_file: D1__test.csv from the same directory.
  A third, narrow lane for the default: ./ plus ./D1__app_t.csv normalising to
  one file, which is the only reason nobody has hit this. The figure is worth
  having only if the doubled directory segment and the two committed strings
  from one directory are both legible; without the fixture it is a diagram of
  an assertion.
- **rests on:** sge/src/dbm_etl.rs: Etl::from's four directory branches,
  Etl::dump_to returning the directory in the name, find_set/find_sets
  assigning that whole path into t.data_file, and Etl::deploy_all's let file =
  format!("{}{}", self.dir, data_file) with the File::open that fails the pass
  - all shipped. The contract is stated three times: sge/src/i18n/en_clc.yaml
  --etl help and sge/man/en.h2m section 12, both shipped, and
  cap/p4old/07-etl-extract-transform-load.md sections 1 and 2, design. The
  committed pair is tested: sge/tests/integration-test4.rs writes
  tests/test_scen/case2/dump.yaml with
  --snapshot_to=./tests/test_scen/case2/dump.yaml --snapshot_version=2 and
  diffs it against test.result.dump.yaml, while S1_2__schema.yaml beside it
  carries the bare names. The five pairs are simulated, by paths.py in
  ex/p2/08-snapshot-data-round-trip/, which reproduces those two committed
  strings.

## 2.09

### Figure 2.09.1 - `img/p2-09-three-sources.svg`

- **alt:** three source keys funnelling into one, above a line below which
  everything reads a directory on disk
- **caption:** Figure 2.09.1. Three source keys, one precedence, and the line
  below which provenance stops being visible: a zip is unpacked and a
  repository is materialised into a cache, and then the loader's file list, the
  filters, the version parsing, the checksums, the history rows, the directory
  psql is handed and the plan all read a directory on disk.
- **shows:** Left to right, or top to bottom: the three keys `source_zip`,
  `source_git`, `source_dir` as three inlets, with the fixed first-found-wins
  order marked on them and a short note on each saying what makes it the same
  everywhere (its md5 checked by the receiver, the commit the origin resolved,
  its md5). The three converge on one box, `source_dir` as the run sees it.
  Below that box a heavy horizontal rule, and under the rule the seven
  downstream consumers named in the chapter, each as a plain label, with no
  arrow crossing back up through the rule. Off to one side, the single
  asymmetry: a small badge on the zip-beside-git path reading SGE-E601 on one
  node and `Source::Zip` in a cluster.
- **rests on:** The precedence table and `source_of`'s four answers - shipped
  (`yt-cluster/sge_worker.md` section 3, `sge_worker.rs`), tested by
  `a_rolls_source_is_zip_then_git_then_a_folder` in the nightly. The
  substitution and the line below it - shipped, both module headers plus
  `point` and `materialize`, tested by
  `source_dir_is_pointed_into_the_checkout` and
  `a_zip_is_unpacked_for_the_run_and_removed_after` in sge's per-push workflow.
  SGE-E601 - tested, `zip_and_git_together_are_refused`; the cluster's opposite
  outcome - shipped, `sge_zip_ready` emptying `source_git`.

### Figure 2.09.2 - `img/p2-09-branch-moves.svg`

- **alt:** a time axis with six node bars all pinned to the first commit while
  the branch moves on
- **caption:** Figure 2.09.3. A branch moving while a roll runs, and why it
  changes nothing: the origin resolves the ref to a whole commit before the
  first node starts, every node deploys that commit, and the second commit - a
  script the next node would otherwise have been due to take - is on no node's
  row.
- **shows:** A horizontal time axis. At the far left, before the first node bar
  begins, a single marker: the origin resolving `source_git_ref` to a
  40-hex-digit commit. Then six node bars in turn, each labelled with that same
  commit. Above the bars, a branch line: the first commit, then a second commit
  landing partway along - after the first node has finished and before the last
  has started - with its script `V40_1__g.sql` drawn attached to it. Two
  verdicts at the right edge: the first commit's column present on every node,
  the second commit's column present on none. Nothing in the drawing should
  suggest a per-node resolve: the only resolve arrow is the one before the
  first bar.
- **rests on:** `sge_source_tag`'s git arm calling `resolve_git` before the
  roll starts, with its own doc comment - shipped (`sge_worker.rs`,
  `sge/src/dbm_yt.rs`); `sge_row_tag` for a CI's commit checked at the same
  point. The whole commit on the row - tested,
  `a_row_names_a_whole_commit_of_git` in the nightly. The timing of the move
  and both verdicts - tested, W13, W13b and W13c in
  `yt-cluster-lite/tests/topology/38_sge_worker.sh`, which waits for the origin's
  `yt:done`, commits, re-ships the repository to every node, and only then
  waits for the rest. A node finding a commit on a non-default branch - tested,
  `a_commit_of_another_branch_is_found`.

### Figure 2.09.3 - `img/p2-09-origin-fanout.svg`

- **alt:** six nodes, the origin's archive copied outward, each copy becoming a
  sender
- **caption:** Figure 2.09.2. The transfer: the archive's tag exists before any
  node has the bytes, every other node is told to fetch at once rather than at
  its turn, and each copy becomes one more node that can send. The copy lands
  under the daemon's own directory; nothing is ever written at the path the
  operator named.
- **shows:** Six node circles. The origin holds the archive, drawn as a small
  block labelled with its tag `zip:<name>@<md5, 12 hex digits>`. Arrows
  outward, with a second generation of arrows from an early receiver to a later
  one, so that the fan-out rather than a star is what the eye sees. On each
  receiving node two paths side by side: `<fs_dir>/sge-zip/<md5>/<name>` at
  mode 0700, drawn as where the bytes land, and the operator's `source_zip`
  path, drawn empty and struck through. Two annotations only, both honest
  limits rather than performance: the 1 MiB chunk on one arrow, and 30 s twice
  - a sender gone silent that long is dropped and the next asked, and nothing
  sent for that long fails the node's row and halts the roll. A caption-level
  note that no figure for the transfer's cost appears because no document
  measures it.
- **rests on:** The whole of the transfer paragraph - shipped
  (`yt-cluster/sge_worker.md` section 3; `sge_zip_ready`, `sge_zip_fetch`,
  `zip_mkdir`, and the constants `ZIP_CHUNK` = 1 MiB and `ZIP_STALL` = 30 s in
  `sge_worker.rs`). The struck-through operator path - tested, W11e. The second
  generation of arrows - tested, W11i and W11j: the origin killed mid-roll
  while holding the archive, the remaining nodes completing from a copy, and
  W11k asserting those nodes report the same three values. The absence of any
  timing or throughput number is stated in the chapter and must stay absent
  from the drawing.

### Figure 2.09.4 - `img/p2-09-three-columns.svg`

- **alt:** one history row with three columns picked out, beside a script row
  whose checksum is a different length
- **caption:** Figure 2.09.4. The row is the record. A roll row carries the
  archive's tag, its whole md5 and its byte count; a script row beside it
  carries the base64 of that script's own md5. Both columns are called a
  checksum, they are never compared with each other, and the one an operator
  compares across nodes is the thirty-two hex digits.
- **shows:** Two rows of the same table, drawn as rows. The upper one is a
  node's roll row, with `script_tag`, `checksum` and `size` picked out and the
  rest greyed: the tag as `zip:<name>@<12 hex>` with a bracket showing that its
  twelve digits are the first twelve of the thirty-two in `checksum`, and
  `size` labelled as the bytes that node received. A small arrow into those two
  cells labelled with the single statement that fills them, `update <hist> set
  checksum = $1, size = $2 where id = $3`, marked as happening after that
  node's run. The lower row is a script row, with its `checksum` drawn visibly
  shorter - twenty-four base64 characters - and a note that its `size` is the
  script file's length. Round the whole thing, six node outlines each holding
  its own copy of the upper row, with the read drawn as the same query asked
  six times rather than one query asked once.
- **rests on:** The three columns and the sentence under them - shipped
  (`yt-cluster/sge_worker.md` section 3). The one `update` and its doc comment,
  and the path it measures being the node's own copy - shipped,
  `sge_note_archive` and `sge_zip_ready` in `sge_worker.rs`. The script row's
  base64 encoding and its `size` being the file's length - shipped, `hash_md5`
  and `StatementLog::instance` in `sge/src/dbm_log.rs`; the table's columns -
  shipped, `sge/src/hl_table.yaml`. The six-times read rather than one -
  shipped, section 7's "Each node's `sge_history` holds that node's part only"
  and `yt_sge_rows()` reading the table on the node it runs on. The three
  values agreeing across nodes - tested, W11d, W11h, W11k, and in tag-only form
  W12d and W13c.

### Figure 2.09.5 - `img/p2-09-signed-and-fetched.svg`

- **alt:** the tool's own signatures on one side, the scripts it applies
  unsigned on the other
- **caption:** Figure 2.09.5. What the signatures in the material actually
  cover. The apt repository's key, the .sha256 beside the static tarball and
  the detached .sig authenticate the tool; the scripts the tool applies are
  signed by nothing. The content-addressed archive store that would sign them,
  and the object-store source that would fetch them, are specified and not
  built.
- **shows:** Two halves with a clear gap between them. On the left, the
  distribution: the sge package and tarball with three seals drawn on them -
  apt key, `.sha256`, detached `.sig` - and a label saying these authenticate
  the tool. On the right, the thing this chapter is about: a script archive
  with its md5 tag, drawn with no seal at all, and one line of text saying an
  md5 is a tag against accident and corruption rather than a trust boundary.
  Below the right half, greyed out and clearly marked as not built: the
  content-addressed store - an ordered manifest of versions with their
  checksums, blobs addressed by those checksums, the archive identified by its
  manifest's digest - and, beside it, an object-store source drawn as nothing
  more than a fetch in front of the existing zip path. A short note that the
  components a signature would need, node keys and zone signatures, already
  exist, which is why this is a design rather than new work.
- **rests on:** The distribution's three signatures - shipped, `sge/README.md`
  *Packages*. Nothing signing a script archive, and md5 as a tag rather than a
  trust boundary - asserted in the chapter, and supported by the absence of any
  signing path in `dbm_zip.rs` or `sge_worker.rs`. The object-store source -
  design, `sge/README.md` *Next: blob and S3 storage* and the `dbm_zip.rs`
  module header, both ending "Nothing of that is built yet", plus
  `yt-cluster/sge_worker.md` section 10's not-built list. The content-addressed
  store and the gap list recording archives as unsigned - design,
  `yt-cluster/rdbm.md`, whose first line reads "Analysis only - nothing here is
  implemented"; node keys and zone signatures already present - the same file,
  with `yt-cluster/secrets.md` for the node key's mode. Nothing in this figure
  may be drawn as shipped.

## 2.10

### Figure 2.10.1 - `img/p2-10-two-halves.svg`

- **alt:** one dry run, two artifacts: generated SQL and file names in one, the
  script read in the other
- **caption:** One dry run, two artifacts. The SQL file holds the declarative
  half's generated statements, a data file's statements and, for every
  versioned script, one include line; the Markdown holds a reading of that same
  script. Two consecutive statements of one function decide it.
- **shows:** A single `plan` box fanning into two artifact panels. Left panel,
  the `--dry_run_to` file: three kinds of line, visibly distinguished - CREATE
  TABLE / ALTER TABLE from the YAML, INSERT plus setval from the CSV, and one
  `\i [./sql]V1_1__a.sql ` line per V, R or P script, with the trailing space
  before the newline marked. Right panel, the Markdown page: the same V script
  appearing as `ddl alter: add note | dml insert 3 + 2 statements`. Between the
  two, the pair of calls from `dry_write` drawn in order -
  `dbm_digest::script(...)` going right, `dry_store(\i ...)` going left - so
  the reader sees one function feeding a reading to one artifact and a file
  name to the other. A small inset: the file opened with append, so a second
  run doubles it.
- **rests on:** The include line's format string and the `dbm_digest::script`
  call beside it in sge/src/dbm_log.rs `dry_write` (shipped), with its exact
  text asserted by `a_dry_run_deploy_writes_the_script_it_would_run` (tested);
  `.append(true).create(true)` in `dry_store` (shipped), asserted by
  `a_dry_run_appends_what_it_would_run` (tested); the two `Box<DryRun<'_>>`
  callbacks in sge/src/lib.rs passed only when `is_dry_run()` (shipped);
  `EtlComposer::execute`'s `dry_store` per generated statement in
  sge/src/dbm_etl.rs (shipped). The chapter's own two-halves formulation is a
  simplification of three kinds of line (derived).

### Figure 2.10.2 - `img/p2-10-one-question.svg`

- **alt:** one question's own read-only transaction, and the three things that
  cannot escape it
- **caption:** Every step a plan takes becomes one question in a transaction of
  its own: read only, two LOCAL timeouts, then a rollback. A write it attempts,
  a setting it changes and a lock it takes all end there, and a question that
  is refused is simply unanswered.
- **shows:** A single horizontal transaction band, labelled with the literal
  `BEGIN READ ONLY; SET LOCAL lock_timeout = '10s'; SET LOCAL statement_timeout
  = '60s'`, one question inside it, and `ROLLBACK` closing it. Three arrows try
  to leave the band and are stopped at its edge, each labelled with its real
  case: a WHERE calling
  `set_config('default_transaction_read_only','off',false)`, a WHERE calling
  `nextval()`, and the row lock a count takes. Below the band, the two outcomes
  side by side: answered, so the page says `update 1`; refused, so the page
  says `update 1 statement`. A third outcome off to the side: a table the plan
  itself creates, nothing to count, `update 1 statement, truncate 1 statement`.
  The two timeouts tagged "limits, not timings".
- **rests on:** The `one()` function entire in sge/src/dbm_digest.rs, including
  the `.ok()` that drops an unanswered question and the unconditional ROLLBACK
  (shipped); the four assertions of `a_question_holds_no_lock` - the plain
  count answered, the nextval one absent, no lock on the table, the sequence
  not advanced, the session still read-write (tested); the three UPDATE
  outcomes asserted on the page by `plan_asks_the_database`, together with its
  row, column and sequence checks afterwards (tested); `digest.counts` in
  sge/locales/digest.yml for the wording of the uncounted case (shipped). That
  no source gives a plan's duration or a locked-out question's frequency is the
  chapter's own To-verify (asserted, as an absence).

### Figure 2.10.3 - `img/p2-10-plan-page-anatomy.svg`

- **alt:** a plan page with every line labelled by the locale key it comes
  from, and one empty space marked
- **caption:** The page a reviewer learns once, annotated. Every line comes
  from one of nine places and from nothing else, and the tenth callout is
  empty: no line records whether a change is backward compatible, and there is
  no field where one could be.
- **shows:** A rendered plan page in the centre - title, summary, caveat line,
  two ticket headings in numeric order, a No ticket group last, two table
  bullets with their script lines, an `other` bucket with an unread count and a
  `not read:` line - with leader lines to the right naming the source of each:
  `digest.title`, `digest.summary`, `digest.counts`, the tickets from the
  scripts' comments, `digest.no_ticket`, the change keys, `label()` and
  `describe()`, `digest.other`, `digest.not_parsed`, `digest.not_read`. One
  script line blown up to show its two halves and the three parts of its DML -
  `insert 3 + 2 statements` split into a count and a statement count. One
  callout pointing at blank space, labelled: no verdict, in neither the code
  nor the strings. A footnote band: the same structure in six languages, only
  the words changing.
- **rests on:** `render`, `group`, `label`, `describe`, `esc`, `code` and
  `ticket_key` in sge/src/dbm_digest.rs (shipped); the whole expected page
  asserted by `the_digest_is_grouped_by_ticket_then_table`, the five label
  cases by `a_source_is_its_file`, the describe strings by
  `conditions_hold_and_rows_are_counted` and `a_truncate_is_its_tables_rows`
  (tested); the seven keys in sge/locales/digest.yml, each in six languages
  (shipped); that neither file contains "compatible" or "verdict" (shipped,
  both grep to 0). That marks on the digest are intended is
  yt-cluster/sge_worker.md section 12, Later (design). The whole page as drawn
  is this book's rendering of those assertions, since no full plan page from a
  real schema exists in any source (derived).

### Figure 2.10.4 - `img/p2-10-double-check-blind-spot.svg`

- **alt:** the pipeline's timeline with the gap between approval and migration
  marked, and what crosses it unseen
- **caption:** The pipeline's whole safety mechanism is a cmp of two dry runs.
  It stops a changed declaration and a database the declaration covers; a
  versioned script edited under the same name and version crosses the gap
  unseen, and checksum guards only a script that has already run.
- **shows:** A left-to-right timeline: plan, the artifact kept, approval in an
  environment with required reviewers and no secrets, the gap, a second plan,
  `cmp -s`, migrate. The gap drawn as a real interval with five labelled things
  entering it, each ending at the cmp gate as caught or passed: a second script
  added (caught), the YAML edited (caught), the declared table created by hand
  (caught), the V script's body swapped (passed), a table no declaration
  mentions (passed). Beneath the two that pass, the reason once: the compared
  file holds the script's name. A second small band for `checksum`, shaded to
  cover only versions already in the history, visibly not overlapping the
  versions a plan contains. A margin note on the gate's error text, "the
  database changed since the plan", flagged as claiming more than the
  comparison can detect.
- **rests on:** The sample workflow in sge/README.md, GitHub Actions, for the
  five steps, the two environments, the kept artifact, the `changes=yes`
  condition and the `cmp -s` with its error message (shipped, as documentation,
  not a workflow that runs in sge's own CI); the include line (shipped and
  tested) for why an edited body passes; the four-line `checksum` branch in
  `deploy()` (shipped) with its three outcomes asserted by
  `a_changed_version_script_is_refused_only_with_checksum_on` (tested); the six
  cmp verdicts computed and run in ex/p2/10-double-check (derived, from the
  composition rule plus a real cmp). The image pinned at dbinvent/sge:2.3.0
  against a crate at 2.6.0 (shipped, both). The rejected alternative, a roll
  naming plan:<id> with a per-node double check, is yt-cluster/sge_worker.md
  section 12, Decided row 1 (design).

### Figure 2.10.5 - `img/p2-10-cluster-md5.svg`

- **alt:** what a node's plan is compared on, three exclusions, and the two
  definitions that failed first
- **caption:** Comparing plans between nodes needs a definition of same, and
  this one was got wrong twice. The md5 is the statements plus what each script
  does to that node's schema and what could not be read; the row counts, the
  title and the folder are left out, and the text each node keeps has all of
  it.
- **shows:** Three nested regions for one node's answer: the text kept on the
  node (outermost), the digest within it, and the md5's inputs innermost. Three
  items drawn outside the innermost region with their reasons - the DML row
  counts, because under writes no two nodes count the same and a count of zero
  drops its line; the title, which names a host; the folder a script was read
  from. Beside it, the two rejected definitions as two small failure panels:
  statements alone, where a node on which a versioned script does something
  else reads as the same (with the include line as the cause); statements plus
  the whole digest, where differing counts raise a false alarm on any table
  under writes. On the right, what a reviewer gets: one group per distinct md5
  with its nodes, a texts count greater than one shown explicitly, and a diff
  -u against the reference.
- **rests on:** yt-cluster/sge_worker.md section 7, the plan bullet, for what
  is compared and the three exclusions, and for the groups view's columns
  including `texts` (shipped); section 12, Design point 3, for the two earlier
  bases with their review dates of 2026-11-07 (shipped, as decision history),
  and Design point 4 for a differing plan approved as it is; the suite's
  assertions W24 (a table with a different row count on every node still makes
  one plan), W24b and W24c (every node's text distinct, one group of all
  nodes), W24d (a node whose database makes the script do otherwise is named)
  and W20 (a table on one node alone) in
  yt-cluster-lite/tests/topology/38_sge_worker.sh (tested). The include line that
  broke the first definition is sge/src/dbm_log.rs `dry_write` (shipped and
  tested). No body of a cluster check is recorded in any source, so the texts
  in the drawing must be schematic (asserted, as an absence).

## 2.11

### Figure 2.11.1 - `img/p2-11-five-rules.svg`

- **alt:** the two safe lists and the five breaking shapes over one table, each
  of the five carrying the question it asks
- **caption:** The two ways to be safe and the five shapes that are neither,
  over one table: every change in the first two columns asks nothing of a
  person, and every one of the five asks a question only deployed application
  code can answer.
- **shows:** One table drawn once, with changes grouped into three bands. Band
  1, category (1): a nullable column added, a table or index or view added, a
  type widened, an optional function parameter added - and the right-hand
  gutter blank for all of them, because none asks anything. Band 2, category
  (2): the same table with a shape marked "adaptive code first, never with it",
  the arrow of deployment drawn strictly before the migration arrow. Band 3,
  the five: dropping a column still read, renaming in place, NOT NULL without a
  default, narrowing or tightening, a signature changed in place - each with
  its question printed in the gutter ("is it still read?", "which spelling?",
  "any NULL rows, any writer omitting it?", "any value too long?", "any caller
  on the old signature?"). The blank gutter against the full one is the whole
  drawing; the three bands must not be three equal stripes, since the first
  should look like the overwhelming majority.
- **rests on:** Both lists and the five shapes are shipped, in the same words,
  in yt-cluster/sge_worker.md section 6 and sge/README.md's rolled-migration
  notice. The questions in the gutter are derived from those lists and are the
  asserted human obligation of section 9 - never assume a migration is backward
  compatible, state the classification in the report. The two of the five that
  have a mechanical mirror in the generator (a narrowed type refused unless
  with_size_cut, NOT NULL never added to an existing column) are shipped,
  schema_guard/agent.md.

### Figure 2.11.2 - `img/p2-11-both-halves.svg`

- **alt:** one database against a cluster, the same incompatible change
  breaking one half and then both at once
- **caption:** The same incompatible change, twice: on a single database it
  breaks the old code and deploying the new code immediately after is the
  mitigation; on a cluster it breaks the un-migrated nodes and the migrated
  ones at the same moment, and the enumeration of deploy orders says which of
  the five that is strictly true of.
- **shows:** Two panels sharing one legend. Left, one database: schema old then
  new, code old then new, with the one broken interval shaded and an arrow
  labelled "deploy immediately after" closing it. Right, six nodes mid-roll:
  three on the new schema, three on the old, traffic arriving at all six, and
  two shaded regions at once - un-migrated nodes asked about a structure that
  no longer exists, migrated nodes whose writes name something their peers
  refuse - with no arrow able to close either. Below the right panel, a small
  three-row strip from the order enumeration: "db first", "app first",
  "together", with ticks and crosses for a rename in place and a signature
  changed in place (no order works) against a column still read (app first
  works, and that is the contract step). The strip is what keeps the figure
  honest: the symmetry is absolute for two of the five, not all five.
- **rests on:** The mixed window and the both-halves symmetry are shipped,
  sge_worker.md sections 0 and 6 and sge/README.md. The single-database
  mitigation is a design position, cap/p4old/04 and 06, written under the
  product's older name for one database. The three-row order strip is derived,
  and it is the real printed output of ex/p2/11-classify/classify.py part 2,
  which ran here - no source reduces the rule to the four pairs of schema and
  code that exist at once.

### Figure 2.11.3 - `img/p2-11-three-rolls.svg`

- **alt:** expand, deploy and contract on one timeline, with the two stops and
  the step that has no source
- **caption:** Expand and contract is three rolls and two stops: the
  declaration that adds the column, the application release that has to finish
  rather than merely start, and the versioned script that drops the old column
  - with the backfill inside the middle step marked as the one piece this
  material does not describe.
- **shows:** One horizontal timeline, three roll bands separated by two hard
  stops. Band 1, version 1.1: an S file, the generated ALTER TABLE ADD COLUMN
  beside it, and a note that writes from migrated nodes fail throughout - the
  write rule running underneath the whole band. Stop 1. Band 2, not a roll at
  all, drawn in a different weight: the application writing both columns and
  reading the new one with a fallback, the backfill drawn as an outlined box
  with no content and the words "no source" in it, and the condition that makes
  band 3 legal - the fallback no longer being taken. Stop 2, labelled with the
  sentence whoever crosses it is asserting. Band 3, version 1.3: a V file, its
  checksum recorded per node, the drop, and the schema gate holding the table
  out of comparison until the drop has rolled everywhere. A small side note
  that a rename is this figure plus a copy inside band 2, and is never a
  rename. The empty backfill box is the point of the drawing.
- **rests on:** The three steps, the contract step always being an explicit V
  script and never a YAML schema, and the schema gate holding the column out of
  comparison are shipped, sge_worker.md section 6 Expand / contract, with the
  declarative half's limits shipped in sge/README.md's deploy-by-definition
  restriction notice. That the generated statement is only the ADD COLUMN is
  shipped behaviour (absence means unchanged,
  ex/p2/04-absent-means-unchanged/). The backfill is explicitly unsourced - the
  chapter states that step 2's quiet half has no source behind it and no
  chapter of the part owns it. The sequence is tested by hand on a running
  fixture (topology/32_schema_change.sh, held out of the group run), not gated
  by a build.

### Figure 2.11.4 - `img/p2-11-write-asymmetry.svg`

- **alt:** a party of six with one new column, the write from each side, and
  the failing share climbing across the roll
- **caption:** Replication is stricter than reading: a write from a node that
  has the new column is refused by every member that lacks it, a write from a
  node that has not migrated commits and fills the DEFAULT on the ones that
  have, and the share of origins that cannot write climbs to five of six just
  before the roll ends.
- **shows:** Left, one party of six at the moment two nodes have city_id: the
  statement from a migrated origin drawn naming the column, met by a refusal at
  each member that lacks it, with the commit needing the whole party marked;
  the statement from an un-migrated origin drawn naming only shared columns,
  committing, and arriving at the migrated nodes where the column's DEFAULT
  fills. The left panel must make clear that the migrated origin's write does
  not set the column and is refused anyway. Right, a step chart over the roll:
  migrated 0 to 6 along the bottom, failing share of origins up the side,
  rising 0, 17, 33, 50, 67, 83 and dropping to 0 at the last step, with the two
  zero ends labelled as the only moments nothing fails. A dotted line at 50 per
  cent labelled as the mean across the window, and a caption-level warning that
  it is a share of origins and not a measurement of writes.
- **rests on:** The rule, the refusal texts (party short, no response from any
  nodes), the asymmetry and the DEFAULT filling are shipped, sge_worker.md
  section 6, decided 2026-10-12 strict, restated in
  yt-cluster-lite/tests/release-notes/1.18.86.md Changed. That a failed write leaves
  nothing behind and nothing fails once every node has the change is tested by
  topology/32_schema_change.sh, which is held out of the automated group run
  (owner's call, 2026-10-12) and run by hand. The step chart and the one-half
  mean are derived and are the real output of
  ex/p2/11-write-asymmetry/window.py, which ran here, under two assumptions no
  source supplies - writes spread evenly over origins, equal time per step.

### Figure 2.11.5 - `img/p2-11-four-slots.svg`

- **alt:** the author's four deploy slots against the cluster's four, with the
  missing verify slot drawn as a hole
- **caption:** Two sets of four slots, and they are not the same four: the
  author's single-database order is database, verify, application, verify,
  while the cluster's shipped order is a compatible roll, hearing the end, the
  application, and the contract step as its own roll - so the two verify slots
  have no counterpart at all.
- **shows:** Two parallel tracks of four boxes, aligned so that slot 3 - deploy
  the application - is the one box that lines up. Top track, the author's,
  marked as a design position worked on one database: change the database;
  verify the database, with its three named failures printed small (locks,
  constraints, uniqueness) and the recorded version beside them; deploy the
  application; verify the application. Bottom track, the cluster's, marked
  shipped: roll a backward-compatible change before the app; hear the end, a
  failed message stopping the release; deploy the application; the contract
  step as its own roll afterwards. The two verify boxes should be drawn with
  dashed outlines falling through to a gap in the bottom track, so the hole is
  visible rather than argued. One callout on the bottom track at the approval
  point: the classification lives here and nowhere else, because nothing on the
  plan path carries it.
- **rests on:** The cluster's four are shipped, sge_worker.md section 5 From an
  outside CI and A CI's plan, review and roll, with its sample db.yml. The
  author's four and their three benefits, and the named phase-one failures, are
  a design position from cap/p4old/06 and 04, written under the product's older
  name for one database with no cluster - nothing shows that sequence executed
  against a rolled cluster. That nothing on the plan path carries the
  compatibility verdict is a recorded gap, sge_worker.md section 12 gap 7, and
  marking the statements in the plan digest is listed as later work and is not
  built. The missing cluster definition of verify is the chapter's own
  statement that no source supplies it.

## 2.12

### Figure 2.12.1 - `img/p2-12-third-state.svg`

- **alt:** a single database's two schema states beside a cluster's three, the
  middle one serving traffic from both halves
- **caption:** **Figure 2.12.1.** A single database has one schema before a
  migration and one after it. A cluster has a third state between them, and it
  lasts as long as the roll: some nodes on the new shape, some on the old,
  application traffic served by both. The window cannot be removed, and
  shortening it does not make an incompatible change safe.
- **shows:** Two stacked panels. The upper one is a single database: two boxes,
  old shape then new shape, with one arrow of traffic into each and a thin seam
  between them marked LOCK. The lower one is a cluster of six nodes drawn three
  times - all old, three new and three old, all new - with traffic arrows
  entering both shades in the middle frame, and a bracket under that frame
  labelled with what bounds it rather than a number: at least the sum of the
  per-node runs, plus 30 s for each node that is away, no deadline above. The
  drawing must make the middle frame the widest of the three, and must carry no
  duration figure, because none is published.
- **rests on:** The mixed window and the node-3-of-6 statement: shipped,
  sge_worker.md section 0 and section 6. The roll being serial and the 30 s
  wait for a node that is away: shipped, sge_worker.md section 5; the lower
  bound drawn from them is derived, not measured. A roll having no deadline:
  shipped, section 7. That no source gives the window's length: asserted by
  this chapter and on its own to-verify list, so the bracket must be labelled
  and not scaled to a time axis.

### Figure 2.12.2 - `img/p2-12-roll-order-and-halt.svg`

- **alt:** a serial roll from an operator's row, origin first and leader last,
  halting with a known number of nodes migrated
- **caption:** **Figure 2.12.2.** A roll is a row plus one ordinary deploy per
  node: the origin first, the followers next, the leader last, one node at a
  time. The order is why a halt is recoverable - the leader is untouched, and
  the operator knows exactly how many nodes carry the new schema.
- **shows:** A left-to-right chain of five or six nodes with the operator's
  insert entering at the origin, each node's own history row beside it
  (pending, then done), and the leader at the far right. Below it, the same
  chain with a failure on the fourth node: that node's row says failed, the
  operator's row says halted, every node carries the halt, and the nodes to the
  right of the failure are drawn plainly untouched with no row at all. A
  sidebar naming the two moves the operator has, retry and abandon, and the
  fact that nothing undoes an applied version. The drawing must make the halt
  look like a stopping place rather than damage.
- **rests on:** The insert as the whole interface, the order, the serial choice
  and the leader last: shipped, sge_worker.md section 5. The order as two
  separate assertions over executed_on: tested, 38_sge_worker.sh W3c and W3d.
  The leader not reached at a halt, the halt on the operator's row, and a
  second roll refused: tested, W4b, W4e and W4c, in the nightly (run_a.sh
  PART_2). Retry and abandon, and no down migration: shipped, sge_worker.md
  section 8 and sge/README.md. No timing goes on this figure.

### Figure 2.12.3 - `img/p2-12-write-asymmetry.svg`

- **alt:** a roll's four steps against which origins commit and which are
  refused, the failures all on the migrated side
- **caption:** **Figure 2.12.3.** Backward compatible is a statement about
  reading; replication is stricter. Once a node has the new column, a write
  there names it and the members without it refuse, so the write fails - while
  a write from a node that has not migrated names only columns every member
  has, commits, and reaches the migrated nodes too.
- **shows:** A grid: the roll's steps down the side (none migrated, one, two,
  all three), the three origins across the top, each cell marked commit or
  refused, with the refusing members named in the refused cells. A column shape
  strip beside each row showing which nodes hold the new column. Two
  annotations and no third: a failed write leaves no row on any node, and
  nothing fails once every node has the change. The useful asymmetry has to be
  legible without the caption - every refusal sits above the diagonal, on the
  migrated side, and the leader's column, migrated last, is clean all the way
  down.
- **rests on:** A member never drops a column it does not have, decided
  2026-10-12 and strict: shipped, sge_worker.md section 6 and the Today section
  of sge/rollout.md. The two invariants: tested, 32_schema_change.sh S2 - but
  that script is held out of the nightly group run since 2026-10-12 and is run
  by hand, so the figure must not imply a gating check. The grid's own pattern
  is reproduced by the simulated run in ex/p2/12-mixed-window/ and is evidence
  about the argument only. No count or rate of failing writes may appear: the
  magnitude is published nowhere.

### Figure 2.12.4 - `img/p2-12-expand-contract.svg`

- **alt:** three rolls on one column with a code deploy in the middle, the
  contract step the only one that can drop
- **caption:** **Figure 2.12.4.** Expand and contract is three rolls, each
  individually safe, and only two of them are migrations. The middle one is the
  code deploy, and it comes before the change it adapts to. A rename is this,
  with a copy in the middle; it is never a rename.
- **shows:** A timeline of three bands on one table. Band 1: the new column
  added beside the old, both present, declared and nullable. Band 2: no SQL
  file at all - the application writing both, reading new with a fallback to
  old, and backfilling - drawn as code rather than as a script, with the arrow
  of deployment clearly preceding band 3. Band 3: the old column dropped by a
  versioned script, with the gate holding the table out of comparison until the
  drop has rolled to the last node. Two callouts: a declarative YAML schema
  cannot express a drop, so deleting the column from the declaration drops
  nothing; and the descriptor entry the drop leaves behind, which once made
  every member's INSERT name a dropped column and fail. A crossed-out fourth
  band showing rename-in-place breaking both halves of the cluster at once.
- **rests on:** The three steps, the contract step having to be an explicit
  versioned script, SchemaGuard YAML only adding and amending, and the gate
  holding a column until the drop has rolled: shipped, sge_worker.md section 6.
  The two safe categories and the list of what breaks, including rename in
  place: shipped, same section. The dropped-column descriptor defect and its
  fix in yt_cluster.c deb 1.18.84: shipped fix, sourced from the contract-step
  comment in 32_schema_change.sh; the three statement shapes after the drop are
  tested by that script's S8, which is held out of the nightly group run since
  2026-10-12. The backfill in band 2 must be drawn as the application's: no
  source says what a bulk data UPDATE inside a per-node migration does on a
  synced table, so nothing may be drawn that implies an answer.

## 2.13

### Figure 2.12.5 - `img/p2-12-gate-verdicts.svg`

- **alt:** five schema verdicts with only one stopping the comparison, and the
  write path running straight past all five
- **caption:** **Figure 2.12.5.** The gate's verdict has five values and only
  one of them stops anything. What a cluster loses while its nodes disagree
  about a column is the consistency check, not the data path: reconciliation
  leaves the table out of the round, and writes to it keep committing.
- **shows:** Two parallel tracks through the same table. The upper track is
  reconciliation, entering a gate that fans into five labelled outcomes -
  clear, covered, amendable, unknown, differs - with four passing through to
  the row compare and only differs stopped, and unknown explicitly annotated as
  not a block because a gate that failed closed would stop reconciliation
  cluster-wide on every leader restart. The lower track is the write path,
  drawn straight past the gate untouched. Beside the stopped branch, what the
  operator is handed: the table, the differing column and a usable ignore_col
  suggestion. A small inset listing what the snapshot does not hold - NOT NULL,
  foreign keys, unique and check constraints, indexes, triggers, functions,
  views, sequences, grants, policies - because that is where a hand-made change
  hides.
- **rests on:** The Verdict enum's five values and permits_compare being a
  single match on Differs: shipped, ytserv/src/state/schema.rs; tested,
  only_a_differs_verdict_stops_the_compare, in the nightly's unit suite. The
  gate as S0 and what it compares: shipped, schema.rs and topology-todo.md
  section 1.4. The suggestion naming the column: tested,
  a_missing_column_is_named_in_the_diff and the three fragment tests. Writes
  not refused: tested, 32_schema_change.sh S5 and S7, a script held out of the
  nightly group run since 2026-10-12. Note for the author: the chapter's prose
  says three-valued plus Unknown and leaves out Amendable, which the code and
  its test carry; the figure as planned shows five, so the sentence needs
  reconciling first.

### Figure 2.13.1 - `img/p2-13-one-row-every-node.svg`

- **alt:** one insert on a follower reaching every node, each running its own
  deploy against its own database
- **caption:** <b>Figure 2.13.1.</b> One row on any node starts it: the trigger
  wakes that node's service, its cluster worker tells the next node over gRPC,
  and each node's local worker runs an ordinary deploy against its own database
  and writes its own history row. No node reads another's rows, and no node
  holds another's credentials.
- **shows:** Three or four node boxes, each with its own database cylinder and
  its own sge_history table inside it. The operator's psql connection arrives
  at ONE node only, with the four-column insert drawn as the row it writes.
  From that row, a short arrow to the node's service labelled with the trigger
  name yt_sge_roll and, beside it, a dashed second arrow labelled 'or within 5
  s' to show the look that does not need the trigger. One node carries the
  cluster-worker badge; every node carries a local-worker badge. The gRPC
  arrows go only from the cluster worker outward, and are the only inter-node
  arrows in the drawing - there must be no arrow between any two databases, and
  no arrow from one node into another node's history table, because the absence
  is the claim. Each node's history table shows one row with target = that
  node. The request row with an empty target sits in the origin's table alone.
  A greyed-out crossed arrow between two databases labelled 'not replication of
  DDL' is worth including, since chapter 01 hands that argument forward.
- **rests on:** The insert as the whole entry point and the origin being the
  node the row was committed on: shipped, sge_worker.md section 5; tested, W3
  (the statement run on a follower). The trigger's name, form and single
  condition: shipped, ytserv/src/state/sge_worker.rs trigger_sql(); tested, the
  unit test the_trigger_wakes_for_an_operators_row_alone. The 5 s look:
  shipped, the TICK constant and its doc comment. The move over gRPC and the
  local worker creating its own yt:pending row with target naming itself:
  shipped, sections 1 and 5. No node needing another's credentials or seeing
  another's rows: shipped, section 1. Not replication of DDL: shipped, section
  1. No HTTP way in: shipped, section 10. Nothing in this figure is derived or
  design.

### Figure 2.13.2 - `img/p2-13-origin-first-leader-last.svg`

- **alt:** two timelines of executed_on timestamps with the origin earliest and
  the leader latest, and a second case where the origin is the leader
- **caption:** <b>Figure 2.13.2.</b> The order as the rows record it. Two
  assertions, not one: the origin's timestamp is at or before every other
  node's, and every node's is at or before the leader's. Below, the same rule
  when the origin is the leader - the roll starts there, and the reason for the
  ordering does not apply.
- **shows:** Two horizontal timelines, no scale and labelled as having none.
  Upper timeline: a marker per node at its executed_on, origin leftmost, two or
  three followers, leader rightmost, each marker labelled with the node and its
  row's msg reaching yt:done. Two brackets drawn above and below the markers
  rather than one: bracket A from the origin spanning rightwards, labelled 'the
  origin is at or before every other node'; bracket B spanning leftwards to the
  leader, labelled 'every node is at or before the leader'. Drawing them as two
  separate brackets is the point, because a single left-to-right arrow would
  hide that the test makes two independent comparisons. Lower timeline: the
  leader's marker leftmost, with a note that the change has been proven on no
  follower when the leader takes its DDL locks. A side note that the next node
  is chosen at each move, so a leader change mid-roll puts the new leader last
  if it has not applied yet.
- **rests on:** Origin first, followers, leader last, and the next node chosen
  at each move: shipped, sge_worker.md section 5. The two timestamp comparisons
  as two assertions: tested, W3c and W3d, which read each node's executed_on
  out of its own row. A roll written on the leader starting there: shipped,
  section 5; tested, W7b. The three cases of the deciding function, including
  origin-is-leader and origin-gone-from-the-roster: tested, the unit test
  the_order_of_a_roll. The reason - a leader taking DDL locks is the node whose
  stall costs most, and by the time it is reached the change has applied on
  every follower: shipped, section 5. The timelines carry no scale because no
  per-node duration is published anywhere, which is the chapter's own
  statement.

### Figure 2.13.3 - `img/p2-13-halt-on-every-node.svg`

- **alt:** a halt recorded in three places, with the failed node switched off
  and the halt still standing
- **caption:** <b>Figure 2.13.3.</b> A halt is a row, not a fact in one memory.
  The failed node's own row carries the reason, the request row and a row on
  every other node carry the halt, and the leader has no row for the version at
  all. Switch the failed node off and nothing moves on: that duplication is
  what the drawing is for.
- **shows:** Two panels of the same cluster, side by side. Left panel: the
  failing node highlighted, its own row reading yt:failed <reason>; the request
  row and a row on every other node reading yt:failed halted <node>: <reason>,
  with the halt's own source 'halt' marked; the leader's slot for that version
  drawn EMPTY and labelled as empty, since an empty result is the serial roll's
  value and is easy to read past. A refused second roll of another version
  shown as a row carrying its reason rather than as a row that never changes.
  Right panel: the same cluster with the failed node greyed out and crossed,
  its row unreachable, and the leader's row still reading halted and its
  version slot still empty. An arrow between the panels labelled only with what
  changed - the node went down. A small inset for the harder case: a node whose
  history table is gone, answering with a failure for 60 s, and the database's
  own words ('does not exist') arriving on the request row.
- **rests on:** The three places the halt is written and both reasons for the
  duplication: shipped, sge_worker.md section 5. The failed node's reason on
  its own row: tested, W4. The leader not reached: tested, W4b, and again after
  the node is stopped, W4f. The request row and the leader's copy saying
  halted: tested, W4e and W4g. A second roll refused while one is halted:
  tested, W4c. The halt's own row with source 'halt': shipped, section 7. The
  step function returning Halted with the leader still to do: tested, the unit
  test one_node_at_a_time_a_failure_halts. The node that cannot write its row
  answering for 60 s: shipped, section 7, and the UNRUN_SHOWN constant; tested,
  W16, with W16a asserting the row contains 'does not exist' - quote that
  substring as the assertion, never as a captured message.

### Figure 2.13.4 - `img/p2-13-serial-vs-all-at-once.svg`

- **alt:** the two modes on one unscaled axis, with what each gives up marked
- **caption:** <b>Figure 2.13.4.</b> Serial against all at once, with no scale
  because none is published. In turn, one node is locked at a time and a
  failure halts with a known prefix of the order; together, the window is
  shorter, every node holds its DDL locks at once, and a failure stops nothing
  - so the shorter window is bought with both of the reasons the serial roll
  was chosen.
- **shows:** One unscaled time axis, two rows. Upper row, in turn: per-node
  bars laid end to end, each labelled 'locked' with the rest of the cluster
  marked 'up and serving', the mixed window bracketed across the whole run, and
  a halt marked at node three with the nodes after it drawn untouched and the
  count '2 of 5 migrated' written out. Lower row, all at once: every node's bar
  starting together, all marked 'locked' simultaneously with no node serving
  that table, the mixed window bracketed as visibly shorter, and a failure on
  one node with the other bars completing anyway and the halt arriving last. A
  caption-level banner that the axis has no scale and that the test's 12 s, 8 s
  and 9 s are tolerances that tell the modes apart rather than durations. A
  small note that what is shortened is the interval during which writes fail
  once the first node has a new column, pointing at chapter 12.
- **rests on:** The mode, its setting as '*' or a table list, and a roll naming
  its table in its row's source: shipped, sge_worker.md section 5. Serial on
  purpose, with both payoffs named - every node not migrating is up and
  serving, and a failure halts with a known number of nodes migrated: shipped,
  section 5. A failure in all at once stopping nothing: shipped, section 5;
  tested, W8c and W8d, and the unit test all_at_once_a_failure_stops_nothing,
  where the halt arrives only after every other node is done. Together rather
  than in turn: tested, W8b (spread under 12 s with 6 s scripts), W9b (under 8
  s) and W9d (at least 9 s), all on the six-node fixture of topology/env.sh
  line 60 - and all three are test tolerances, which the figure must say. Every
  node taking the DDL locks together, a bad migration reaching every node, and
  the schema still being mixed only for a shorter time: shipped, section 5. The
  absence of any published duration or window length: the chapter's own
  statement; the lower bound in turn is derived, not measured.

### Figure 2.13.5 - `img/p2-13-ci-waits.svg`

- **alt:** the three-step release contract with its two waiting paths and the
  case that sends no message
- **caption:** <b>Figure 2.13.5.</b> The contract a CI is written to. Add the
  row before the app, wait - on the bridge's call or by polling the row you
  wrote - then deploy, and a failure stops the release. Delivery is at least
  once and the queue is memory only, so the rows are the record and the message
  is only the prompt.
- **shows:** Three numbered steps across the figure. Step 1: the insert, with
  'before the app' and 'backward-compatible change only' marked, and the
  contract step drawn as a separate later roll. Step 2 drawn as two parallel
  paths that rejoin: the upper path a message leaving the cluster worker for
  the etcd queue and on through the bridge to the CI, annotated 'said once at
  the sender, keyed db/version/outcome' and 'at least once between, so drop
  duplicates by that same tuple' and 'memory only, so keep a timeout of your
  own'; the lower path the CI polling the one node it wrote on, reading
  yt_info('E')'s sge row and the row's msg. A third branch marked with a
  crossed-out envelope: a refused row, or one marked done because nothing was
  left to run, puts NOTHING on the queue - which is why the lower path is not
  optional. Step 3: deploy, with the failed outcome drawn as the stop. A note
  that the worker sends the message itself because sge_history is node-local
  and an on-commit hook fires only for a synced table.
- **rests on:** The three steps in that order: shipped, sge_worker.md section
  5. The message, its shape, outcome finished or failed, and commit holding a
  whole commit or an archive's tag: shipped, section 5; the field list and the
  queue key /q/<queue>/p/<db>-<version>-<outcome>: shipped, sge_notify() in
  sge_worker.rs. Said once at the sender, keyed db/version/outcome: tested, the
  unit test
  what_a_roll_ends_in_is_said_once_and_a_finished_roll_is_told_to_every_member.
  At-least-once delivery and the memory-only queue: shipped, etcd/queue.md
  lines 73 and 85 and etcd/bridge.md line 109 - external to the cluster
  documents and cited as such. A refused row putting nothing on the queue, and
  a CI polling the row it wrote: shipped, section 5. The worker notifying
  itself because the history is local and on-commit fires only for a synced
  table: shipped, section 5. With the setting empty the outcome is logged and
  nothing more, and a failed roll is always logged: shipped, section 5. Nothing
  in the figure may carry a timeout figure: what a roll costs, and so what a
  CI's timeout should be, is published nowhere.

## 2.14

### Figure 2.14.1 - `img/p2-14-five-states-six-words.svg`

- **alt:** the six words a roll's row can say, with the five values of the sge
  row beside them
- **caption:** The six values of `msg` as the states of one row, with arrows
  for who writes each transition - the local worker, the cluster worker, or the
  operator by hand - and the five values of `yt_info('E')`'s `sge` row ranged
  beside them as the continuous reading of the same roll.
- **shows:** Two columns that must be readable as one picture. Left: the six
  msg values as nodes of a small state graph - yt:roll, yt:pending, yt:done,
  yt:failed <reason>, yt:failed halted <node>: <reason> (marked `no target`),
  yt:abandoned - with each arrow labelled by its writer, and the two
  operator-written arrows (pending back from failed, abandoned from anything)
  drawn in the accent used for a hand edit so they are visibly the only two.
  Right: the five sge values - off, idle, rolling <db> version <v>: <n> of <m>
  nodes, halted <db> version <v>: <n> node(s) failed, checking <kind> of <db>:
  <n> of <m> nodes answered - as a short vertical list with hairlines to the
  row states they co-occur with. The point the drawing must carry: the halted
  state has no target and so survives the node that caused it, and only two
  arrows in the whole graph are an operator's.
- **rests on:** The six msg values and the five sge values are shipped -
  yt-cluster/sge_worker.md section 7, the MSG_* constants and the six show(...)
  call sites in ytserv/src/state/sge_worker.rs, and ytserv/locales/en.yml line
  320 for the rolling string. The two operator arrows are shipped, section 8,
  and tested - W4d, W16c and W15b of
  yt-cluster-lite/tests/topology/38_sge_worker.sh. The `checking` value is an
  addition to the chapter's four, read off the source and flagged as such in
  ex/p2/14-node-answers/README.md. MSG_HALTED's own source comment gives the
  reason it has no target.

### Figure 2.14.2 - `img/p2-14-three-instruments.svg`

- **alt:** a plan, a snapshot and a dump as three regions over the objects a
  hand-made change can hide in
- **caption:** What each instrument reaches. A snapshot holds tables, columns,
  defaults, keys and owners; a dump adds indexes, constraints, NOT NULL,
  triggers, functions, views, sequences, grants and policies; and a plan is not
  a deeper region at all but a different question, asked of the statements a
  roll would run.
- **shows:** Not three nested rings - that is the mistake the figure has to
  prevent. Two nested regions for the snapshot and the dump over a field of
  named object kinds, with the kinds outside the snapshot's boundary labelled
  individually so a reader can count what a clean snapshot did not look at; and
  the plan drawn off to one side as a separate panel over `the statements, plus
  what each does to this node's schema, minus the row counts`, with a hairline
  showing the one overlap. Three exclusions marked on the dump's own boundary -
  a masked secret option, pg_dump's comments and session settings, and the
  \restrict key - so the outer region is visibly not the whole schema either.
- **rests on:** All shipped, yt-cluster/sge_worker.md section 7, with the
  snapshot's floor also in sge/README.md's Schema snapshot restriction notice.
  The dump's keep/drop lists are tested in
  a_dump_is_compared_without_what_each_run_makes_its_own and the plan's in
  a_plan_is_compared_without_the_rows_it_counts
  (ytserv/src/state/sge_worker_test.rs). On a cluster: W20 for the snapshot
  finding a table, W25e to W25j for the dump finding an index and a function
  body, W24d for the plan naming a node whose database makes a script behave
  differently. The 2.6.0 snapshot's indexes are built, not published
  (sge/version.md line 1) and must not be drawn inside the snapshot region.

### Figure 2.14.3 - `img/p2-14-groups-fan-in.svg`

- **alt:** seven nodes' texts grouped into two, with the reference chosen and
  two nodes in no group at all
- **caption:** What the groups view saves a reviewer, and what it quietly
  leaves out: seven nodes become two texts to read, the reference is the md5
  most of them hold, the difference between groups is the reader's own `diff
  -u` - and the nodes that gave no answer have no md5, so they appear in the
  per-node table and in no group.
- **shows:** Seven node texts on the left funnelling into the view's rows on
  the right. Five land in the reference group, one in a second group whose
  `nodes` array holds it alone, and two - one `no answer`, one `failed: <why>`
  - are drawn with their md5 struck through and a line that stops at the view's
  WHERE clause instead of entering it, with the verdict row's own `no answer:`
  clause shown as the only place they are named. One group annotated with texts
  greater than 1 to show the plan case, where several texts share an md5
  because the row counts are excluded. The diff between the two groups drawn as
  the reader's, outside the product's boundary, since nothing in the product
  does it.
- **rests on:** The view's eight columns, its group key and its WHERE md5 IS
  NOT NULL are shipped, check_view_sql in ytserv/src/state/sge_worker.rs; the
  NULL md5 for a textless node is the nullif($5, '') in sge_check_finish. The
  reference and the tie rule are shipped in check_outcome and tested in
  a_check_compares_what_nodes_answered. The view's properties are tested in
  a_dump_is_a_check_with_its_groups. On a cluster: W24b and W24c for one group
  over differing texts, W25g for two groups with the outlier alone, W25h for
  the diff -u. Seven nodes is the chapter's illustration - no test runs it
  above three - so the figure's seven must read as an example and not as a
  capture.

## 2.15

### Figure 2.14.4 - `img/p2-14-halt-outlives-its-node.svg`

- **alt:** a serial roll halting, with the halted row on every node and the
  leader never reached
- **caption:** Why a halt is a lock rather than a message: the failing node's
  row says why, the operator's row and a row on every other node say `yt:failed
  halted <node>: <reason>` with no target of their own, and the leader has no
  row at all - so taking the failed node away changes nothing.
- **shows:** Six nodes in the roll's own order, origin first and leader last,
  with the first three marked done, the fourth failed and the last two
  untouched. One row drawn per node, plus the untargeted operator row, so the
  reader can see that the halted word is written everywhere and that the
  leader's own row is empty. Then the same picture with the failed node greyed
  out and gone, and both the empty leader row and the halted rows unchanged. A
  third, smaller state for the retry: the one row set back to yt:pending, a
  15-second arrow from the leader, and every halted row closing as yt:done.
- **rests on:** Shipped - sge_worker.md sections 5, 7 and 8, and MSG_HALTED's
  source comment in ytserv/src/state/sge_worker.rs. Tested on a cluster: W4
  (the reason in the database's words), W4b (the leader not reached), W4e (the
  operator's row halted), W4c (a second roll refused), W4f and W4g (the failed
  node stopped, the halt still standing), W4d and W4h (set back, it finishes).
  The leader's side is tested as a unit in what_a_leader_takes_over, which also
  pins that a halt with its node away is not a roll to finish. The 15 seconds
  is LEAD_CHECK, a limit read off a constant and not a measurement.

### Figure 2.14.5 - `img/p2-14-two-signals.svg`

- **alt:** the continuous schema gate against the on-demand check row, on one
  timeline
- **caption:** One timeline, two instruments. The gate runs before every
  reconciliation round, judges one table against the leader's document and
  holds that table out of row comparison; a check row runs once when asked,
  compares every node and holds back nothing - and during a roll it is refused
  outright, which leaves the gate the only one of the two still speaking.
- **shows:** A horizontal timeline carrying a roll, with the gate drawn as a
  repeating tick along the whole length and the check row as three discrete
  asks. Two of the asks return a verdict; the one inside the roll is marked
  refused, with the `refused` row it still leaves on record. Below the
  timeline, three small panels for the three readings the chapter needs: both
  naming the same node (a column only one node has), the gate silent while the
  check names the node (a column the leader has wider - verdict Amendable), and
  both silent after convergence. The caption's claim about effect must be
  visible: an arrow from the gate into `row comparison, this table` and no
  arrow at all from the check into anything.
- **rests on:** The gate's scope, cache and effect are shipped,
  ytserv/src/state/schema.rs (the Verdict enum, permits_compare, VERDICT_TTL,
  DIFFERS_RECHECK, schema_report, schema_check_all) and frames.md section S0;
  tested in schema_test.rs - only_a_differs_verdict_stops_the_compare and
  the_gate_passes_what_schemaguard_would_amend_and_nothing_else - and on a
  cluster by the five assertions of 86_schema_block.sh. The check row's refusal
  while a roll runs is shipped, sge_worker.md section 7, tested by
  a_check_is_refused_when_nodes_differ_by_design and by W22 and W22a. The
  middle panel's disagreement is derived: no test joins the two signals on one
  difference, which is why ex/p2/14-gate-vs-check is Illustrative, and the
  figure must not imply it has been observed.

### Figure 2.15.1 - `img/p2-15-two-sides.svg`

- **alt:** a function's row and a node's history table facing each other with
  no edge between them
- **caption:** The declaration and the fact, written by two people: three
  columns of one rppd_function row on the left, the node's own sge_history on
  the right, and no arrow anywhere between them - the deployed version is a
  per-node fact and the requirement is a per-function one.
- **shows:** Two panels. Left: one rppd_function row with code, checksum,
  min_schema_version 1.4, schema_git_tag v1.4-r7, required_version B, error
  NULL - and the body's real dependency drawn as text inside a string inside
  the code cell, so it is visibly not a column anywhere. Right: three node
  boxes, each with its own sge_history holding V rows with a version and R rows
  with a script_tag, and a target column naming that node. The gap between the
  panels must be empty and must be labelled as empty: no join, no comparison,
  no process. A third, smaller band underneath names the three instruments that
  do not see the dependency either - a history row keeps a script file's
  checksum, a snapshot keeps tables and columns, pg_dump --schema-only does not
  see data.
- **rests on:** shipped: the three columns and their descriptions
  (rppd/rppd/rppd.yaml); shipped: rppd only keeps these columns and reads none
  of them (rppd/README.md, release-notes/0.2.19.md, rppd-pg-c/pg_setup.sql
  comment); shipped: a node writes history rows with target naming itself and
  reads only rows naming itself (sge/src/dbm_log.rs, sge/src/hl_table.yaml);
  shipped: the documented body shape assembling SQL with .format(TABLE)
  (rppd/README.md, Python samples); derived: the dependency is invisible to
  every comparison the cluster performs, from the three stated limits.

### Figure 2.15.2 - `img/p2-15-loader-columns.svg`

- **alt:** the loader's select laid out as two column groups with four names
  standing outside both
- **caption:** Why the contract has no code behind it, drawn as a column list:
  rppd's select names ten columns always and seventeen where the table has
  them, substituting a default where it does not - and min_schema_version,
  schema_git_tag, required_version and error are in neither group.
- **shows:** The SELECT_FN template as a wide strip. First block: the ten
  always-read columns, solid. Second block: the seventeen optional ones, each
  with the default it is replaced by (runtime -> 'CPython', test_level ->
  null::int, and so on), tinted differently, with the reason over them that an
  install made by the extension's CREATE-only script may lack a column and a
  select naming a missing one would load no function at all. Then, clearly
  outside both blocks and outside the row the loader builds, the four names,
  with one line each: three are the declaration, the fourth is where the design
  says a refusal's reason goes. The figure must make the absence structural
  rather than a footnote - the four names have no slot to sit in.
- **rests on:** shipped: SELECT_FN, OPTIONAL_FN_COLUMNS (17 entries with their
  defaults) and select_fn, with the doc comment giving the reason for the
  second group (rppd/rppd/src/rd_fn.rs); shipped: the RpFn struct has no field
  for the three names; shipped: rppd never selects error - the only statements
  naming it are the two UPDATEs in rd_config.rs; shipped: the extension script
  cannot express an ALTER, which is how min_schema_version and schema_git_tag
  came to be missing from its installs (rppd/rppd-pg-c/pg_setup.sql header).

### Figure 2.15.3 - `img/p2-15-two-gates.svg`

- **alt:** the same three behaviours on two adjacent columns, one performed and
  one only described
- **caption:** One column down, the same gate is built. min_schema_version's
  description states a cluster-wide read, a refusal to install and a reason in
  error; runtime performs all three, with two codes and one writer - and the
  clear scoped to rppd's own reasons is the one part of the version contract
  that already works.
- **shows:** Two columns of one table side by side, each with the same three
  rows: check before install, refuse to install, reason in error. The
  min_schema_version column has all three marked as design, with the YAML
  sentence they come from. The runtime column has all three marked shipped and
  tested, with RPPD-E175 for a runtime this build lacks and RPPD-E176 for a
  name that is no runtime, the row dropped from the node's map rather than
  loaded and disabled, and the master as the only writer, writing only when the
  value changes. Underneath, the error column alone, showing the asymmetry:
  rppd writes and clears only strings beginning RPPD-E175 or RPPD-E176, so a
  deploy's own reason survives both - and rppd never reads the column back, so
  that reason holds nothing back.
- **rests on:** design: min_schema_version's description as an enforcement
  contract (rppd/rppd/rppd.yaml); shipped: the hold-back, its two codes, the
  clear once the row loads, and the master standing aside (rppd/version.md line
  1, rppd 0.2.22; rppd/README.md Runtime section); tested:
  a_row_of_a_runtime_not_here_is_held_back_with_its_reason in
  rppd/rppd/src/rd_config_cov_test.rs (e2e workflow, real PostgreSQL) and in
  rppd/rppd/src/engine.rs (ci.yml's whole matrix); shipped: held_back_errors'
  two UPDATEs with their WHERE clauses (rppd/rppd/src/rd_config.rs); shipped:
  the two messages (rppd/locales/en.yml, engine.none and engine.unknown). The
  one gap to leave undrawn: no CI run asserts E175 against a real database.

### Figure 2.15.4 - `img/p2-15-deploy-and-stamp.svg`

- **alt:** a timeline from one UPDATE to the body running, with the failure
  recorded and acted on by nobody
- **caption:** The one check that fires on a deploy, end to end: an UPDATE of
  one column arms it, the master runs the definitions and then test(level), the
  failure goes into a log row - and the stamp is written with no reference to
  the outcome, so the next event runs the body against the same database.
- **shows:** A left-to-right timeline, five stations. 1: the documented UPDATE,
  code plus test_level 1 plus test_timestamp null, on one row of one table - no
  release, no artifact, no version number. 2: the pickup, labelled with its two
  timings - at a start, or the next whole-table reload a minute later in a YT
  Cluster, because there is no rppd_event trigger there. 3: the run, on the
  master only: the code's definitions, never the body, then test(level), with
  DB and no event, and what it leaves open rolled back. 4: the log row -
  test_level set, took_ms -1 then its time, the test's own print as output,
  RPPD-E149 and the value as error_msg - and beside it the stamp, drawn as
  happening regardless, with error still NULL. 5: the next commit, running the
  body. The arrow from station 4 to any refusal must be absent and marked
  absent; the only arrow out of the log row is one a deploy draws itself.
- **rests on:** shipped: the definitions-only run, test(level) on the master, 0
  passed and anything else failed, what the test is given and the rollback
  (rppd/README.md, Test a function); shipped: the stamp issued on
  TestBy::Deploy before the outcome is logged and with no reference to it,
  carrying `and code = $2` and `for update skip locked`
  (rppd/rppd/src/rd_test.rs); shipped: RPPD-E149 (rppd/locales/en.yml,
  py.test_code); tested: T1 to T5 of
  yt-cluster-lite/tests/topology/92e_rppd_test.sh, run in the nightly's PY_SCRIPTS
  group - and its header for the two pickup timings. The join to leave honest:
  no test asserts a stamp after a failing test, and nothing fails a test on a
  schema mismatch.

## 2.16

### Figure 2.15.5 - `img/p2-15-no-cluster-version.svg`

- **alt:** a roll in progress with five per-node versions and an empty box
  where the cluster's version would be
- **caption:** The quantity the contract needs, and the window in which it
  cannot be had: each node's history holds that node's part only, the two
  instruments that ask across nodes answer same or different rather than which
  version, and both are refused outright while a roll is open.
- **shows:** A roll mid-flight across five nodes: three at yt:done, one
  yt:pending, one not yet told, each carrying its own highest version and R tag
  (1.10, 1.9, 1.4, 2.0.0-rc.1, 1.4.2 - the five order.py uses). Beside them
  yt_info('E')'s sge row reading rolling, n of m nodes. Then the two
  instruments, each with what it returns and what it does not: a check row ends
  yt:same or yt:differs naming nodes, never a version per node; and both are
  stamped refused with the reason that the nodes differ by design in exactly
  this window. Last, an empty, dashed box labelled with what nothing computes -
  the lowest version any node has deployed - and, as a counterweight, the one
  artefact that would carry both facts on one line: sge 2.6.0's snapshot mark,
  built and not published, read into rppd_function by nothing.
- **rests on:** shipped: each node's sge_history holds that node's part only
  (sge/src/dbm_log.rs, yt-cluster/sge_worker.md section 7); shipped:
  yt_info('E')'s sge row with off, idle, rolling n of m, halted, and the check
  row's yt:same / yt:differs outcome, its 30-second no-answer rule, and its
  refusal with yt:failed while a roll runs, is halted or is left pending
  (sge_worker.md section 7); derived: the lowest version across nodes is
  computed by nothing; shipped and not published: the snapshot's mark holding
  the last V version and the R tag (sge/rollout.md, sge/README.md,
  sge/version.md line 1 = 2.6.0, 2026-12-01). The five node versions are
  order.py's own and must be labelled as the example's, not a measurement.

### Figure 2.16.1 - `img/p2-16-apply-time-fork.svg`

- **alt:** one YAML file on disk and three apply paths, only two of which enter
  the mapping
- **caption:** Figure 2.16.1. Portability is not in the file: one schema on
  disk, applied three ways. The PostgreSQL path never enters the mapping and
  nothing is noted; the other two pass through one data file each, come out
  with `source` set to the target, and carry a note for every loss. The file on
  disk is unchanged by all three.
- **shows:** One YAML rectangle at the top carrying `source: postgres.16`.
  Three arrows down. The left arrow goes straight to a PostgreSQL cylinder,
  labelled with the vendor comparison that short-circuits it and marked `0
  notes`. The middle and right arrows each pass through a small named data file
  (`postgres-mysql`, `postgres-sqlite`) and emerge as a second YAML rectangle
  whose `source` line now reads `mysql.8.0` and `sqlite.3`, each carrying a
  small stack of note lines, before reaching its engine. A dotted line back to
  the original file labelled `unchanged on disk`, and the whole mapped stage
  boxed as `in memory, before the first statement`.
- **rests on:** The same-vendor return before any rule and `source` set to the
  target in Mapping::apply - shipped, schema_guard/src/mapping.rs, and tested
  by the_same_vendor_maps_nothing (equality plus an empty note list) and by the
  first assertion of a_postgres_schema_written_as_mysqls and
  a_postgres_schema_written_as_sqlites, all of which run unattended in that
  project's CI. The six built-in pairs and the file-on-disk-untouched reading
  are shipped, yaml.md dated 2026-11-19 and the mapping.rs module header. The
  broader same-vendor claim over every sample schema is tested but behind the
  sqlite feature, which the CI matrix does not build.

### Figure 2.16.2 - `img/p2-16-four-actions.svg`

- **alt:** three rule kinds against four actions, with the fail-closed default
  marked
- **caption:** Figure 2.16.2. What a mapping file can say, and what it does.
  Three rule kinds, four actions, and two asymmetries that are the whole
  design: a type or a default is never dropped, a feature is never rewritten -
  and what no rule matches is refused for a type or a default and kept for a
  feature.
- **shows:** A 3-by-4 grid. Rows: `types`, `defaults`, `features`. Columns:
  `to:`, `keep`, `drop`, `refuse`. Cells available to each kind filled; the two
  unavailable cells (types/defaults `drop`, features `to:`) struck through with
  the error text each produces. A band under the grid for the fall-through: `no
  rule matched` resolving to `refused` for the first two rows and to `kept` for
  the third, with the literal-default exception shown as a small bypass arrow
  around the `defaults` row labelled `a number, a quoted string, true, false,
  null`. A caption strip on the left reading `first match wins` with a tiny
  ordered stack showing `varchar(80)` above bare `varchar`.
- **rests on:** The four actions, the first-match rule, the anchored
  case-insensitive regex and the fail-closed default are shipped,
  schema_guard/src/mapping.rs - action_of and value_rules reject a dropped type
  and a rewritten feature with the quoted errors, Walk::value pushes a refusal
  when nothing matched, Walk::feature returns Keep when no rule names the
  place. The literal exception is shipped (is_literal) and tested by
  every_refusal_is_listed_at_once, which also asserts that every refusal is
  collected rather than the first; a_mapping_file_says_what_it_is_wrong_in
  asserts the two rejection messages. All of these run unattended. The
  chapter's own table of the three kinds rests on the same lines.

### Figure 2.16.3 - `img/p2-16-version-ladder.svg`

- **alt:** a version ladder showing which case applies at five target versions
- **caption:** Figure 2.16.3. Why six files cover every pair of every version.
  Of a side's cases the newest at or below the server's version applies, so a
  newer server takes what an older one takes; a version below every case gets
  the vendor-wide rules, and a bare vendor name opts out of cases altogether.
- **shows:** A vertical axis of MySQL versions - `4.1`, `5.7`, `8.0`, `9.1` -
  with a fifth entry off the axis for a bare `mysql`. Two case bands drawn as
  brackets: `for: mysql.5` covering 5.7 only, `for: mysql.8` covering 8.0 and
  9.1. Each version row carries the type its column comes out as for the same
  one-column `jsonb` schema: `longtext`, `json /* 8 */`, `json /* 8 */`, and
  `json` for both 4.1 and bare. The `mysql.8` bracket annotated as deliberately
  empty in the real file, with the consequence spelled out: without it, 5.7's
  refusals would be the newest case at or below 8.0 and would reach every
  modern server.
- **rests on:** Source::is_case_of, cmp_versions and Mapping::rules_for are
  shipped, schema_guard/src/mapping.rs. The five answers are the five
  assertions of of_its_cases_the_newest_at_or_below_the_version_applies, whose
  inline mapping file and one-column schema are lifted into
  ex/p2/16-source-field/version-case/; the part-by-part comparison (8 < 8.0 <
  8.0.13 < 8.4 < 9, 19c < 23ai) is
  a_version_case_applies_to_its_version_and_every_newer_one;
  a_version_case_goes_before_the_default asserts 5.7 refusing jsonb before the
  default maps it. All three run unattended. The empty mysql.8 case and the
  reason for it are shipped, with that reason written as a comment in
  src/mappings/postgres-mysql.yaml. That sge-mysql takes the target version
  from SELECT VERSION() rather than a flag, so the ladder is chosen by the
  server, is shipped, sge/src/xdb.rs.

### Figure 2.16.4 - `img/p2-16-rebuild-vs-halt.svg`

- **alt:** the same four edits as a rebuild in one transaction on SQLite and
  one in-place statement on MySQL
- **caption:** Figure 2.16.4. One declaration, two sets of guarantees. The same
  four edits reach SQLite as a documented table rebuild inside one transaction
  and MySQL as a single in-place statement that cannot be rolled back - and the
  engine that lost more of the declaration is the one that does more work with
  it.
- **shows:** Two columns side by side, the same four edits listed once above
  them: a column widened, a column made NOT NULL, a default changed, a nullable
  column added. SQLite's column drawn as the rebuild sequence inside one
  transaction box - new table, rows copied, old dropped, renamed, indexes and
  triggers made again, foreign keys off around it and checked before the commit
  - with a small flag noting that after the mapping the widening is not even
  visible here. MySQL's column drawn as one statement arrow with `commits by
  itself` on it and no transaction box, preceded by a `plan: every refusal
  found` gate and followed by a halt marker reading `a statement that fails
  stops the run and says how many ran`. A footer strip for the narrowings:
  varchar refused on MySQL and invisible on SQLite, numeric refused on both.
- **rests on:** The rebuild sequence with its citation of SQLite's own ALTER
  TABLE documentation, and MySQL's non-transactional DDL with the
  plan-everything-first design, are shipped as the module headers of
  schema_guard/src/sqlite.rs and src/mysql.rs. The rebuild's contents are
  tested by
  what_alter_cannot_do_is_a_rebuild_that_keeps_rows_indexes_triggers_and_columns
  and its atomicity by a_rebuild_over_a_row_with_no_parent_is_refused (rolled
  back, nothing changed); the one-statement MySQL change and the narrowing
  refused with nothing run are tested by
  a_change_is_made_in_place_and_a_refusal_runs_nothing. None of those three
  runs in CI: the first two need the sqlite feature, the third needs mysql and
  a server URL. The footer's asymmetry is derived from three shipped facts -
  postgres-sqlite.yaml writing every sized character type as plain text and
  numeric(p,s) with both numbers, and analyze_type_change calling a smaller
  size a SizeReduction - and no test asserts the pair. That with_size_cut is
  unreachable from either binary is shipped, sge/src/xdb.rs and src/xdb_cli.rs.

### Figure 2.16.5 - `img/p2-16-lite-two-types.svg`

- **alt:** a lite node's local column types below and the cluster's PostgreSQL
  types kept beside them
- **caption:** Figure 2.16.5. Why the mapping had to exist. A leaf node stores
  the cluster's schema in its own engine's types and keeps the PostgreSQL type
  of every column beside it, so a row written locally goes up with the type the
  cluster has rather than the one the local engine inferred.
- **shows:** Three bands. Top: the cluster's schema as declared - `id
  bigserial`, `name varchar(80)`, `at timestamptz` - with its table named
  `s_app.accounts`. Middle: the node's own table, named `"s_app.accounts"` in
  quotes because SQLite has no schemas, with the mapped types `integer`,
  `text`, `text`, and beside it a small `yt_columns` table holding the
  PostgreSQL type per column. Bottom: one captured row leaving the outbox
  upward, each value tagged with the type id taken from `yt_columns` - 20,
  1043, 1184 - against a greyed-out alternative showing what the local engine
  would have inferred. A side note marking the keyless second table as reported
  and not synced, and the versioned script left unmapped in the node's own SQL.
- **rests on:** The cross-database paragraph, the naming rule, the per-column
  PostgreSQL type in yt_columns and the keyless table reported and not synced
  are shipped, yt-cluster-lite/yt-core/src/migrate.rs (module header dated
  2026-11-19) and yt-core/README.md's Migrate, then sync; the yt_columns insert
  happening only when the vendors differ is shipped in that file's migrate_dir
  loop. The three type ids and the keyless table's note are tested by
  a_migration_deploys_the_clusters_schema_and_syncs_its_tables, whose schema
  and script ex/p2/16-lite-migrate/migrations/ lifts, with the test's own
  comment on the assertion; that test needs no server but compiles only with
  the turso feature, which the coverage run does not build. That yt_columns
  holds the type's name as text and the id is resolved when a row is collected
  is derived from migrate.rs and lite.rs. That scripts are not mapped is
  shipped, the same module header.

## 2.17

### Figure 2.17.1 - `img/p2-17-proposition-estates.svg`

- **alt:** six propositions as rows, with where each one's named check lives
  and how strong it is
- **caption:** Figure 2.17.3. Part 2's claims written as propositions a check
  could falsify, against the evidence that exists for each. Two are covered by
  the roll's own file, one by the migration suite, one by the generator's
  tests, one by a single live trial with no suite behind it, and one has
  nothing to falsify because the column it is about is read by nothing.
- **shows:** Six rows, P1 to P6, each naming its chapter. For each row, a cell
  saying where the named check lives and a strength mark of three levels:
  'nightly, argued' (P1 - W10 plus six guarding groups, and 32_schema_change.sh
  beside it, marked held out of the group run since 2026-10-12); 'nightly,
  guarded only' (P3 - seven groups, thirty-nine labels, none arguing);
  'nightly, 145 checks, coverage-exempt' (P6); 'the generator's own CI' (P2,
  P5) with P5 annotated 'PostgreSQL carries the evidence; MySQL one live trial,
  no suite; SQLite the embedded use; Oracle nothing'; and 'nothing to falsify'
  (P4 - the column is stored and read by nothing). Beneath the six, three
  greyed rows R1, R2, R3 for the reserved chapters' questions, R2 marked 'the
  tool's half built at 2.6.0, unpublished; the cluster's half design', R3
  marked 'not built - nothing orders it, so there is nothing to assert'.
- **rests on:** The propositions are this chapter's first section (asserted).
  P1 and P3 group membership and label counts: 38_sge_worker.sh header and call
  sites (shipped; counted here, map.py run). P1's second file and its hold:
  32_schema_change.sh header and run_a.sh's comment of 2026-10-12 (shipped).
  P6: migrate/README.md and results.yaml, 145 checks over 23 runs from
  2026-11-14 (shipped); COV_EXEMPT at nightly.sh line 240 (shipped). P5:
  sge/TODO.md lines 12-31 and sge/README.md (shipped). P4:
  rppd/release-notes/0.2.19.md line 7, 'stored only' (shipped). R2:
  sge/rollout.md closing section and sge/version.md line 1 (shipped,
  unpublished); the cluster naming neither diff option nor the library entry
  point is verified by absence over 73 topology scripts, 101 worker source
  files and 42 cluster documents (derived, ex/p2/17-not-built). R3:
  sge_worker.md section 10 and rdbm.md line 3 (shipped, design).

### Figure 2.17.2 - `img/p2-17-four-estates.svg`

- **alt:** four estates of evidence as four columns, each with its gate and
  what the gate can stop
- **caption:** Figure 2.17.1. The four estates and the gates over them: the
  nightly's topology suites, its two package suites, the generator's tests
  behind two different gates, and the sixteen example directories. The column
  widths are the suites' reported check counts; the badges beneath each say
  whether the coverage measurement counts it and whether a failure stops a
  publish. The one estate the nightly does not reach is the one whose gate
  lives in another repository.
- **shows:** Four vertical bands left to right. Band 1, the topology scripts:
  topology-1 (308), topology-2 (368), topology-3 (473), topology-4 (408),
  topology-py (347), each a bar, all marked counted and publish-stopping. Band
  2, the package suites: lxc (99, counted) and migrate (145, NOT counted, stops
  a publish) - migrate drawn with a hatched fill to mark the exemption. Band 3,
  the generator: deps (unit tests only, changed projects only, NOT counted,
  stops the publish) above a dividing line, and below it coverage.yml (measures
  93%, no gate on what it measures) and e2e.yml (gates at 85% of lines, and
  runs every example) - both labelled gates a push, not a publish. Band 4, the
  sixteen example directories: sixteen small cells, with an arrow up into
  e2e.yml showing that the fourth band's gate now lives in the third. One
  annotation line only: 'topology-2 holds the roll's own script and one other;
  the roll's share of 368 is published nowhere.'
- **rests on:** nightly.sh lines 164, 229, 232, 240, 646-664, 673-692, 704, 739
  and 53-60 (shipped); run_a.sh lines 35 and 47-53 (shipped); results.yaml
  entry 20261130-040041 for every check count (shipped); coverage.md lines 5,
  8, 9, 18 (shipped); sge/.github/workflows/coverage.yml lines 7-8 and e2e.yml
  lines 12-18, 46-58 (shipped); sge/e2e/run.sh lines 11 and 63-70 (shipped);
  sge/examples/, sixteen directories (shipped). The band-4-into-band-3 arrow is
  the correction this chapter needs and is shipped as of 2026-12-01; it must
  not be drawn until the chapter's text carries it.

### Figure 2.17.3 - `img/p2-17-one-argues.svg`

- **alt:** twenty-seven assertion groups, twenty-six drawn as regression guards
  and one as an argument
- **caption:** Figure 2.17.2. The roll taken apart: twenty-seven groups, 155
  distinct assertion labels, and exactly one group that argues a proposition
  rather than guarding against a regression. Bar length is the group's label
  count; it measures how finely a subject was cut up and not how much it
  establishes - W26 has thirteen labels and W10, with four, is the one that
  argues.
- **shows:** Twenty-seven horizontal bars, W1 at the top to W27 at the bottom,
  each bar's length its label count
  (2,4,7,8,3,4,2,7,4,4,11,4,3,7,3,4,2,9,7,4,3,3,10,4,11,13,12). All in one flat
  grey except W10, which is filled and labelled 'argues'. W1 marked 'setup'.
  Each bar carries its subject in three or four words to the right. A short
  column of coloured spines at the left joins the bars into their subjects as
  the chapter groups them: the configuration (W1, W2), order and origin (W3,
  W7), halt and recovery (W4, W15-W17, W27), a worker that dies (W5, W14), away
  and down (W6, W21), all at once (W8, W9), sources (W11-W13), the cross-node
  compares (W18-W20, W22, W25), the CI's rights (W23, W24, W26). Footer, one
  line: '155 distinct labels at 157 call sites - W27c and W27e each appear
  twice.'
- **rests on:** 38_sge_worker.sh header lines 8-57 for the twenty-seven
  subjects (shipped) and every ok/check call site in the file for the counts
  (derived here by ex/p2/17-roll-assertions/map.py, run, exit 0). The chapter's
  own figure of 155 is derived from the same file; the 157 call sites and the
  two duplicated labels are new and need the chapter's sentence corrected
  before the footer is drawn.

### Figure 2.17.4 - `img/p2-17-five-and-ten.svg`

- **alt:** three test scripts, each with its header count beside its run count
  and its standing in the nightly
- **caption:** Figure 2.17.5. Three scripts over the same mechanism, three
  different things a number can mean. A header count is what a script sets out
  to establish; a run count is what a run of it reports; and a suite count is
  neither, because a suite holds more than one script. Publishing any of the
  three as another makes a gate's coverage look like something it is not.
- **shows:** Three bands, one per script. 86_schema_block.sh: header 5 numbered
  assertions, run 10 checks (seven ok calls, three check calls), suite plan
  10/10 PASS, standing 'in the nightly'. 38_sge_worker.sh: header 27 groups,
  155 distinct labels at 157 call sites, suite reports 368 for this script and
  39_s3_blob.sh together, standing 'in the nightly, topology-2', with the 368
  drawn as a box spanning both scripts so the roll's own share is visibly
  undrawable. 32_schema_change.sh: header 9 numbered assertions, 24 call sites,
  no suite number at all, standing 'HELD OUT of the nightly group run, owner's
  call 2026-10-12, run by hand', with the reason in one line: 'until the
  TCP-attached spare stops missing rows committed during a roll - its own S7
  and S8 on that node'. A single caption strip under all three: 'tested, and
  nightly, are different facts.'
- **rests on:** 86_schema_block.sh header lines 27-33 for the five, and its
  seven ok and three check calls (shipped; counted, derived); PLAN.md for the
  10/10 record (shipped). 38_sge_worker.sh header and call sites (shipped;
  counted, derived); run_a.sh line 50 for PART_2 holding two scripts (shipped);
  results.yaml 20261130-040041 for topology-2 at 368 (shipped).
  32_schema_change.sh header for its nine and its 24 call sites (shipped;
  counted, derived); run_a.sh's comment above the group-3 loop for the hold of
  2026-10-12 and the hand-run instruction (shipped); env.sh for the
  TCP-attached spare (shipped).

### Figure 2.17.5 - `img/p2-17-oracle-three-failures.svg`

- **alt:** a writer's log beside the nodes' rows, with lost, phantom and
  foreign each marked
- **caption:** Figure 2.17.4. Why the expected answer has to come from the
  client. Every node holds exactly the same rows, so the cross-node comparison
  is green across the whole figure - and the writers' own logs still find three
  distinct failures inside that agreement: a row told committed and missing, a
  row told refused and present, and a row no writer ever sent.
- **shows:** Two panels side by side over a shared row of four node columns.
  The upper panel is each writer's log as a strip of twelve cells coloured by
  what the client was told: OK, ERR, NOC, UNK. The lower panel is the rows the
  nodes hold, the same twelve positions, present or absent. Three joins are
  drawn between the panels and named: LOST (told OK, absent), PHANTOM (told
  ERR, present), FOREIGN (present, never sent - and a fifth stub column of rows
  with no writer above it at all). Across the bottom, a single wide green band
  labelled 'every node holds the same rows - the cross-node digest passes',
  drawn to run underneath all three faults. One side note: UNK cells greyed and
  labelled 'not judged - either outcome is correct, so long as every node
  agrees'.
- **rests on:** migrate/verify.py docstring lines 9-12 for the three names
  (shipped); migrate/writer.sh lines 11-22 for the four outcomes and lines
  44-51 for classifying a broken connection as UNK before ERR, with its stated
  reason (shipped); migrate/50_compare.sh for the order - the cross-node
  digests first, verify.py last (shipped). The four-fault arrangement drawn
  here is the fixture of ex/p2/17-writer-oracle, run, exit 4, output pasted
  (derived).

