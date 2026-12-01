---
published: false
---

# 5.01 Why a cluster needs a face, and why SQL stays the API - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 22 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **SQL answered the API question and left the interface question open**
   Pillar 22 claims almost every operation is a row and almost every status a
   select - note the "almost", which the chapter keeps; the part's own
   annotation calls that "the right API and a poor interface"; Part 1 ch29
   already published the surface, so this part's subject is the face, and its
   one rule is that a face which re-implements an operation has stopped being
   a face. Sources: yt/pillars.md pillar 22, cap/p5/00-part.md,
   cap/p1/29-operating-it-with-sql-and-proving-it.md.

2. **Three views and 29 functions: everything a face has to draw**
   The extension script ships exactly three views - yt_tables_cfg (module A
   decoded, carrying the comment "use yt_ct_encode to write it back"),
   yt_help_with_defaults (yt_info('D') joined to yt_info('H') on name and
   module) and yt_config_effective - beside 29 named functions including
   yt_setup, yt_info, yt_synchronize and yt_approve. Source:
   yt-cluster-lite/ytpgc/yt_cluster--1.21.sql, lines 528-558 for the views,
   the CREATE FUNCTION set for the count.

3. **The UI's reads are five queries, printed in its own README**
   The README's TODO block ends with the literal SQL yui issues: select * from
   yt_help_with_defaults; yt_info('e') and yt_info('r') through
   json_to_recordset, the second filtered to name = 'config'; and a union of
   yt_info('riode'), yt_info('t') and public.yt_config. The UI's data access
   is query text against a view and one function, not an administrative
   protocol. Source: ytcluster_ui/README.md §TODO.

4. **The face is a PostgreSQL client, and the connection is the whole
   integration**
   yui "needs access to postgres", runs on Windows and manages Linux nodes,
   and the unit ytctl --ui writes passes --db 'postgresql://...' over a unix
   socket plus --config public.ytcc_cfg, --uuid and --key: there is no agent,
   no control port and no second wire between the face and the cluster.
   Source: ytcluster_ui/README.md, head matter and §Run as a service.

5. **The database's own metadata is the form definition**
   nocode.md §1 states it flatly: "no form needs writing to exist in yui" - a
   config module, a function and a table each get a form generated from what
   the database says of them, func_call.rs already builds a typed form from
   pg_proc arguments with empty fields taking defaults, and a stored form only
   overrides the generated one. TODO.txt [apps] draws the consequence the
   thesis needs: "a new editable table is rows, not a release". Sources:
   ytcluster_ui/nocode.md §1, ytcluster_ui/TODO.txt [apps].

6. **Two faces over one row: a terminal and a browser that must not disagree**
   README §One config with ytctl's TUI: yui and ytctl's ratatui TUI read and
   save the same config row - same table layout, same AES encryption, same
   32-byte base64 key format between KEY lines - and each keeps the other's
   fields as it found them, a TUI-made row having no certificate, address or
   port until yui's first start supplies them. nocode.md §1's reuse table
   ports the TUI editors' queries, scope rule and confirms rather than their
   code, which is the test of a view: two independent drawings of one row.
   Sources: ytcluster_ui/README.md, ytcluster_ui/nocode.md §1.

7. **The UI was replaced wholesale, and the cluster did not notice**
   On 2026-11-14 the Ext JS 7.8 client - 5,801 lines of JavaScript in 13
   files, with the generated src/ytc/html.rs - and Rocket 0.5 both went out,
   for a Vue 3 app built by Vite and axum serving HTTPS through rustls;
   build.rs compiles every file of web/dist into the binary so yui reads no UI
   file from disk, and YUI_REQUIRE_WEB=1 makes a missing UI a build failure
   for the packages. Nothing in the cluster changed with it: that is the
   payoff of keeping the control surface out of the face. Sources:
   ytcluster_ui/README.md §The web UI, vue-plan.md §§0-1 and its 2026-11-14
   note, TODO.txt [web].

