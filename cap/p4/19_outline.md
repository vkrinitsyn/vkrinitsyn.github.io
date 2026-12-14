---
published: false
---

# 4.19 Service discovery: DNS - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **The sixth service did not move, it moved inside**
   Settles what this chapter is answering: chapter 4.01 closed by conceding
   that five of the six services moved into the database and the sixth, the
   registry, became "a set of expectations about DNS", which is still a
   dependency on DNS. What actually exists is narrower and more checkable - a
   responder inside every `ytserv` that serves one private zone from the peer
   registry the ping loop already maintains, compiled in by default (`dns` is
   in `ytserv/Cargo.toml` `default`) and off until `serve_dns` is set.
   Sources: cap/p4/01-the-glue-moved-into-the-database.md §Where the argument
   fails; yt-cluster/dns.md §The idea; yt-cluster/ytserv/Cargo.toml;
   yt-cluster/ytserv/README.md §Enabling Built-in Services.

2. **What the responder serves: three record types, one label, and NXDOMAIN
   for the rest**
   The published contract, read off the request handler: `A`, `AAAA` and
   `CNAME` only; exactly one label under the zone (a two-label name and the
   zone apex itself both answer NXDOMAIN); the authoritative bit set; an empty
   question REFUSED; a fixed TTL of 60 s (`DNS_TTL`); no `SOA`, no `NS`, no
   `SRV`, no `PTR`, no `TXT`, no recursion and no zone transfer, so the zone
   cannot be delegated from a parent and negative answers carry no caching
   bound. Source: yt-cluster/ytserv/src/state/dns.rs
   (`ClusterDnsHandler::handle_request`, `DNS_TTL`, `build_no_records`).

3. **The names: an alias, the cluster UUID in three forms, each node's UUID in
   three**
   Settles exactly which names answer and with what: the cluster labels
   (hyphenated UUID, bare hex, 8-character short form, plus `cluster_alias`,
   default `local`) answer with every live node; each node's own UUID in the
   same three forms answers with that one node's address; the hyphenated form
   is first because it is what a CNAME points at; an alias is kept whole with
   no short form invented for it. Cluster-UUID names require C `cluster` to be
   set - without it only the alias answers. Sources:
   yt-cluster/ytserv/src/state/dns.rs (`uuid_labels`, `node_labels`, and the
   unit tests `uuid_answers_under_three_forms`,
   `short_and_empty_names_are_not_uuids`); yt-cluster/ytserv/src/rmc.rs (the
   `[cluster-id]` check); yt-cluster/dns.md §Pre-connection discovery.

4. **The CNAME is the elected leader, and nothing re-points it by hand**
   Settles the one thing the address set cannot express - which node currently
   takes writes. The cluster names CNAME to the leader's hyphenated UUID
   label, the leader's `A` record rides in the ADDITIONAL section to save a
   second lookup, and the target is filtered out unless that leader is itself
   answering, so a leaderless window returns NOERROR with no answer rather
   than a stale write target. Two edges stated here: the glue record is
   IPv4-only, and an `ANY` query returns the CNAME together with the A records
   - the RFC 1034 "nothing else at a CNAME" case the doc claims to have
   avoided. Sources: yt-cluster/ytserv/src/state/dns.rs (`Matched::Cluster`,
   the `leader.filter(...)`, `want_a`/`want_aaaa`); yt-cluster/dns.md §Option
   1 and its RFC 1034 paragraph.

5. **The answer is the ping loop's membership, one tick behind**
   Settles freshness and who is in the answer: records are rebuilt on the
   cluster heartbeat (`ping_tick_sleep_ms`, default 1230 ms), from the same
   peer registry the ping loop writes, with no second replication channel; a
   peer in `Na`, `Paused`, `Down` or `Unconfirmed` is dropped while a `Spare`
   is published; loopback and `0.0.0.0` addresses are filtered; the node's own
   host name is resolved once and cached because `lookup_host` blocks and this
   runs every tick. Sources: yt-cluster/ytserv/src/state/dns.rs
   (`refresh_records`, `resolve_self`); yt-cluster/ytserv/src/rmc.rs
   (`ping_tick_sleep_ms: 1230`); yt-cluster/ytserv/src/state/ping_test.rs
   (`a_round_of_a_node_that_serves_dns_refreshes_its_records`);
   yt-cluster/dns.md §How it works.

