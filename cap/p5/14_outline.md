---
published: false
---

# 5.14 Status and roadmap - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **The roadmap has a date, and so does this chapter**
   Settles that every status statement in Part 5 is a snapshot with a
   timestamp, because the source documents say so themselves:
   `ytcluster_ui/vue-plan.md` §0 opens "Written 2026-11-09 by a read-only
   analysis. Nothing was built, run, committed or changed except this file",
   and its own note of 2026-11-14 says the server moved from Rocket to axum
   and the Ext JS files were removed *after* the plan was written - so the
   plan's route attributes and `launch_rocket` references are already stale in
   their own document. `cap/PLAN.md` §8 item 5 states the book's reason for
   writing this part last: it changes fastest, and its screenshots should be
   of the shipped UI rather than the one being designed.

2. **Works: the Vue app is the UI, and it lives inside the binary**
   Settles the one unambiguously shipped item: `ytcluster_ui/README.md` §*The
   web UI: the Vue app, built in* - Vue 3 built by Vite 8 with Rolldown,
   served at `/v`, `/` redirecting there (owner, 2026-11-11); `build.rs`
   compiles every file of `web/dist` into the binary so yui reads no UI file
   from disk and runs from any working directory; a build without `web/dist`
   has no UI and only warns, unless `YUI_REQUIRE_WEB=1` (which the yt-cluster
   package builds set) makes it fail. The web server is axum, HTTPS served by
   yui itself through rustls in `src/http.rs`, with no `Rocket.toml`.
   `vue-plan.md` §8 D6 records this as the one open decision that was taken.

3. **Ext JS is gone, and so are 5,801 lines of it**
   Settles what the replacement cost and what it removed. `vue-plan.md` §1
   counts the old client exactly: 13 JS files totalling 5,801 lines
   (`view_cluster.js` alone 2,231, `diff.js` 799, `wizard_add_node.js` 757),
   plus `app.css` 152 and `index.html` 27. `README.md` records the removal on
   2026-11-14 of `static/cluster/`, `static/index.html` and the generated
   `src/ytc/html.rs`, and states that Ext JS 7.8 (Sencha, a commercial
   licence) was never in the repository. `vue-plan.md` §5 phase 9 is the
   deletion phase and its own 2026-11-14 note says those deletions are done
   except `../vendor`; `TODO.txt` [web] repeats that the `../vendor` copy
   outside the repository is still to delete. Checked in the tree 2026-11-30:
   `static/` holds only `favicon.ico`.

4. **What phase 1 shipped, and the writes the interface still refuses to
   send**
   Settles the exact functional boundary of the shipped UI, from
   `ytcluster_ui/web/README.md` §*Phase 1 coverage*: login with the DPoP
   public key, logout, first-Root registration on HTTP 417, cluster list (`GET
   /c/cfg`), node configs and runtime state (`/c/stat/<cid>`, `/c/cfg/<cid>`,
   `/c/tree/<cid>`), light and dark theme, six locales (en, ru, fr, de, zh,
   ja) with the first supported browser language on first visit - and the
   sentence that is the whole status in one line: "The app sends no write
   requests except login, logout and first user registration." Its §*Not in
   phase 1* names what is absent. `vue-plan.md` §5 lists the phase-1 remainder
   - a build run, the 16px gutter at phone width, dark-theme parity, both
   locales, a live check against a server - and says "None of these were run
   here"; the locale check has since been mechanised
   (`web/scripts/check-locales.mjs` fails the build on a locale that differs
   from `en.json`, per `web/README.md`).

5. **Twenty-three screens the old interface had and the new one does not**
   Settles the regression the migration accepted, by inventory rather than by
   adjective. `vue-plan.md` §1 numbers 30 screens S1-S30 with the file,
   function and routes of each; §5 maps phase 1 to S1, S2, S3 and the S7-S8
   health view only, which leaves S4-S6 and S9-S30 unported. `README.md`
   states the consequence in its own words: the Ext JS screens the Vue app
   does not have yet (vue-plan.md phases 2-8) "are not in the UI until they
   are ported". Also settles what each absent screen was for - This Host, the
   five-step add-node wizard, SSH and SQL terminals, tables and triggers,
   jobs, data diff - so a reader can price the gap against their own operating
   habits. §3 adds the other half of the inventory: the features `ytctl`'s TUI
   has that the web UI has never had at all (monitoring rings, activity, SGE,
   features menu, topology, config-table editor, JSON values, database
   functions, environments, schema copy).

