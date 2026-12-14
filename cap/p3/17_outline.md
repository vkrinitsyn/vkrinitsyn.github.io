---
published: false
---

# 3.17 Notifications - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Three statuses in one chapter**
   Settles the R2 position before anything else: `yt-cluster/alerts.md` opens
   "Design of 2026-11-05, with the owner's decisions. Nothing here is built",
   so every channel, rule and route in it is проект; the sink beneath it is
   shipped (`yt-cluster/ytserv/src/state/alert.rs`) and проверено by a named
   public check (`yt-cluster-lite/tests/topology/85_alert.sh`); and a third,
   separate implementation of the same five channels is shipped and tested
   Rust in `signon/src/notify.rs`. The chapter is about all three and says
   which is which in every sentence.

2. **The floor: a node-local table that never fails its caller**
   `StateMachine::alert()` is the single sink: it logs first and persists
   second, on purpose, because the log line is the behaviour that existed
   before and the one thing that cannot itself fail; a failure to insert
   degrades to a WARN naming the table it could not reach. `yt_alert` is
   node-local and not replicated - the same divergence seen from three nodes
   is three rows, which is what you want when deciding which node is wrong.
   alerts.md principle 1: the table stays the floor, delivery is added on top,
   and a channel being down loses nothing. Source: `ytserv/src/state/alert.rs`
   module doc and `alert()`; `alerts.md` §Principles.

3. **What files, and what cannot: six sources and a node that is down**
   The shipped `Source` enum is recon, health, config, meter, apply and split
   - six, where `alerts.md` §What exists still names five, so the code is
   ahead of its own design doc and the chapter takes `alert.rs` as truth. Two
   classes only (Warning=2, Critical=3), deliberately the same scale
   `health.rs` uses so a reader learns no second one. The gaps are content: a
   node being down is no alert at all because no source files it; S3, sge and
   rppd cadence results do not reach the sink; a peer's alerts are invisible
   to other nodes. Source: `ytserv/src/state/alert.rs` (`Source`, `Class`),
   `alerts.md` §What exists.

4. **Filing deduplicates; it does not deliver**
   `REPEAT_AFTER` is 300 s per `(source, subject, pk)` and is deliberately not
   configurable - "one knob per alert is how an alerting system becomes
   unusable"; the seen-map is bounded at 4096 keys and swept. A clear resolves
   rather than deletes, because "this was broken for six hours last night" is
   the question asked the morning after and a delete cannot answer it;
   `alert_due` lets a per-pass check ask before it writes, and
   `alert_resolve_except` closes in one statement what an earlier process
   filed. `yt_info('E')` publishes open alerts (newest first, eight of them)
   plus filed and suppressed counters, because "0 alerts" and "the same alert
   400 times" look identical otherwise. All shipped; all read from
   `ytserv/src/state/alert.rs` and `ytserv/src/state/stat.rs`, and
   `85_alert.sh` asserts the open row appears under `yt_info('E')` as
   `alert.N`.

