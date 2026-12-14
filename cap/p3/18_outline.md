---
published: false
---

# 3.18 Audit, and being audit-ready - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 20 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **What an audit record has to answer, and to whom**
   Settles the chapter's frame: who, what, when, never the value - and the
   obligations the project's own security review names against that
   requirement (GDPR art. 30 and 32, HIPAA 164.312(b), PCI DSS 10, OWASP ASVS
   V7), from `yt-cluster/secrets.md` R9; the standards themselves are the
   part's permitted background, and the chapter states up front that there is
   no single record but four with different contracts.

2. **`yt_audit`: one table, eight columns, and no value in any of them**
   The shipped DDL column by column - `id`, `ts`, `who` (signon's account id
   or a job's requester), `via`, `action` (decrypt | encrypt | refuse | label
   | apply | revert | rotate), `subject` as `<db>.<schema>.<table>.<column>`,
   `rows_of` as a key, a count or a range, `detail` - from the public MIT
   source `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` (§yt_audit) and
   `yt-cluster-lite/release-notes/1.21.7.md`; status: shipped in extension SQL
   1.21, as YT Cluster 1.21.7 carries it.

3. **Append-only is a trigger in the database - and a trigger can be missing**
   `yt_audit_append_only()` raises SQLSTATE 42501 for UPDATE, DELETE and
   TRUNCATE unless the caller is a member of the table's owner, by one
   row-level and one statement-level trigger, and `pg_extension_config_dump`
   keeps the rows in a dump - `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql`;
   the upgrade path keeps an existing table as it is and only warns
   (`ytpgc/yt_cluster--0.5--1.21.sql`), so `ytctl` checks both trigger names
   exist and writes them when the extension did not -
   `yt-cluster/ytctl/src/actions/job_table.rs`,
   `ytctl/src/actions/server_config.rs`, the finding behind it in `secrets.md`
   (G10).

4. **Why the record never holds the value**
   The leak surface that forces it: `log_statement`,
   `log_min_error_statement`, pg_stat_statements, pg_stat_activity,
   auto_explain and pgaudit, a custom setting read back by `current_setting`,
   and a value inside an error's DETAIL - `yt-cluster/secrets.md` §Where a
   secret shows in PostgreSQL; the conclusion the chapter settles is that a
   trail recording values would be a second copy of the plaintext, which is
   why pgaudit is not the substitute a compliance checklist assumes.

5. **Who writes a row: ytproxy on the path, ytserv on the job**
   ytproxy records each decrypt, encrypt, label update, job request and
   refusal to the log and, with `audit_url` (a peer-authenticated socket
   login, no password), to `yt_audit` of the statement's database -
   `ytproxy/README.md` §Column encryption; ytserv writes action `compact` with
   `via = 'ytserv'` - `yt-cluster/ytserv/src/state/colenc_job.rs`; the
   extension grants no privilege on the table at all: the operator grants
   INSERT to the audit login and SELECT to its readers (the DDL comment in
   `yt_cluster--1.21.sql`).

6. **The one place the audit table decides something**
   An apply job is finished only once every live node has written its own
   `compact` word into the synced `yt_audit` and the leader reads them back
   with `SELECT DISTINCT who, detail ... WHERE action = 'compact'` -
   `yt-cluster/ytserv/src/state/colenc_job.rs`, the fix for the finding that
   an apply was once declared on the leader's compaction alone (`secrets.md`
   G7); so the record is load-bearing for correctness, not decoration, and a
   node that is down is named rather than assumed.

7. **Three tables, three contracts: audit, job, alert**
   `yt_audit` replicated like `yt_job` and append-only, so an auditor reads it
   with SQL on any node; `yt_job` replicated and mutable, carrying
   `requested_by`, `approved_by` and a `history` of one line per transition;
   `yt_alert` deliberately node-local and not replicated, with `resolved` set
   rather than the row deleted - all three from
   `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql`, with `yt-cluster/alerts.md`
   for what an alert then does (grouping, repeat, silence, the outside monitor
   that calls `yt_info`); chapter 17 owns the channels, this section owns why
   an alert is not an audit record.