8. **The console's own state is an encrypted blob, and two tools write it**
   The one thing in this system that is a row and is not readable as one:
   InstanceConfig is JSON padded to 128-byte blocks, AES-256 in ECB,
   checksummed with SHA3-512, stored in public.yt_config keyed by instance
   uuid with a compare-and-swap on the checksum, under a 32-byte AES key in a
   file named ytcc-rsa.pem. Finding F1, severe: a web save writes the blob
   without ytctl's monitor_sample_sec, ClusterConfig.environment,
   NodeConfig.pg_port and NodeConfig.is_self, because serde ignores fields the
   struct does not declare, and a web-keyed instance does not open under
   ytctl's SHA3-256(SECRET) unless the 32 bytes match. The documented
   workaround is to back the row up and not save from the web at all. Source:
   vue-plan.md §§4.1-4.3 and §7 F1.

9. **What the web UI calls a job is not a row, and does not survive a
   restart**
   vue-plan.md §3 says the web's SQL jobs (src/ytc/job.rs) are not the runtime
   topology jobs of actions/job_table.rs and "do not map them"; §7 F5 records
   JOBS and DIFF_JOBS as in-memory registries lost on restart, and the web's
   diff engine (src/ytc/diff.rs, 1,233 lines) as a second implementation
   beside ytctl's tui/data_diff.rs without its keyed apply or placement check.
   So none of Part 1 ch29's three properties of a job - it replicates, it
   survives a restart, it is auditable without a separate mechanism - holds
   for what this face calls a job. Sources: vue-plan.md §§3, 7; cap/p1/29.

10. **Re-typing an operation's SQL is how a view becomes a second control
    plane**
    Finding F2, severe: the web's create_table_trigger writes its own SQL and
    creates only yt_sync_<table>, while ytctl's register_table calls yt_setup,
    which also creates the AFTER TRUNCATE trigger yt_synct_<table>; the web's
    wipe drops only the trigger it made, and its wipe is not ytctl's
    wipe_table, which TRUNCATEs. The workaround is to touch any given table
    from one tool only and to check both trigger names afterwards. The rule
    the chapter takes from it, and the title's claim made operational: the
    face calls the function, and never re-types what the function does.
    Source: vue-plan.md §7 F2.

11. **Four routes that print and return 200, and a dialog that reports
    success**
    Finding F3, severe: purge_api.rs prints and returns 200 for all four purge
    and pause routes while the dialog reports success to the operator, and
    ytctl has no pause or purge function to call either - the advice is to use
    the CLI's purge_extensions and check the result on the server. Same class
    as Part 1 ch16's wal field, which was accepted, stored, displayed and
    inert: an interface that cannot fail is worse than one that refuses, and
    this is the strongest argument in the chapter for its own thesis. Sources:
    vue-plan.md §7 F3, cap/p1/16.

12. **What the face is today: six views, four of them a door**
    web/src/views/ holds LoginView, RegisterView, SsoAccountView,
    SsoConfirmView, ClustersView and ClusterView - about 1,400 lines, "phase
    1" by nocode.md §1's own label - so four of the six screens are sign-in.
    Config editing is a read-only grid in ClusterView.vue; the README's "done"
    line is two items long (cluster level access, runtime stat); the Ext JS
    screens the Vue app lacks are out of the product until vue-plan.md phases
    2-8 port them, and TODO.txt expects most of those phases to be replaced by
    plan C applications instead. Sources: ytcluster_ui/web/src/views/,
    nocode.md §1, README.md §§done, TODO, vue-plan.md §5.

13. **Where the argument fails**
    Five concessions, each sourced: the row is SQL-shaped and not SQL-readable
    (module A is base64 protobuf through yt_ct_encode, the console's own
    config an AES blob), so "operated through SQL" is not "inspectable in
    SQL"; yt_info('H') carries description and default but no type, minimum,
    maximum or choices, so a generated form cannot validate and the type has
    to be added to those rows (nocode.md §1); yt_config_effective parses under
    pglast but has never run, and a node installed at 0.5 before it has
    neither the view nor an upgrade script (yt-cluster/combined-config.md); a
    database connection is the whole authorization, and the README's own cons
    say one node reached is potentially everything reached, with no group
    access and no admin-versus-user separation before --sso; F7 keeps /api/v1
    unmounted precisely because it takes PostgreSQL URLs with passwords in
    query strings; and nothing in this chapter is measured - the claim that a
    cluster needs a face is asserted everywhere and priced nowhere.

