---
published: false
---

# 3.17 Notifications - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Two run results were read, and the rows they check are **tested**: the
nightly run `20261204-050027` (2026-12-04 05:00 UTC, build 1.21.11), its
`topology-1.log` (`85_alert.sh` 16 passed, 0 failed; suite 308/0) and its
`unit.log` (`ytserv` unit tests 1896 passed, 0 failed, 4 ignored, the
`state::alert::tests` among them); and `signon`'s public CI, `e2e` run
`47385705078` (2026-12-04 17:19 UTC, `main` at 1.2.0,
`cargo test --all-features`, 202 passed, the 24 `notify::` tests among them).
The nightly's `deps` suite builds `signon` with default features, without
`notify`. A test that exists but checks less than the row says leaves the
row **shipped**. `yt-cluster/alerts.md` opens "Nothing here is built", and a
search of `ytserv/src` found no `alert_out.rs`, `http_out.rs` or
`notified` column, so every row taken from it is **design**.

| Claim | Status |
|---|---|
| ytserv files every operational problem through one function into an alert table on the node | **shipped** - `yt-cluster/ytserv/src/state/alert.rs` module doc, `alert()` |
| The table is beside the config table, same schema; the extension creates both | **shipped** - `alert.rs` `alert_table` doc comment |
| 1.21.6 release notes name the table as where the split-brain check files | **shipped** - `yt-cluster/release-notes/1.21.6.md` (`yt_alert` source `split`; error code not reproduced) |
| A public topology script drives a row into the table and checks it | **tested** - `yt-cluster-lite/tests/topology/85_alert.sh`; nightly run `20261204-050027` `topology-1.log` 16/0 |
| The delivery design states nothing in it is built; its modules are not in the tree | **design** - `yt-cluster/alerts.md` line 3; §Modules; search of `ytserv/src` for `alert_out`, `http_out`, `notified` (only unrelated hits in `ping.rs`, `sge_worker.rs`, `ycoord.rs`) |
| signon `notify` ships in 1.0.0, five channels | **shipped** - `signon/release-notes/1.0.0.md` §New |
| signon `notify-templates` ships in 1.0.1 | **shipped** - `signon/release-notes/1.0.1.md` §New |
| The notifier is a library with no routes and no table, uses nothing of the account side | **shipped** - `signon/README.md` §Notifications (feature `notify`) |
| Notifier tests against a local receiver | **tested** - `signon/src/notify.rs` tests (`receivers`, `receiver` mocks); `signon` CI `e2e` run `47385705078`, all features, at 1.2.0 |
| ytserv does not depend on signon; ytproxy depends on it without `notify` | **derived** - `yt-cluster/ytserv/Cargo.toml` (no signon, no reqwest; `hyper` client); `ytproxy/Cargo.toml` lines 39, 66, 74 (features `labac`, `service-accounts`, `jwt-rust-crypto`, `opa` only) |
| The sink logs first (warning or error by class), then inserts | **shipped** - `alert.rs` `alert()` and its doc comment |
| A failed insert degrades to a warning log line naming the table; never fails the caller | **shipped** - `alert.rs` `alert()` error branch; `alerts.md` §What exists |
| A cluster stopped by a failed alert is worse than a lost alert | **shipped** - `alert.rs` module doc "Never fatal" (paraphrased) |
| Node-local, not replicated; one divergence on three nodes is three rows | **shipped** - `alert.rs` module doc; `alerts.md` §What exists |
| A table rather than NOTIFY or the etcds queue: survives restart, readable by existing monitoring, works with etcds and rppd off; NOTIFY ephemeral, the queue a build option | **shipped** - `alert.rs` module doc "A table, not NOTIFY" |
| One table per node, in the database the config table is in | **shipped** - `alert.rs` `alert_db` doc comment |
| The table stays the floor; delivery on top; a channel down loses nothing | **design** - `alerts.md` §Principles 1 |
| A row has class, source, subject, detail, row key | **shipped** - `alert.rs` `alert_insert`; DDL not read (no `create table` found, per outline) |
| Two classes, warning and critical, on the health monitor's scale | **tested** - `alert.rs` `Class` doc; unit test `a_class_orders_the_way_an_operator_reads_it` ok in nightly run `20261204-050027` `unit.log` |
| Six sources: recon, health, config, meter, apply, split | **shipped** - `alert.rs` `Source`; `alerts.md` §What exists lists five (doc lags code; not in prose) |
| recon files a blocked no-majority row at critical | **tested** - `85_alert.sh` assertions, nightly run `20261204-050027` `topology-1.log` (filed, class 3, names the table); `recon.rs` alert call |
| health files warnings and criticals and clears them | **shipped** - `ytserv/src/state/health.rs` lines 390-419 |
| config: databases replicated for; a setting refused where used | **shipped** - `alert.rs` `Source::Config` comment; `state/mod.rs` dbreg alerts; `state/url_secret.rs` module doc |
| meter: broken chain, differing member count | **shipped** - `alert.rs` `Source::Meter` comment; `state/meter.rs` |
| apply: a change failing here in SQL time after time, critical | **shipped** - `alert.rs` `Source::Apply` comment; `async_merge.rs`, `cluster.rs` calls (Critical) |
| split: a term two leaders issued subterms of, warning | **shipped** - `alert.rs` `Source::Split`; `split_brain.rs` line 256 (Warning); `release-notes/1.21.6.md` |
| Chapter 05's secret in a URL is refused where used, with an alert | **shipped** - `yt-cluster/release-notes/1.21.7.md` (error code not reproduced); `url_secret.rs` module doc |
| ytproxy files each column-encryption refusal and unopenable value as a critical row, own source, in the statement's database's alert table | **shipped** - `ytproxy/README.md` §Column encryption "Audit"; `ytproxy/src/colenc/source.rs` module doc and line 428 (class 3, source name described in words) |
| A node that is down writes no row; the design adds a node source filed by the leader | **shipped** (absence) - `alerts.md` §What exists; **design** - §Who watches the watcher |
| The design adds S3, sge and rppd timed-function sources | **design** - `alerts.md` §The flow, §Modules |
| Each node sees only its own rows | **shipped** - `alerts.md` §What exists |
| Same source, subject, row key filed once, then held back five minutes | **tested** (filed once, held back inside the window) - unit test `the_same_alert_is_filed_once_then_suppressed` ok in nightly run `20261204-050027` `unit.log`; **shipped** (five minutes) - `alert.rs` `REPEAT_AFTER`, `should_file`; `alerts.md` §What exists |
| The key separates rows of a table and separates sources | **tested** - unit tests `the_dedup_key_separates_rows_of_the_same_table`, `the_dedup_key_separates_the_sources` ok in nightly run `20261204-050027` `unit.log` |
| The window is not configurable: a knob per alert makes alerting unusable | **shipped** - `alert.rs` `REPEAT_AFTER` doc (paraphrased) |
| A clear sets a resolved time and forgets the key so the next files at once; resolve, not delete, to answer the morning-after question | **tested** (the key forgotten, the next files at once) - unit test `clearing_re_arms_immediately` ok in nightly run `20261204-050027` `unit.log`; **shipped** (the resolved time) - `alert.rs` `alert_clear` and doc |
| A per-pass check asks whether a row is due before its log line | **shipped** - `alert.rs` `alert_due` doc |
| A first pass resolves in one statement its own open rows no longer standing | **shipped** - `alert.rs` `alert_resolve_except` doc |
| yt_info's error view: open alerts newest first with time, class, source, subject, row, detail; filed and suppressed counters | **shipped** - `ytserv/src/state/stat.rs` lines 145-153; `alert.rs` `alert_list`; the count shown (8) cut as a code-only number |
| Without the counters, none and the same alert many times look the same | **shipped** - `stat.rs` comment line 145-147 (paraphrased) |
| The topology script blocks a row by split vote and checks the row, class 3, unresolved, yt_info shows it | **tested** - `85_alert.sh` lines 63-137; nightly run `20261204-050027` `topology-1.log` 16/0 |
| A webhook address carries its signature, a Telegram address its bot token; the address is the credential, as an SMTP password | **design** - `alerts.md` §Principles 4; **shipped** - `signon/README.md` §Notifications "An address is a secret" |
| Cluster: secrets in the store; settings name them as S3's do; never a value in a config row | **design** - `alerts.md` §Principles 4, §Libraries ("Secrets", store open described in words) |
| Settings are rows of a module, one per setting, checked by the writing statement, never `key=value` text; cluster scope with the database named in the message | **design** - `alerts.md` §Settings; module letter and prefix described in words |
| The layout (type, secret, chat, routes, group wait, repeat); names decided at build | **design** - `alerts.md` §Settings ("Example layout only") |
| signon: no address in Debug, log or error | **tested** - `signon/README.md` §Notifications; `signon/src/notify.rs` hand-written `impl fmt::Debug for Channel` (line 280); test `an_error_never_carries_the_address` ok in CI run `47385705078` |
| A service's reason is cut to one short line and scrubbed | **tested** - `signon/README.md`; `notify.rs` `scrub` (line 733); test `a_reason_is_one_short_line_and_a_secret_is_scrubbed` ok in CI run `47385705078` |
| Every template param held as a secret | **tested** - `signon/README.md` §More messengers; test `a_templates_params_are_never_shown` ok in CI run `47385705078` |
| Channels read from the environment or the same names from any source | **tested** - `signon/README.md` §Notifications (`Notifier::from_vars`, described in words); test `the_settings_name_the_channels` ok in CI run `47385705078` |
| An alert's key and detail can hold user row values | **design** - `alerts.md` §Principles 5; **shipped** - `alert.rs` `alert_insert` |
| A message carries class, source, subject, node and count; detail off by default, on per channel | **design** - `alerts.md` §Principles 5, decisions table row 3 (as mechanism) |
| Always / never / per channel argument | **derived** - from the design's choice; not a decision minute |
| It is chapter 14's rule applied outbound | **derived** - chapter 14 |
| Redaction is on the design's unit-test list | **design** - `alerts.md` §Tests |
| signon carries title, text, level, link and decides nothing about row data | **shipped** - `signon/README.md` §Notifications example; **derived** (no row-data rule) |
| The five channels and their payloads | **design** - `alerts.md` §Libraries; **tested** (signon) - `signon/README.md` §Notifications table; tests `each_channel_gets_its_own_shape`, `every_channel_is_delivered` ok in CI run `47385705078` |
| ytserv already builds an HTTP client over its own TLS for S3 and ClickHouse; the design adds no other | **design** - `alerts.md` §Libraries, "Not used"; `ytserv/Cargo.toml` `hyper` line ("also [s3]") |
| signon's `notify` turns on its own HTTP client | **shipped** - `signon/Cargo.toml` line 61 `notify = ["dep:reqwest"]` |
| No bot framework for one POST | **design** - `alerts.md` §Libraries "Not used" |
| PagerDuty and Opsgenie through the webhook (cluster); templates in signon | **design** - `alerts.md` §Libraries; **shipped** - `signon/README.md` §More messengers |
| Email the one new crate; conditional on its cost; else a webhook to the site's relay | **design** - `alerts.md` §Libraries closing paragraph |
| Teams on Workflows only; Office 365 connectors retired or retiring, per Microsoft's announcement | **design** - `alerts.md` §Channel limits note and §Sources (the announcement itself not read) |
| signon sends to all channels at once, one result per channel in order with place and label; one failing does not stop the others | **tested** - `signon/README.md` §Notifications; test `a_failing_channel_does_not_stop_the_others` ok in CI run `47385705078` |
| The only template mechanism is signon's; the cluster has fixed payloads and translated texts | **design** - `alerts.md` §Libraries ("Messages: the i18n already there"); **shipped** - `signon/README.md` §More messengers |
| Templates fixed at build: build script reads TOML, checks, writes Rust; errors stop the build; nothing read at run time | **shipped** - `signon/README.md` §More messengers; `signon/notify-templates.toml` header; test `the_build_reads_the_file_and_refuses_a_wrong_one` ok in CI run `47385705078` (**tested**: the build refuses a wrong file; nothing read at run time stays **shipped**) |
| Sixteen templates, named | **shipped** - `signon/README.md`; `notify-templates.toml` (16 tables counted) |
| A site's own file replaces the whole set | **shipped** - `signon/README.md`; `notify-templates.toml` header (env var described in words) |
| Run time gives only params, one env var each; a template in use when all are set | **tested** - `signon/README.md`; test `a_template_is_used_when_all_its_params_are_set` ok in CI run `47385705078` |
| Places: title, text, level in the template's words, link, label, a param, a fresh 32-hex-digit id per message | **shipped** - `signon/README.md` §More messengers; test `a_form_basic_auth_a_put_and_the_unique_keyword` ok in CI run `47385705078` (**tested**: a fresh id per message; the other places **shipped**) |
| A body is JSON or a form; a value escaped by the encoder; in an address one percent-encoded part, except a leading param | **shipped** - `signon/README.md`; `notify-templates.toml` header (`url`) |
| A template holds a message to the service's size | **shipped** - `signon/README.md` (`max_chars`, `max_title`, `max_link`, described in words) |
| A 200-either-way service can be told the answer field and value; WeCom, Lark, DingTalk | **shipped** - `signon/README.md` (`ok_field`, `ok_value`, described in words) |
| A template computes nothing; signed requests (Lark, DingTalk) out of reach | **shipped** - `signon/README.md` §More messengers |
| Written from public docs, tried against the crate's own receiver; send one before relying | **shipped** - `signon/README.md` §More messengers last bullet |
| Every built template makes a whole request | **tested** - test `every_template_of_the_build_makes_a_whole_request` ok in CI run `47385705078` |
| Slack, Telegram, Teams, email limits as tabled | **design** - `alerts.md` §Channel limits (figures as the design records them from Slack's and Telegram's pages; those pages not re-read) |
| Per-channel rate limit, doubling retries to a cap honouring Retry-After; excess to the next digest, not dropped; email digest by default | **design** - `alerts.md` §Channel limits |
| Message limits 3500 / 200 / 100 / non-http(s) or >1000 link left out / Telegram 4096 UTF-16 units with title and link | **tested** - `signon/README.md` §Notifications "Limits"; tests `a_long_text_is_cut_and_a_subject_is_one_line`, `a_telegram_message_fits_with_its_title_and_link`, `a_plain_message_and_a_link_that_is_no_web_address` ok in CI run `47385705078` |
| Templates carry the same three limits per template; the longest message of each is within its service's limit | **tested** - `notify-templates.toml` header; test `the_longest_message_is_within_each_services_limit` ok in CI run `47385705078` |
| Request limits: 5 s; one retry on a 429 naming at most 5 s; second 429 or unreadable wait is the error; refused never retried; no redirect; https unless allowed | **tested** in part - `signon/README.md` §Notifications "A send is bounded"; tests `a_rate_limit_is_waited_out_once_when_it_is_short`, `a_second_rate_limit_is_the_error_and_a_dated_wait_is_read`, `only_https_unless_allowed_and_no_redirect_is_followed` ok in CI run `47385705078` (**tested**: the waits, the second 429, an unreadable wait, https, no redirect; **shipped**: the 5 s bound, a refusal not retried - no test checks them) |
| The notifier gives up quickly; the design queues and digests | **derived** - from the two descriptions |
| Rules borrowed from Alertmanager: route, ~30 s group wait, repeat after hours (not the filing window), one resolved message, silence until a time | **design** - `alerts.md` §Rules, §Settings example routes |
| 200 alerts in a minute are a digest | **design** - `alerts.md` §Principles 6 |
| Inhibition, quiet hours, escalation not in the design | **design** - `alerts.md` §Rules last line |
| Each node sends: no leader needed, seven messages, internet on every node; leader only: silent with no leader | **design** - `alerts.md` §Who sends table (as argument, not as a decision minute) |
| Leader sends, node falls back; follower forwards over a new peer call; leader groups by source and subject naming nodes; fallback marked; rows per node | **design** - `alerts.md` §Who sends (proto file described in words) |
| Queue in memory first; a column marks what was sent; restart resends; existing rows count as sent; at least once | **design** - `alerts.md` §Principles 3, §Modules (extension upgrade row) |
| Delivery never blocks or fails the sink | **design** - `alerts.md` §Principles 2 |
| Node down filed by the leader after the ping loop; leader down by the next leader or fallback; database down logged and still sent | **design** - `alerts.md` §Who watches the watcher |
| Whole cluster down: outside monitor from built-in DNS (A records, CNAME to leader), yt_info over PostgreSQL; no answer is the alert; any SQL runner | **design** - `alerts.md` §Who watches the watcher |
| No outbound heartbeat, address or secret | **design** - `alerts.md` §Who watches the watcher |
| A heartbeat would need an address and credential on every node and is silent when the network is cut | **derived** |
| Price: built-in DNS on (off by default), its port and PostgreSQL reachable, a role that may call yt_info | **design** - `alerts.md` §Who watches the watcher (setting name and port described in words) |
| signon's notifier has no watcher; a send answers its caller | **shipped** - `signon/README.md` §Notifications; **derived** (absence) |
| Chapter 16's gate notifies nobody; the state is a key to get and watch | **shipped** - `etcd/approval.md` §The keys; no notification hook found in `approval.md` |
| Nothing in signon's account routes sends through the notifier | **shipped** - `signon/README.md` §Notifications last paragraph |
| Linked clusters each on their own; nothing crosses; no roll-up | **design** - `alerts.md` decisions table row 7 (as mechanism) |
| Channels are the cluster's; per-database routes later | **design** - `alerts.md` §Settings, decisions table row 6 |
| signon not built: channel per user, queue outliving the process, second-factor codes | **shipped** (statement) - `signon/README.md` §Notifications "Not built" |
| Nothing ties chapter 15's rotation or revocation to a message beyond ytproxy's unopenable-value alert | **derived** - absence in the sources read; ytproxy row above |
| No channel, rule, route, queue or sender in the tree | **derived** - search above |
| Tests of sending (stub receivers, storm digest, channel down and back, database or leader stopped) are on the design's list only | **design** - `alerts.md` §Tests |
| Live Slack, Teams, Telegram, SMTP never in a suite | **design** - `alerts.md` §Tests |
| Cluster settings cannot go into Appendix B | **derived** - `alerts.md` §Settings ("decided at build time") |
| Nothing measured | **derived** - absence in every source read |

Cut by the disclosure rules and not in the prose: the sink's history and the
live runs its code comments recount; the bound on the deduplication map and
the number of open alerts the view shows (code only); what a disabled mailer
reports for an email channel; whether a monitoring role may call `yt_info` and
what it answers while a node is down (open points in the design); who may
read the alert table and at what level; the outbound path's threat model; the
order of work and the decision table's dates and rejected options as minutes;
the design's test-message call; the error codes in the release notes.
