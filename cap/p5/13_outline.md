---
published: false
---

# 5.13 Audit in the interface - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 25 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **"Audit ready" means the source, not the log**
   Pillar 24, the plan's own named source for this chapter, promises that the
   source of `ytctl`, `ytserv` and the extension is open to review under
   either license - a compliance reader gets the code, not a record of what
   was done. The two senses of the word are separated before anything else is
   said. Backed by `vkrinitsyn.github.io/yt/pillars.md` pillar 24.

2. **The one table the extension ships: `yt_audit`**
   The record as shipped (работает, release 1.21.7): `id uuid`, `ts
   timestamptz`, `who`, `via`, `action`, `subject`, `rows_of`, `detail` - what
   each column holds, that `who` is signon's account id or a job's requester,
   that no value is ever written, and that `pg_extension_config_dump` puts its
   contents in a `pg_dump`. Backed by
   `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` lines 381-399 (MIT, public)
   and `yt-cluster-lite/release-notes/1.21.7.md`.

3. **Append-only is a trigger, not a privilege**
   `yt_audit_append_only()` raises `42501` on UPDATE, DELETE and TRUNCATE for
   every role that is not a member of the table's owner, through two triggers
   - one per row, one per statement - and the table grants no privilege at
   all: the operator grants INSERT to ytproxy's audit login and SELECT to its
   readers. What that protects against and what it does not. Backed by
   `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` lines 383-423.

4. **Who writes a row, and what happens when the write fails**
   ytproxy logs the line first under the tracing target `colenc_audit`, then
   inserts - and only when `audit_url` is configured - over an unbounded
   channel that never blocks the session, warning once per database and
   dropping the row on failure. The guaranteed record is the log; the table is
   the best-effort one, and the chapter states it in that order. Backed by
   `ytproxy/src/colenc/source.rs` (`Record`, `record`, `write_audit`) and
   `ytproxy/README.md` §Audit (MIT, public).

5. **What is actually recorded: seven actions on one subject**
   `decrypt | encrypt | refuse | label | apply | revert | rotate`, with
   `subject` always `<db>.<schema>.<table>.<column>` and `rows_of` a key, a
   count or a range - an audit of the transparent column encryption and of
   nothing else. A refusal and a value that does not open also raise a class-3
   `yt_alert`, and a value that does not open ends the session. Backed by the
   DDL's comment, `ytproxy/src/server/colenc.rs` and
   `yt-cluster/release-notes/1.21.7.md` §Transparent column encryption.

6. **Where the record replaces a second person**
   The `enc` levels are cumulative - 1 rotate through 6 admin, each doing
   every level below - so there is no four-eyes rule: a revert, which is a
   declassification putting plain values back, is performed by one holder of
   level 5 or 6, and what stands in for separation of duties is the audit row
   plus an alert. Mechanism only, per R4. Backed by `yt-cluster/secrets.md`
   §Review rows R3, R5, R9, R10 and its P7 phase (done), `signon/README.md`
   §`labac_groups`, `ytproxy/README.md` §Audit.

7. **The audit table is also a control channel**
   Each node writes its word on an apply job's compaction as an audit row
   (`via='ytserv'`, `action='compact'`, the job id in `rows_of`), and the
   leader finishes the job by counting `DISTINCT who` over those rows - no
   apply is done on the leader's word alone. The record is load-bearing, not
   only evidentiary, which is why losing a row is not purely a paperwork
   problem. Backed by `yt-cluster/ytserv/src/state/colenc_job.rs`
   (`colenc_confirm`, `colenc_confirmed`) and `ytproxy/README.md`.

8. **No screen reads it; the installer only checks its triggers**
   `yt_audit` appears in the operator tooling only where it is created
   (`audit_ddl`) and given the config table's sync trigger as a non-fatal
   step; `ytctl` then counts its two append-only triggers and names how many
   of the two it found. No screen in yui and none in ytctl's TUI selects from
   the table, and neither the Vue plan's nine phases nor the no-code plan's
   ten add one. Backed by `yt-cluster/ytctl/src/actions/server_config.rs`
   lines 138-146 and 561-580, `ytctl/src/actions/job_table.rs` lines 50-71,
   `ytcluster_ui/vue-plan.md` §5, `ytcluster_ui/nocode.md` §6.2.