5. **An address is a secret, and a setting is a row that names it**
   The security claim of the chapter. A Slack or Teams webhook URL carries its
   own signature and a Telegram URL its bot token, so the address is the
   credential: `alerts.md` principle 4 keeps it in the secret store and has
   the setting row name it (`skv_store.open`, as S3's `secret` row does),
   never the value in a config row - module `F`, prefix `alert.`, one row per
   setting, checked at the statement that writes it, never `key=value` text in
   a value. `signon` enforces the same rule in shipped code: no address in a
   `Debug` text, a log line or an error, a reason scrubbed before a service
   answers with it, and every template param held as a secret too - with named
   tests (`an_error_never_carries_the_address`,
   `a_templates_params_are_never_shown`,
   `a_reason_is_one_short_line_and_a_secret_is_scrubbed`). Source: `alerts.md`
   §Principles, §Settings, §Decisions #4; `signon/README.md` §Notifications;
   `signon/src/notify.rs` (`Channel::secrets`, the hand-written `Debug`).

6. **No row data unless the channel asked for it**
   `yt_alert.pk` and `.detail` can hold row values, so a message carries
   class, source, subject, node and count unless a channel has `detail`
   switched on. This is chapter 14's redaction rule applied to the outbound
   path, and the owner's decision was explicitly "off by default, `detail` on
   per channel" rather than either "always" or "never" - the alternative that
   was rejected matters, because a redacted alert is sometimes unactionable.
   Source: `alerts.md` §Principles 5, §Decisions #3; redaction is on the
   planned unit-test list in §Tests, so it is проект here and tested only on
   the `signon` side.

7. **The same five channels, specified twice**
   Slack incoming webhook (`{"text": ...}`), a Teams Workflows webhook as one
   Adaptive Card, Telegram's Bot API `sendMessage`, a generic JSON webhook,
   and email: the planned set in `alerts.md` §Libraries and the shipped set in
   `signon/README.md` §Notifications are the same five, and the duplication is
   deliberate rather than an oversight. `ytserv` refuses a second HTTP and TLS
   stack because `hyper` is already compiled in through tonic (confirmed:
   `ytserv/Cargo.toml` has `hyper` "already built for tonic" and no
   `reqwest`), while `signon`'s `notify` feature is `["dep:reqwest"]`; no
   Cargo.toml in the tree depends on `signon`. Also recorded: `lettre` 0.11 is
   the one new crate email would add and is to be measured before it is
   accepted, PagerDuty and Opsgenie are reached through the generic webhook,
   and `teloxide` and `slack-morphism` were refused as whole bot frameworks
   for one POST.

8. **Beyond the five, a messenger is a template fixed at build time**
   The only template mechanism that exists anywhere in the sources, and it is
   `signon`'s: `build.rs` reads a TOML file, checks it and writes it out as
   Rust, so no file is read and no TOML parsed at run time and a bad template
   stops the build; the crate's own `notify-templates.toml` carries sixteen
   (`discord`, `google_chat`, `mattermost`, `rocket_chat`, `wecom`, `lark`,
   `dingtalk`, `webex`, `pushover`, `pagerduty`, `opsgenie`, `ntfy`,
   `ntfy_token`, `gotify`, `zulip`, `matrix`), a site that names its own file
   replaces the whole set, and run time supplies only params as
   `NOTIFY_<TEMPLATE>_<PARAM>`. What fills a place, including `{unique}` for a
   field that must not repeat; a value is escaped by the encoder so no
   character of a message can break the body; `ok_field`/`ok_value` for
   services that answer 200 either way; and the hard limit of the design - a
   template sends what it is told and computes nothing, so Lark's and
   DingTalk's signed requests are out of reach. Written from public
   documentation and tried against a receiver of our own, not against the
   services. Source: `signon/README.md` §More messengers,
   `signon/src/notify/template.rs`, `signon/notify-templates.toml`.

9. **Three kinds of limit: the service's, the message's, the request's**
   The thesis's "limits" is three different things and the chapter separates
   them. The service's (проект, `alerts.md` §Channel limits): Slack one per
   second with short bursts and a 429 carrying `Retry-After`, Telegram one per
   second per chat, twenty a minute in a group, about thirty a second overall,
   Teams honestly marked "Not checked" with the Office 365 connector
   retirement as the reason to build on Workflows only, email the relay's own
   - each channel its own rate limit, retries doubling to a cap, and what is
   over the limit joining the next digest rather than being dropped. The
   message's (shipped, `signon`): text cut at 3500, title at 200, a link label
   at 100, a link dropped if not http(s) or over 1000 characters, a Telegram
   message held to 4096 UTF-16 units with the title and link kept - and
   `the_longest_message_is_within_each_services_limit` checks every built
   template against its service's figure. The request's (shipped): 5 s a
   request, one retry only when a 429 names a wait of at most 5 s, a second
   429 or an unreadable wait is the error, a refused message never retried, no
   redirect followed, https unless `allow_http` for a receiver on a private
   network. One channel failing does not stop the others: `send` goes to all
   at once and answers a `Delivery` per channel in order.

10. **A storm is one message, and so is a clear**
    The rules, borrowed from Prometheus Alertmanager in the smallest form that
    works and all проект: route by class and source to channels
    (`critical=oncall,ops`, `warning=ops`), a group wait of about 30 s to
    catch the rest of a storm, a repeat after hours which is a different
    number from `REPEAT_AFTER` because that one is for filing, one message
    when `alert_clear` closes it, and silence by source and subject until a
    time for maintenance. Inhibition, quiet hours and escalation wait until
    someone asks. The principle behind it: 200 alerts in a minute are a
    digest, not 200 messages. Source: `alerts.md` §Rules, §Principles 6.

11. **Who sends when there is no leader to send**
    The decision the whole delivery design turns on, with its rejected options
    stated. Each node sending its own is simple and needs no leader, but one
    problem on seven nodes is seven messages and every node needs internet
    access; the leader sending gives one voice and is silent the moment alerts
    matter most; so: the leader sends, grouping by `(source, subject)` and
    naming the nodes, over a new call in `rg.proto`, and a node that finds no
    leader - or none that answers for a while - sends for itself and marks the
    message so. Rows in `yt_alert` stay per node either way, and it is built
    in steps from option A. The queue is in memory first because the database
    may be the very thing that is unhealthy, with a `yt_alert.notified` column
    to resend after a restart and at-least-once as the accepted contract: a
    repeat beats a loss. Source: `alerts.md` §Who sends, §Principles 3,
    §Decisions #1, #2; §Order of work gives the four steps.

12. **Who watches the watcher**
    The thesis's last clause, answered case by case from `alerts.md` §Who
    watches the watcher: a node down is filed by the leader once the ping loop
    has held a peer down past a limit, under a new `Node` source; the leader
    down is filed by the next leader once elected, or by a node after its
    fallback; a node's database down already reaches the log and the in-memory
    queue still sends it; and the whole cluster down or its network cut cannot
    be seen from inside at all. For that last case the design chooses an
    outside monitor that takes the nodes from the built-in DNS - the alias's A
    records, the CNAME naming the leader - and calls `yt_info` on each over
    PostgreSQL, which proves SQL works as well, with no answer from any node
    as the alert. The security property is the point: no outbound heartbeat,
    no URL and no secret anywhere in that path. Its price is stated too -
    `serve_dns` on, which is off by default, port 5353, PostgreSQL reachable
    from the monitor, and a role that may call `yt_info`; and two things are
    still open, whether such a role may call `yt_info` at all and what
    `yt_info` answers while a node's ytserv or database is down.

13. **What a notification does not reach**
    The chapter's honest boundary, and three cross-links corrected rather than
    assumed. Chapter 16's approval gate notifies nobody: `etcd/approval.md`
    publishes the waiting message's state at `/approval/{queue}/{key}` as an
    ordinary key to get and watch, so a reviewer pulls and is never told - and
    `signon` says the same of its own side, "nothing in the account routes
    sends through this by itself". Linked clusters are each on their own:
    nothing crosses the link, with roll-up to the upper cluster explicitly not
    chosen. Channels are the cluster's, with the database named in the
    message; per-database routes can come later. And the not-built list on the
    shipped side is a channel per user, a queue that outlives the process, and
    codes for a second sign-in factor. Source: `etcd/approval.md` §§The keys,
    The state; `alerts.md` §Decisions #6, #7; `signon/README.md`
    §Notifications.

14. **Where the argument fails**
    Concedes the real things. The delivery half of this chapter is a document:
    there is no `alert_out.rs`, no `http_out.rs` and no `yt_alert.notified` in
    the tree, so a reader who plans an on-call rotation on it has misread the
    chapter. The sink is tested for filing only - `85_alert.sh` drives a split
    vote to a blocked row and asserts the row, its class, that it is
    unresolved and that `yt_info('E')` shows it, and the stub HTTP receiver
    and stub SMTP server that would test sending are named in `alerts.md`
    §Tests as future work. Not one number in this chapter is measured, so R3
    has nothing to attach conditions to. Live channels are never in a suite,
    by decision. The `alert.` setting names are an example layout decided at
    build time, so Appendix B cannot carry them yet. And the outside monitor
    is the only answer to a total outage, which means the one failure that
    matters most is the one case handled entirely outside the product.

15. **What follows**
    Chapter 18 is the audit record and what being audit-ready means, and it is
    where the question this chapter cannot answer belongs: a notification
    leaves no audit trace in any source, and no source declares who may read
    `yt_alert` or at what LABAC level, which for a Part 3 subsystem is the
    obvious next question. Chapter 19 is the end-to-end `labac` check and the
    supply chain. Part 4 chapter 09 takes the other half of `alerts.md` -
    notification against stored message as two contracts - and Part 5 chapter
    04 takes the dashboard view of the same rows; neither is repeated here.

## What no source provides

- No measurement of any kind. Nothing in any source gives a delivery latency,
  a send rate, an observed storm size or a digest size, so the chapter carries
  no figure and R3 has nothing to govern. Every other Part 1 chapter has at
  least one number; this one would have none.
- No test of delivery. `topology/85_alert.sh` tests filing (split vote,
  blocked row, class 3, unresolved, `yt_info('E')`, and the 55000 SQLSTATE a
  client gets). The stub HTTP receiver and stub SMTP server that would test a
  send, a digest, a channel down and back, and sending with the database
  stopped are named as future work in `alerts.md` §Tests and do not exist.
- No settings reference. `alert.` rows are absent from `combined-config.md`
  (it mentions `yt_alert` only in a defect row and a catalog row), and
  `alerts.md` says the exact names are decided at build time, so Appendix B
  cannot carry this module and the chapter must print its example layout as a
  layout.
- `yt_alert`'s DDL is not in the sources read. No `create table yt_alert` was
  found in `ytpgc`'s SQL; the column set (`class`, `source`, `subject`,
  `detail`, `pk`, `resolved`) is reconstructed from the `insert` in
  `alert.rs`, the `update` in `alert_clear`, and the queries in `85_alert.sh`.
  A chapter that names columns should cite the extension file that creates
  them.
