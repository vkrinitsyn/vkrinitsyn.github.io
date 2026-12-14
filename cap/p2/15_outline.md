---
published: false
---

# 2.15 Server functions and schema version requirements - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 20 K characters across 14 sections; the sources are thin for a
chapter this size.

## The sections

1. **What a server function depends on in the schema it reads**
   A server function is Python in a row of `rppd_function`, deployed by an
   UPDATE of its `code` column rather than by a release, and its body reaches
   tables through `DB` - so a column it reads is a dependency nothing in the
   deploy path knows about; from `rppd/README.md` §§Overall architecture,
   Usage, Python samples and the `update rppd_function set code = ... where id
   = 12` line at `rppd/README.md`:295. Shipped.

2. **Two columns, because a version orders and a tag only identifies**
   `min_schema_version` is the lowest sge version the body runs against and
   compares as an ordering, `schema_git_tag` is the exact revision it was
   written against, and the reason is one line of `rppd/rppd/rppd.yaml` lines
   224-241 - a repeatable `R__name.sql` can differ in content inside one
   version, so a version number cannot say which R ran; with the script-kind
   table in `yt-cluster/sge_worker.md` §4 and `sge/README.md` §Schema files.
   Shipped as columns.

3. **`required_version`: NULL, V, R, B - and the sentence printed next to the
   table**
   The four-value table of what a deploy must meet, and the sentence above it
   that decides the chapter - rppd keeps these columns and reads none of them,
   so forcing them is up to the deploy: `rppd/README.md` lines 301-312,
   blunter in `rppd/release-notes/0.2.19.md` ('stored only') and in the column
   comment at `rppd/rppd-pg-c/pg_setup.sql`:107 ('rppd only keeps this
   column'). Shipped; read by nothing.

4. **The gate the table definition describes, and the gate the code does not
   have**
   `rppd/rppd/rppd.yaml` §[rppd-git] states a complete enforcement contract
   for `min_schema_version` - checked against what the whole cluster has
   deployed before install, unmet means not installed with the reason in
   `error` - and no code implements it: the three names are absent from
   `OPTIONAL_FN_COLUMNS` and `select_fn` in `rppd/rppd/src/rd_fn.rs` lines
   30-62, and a completed search of `sge/`, `schema_guard/` and every `.rs`
   under `rppd/` finds them only in documents, the YAML and the extension
   script. Design, stated as such.

5. **A gate of exactly this shape that is built: the `runtime` column**
   `rppd_function.runtime` is the worked precedent for what a version gate
   would do - a row asking for a runtime this build lacks is held back and not
   loaded, RPPD-E175 or E176 goes to `error`, only that reason of rppd's own
   is cleared when the row loads, and the master role moves to a host that has
   the runtimes the rows ask for; from `rppd/monty.md` §The runtime per
   function, `rppd/version.md`, the E175/E176 write-and-clear statements in
   `rppd/rppd/src/rd_config.rs` and `rppd/README.md` §Runtime. Shipped.

6. **`test(level)` runs on a deploy, and it refuses nothing**
   The one check that does fire on a deploy: `test_level` set and
   `test_timestamp` NULL runs the code's definitions and then `test(level)` on
   the master, so a query that would fail against the deployed schema can be
   caught - but a failure is a `rppd_function_log` row, `test_timestamp` is
   stamped anyway and the function is not held back; from `rppd/README.md`
   §Test a function lines 255-300 with the module header and
   `STAMP_TEST`/`TEST_STILL_DUE` in `rppd/rppd/src/rd_test.rs`. Shipped: it
   detects a mismatch and does not refuse one.

7. **While a roll is open there is no one cluster version to compare against**
   Merged from the baseline's two sections and cut to what this chapter needs:
   each node's `sge_history` holds that node's part of a roll only
   (`sge/src/hl_table.yaml`), the cluster-wide answer is reachable only by
   asking - `yt_info('E')`'s `sge` row, or a `yt:plan`/`yt:snapshot` row that
   polls every node and ends `yt:same` or `yt:differs <nodes>`
   (`yt-cluster/sge_worker.md` §§5, 7) - so a gate honouring 'what the whole
   cluster has deployed' would have to take the minimum across nodes and
   nothing computes that number. Derived. The mixed window itself stays with
   chapters 12-14, and node-against-node compatibility is handed to the
   reserved compatibility chapter per `p2/00_rollout.md` ruling 1.

8. **Expand, deploy code, contract - where a function's deploy sits in the
   three rolls**
   Step 2 of expand/contract - 'the adaptive code must be deployed before the
   migration, never with it' - is an UPDATE of `rppd_function.code` when the
   code is a server function, and `min_schema_version` is exactly the ordering
   that would stop step 2 landing before step 1 on a node that has not got
   there yet; from `yt-cluster/sge_worker.md` §6 Expand / contract and the
   same warning in `sge/README.md` §YT Cluster. The sequence is chapter 12's;
   this chapter only places the function deploy in it.

9. **rppd's own tables are deployed by SchemaGuard, which is why a missing
   column does not stop it**
   The product's own instance of the rule: `rppd.yaml` is the single
   definition applied to an existing install at startup - missing columns and
   tables added, nothing dropped, a destructive difference skipped
   (`rppd/README.md` §Schema) - and the loader substitutes a default for each
   of seventeen optional columns (`rppd/rppd/src/rd_fn.rs`), so an install
   without `runtime` runs every function on CPython and one without the test
   pair runs no test; the CREATE-only extension script says in its own header
   at `rppd/rppd-pg-c/pg_setup.sql`:10 that this is how `source_git*`,
   `min_schema_version` and `schema_git_tag` came to be missing from some
   installs.

10. **Four tags, two repositories**
    `rppd_function.script_tag` is the commit the current body was installed
    from, written by the cluster; `source_git*` names the repository the body
    comes from and is columns only, read by no code in `rppd/rppd/src`;
    `schema_git_tag` is a revision of the schema repository, not the code's;
    and `sge_history.script_tag` is the revision that produced this database -
    from `rppd/rppd/rppd.yaml` §[rppd-git], `yt-cluster/sge_worker.md` §3 From
    git and `sge/src/hl_table.yaml`. Two repositories, four tags, and reading
    one as the other is the mistake this chapter exists to prevent.

11. **The check is a process requirement, not a feature**
    NEW, and the author's own statement that the next section was missing:
    `p4old/06-migrating-from-flyway-and-liquibase.md` §Правильный CI/CD point
    5 says that even when the application ships its own scripts you still need
    execution tracking *and* a check that the application code matches the
    database version, resting on the same section's point 1 - schema-change
    code is kept out of the application - which a server function inverts,
    since its body lives in a row beside the schema it reads. Asserted /
    design, the author's own, undated and pre-cluster, naming the product РБ
    where the book prints sge; the four-stage deploy the article frames it in
    (`База -> проверка базы -> приложение -> проверка приложения`) is chapter
    12's or the reserved restriction chapter's, per `p2/00_rollout.md` ruling
    2, and is referenced here, not claimed.

12. **What a deploy has to check today, because nothing else will**
    The procedure that satisfies the previous section's requirement with what
    exists, assembled and labelled derived: ask every node with a `yt:plan` or
    snapshot row and take the lowest version and the common `script_tag`
    (`yt-cluster/sge_worker.md` §7 Comparing every node), compare those
    against the function's two columns in SQL before the UPDATE of `code`, set
    `test_level` so the shape is exercised on the master (`rppd/README.md`
    §§What a function requires, Test a function), and keep the table's GRANTs
    as the boundary of who may write any of it (`rppd/rppd/rppd.yaml`, the
    `secret_names` GRANT note) - the article's point 2, credentials out of the
    application, being the same boundary argued at process level.

13. **Where the argument fails**
    Concedes: the declaration is a design with no enforcement;
    `rppd/monty.md`:75 says a row is held back 'as an unmet
    `min_schema_version` is today', which `rppd/README.md` and the loader's
    own column list contradict, and the book cannot settle which document is
    current without the author; a now-completed search of `yt-cluster-lite/tests/`
    finds the three names in no test; no error code is reserved for an unmet
    schema requirement; `source_git*` is stored only as well; article 06
    states the requirement and names no mechanism, no version grammar and no
    failure behaviour; and no source says what happens to a function already
    running when a roll changes its table underneath it. Pillar 19 is dropped
    here under `p2/00_outline.md`'s ruling that 2.17 owns it as status and
    2.11 as the rule's limit.

14. **What follows**
    Chapter 16 takes one declaration to PostgreSQL, MySQL and SQLite and
    states the limits of that; chapter 17 separates what the migration tests
    proved from the per-node execution loop and the secret store that are not
    wired, and these columns belong on the second list; the reserved
    compatibility chapter takes node-against-node, which this chapter hands
    it. From the plan's rows for 16 and 17, `yt-cluster/sge_worker.md` §10 Not
    built and `p2/00_rollout.md` ruling 1.

## What no source provides

- No check anywhere, and this is now settled rather than untested: the
  baseline's grep of `yt-cluster-lite/tests/` had timed out; re-run to completion,
  the only hit for `min_schema_version`/`required_version`/`schema_git_tag` in
  that tree is `.cocoindex_code/target_sqlite.db`, a code-index artifact, so
  no test exercises the columns.
- No comparison rule for a version string. `min_schema_version` is
  `varchar(80)` and no source states how sge orders two version strings (`1.4`
  against `1.10`, a version with a suffix), so the chapter cannot say what
  'lowest' means precisely.
- No mechanism by which rppd could read another node's schema version:
  `sge_history` is per node, rppd has one database connection, and the only
  cross-node reads documented (ytserv's gRPC `sge` call, the
  `yt:plan`/`yt:snapshot` rows) are not shown to be used by rppd.
- No error code or column reserved for an unmet schema requirement. The
  hold-back machinery exists but its reserved reasons are RPPD-E175 and E176
  (runtime only), and `error` is explicitly never overwritten nor cleared, so
  where a version refusal would be written is unstated.
- No worked example anywhere of a function row with these columns set, so step
  3 has nothing to lift and would have to write an illustrative one.
- Who would run the gate is unspecified: rppd's master is not the cluster
  leader, while a roll is driven by ytserv's worker, and no source says which
  process owns the check.
- Nothing on a function already loaded when the schema moves - the sources
  cover install-time requirements only.
- No statement of what a function should do when it finds the old shape:
  whether a server function is expected to be schema-adaptive in the sense of
  `sge_worker.md` §6(2), and with what idiom.
- Article 06 closes only the 'why' half of section 11. It states the
  requirement and supplies no mechanism, no version grammar, no failure
  behaviour and no date, and it predates the cluster, so it cannot be cited
  for how the check works or for anything per-node.
- Ownership of the article's four-stage deploy gate (`p2/00_rollout.md` ruling
  2) is unresolved between chapter 12's bullet 11 and the reserved restriction
  chapter. Section 11 references it and must not keep it if that ruling lands
  elsewhere.