9. **Three other records, three different contracts**
   The table to keep, in the spirit of Part 4 chapter 01: `yt_audit` (synced
   cluster-wide, append-only, best-effort writer); `auth_events` (one site's
   database, "append only, never carries a password or a token", its `kind`
   list, a NULL `user_id` recorded deliberately, written by a `log_event` that
   warns and never fails its caller, and no reader); `sge_history` (local to a
   node, with `executed_by`, `executed_on`, `checksum`, `script_tag`, `ok`,
   `msg`, `took_sec`); `yt_alert` (node-local, not replicated, newest open
   ones in `yt_info('E')`). Backed by `signon/schema.yaml` §`auth_events` and
   `signon/src/db.rs` `log_event`, `sge/examples/simple/test_result.sql`,
   `yt-cluster/alerts.md` §What exists.

10. **The one record the interface does read back**
    `sge_history` through ytctl's SGE screen (`history_table`, `rolls_of`,
    `roll_sql`), which answers the question an auditor actually asks - which
    revision produced this database - out of `script_tag`; the CI's role is
    granted `yt_sge_request()` and `yt_sge_rows()` and nothing on the history
    table itself. In yui it is planned for phase 6 and not started. Backed by
    `sge/README.md` §Git, `yt-cluster/sge_worker.md` §5 and §A CI's plan,
    review and roll, `ytcluster_ui/vue-plan.md` §§2d, 3, 5.

11. **The approval record is deleted when the approval succeeds**
    The etcd gate's state key carries `by`, `approved`, `recommended`,
    `comments` and `vetoed_by` - and it is deleted when the message goes into
    the queue and when it is withdrawn; the keys are memory only in any case.
    The approval chapter hands this here, and the honest answer is that today
    the decision leaves no trace behind it. Backed by `etcd/approval.md` §§The
    state, What to know, and `etcd/agent.md` §Known gaps as Part 4 chapter 01
    published it.

12. **What is designed: history tables, sign-offs and a hash**
    The no-code design's R3 - a history table recognised either by a new `sge`
    `history: <schema.table>` key or by the `_history` / `_hist` / `_log`
    convention, shown in a form as a read-only "who, when, what changed" panel
    - and `yt_nc_signoff`, keeping the account, the time and the hash of what
    was signed. Decision D6 is open, phases P2 and S1 are not started, and the
    end-to-end suite that would check a history panel is not written. Проект,
    не построено. Backed by `ytcluster_ui/nocode.md` §5 R3, §6.1, §6.2 (P2,
    S1, T), §6.4 D6.

13. **Activity is not audit**
    The one record-shaped thing both interfaces can show now is
    `pg_stat_activity`: sessions by state per node and the longest statements.
    It answers who is connected now and never what was done. In ytctl it is a
    screen (`tui/ui/activity.rs`); in yui the route `/api/v1/cluster/activity`
    is unmounted behind the URL-handling gate. Backed by
    `ytcluster_ui/vue-plan.md` §2a, §3 and §5 (gate G3, finding F7).

14. **Where the argument fails**
    Conceded in full: the record covers encrypted columns and authentication
    and nothing else - a LABAC denial, a level evaluation and a role switch
    are not recorded anywhere code was found for; no public check covers
    `yt_audit`'s behaviour, the only test being a shape assertion that the
    extension script makes five tables; nothing says how long any of these
    rows are kept or who prunes an append-only table; nothing records who
    changed a `yt_config` row, whose key is `(module, name)` with no actor and
    no timestamp; the installer shows every command it runs and keeps no
    transcript; and nothing chains or signs a row, so the table is append-only
    against SQL and not tamper-evident. Backed by
    `yt-cluster-lite/yt-core-proto/src/config_test.rs` line 95,
    `yt-cluster/combined-config.md` §Terms and D6,
    `yt-cluster-lite/tests/labac/README.md` (no audit material), and the absence of
    matches for `yt_audit` outside the files named above.

15. **What follows**
    Chapter 14 takes the roadmap as it stands, and this chapter is the
    clearest case for why that chapter exists: a record that is shipped with
    no reader is a backlog item with a table behind it. Names what an operator
    does today - one `select` on any node - and what the no-code phases would
    have to land before an audit view is a screen rather than a query. Backed
    by `ytcluster_ui/nocode.md` §6.3 milestones and `ytcluster_ui/vue-plan.md`
    §5, read against Part 5 chapter 01's rule that SQL stays the API.

