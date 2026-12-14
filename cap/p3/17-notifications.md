---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "17"
order: 317
title: "Notifications"
permalink: /cap/3/17-notifications/
---

# 17. Notifications

> Chapters 13 to 16 each stop at the same place: something is refused, or
> something waits, and someone has to be told. This chapter is what telling is
> in YT Cluster and beside it, and it carries three statuses. Under everything
> is a sink that files an operational problem as a row on the node that saw it:
> **shipped**, **tested** in the nightly, and it sends nothing. Above it is a
> design that turns rows into messages on five channels - Slack, Teams,
> Telegram, a generic webhook and email - with addresses kept as secrets, no
> row data by default, storms grouped, a limit per channel, and a leader that
> sends with a node that falls back: none of it is built, so all of it is
> **design**. Beside both is `signon`'s notifier, a library that sends to the
> same five and to more through templates fixed at build time: **shipped** in
> `signon` 1.0.0 and 1.0.1, **tested** in the crate's public CI, and not wired
> to the cluster. The chapter takes each apart, says who
> watches the watcher, and names what no notification reaches. Nothing in it is
> measured. The reader should finish able to say, for any message they expect,
> whether something files it, whether anything sends it, and what it may carry.

## Three statuses in one chapter

The status comes first, because the three parts are easy to read as one
system and they are not.

- **The sink is shipped.** `ytserv` reports every operational problem through
  one function that files it into an alert table on the node. The table lives
  beside the cluster's configuration table, in the same schema; the extension
  creates both. YT Cluster's 1.21.6 release notes name the table as where the
  split-brain check files what it finds. The public topology suite carries a
  script that drives a row into the table and checks it, and it passed in the
  nightly run of 2026-12-04 05:00 UTC, with the sink's own unit tests in the
  same run: the sink is **tested**.
- **Delivery is design.** The cluster's design for turning rows into messages
  states at its head that nothing in it is built, and none of the modules it
  names is in the tree. Every channel, rule, route and sender on the cluster
  side of this chapter is **design**.
- **`signon`'s notifier is shipped, beside the cluster.** The feature `notify`
  ships in `signon` 1.0.0 and sends to the same five channels; the feature
  `notify-templates` ships in 1.0.1 and adds any messenger a template can
  describe. It is a library with no routes and no table, and it uses nothing of
  the account side, so a service with no accounts can use it alone. Its tests
  run against receivers of their own, and they passed in the crate's public
  CI with both features on, at 1.2.0: it is **tested**. The nightly builds
  `signon` with its default features, which leave the notifier out.

The two halves are not one path. `ytserv` does not depend on `signon`, and
`ytproxy`, which does, builds it without `notify`; the cluster's design names
its own channels on its own HTTP client. So the chapter sets them side by side
and says which is which in every section. That they are separate is **derived**
from the crates' manifests.

*Examples: `ex/p3/17-the-sink-in-the-nightly/`, `ex/p3/17-the-notifiers-own-tests/`.*

<figure>
<img src="/cap/img/p3-17-two-halves.svg" alt="three parts side by side - in ytserv the sink that files a row into the alert table on the node, tested, with yt_info's error view over it; on top of it the delivery design of route, group wait, a sender and five channels, none built; and beside both, not wired to either, signon's notifier with the same five channels and sixteen templates, tested in its own CI - with ytserv not depending on signon and ytproxy building it without notify">
<figcaption><b>Figure 3.17.1.</b>
Three parts, not one path. The cluster files and shows; what would send its
rows is a document; the library that does send lives beside the cluster and
is not connected to it.
</figcaption>
</figure>

## The floor: a node-local table that never fails its caller

The sink is one function, and its contract is in its order of work.

- **It logs first and persists second.** The log line, at warning or error by
  the alert's class, is written before anything touches the database, so it
  never depends on the database being reachable. Then the row is inserted.
- **It never fails its caller.** A row that cannot be inserted degrades to a
  second log line, at warning, that names the table it could not reach and
  says the alert is in the log only. A cluster that stopped working because it
  could not file an alert would be worse than one that lost the alert; that
  is the sink's stated rule.