6. **Phases 2 to 8 were overtaken before they started**
   Settles that the phase table in the named source is no longer the plan.
   `ytcluster_ui/TODO.txt` [apps] (owner, 2026-11-16) records plan C: screens
   from config - Appsmith's concept, explicitly not its code, with reuse of
   its TypeScript judged impractical - an application being pages of widgets
   over queries kept as rows in a table like `yt_config`, drawn by both yui
   (Vue) and ytctl's TUI, "so a new editable table is rows, not a release";
   eight numbered work items from the shared model crate to the browser
   editor; and the sentence that settles this section: "It takes the place of
   most of vue-plan.md phases 2-8: their screens become applications." [flows]
   does the same for approvals and processes on Windmill's OpenFlow, rebuilt
   from the docs with no code taken. `nocode.md` §6.1-§6.2 is the costed form
   of the same programme. No source reconciles plan C's items with the phase
   numbering, which is stated as the open question it is.

7. **Three gates and six decisions, five of them still open**
   Settles what is blocked and by whom. `vue-plan.md` §5 Gates: G1 the
   auth-and-config decision, needed before phase 2 writes config through
   ytctl's model; G2 trigger and wipe semantics, needed before phase 4; G3 URL
   handling for `/api/v1`, needed before phases 5 and 1b. §4.4 gives G1's four
   options A-D in full (keep the web model; adopt ytctl's key rule; separate
   the session secret from the data key; two stores) with the effect of each.
   §8 lists the six open decisions D1-D6 and marks exactly one decided - D6,
   switch `/` to `/v/` now (owner, 2026-11-11). Settles that a gate here is an
   owner decision, not an engineering unknown: five of six are waiting on an
   answer, not on work. `nocode.md` §6.4 and §7 add a second, newer decision
   set (D1-D9, and the licence questions Q1-Q4 on OpenFlow, bpmn.io,
   Windmill's AGPL and NocoDB) which chapters 07 and 08 own.

8. **Twelve findings, on the owner's own severity scale**
   Settles the known-defect inventory as a table, from `vue-plan.md` §7:
   F1-F12, each with severity (severe, warning, low), the finding and a
   workaround, and the stated top three - F1 the auth-and-config split with
   silent field loss on a web save (`monitor_sample_sec`,
   `ClusterConfig.environment`, `NodeConfig.pg_port`, `NodeConfig.is_self`
   dropped because serde ignores unknown fields), F2 the trigger mismatch
   where the web creates only `yt_sync_<table>` while ytctl's `yt_setup` also
   creates `yt_synct_<table>` and the web's wipe drops only the first, F3 the
   purge stubs. Also F4: DPoP keys are per user and in memory, so a restart
   silently stops enforcement and a second browser 403s the first, with no
   `jti` replay check. Checked against the tree 2026-11-30: F7's design
   objection was answered by shape - `/api/v1` is now mounted
   (`src/ytc/mod.rs:160`) and its three routes are POST, not GET with
   PostgreSQL URLs in the query string (`src/api/mod.rs:39-43`).

9. **The dialog that returns 200 and does nothing**
   Settles the chapter's worst status fact on its own, because it is the one a
   reader can be harmed by. `vue-plan.md` §7 F3 (severe): `purge_api.rs`
   prints and returns 200 for all four routes while the Ext JS dialog (S20,
   with its two confirmations and its label "will remove triggers, extensions
   and backend app") reported success, and `ytctl` has no pause or purge
   function - only the CLI `purge_extensions`. The workaround is "Do not use
   the Purge dialog." Verified in the tree 2026-11-30: `src/ytc/purge_api.rs`
   still has four handlers whose bodies are a role check, a `println!` and
   `Ok(())`; what was added since is the authorisation guard (Root, or an
   Admin listing that cluster - the owner's rule, 2026-11-09) and its unit
   tests, not the action. D3 (§8) - what Complete Purge should do, and whether
   ytctl gets the function - is unanswered. Settles the general rule this part
   inherits: an interface that reports an outcome it did not cause is worse
   than a missing button.

10. **What arrived after the plan was written: SSO and the second config
    format**
    Settles the progress the two named sources cannot show, because it
    postdates them. `README.md` §*Sign-in through signon* documents
    `--sso=<file>`: signon built in as a crate, its 13 tables created in yui's
    database, its routes at `/api/account`, a yui group assigned by the file's
    first matching rule and re-asked of signon on every request, `clusters =
    [ids]` or `"all"` required on a scoped rule or the start fails, yui's own
    login disabled with `PUT /auth/login` answering 409, strict parse before
    anything else at start - and the gap stated in its own text: signon does
    not read a provider's own groups (Entra ID, LDAP) yet, so a role is given
    by hand. `release-notes/0.4.0.md`: the shared config row's second format
    (AES-256-GCM, random nonce, HKDF keys, HMAC checksum, a first-format row
    upgraded at load), one key per purpose from `yui.key`, SSO refusing to
    start without signon's data key - and, in its second line, "Not published
    yet." `src/ytc/sso.rs` and two SSO views in `web/src/views/` are in the
    tree (2026-11-30).

11. **The roadmap is costed in lines, days and tokens - and that is an
    estimate**
    Settles the roadmap's size and the status of its numbers. `nocode.md` §6.2
    costs the forms-and-flows core (P0-P8, S1, T) at 15,700-24,600 lines of
    code, 20,400-34,400 with unit tests, 32-44 days and 6.6-10.2M tokens, with
    the optional P9-P10 beside it, and states the conversion it used ("about
    0.4M a thousand lines with its tests"). `TODO.txt` [apps] costs plan C at
    9,000-12,000 lines with a form editor, 13,000-16,000 with drag and drop;
    [flows] at 6,000-9,300 plus tests, itemised per component. §6.3 gives four
    milestones in order, the first being usable alone. Settles that these are
    the plan's own estimates, carrying no measurement and no completion date -
    under the book's R2 this is **design**, and the chapter says so rather
    than presenting a table of numbers as progress.

12. **What is tested, and what CI actually gates**
    Settles the evidence floor under every claim in Part 5. Counted in the
    tree 2026-11-30 (derived): about 154 `#[test]`/`#[tokio::test]` attributes
    across `src/`, concentrated in `ytc/auth.rs` (27) and `ytc/config.rs`
    (24), with `locale_test.rs` and `dot_dot_test.rs` as dedicated files -
    unit coverage of guards, config encoding, path traversal and locales.
    Against that: `.github/workflows/` holds one workflow, `audit.yml`, so the
    only automated gate is a dependency audit, not a build or a test run;
    `version.md` records that `test_cfg` and `test_connect` skip without the
    lab key (`lab2rsa.pem`); `.cargo/audit.toml` carries an accepted RUSTSEC
    ignore (RUSTSEC-2023-0071, rsa/Marvin) with the condition for dropping it,
    per `TODO.txt` [audit]. No browser test, no end-to-end suite: `nocode.md`
    §6.2 row T proposes a `nocode/` suite in yt-cluster-tests and it is not
    built. So no screen in this part is **tested** in the book's sense, and
    the chapter states that once, here, for all of Part 5.

13. **Where the argument fails**
    Concedes what the sources will not carry. (a) "Done" here means present in
    the working tree, not released: the repository has no tags (checked
    2026-11-30) and `release-notes/0.4.0.md` says in its own second line "Not
    published yet", so this chapter cannot separate **shipped** from **in the
    tree** for any item. (b) The plan's thesis asks for "in progress" and no
    source supports that category - `vue-plan.md` §5 marks every phase "Done
    in the working tree", "In the working tree, built" or "Not started", and
    the one phase with a remainder is unchecked rather than under way. (c)
    `vue-plan.md` §0 says the analysis built and ran nothing, and the phase-1
    sign-off list has not been run since, so the shipped UI's own behaviour
    against a live server is asserted, not observed. (d) The line counts, day
    counts and token counts are the plan author's estimates. (e) The 30-screen
    inventory was read from code, not exercised; §0 itself declines to say
    whether `web/dist` matches `web/src`. (f) PLAN.md §8 wants this part's
    screenshots to be of the shipped UI, and no source read for this chapter
    contains one.

14. **What follows**
    Closes the book's body. Points back across Part 5 - the SQL-is-the-API
    rule of chapter 01 that the roadmap must not quietly break (pillar 22,
    `yt/pillars.md`), the dashboard of chapter 04 whose data the
    unmounted-then-mounted `/api/v1` routes feed, the sub-cell editor of
    chapter 05 which `TODO.txt` [apps] item 6 makes the first application from
    config, and the no-code plan of chapters 07-08 whose phases this chapter
    has costed - and forward to the appendices: C the test estate, which
    records that yui's gate is an audit workflow; D the numbers, to which this
    chapter contributes none; and F the bibliography. States the standing
    instruction this chapter leaves behind: it is the one chapter of the book
    that is wrong by the time it is read, so it carries its own date and the
    dates of its sources in the prose, and is re-checked against the tree
    before each edition rather than revised from memory.

## What no source provides

- No release or version boundary for yui. `release-notes/0.4.0.md` says "Not
  published yet" and the repository carries no tags, so nothing in Part 5 can
  be tagged **shipped** as against present-in-the-tree. A good chapter needs a
  released-version statement and there is none.
- No live run of the Vue app against a server is recorded in any source.
  `vue-plan.md` §0 says the analysis built and ran nothing; `web/README.md`'s
  phase-1 sign-off items (build run, 16px phone gutter, dark-theme parity,
  live check) are listed and unchecked. Nothing supports a claim that the
  shipped UI works.
- No screenshots anywhere in the sources read, although `PLAN.md` §8 makes
  screenshots of the shipped UI the reason Part 5 is written last. Step 4's
  ~18 figures for this part have no photographic basis in the repository.
- No build or test gate in CI: `.github/workflows/` holds only `audit.yml`.
  There is no statement of what a green run means for yui, so the chapter
  cannot say what is continuously verified.
- No dated progress for any phase after 2026-11-14. Nothing maps plan C's
  eight work items or [flows]'s components onto the vue-plan phase numbers the
  rest of Part 5 uses, and no branch, issue tracker or changelog gives
  per-item state. "In progress" is therefore unassignable.
- No operator-facing roadmap or changelog. The roadmap exists only as internal
  planning documents (`vue-plan.md`, `TODO.txt`, `nocode.md`); there is no
  document written for the reader this chapter is addressed to, and the
  chapter has to construct one.
- No measurement of the UI at all: no page-load time, no request latency, no
  number of concurrent operators, no dashboard refresh cost. Appendix D gets
  nothing from this chapter.
- No status source for chapter 13's subject (audit in the interface). The only
  trace is a commit subject line, "notification and audit fix", which is not a
  status statement.

## In the contract, in no source read

- "In progress" as a status category. The thesis asks for done / in progress /
  not started; `vue-plan.md` §5's Status column offers only "Done in the
  working tree", "In the working tree, built", "Option. Not started" and "Not
  started", and no other source records a partly-built phase. The chapter must
  either report the middle category as empty or derive it, and say which it
  did.
- "The Vue plan, honestly" as a single coherent roadmap. `vue-plan.md`'s phase
  table was superseded in part within a week of being written - `TODO.txt`
  [apps] (2026-11-16) states that plan C "takes the place of most of
  vue-plan.md phases 2-8" - and no source publishes a revised phase table.
  Reporting the phases as the plan would report a superseded document;
  reporting plan C's items would drop the numbering chapters 03-08 rely on.
  The reconciliation does not exist in any source and must be flagged, not
  invented.
- Part-wide roadmap coverage from the two named sources alone. The plan names
  `ytcluster_ui/README.md` §§done, TODO and `vue-plan.md`; neither carries the
  status of chapters 09-13's subjects. SSO status is in `README.md` §Sign-in
  and `release-notes/0.4.0.md`; LABAC and BPMN status is in `nocode.md` §5
  R4-R5 and `TODO.txt` [flows]; audit-in-the-interface status is in nothing
  read. The plan's source row for this chapter is too narrow for its thesis.
- The README's own §§*done* and *TODO* as a status source of any weight. §done
  is one line - "cluster level access, runtime stat (nodes, but cluster)" -
  and §TODO is seven unexplained bullets and four SQL snippets. Treated as the
  chapter's spine it would support almost nothing; the substantive status is
  in `TODO.txt`, `vue-plan.md`, `nocode.md`, the release notes and the tree.
- Any claim that a finding was fixed. The chapter can say F7's objection was
  answered by shape (the routes are POST now) and that F3's stubs are
  unchanged, both read from the tree today, but no source states a fix, a
  closure or a regression test for any of F1-F12.

## On the sources

READ IN FULL OR IN THE RELEVANT PART: `ytcluster_ui/README.md` (7.8 K - the
web-UI, run-as-a-service, `--sso` and one-config-with-ytctl sections, and the
thin §§done/TODO); `ytcluster_ui/vue-plan.md` (52 K - §0 tree state, §1 the
30-screen table, §2a-2d the 66 mounted routes plus the unmounted and the
proposed, §3 the TUI features the web lacks, §4 the auth/config gap and
options A-D, §5 the ten-phase table and the three gates, §7 findings F1-F12,
§8 decisions D1-D6); `ytcluster_ui/TODO.txt` (6.8 K - [audit], [web],
[nocode], [apps] plan C, [flows]); `ytcluster_ui/web/README.md` (3.7 K -
phase-1 coverage and what is not in it, the setup token, the locale check);
`ytcluster_ui/nocode.md` §§5, 5.1, 6.1-6.5, 7 (the costed phase table, the
milestones, D1-D9, Q1-Q4); `ytcluster_ui/release-notes/0.4.0.md`;
`ytcluster_ui/version.md`; `vkrinitsyn.github.io/yt/pillars.md` pillars 22-30.
VERIFIED AGAINST THE LIVE TREE, 2026-11-30 (derived facts, tagged as such in
the chapter, with the file and line): `/api/v1` is now mounted at
`src/ytc/mod.rs:160` and its three routes are POST (`src/api/mod.rs:39-43`),
which answers F7's query-string-password objection by shape; `src/api/` has
grown to five files, 1,329 lines, with `sampler.rs` and `yt_info.rs` not in
the plan's inventory; `src/ytc/purge_api.rs` still returns `Ok(())` after a
`println!` for all four pause/purge handlers, so F3 is open - what was added
is the role guard and its tests, not the action; `src/ytc/sso.rs` exists and
`web/src/views/` has `SsoAccountView.vue` and `SsoConfirmView.vue`; `static/`
holds only `favicon.ico`; about 154 `#[test]`/`#[tokio::test]` attributes
across `src/`; `.github/workflows/` holds only `audit.yml`; `git tag` is empty
(run with the repo's `safe.directory` flag, read-only).  PLAN CORRECTION
NEEDED: `PLAN.md` §"Where the source material is" has no row for
`ytcluster_ui`, so its "everything else -> `../../yt-cluster/`" rule points
Part 5 at the wrong place. `ytcluster_ui` is its own sibling repository at
`ytcluster_ui/`, and `README.md`, `TODO.txt`, `vue-plan.md`, `nocode.md`,
`sso.sample.toml`, `version.md`, `release-notes/` and `web/README.md` are all
there - nothing named for Part 5 is under `yt-cluster/`. The plan already
cites `ytcluster_ui/TODO.txt` for chapter 04, so the repository is known; the
location table just needs the row. `combined-config.md` (chapter 06's source)
was not looked for in this task.  NOT FOUND: no `yui`-related material in
`yt-cluster-tests/` (a recursive grep there was abandoned after it exceeded
two minutes on the network drive, so this is "not found within the time
taken", not "confirmed absent"); `nocode.md` §6.2 row T describes the
`nocode/` suite as still to be written, which is consistent with that.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. У плана есть дата - и у этой главы тоже
2. Работает: Vue-приложение и есть интерфейс, и живёт внутри бинарника
3. Ext JS больше нет - вместе с 5801 строкой
4. Что вошло в первую фазу и какие записи интерфейс всё ещё не отправляет
5. Двадцать три экрана, которые были у старого интерфейса и которых нет у
   нового
6. Фазы со второй по восьмую устарели, не начавшись
7. Три шлюза и шесть решений, пять из которых не приняты
8. Двенадцать находок по шкале владельца
9. Диалог, который отвечает 200 и не делает ничего
10. Что появилось после плана: SSO и второй формат строки конфигурации
11. Дорожная карта оценена в строках, днях и токенах - и это оценка
12. Что покрыто тестами и что на самом деле проверяет CI
13. Где довод не работает
14. Что дальше