- Nothing says what `yt_info` answers while a node's ytserv or its database is
  down - `alerts.md` lists this as still to check - and the outside-monitor
  section's whole claim rests on it. Likewise whether a monitoring role may
  call `yt_info` at all.
- Teams limits are "Not checked" in the only source, and the Workflows
  migration dates are left to verify at build time, so one of the five
  channels has no limit to publish.
- No threat model for the outbound path. Nothing states what a compromised
  channel secret buys an attacker (post into the operator's channel? read
  anything back?), and nothing covers authenticity on the receiving end -
  whether an operator can tell a cluster message from a forged one. In the
  security part this is the question a reader will ask.
- No connection between an alert and the audit record of chapter 18, and no
  statement of who may read `yt_alert` or at what level. The alert table is
  operational data about the cluster's failures and no source gives it a LABAC
  level.
- No alert message catalogue. `alerts.md` says messages use the existing `t!`
  i18n, but no file of alert texts was found to cite, so the Russian edition
  has nothing to show for its own side; `signon`'s notify errors (`SO-E040` to
  `SO-E044`) are the only notification texts with published codes in six
  languages.
- Nothing in any source describes an operator actually using this - no
  runbook, no example of a real routing table in service, no account of a
  storm that happened. Every statement about operating it is derived from the
  design's own reasoning.