6. **A linked cluster's nodes are not this cluster's addresses**
   Settles the cross-cluster boundary and tells the defect honestly: until
   0.20.10 the DNS records, the rppd roster and reconciliation all took
   cross-cluster links for members, so another cluster's nodes - and a
   signed-in link still held at `0.0.0.0` - were published under this
   cluster's names. The finding was made by reading the code rather than by a
   run, and the exclusion now sits in the refresh. Sources:
   yt-cluster/ytserv/src/state/dns.rs (the `[tpl2]` `external` filter);
   yt-cluster-lite/tests/rmc/results.md §Smaller findings and the 0.20.10 fix row;
   yt-cluster-lite/tests/release-notes/0.18.81.md.

7. **The address list is sorted on purpose, which is not round-robin**
   Settles a contradiction between the article and the code: the refresh sorts
   the addresses so that every node returns not merely the same set but the
   same answer - which is what makes any node interchangeable as a resolver,
   and which also means the server never rotates. The "standard DNS
   round-robin gives clients load distribution" claim therefore rests entirely
   on the client's or the stub resolver's own behaviour, not on anything this
   responder does. Sources: yt-cluster/ytserv/src/state/dns.rs (`ips.sort()`
   and its comment); yt-cluster/dns.md §Client-side load balancing.