- **It is node-local and not replicated.** An alert is about this node's view.
  The same divergence seen from three nodes is three rows, which is what an
  operator wants when deciding which node is wrong.
- **It is a table, not `NOTIFY` and not a queue.** A row survives a restart,
  any monitoring that already reads PostgreSQL can read it, and it works with
  the embedded `etcds` and `rppd` switched off. A `NOTIFY` reaches only the
  sessions listening at that instant, and the `etcds` queue is a build option,
  so neither can be the floor; either can be laid on top.
- **One table per node**, in the database the configuration table is in,
  however many databases the node replicates for.

The design above it keeps this as its first principle: the table stays the
floor, delivery is added on top, and a channel that is down loses nothing.
**Shipped** for the sink; **design** for what rests on it.

*Example: `ex/p3/17-a-sink-and-a-sender-model/`.*

## What files, and what cannot: six sources and a node that is down

An alert row has a class, a source, a subject, a detail and, for a problem
with one row, that row's key. The classes are two, warning and critical, on
the same scale the node's health monitor already uses, so an operator reads
one scale and not two.

The sources are six, each a subsystem speaking:

| source | what it files |
|---|---|
| recon | a row the nodes disagree on and no majority decides, which it blocks, at critical |
| health | the health monitor's warnings and criticals, and their clearing |
| config | the databases a node replicates for, and a setting refused where it is used |
| meter | the billing ledger: a broken chain, a member's count that differs |
| apply | a change whose apply fails here in SQL, time after time, at critical |
| split | a term two leaders issued changes in at once, at warning |

The configuration source is where earlier chapters' refusals land: chapter
05's secret written into a URL is refused where it is used, with an alert, and
YT Cluster's release notes say so. **Shipped**.

A second writer files into the same kind of table. `ytproxy` writes each
refusal of a column-encryption statement, and each value that does not open,
as a critical row under a source of its own, in the alert table of the
statement's database, beside the audit row chapter 14 described. **Shipped**
in `ytproxy` 0.3.x; its README says so.

A node that is down is not among the sources: a node that is down writes no
row of its own. The delivery design adds a node source, filed by the leader;
section 12 has it. It adds three more: the S3 store, the schema jobs `sge`
runs, and `rppd`'s timed functions. Each node sees only its own rows.
**Shipped** for the six, and **tested** for the two classes and for recon's
row at critical; **design** for the additions.

*Example: `ex/p3/17-the-sink-in-the-nightly/`.*

<figure>
<img src="/cap/img/p3-17-who-files.svg" alt="six sources inside ytserv - recon, health, config, meter, apply, split - and ytproxy as a second writer under a source of its own, each filing through one function into the alert table of its node, warning or critical, with yt_info's error view reading it; a node that is down writes nothing, and the node, S3, sge and rppd sources are design">
<figcaption><b>Figure 3.17.2.</b>
Who writes an alert. Six subsystems of the node and one proxy beside it file
rows; a node that is down files nothing of its own, and the sources that
would cover it are design.
</figcaption>
</figure>

## Filing deduplicates; it does not deliver

A health check runs on a tick and recon re-checks a blocked row on every
round, so an unresolved problem would add a row every few seconds and bury
the others. The sink holds a repeat back.

- **One key, one window.** The same source, subject and row key is filed once
  and then held back for five minutes. Two divergent rows of one table are two
  problems, and health and recon unhappy about the same table are two sources;
  the key separates both. The window is not a setting, so that no alert
  grows a knob of its own: a knob per alert is how an alerting system becomes
  unusable.
- **A clear resolves; it does not delete.** When a condition clears, its open
  rows get a resolved time and the key is forgotten, so the next occurrence
  files at once rather than waiting out the window. Whether something was
  broken for hours overnight is the question asked the next morning, and a
  delete cannot answer it.
- **A check can ask first.** A check that runs every pass asks whether a row
  is due before it writes its own log line, so its line appears when the row
  does and not on every pass.
- **A first pass closes what it no longer sees.** A check run for the first
  time since a start cannot know what an earlier process filed, so it resolves
  in one statement every open row of its own that it does not find standing.

