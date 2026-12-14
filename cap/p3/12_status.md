---
published: false
---

# 3.12 Declaring levels in the schema - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Runs read for steps 3 and 4: the nightly's `deps` run `20261204-050027`
(`logs/20261204-050027/deps.log`: Schema Guard's crate 208 passed, `sge` 150
and 10, library and binary tests only); Schema Guard's `ci` workflow run
`46926610278` (2026-12-02, the commit tagged `v2.6.1`, PostgreSQL 18 installed
in the job: `tests/labac_rls.rs` 9 passed in each of its three jobs); `sge`'s
`e2e` workflow run `47284153669` (2026-12-04, PostgreSQL 16 installed in the
job: `tests::migration_options_security` and
`tests::a_schema_files_security_is_deployed` passed). The rows citing
`tests/labac_rls.rs` and `sge/src/lib.rs` rest on the last two. No run of
`yt-cluster-lite/tests/labac/` is recorded anywhere (as `19_status.md`), so no row
resting on the fixture alone is **tested**.

| Claim | Status |
|---|---|
| A table's row access is one `security` key in the schema YAML; a table without it is untouched | **shipped** - `schema_guard/README.md` §Row access; `schema_guard/src/schema.yaml` (the `security` entry); `schema_guard/release-notes/2.5.0.md` §New |
| The key holds `schemaPath`, `alias`, `softDelete`; softDelete: an UPDATE that sets it or touches a marked row needs the soft-delete values | **shipped** - `schema_guard/README.md` §Row access (`softDelete` bullet) |
| The actions and their levels (select 1 .. ddl 6) are signon's, no part of a table | **shipped** - `schema_guard/README.md` §Row access first paragraph |
| A declaration travels into a plan, a deploy and a dump read back | **shipped** - `schema_guard/release-notes/2.5.0.md` §New (loader); `sge/release-notes/2.5.0.md` (snapshot) |
| A path: `schema.table.column` steps, `table.column` in the table's schema, the first step may be the column alone; each step's column leads to the next table by its one-column PK; the last column is the entity | **tested** - `schema_guard/README.md` §Row access; `schema_guard/src/labac_test.rs` `a_path_of_joins_and_the_alias_a_name`, `a_schema_yaml_builds_the_proper_paths` |
| The condition is generated (ids comparison, EXISTS over hops); join keys read from the catalog when policies are made; nothing of them stored | **shipped** - `schema_guard/README.md` §Row access ("whose keys come from the catalog at that moment (nothing of them is stored)") |
| A path can express only belonging through joins; every place turns it into the same condition | **derived** - from the path's definition, `schema_guard/README.md` §Row access |
| Alias said once by the defining table, defaulting to the column name; taken by reaching tables whatever their order; a contradicting one refused under either mode; a changed alias carried to registry rows and policies; a path to an undefined entity takes the alias it says, else the last column's name | **tested** - `schema_guard/README.md` §Row access (`alias` bullet and "A defining table whose alias changes ..."); `schema_guard/tests/labac_rls.rs` `an_alias_is_the_entitys_across_files`, `an_alias_against_its_entitys_in_one_file` |
| The projects/`code`/`project` example | **shipped** - `schema_guard/README.md` §Row access first YAML block |
| Through sge a table declared above its entity takes the entity's alias | **tested** - `sge/src/lib.rs` `a_schema_files_security_is_deployed` |
| `schemaPath` as a map: `dml` the attribute path, every other name a level; the list the short form of `dml` alone; `dml` may be left out, then no `alias` or `softDelete` | **tested** - `schema_guard/README.md` §Row access; `schema_guard/release-notes/2.5.0.md` §New; `schema_guard/src/labac_test.rs` `levels_are_read_and_checked` |
| A level's path is the row's own column or hops to one | **shipped** - `schema_guard/README.md` §Row access |
| The fixture's four shapes (projects, docs, tasks, notices) | **shipped** - read from the committed `yt-cluster-lite/tests/labac/schema.yaml`; `yt-cluster-lite/tests/labac/README.md` §What the checks show (the fixture has no recorded run) |
| A level's name is letters, digits, underscores; every step a plain name | **tested** - `schema_guard/src/labac_test.rs` `levels_are_read_and_checked` ("a level's name is letters", "plain names") |
| Level ANDed with dml; every declared level applies (no review level, no document); level 0 reaches nothing; NULL counts as 0; a row whose level path reaches no row is reached by nobody, the every-department reader included | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level`; `schema_guard/README.md` §Row access |
| INSERT above the writer's level or into another department refused; UPDATE may not raise above, nor lower a row above, the writer's level | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` |
| A level's column must be an integer type, said by name before any SQL | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` ("must be an integer column"); `schema_guard/README.md` §Row access ("a level's column is a whole number") |
| The rewrite applies the same level rules | **shipped** - `ytproxy/README.md` "The lsr rewrite", per chapter 11 (`11_status.md`) |
| A writer cannot hide a row by raising it, or declassify one it could not read | **derived** - from the write checks above |
| Hidden parent: a row following a path through another declared table is reached only when that row is readable, for department and levels incl. ones the follower does not declare; also for a person with the action on every resource | **tested** - `schema_guard/README.md` §Row access ("A hidden parent denies"); `schema_guard/release-notes/2.5.0.md` §New; `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` (tasks) |
| Member at 2 sees the task of a project at 2, not at 3; no level, no task | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` |
| The every-resource choice sits inside the path's existence check | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` (comment on the hidden parent) |
| PostgreSQL applies a table's policies to a policy reading it | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` (tasks), `ci` run `46926610278`; `schema_guard/README.md` §Row access |
| The rewrite reproduces it; end to end in both modes | **asserted** - `yt-cluster-lite/tests/labac/README.md` §What the checks show, with no recorded run; the rewrite's own tests are chapter 11's |
| Leaving a level off a child does not make its rows more visible than the parent's | **derived** - from the hidden-parent rule |
| No table key for the mode; three modes per deploy: off default, rewrite registers with no policy and takes earlier policies off, RLS enables and forces with a policy per action | **tested** - `schema_guard/README.md` §Row access ("The deploy's mode"); `schema_guard/tests/labac_rls.rs` `the_deploys_options_decide`; `schema_guard/src/labac_test.rs` `the_deploys_mode_over_the_declaration` |
| A mode read from text: two words, any case; anything else off | **tested** - `schema_guard/src/labac_test.rs` `the_deploys_mode_over_the_declaration` |
| sge takes the mode from its migration options `security=lsr`/`security=rls`, any case; not said or `off` deploys nothing; a non-mode word is off | **tested** - `sge/src/lib.rs` `migration_options_security`, `a_schema_files_security_is_deployed`, `deps` run `20261204-050027` and `e2e` run `47284153669` |
| On a YT cluster the options are one row of `yt_config`; a non-mode word is said in the log | **shipped** - `sge/README.md` §YT Cluster; `sge/release-notes/2.5.0.md` §New (the test hands the word back for the log; the log line itself is not asserted) |
| One file deployed twice: 4 registered with 0 policies under the rewrite; 4 registered with RLS forced on each under RLS | **asserted** - `yt-cluster-lite/tests/labac/30_setup.sh` (the two `check` lines after the deploys), with no recorded run |
| A table's `data` rows go in with FORCE lifted wherever RLS is forced, also when this deploy takes it off, which it does after the rows | **tested** - `schema_guard/README.md` §Row access; `schema_guard/tests/labac_rls.rs` `data_rows_when_rls_is_taken_off` |
| sge's test: deployed in the file's transaction and table by table; lsr registers only; off/non-word nothing | **tested** - `sge/src/lib.rs` `a_schema_files_security_is_deployed` |
| Under RLS the database tests a path; under the rewrite nothing in the database does | **shipped** - `schema_guard/README.md` §Row access (`Lsr(traversal)`, `Rls` bullets) |
| The checked rewrite variant: every step a column of a table of the file; one-column PK per hop; a declared FK on a hop's column points at the next table; aliases unique; a level's path checked the same way | **tested** - `schema_guard/README.md` §Row access; `schema_guard/src/labac_test.rs` `the_files_checks`, `a_levels_path_in_the_files_checks_and_recursion` |
| The unchecked variant for several files; the registry answers for an alias; text naming the rewrite mode selects the checked variant | **tested** - `schema_guard/README.md` §Row access; `schema_guard/src/labac_test.rs` `the_deploys_mode_over_the_declaration` (`lsr` -> `Lsr(true)`); `schema_guard/tests/labac_rls.rs` `an_alias_is_the_entitys_across_files` |
| sge deploys the unchecked variant; deploy the defining file first or say the alias | **shipped** - `sge/release-notes/2.5.0.md` §New (`security=lsr` bullet); `schema_guard/agent.md` (`security` option row) |
| A table-by-table deployer links before and deploys after; the one-call deploy does both | **shipped** - `schema_guard/release-notes/2.5.0.md` §New; `schema_guard/README.md` §Row access |
| Refused: a path back to its own table under RLS (tree, two tables reading each other), deployable under the rewrite; a level's path likewise | **tested** - `schema_guard/src/labac_test.rs` `a_tree_path_and_the_first_steps_schema`, `policies_recurse_through_another_table`, `a_levels_path_in_the_files_checks_and_recursion`; `schema_guard/tests/labac_rls.rs` `two_tables_reading_each_other` |
| Refused: a first step in another schema; a non-string step (one step fewer would define another entity) | **tested** - `schema_guard/src/labac_test.rs` `a_tree_path_and_the_first_steps_schema`, `a_step_that_is_no_string_is_refused` |
| Refused: a path with no step, a map with no name, a non-plain level name, `alias`/`softDelete` on levels alone | **tested** - `schema_guard/src/labac_test.rs` `levels_are_read_and_checked` |
| Refused by name: a mode key on the table, a level outside `schemaPath` | **tested** - `schema_guard/src/labac_test.rs` `a_declaration_is_read_and_checked`, `levels_are_read_and_checked` |
| Every name and step plain because each goes into DDL | **tested** - `schema_guard/src/labac_test.rs` `a_registry_row_before_the_endpoint_and_odd_names` ("they would go into DDL"), `levels_are_read_and_checked` |
| Recursion and alias checks also consult the registry | **tested** - `schema_guard/src/labac_test.rs` `policies_recurse_through_another_table` ("by the file or by the registry"); `schema_guard/tests/labac_rls.rs` `an_alias_is_the_entitys_across_files` |
| The SQL part installed once with its version stamp: the functions and the registry | **tested** - `schema_guard/README.md` §Row access; `schema_guard/src/labac_test.rs` `a_changed_mark_and_rls_off` ("the SQL carries its version") |
| Registry row: path, alias, entity, levels as a name-to-path map | **tested** - `schema_guard/src/labac_test.rs` `a_registry_row_reads_back`, `levels_in_the_policies_and_the_registry`; `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` (the levels JSON) |
| Policies made again only when the declaration changed | **tested** - `schema_guard/tests/labac_rls.rs` `rows_by_the_users_level` ("the same policies, not new ones") |
| The loader reads declarations from the registry; written as read (list for dml alone, map with levels); the mode never written; a snapshot writes declarations back | **tested** - `schema_guard/src/labac_test.rs` `a_declaration_is_written_as_it_is_read`; `schema_guard/release-notes/2.5.0.md` §New; `sge/release-notes/2.5.0.md` |
| A database an earlier Schema Guard deployed is read as it is | **tested** - `schema_guard/README.md` §Row access; `schema_guard/tests/labac_rls.rs` `a_registry_of_an_older_version` |
| ytserv keeps the schema map in etcd with each table's structure, PK, grants and `security`; ytproxy reads covered tables and join keys from it | **shipped** - `yt-cluster-lite/tests/labac/README.md` §Notes; `ytproxy/release-notes/0.2.0.md` (schema map, per `11_status.md`) |
| The fixture puts the map itself and asserts docs' `schemaPath` is the map of named paths | **asserted** - `yt-cluster-lite/tests/labac/30_setup.sh` ("docs in the map" check), with no recorded run; `README.md` §Notes |
| One statement of where values are, with no second copy maintained by hand | **derived** - from the registry, the loader and the schema map |
| Templates: `template: true` never created; `template: [name]` carries columns, triggers, grants | **shipped** - `sge/README.md` §Schema files |
| A template's declaration is each child's own; a step naming the template's table names the child's; children count as one definition; a path to a template said as that | **tested** - `schema_guard/README.md` §Row access; `schema_guard/src/labac_test.rs` `a_templates_children_are_one_definition`, `a_templates_path_naming_its_table`, `levels_are_read_and_checked` (a template's level) |
| The person's level, the ACL, resources, actions and scale are signon's; no YAML names them | **shipped** - `schema_guard/README.md` §Row access first paragraph; chapter 09 (`09_status.md`) |
| A declaration holds no key or token; the SQL part 2.6.1 deploys holds no key and reads the locked claims | **shipped** - `schema_guard/release-notes/2.6.0.md` §Changed; `2.6.1.md` (backward compatible, fixes only); `schema_guard/src/labac_test.rs` `no_role_is_granted_an_enter_function`; chapter 11 |
| A change of access is a signon change, a newly covered table a schema change; they meet in names | **derived** - from the division above |
| Encrypted column: bytea whatever its type, CHECK for an envelope, version column made when not declared | **tested** - `schema_guard/release-notes/2.6.0.md` §New; `schema_guard/src/schema.yaml` (`encrypted`); `schema_guard/src/labac_test.rs` `an_encrypted_column_and_the_label_admin` |
| Label columns (the first column of each security path) updated by ytproxy's admin role alone; other grantees by column | **tested** - `schema_guard/release-notes/2.6.0.md` §New; `schema_guard/src/schema.yaml` (`labelAdmin` comment); `schema_guard/src/labac_test.rs` `an_encrypted_column_and_the_label_admin` |
| 2.6.0 carried by the published 2.6.1 | **shipped** - `schema_guard/release-notes/2.6.1.md`; tags v2.6.0, v2.6.1; `schema_guard/version.md` |
| An envelope CHECK already there counts no change | **tested** - `labac_test.rs` `an_envelope_check_already_there_is_no_change`, `deps` run `20261204-050027` |
| The groups that encrypt columns are in signon 1.2.0 | **shipped** - crates.io lists `signon` 1.2.0, published 2026-11-29; `signon/release-notes/1.2.0.md` still says "Not published yet"; per `09_status.md`. Corrected from **design** |
| Nothing measured; no guidance on a level scale | **derived** - absence in every source read |
| No check compares declared level names with signon's; a name nobody holds is level 0 for all, the table shows no row | **derived** - `schema_guard/README.md` §Row access ("A user with no level of a name (0) reaches no row"); absence of a check in the sources |
| PostgreSQL only: sge's SQLite and MySQL builds carry none of the mode's helpers; the cross-vendor mapping doc does not list `security` | **shipped** - `sge/release-notes/2.5.1.md` §Fixed; `schema_guard/yaml.md` §Its source |
| A declaration rolls with its file; during a roll nodes differ; the backward-compatibility rule applies | **derived** - `sge/README.md` §YT Cluster (the warning); Part 2 chapters 11, 13 |
| Two test estates: the fixture deploys with its own host program on schema_guard_tokio 2.5, not sge | **shipped** - read from the scripts' text, the fixture having no recorded run: `yt-cluster-lite/tests/labac/30_setup.sh` (`hx deploy ... lsr|rls`); `yt-cluster-lite/tests/labac/README.md` (host builds on schema_guard_tokio 2.5) |
| 219 tests, 15 on a real PostgreSQL, 9 of the policies (2.5.0) | **shipped** - `schema_guard/release-notes/2.5.0.md` §Tested |

Outline points changed. Section 10's heading names the registry in words, not
the refused identifier. Section 12 drops "the key" from its heading: the SQL
part that ships holds no key, and the key once deployed into each database is
not described. Section 13 is **shipped**, not "built, not released": 2.6.1 is
published and carries 2.6.0. Rolling a declaration node by node is Part 2
chapter 13's shipped roll, not "planned"; the README of `sge` still calling it
planned is not mentioned.

Cut by the disclosure rules and not in the prose: the SQL part's function and
registry names, the key table and the entering function the 2.5 README still
lists, the old key names a declaration is refused by (described as "a mode key
on the table" and "a level outside `schemaPath`"), the mode type and its
variants, the cluster's migration-options row name, the etcd key layout, the
level name of the security access level, the label-admin and encrypted YAML
keys (not in the public README or release notes), `sge` 2.5.0's SQLite and
MySQL build failure, and the declaration's dated design history in
`schema_guard/agent.md`.