14. **What follows**
    ch02 ytctl as installer and operator; ch03 the Vue app inside the binary;
    ch04 the five seconds a dashboard has; ch05 the sub-cell editor over one
    cell of yt_config; ch06 the configuration minimum; ch07-08 the no-code
    base and its plan, which is design and says so; ch09-10 sign-in through
    signon and bearer tokens against proof of possession; ch11-13 BPMN, LABAC
    and audit; ch14 the roadmap. Each inherits this chapter's rule and this
    chapter's three findings as the test of it.

## What no source provides

- No measurement of anything in the chapter. There is no operator task time,
  no error rate, no comparison of SQL-only operation against either face, and
  no before/after of the Ext JS to Vue change. The chapter's titular claim -
  that a cluster needs a face - can only be argued from the six reasons
  configuration is a table, which are themselves reasoning rather than
  evidence.
- No record of a real operator using either interface: no usability note, no
  support ticket, no transcript, no screenshot. The design's reason 4
  (developers and DBAs who may not have shell access) is asserted in
  combined-config.md and no source documents such a user actually existing.
- No picture of the product. The only evidence about the screens is file names
  and line counts from vue-plan.md and the web/src/views listing, so any
  figure in this chapter has to be drawn from code rather than from the
  running UI, and must be labelled as such.
- ytcluster_ui/README.md never states which PostgreSQL role or privileges yui
  needs, so "a database connection is the whole authorization" can be stated
  qualitatively but not bounded - the chapter cannot say what a compromised
  yui can and cannot do.
- There is no written contract or policy anywhere for what the face may not
  do. The chapter's central rule has to be derived from findings F1, F2 and F3
  rather than cited from a design document, and that derivation is the book's
  own, not the project's.
- Status of the three severe findings is open. F1, F2 and F3 each have an
  owner decision pending (D1, D2, D3 in vue-plan.md §8) and no source read
  says any of them has been decided since 2026-11-14, so every one must be
  dated rather than reported as current.
- Part 1 ch29's reason 3 - a change is tracked by adding a history table with
  a trigger - describes machinery nobody has installed. No source shows a
  history table on yt_config, so "the row is the record" is a property of the
  design and not an installed feature, and ch13 (audit in the interface)
  inherits that gap.
- No source states the shape of the write path from the UI for anything other
  than the config blob: there is no document saying which operations yui is
  allowed to initiate, so the chapter cannot give the reader an inventory of
  UI writes to set beside its inventory of UI reads.

## In the contract, in no source read

- "Never a second control plane" is not a description of what is built. The
  sources document the opposite in four shipped places: the web's own trigger
  SQL (F2, severe), the purge and pause stubs that report success (F3,
  severe), the in-memory job and diff registries (F5), and the encrypted
  InstanceConfig blob with its field loss (F1, severe). The chapter can hold
  the clause only as a rule the system is measured against, with the
  violations named - not as a statement of fact, and the plan row should be
  corrected to say so rather than quietly widened.
- "Every operation is a row" overstates pillar 22, which itself says "almost
  every operation". The web UI's jobs and diffs are not rows, and the
  console's own configuration is an opaque blob in a row rather than a row.
  The chapter must carry the "almost" that the pillar carries.
- Pillar 22's "no custom command set to learn" is contradicted in degree by
  the sources the chapter rests on: module A is written through yt_ct_encode
  and read through yt_ct_decode, and nothing reads the console's AES-ECB blob
  but the two tools that wrote it. The chapter can defend "one operating
  language" and cannot defend "nothing to learn".