What an operator reads is `yt_info`. Its error view lists the open alerts,
newest first, each with its time, class, source, subject, row and detail,
with two counters beside them: how many were filed and how many were held
back as repeats. Without the counters, no alerts and the same alert four
hundred times look the same.

None of this sends anything. Filing is the whole of the shipped behaviour: a
row, a log line, and a view. **Tested**: the topology script blocks a row by
a split vote and checks the row, its class, that it is unresolved and that
`yt_info` shows it open, and the sink's unit tests check that a key files
once and is then held back, that the key separates rows and sources, and
that a clear re-arms it, all in the nightly run of 2026-12-04 05:00 UTC. The
window's length, the resolved time, the check that asks first and the first
pass are **shipped**.

*Examples: `ex/p3/17-the-sink-in-the-nightly/`, `ex/p3/17-a-sink-and-a-sender-model/`.*

<figure>
<img src="/cap/img/p3-17-filed-once.svg" alt="a timeline of one alert key - the first occurrence filed as a row with a log line, repeats inside the window held back and counted, a clear that sets a resolved time and forgets the key, and the next occurrence filed at once - with yt_info's error view showing the open rows and the filed and held-back counters, and nothing sent">
<figcaption><b>Figure 3.17.3.</b>
Filed once, held back, resolved. The window keeps the table readable and the
counters keep a repeat visible; a clear keeps the row and re-arms the key.
None of it sends anything.
</figcaption>
</figure>

## An address is a secret, and a setting is a row that names it

This is the chapter's security claim, and both halves state it the same way.

A Slack or Teams webhook address carries its own signature, and a Telegram
address carries the bot's token. Whoever has the address can post. So the
address is the credential, as an SMTP password is.

**In the cluster's design**, every such value stays in the secret store of
chapter 05. A channel's settings name the secret, the way the S3 settings
name theirs, and the node opens it from the store when it sends; no secret is
ever a configuration row's value. The settings are rows of the configuration
table's settings module, one row per setting, each checked by the statement
that writes it, never a value of `key=value` text. They are the cluster's,
with the database a message is about named in the message. The design shows
a layout - a channel's type, the secret it names, its chat or recipient, the
routes by class and source, the group wait and the repeat interval - and says
the exact names are decided when it is built, so this book prints none of
them. **Design**.

**In `signon`'s notifier, shipped**, the same rule is held in code:

- No address appears in a debug text, a log line or an error. A channel's
  debug form is written by hand to leave it out.
- A reason a service answers with is cut to one short line and scrubbed of
  the address before it is returned.
- Every parameter of a template - an address, a token, a room - is held as a
  secret, as a webhook's address is.
- The channels are read from environment variables, or from the same names in
  any source a service gives - a configuration table or a secret store - for a
  service that does not keep them in its environment.

A test checks each of the four, and they pass in the crate's public CI:
**shipped** in `signon` 1.0.0 and 1.0.1, **tested** at 1.2.0.

*Example: `ex/p3/17-the-notifiers-own-tests/`.*

## No row data unless the channel asked for it

An alert row's key and detail can hold values from a user's row: recon names
the row it blocked, and an apply failure says what failed. A message is
outbound data leaving the cluster to a service the cluster does not control.

So the design's message carries the class, the source, the subject, the node
and a count, and nothing of the row, unless a channel has detail switched on.
Detail is off by default and on per channel. Always would send user data to a
chat by default; never would make some alerts impossible to act on from the
message alone; per channel lets the on-call channel carry what the operators
need and the wide channel carry less. It is chapter 14's rule - an output
carries no value unless something asked for it - applied to the path out.
**Design**; redaction is on the design's list of unit tests, which do not
exist yet.

`signon`'s notifier carries what its caller puts in a message - a title, a
text, a level and a link - and decides nothing about row data. The rule there
is the caller's.

## The same five channels, specified twice

| channel | what is sent | cluster | `signon` |
|---|---|---|---|
| Slack | an incoming webhook, `{"text": ...}` | design | tested |
| Teams | a Workflows webhook, one Adaptive Card | design | tested |
| Telegram | the Bot API's `sendMessage`, plain text | design | tested |
| webhook | a JSON body; `signon` sends title, text, level and link, with a bearer if set | design | tested |
| email | SMTP | design | tested, through the crate's mailer |

