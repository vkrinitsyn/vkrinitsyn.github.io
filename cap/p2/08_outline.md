---
published: false
---

# 2.08 Dump, compare, reverse engineer - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Reading a database is the other half of declaring one**
   Pillar 20 claims the tool "reads the schema an existing database already
   has"; `snapshot` is that read written to a file. One catalog reader
   (`schema_guard_tokio::loader::load_info_schema`) now serves four outputs -
   the deploy's diff, `plan`, the snapshot, and the input `sge diff` takes its
   verdict from - which is why all four see exactly the same amount of the
   database. Sources: vkrinitsyn.github.io/yt/pillars.md p20;
   schema_guard/README.md §Features; sge/src/dbm_log.rs:697-700
   (`load_schema_of` calling `load_info_schema` and `load_info_schema_owner`);
   sge/src/dbm_compare.rs module doc; sge/src/lib.rs:275-282
   (`snapshot_text`). Status: shipped, tested.

2. **What `sge snapshot` writes, where it writes it, and the mark it starts
   with**
   The command surface settled exactly: `--snapshot_to` as a file or a
   directory (then `D<next>__<database>.yaml`), `--snapshot_version` to
   override that number, `--snapshot_format` = yaml | json | superset, a
   `source: postgres.<major>` line so a schema says what wrote it - and, new
   in 2.6.0 and ahead of everything else, a mark comment `# sge-mark:
   {"version":"1.4","tag":"v1.4"}`: the last V version applied and the tag the
   R scripts last ran with, read from sge's history (the log database when
   `--logdb=primary`), omitted when there is no history, and a history that
   cannot be read logged while the snapshot is written anyway. Sources:
   sge/README.md §Usage; sge/src/i18n/en_clc.yaml (`snapshot`, `snapshot_to`,
   `snapshot_version`, `out_format`); sge/man/en.h2m §11;
   sge/src/lib.rs:284-302 (`marked`); sge/src/dbm_rollout.rs:30,44-58 (`MARK`,
   `Mark::line`, `Mark::of`); sge/src/dbm_rollout_test.rs
   `a_snapshot_starts_with_its_mark`; sge/rollout.md and its section on what
   2.6.0 built. Status: shipped, tested and released - 2.6.0 on crates.io as
   schema_guard 2.6.0, 2026-12-02T16:53:17Z - and documented in README.md's
   restriction notice, while the man page still has nothing on it.

3. **What a snapshot records, read off the fixtures and the tests rather than
   the README**
   The committed expectations and the live tests are the ground truth: schemas
   with `owner`, tables with `description` and `owner`, columns with type,
   `nullable`, `defaultValue`, `primaryKey`, `foreignKey` and comments, the
   `security` row-access declarations the labac registry holds - and, since
   2.6.0, each column's index, one per column, the strictest unique one of the
   fewest columns first, columns sharing a name forming a composite, with
   `unique`, a non-btree `using`, `DESC`, a non-default `nulls` and a
   non-default `collate` carried. The README's "Schema snapshot restriction
   notice" says only name, type and PK, no not-null, no FK, "no indexes" - the
   fixtures and tests contradict it on all four counts; the chapter states
   which source wins and that the notice is stale. Sources:
   sge/examples/schemas/test1_result.yaml;
   sge/examples/baseline/test_result.yaml;
   sge/tests/test_scen/case2/test.result.dump.yaml; sge/src/dbm_log.rs:800-823
   (`column_index`) and :740-760 (`// [rollout] its index, so a snapshot shows
   one added or dropped`); sge/src/dbm_rollout_test.rs
   `two_migrations_snapshotted_and_compared` (asserts `t_code_ix`, the
   composite `t_ab_ix` on two columns, `t_email_uq` unique, and that a primary
   key's index is the column's `primaryKey`); sge/release-notes/2.4.0.md,
   2.5.0.md; sge/README.md §Schema snapshot restriction notice (lines
   136-139). Status: shipped and tested against live PostgreSQL; the README is
   stale.