## In the contract, in no source read

- 'What refuses a mismatch' - the plan's thesis's second half. Article 06 now
  gives the author's own statement that such a check is *required*, which is
  new, but no source read shows any refusal on a schema-version mismatch:
  `rppd/README.md` says rppd reads none of the columns and
  `release-notes/0.2.19.md` says `required_version` is stored only. The
  chapter can publish the declaration, the requirement, the intended contract
  as design and the one built gate of the same shape (`runtime`); it cannot
  deliver a refusal that exists.
- `sge_worker.md`, the plan's second named source for this chapter, contains
  nothing about rppd functions or schema version requirements - one incidental
  mention of 'as with an rppd job'. It supports the roll, the version, the
  history table and the mixed-schema rule, which chapters 12-14 own.
- `rppd.yaml`'s 'checked against what the WHOLE cluster has deployed before
  install': no source names a mechanism by which the whole cluster's deployed
  version is read, and no code implements the check. It is a column
  description, not a behaviour.
- `monty.md`'s 'as an unmet `min_schema_version` is today' asserts the gate is
  live and is contradicted by `README.md` and the loader's column list. The
  book asserts neither reading; it goes to the verification queue as a
  question about which document is current.
- A function body loaded from git (`source_git`, `source_git_ref`,
  `source_git_dir`, `source_git_file`, `source_git_depth`): declared in
  `rppd.yaml`, absent from `rppd/rppd/src` entirely, so the chapter may name
  the columns but must not describe a git-sourced body as something that
  happens.