- "The UI is a view over that" is supported as a design intent (nocode.md §1's
  generated forms, TODO.txt [apps]'s "rows, not a release") but not as shipped
  behaviour: the generated-form work is analysis dated 2026-11-25 with nothing
  built, and the shipped config screen is a read-only grid. The section that
  carries this must be tagged design, not shipped.
- Nothing in the sources supports a claim that the SQL-as-API choice made the
  UI cheaper, faster to replace or safer. The Ext JS to Vue replacement is
  evidence that the face is disposable; it is not evidence that the choice of
  surface caused that, and the chapter should not assert the causal step.

## On the sources

The plan names only two sources for this row - pillar 22 (two lines in
vkrinitsyn.github.io/yt/pillars.md) and ytcluster_ui/README.md (7.8 K). Those
two alone make a 9-10 K chapter. The skeleton above also uses three further
files in the same named repository, which the part's own plan rows already
name for later chapters: ytcluster_ui/vue-plan.md (52 K; §§0, 1, 3, 4, 5, 7,
8), ytcluster_ui/nocode.md (34.5 K; §1 only here, §§2-6 belong to ch07-08) and
ytcluster_ui/TODO.txt (6.8 K), plus a directory listing of
ytcluster_ui/web/src/views/ and ytcluster_ui/version.md (0.4.0).  Ground truth
for the read surface is yt-cluster-lite/ytpgc/yt_cluster--1.21.sql, lines
528-558: three views (yt_tables_cfg, yt_help_with_defaults,
yt_config_effective) and, across the file, 29 distinct named functions in 34
CREATE FUNCTION statements (the extra five are overloads).
yt_help_with_defaults, which the ytcluster_ui README names without saying
where it lives, exists nowhere under yt-cluster/ - the extension's SQL is in
yt-cluster-lite/ytpgc/, which is the path Part 1 ch11 already cites. A copy
also sits in a yt-cluster-lite worktree under .claude/worktrees/; cite the
repository file, not the worktree.  yt-cluster/combined-config.md is the
status source for yt_config_effective ("parses (pglast) but has not run"; a
0.5 install made before it has no such view and no upgrade script) and for
decision D12, which chose yt_info prefixes plus the view over a new SQL entry
point. Cite it; do not re-derive it - Part 1 ch16 and ch29 own that document.
Division with Part 1: ch29 owns the six reasons configuration is a table, the
module letters, the answer surface's three good questions, and jobs-as-rows
with its three properties. Under R2's one-sentence-once rule this chapter
cites all four and develops only reasons 4 and 5 (operators without shell
access; rows are easier to expose in a web interface) and the three job
properties, which it then shows the web UI not having. Part 1 ch16 owns the
inert wal field; §11 names the purge stubs as the same class rather than
re-arguing it.  Dating caveat that applies to every number taken from
vue-plan.md: it was written 2026-11-09 by a read-only analysis that built and
ran nothing, and it carries its own 2026-11-14 note that the Rocket-to-axum
move and the Ext JS removal happened after it was written. Its route counts
(65 mounted API handlers, 36 static, 1 unmounted; 102 handler attributes),
line counts and findings F1-F12 are "facts as observed" on that date and must
be tagged with it. vue-plan.md §8 D6 is decided (owner, 2026-11-11); D1-D5 are
open.  One plan/source naming mismatch, noted for ch02 rather than fixed here:
the plan's ch02 row cites "ytcluster_ui/README.md §ytctl TUI", and the section
is actually headed "One config with ytctl's TUI". No source named for this
chapter is missing.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. SQL решил вопрос об API и оставил открытым вопрос об интерфейсе
2. Три представления и 29 функций - всё, что интерфейсу остаётся отрисовать
3. Чтение интерфейса - пять запросов, выписанных в его собственном README
4. Интерфейс - это клиент PostgreSQL, и соединение и есть вся интеграция
5. Определение формы - это метаданные самой базы
6. Два интерфейса над одной строкой: терминал и браузер не должны расходиться
7. Интерфейс заменили целиком, и кластер этого не заметил
8. Собственное состояние консоли - зашифрованный блоб, и пишут его два
   инструмента
9. То, что веб-интерфейс называет задачей, - не строка и не переживает
   перезапуск
10. Переписанный вручную SQL операции - так представление и становится вторым
    контуром управления
11. Четыре маршрута, которые печатают и возвращают 200, и диалог, который
    сообщает об успехе
12. Что интерфейс представляет собой сегодня: шесть экранов, четыре из них -
    дверь
13. Где довод не работает
14. Что дальше