## In the contract, in no source read

- "Templates" in the plan's thesis is delivered only by `signon`, not by the
  cluster. The cluster's alert path has no templates at all: `alerts.md`
  specifies fixed per-channel payloads plus the existing `t!` i18n. If the
  thesis means cluster-side notification templates, no source supports them,
  and the chapter has to say the template mechanism is a library's and not the
  cluster's.
- The plan's pairing of `alerts.md` with `signon/README.md` §Notifications
  implies the cluster's alerts go out through `signon`. No source supports
  that. `signon::notify` is a library with no routes and no table;
  `alerts.md`'s library table does not name it; `ytserv/Cargo.toml` has no
  `reqwest` and no Cargo.toml in the tree depends on `signon`. The chapter can
  set the two side by side and explain the duplication, but it cannot present
  them as one path.
- "Who watches the watcher" has an answer on the cluster side only. Nothing
  watches `signon`'s notifier: `NOTIFY_TO` is the one outward alert it has and
  it exists for "someone subscribed".
- Notifications attached to the rest of Part 3 are not supported.
  `etcd/approval.md` has no notification hook of any kind (a reviewer watches
  a key), nothing in `secrets.md` or the sources read ties a key rotation or
  revocation to a message, and nothing ties an alert to an audit record. A
  reader will expect all three; the chapter must state their absence rather
  than supply it.
- Per-user and per-subject notification does not exist: `signon` lists "a
  channel per user" as not built, `alerts.md` defers per-database routes, and
  nothing addresses notifying an end user of anything.
- A queue that survives a restart does not exist on either side: `signon`
  lists it as not built, and the cluster's `yt_alert.notified` column is
  design only (absent from the extension SQL), so "at least once" is at
  present a property of a document rather than of a running system.
- Codes for a second sign-in factor over a channel are listed as not built in
  `signon`, so a Part 3 reader expecting message-delivered MFA gets nothing
  from this chapter.
- pillar numbers: the plan's Part 3 rows cite pillars elsewhere, but
  `vkrinitsyn.github.io/yt/pillars.md` contains no mention of alerts or
  notifications, so this chapter has no pillar to hang on.

## On the sources