- Pillar 19's 'each migration is ordered against ordinary writes on every
  node' - unsupported for the shipped integration (`sge_worker.md` §10) and,
  per `p2/00_outline.md`, not this chapter's to raise; dropped from section 13
  in this pass rather than restated.
- Nothing in article 06 supports a cluster claim of any kind. Its CI/CD
  argument is single-database and single-application, and its stale items (the
  `rdbm` binary name, `Sxxx.sql` unsupported, 'out of order execution by
  default is ON', the two dead Docker links) are not used and must not be
  printed as current.

## On the sources

The claimed gain is real: `p4old/06-migrating-from-flyway-and-liquibase.md`
§Правильный CI/CD point 5 does say that execution tracking plus a check of
application code against database version is required even when the
application ships its own scripts, and `p2/00_rollout.md` lines 181-186 and
its ruling 1 already assign that axis to this chapter - so bullet 12's
procedure stops being pure inference and becomes the author's stated
requirement implemented with what exists, which is the one thing it lacked. It
changed little else: 14 sections still, with the baseline's §§7-8 merged (the
mixed window stays with 12-14, node-against-node handed to the reserved
compatibility chapter) to make room, pillar 19 dropped under `00_outline.md`'s
ruling, and the 'no test covers these columns' gap upgraded from untested to
settled by a completed search of `yt-cluster-lite/tests/`. I refused four things:
the article is undated and pre-cluster, so I did not call it a dated position
and tagged it asserted/design naming РБ mapped forward to sge; I did not take
its four-stage deploy gate, whose owner `00_rollout.md` ruling 2 leaves open;
I did not take article 03's version-and-ticket comment convention or its
checksum-wipe re-deploy, which `00_rollout.md` hands to the reserved
compatibility and incompatibility chapters; and the article supplies no
mechanism, so the chapter's verdict is unchanged - still thin at ~19.5 K, and
`00_outline.md`'s recommendation to fold it into 2.11 still stands.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Чем серверная функция зависит от схемы, которую читает
2. Две колонки: версия упорядочивает, а тег только опознаёт
3. `required_version`: NULL, V, R, B - и фраза, напечатанная рядом с таблицей
4. Проверка описана в определении таблицы, но её нет в коде
5. Проверка точно такой же формы, которая построена: колонка `runtime`
6. `test(level)` выполняется при деплое и ничего не запрещает
7. Пока раскат открыт, у кластера нет одной версии схемы для сравнения
8. Expand, деплой кода, contract: где здесь деплой функции
9. Свои таблицы rppd раскатывает SchemaGuard - поэтому отсутствующая колонка
   его не останавливает
10. Четыре тега, два репозитория
11. Проверка - требование процесса, а не функция продукта
12. Что обязан проверить деплой сегодня - больше это делать некому
13. Где этот довод не работает
14. Что дальше