8. **Whose name is in the row: identity has to survive the proxy**
   `who` is signon's account id, while PostgreSQL itself sees ytproxy's own
   login in `rls` mode (`rls_login` entered per person with
   `yt_session_enter(role, claims)`) or one of the person's PostgreSQL group
   roles in `lsr` - `ytproxy/README.md` §[security], `signon/README.md`
   §LABAC, `yt-cluster-lite/tests/labac/README.md`; settles that the database's
   native logs identify the proxy or a group, so `yt_audit` is the only place
   the person appears, and a client that bypasses ytproxy produces no row at
   all.

9. **The authentication trail is a different table, with a weaker promise**
   signon's `auth_events`: the kinds (register, verify, login_ok, login_fail,
   logout, reset_request, reset_confirm, password_change, oauth_link,
   oauth_login), `ip`, `user_agent`, `via` for counting sign-ins per route,
   and `user_id` left NULL on purpose when the attempt resolved to no account
   - `signon/schema.yaml`, `signon/DESIGN.md` §3 item 7; append-only by
   description only, with no trigger behind it, and the insert is best effort
   - a failed audit write is logged and never fails the sign-in
   (`signon/src/db.rs` §audit) - while the recorded address depends on
   `CLIENT_IP_KEY` being set (`signon/README.md` §Environment).

10. **What leaves no record**
    Row-access decisions are enforced and refused with SQLSTATE 42501 in both
    modes but written nowhere - `yt-cluster-lite/tests/labac/README.md`,
    `labac/50_queries.sh`; an approval's state key, with its votes and
    comments, is deleted when the message is released or withdrawn -
    `etcd/approval.md` §The state; `yt_config` has no author and no timestamp
    column, so a configuration change (which is how most operator actions are
    made, pillar 22) records nobody - `yt_cluster--1.21.sql`; signon's audit
    of label and grant changes is announced in `signon/release-notes/1.2.0.md`
    and no code path for it was found in `signon/src`.

11. **Audit-ready in the other sense: the code, under either license**
    Pillar 24's claim and the licence it rests on: `yt-cluster/ytctl/LICENSE`
    - the `ytctl` and `ytserv` packages under PolyForm Noncommercial 1.0.0 or
    a DBinvent commercial licence, the `yt_cluster` extension MIT from the
    public `yt-cluster-lite` - plus the repositories a reviewer reads with no
    agreement at all (`yt-cluster-lite`, `sge`, `rppd`, `etcd`, `diff-doc-rs`,
    each with its LICENSE) and the test estate under PolyForm Noncommercial
    (`yt-cluster-lite/tests/LICENSE`).

12. **What a reviewer gets today, and what is still a plan**
    Status, stated: for `ytserv` and `ytctl` the review path is
    source-available under agreement - a read-only copy per customer, an open
    comparison tool and a byte-for-byte rebuild of the shipped binaries - and
    the project's own words are that open source remains the goal and that
    today almost no file carries the notice, so this is **design**, not
    product (`yt-cluster/osi_watermark.md`, mechanism level only per R4); what
    is verifiable now without asking anyone is the coordinated-disclosure
    policy and supported-version table (`yt-cluster-lite/SECURITY.md`,
    `sge/SECURITY.md`), the published Jepsen findings, and the scan results
    and SBOMs published after each green nightly
    (`yt-cluster-lite/tests/README.md`), which chapter 19 prices.

13. **Where the argument fails**
    Concedes: the trail covers encrypted columns, not row access, so a LABAC
    chapter called Audit cannot show who read which rows; nothing chains or
    signs the rows, so the table's owner and any superuser can still rewrite
    history and privileges are the whole defence; `ts` is each node's own
    `now()` and no source says how an auditor orders rows from different
    nodes; no public check anywhere in `yt-cluster-lite/tests` asserts a `yt_audit`
    row, so the mechanism is shipped and untested in public; no retention,
    export or purge rule exists for an append-only table that
    `pg_extension_config_dump` puts into every dump; and pillar 24's "at any
    time" is true of the extension and the public crates, not yet of the
    server.