## What no source provides

- No measurement of any kind: nothing anywhere states the cost of an audit
  write, the row rate under load, the table's growth, or the effect of
  `pg_extension_config_dump` on dump size. R3 cannot be satisfied for a single
  number in this chapter, so the chapter will carry no figures.
- No retention, rotation or archival story. Nothing says how long `yt_audit`,
  `auth_events`, `sge_history` or `yt_alert` rows are kept, who prunes them,
  or how an append-only table with TRUNCATE refused is pruned at all. A
  compliance reader's first question has no answer in any source.
- No read privilege model for the audit table itself. The DDL grants nothing
  and the comment leaves SELECT to the operator; no source names the role, and
  LABAC does not cover `yt_audit`. Who may read the record is undefined.
- No ordering story for a synced, multi-master, timestamp-only table. `ts`
  defaults to `now()` on whichever node wrote the row, and Part 1 chapter 03
  rejects clocks as an arbiter - no source says how rows written on different
  nodes are ordered or how skew is handled.
- No tamper evidence. Nothing hashes, chains or signs a `yt_audit` row. The
  only hash in the material is `yt_nc_signoff`'s hash of what was signed,
  which is design.
- No public check of audit behaviour. The `labac` end-to-end suite does not
  mention audit; the only automated assertion is a count of tables the
  extension script creates. So the status is работает (shipped) and never
  проверено (tested).
- No figure is available for Part 5's "Interface" family, because no audit
  screen exists to wireframe or screenshot. The chapter's one honest
  illustration would be the record's two writers and its one absent reader.
- No record of the installer's own actions, although pillar 25 makes showing
  every command a selling point.
- No cross-reference prose exists yet: Part 3 chapter 18, the plan's named
  source, is a 964-byte stub, so this chapter has to establish the record from
  the repositories and cannot lean on a written chapter.

## In the contract, in no source read

- "Reading it back" in the interface. No screen in yui and none in ytctl's TUI
  selects from `yt_audit` or from `auth_events`; the Vue plan's nine phases
  and the no-code plan's ten phases add no audit view. The only audit-shaped
  record the interface reads back is `sge_history`, through ytctl's SGE
  screen. The chapter has to deliver this as its finding rather than as the
  plan's promise.
- Part 3 chapter 18 as a source. It is a stub, and its own named sources carry
  no audit-record material: pillar 24 is about source-code auditability, and
  `yt-cluster-lite/tests/labac/README.md` does not contain the word audit at all.
- An audit of access-control decisions. R9's wording includes a role switch,
  and the chapter cannot support it: `yt_audit`'s `action` set covers the
  column encryption only, `auth_events` covers authentication only, and no
  code was found that records a LABAC denial, a level evaluation or a role
  switch.
- signon's "Audit of label and grant changes". It appears only as a line in
  the 1.2.0 release notes, which say the release is not published; there is no
  audit table in `schema_labac.yaml` and no corresponding code in
  `signon/src/`. It can be named as проект at most, not described.
- An approval audit trail. `etcd/approval.md` states the state key is deleted
  on release and on withdrawal, so the votes, comments and the approver list
  do not survive the decision - the opposite of what an audit chapter
  following a BPMN approvals chapter would want to claim.
- Any end-to-end example for this chapter. Part 5's planned example estate
  lists an `ytctl` install transcript, a dashboard, a sub-cell edit, an SSO
  sign-in and a BPMN approval - no audit example, and `ex/` has nothing that
  could be adapted, so step 3 for this chapter is a plain `select` on
  `yt_audit` and should be classed Illustrative.

## On the sources