The two sets are the same five on purpose, and each half has a reason to
carry its own.

- **The cluster adds no second HTTP stack.** `ytserv` already builds an HTTP
  client over its own TLS for the S3 and ClickHouse paths. The design sends
  with that, and adds no other HTTP client beside it.
- **`signon` brings its own.** Its `notify` feature turns on an HTTP client of
  its own, which suits a library meant to be used alone by a service with no
  cluster.
- **No bot framework for one POST.** Each channel is one request; a Telegram
  or Slack framework would bring a whole client for it.
- **PagerDuty and Opsgenie go through the webhook** in the cluster's design,
  as does an on-premises receiver. In `signon` both are templates, next
  section.
- **Email is the one channel that would add a crate** to the cluster. The
  design makes it conditional on what it adds to the build; without it, email
  goes out through a generic webhook to the site's own mail relay.

Teams is built on Workflows webhooks only, in both halves. The cluster's
design gives the reason: Office 365 connectors in Teams are retired or
retiring, and it cites Microsoft's announcement for it.

In `signon`, a send goes to every channel at once and answers one result per
channel, in the channels' order, each with its place and its label. One
channel failing does not stop the others, and the crate's test of a failing
channel checks it. **Tested**, with each channel's body and the delivery of
all five, against the tests' own receivers. The cluster's design keeps the
same property in its own terms: a channel down loses nothing. **Design**.

*Example: `ex/p3/17-the-notifiers-own-tests/`.*

## Beyond the five, a messenger is a template fixed at build time

The only template mechanism in any source is `signon`'s, and it is a
mechanism for the shape of a request, not for the wording of a message. The
cluster's design has fixed payloads per channel and the message texts the
node already translates; it has no templates.

A template says where a request goes, its method, its headers and its body,
with places a message fills. The templates are fixed when the crate is built:
the build script reads them from a TOML file, checks them and writes them out
as Rust. A name it does not know, a parameter nothing uses, or a body that is
no body stops the build, naming the template and what is wrong. Nothing is
read and no TOML is parsed at run time.

- **The crate's own file has sixteen**: Discord, Google Chat, Mattermost,
  Rocket.Chat, WeCom, Lark, DingTalk, Webex, Pushover, PagerDuty, Opsgenie,
  ntfy, ntfy with a token, Gotify, Zulip and Matrix.
- **A site that wants another set** names its own file at build time, and that
  file is then the whole set, in place of the crate's.
- **At run time a site gives only parameters** - an address, a token, a room -
  one environment variable each, named for the template and the parameter. A
  template is in use when all of its parameters are set.

What fills a place is the message's title, text, level in the template's own
words, link and link label, a parameter of the template, and a fresh 32-digit
hexadecimal id for every message sent, for a field that must not repeat, such
as Matrix's transaction id or a deduplication key.

- **A value cannot break the body.** A body is JSON of any shape or a form; a
  value goes into it as text and is escaped by the encoder. In an address, a
  value is one percent-encoded part, except a parameter the address starts
  with, which is an address itself.
- **A template holds a message to the service's size**, to the character: a
  longer text or title is cut, a longer link left out.
- **A service that answers 200 either way** can be told which field of its
  answer says whether it took the message, and with what value. WeCom, Lark
  and DingTalk answer that way.
- **A template computes nothing.** It sends what it is told. A request that
  must be signed, as Lark's and DingTalk's signature check is, is out of its
  reach.

The sixteen are written from each service's public documentation and tried
against a receiver of the crate's own, not against the services, and the
documentation says to send one message through a template before relying on
it. **Shipped** in `signon` 1.0.1, and **tested** in the crate's public CI:
every template of the build makes a whole request, a template is in use when
all its parameters are set, and the build refuses a wrong file.

*Example: `ex/p3/17-the-notifiers-own-tests/`.*

## Three kinds of limit: the service's, the message's, the request's

"Limits" is three different things, and the halves own different ones.