14. **What follows**
    Hands over: chapter 19 runs the `labac` end-to-end check and takes the
    supply chain - SBOM, `cargo audit`, Trivy, the nightly's security gate
    (`yt-cluster-lite/tests/labac/`, `sge/SECURITY.md`, `yt-cluster-lite/SBOM.md`);
    Part 2 chapter 13 is the other operator trail, `sg_history` per node; Part
    5 chapter 13 reads this record back in the interface.

## What no source provides

- No retention, archival or purge story for `yt_audit`: it is append-only,
  replicated and dumped with the extension (`pg_extension_config_dump`), and
  no source says what an operator does when it grows or how long rows must be
  kept for the obligations R9 cites.
- No measurement of any kind: no cost of the audit insert on a decrypt path,
  no row volume from any run, no figure the book can print. Part 1's habit of
  pairing a claim with a number cannot be met here.
- No public check: nothing in `yt-cluster-lite/tests` (the `labac/` scripts
  included) asserts that a `yt_audit` row was written, so the whole mechanism
  is shipped-and-unverified in public terms; the chapter needs either a check
  or an explicit status tag.
- No worked read-back: no source contains a sample query, a report shape, or
  what a reviewer under PCI DSS 10 or GDPR art. 30 actually selects. An
  example directory would have to be written from scratch (step 3).
- No tamper evidence beyond privileges: nothing hashes, chains, signs or
  exports rows off-node, and no source discusses a WORM target or an
  append-only export. The owner of the table is still trusted absolutely.
- Access to the trail is not modelled: `yt_audit` is not a labac resource, and
  the named level `audit` appears only in signon's test fixtures
  (`signon/src/labac_test.rs`), never in a shipped rule - so who may read the
  audit is a hand-granted SELECT with no policy behind it.
- Clock and ordering: `ts` defaults to each node's `now()`, and nothing in the
  sources says how rows written on different nodes are ordered for a reader;
  Part 1's terms and subterms order table rows, not this table's reading.
- No record is named for operator actions the rest of the part describes: a
  key opened in the secret store, a node approved or retired (ch. 04, 15), a
  schema roll (Part 2). `yt_job.history` is the nearest artefact and it is
  mutable.
- Russian edition: the action vocabulary (`decrypt`, `refuse`, `label`,
  `apply`, `revert`, `rotate`, `compact`) and the standards' names have no
  settled Russian forms anywhere in the repos or the glossary.

## In the contract, in no source read

- "The audit record", singular, as the plan's thesis puts it. The sources have
  four artefacts with different contracts - `yt_audit` (encrypted columns,
  synced, append-only), `auth_events` (signon's authentication, best effort,
  no trigger), `yt_job.history` (operator jobs, mutable) and `yt_alert`
  (node-local, not replicated) - and no source describes a unified record. The
  chapter has to publish the four, which is a correction to the plan entry
  rather than a widening of it.
- An audit of row-access decisions. Nothing in any source records a LABAC
  allow or deny; `ytproxy`'s audit is the column-encryption engine's, and the
  `labac` checks only observe SQLSTATE 42501 at the client. A reader of Part 3
  will expect this from a chapter called Audit and the sources cannot give it.
- `yt-cluster-lite/tests/labac/README.md`, one of the plan's two named sources,
  supports no audit claim at all: it never mentions `yt_audit` or an audit
  row. It is usable here only for the identity path through ytproxy and for
  the negative statement above.
- Pillar 24's "open to audit at any time" for `ytctl` and `ytserv`. The
  project's own plan says the server source is source-available under
  agreement and that open source is still the goal, with almost no file
  carrying the required notice today (`yt-cluster/osi_watermark.md`). Only the
  extension and the public crates are open now, and the chapter must say so.