4. **The catalog is read deeper than the snapshot keeps**
   The bound the chapter exists to publish, stated as the asymmetry it
   actually is: the loader reads triggers (`pg_trigger`), table privileges
   (`information_schema.table_privileges`), constraints (`pg_constraint`) and
   the primary key, and `PgTable` carries all of them - and the snapshot
   writer then sets `triggers`, `grant`, the table-level `sql` and
   `constraint`, `partition_by` and `label_admin` to empty, so a trigger and a
   declared GRANT go into a database through YAML and do not come back. What
   is read as a table: `relkind IN ('r','v','m','p')`, so a view and a
   materialised view come back as their columns with the query lost, and a
   partitioned table as a table. What is genuinely absent: sequences,
   functions, CHECK constraints, table-level unique constraints, policies as
   objects, an index's expression and WHERE, and a second index on a column
   that already has a stricter one. Plus the tool's own warning that "the dump
   schema snapshot and yaml input file may differ in some cases". A snapshot
   is therefore not a backup and not a round trip for the schema. Sources:
   schema_guard/src/loader.rs:245-258 (the `relkind` join), :383, :448
   (`pg_trigger`), :493, :665 (`pg_constraint`), :741 (`table_privileges`),
   :39-61 (`PgTable`); sge/src/dbm_log.rs:715-737 (the zeroed fields);
   sge/rollout.md §Built in sge, "Not judged"; sge/src/i18n/en_clc.yaml:85;
   yt-cluster/sge_worker.md §12 gap 3. Status: shipped; derived from source,
   no document states it.

5. **A snapshot compares by its text**
   The design decision that makes comparison possible at all: the snapshot is
   sorted by name, so the order objects were created in does not show, and a
   `skip` list keeps a database's own bookkeeping tables out.
   `snapshot_text(cfg, skip, log)` and `plan_text(cfg, log)` are the library
   entry points a caller compares between databases. Tested against a real
   throwaway PostgreSQL: two databases built in different orders produce
   identical text, a table present on one alone does not. Sources:
   sge/src/lib.rs:275-282 and the `[check]` doc comments;
   sge/src/dbm_log.rs:695-712 (the `skip` retain and the two sorts);
   sge/src/lib.rs test `a_snapshot_text_compares`. Status: shipped, tested.