Read in full: yt-cluster/alerts.md (11,960 bytes, dated 2026-11-05, owner's
decisions table, first line \"Nothing here is built\") - the chapter's primary
source and the only one that covers channels, rules, routing, limits and \"who
watches the watcher\"; signon/README.md §Notifications (feature `notify`) and
§More messengers, by template (feature `notify-templates`), plus §Environment,
§Languages and codes (SO-E040..E044), §Tests and the mail/welcome/unsubscribe
material at lines 121-161. Read as ground truth for what is shipped:
yt-cluster/ytserv/src/state/alert.rs (16,023 bytes - module doc, `Class`,
`Source`, `REPEAT_AFTER`, `alert`, `alert_clear`, `alert_due`,
`alert_resolve_except`, `alert_insert`, `alert_table`),
yt-cluster/ytserv/src/state/stat.rs (the `yt_info('E')` rows),
signon/src/notify.rs (1,615 lines, ~25 named tests from line 819 with a local
mock receiver), signon/src/notify/template.rs, signon/notify-templates.toml
(220 lines, sixteen templates), signon/Cargo.toml (`notify =
[\"dep:reqwest\"]`), yt-cluster/ytserv/Cargo.toml (hyper via tonic, no
reqwest, no signon dependency). Read for the named check:
yt-cluster-lite/tests/topology/85_alert.sh (204 lines - it exists and is public
under PolyForm Noncommercial, so the sink is \"tested\"; it asserts the filed
row, class 3, unresolved, `yt_info('E')` showing `alert.N`, and the 55000
SQLSTATE, and it does NOT test any delivery). Read for cross-links:
etcd/approval.md (4,650 bytes - no notification hook; a reviewer gets and
watches the key), yt-cluster/health.md §7 open question 3 \"Alert transport\"
(which alerts.md answers), yt-cluster/combined-config.md (searched: no
`alert.` module-F rows; `yt_alert` appears only in defect row B2 and catalog
row 25). Style read: cap/p1/16-consistency-as-configuration.md (29,938 chars,
13 H2 sections) and cap/p4/01-the-glue-moved-into-the-database.md (15,815
chars, 10 H2 sections) - the Russian standing headings are «Где довод не
работает» and «Что дальше», taken from ru/p1/16. MISSING / NOT FOUND: no
`alert_out.rs`, no `http_out.rs`, no `yt_alert.notified` anywhere in the tree,
so the delivery design is wholly unbuilt; no `create table yt_alert` in
`ytpgc`'s SQL; `pillars.md` has no alert or notification entry. DISCREPANCY to
carry into the chapter: alerts.md §What exists lists five sources, the shipped
`Source` enum has six (it adds `Split`, and `alert.rs` is dated 2026-11-25
against alerts.md's 2026-11-13), so the code is ahead of its design doc - the
chapter should cite alert.rs. R4 notes: `yt-cluster/**` and `signon` are
internal, so this chapter describes shipped behaviour and mechanism and must
not reproduce the decision log or dated deliberations verbatim - the owner's
decisions table in alerts.md is a decision log, and the chapter should carry
the decisions as mechanism (\"the leader sends; a node with no leader sends
for itself\") with the rejected options as engineering argument, not as a
dated minute. The plan's open item applies directly here: whether internal
identifiers may be named. This skeleton assumes mechanism plus public
identifiers, and the identifiers it uses (`yt_alert`, `yt_info('E')`, `alert.`
module `F`, `skv_store.open`, `NOTIFY_*`, the sixteen template names) all
appear in docs the author controls - confirm before writing. OVERLAP to avoid:
`alerts.md` is also the source for Part 4 ch 09 (notification against stored
message) and Part 5 ch 04 (the dashboard); this chapter must stay on channels,
secrets, limits and watching, and leave the two-contracts argument to 4.09.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три статуса в одной главе
2. Опора - таблица узла, которая никогда не подводит вызывающего
3. Кто заявляет, а кто не может: шесть источников и упавший узел
4. Запись дедуплицирует, но не доставляет
5. Адрес - это секрет, а настройка - строка, которая его называет
6. Данные строк не уходят, пока канал их не запросил
7. Одни и те же пять каналов, описанные дважды
8. Шестой мессенджер - это шаблон, закреплённый на сборке
9. Три вида предела: сервиса, сообщения и запроса
10. Шторм - это одно сообщение, и снятие тоже одно
11. Кто отправляет, когда лидера нет
12. Кто наблюдает за наблюдателем
13. Куда уведомление не доходит
14. Где довод не работает
15. Что дальше