- Signon's "audit of label and grant changes"
  (`signon/release-notes/1.2.0.md`, a release not yet published). No insert,
  table or function for it was found in `signon/src`; it cannot be written as
  shipped.
- Any claim that an approval leaves an audit trail. `etcd/approval.md` states
  the state key is deleted on release or withdrawal, so chapter 16's flow
  produces no durable record unless its consumer makes one - nothing in the
  sources does.

## On the sources

The plan's two named sources for this chapter are not where the material is.
Pillar 24 (`vkrinitsyn.github.io/yt/pillars.md`) is one sentence, and
`yt-cluster-lite/tests/labac/README.md` (8.1 K, read in full) never mentions audit
- together they would support perhaps 6 K. The chapter's substance is in
sources the plan's row does not name, all read for this outline:
`yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` (the `yt_audit`, `yt_job`,
`yt_alert` and `yt_config` DDL with its comments - public MIT, so quotable
verbatim), `yt-cluster-lite/ytpgc/yt_cluster--0.5--1.21.sql` (the upgrade
path's warnings), `yt-cluster-lite/release-notes/1.21.7.md`,
`ytproxy/README.md` §§[security] and Column encryption (`audit_url`, what is
recorded, the `yt_alert` copy), `yt-cluster/ytserv/src/state/colenc_job.rs`
(the `compact` row written and read back),
`yt-cluster/ytctl/src/actions/{job_table.rs,server_config.rs}` (the trigger
check and DDL), `yt-cluster/secrets.md` §§Where a secret shows in PostgreSQL,
Subproject, R9/G7/G10, P7, `yt-cluster/alerts.md`, `yt-cluster/ytctl/LICENSE`
(the dual-licence text), `yt-cluster/osi_watermark.md`,
`signon/{README.md,DESIGN.md,schema.yaml,release-notes/1.2.0.md,src/db.rs}`,
`etcd/approval.md`, `yt-cluster-lite/SECURITY.md`, `sge/SECURITY.md`,
`yt-cluster-lite/tests/README.md`. Recommend the PLAN.md row for 3.18 be corrected
to that list. R4 constraints observed in the skeleton: `secrets.md`'s review
tables are an internal dated decision log and mechanisms-only material, so
sections 1, 3 and 6 take the mechanism and the fixed outcome and the chapter
prints no open finding (G23 is open and stays out) and no attack path;
`osi_watermark.md` is internal and describes an unbuilt process, so section 12
says only that per-customer review copies, an open comparison tool and a
reproducible build are planned, and deliberately prints none of the marking
mechanics, which publication would defeat. Four questions for `VERIFY.md`: (1)
may the chapter name `yt_audit` and its columns - they are public in the MIT
`yt-cluster-lite` tree, so the plan's \"mechanism plus public identifiers\"
assumption covers it, confirm; (2) is signon's label/grant audit built, or
release-note only; (3) is the reading right that a `yt_config` change records
no author and no time; (4) may the NDA source-review path be described at all,
at the level of section 12. All files named above exist and were read on
2026-11-30; no named source was missing except that nothing named `pillar
24`'s detail page is in the repos (it lives at dbinvent.com and was not
fetched).

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. На какие вопросы отвечает запись аудита и кому она нужна
2. `yt_audit`: одна таблица, восемь столбцов - и ни одного значения
3. Только добавление - это триггер в базе; а триггера может и не быть
4. Почему в записи никогда нет самого значения
5. Кто пишет строку: ytproxy на пути запроса, ytserv на задании
6. Единственное место, где таблица аудита принимает решение
7. Три таблицы, три контракта: аудит, задание, оповещение
8. Чьё имя стоит в строке: личность должна дойти через прокси
9. След аутентификации - отдельная таблица и более слабое обещание
10. Что не оставляет следа
11. Готовность к аудиту в другом смысле: исходный код по любой из двух
    лицензий
12. Что ревьюер получает сегодня, а что пока остаётся планом
13. Где довод не работает
14. Что дальше