6. **The examples verify themselves by snapshot and diff**
   The project's own test method is this chapter's technique: each example
   runs `sge snapshot` into `*.out.yaml` and `diff -B`s it against a committed
   fixture, then runs `pg_dump -s` filtered through `grep -Ev
   "\-\-|SET|COMMENT ON|pg_catalog.set_config"` and diffs that against a
   committed `.sql` - the same normalise-then-compare shape the cluster's dump
   check later formalises. Seven of the sixteen example directories carry a
   YAML expectation, and no CI workflow runs any of them (.github/workflows
   holds apt, audit, coverage, sbom, scout and trivy only). Sources:
   sge/examples/baseline/README.md and test.sh; sge/examples/schemas/test.sh;
   sge/examples/*/test*result*.yaml and .sql; sge/tests/README.md;
   sge/tests/integration-test.rs, -test1, -test4 (`compare_with`);
   sge/.github/workflows/. Status: shipped and run by hand; not in CI.

7. **`info` answers from the history, not from the catalog - and the history
   can be one ledger**
   The second instrument, and a different question: `sge info` prints, per
   `--db_target` and `--db_catalog`, the version each database is at, whether
   the last run succeeded, its tag and who ran it - as YAML, or JSON with
   `--snapshot_format=json` - and it reads the **log** connection, not the
   target's catalog (`load(false, ...)` → `StatementLog::load_formatted(&cfg,
   &mut log_client)`). It reports what was deployed; a snapshot reports what
   is there; the two can disagree and that disagreement is the finding. Two or
   three sentences then take the author's own article's answer to the
   chapter's open question: do not diff two catalogs - point every
   environment's run at one log database and read that single ledger, keyed by
   target, which is what a version page across environments would be built on.
   Design position, from the author's series, not a measurement; the mechanism
   is chapter 2.02 bullet 11's (`--logdb_name`, `--logdb=copy|primary`) and is
   pointed to, not restated. Sources: sge/man/en.h2m §10;
   sge/src/i18n/en_clc.yaml `info`; sge/README.md §Usage;
   sge/src/lib.rs:1054-1085 (`load`, the `logdb_` client, `"info" =>
   sge::load(false, ...)` in sge/src/main.rs:193);
   cap/p4old/05-microservices-devops-and-monitoring.md (the dedicated log
   database, and a web application that checks the schema version across
   environments). Status: `info` shipped and tested; the one-ledger reading is
   the author's design position.

8. **The sixth subcommand: `sge diff` compares two snapshots, and nothing
   compares two live databases**
   Corrects the chapter's own earlier premise. `sge diff --diff_before=<file>
   --diff_after=<file>` is shipped: it reads two YAML snapshots, writes the
   diff document on standard output - `from` and `to` (the marks),
   `compatible`, `incompatible` a line each, `added` (the columns added to
   tables there before, with default and nullability) and diff-doc-rs's
   `patch`, such that the snapshot before plus the patch make the one after -
   and logs the verdict. It compares two *files*, not two live databases,
   which is a real narrowing: `sge::dbm_compare` (`compare_table`,
   `compare_schemas`, returning Match, TargetSuperset with the extra columns
   named, Excluded, or Mismatch, on columns and types only) is still the only
   reference-against-target comparer and is still reachable from no subcommand
   and named in no README. The verdict's own rules - what counts as compatible
   and what does not - are handed to the two reserved rollout chapters, not
   kept here. Sources: sge/src/main.rs:194 and :190-197 (six commands:
   migrate, prepare, plan, snapshot, info, diff); sge/src/lib.rs:305-322
   (`diff`); sge/src/dbm_rollout.rs (module doc, 422 lines) and
   dbm_rollout_test.rs (eight tests); sge/src/i18n/en_clc.yaml:93-95, 467-474;
   sge/rollout.md §Built in sge; sge/src/dbm_compare.rs and its unit tests;
   sge/src/lib.rs:63. Status: `diff` shipped and released with 2.6.0 (on
   crates.io as schema_guard 2.6.0, 2026-12-02T16:53:17Z), tested in the four
   things assertion D1 reaches and shipped for the rest, and still absent from
   man/en.h2m though README.md and release-notes/2.6.0.md carry it;
   `dbm_compare` shipped as a library module with synthetic unit tests only.

9. **The data half is a second tool**
   A comprehensive diff is sge's schema compare followed by diff_data's data
   compare: `data_pairs` passes on only the tables the schema compare let
   through, because a mismatched table's rows cannot be written into the
   target as they are, and `compare_data` with no table reports none rather
   than silently comparing the whole schema. diff_data chunks by timestamp or
   id with md5 folds, estimates completion and refuses past three hours
   without a flag, and its binary ships beside sge in the deb, rpm and image.
   Sources: diff-data/README.md; diff-data/src/main.rs (`--reference-url`,
   `--target-url`); sge/src/dbm_compare.rs (`data_pairs`, `compare_data`);
   sge/Cargo.toml asset lines; sge/release-notes/2.3.2.md. Status: shipped;
   diff-data is named in no PLAN.md source row.

10. **Reverse engineering, and the vendor a schema came from**
    What reverse engineering is actually for here: take a live database into a
    declared schema (the `baseline` example's `prepare` plus snapshot), and
    move a schema between engines - the snapshot's `source:` line names the
    vendor and version, and `schema_guard_tokio::mapping` converts on apply
    only, six mappings between PostgreSQL, MySQL and SQLite, custom SQL
    dropped with each drop said, anything no rule maps refused with every
    refusal listed before a statement runs. What it is not for: reconstructing
    a database, per the previous sections' limits. Sources:
    schema_guard/yaml.md §"Its source: one database vendor's schema written as
    another's"; schema_guard/README.md §Features;
    schema_guard/src/mapping.rs:245, :489, :1042 (`table.data_file` as a
    feature key, its example `data_file: rows.csv`); sge/README.md
    (sge-sqlite, sge-mysql, `--snapshot FILE`); sge/agent.md ("Nothing in sge
    calls the mapping yet"); sge/TODO.md ("Add data snapshot (use pg_dump)
    full for featuring reverse eng" - not built). Status: mapping shipped in
    schema_guard; not wired into sge; the full data snapshot not built.

11. **A snapshot's data: the round trip it was built for, and the path that
    breaks it**
    The extract side, bounded, and the contract it was built to satisfy.
    `--snapshot_data` takes tables by name into
    `D<next>__<schema>_<table>.csv`, optionally a colon-separated view to read
    instead of the table; a wildcard is not supported and any `*` ends in
    SGE-E403; table patterns and value masking are open TODOs, with a masked
    view as today's workaround; every PostgreSQL type's CSV form and NULL
    handling is covered by an integration test. The author's own article
    states the contract this surface exists for: `snapshot` writes the schema
    and its CSVs as a pair, and the schema carries a **relative** file name
    that the loader resolves against `--snapshot_to`, or `--source_dir` when
    it is unset - which is still exactly what sge's own help says. The shipped
    code breaks it: `dump_to` builds the file name with the directory already
    in front of it and assigns that whole path into the table's `data_file`
    (sge/src/dbm_etl.rs:430, :279, :295), the committed fixture records
    `data_file: ./tests/test_scen/case2/D2__test_schema_test_table.csv`, and
    the loader prepends its own directory again (`format!("{}{}", self.dir,
    data_file)`). Harmless only while the directory is the default `./`;
    broken as soon as `--snapshot_to` or `--source_dir` names anything else,
    and the history key the digest records carries the directory with it.
    Chapter 08 owns the load rules and the `data_file`-against-`etl:` key
    divergence; this chapter owns the snapshot that writes the path. Sources:
    cap/p4old/07-etl-extract-transform-load.md §§1-2, 5 (the bare
    `D1___public_test_ref.csv` result, the relative-path rule, the directory
    case tables); sge/src/i18n/en_clc.yaml:392-393;
    schema_guard/src/mapping.rs:1042; sge/src/dbm_etl.rs:411-436, 475-485,
    540-545; sge/tests/test_scen/case2/dump.yaml:102,124; sge/man/en.h2m
    §§11-12; sge/TODO.md; sge/tests/integration-test6.rs;
    sge/examples/etl/test.sh. Status: extract surface shipped and tested; the
    round trip is asserted by the author's article and sge's help,
    contradicted by the shipped fixtures, and tested end to end nowhere.

12. **A second dump format: the Apache Superset bundle**
    `--snapshot_format=superset` writes Superset's v1 import bundle (Superset
    2.1 and later): one database, a dataset per table with every column and
    its SQL type, a time column marked, the `count` metric, template tables
    left out, and no extracted data - the bundle is built from `load_schema`,
    the schema alone. The password in the URI is written masked and the
    import's form asks for it; `--superset_uuid` names a connection Superset
    already holds, the only way `superset import-datasources` takes the
    bundle. The sharp edge stated: an import takes over a dataset Superset
    holds for that table - a hand-made one too - and with the command line's
    overwrite deletes its own metrics and calculated columns, so such tables
    are kept out of the bundle. Sources: schema_guard/README.md §Apache
    Superset datasets; sge/src/i18n/en_clc.yaml `out_format`, `superset_uri`,
    `superset_uuid`; sge/src/lib.rs:1059-1077 (the cheap checks before the
    whole schema is read; `load_schema`); sge/README.md §Usage. Status:
    shipped behind the `superset` feature; `sge` without it answers
    `etl.superset_off`.

13. **Why comparing nodes needed pg_dump, and what has changed since**
    The limits above are why a cluster-wide compare could not be built on
    `snapshot` alone: the recorded gap says a hand-made change on one node
    hides in exactly what the snapshot does not keep, and the decision of
    2026-11-06 was `pg_dump --schema-only` now, a deeper `sge snapshot` later.
    Measured, not asserted: the nightly's cases show an index created on one
    node and a function redefined on one node each naming that node, with the
    group diff showing `+CREATE INDEX sw_one_ix`, and put back, the same
    again. Then the honest update, which no source states and the chapter
    must: the "later" arrived - 2.6.0's snapshot carries indexes, so the first
    of those two cases is no longer invisible to it, while the second (a
    redefined function) still is, the topology suite still uses `pg_dump`, and
    nothing re-measures the decision. The per-node mechanics - the request
    row, the groups view, the no-answer rule - are chapter 14's. Sources:
    yt-cluster/sge_worker.md §7 and §12 (gap 3, Design 6, Decided 3, Later);
    yt-cluster-lite/tests/topology/38_sge_worker.sh cases W19-W21 and W25a-W25k;
    sge/src/dbm_log.rs:800-823; sge/rollout.md §Built in sge. Status: the
    pg_dump decision shipped and tested; the deeper snapshot now shipped; the
    decision not revisited in any source.

14. **Where the argument fails**
    Real concessions, now including the ones this pass found. The README's
    restriction notice contradicts the shipped fixtures and tests on not-null,
    foreign keys and indexes, and no source reconciles them. The chapter's
    central instrument is thinly documented: `sge diff`, the snapshot's mark
    and the snapshot's indexes are in `src/i18n/en_clc.yaml`, `rollout.md`,
    README.md and `release-notes/2.6.0.md`, and in the man page still nowhere,
    though 2.6.0 itself is published. Comparing two live databases
    is still not a command: `dbm_compare` is a library module with synthetic
    unit tests, weaker than the snapshot text diff beside it (it ignores
    defaults, keys, owners and comments), and no example compares two
    databases. A column in two indexes keeps only the stricter one, so the
    snapshot can lose an index that exists. Triggers and grants are read from
    the catalog and then dropped on the way out, which makes the YAML round
    trip lossy in a way no document admits. The round-trip contract the
    author's own article states is contradicted by the committed fixture's
    directory-qualified `data_file` and is tested nowhere. Wildcard patterns
    and data masking are TODO. And no source anywhere measures how long a
    snapshot takes, how large it gets, or what it locks on a production
    catalog. Sources: sge/README.md §Schema snapshot restriction notice;
    sge/src/dbm_compare.rs; sge/src/dbm_log.rs:715-737, 800-823;
    sge/src/dbm_etl.rs:430, 481; sge/tests/test_scen/case2/dump.yaml:102,124;
    sge/rollout.md; sge/TODO.md; sge/release-notes/; yt-cluster/sge_worker.md
    §12 Later.

15. **What follows**
    Hand-offs, including two this pass has to make. Chapter 10 for where the
    scripts a plan reads come from (git, zip, the commit recorded); chapter 11
    for `plan` as the third comparison instrument and the double check that
    compares a plan with the one approved; chapter 14 for the same instruments
    run across every node; chapter 16 for the snapshot as the entry point into
    another engine; chapter 08 for the load side of a snapshot's CSVs and the
    `data_file`-against-`etl:` key divergence in four shipped examples. Handed
    over whole, not kept: the verdict's compatibility rules (what widens, what
    breaks), the trial on a follower made spare, the diff carried on the
    roll's row, the forced all-at-once with writes paused, and the apply that
    drops a column at its default during an open roll - these belong to the
    two reserved rollout chapters on checking node and version compatibility
    and on what to do when they are incompatible, which are being specified
    elsewhere and are not named here. Sources: cap/PLAN.md §4 Part 2 rows 08,
    10, 11, 14, 16 and the author's note of 2026-11-30; sge/rollout.md §§"The
    parts", "The roll, as designed", Open; sge/README.md §GitHub Actions.

## What no source provides

- No measurement anywhere of what a snapshot costs: no timing, no output size,
  no lock behaviour on a large or production catalog. The cluster's dump
  states a 10 s lock wait (sge_worker.md §7); the standalone snapshot states
  nothing, so the chapter still cannot tell a reader whether `sge snapshot` is
  safe against a busy primary.
- Still no worked cross-environment comparison.
  `dbm_rollout_test.rs::two_migrations_snapshotted_and_compared` narrows this
  gap - a real throwaway PostgreSQL, three migrations, a snapshot and a
  verdict at each - but it compares one database at three points in time, not
  two environments; `dbm_compare` has only synthetic unit tests (hand-built
  `PgTable` values), with no integration test and no CI workflow. A
  dev-against-prod section would still have to be written from the API and
  marked illustrative.
- The chapter's newest material is released and unevenly documented. `sge
  diff`, the `# sge-mark:` line and the snapshot's indexes are 2.6.0's, and
  2.6.0 is on crates.io as schema_guard 2.6.0 since 2026-12-02T16:53:17Z;
  README.md's restriction notice still denies not-null and foreign keys and
  man/en.h2m still has no `diff` section, so the chapter documents a surface
  the product's own man page does not. What is uneven inside the release is
  the evidence: assertion D1 covers four things about `sge diff` and the rest
  of it has no named public check.
- The round trip is tested nowhere end to end. No test or example takes a
  snapshot with `--snapshot_data` and then loads the schema file that snapshot
  wrote; `examples/etl/test.sh` writes its snapshot to `test_schema.out.yaml`
  and then migrates from the committed `S1_0__schema.yaml` instead. The
  example directories do run in CI now - assertion E1, run 46928947673 of
  2026-12-02 - and that run does not change this: examples/etl snapshots into
  the default ./, which is the one case the fault does not bite.
- No enumeration of which types a snapshot refuses. Arrays are named
  (sge/README.md, en_clc.yaml); domains, identity and generated columns, and
  inheritance are not mentioned at all. Partitioned tables are now known to be
  read (`relkind IN ('r','v','m','p')`) while `partition_by` is dropped on the
  way out - derived from source, stated by no document.
- No source names what is lost when a column carries two indexes.
  `column_index` keeps the strictest one and rollout.md lists the second under
  "Not judged"; no test asserts the dropped index, so the chapter states the
  rule from code and the design note only.
- No error-code reference was read. SGE-E403 is named only in sge/TODO.md; the
  catalogue lives at docs.dbinvent.com, outside the repos, so the chapter can
  cite one code and no others.
- No stated practice for what to do with a snapshot after taking it - commit
  it as a baseline, regenerate it per release, or treat it as throwaway.
  sge/examples/baseline shows the mechanics and says nothing about the habit.
  The articles do not fill this either.
- PLAN.md's row 09 is still wrong in one place and short in another: its
  second citation, sge/README.md §Checks, is `cargo audit` / `cargo geiger`
  and contributes nothing to dump, compare or reverse engineering (correct it
  to §"Schema snapshot restriction notice" plus sge_worker.md §12 gap 3); and
  diff-data, load-bearing for the compare half, is named in no PLAN.md source
  row. sge/rollout.md and the author's p4old articles should be added to the
  row as well.
- No source reconciles the README's restriction notice with the committed
  fixtures and the live tests, so the chapter reports the contradiction rather
  than resolving it, and the 08_status.md row for that claim stays open
  evidence.

## In the contract, in no source read

- "Cross-environment comparison" as an operator-facing feature. The premise is
  narrowed, not met: sge now has six subcommands (migrate, prepare, plan,
  snapshot, info, diff), and `diff` compares two snapshot FILES with a
  compatibility verdict. Nothing compares two live databases from a command -
  `sge::dbm_compare` remains a library module with no subcommand and no README
  - and `snapshot_text`/`plan_text` remain library calls. If the plan's thesis
  means a shipped command that points at two environments, the sources still
  do not support it.
- A snapshot as a reconstruction or backup of a database. Sequences,
  functions, CHECK constraints, table-level unique constraints and policies
  are absent as objects; a view returns as its columns with its query lost;
  triggers and grants are read from the catalog and then written out empty.
  Nothing supports a claim that a database can be rebuilt from its snapshot.
- "The catalog limits that bound it" as traceable to sge/README.md §Checks.
  The cited section is cargo-audit / cargo-geiger. The bound is documented in
  §"Schema snapshot restriction notice" (itself stale), sge_worker.md §12 gap
  3, sge/rollout.md §"Not judged", and otherwise only in
  schema_guard/src/loader.rs and sge/src/dbm_log.rs.
- Any claim that the snapshot compare is sufficient for detecting node drift.
  The project's own record says the opposite (sge_worker.md §12 gap 3) and
  replaced it with `pg_dump` for that job. The deepened 2.6.0 snapshot closes
  part of the recorded gap (an index on one node would now show), but no
  source states that the snapshot is now sufficient, the topology suite still
  uses `pg_dump`, and a function redefined on one node is still invisible to a
  snapshot.
- A cross-vendor snapshot path inside sge. sge/agent.md still states plainly
  that nothing in sge calls the mapping; only schema_guard_tokio and the
  `sge-sqlite` / `sge-mysql` binaries' own `--snapshot` are shipped, so
  chapter 09 cannot claim that `sge` itself converts a snapshot between
  vendors.
- A version page across environments, built on the shared log database. The
  author's article proposes it in a sentence; no such application exists in
  any repository read, and the article offers a screenshot and a design
  position, not a worked example. State it as the design it is, with the
  mechanism cited to 2.02 bullet 11.

## On the sources

The two articles are real and their claimed gains are both there, and both are
small enough to stay inside existing sections, as instructed.
05-microservices-devops-and-monitoring.md genuinely proposes the reframing - a
dedicated or duplicated log database written at deploy time, with a web
application reading it to check the schema version across environments - so §7
gains two or three sentences beside the `--db_target`/`--db_catalog` material
pointing at 2.02 bullet 11, and it earns no section of its own;
07-etl-extract-transform-load.md genuinely states the round-trip contract (its
own worked result shows the bare `D1___public_test_ref.csv`, its §2 states the
relative-path rule and its §5 tables work the directory cases through), which
turns the committed fixture's directory-qualified `data_file` from an oddity
into a defect, and that went into §11 and §14 rather than a new section. I
refused to take 07's §9 extract surface (already §11), its ETL rules and its
`data_file`-against-`etl:` key divergence (chapter 08 bullet 2 owns both), and
I refused to treat either article's figures as evidence of anything measured.
What actually changed this chapter most was not the articles but the code,
which the task required me to read: sge has a sixth subcommand, `sge diff`,
shipped and tested, comparing two YAML snapshots and returning a
backward-compatibility verdict (sge/src/main.rs:194, sge/src/lib.rs:305-322,
sge/src/dbm_rollout.rs with 422 lines and eight tests in dbm_rollout_test.rs);
a snapshot now starts with a `# sge-mark:` comment carrying the history's V
version and R tag (sge/src/lib.rs:284-302); and a snapshot now records each
column's index (sge/src/dbm_log.rs:800-823), which makes the baseline
outline's \"no indexes\" and \"no command that asks for them\" false and the
README's restriction notice stale on three counts. Reading
schema_guard/src/loader.rs also showed the read is far deeper than the write -
triggers and privileges read into `PgTable` and then zeroed by the snapshot
writer, views and partitioned tables read as tables via `relkind IN
('r','v','m','p')` - so §4 was rewritten from \"what it leaves behind\" to the
read-against-keep asymmetry. Per the author's note I handed the verdict's
compatibility rules, the spare-node trial, the diff on the roll's row and the
forced roll to the two reserved rollout chapters rather than keeping them, and
named neither chapter. The flag this skeleton carried for the editor is
closed: sge/rollout.md was then the only document stating any of it and dated
tomorrow, so every status line read \"shipped and tested, unpublished\". 2.6.0
published on 2026-12-02 at 16:53:17Z as the crate schema_guard, so those five
sections describe a surface a reader can install, and the status lines now read
shipped, tested or released on their own evidence rather than on that one
document.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Прочитать базу - вторая половина того, чтобы её объявить
2. Что пишет `sge snapshot`, куда и с какой пометкой
3. Что снимок записывает на самом деле: по фикстурам и тестам, а не по README
4. Каталог читается глубже, чем сохраняется снимок
5. Снимок сравнивают как текст
6. Примеры проверяют себя снимком и diff
7. `info` отвечает из истории, а не из каталога - и история может быть общей
8. Шестая команда: `sge diff` сравнивает два снимка, а две живые базы - никто
9. Данные сравнивает второй инструмент
10. Обратная разработка и вендор, из которого схема пришла
11. Данные в снимке: контракт на обратную загрузку и путь, который его ломает
12. Второй формат выгрузки: пакет для Apache Superset
13. Почему для сверки узлов понадобился pg_dump - и что с тех пор изменилось
14. Где аргумент не выдерживает
15. Что дальше