**The service's limit** is in the cluster's design, which records each
figure from the service's own documentation and cites it:

| channel | limit | over it |
|---|---|---|
| Slack webhook | one a second, short bursts allowed | 429 with `Retry-After` |
| Telegram | one a second per chat, twenty a minute in a group, about thirty a second overall | 429 |
| Teams Workflows | not recorded; to be checked when built | not recorded |
| email | the relay's own | an SMTP error |

Each channel gets its own rate limit, with retries that double up to a cap
and honour `Retry-After`. What is over the limit joins the next digest; it is
not dropped. Email is a digest by default. **Design**.

**The message's limit** is `signon`'s, shipped. A text over 3500 characters
is cut, a title over 200, a link's label over 100; a link that is not http or
https, or whose address is over 1000 characters, is left out. A Telegram
message is held to its 4096 UTF-16 units with the title and the link kept. A
template carries the same three limits, set per template. **Tested**: the
cut, the Telegram fit, the link left out, and the longest message every built
template can make within its service's limit.

**The request's limit** is `signon`'s too:

- 5 seconds a request;
- one retry, only when the service answers 429 and names a wait of at most 5
  seconds, in seconds or as a date in `Retry-After`, or in Telegram's own
  field;
- a second 429, a longer wait or one that cannot be read is the error;
- a message the service refused is never retried;
- a redirect is never followed;
- an address must be https, unless the channel is set to allow http for a
  receiver on a private network.

**Shipped** in `signon` 1.0.0, from its README. The waits, the second 429,
a wait that cannot be read, https and redirects are **tested** in the crate's
public CI; the five seconds a request and a refusal not retried are not
checked by a test.

The two halves meet at the service's limit from opposite sides: the notifier
answers a busy service by giving up quickly and saying so, which suits a
caller that sends one message; the cluster's design answers it by queueing
and folding the excess into a digest, which suits a sender that may have two
hundred. That is **derived** from the two descriptions.

*Examples: `ex/p3/17-the-notifiers-own-tests/`, `ex/p3/17-a-sink-and-a-sender-model/`.*

## A storm is one message, and so is a clear

The cluster's rules borrow from Prometheus Alertmanager, in the smallest form
that works. Two hundred alerts in a minute are a digest, not two hundred
messages.

- **Route** by class and source to channels: critical to the on-call channel
  and the operators', warning to the operators' alone, the billing ledger's
  warnings to mail.
- **Group wait.** Hold the first message about thirty seconds to catch the
  rest of a storm, and send them as one.
- **Repeat.** An open alert is sent again after a few hours. That is not the
  five-minute window of filing: the window keeps the table readable, the
  repeat keeps a channel from forgetting a problem that has not gone.
- **Resolved.** One message when a clear closes the alert.
- **Silence** by source and subject until a time, for maintenance.

Inhibition, quiet hours and escalation are not in the design; they wait for
someone to ask for them. All of it is **design**.

*Example: `ex/p3/17-a-sink-and-a-sender-model/`.*

## Who sends when there is no leader to send

The choice of sender is the one the whole delivery design turns on, and each
simple answer fails in a way the argument names.

- **Each node sends its own.** It needs no leader, but one problem seen by
  seven nodes is seven messages, and every node needs a way out to the
  internet.
- **The leader sends.** One voice, but silent when there is no leader, which
  is when alerts matter most.

So the design takes both: the leader sends, and a node falls back. A
follower forwards its alerts to the leader over a new call between peers; the
leader groups them by source and subject and names the nodes in one message.
A node that finds no leader, or none that answers for a while, sends for
itself and marks the message so. The rows stay per node either way; only the
message is merged.

The queue to send from is in memory first. The database may be the very
thing that is unhealthy, so a message cannot depend on reading its row back.
A column on the alert table marks what was sent, so a restart sends what was
not; the rows already there when the column is added count as sent, so an
upgrade sends no flood. The contract is at least once: a repeat is better
than a loss. Delivery never blocks the sink and never fails it, as filing
never fails its caller. All of it is **design**.

*Example: `ex/p3/17-a-sink-and-a-sender-model/`.*