8. **The port is the first thing an operator has to decide**
   Settles the operating surface: `serve_dns` is false by default and is a
   per-node setting together with `dns_port`, while `dns_zone` and
   `cluster_alias` are cluster-wide; the default port 5353 is the mDNS port,
   so on any host running avahi or Bonjour the bind loses the race and DNS
   never starts (5354 is the doc's choice); `.lan` rather than `.local` for
   the same reason, since systemd-resolved and Bonjour intercept `.local`; a
   bind failure is `YT-E1812`/`YT-E1813` and a server that could not start is
   simply absent from `yt_info('E')`, which is how an operator sees it at all.
   Sources: yt-cluster/ytserv/src/rmc.rs (defaults and the setting-scope
   table); yt-cluster/dns.md §Implementation choices;
   yt-cluster/ytserv/features.md (the `dns` capability row, "Started and
   stopped at once"); yt-cluster/ytserv/locales/en.yml;
   yt-cluster/ytctl/src/tui/features.rs.

9. **UDP, TCP, and the answer that stops fitting at about twenty-five nodes**
   Settles the wire: both sockets are bound, UDP carries essentially
   everything at the record counts a database cluster produces, and TCP exists
   because a resolver falls back to it once the answer is truncated - which
   the code and doc both put at roughly 25 nodes - with a 5 s idle timeout and
   a 4 KiB buffer. This is also where the published article is behind the
   code, since it still says "UDP only". Sources:
   yt-cluster/ytserv/src/state/dns.rs (`start_dns_server`,
   `DNS_TCP_TIMEOUT_SEC`, `DNS_TCP_BUF`); yt-cluster/dns.md §UDP and TCP;
   vkrinitsyn.github.io/yt/dns.md §Implementation choices.

10. **What the cluster will not resolve for itself**
    The chapter's sharpest claim and the real answer to 4.01's cliffhanger:
    the responder serves clients, not the cluster. A roster row names a host,
    that host is resolved when the row is written and again at startup, and a
    name no resolver knows leaves the peer out - a stopped container's name
    once took a whole node down at startup - so the roster must carry
    addresses or names that some other resolver already answers. The
    dependency did not disappear; it moved to bootstrap. Sources:
    yt-cluster/ytserv/src/rmc.rs (the `[roster]` comment);
    yt-cluster-lite/tests/rmc/results.md §Smaller findings ("The harness writes
    addresses"); yt-cluster-lite/tests/release-notes/0.18.81.md.

11. **Discovery as a step before connecting: CNAME for writes, addresses plus
    a probe for reads**
    Settles the client-side pattern the design is for, and marks its status:
    the alias stays in the application's config, a CNAME query names the write
    node, an `A` query feeds the T3 probe (discover, probe in parallel, pick
    the lowest latency) for reads where any node will do. The worked example's
    2 ms same-zone against 15 ms cross-zone figure is the one Part 1 chapter
    01 already used in its round-trip accounting, so it is cited there rather
    than restated. All of this is client code the cluster does not ship.
    Sources: yt-cluster/dns.md §§Option 1, Option 2, Option 3, When to use
    which; cap/p1/01-the-theorem-and-the-trap.md.

12. **A DNS row committed at run time used to freeze the node**
    A defect worth a section because it is about runtime reconfiguration
    generally, not about DNS: changing any of `serve_dns`, `dns_port`,
    `dns_zone`, `cluster_alias` or `cluster` while running restarted the
    responder under the configuration write lock, and the restart read that
    same configuration again through the cross-cluster link lookup, which had
    just been invalidated - so two lab nodes stopped answering pings and a new
    term was elected without one of them, rated severe. The restart now runs
    on a task of its own, holding the DNS task lock so two changes in a row
    restart in order, and the old sockets are gone before the new one binds.
    Sources: yt-cluster/ytserv/src/state/mod.rs (`restart_dns` and the
    `dns_changed` block); yt-cluster/ytserv/src/state/mod_test.rs
    (`a_dns_row_committed_at_run_time_does_not_freeze_the_node`, which fails
    in 10 s on the old code); yt-cluster/ytctl/test-report-2026-11-09.md
    finding F1 (mechanism only, per R4).

13. **Where the argument fails**
    Concedes the real things: `32_dns.sh` is planned in the topology test plan
    and absent from the 73 scripts that exist, so every timing figure in the
    source doc is one hand observation with no R3 conditions; the published
    site page is behind the code on three points (UDP only, the CNAME's
    meaning, the line count); nothing documents how a zone on port 5353/5354
    reaches a host's stub resolver, which every client example in the doc
    silently needs; there is no ACL, rate limit, TSIG or transport security,
    so any client that can reach the port gets the cluster's full node list;
    the records change roughly every 1.23 s behind a fixed 60 s TTL, which any
    caching resolver in the path will hold; and "improved failure detection
    latency" is asserted with no before-and-after anywhere. Sources:
    yt-cluster-lite/tests/topology/PLAN.md Group 7 and the directory listing of
    yt-cluster-lite/tests/topology; vkrinitsyn.github.io/yt/dns.md against
    yt-cluster/ytserv/src/state/dns.rs; yt-cluster/dns.md closing paragraph.

14. **What follows**
    Hands over to chapter 20, where the local language model picks a SQL
    dialect by where the data lives, and names the Part 4 closer; also points
    back to chapter 18's placement decision, since a name that resolves to
    every live node says nothing about which of them holds the rows a query
    wants. Source: cap/PLAN.md §4 Part 4 rows 20-21; cap/p4/00-part.md.

## What no source provides

- No automated test. `32_dns.sh` ("records refresh on the ping tick; a leader
  change is reflected; the `dns_port` collision with avahi is avoided by
  configuration, not luck") is listed in yt-cluster-lite/tests/topology/PLAN.md
  Group 7, and there is no such script among the 73 in that directory. So the
  three timing claims in yt-cluster/dns.md - a stopped node gone from every
  answer in ~4 s, back within 3 s, a forced handover re-pointing the CNAME on
  all three nodes within 4 s - have no test document, no node identities, no
  RTT and no rig conditions, and cannot be printed as measurements under R3.
- No resolver-integration guidance anywhere. The zone is served on 5353/5354,
  while both client examples in the source doc call `dns_lookup::lookup_host`
  and `socket.getaddrinfo`, which go through the host's stub resolver. Nothing
  in any source says how `pgcluster.lan` is pointed at `localhost:5354`
  (systemd-resolved, dnsmasq, nsswitch, a forwarder), and the zone has no
  `SOA`, so it cannot be delegated from a parent either.
- No statement of why the responder is not on port 53, and no documented way
  to put it there (privileges, `CAP_NET_BIND_SERVICE`, the account `ytserv`
  runs as).
- No security contract. The handler answers any source address; there is no
  ACL, rate limit, response-size cap, TSIG or DNS-over-TLS in the code, and no
  source discusses amplification or the fact that any client reaching the port
  obtains the cluster's complete node list. The absence is assertable as not
  built; the intent behind it is undocumented.
- No dual-stack statement. `AAAA` is answered for both cluster and node names,
  but the CNAME's glue record in ADDITIONAL is IPv4-only, and nothing says
  what the cluster expects of an IPv6 or dual-stack network.
- Nothing on the TTL-versus-refresh mismatch. Records are rebuilt about every
  1.23 s and published with a fixed 60 s TTL; no source addresses what a
  caching resolver between client and node does with that, and the TTL is a
  compile-time constant rather than a setting.
- No figure for the responder's own cost or latency. "No network hop" and "the
  DNS layer adds no coordination overhead" are asserted, never measured - no
  query latency, no load, no memory for the record set.
- No naming across linked clusters. Links are deliberately excluded from the
  answer, so there is no documented way to discover an upper, lower or
  neighbour cluster by name, although `tpl2` links exist and the relay uses
  them.
- The command `yt_info('e:<node>')`, used in yt-cluster/dns.md as the
  forced-handover step for its CNAME measurement, appears in no other source I
  could find in yt-cluster or yt-cluster-lite/tests, so the exact form is
  uncorroborated and should not be printed as a recipe without checking it
  against the current build.

## In the contract, in no source read

- The plan's thesis, "what the cluster expects of the network", is broader
  than the two named sources. `dns.md` and `yt/dns.md` are about name
  resolution and nothing else: no port inventory, no firewall rules, no MTU,
  bandwidth, clock or multicast requirement, no dual-stack expectation. A
  general network-requirements statement cannot be written from these sources,
  and Part 1 chapter 01 already settles that the project deliberately
  publishes no required interconnect. The chapter should either be read as
  service discovery specifically, or the plan row's thesis corrected - as row
  01's was.
- The published site page's CNAME uses have no mechanism behind them.
  vkrinitsyn.github.io/yt/dns.md offers "Blue/green cluster migration -
  redirect traffic by changing one DNS record", "re-point the CNAME during
  migrations, failovers, or blue/green deployments" and "DR failover: CNAME
  switches to DR cluster". In `ytserv/src/state/dns.rs` the CNAME target is
  computed from the elected leader's UUID on every refresh; there is no stored
  CNAME, no second zone, and no operation that re-points it. The repo copy of
  the doc has already corrected this to leader routing; the site copy has not.
- "Standard DNS round-robin gives clients a simple but effective load
  distribution" (both docs). The refresh sorts the address list precisely so
  every node returns the same answer; the server performs no rotation. Any
  distribution comes from the resolver or the client.
- "Improved failure detection latency" (closing paragraph of both docs) - no
  baseline, no after, no document.
- The line-count claim. yt-cluster/dns.md says "under 300 lines of Rust", the
  site page says "under 250"; `ytserv/src/state/dns.rs` is 422 lines, about
  379 of them outside the test module. None of the three can be printed as
  given.
- "DNS answers no cluster names" without C `cluster` (the `[cluster-id]` log
  line in rmc.rs). The refresh still appends `cluster_alias`, so
  `local.pgcluster.lan` continues to answer; only the UUID forms are absent.
  The log line overstates it, and the chapter should state the mechanism
  rather than quote the message.

## On the sources

Both named sources exist and were read in full: yt-cluster/dns.md (17.5 K) and
vkrinitsyn.github.io/yt/dns.md (14.9 K). They are two versions of one article
and they disagree: the repo copy has leader-targeted CNAMEs, UDP+TCP, port
5354, the avahi warning, the sorted-answer and off-peer rules, and three
measured timings; the site copy has none of those and says "UDP only" and
CNAME-for-migration. The repo copy matches the implementation, so it is the
authoritative one and the divergence is itself chapter content (the site page
is the published claim and is stale).  Because the two docs alone would not
support a contract chapter, I also read the implementation and its tests, as
Part 1 did: yt-cluster/ytserv/src/state/dns.rs (422 lines, 5 unit tests, the
single ground truth for the record contract), ytserv/src/state/mod.rs
(`restart_dns`, the `dns_changed` block, `dns_task`),
ytserv/src/state/mod_test.rs
(`a_dns_row_committed_at_run_time_does_not_freeze_the_node`),
ytserv/src/state/ping_test.rs
(`a_round_of_a_node_that_serves_dns_refreshes_its_records`), ytserv/src/rmc.rs
(`SmCfg` defaults - `serve_dns: false`, `dns_port: 5353`, `ping_tick_sleep_ms:
1230` - the setting-scope table, and the `[roster]` and `[cluster-id]`
comments), ytserv/Cargo.toml (`dns` is a default feature), ytserv/features.md
(the `dns` capability row and "Started and stopped at once"), ytserv/README.md
§DNS Server, ytserv/locales/en.yml (`YT-E1812`, `YT-E1813`),
ytctl/src/tui/features.rs, and combined-config.md (one line, the Node module
row).  From the public test repo: yt-cluster-lite/tests/topology/PLAN.md Group 7
(the planned `32_dns.sh`, absent from the directory's 73 scripts),
yt-cluster-lite/tests/rmc/results.md (the 0.20.10 fix row and "Found reading the
code, not by a run" in §Smaller findings),
yt-cluster-lite/tests/release-notes/0.18.81.md.  Internal material used for
mechanism only, per R4: yt-cluster/ytctl/test-report-2026-11-09.md finding F1
(the severe freeze). I would state the mechanism, the fix and the named unit
test, and not reproduce the lab's node labels or dated deliberation.  Checked
and found to contain nothing for this chapter:
vkrinitsyn.github.io/yt/pillars.md has no DNS or service-discovery pillar, so
the plan's pillar sources do not apply to row 19; cap/VERIFY.md has no DNS
rows yet. Existing book text that constrains this chapter:
cap/p4/01-the-glue-moved-into-the-database.md closes on "the sixth service did
not move ... which is chapter 19", cap/p1/01-the-theorem-and-the-trap.md
already uses the 2 ms / 15 ms probe example in its round-trip accounting, and
cap/p1/26-hierarchy-the-key-to-limitless.md already counts discovery payloads
as one of the five surfaces proportional to the cluster - all three must be
cited rather than restated, per the write-a-sentence-once rule.  Style model
read: cap/p1/16-consistency-as-configuration.md (29.9 K, 13 body H2s, closing
on "Where the argument fails" / "What follows") and cap/p4/01 (15.8 K, 11
H2s). Russian closers confirmed against cap/ru/p1/16: «Где довод не работает»,
«Что дальше».  Projection reasoning: the two docs give roughly 9 K of usable
prose once the client code blocks are moved to Examples, and the code, the
three defects (the [tpl2] leak, the runtime-config freeze, the port collision)
and the bootstrap point are what carry the rest. 24 K is an honest estimate
for 12 body sections plus the two closers; it would be a 15 K chapter if the
implementation were off limits, and it would reach the part's 30 K median only
if `32_dns.sh` existed and supplied measured numbers.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Шестой сервис не исчез, а переехал внутрь
2. Что отдаёт ответчик: три типа записей, одна метка и NXDOMAIN на всё
   остальное
3. Имена: алиас, UUID кластера в трёх формах и UUID каждого узла в трёх
4. CNAME - это выбранный лидер, и вручную его не переставить
5. В ответе - состав из ping-цикла, с отставанием на один тик
6. Узлы связанного кластера - не адреса этого кластера
7. Список адресов отсортирован намеренно, и это не round-robin
8. Порт - первое, что приходится решать оператору
9. UDP, TCP и ответ, который перестаёт влезать примерно на двадцати пяти узлах
10. Чего кластер не разрешит сам себе
11. Разрешение имени как шаг перед соединением: CNAME для записи, адреса и
    проба для чтения
12. Строка DNS, записанная на ходу, замораживала узел
13. Где довод не работает
14. Что дальше
