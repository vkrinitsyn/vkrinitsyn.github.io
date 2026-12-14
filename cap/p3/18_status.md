---
published: false
---

# 3.18 Audit, and being audit-ready - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

No run result of `yt-cluster-lite/tests/topology/34d_colenc.sh` was read (a search
of the test tree for a recorded run was stopped unfinished), so no row is
tagged **tested**; the script is named as "listed, no run result read".
`signon` 1.2.0 is "Not published yet" in its release notes, but crates.io
lists it as published on 2026-11-29, so its audit row is **shipped**. YT
Cluster 1.21.7 is published 2026-11-28.

| Claim | Status |
|---|---|
| The audit table's contract: who, what (column, rows), when, never a value | **shipped** - `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` comment above `yt_audit` |
| Three readers: auditor, operator, the cluster itself | **derived** - from the DDL comment ("read with SQL on any node") and `ytserv/src/state/colenc_job.rs` `colenc_confirmed` |
| The chapter claims no compliance; no source works through an auditor's selection | **derived** - absence in the sources read |
| The audit table is in the extension's schema beside config and job tables | **shipped** - `yt_cluster--1.21.sql` (`@extschema@.yt_audit`, `yt_config`, `yt_job`) |
| Eight columns: uuid id, time default now(), who, via, action, subject as db.schema.table.column, rows as key/count/range, detail | **shipped** - `yt_cluster--1.21.sql` `CREATE TABLE ... yt_audit` (column names described in words) |
| Actions decrypt, encrypt, refuse, label, apply, revert, rotate; compact from ytserv | **shipped** - DDL comment on `action`; `colenc_job.rs` `colenc_confirm` insert |
| No column holds a value | **shipped** - DDL comment "never a value"; `ytproxy/README.md` §Column encryption "Audit" |
| A uuid id because rows are written on many nodes and no shared sequence numbers them | **derived** - from the job table's comment on its id (`yt_cluster--1.21.sql`, `yt_job`) |
| pg_dump carries its rows | **shipped** - `pg_extension_config_dump('@extschema@.yt_audit', '')` |
| Shipped in SQL 1.21, YT Cluster 1.21.7 and lite 1.21.7 release notes name it | **shipped** - `yt-cluster/release-notes/1.21.7.md` §Transparent column encryption; `yt-cluster-lite/release-notes/1.21.7.md` §New |
| Row trigger refuses update and delete; statement trigger refuses truncate; one function raises insufficient privilege naming the operation | **shipped** - `yt_cluster--1.21.sql` `yt_audit_append_only()` and the two triggers (trigger names and error code described in words) |
| The extension grants no privilege; operator grants INSERT to the proxy's audit login, SELECT to readers | **shipped** - DDL comment above `yt_audit` |
| A role granted UPDATE, DELETE, TRUNCATE is refused each, and the row stays | listed, no run result read - `yt-cluster-lite/tests/topology/34d_colenc.sh` C2 and the check after it |
| ytctl makes the table, function and triggers where missing, same columns | **shipped** - `yt-cluster/ytctl/src/actions/server_config.rs` `audit_ddl` and its call; unit test in the same file listed |
| ytctl registers it for replication and says, in every run, when the two triggers are not both there | **shipped** - `ytctl/src/actions/job_table.rs` (trigger count after `setup_trigger`; message key described in words) |
| Seven places a value shows in PostgreSQL; pgaudit records statements, which carry values | **derived** - chapter 14 (its source `yt-cluster/secrets.md` §Where a secret shows in PostgreSQL) |
| A trail of values is a second plaintext copy on every node, replicated and dumped | **derived** - from the above and the dump registration |
| Same rule as chapters 14 and 17: no row value unless asked | **derived** - chapters 14, 17 |
| ytproxy records each decrypt, encrypt, label update, job request and refusal, log first | **shipped** - `ytproxy/README.md` §Column encryption "Audit"; `ytproxy/src/colenc/source.rs` `write_audit` (log line before insert) |
| With the connection setting, a row in the statement's database's audit table, naming ytproxy as writer | **shipped** - `ytproxy/README.md` (setting described in words); `source.rs` insert with `via = 'ytproxy'` |
| The documented connection uses socket peer authentication, no password | **shipped** - `ytproxy/README.md` §Column encryption example config comment |
| A row not written leaves a warning that the log has it | **shipped** - `source.rs` `write_audit` warnings |
| Refusal and unopenable value also to the alert table | **shipped** - `ytproxy/README.md` "Audit" |
| A batch recorded under the job's kind, requester as who, count and range, job id in detail | **shipped** - `source.rs` batch `Record` (`rows: "{count}: {first} .. {last}"`, `detail: "job {id}"`, `who: by`); `ytproxy/README.md` "Jobs" |
| ytserv writes compact, itself as writer, the node as who, job id as rows, outcome as detail | **shipped** - `colenc_job.rs` `colenc_confirm` (closed source; mechanism only) |
| Proxy audit in ytproxy 0.3.x; compaction row in YT Cluster 1.21.7 | **shipped** - chapter 14 (0.3.1 carries 0.3.0, release notes not re-read); `yt-cluster/release-notes/1.21.7.md` |
| Apply done only when every live node has compacted; leader reads compaction rows and compares with members | **shipped** - `colenc_job.rs` `colenc_confirmed`; `ytproxy/README.md` "Jobs" ("done once each live node has said so") |
| A live member not yet spoken keeps the job running; a down member named; a failed compaction reported with reason after retries | **shipped** - `colenc_job.rs` `colenc_confirmed`, `colenc_compact` (retry count not printed: code only) |
| The audit table must replicate for an apply to finish; synced like the job table | **derived** - from the above; **shipped** - DDL comment "Synced like yt_job" |
| Job table: replicated, insert to ask, cancel, leader writes the other states, requester login, approving leader's uuid, history per transition, rows updated | **shipped** - `yt_cluster--1.21.sql` comment and DDL of `yt_job` (column names described in words) |
| Alert table: node-local, three nodes three rows, resolved time instead of delete | **shipped** - `yt_cluster--1.21.sql` comment and DDL of `yt_alert` |
| The three-table comparison | **derived** - from the three definitions |
| lsr: proxy logs in as one of the person's group roles; rls: the proxy's own login entered by the session lock with role and claims | **shipped** - `ytproxy/README.md` §Rewriting the SQL ("A person's node user", `mode = "rls"`); chapters 10, 11 |
| Native logs name a group role or the proxy | **derived** - from the two modes |
| who is signon's account id, or the requester from the job's signed params | **shipped** - DDL comment on `who`; `colenc_job.rs` module doc (`by`, signed params) |
| A trigger would see the role; the proxy knows the account | **derived** |
| signon's events: kinds, account or none (worth recording), address lowercased, client address, user agent, route in for counting per provider, time | **shipped** - `signon/schema.yaml` table `auth_events` (table and kind names described in words); `signon/DESIGN.md` item 7 |
| Schema describes it as append-only, never a password or token | **shipped** - `signon/schema.yaml` table description |
| The recorded client address under a vouching Worker | **shipped** - `signon/README.md` §Environment (`CLIENT_IP_KEY`, described in words); chapter 06 |
| Best effort: failure logged, never in the response; the two-sentence reason | **shipped** - `signon/src/db.rs` §audit doc comment on `log_event` (paraphrased) |
| The audit table makes the opposite choice for an apply | **derived** - section 6 against `db.rs` |
| Coverage of the audit table is the column-encryption engine's actions | **derived** - writers in `source.rs` and `colenc_job.rs` |
| signon audit of label and grant changes | **shipped** - crates.io lists `signon` 1.2.0, published 2026-11-29, not yanked; `signon/release-notes/1.2.0.md` §New (still "Not published yet"). Corrected from **design** |
| Sign-off record per approval or veto: account, time, hash, synced table | **design** - chapter 16 (its source: the no-code design in `ytcluster_ui`, not re-read for this chapter); the gate's state deleted on release, `etcd/approval.md` §The state |
| Pillar 24 text | **shipped** (statement) - `vkrinitsyn.github.io/yt/pillars.md` line 38 |
| Extension MIT, from yt-cluster-lite; packages' licence says so | **shipped** - `yt-cluster-lite/LICENSE`; `yt-cluster/ytctl/LICENSE` paragraph on the extension |
| ytctl, ytserv dual-licensed: PolyForm NC 1.0.0 or DBinvent commercial; evaluation free, no cap on nodes or features | **shipped** - `yt-cluster/ytctl/LICENSE` header and "Evaluation" |
| ytproxy, signon, etcds, rppd, sge, diff-doc-rs MIT | **shipped** - each repo's `LICENSE`; `signon/COPYRIGHT` and `signon/Cargo.toml` `license = "MIT"` |
| yt-cluster-lite/tests dual-licensed as the package | **shipped** - `yt-cluster-lite/tests/LICENSE` |
| Private read-only copy per customer, public repos pinned by commit not copied | **design** - `yt-cluster/osi_watermark.md` §Repos (marking mechanics not reproduced) |
| Open comparison tool | **design** - `osi_watermark.md` §Main idea, §Comparison tool |
| Byte-for-byte rebuild of server binaries and the extension's library; depends on build work still to do | **design** - `osi_watermark.md` §The code they have is the one we build |
| Open source the goal; source-available under agreement is not OSI open source | **design** - `osi_watermark.md` opening paragraphs |
| Disclosure policy and supported-version tables published | **shipped** - `yt-cluster-lite/SECURITY.md`; `sge/SECURITY.md` |
| Nothing measured; no worked read-back; no retention rule | **derived** - absence in every source read |
| The public LABAC environment seals no column, so writes no audit row | **derived** - chapter 14 §Status |

Cut by the disclosure rules and not in the prose: who besides the grantees may
alter the table, and how; the upgrade path's handling of an existing table
and its warnings; whether the authentication table is protected beyond its
description; what leaves no row (row-access decisions, configuration changes,
approvals) beyond the two designed records; the ordering of rows from
different nodes' clocks; the marking mechanics, repositories layout and
limits of the source-review design; the review history in code comments; the
error codes, trigger and function names, and the setting names.