## Who watches the watcher

The last clause of the contract is answered case by case, and the answer
changes with what failed.

- **A node down.** The leader files it, under the node source the design
  adds, once the ping loop has held a peer down past a limit.
- **The leader down.** The next leader files it once elected, or a node files
  it after its fallback.
- **A node's database down.** The sink already logs it; the in-memory queue
  still sends it.
- **The whole cluster down, or its network cut.** Nothing inside can tell. An
  outside monitor looks in.

The outside monitor takes the nodes from the cluster's built-in DNS - the
alias's address records, and the name record that points at the leader - and
calls `yt_info` on each over PostgreSQL. An answer proves that SQL works as
well as the node; no answer from any node is the alert. The monitor is
anything that runs SQL, the customer's own included.

The security property is the point of that choice. Nothing goes out of the
cluster: no heartbeat to an outside service, no address and no secret on the
path. A heartbeat the cluster sends would need an address and a credential
on every node, and would say nothing when the network that carries it is the
thing cut. The price is stated with it: the built-in DNS turned on, which it
is not by default; the DNS port and PostgreSQL reachable from the monitor;
and a role the monitor signs in as that may call `yt_info`. All **design**;
the reasoning against a heartbeat is **derived**.

`signon`'s notifier has no watcher of its own. It is a library: a send
answers its caller with a result per channel, and what the caller does with a
failure is the caller's. **Shipped**; the absence is **derived**.

## What a notification does not reach

Several things a reader of this part will expect a notification to carry are
not carried by anything in the sources.

- **An approval waiting.** Chapter 16's gate notifies nobody. The state of a
  waiting message is an ordinary key of `etcds`, to get and to watch, so a
  reviewer pulls and is never told. A watcher on that key is the shipped way
  to know; a message to a reviewer is in no design read.
- **The account side of `signon`.** Nothing in its routes sends through the
  notifier by itself; a service that wants a message on a sign-in or a change
  sends it.
- **Another cluster.** Linked clusters are each on their own: no alert
  crosses the link, and none is rolled up to the cluster above.
- **A database's own channel.** Channels are the cluster's, with the database
  named in the message; routes per database are left for later.
- **A person.** `signon` lists as not built a channel per user, a queue that
  outlives the process, and codes for a second sign-in factor sent over a
  channel. Nothing in the cluster's design addresses an end user.
- **Rotation and revocation.** Nothing ties chapter 15's key rotation or
  revocation to a message, beyond the alert a value that does not open raises
  in `ytproxy`.

Each is **derived** from the absence in the sources read, except the
approval key and the `signon` lists, which are **shipped** statements.

## Where the argument fails

**The delivery half is a document.** No channel, rule, route, queue or
sender of the cluster's design exists in the tree. A reader who plans an
on-call rotation on the cluster today has the table and `yt_info`, and
nothing that sends.

**Filing is tested; sending is not.** The topology script blocks a row by a
split vote and checks what the sink filed, and it passed in the nightly; it
does not send anything, and the design's tests of sending - a stub receiver
and a stub mail server, a storm as one digest, a channel down and back,
sending with the database or the leader stopped - are on its list, not in
the suite.

**Live services are never in a suite.** Real Slack, Teams, Telegram and SMTP
are tried by hand in the cluster's design, and `signon`'s templates are tried
against a receiver of the crate's own. That is a stated choice, and it means
no source shows a message arriving at a real service.

**Two halves, not one.** The cluster does not use `signon`'s notifier, so
its shipped limits, its scrubbing and its templates are evidence about a
library, not about the cluster's alerts.

**No settings to print.** The cluster's channel settings are a layout whose
names are decided when it is built, so Appendix B cannot carry them.

**The total outage is handled outside.** The one failure nobody inside can
see is answered by a monitor the operator runs, by design. The product gives
it what to call; the watching is the operator's.

**Nothing is measured.** No source gives a delivery time, a send rate, a
storm's size or a digest's, so the chapter carries no figure of its own; the
figures it does carry are services' published limits and the notifier's
documented bounds.

## What follows

