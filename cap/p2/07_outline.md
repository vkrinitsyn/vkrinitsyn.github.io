---
published: false
---

# 2.07 Dictionaries and built-in ETL - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 30 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A dictionary is a table whose rows are part of the schema**
   Settles the category: this ETL is not a loader bolted on, it is a table
   declaration that names a CSV, so reference rows version and deploy with the
   DDL that creates their table. Shipped: sge/README.md §Key features, the
   four READMEs in sge/examples/{etl,s1etl,s2etl,s3etl}/, and the `data_file`
   field at schema_guard/src/schema.yaml:233 ("etl to and from the file
   specified"). Design, author's own framing:
   p4old/07-etl-extract-transform-load.md's opening three-line E/T/L split,
   which is where the chapter's shape comes from.

2. **The field is `data_file`, and the author's own article still writes `etl:
   file:`**
   Settles the syntax and dates the rename in the same breath: the shipped
   parser reads `input["data_file"]` (schema_guard/src/table.rs:350,375) and
   the vendored validator refuses any key schema.yaml does not define
   (schema_guard/src/yaml_validator/utils.rs:170-176 `ExtraField`, test
   `a_file_with_an_unknown_field_is_refused` at
   schema_guard/src/lib.rs:387-394), while an orphan `uri: etl` block sits
   unreferenced at schema.yaml:191. The four plan-named examples write `etl: {
   file: }` and so does p4old/07-etl-extract-transform-load.md in four places
   (§1 snapshot output, §3, §4's S1_2 listing) - which upgrades the finding
   from "four stale examples" to "`etl: file:` was the designed name and
   `data_file` is the shipped rename"; the live fixtures
   (sge/tests/test_scen/case2/S1_2__schema.yaml,
   schema_guard/tests/example.yaml) write `data_file:`. The article also
   spells the option `--snapshot-data`; shipped is `--snapshot_data`.

3. **Five rules, and the list of tables that narrows them**
   Settles what `--etl` means - apply (insert or ignore), force (insert or
   update), clean (force plus delete of what the file omits), ignore (a
   missing file is not a failure), skip (no load), default apply - and that
   `--snapshot_data` scopes the chosen rule to the tables it names while the
   rest fall back to apply. Shipped: `EtlRule` and `Etl::deploy_all` at
   sge/src/dbm_etl.rs:142-175, 460-510 and the help at
   sge/src/i18n/en_clc.yaml:37-58, 385-411; tested:
   `a_rule_reads_and_prints_as_written` (dbm_etl.rs:1318-1324) asserts that an
   unrecognised value silently becomes apply. Design, independently:
   p4old/07-etl-extract-transform-load.md §2 states the same five rules and
   the same override sentence in the author's voice, with no detail the help
   does not already carry.

4. **Where the loader looks for the file**
   NEW - the baseline outline had no section on this and it is the question a
   first load actually fails on. Shipped and tested: a `data_file` is a
   relative name resolved against `--snapshot_to`'s directory, or against the
   directory of the file `--snapshot_to` names, else `--source_dir`, else `./`
   (sge/src/dbm_etl.rs:237-254, prefixed at the load site by `format!("{}{}",
   self.dir, data_file)` at dbm_etl.rs:482; the named unit test
   `the_tables_and_where_their_data_goes_read_from_the_configuration`,
   dbm_etl.rs:1327-1345, covers all four branches including a bare `snap.yaml`
   resolving to `./`), stated in one line at sge/src/i18n/en_clc.yaml:393-394
   - which does not mention the file-versus-directory branch. Design:
   p4old/07-etl-extract-transform-load.md §5's three-case outcome matrix is
   the author's intended result per rule, and §14 names the two of its cells
   the shipped code contradicts.

5. **Load order is the version, then the foreign keys, then the name**
   Settles the ordering contract and that `D<n>__` is an insertion order, not
   a deployment target version: files sort by parsed version, then by how many
   of the table's columns carry a foreign key (fewer first, so referenced
   tables land first), then by file name. Shipped and tested:
   `DataFileVersion::order` and `pseudo_weight` at sge/src/dbm_etl.rs:614-640,
   the named test `data_files_load_by_version_then_by_their_foreign_keys`
   (~dbm_etl.rs:1417), the help's own sentence at
   sge/src/i18n/en_clc.yaml:389, and the two fixtures that demonstrate each
   half - sge/examples/s2etl (one version, FK declared) against
   sge/examples/s3etl (no relation, D1/D2 forcing it) with their
   log_result.txt files.

6. **The statement a row becomes, and the sequence set after it**
   Settles the two code paths and the contract the header carries: with the
   key in the CSV header, `INSERT ... VALUES ... ON CONFLICT (pk) DO NOTHING`
   or `DO UPDATE SET`; with no key column, `INSERT ... SELECT ... WHERE
   (SELECT COUNT(*) FROM t WHERE <every column matches>) = 0`, which is what
   leaves key generation to PostgreSQL; then the sequence is set from the
   column's own default, after the rows, once any loaded. The generated column
   list is built from the header and from nothing else (dbm_etl.rs:737,
   795-796), so a NOT NULL column with no default and no header entry makes
   the statement fail - stated plainly in
   p4old/07-etl-extract-transform-load.md §4 and readable in the code, hazard,
   derived. The header itself is required (sge/src/i18n/en_clc.yaml:58,
   restated twice in the article). Shipped and tested: `insert_statement_pk`,
   `insert_statement_nopk`, `add_sequence`, `build_sequence` at
   dbm_etl.rs:1065, 1053, 702, 949 and the named test
   `the_databases_columns_shape_the_statements`; sge/examples/s1etl is a CSV
   with no `id` column at all.

7. **Four spellings of NULL, and everything else goes in raw**
   Merges the baseline's §6 and §7 into one section about what a field
   becomes. Shipped: an empty field is NULL in any nullable column; the word
   `NULL` is SQL NULL only in a nullable text column; `\NULL` is the text
   "NULL" and `\\NULL` the text "\NULL"; a NOT NULL text column gets the
   literal (`unesc_null`, `is_str_escapable`, `EtlComposer::build` at
   sge/src/dbm_etl.rs:120-141, 985-1015; extract-side assertions in
   sge/tests/integration-test6.rs:69-95; fixtures
   sge/tests/test_scen/case2/D2__test_schema_test_table.csv and
   examples/s2etl/D1__test_ref.csv). Then the boundary and its gap, derived:
   quoting is a substring test for "text" or "char", so a date, time,
   timestamp, uuid or jsonb value is appended unquoted and `2026-10-20`
   reaches PostgreSQL as arithmetic; the function that would have quoted by
   type, `is_quoted` (dbm_etl.rs:131), is dead code, and the standing todo
   "add extended CSV format" sits at sge/src/i18n/en_clc.yaml:412. Design:
   p4old/07-etl-extract-transform-load.md §1.1 gives the author's reason for
   the four spellings (CSV cannot separate NULL from the empty string) and the
   two NOT NULL/NULL conversion cases, which the code states nowhere.

8. **Two versions and one CSV: the load end to end**
   NEW - the worked case the repository ships mute and the article narrates.
   p4old/07-etl-extract-transform-load.md §4 is sge/tests/test_scen/case1 plus
   case2 almost line for line: case1/V1_1__sample_ddl.sql inserts NULL, 'NULL'
   and 'third'; case2/S1_2__schema.yaml declares `data_file: D1__test.csv`;
   D1__test.csv is `id,test` / `4,4444`; V1_2__sample_ddl.sql adds 'extra';
   and the end state is D2__test_schema_test_table.csv's five rows `1,NULL, /
   2,\NULL, / 3,third, / 4,4444, / 5,extra,`. Tested, not merely illustrated:
   sge/tests/integration-test4.rs:44-78 runs case0, case1 and case2 in order
   against live PostgreSQL, re-snapshots and diffs both D2 CSVs - which makes
   this the chapter's only end-to-end evidence. The article's own
   transcription slips (it prints the generated INSERT as `values (4,
   'extra')` where the CSV and the fixture give 4444, and names the file
   `D1___public_test_ref.csv` with three underscores) are corrected against
   the fixture, and the chapter prints the fixture.

9. **`clean` deletes by the keys the file holds, and nothing else does**
   Settles the only destructive rule: after the inserts, `DELETE FROM t WHERE
   (pk) NOT IN (<every key in the file>)`, skipped with a logged warning when
   the file carries no key column, a composite key bracketed. Shipped and
   tested: `EtlComposer::deploy` and `values_inpk` at
   sge/src/dbm_etl.rs:844-900, 1036-1049 with the keys-kept assertion in
   `the_databases_columns_shape_the_statements`, and the rule's wording at
   sge/src/i18n/en_clc.yaml:401. Design:
   p4old/07-etl-extract-transform-load.md §3 opens "use with care - the only
   command that generates SQL which can delete data" and splits the behaviour
   by whether a primary key exists, which is the author's statement of intent
   and the frame for §14's first concession.

10. **Extract is a SELECT; the transform is a view**
    Settles that the T in this ETL is not a step the tool performs:
    `--snapshot_data=schema.table:view` runs `select * from <view>`, writes
    the result's own column names as the header and the CSV under the table's
    name, and that is the whole transform surface (`Etl::extract` and
    `Etl::from`'s colon parsing at sge/src/dbm_etl.rs:216-250, 306-343; the
    three-step case in sge/examples/etl/test.sh with R1__view_ddl.sql; the
    help at sge/src/i18n/en_clc.yaml:367-384; sge/TODO.md:50-51 "Today:
    `--snapshot_data=app.users:app.users_masked`"). The article adds the
    contract and the code supplies its enforcement:
    p4old/07-etl-extract-transform-load.md §1 states that the view's field
    names must match the table's and may not include a field the table lacks,
    and `as_string` refuses exactly that with `etl.column_missing`
    (dbm_etl.rs:33-41) - shipped; the reverse case, a view narrower than the
    table, is not refused and lands back in §6's NOT NULL hazard (derived).

11. **A data file's history row is keyed by its name alone**
    Settles how a load is remembered, when it is skipped and what the skip
    costs: the row carries `source_type='D'`, the file's checksum and `times`;
    an unchanged checksum skips the file entirely (dbm_etl.rs:519-527); and,
    unlike every other source type, a D row is matched on `source` alone
    rather than on (target, source_type, version), so it is not per node
    (sge/src/dbm_log.rs:143-160, 484-487). The consequence of the skip is the
    article's, in the author's own words: because an unchanged file is never
    opened, the loader never compares file to table, so a hand-edited
    dictionary row stays edited and nothing notices
    (p4old/07-etl-extract-transform-load.md §2, design; the code read confirms
    it). Expected rows in examples/s{1,2,3}etl/log_result.txt; the column's
    own legend in sge/src/hl_table.yaml lists P, S, V, R and A and never
    mentions D.

12. **A data load has a plan, and the plan asks the database**
    Settles that a dictionary load is subject to the same dry run as a script:
    the rows are read, each key collected once, counting queries built per
    chunk, and the plan reports inserts, updates, deletes and whether a
    sequence will be set, with an explicit uncounted figure when the database
    did not answer. Shipped and tested: `EtlComposer::plan` and `execute`'s
    dry-run branch at sge/src/dbm_etl.rs:904-948, `dbm_digest::data` at
    sge/src/dbm_digest.rs:460, and the named test
    `a_data_files_rows_are_counted_by_key` (~dbm_etl.rs:2563). The articles
    say nothing about the plan; this section is unchanged.

13. **What the loader will not do, in the project's own words**
    The honest boundary from the project's own gap lists: no masking on
    extract or load, no table patterns for `--snapshot_data` (a `*` ends in
    SGE-E403; the help says "not supported yet"), no extended CSV format, no
    NULL conversion when a column turns NOT NULL, no full data snapshot via
    pg_dump, and the snapshot restriction notice that a dumped schema carries
    neither indexes nor most constraints (sge/TODO.md, sge/README.md §Schema
    snapshot restriction notice, and the two todo lines at
    sge/src/i18n/en_clc.yaml:412-413 - renumbered from the baseline's
    409-410). One sentence is added, and only one:
    p4old/03-developing-and-deploying-code-in-the-database.md's closing line
    on rollback gives the obfuscation todo its purpose - regular pushback of
    schema and data from production to test and dev, cleaned and obfuscated,
    as the standing substitute for rolling back off production - which is why
    `(table)field -> pwd_rule | email_rule` is on the list at all. Design, not
    built, and the chapter says so in those words.

14. **Where the argument fails**
    Four concessions, two of which the articles change in status rather than
    in fact. (1) `--etl=clean` and `--etl=force` without `--snapshot_data`
    degrade to apply, because `EtlComposer.update` is `do_force_update &&
    etl_cmd.tables.get(&table).is_some()` and the list is empty
    (dbm_etl.rs:825 against 499-511) - the help does not say so and
    p4old/07-etl-extract-transform-load.md §5's first matrix states the
    opposite outcome for every table, so this is now a design position
    contradicted by shipped code, not an undocumented reading. (2) `Etl::find`
    matches a bare table name in any schema while the composer looks the table
    up as `schema.table`, so a table listed unqualified loses its force/clean
    rule (dbm_etl.rs:447-456, 825; the unit test covers only the qualified
    case). (3) **Repaired in 2.6.0, and this outline's reading of it is
    superseded.** `--etl=ignore` on a missing file now skips that one table and
    loads the rest: the arm at dbm_etl.rs:484-491 carries a `continue` where
    its `return Ok(false)` stood, with the comment "a return here dropped every
    file, the ones listed before it too". So examples/etl/test_copy_result.txt
    and the article's Case 3 cell, where table_a is "applied" while table_b is
    ignored, both describe the shipped behaviour, and E1 asserts it in sge's
    `e2e` run 46928947673. For any rule other than `ignore` a missing file is
    still a hard error raised in the collection loop, so nothing loads at all,
    not even the tables whose files were present - and that half has no run
    behind it. (4) The ETL pass runs inside the schema deploy's transaction
    unless `schema_transaction=table` or `retry` (sge/src/lib.rs:732,
    dbm_etl.rs:540-548), and no source states a size at which that stops being
    reasonable. (1), (2) and (4) are source reads, not runs, and the chapter
    says so.

15. **What follows**
    Hands off to chapter 09 (dump, compare, reverse engineer), which inherits
    this chapter's extract path, `dump_to`'s `D<n>__<schema>_<table>.csv`
    numbering (dbm_etl.rs:411-436) and the directory-qualified `data_file` a
    snapshot writes back while the load path prepends the directory again
    (sge/tests/test_scen/case2/dump.yaml against dbm_etl.rs:482). The per-node
    question - a D row keyed by file name rather than by target, and therefore
    what a dictionary load means while a cluster's nodes are mixed - is NOT
    kept here: it goes to 2.13 and, if the reserved
    node-and-version-compatibility chapter wants it, to that chapter, since
    nothing in an internal note or src/dbm_yt.rs addresses it and this chapter
    would be inventing the answer.

## What no source provides

- No run of the four plan-named examples is recorded anywhere, and nothing in
  .github/workflows runs test-all.sh - the CI workflows are audit, trivy,
  scout, coverage, sbom and apt only. Whether examples/{etl,s1etl,s2etl,s3etl}
  pass today is unknown, and one ./test-all.sh would settle both that and the
  etl:/data_file question. The articles do not change this: they are the
  author's prose, not a run.
- The article's path-resolution matrix (p4old/07 §5, three cases by five
  rules) has no run behind it, and two of its cells are contradicted by the
  shipped code - Case 1/Case 2 clean-and-force across all tables when
  --snapshot_data is unset, and Case 3's `table_a - applied, table_b -
  ignore`. Nobody has executed the matrix, so the chapter prints it as the
  author's intended outcome and names the contradictions; a day's work with
  three directories and five flags would turn the whole section from design
  plus code read into measured behaviour.
- No measured numbers of any kind for ETL: no rows per second, no file-size
  ceiling, no transaction-size guidance. sge_history records a `size` column
  for a D row but no figure has been published, so the chapter cannot carry an
  R3 table. The article contributes none - its only image, p4old/img/7-1.png,
  is a third-party meme ("ANY DATA IS A GOOD DATA") with no data in it, so
  this chapter gains no figure and that file must not be reproduced.
- No source states when a dictionary belongs in a migration rather than in a
  V-file or an external loader. The ETL article argues for the mechanism
  throughout but never draws that line, so the mechanism's limits still have
  to bound the advice and the recommendation itself would be the book's.
- Nothing documents ETL in a rolling, node-by-node migration. an internal note
  has zero hits for etl, csv or dictionary, src/dbm_yt.rs has none, and the
  README's rolling-migration warning is about DDL compatibility only. The
  consequence of a D row being keyed by file name is readable in dbm_log.rs
  but is nowhere written down as a decision - handed to 2.13 and the reserved
  compatibility chapter rather than guessed at here.
- No source covers arrays, composite types, bytea, large objects or jsonb in a
  CSV. `is_str_escapable` is the only type rule in the loader and no document,
  the article included, discusses the rest.
- Reloading a schema that a snapshot produced is undocumented and untested:
  the dump writes `data_file` with its directory included while the loader
  prepends the directory again. Readable in the source, asserted by no test,
  and the article's §5 is about the opposite direction.
- No end-to-end test against a live database for `force` or `clean`. Only the
  statement text is covered, by a unit test; integration-test4 now gives the
  chapter a tested apply path end to end (case0-case2) but exercises neither
  destructive rule.
- `p4old/README.md`, which PLAN.md's author's note of 2026-11-30 says records
  which chapters each article feeds, does not exist on disk - only the seven
  NN-slug.md files, the img/ directory and seven `use2-ru (N).md` exports. The
  mapping used here is my own reading of the two articles named in the task.
- No `ru/` tree exists on disk yet, so there is no Russian counterpart chapter
  whose terminology this one must match; the Russian titles here are first use
  of these terms in the part, and they now also have to carry the article's
  own Russian wording forward without carrying its product name back.

## In the contract, in no source read

- "When ETL belongs in migration at all" - the second half of the plan's
  thesis. The ETL article does not answer it, and the closest thing in the new
  material (p4old/03's "better to arrange regular pushback of schema and data
  from prod to test-dev, cleaned and obfuscated") is a position about
  rollback, not about when a dictionary load belongs in a migration. The
  chapter can state what each rule guarantees and let the reader draw the
  line; a stated policy would still be invention.
- A D-file replicating between masters: no named source addresses it, the
  articles included, and the per-node consequence of D rows being keyed by
  `source` is a derivation from src/dbm_log.rs, handed over rather than
  developed. **Narrowed by sge/rollout.md.** A write during a roll now has a
  named source: the cluster setting `sge_rollout` names the columns the roll
  adds and refuses a write that sets one of them to anything but its constant
  default, which the chapter joins to its own shipped fact that a load's column
  list is the CSV header and nothing else. That material is **design** - the
  code is written against 2.6.0, is in no release, no public check has run it
  and topology/38b_rollout.sh has never run - so no run id is cited for it, and
  the chapter says the code exists in the sentence that carries the tag.
- ~~The examples/etl three-step narrative as this build's behaviour.~~
  **Settled by 2.6.0, so this is no longer a gap.** test_copy_result.txt
  requires the CSVs to have loaded in step 1 despite --etl=ignore and a missing
  third file, and that is what `EtlRule::Ignore` now does: the arm `continue`s
  past the missing table's file and the others load by `apply`. The article's
  Case 3 ignore cell describes the same outcome, so the two are a description
  of behaviour rather than a design position with two witnesses, and E1 asserts
  the chain in sge's `e2e` run 46928947673. tests/test_scen/case1+case2 remains
  the live worked example of `apply`.
- A `D` entry in the sge_history `source_type` legend. The column's own
  description in src/hl_table.yaml lists P, S, V, R and A only; the chapter
  states D as what the code writes, not as what the schema documents.
- Transform on load in any form - a mapping file, an obfuscation rule, a
  called script. It is a `# todo` line at src/i18n/*_clc.yaml:413 plus
  TODO.md:47-51, now with a stated purpose from p4old/03, and remains
  design-at-most; the chapter says not built.
- Masking or obfuscation on extract as a shipped feature. The only mechanism
  today is a hand-written view, which the project says itself (TODO.md:50-51);
  the article's "in future, obfuscation during extract" (p4old/07, opening) is
  the author's roadmap sentence and is tagged design.

## On the sources

I read both articles in full against the code rather than trusting the
summary, and every claimed gain is real: p4old/07's §5 directory matrix
answers a question the baseline outline had no section for (the shipped rule
at dbm_etl.rs:237-254 is exactly what the article states, and it is covered by
the named unit test
`the_tables_and_where_their_data_goes_read_from_the_configuration`, so the new
section is tested rule plus design-intent table), its §2 supplies the cost of
the checksum skip in the author's voice, its §4 is tests/test_scen/case1+case2
almost line for line and - a fact the summary did not have -
integration-test4.rs:44-78 actually runs those cases against live PostgreSQL
and diffs the result CSVs, which makes it the chapter's only end-to-end
evidence and earns it a section; and p4old/03's one sentence on pushback from
production gives the obfuscate todo its purpose. Two gains the summary missed:
the article writes `etl: file:` four times, which turns §2's finding from
"four stale examples" into a dated rename, and its rule that a source view may
not carry a field the table lacks is enforced in code by `etl.column_missing`
(dbm_etl.rs:33-41). Net effect: 14 sections to 15 (two added, the NULL and
raw-type sections merged), ~26 K to ~30 K, and two of §14's concessions
upgraded from "undocumented behaviour found by reading dbm_etl.rs" to "design
position contradicted by shipped code". I refused the article's outcome matrix
as behaviour (it is printed as intent, with the two contradicted cells named),
its transcription slips (`values (4, 'extra')` where the fixture gives 4444;
`D1___public_test_ref.csv`), its old option spelling `--snapshot-data` and
product name Rumba/rdbm, and its only image, p4old/img/7-1.png, which is a
third-party meme and neither a figure nor evidence. I also confirmed the
summary's negative claim: §§3, 5, 6, 8-11 of the article restate the help and
the code with nothing the existing citations do not carry, so nothing there
was added. Two corrections for the writer: the en_clc.yaml todo lines are now
at 412-413, not 409-410, and PLAN.md's author's note points at a
`p4old/README.md` that does not exist.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Справочник - это таблица, чьи строки входят в схему
2. Поле называется data_file, а собственная статья автора всё ещё пишет etl:
   file:
3. Пять правил и список таблиц, который их сужает
4. Где загрузчик ищет файл
5. Порядок загрузки: версия, затем внешние ключи, затем имя файла
6. Во что превращается строка файла и какая последовательность сдвигается
   после
7. Четыре написания NULL, а всё остальное попадает в оператор как есть
8. Две версии и один CSV: загрузка от начала до конца
9. clean удаляет по ключам из файла - и больше этого не делает ничто
10. Извлечение - это SELECT, а преобразование - это представление
11. Строка истории для файла данных опознаётся только по его имени
12. У загрузки данных есть план, и план спрашивает базу
13. Чего загрузчик не делает - словами самого проекта
14. Где рассуждение не работает
15. Что дальше
