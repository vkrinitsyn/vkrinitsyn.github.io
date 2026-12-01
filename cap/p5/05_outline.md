---
published: false
---

# 5.05 Configuration as rows, edited safely - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 22 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **The editable unit is one cell of one row**
   Everything an operator changes is the `value` text of a `(module, name)`
   row in one database's config table: one of the module letters ytserv reads
   (`SCNKZGAJXYBMUF`), a name of at most 80 characters, and a text value that
   may be a scalar setting, a JSON object or list, a sealed secret or a base64
   protobuf - `yt-cluster/combined-config.md` ("Module letters", the natural
   key D6), `yt-cluster/ytctl/src/tui/db.rs` (`CONFIG_MODULES`,
   `ConfigTableRow`, `fetch_config_rows`),
   `yt-cluster/ytserv/src/state/recovery.rs:112` (the `name` column is
   `varchar(80)`).

2. **The database states a cell's default and its help, and nothing about its
   type**
   `yt_info('D')`, `yt_info('h')` and `yt_help_with_defaults` give name,
   module, default and description only - no type, minimum, maximum or choices
   - so a "typed view" over a cell is typed by the editor, not by the catalog:
   `ytcluster_ui/nocode.md` §5 R1 and §1 ("no type, minimum, maximum or
   choices yet"), `yt-cluster/ytctl/src/tui/db.rs` (`fetch_defaults`,
   `fetch_help`, `with_defaults`), `ytcluster_ui/README.md` §TODO (the four
   queries an editor would read).

3. **What the editor refuses outright, and what it only asks about**
   `row_problem` and `pre_write_problem` refuse a module that is not one
   letter ytserv reads, an empty or over-80-character name, a name with a
   space, an empty value (a delete is `[d]`) and an add onto a row the editor
   already holds; A, M and Z carry an `edit_warning` the operator confirms,
   and every delete is confirmed - `yt-cluster/ytctl/src/tui/config_table.rs`
   with its own unit tests (`a_row_needs_a_module_letter_a_name_and_a_value`,
   `the_warning_comes_with_an_a_m_or_z_row_only`).

4. **A setting's scope decides which database the edit lands in**
   `setting_target` sends a Cluster setting to the catalog's `C <name>`, a
   Node setting to `C <name>@<uuid>` in the catalog, a Database setting to
   that database's own config table, and refuses Runtime state and a name that
   names no setting; `row_scope_problem` is the same rule applied to a
   hand-typed row - `yt-cluster/ytctl/src/tui/db.rs` (`setting_target`),
   `.../config_table.rs` (`row_scope_problem` and its test),
   `yt-cluster/combined-config.md` (the scope table, phase 6's `[e]` in the
   Config view, built 2026-10-16).

5. **One scope rule, three places that enforce it**
   The same judgement runs in the TUI before a write, in `ytctl --config-lint`
   (exit 34 on a users database's misplaced row or a catalog C row that names
   no setting) and in ytserv itself, which refuses such a row at the trigger
   on the origin and leaves it written-but-unapplied when it arrives by apply
   - `yt-cluster/ytctl/src/actions/config_lint.rs` (its header states the
   rule), `yt-cluster/combined-config.md` (phase 3's `re_config_db`, phase 4,
   finding B4).

6. **A JSON cell opens as a table of paths**
   The sub-cell editor proper: one line per leaf with its path
   (`services[0].port`), an empty object or list a leaf of its own, `e` edits
   a value, `a` adds a path, `d` removes one, `w` writes the whole value back
   as compact JSON, and a typed value is read as JSON when it parses and as a
   string otherwise - `yt-cluster/ytctl/src/tui/json_value.rs` (`leaves`,
   `render_path`, `parse_path`, `value_of`, `JsonPopup`), the editor
   `ytcluster_ui/nocode.md` §5.1 names as the one to bring to the web.

7. **Two refusals that make the write-back safe**
   `w` refuses a write that would rewrite the text the popup opened with
   (duplicate keys, a number written another way - defect L14) and a write
   onto a row whose stored value changed since the popup opened, a row that is
   gone counted as changed (L15): compare-and-refuse rather than
   last-write-wins - `yt-cluster/ytctl/src/tui/json_value.rs`
   (`rewrite_problem`, `stored_changed`, `write_json`, `stored_row_value`) and
   the two tests named for those tags.