Read for this chapter. PLAN.md §4 Part 5 row 13 gives the title "Audit in the
interface", the thesis "the record, and reading it back", and one source,
"Part 3 ch. 18". That chapter (`cap/p3/18-audit-and-being-audit-ready.md`, 964
bytes) is a stub, and its own plan row names pillar 24 and
`yt-cluster-lite/tests/labac/README.md`. I read both: pillar 24 is about the source
being open to review, and the labac README has no audit content. The named
source chain is therefore insufficient on its own, and I went to the
repositories.  What I found, with licence treatment per R4. Public and
quotable with attribution: `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` lines
381-423 (the `yt_audit` DDL, its trigger function and its two triggers) and
`yt-cluster-lite/release-notes/1.21.7.md`;
`yt-cluster-lite/yt-core-proto/src/config_test.rs` line 95;
`ytproxy/README.md` §Audit and `ytproxy/src/colenc/source.rs` (`Record`,
`record`, `write_audit` at line 398) and `ytproxy/src/server/colenc.rs` (MIT);
`sge/README.md` and `sge/examples/simple/test_result.sql` (the `sge_history`
DDL, MIT); `etcd/approval.md` (MIT). Internal, used for understanding and
described as shipped behaviour only:
`yt-cluster/ytserv/src/state/colenc_job.rs`,
`yt-cluster/ytctl/src/actions/server_config.rs`,
`yt-cluster/ytctl/src/actions/job_table.rs`, `yt-cluster/sge_worker.md`,
`yt-cluster/alerts.md`, `yt-cluster/combined-config.md`, `signon/` (README.md,
DESIGN.md §3 item 7, schema.yaml §`auth_events`, src/db.rs, src/routes.rs,
release-notes/1.2.0.md), `ytcluster_ui/` (README.md, vue-plan.md, nocode.md,
TODO.txt).  R4 handling that the writer must keep. `yt-cluster/secrets.md` is
the source for section 6, and its R-rows are a review table - the rule is
mechanisms only. Section 6 therefore states the shipped mechanism (cumulative
`enc` levels, a revert performed by one person, the audit row and the alert
that stand in for a second signature) and does not present it as a finding, an
attack path or an unpatched weakness. The standards R9 names (GDPR art. 30 and
32, HIPAA 164.312(b), PCI DSS 10, ASVS V7) are what the record was designed
against and may be cited as such; nothing from the findings column is
reproduced. `ytcluster_ui/TODO.txt` and the `nocode.md`/`vue-plan.md` decision
tables are internal deliberation and are summarised, never quoted - owner
names and dates stay out.  Status, per R2. `yt_audit` and its append-only
triggers: shipped (работает), in release 1.21.7, extension SQL 1.21; not
tested, because the only automated assertion is a table count in
`config_test.rs` and the `labac` end-to-end suite does not touch it. ytproxy's
writer and the log-first order: shipped. The compaction channel in
`colenc_job.rs`: shipped. `auth_events`: shipped in signon, write-only.
`sge_history` and ytctl's SGE screen: shipped. The whole alerts delivery
design in `alerts.md`: that document's own first lines say nothing there is
built - only `yt_alert`, `alert()` and `yt_info('E')` exist. signon's
label-and-grant audit: a line in an unpublished release note with no schema
and no code - not built. The no-code history panel, `yt_nc_signoff` and the
`sge` `history:` key: design, with D6 open.  Two negative results that the
chapter rests on, and how they were established. First, `yt_audit` appears
nowhere in `ytcluster_ui` and only in `server_config.rs` and `job_table.rs`
under `yt-cluster/ytctl/src` - so no interface reads it. Second, `auth_events`
appears in signon only in `src/db.rs` (the writer) and one comment in
`src/routes.rs` - so it has no reader either; the nearest self-service
read-back is `/account/sessions`. Both are absence-of-match results from
scoped searches of those trees, not a claim about the whole estate, and the
chapter should say so in that form rather than asserting that no reader exists
anywhere.  One item for the author's verification queue: whether `yt_audit`'s
`ts` is meant to be ordered across nodes at all, given that the table is
synced and Part 1 chapter 03 rejects clocks as an arbiter. No source answers
it, and the chapter cannot invent an answer.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. «Audit ready» - это открытый код, а не журнал
2. Единственная таблица, которую ставит расширение: `yt_audit`
3. «Только добавление» держится на триггере, а не на привилегии
4. Кто пишет строку - и что происходит, когда запись не удалась
5. Что записывается на самом деле: семь действий над одним объектом
6. Там, где запись заменяет второго человека
7. Таблица аудита работает ещё и как канал управления
8. Ни один экран её не читает: установщик лишь проверяет её триггеры
9. Три других записи - три разных контракта
10. Единственная запись, которую интерфейс действительно читает
11. Запись о согласовании удаляется, когда согласование состоялось
12. Что пока проект: таблицы истории, подписи и хеш
13. Активность - это не аудит
14. Где довод не работает
15. Что дальше