Chapter 18 is the audit record and what being audit-ready means: the table
`ytproxy` writes beside the alert row, and how the two differ as records.
Chapter 19 is the end-to-end LABAC check and the supply chain. Part 4's
chapter 09 sets a notification against a stored message as two contracts, and
Part 5's chapter 04 takes the dashboard view of the same rows; neither is
repeated here.

## Examples

Two are **verified**: the cluster's own runs of the sink and `signon`'s own
run of its notifier, as their logs record them, trimmed where marked. One is
**simulated**: a program run on the machine this book was written on, and
its real output. `ex/README.md` defines the classes.

- `ex/p3/17-the-sink-in-the-nightly/` - the topology script that splits one
  row three against three, so that recon finds no majority, blocks the row
  and files it: the row on the node, critical, naming the table, unresolved,
  and open in `yt_info`. Beside it, from the unit suite of the same nightly
  run, the sink's own tests: the two classes on the health monitor's scale,
  a key filed once and then held back, the key that separates rows and
  sources, and a clear that re-arms it. It marks what neither checks: the
  window's length, the resolved time, and anything sent.
- `ex/p3/17-the-notifiers-own-tests/` - the notifier's tests in `signon`'s
  public CI with both features on: each channel's body, all five delivered
  at once with one result each, a failing channel that stops none of the
  others, no address in an error, a debug text or a label, the message's
  limits, the request's waits, https and no redirect, and the templates -
  filled, in use when all their parameters are set, each making a whole
  request within its service's limit, and a wrong file refused by the build.
  Every receiver is the tests' own; no real service is reached.
- `ex/p3/17-a-sink-and-a-sender-model/` - a model with its own names and
  times of a sink and of a sender laid on it: log first and a row the table
  cannot take kept in the log, one key held back for a window, a clear that
  resolves and re-arms, two hundred rows sent as one message per channel
  after a group wait, a channel down retried on its own while the other is
  sent, a named wait honoured, and a restart that sends again what was not
  marked - sent twice, never lost. The sender models a design nothing
  implements.

The sections on secrets in the cluster's settings, on row data, on the
watcher and on what a notification does not reach have no example: what
they describe on the cluster's side is design, or an absence.

## Sources

Public, quotable with attribution:

- YT Cluster release notes 1.21.6 (the split-brain check files an alert) and
  1.21.7 (a secret written into a URL is refused with an alert).
- `signon/release-notes/1.0.0.md` (the feature `notify`, five channels) and
  `signon/release-notes/1.0.1.md` (the feature `notify-templates`).
- `yt-cluster-lite/tests`, topology script for alerts (PolyForm Noncommercial):
  the split vote, the blocked row and what it asserts of the alert table and
  `yt_info`; its run in the nightly of 2026-12-04 05:00 UTC, suite
  `topology-1`, with the unit suite of the same run, from
  `yt-cluster-lite/tests/nightly/`.
- `signon`'s public CI, the `e2e` workflow's run of 2026-12-04 17:19 UTC at
  1.2.0 with every feature: the notifier's and the templates' tests.
- `ytproxy/README.md`, Column encryption, Audit: refusals and values that do
  not open filed as alerts.
- `etcd/approval.md` (the `etcds` repository, MIT), The keys: the waiting
  message's state is a key to get and watch.

Internal, read for mechanism and not reproduced: the cluster's alert sink and
the `yt_info` rows that show it, in `ytserv`; the cluster's design for alert
delivery; `signon/README.md`, Notifications and More messengers, by template;
`signon`'s notifier source, its template module and its template file;
the manifests of `ytserv`, `ytproxy` and `signon`. The services' limits,
the retirement of Office 365 connectors in Teams and the Alertmanager rules
are taken as the cluster's design records them, with its citations of Slack's
rate-limit page, Telegram's bots FAQ, Microsoft's announcement and the
Alertmanager project; this book did not re-read those pages.

<!-- nav -->
*[&larr; 3.16 Approvals as a flow](16-approvals-as-a-flow.md) &middot; [up: Part 3](00-part.md) &middot; [3.18 Audit, and being audit-ready &rarr;](18-audit-and-being-audit-ready.md)*
<!-- /nav -->