8. **A sealed cell is opened, edited and sealed again**
   Module K alone is sealed, in ytserv's own form (`openssl enc -aes-256-cbc
   -pbkdf2 -iter 100000`, the app key's hex as the passphrase); the S4 defect
   of 2026-11-09 - the popup showed the ciphertext and a save sealed it a
   second time, a secret typed in the plain row popup was stored unsealed, and
   the value was echoed to the status line and the log - is fixed point by
   point with tests, a K row that does not open with this key is refused
   before its popup, and `t` (the value as text) is refused for a K row -
   `yt-cluster/ytctl/src/tui/openssl_enc.rs`, `.../config_table.rs`
   (`stored_value`, `shown_value`), `.../json_value.rs` (`is_sealed`, the `t`
   key).

9. **On a synced config table, the write comes from the leader**
   The write is one upsert or delete on the row's own `(module, name)`; on a
   synced table a member refuses it and the status line says to write from the
   leader; from there the row travels like any replicated row - the
   `yt_synchronize` trigger with its database, the leader gate for the CFGLC
   modules, then `re_config` - `yt-cluster/ytctl/src/tui/db.rs`
   (`write_config_row`, `write_setting`), `.../config_table.rs`
   (`write_config_row`'s error text), `yt-cluster/combined-config.md` ("How a
   config write travels today", "Leader-only modules across databases").

10. **An empty value is a delete, and a delete is a fall-back**
    Clearing a cell removes the row and the setting resolves again down the
    chain (table row, database override, per-node row, catalog, compiled
    default), which is why the stored cell and the effective value are two
    different questions: `yt_info('c:<name>')` returns the effective value,
    its source and every layer, while the `yt_config_effective` view exists in
    the extension script, parses, and has never been run -
    `yt-cluster/ytctl/src/tui/db.rs` (`write_setting`, `fetch_setting`,
    `setting_row`, `fetch_effective`), `yt-cluster/combined-config.md` (D12,
    "The combination rule").

11. **The same editor in the browser is not built**
    Status, stated: yui ships a read-only grid of the nodes' configs and
    writes exactly eleven fields of one table's sync config while reading none
    of them back; the config table editor, the JSON value editor, the function
    form and the databases view are vue-plan phase 7, "Not started", and
    nocode's P2 - `ytcluster_ui/vue-plan.md` §3 (the feature-gap table) and §5
    (the phase table), `ytcluster_ui/src/ytc/tabl.rs` (`TableConfigRequest`,
    ten fields plus `cluster_commit`), `ytcluster_ui/nocode.md` §§1, 6.2,
    `ytcluster_ui/TODO.txt` `[apps]` item 6 ("the yt_config editor (TUI
    [cfgedit]) as the first application from config").

12. **The planned cell views, by what the cell holds**
    Design: a form field's `view` - `image`, `pdf`, `blob` identified by its
    first bytes, `encrypted` (shown as `****`, revealed only to a level that
    reaches the field's `reveal` action, decrypted on yui's server so the key
    never reaches the browser), `json as: table` or `json form: <name>` whose
    `$ref` resolves from `yt_nc_form` with no cycles and a depth limit - with
    the serving rules that go with them (content type, `nosniff`, a sandboxed
    frame, a size limit, SVG as a download only, an S3-backed column read
    through ytserv by an API still to add) - `ytcluster_ui/nocode.md` §5.1 and
    R8.

13. **The operator's own config is one cell too, and the save that used to
    lose four fields**
    The row ytctl and yui share is a whole sealed JSON document in one cell:
    `YTC2 | version | nonce | ciphertext`, AES-256-GCM with the instance row
    and the version as additional data, a keyed HMAC checksum, each save
    raising the version and an older copy refused as a rollback; and
    vue-plan's severe finding F1 - a web save dropping ytctl's
    `monitor_sample_sec`, `environment`, `pg_port` and `is_self` under the
    older ECB blob - is closed by each side keeping the other's unknown fields
    - `yt-cluster/ytctl/src/tui/model.rs` `[ytcc2]`,
    `ytcluster_ui/src/ytc/config.rs` `[ytcc2]`, `ytcluster_ui/vue-plan.md`
    §§4.1, 4.3, 7 (F1), `ytcluster_ui/README.md` §"One config with ytctl's
    TUI".

14. **Where the argument fails**
    The real concessions: nothing in the system declares a setting's type,
    range or choices, so "typed" means JSON-shaped guessing in `value_of` and
    the first real validator is ytserv at load; the built editor's only access
    check is the app key, with LABAC on forms and fields still design (R4,
    open decision D8); the tests are unit tests only and the cross-database
    end-to-end checks are written and not run; `yt_config_effective` has never
    run and a node installed before it has no such view; a K cell is sealed
    under one app key for the whole instance; and the editor that exists is a
    terminal popup, which is the opposite of what this part's title promises -
    `.../config_table_cov_test.rs`, `.../json_value_cov_test.rs`,
    `yt-cluster/combined-config.md` (phases 3, 6, 7 status),
    `ytcluster_ui/nocode.md` §5 R4 and §6.4 D8, `ytcluster_ui/vue-plan.md`
    §4.2.

15. **What follows**
    Chapter 06 turns from how a cell is changed safely to which cells an
    operator must set at all - the minimum configuration and the defaults that
    should not be changed casually - and chapter 07 takes up the no-code base
    this chapter's planned renderers depend on: `cap/PLAN.md` §4 Part 5 rows
    06 and 07, `yt-cluster/combined-config.md`.

## What no source provides

- No screenshot, wireframe or transcript of any config editor exists in any
  repository. Part 5 promises real UI screenshots and the plan's figure family
  lists "the sub-cell editor"; the only built editor is a ratatui popup nobody
  has captured, and the chapter will have to carry hand-drawn SVG or nothing.
- No measurement of anything in this chapter: no timing, no count of edits
  made through the TUI against psql, no operator-error data. Nothing here can
  be tagged measured, unlike Part 1's chapters.
- No end-to-end test of the editor itself. Coverage is unit only
  (`config_table_cov_test.rs`, `json_value_cov_test.rs`);
  `topology/25_cross_db.sh` checks 8-12 and `26_combined_cfg.sh` cover the
  cluster side of a config write and were written, not run, and nocode's
  `nocode/` suite (phase T) is planned.
- No source states what a type declaration would look like if it existed. R1's
  `query` metadata source and the optional "type, range and choices in
  `yt_info('H')`'s rows" are one line of plan each, so the chapter cannot show
  a typed field end to end.
- Nothing describes two operators editing the same cell on two nodes of a
  synced config table at once. The L15 check is per-process and per-row
  against the table it reads; the only cluster-level statement is "write from
  the leader".
- No source gives the config table's shipped DDL in one place: the column
  widths are reconstructed from a comment in `ytserv/src/state/recovery.rs`
  and from `ytctl` test fixtures (one of which creates `name varchar(250)`),
  while the real `CREATE TABLE IF NOT EXISTS` lives in the extension script
  (`ytpgc/yt_cluster--<version>.sql`), which is not in the checkout read here.
- No per-node comparison view exists for config cells.
  `ytcluster_ui/README.md` §TODO asks for "per node, with compare to cluster,
  previous and defaults values"; nothing implements previous values, so the
  chapter cannot describe an undo or a diff.

## In the contract, in no source read

- The thesis's "sub-cell editor" as a yui feature. No such editor exists in
  yui - not in `web/`, not in its Rust API: `vue-plan.md` phase 7 is "Not
  started" and nocode's P2 is design. The built sub-cell editor is ytctl's
  `json_value.rs`, and `nocode.md` opens by saying the no-code UI is yui's web
  only and that ytctl's TUI "gets none of it". The chapter must either be
  about the terminal editor with the web as plan, or the plan row is
  overstated.
- "Typed". No type information exists anywhere in the sources (R1 says so
  explicitly); the built editor infers JSON shape in `value_of` and checks a
  module letter, a name and emptiness. A chapter claiming a typed view over a
  cell would have to invent the type system.
- Most of `nocode.md` §5.1 applied to `yt_config`. Image, PDF, blob and
  S3-backed cells are form fields over application tables with `bytea`
  columns; the config table's value column is text, so only `view: json, as:
  table` and, through module K, `view: encrypted` are traceable to a
  `yt_config` cell. §5.1 is the plan's named source for this chapter and it is
  mostly about a different table.
- Reading an encrypted cell's value by LABAC level in any built code. The
  `reveal` action, the level check on submit and the server-side decryption
  are design (R4, R8); the built editor opens a K row with the instance's app
  key and has no notion of a user at all.
- A cell backed by S3 (`move`/`quick` mode) being read in the editor:
  `nocode.md` §5.1 says the cell is read from S3 "through ytserv (an API to
  add)" - not built.
- A per-table cluster-config panel beside the editor (R6). It is design; yui
  writes eleven `CfgTabl` fields over its own endpoint and reads none, and
  ytctl's A-row editor shows no `yt_info('a:')` provenance.

## On the sources

Read, all absolute: cap/PLAN.md (§2 editorial rules, §3 \"Where the source
material is\" and the source-volume table, §4 Part 5 table and verbatim
outline, §5-6 example and figure rules); cap/p5/00-part.md,
p5/05-configuration-as-rows-edited-safely.md, p5/05_status.md, ru/p5/05-*.md
(the Russian contract wording "редактор подъячейки");
p1/16-consistency-as-configuration.md and ru/p1/16 (house style and the
Russian section-title register); p4/01-the-glue-moved-into-the-database.md
(the "publish each subsystem's real contract" frame).  The plan's `nocode.md`
is ytcluster_ui/nocode.md (34.5 K, 2026-11-25; §5.1 itself is only about 3.5 K
and is the plan's single named source for this chapter). Also read in that
repo: README.md (7.8 K - the real one, with the Vue-in-binary, service,
`--sso` and "One config with ytctl's TUI" sections), TODO.txt (`[apps]`,
`[nocode]`, `[flows]`), vue-plan.md (52 K; §3 feature gap, §4 auth/config
model and F1, §5 phase table, §6 JSON shapes), src/ytc/tabl.rs
(`TableConfigRequest`), src/ytc/config.rs (`[ytcc2]`,
`DEFAULT_CFG_SCHEMA_TABLE_NAME`), src/main.rs (`DEFAULT_TABLE_NAME =
"ytcc_cfg"`), version.md (0.4.0).  The chapter's real ground truth for a
working editor is code, not prose: yt-cluster/ytctl/src/tui/config_table.rs
(495 lines, the `[cfgedit]` editor), json_value.rs (711 lines, the `[json]`
sub-cell editor), db.rs (`CONFIG_MODULES`, `ConfigTableRow`,
`fetch_config_rows/defaults/help/setting`, `setting_target`, `write_setting`,
`write_config_row`), openssl_enc.rs (`[kcrypt]`), model.rs (`[ytcc2]`),
features.rs, plus yt-cluster/ytctl/src/actions/config_lint.rs and
server_config.rs, and yt-cluster/combined-config.md (89 K: terms, module
letters, the write path, findings B1-B12, the scope table and combination
rule, `yt_info`, ytctl changes, tests, phase logs 3/4/6/7/8, D12). Pillars 22
and 25 read at vkrinitsyn.github.io/yt/pillars.md.  Named-source notes: the
plan's row cites `nocode.md §5.1` only, which cannot carry the chapter alone -
the sections above lean on ytctl's shipped editors, which §5.1 itself points
at ("ytctl's `[json]` editor brought to the web"). `health.md` and `alerts.md`
(chapter 04's sources) were not needed here. The config table's shipped DDL
was not found in this checkout: ytpgc/ holds only src/, and the `CREATE TABLE
IF NOT EXISTS` is in the extension script referenced from
ytctl/src/actions/server_config.rs:32; the `varchar(80)` name width comes from
a comment in ytserv/src/state/recovery.rs:112. Two defect classes are dated
and fixed with tests on 2026-11-09 (S4, W9, L14, L15) and the ytcc2 format is
an owner's pick of 2026-11-26, so both are current rather than historical;
vue-plan.md's F1 description of the blob (AES-256 ECB, SHA3-512) is superseded
by ytcc2 in both binaries, and the field-loss half of F1 is closed by the
unknown-field catch-all in ytcluster_ui/src/ytc/config.rs.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Единица правки - одна ячейка одной строки
2. База сообщает значение по умолчанию и подсказку - и ничего о типе
3. Что редактор отклоняет сразу, а о чём только переспрашивает
4. Область действия настройки решает, в какую базу попадёт правка
5. Одно правило области действия, три места, где оно применяется
6. JSON-ячейка открывается таблицей путей
7. Два отказа, которые делают обратную запись безопасной
8. Запечатанная ячейка открывается, правится и запечатывается снова
9. В синхронизируемую таблицу конфигурации пишет лидер
10. Пустое значение - это удаление, а удаление - это откат к следующему слою
11. В браузере того же редактора пока нет
12. Запланированные представления ячейки - по её содержимому
13. Конфигурация самого оператора - тоже одна ячейка, и сохранение, которое
    теряло четыре поля
14. Где довод не работает
15. Что дальше
