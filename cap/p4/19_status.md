---
published: false
---

# 4.19 Service discovery: DNS - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Internal: `yt-cluster/dns.md` in full;
`ytserv/src/state/dns.rs` in full (423 lines, 5 unit tests);
`ytserv/src/state/mod.rs` 845-851 (`unresolved`), 1268-1284, 1555-1665
(`reconcile_roster`, `add_missing_peers`, `unresolved_members`), 2060-2085
(`dns_changed`), 2155-2190 (N row apply), 2395-2420 (`restart_dns`);
`ytserv/src/state/iputil.rs` 245-270 (startup), 337-375 (`Host::new_port`);
`ytserv/src/state/peer.rs` 33-73 (`Host::new`); `ytserv/src/state/ping.rs`
1585-1606 (tick refresh); `ytserv/src/state/mod_test.rs` 47-66;
`ytserv/src/state/ping_test.rs` 1653-1672; `ytserv/src/rmc.rs` 148-155,
365-372, 396-398, 978-992, 1318-1345 (`SCOPE`), 2155-2230;
`ytserv/Cargo.toml` (default features, `hickory-server` 0.26);
`ytserv/features.md` 25-56; `ytserv/README.md` §DNS Server;
`ytserv/locales/en.yml` 166-168, 898-899, 1204-1205;
`ytctl/src/tui/features.rs` 55-57; `combined-config.md` 265;
`ytcluster-types/protos/ping.proto` `PingStateCode`;
`release-notes/1.21.7.md`, `1.21.10.md`, `1.21.11.md` headers. Read-only
git: `git diff v1.21.7 -- ytserv/src/state/dns.rs` (one copyright line),
`git show v1.21.7:` of `dns.rs`, `mod.rs` (`restart_dns` spawned) and
`rmc.rs` (same defaults). Public: `yt-cluster-lite/tests/nightly/logs/`
`20261204-133615/unit.log` 9136-9140, 11141, 17670-17679 and
`20261204-050027/unit.log` 9101-9105, 11067, 19035-19044; `suites.tsv` of
`20261204-175924`, `20261204-133615`, `20261204-080407`, `20261204-050027`
(`unit` 2716/0 pass in `133615`, 2715/0 pass in `050027`; the other two
runs point at those logs); `20261204-133615/publish-check.log` tail (1.21.11
not published); `topology/PLAN.md` 259-264; `ls topology/*.sh` (75
scripts, no `32_dns.sh`); `rmc/results.md` 117, 645-665;
`release-notes/0.18.81.md` 101-108, `1.20.2.md` 1-5, 91-92,
`1.20.12.md` 1-5. Site: `yt/dns.md` (grep of UDP, 5353, round-robin,
blue/green, line count). External: RFC 1034, 1035, 2308, 6762 at
rfc-editor.org, read 2026-12-05. Book: `cap/p4/01` (whole), `cap/p4/09`
335-350, `cap/p4/18` §What follows, `cap/p1/01` 80-95 and 575-595,
`cap/p1/26` 49-66.

Build note: the DNS module and restart path in the published 1.21.7 are the
current source (diff: one copyright line). The unit runs read are of the
unpublished build 1.21.11; the behaviour they test is the published one.

## The responder and its contract

| Claim | Status |
|---|---|
| Chapter 01 left discovery as expectations about DNS | **derived** - `cap/p4/01-the-glue-moved-into-the-database.md` §Where the argument fails |
| A responder on `hickory-server` inside every `ytserv`, one private zone, default `pgcluster.lan` | **shipped** - `ytserv/src/state/dns.rs` `DEFAULT_DNS_ZONE`, `start_dns_server`; `Cargo.toml` `hickory-server` 0.26; identical at tag v1.21.7 (published 2026-11-28, `release-notes/1.21.7.md`) |
| Records built from the peer registry, no store or replication channel of its own | **shipped** - `dns.rs` `refresh_records`; `ping.rs` 1585-1606; `yt-cluster/dns.md` §Implementation choices |
| `dns` is a default feature; nothing runs until `serve_dns` is `true` | **shipped** - `ytserv/Cargo.toml` line 183; `rmc.rs` 978 (`serve_dns: false`); `iputil.rs` 255-269 |
| `A`, `AAAA`, `CNAME` (cluster names), `ANY` answered as in the table | **shipped** - `dns.rs` `handle_request` 298-335 |
| Other types for a known name: NOERROR, no records | **derived** - `handle_request`: `want_a`/`want_aaaa` false, no CNAME branch, `build` with empty answers |
| Exactly one label under the zone; two labels and the apex NXDOMAIN | **shipped** - `handle_request` 265-274, 287-295 |
| Only the first question read | **shipped** - `handle_request` `queries[0]` |
| Empty question REFUSED | **shipped** - `handle_request` 257-259 |
| Authoritative bit on positive answers; TTL 60 s compile-time constant | **shipped** - `dns.rs` `DNS_TTL`, `metadata.authoritative = true` |
| No `SOA`, `NS`, `SRV`, `PTR`, `TXT`; no recursion, forwarding, zone transfer | **not built** - absent from `handle_request`; no source gives a reason |
| No `SOA` means no ordinary delegation from a parent | **derived** |
| RFC 2308 §5: negative TTL from the `SOA`; negative responses without `SOA` should not be cached | **asserted** (external) - RFC 2308 §5 |
| Out-of-zone name answered NXDOMAIN, not REFUSED | **shipped** - `handle_request`: `label` None, `matched` None |

## Names and the CNAME

| Claim | Status |
|---|---|
| Cluster names: hyphenated, bare hex, 8-hex short form of C `cluster`, plus `cluster_alias` (default `local`), no short form of an alias | **tested** - `dns.rs` `uuid_labels`, `refresh_records` 116-124; unit `uuid_answers_under_three_forms`, `short_and_empty_names_are_not_uuids`, `ok` in runs `20261204-050027` and `20261204-133615` |
| Node names: each node's UUID in the same three forms, that node's address only | **shipped** - `node_labels`, `refresh_records` 139-171, `Matched::Node` |
| Hyphenated form first, the CNAME target | **tested** - `uuid_answers_under_three_forms` asserts `l[0]`; `cname_target_sits_under_the_zone`, same runs |
| Without C `cluster`, startup error says DNS answers no cluster names; alias still answers | **shipped** - `rmc.rs` 2187-2194 (message); `refresh_records` appends alias regardless (**derived** from code) |
| CNAME for a cluster name names the elected leader's hyphenated label; leader `A` in ADDITIONAL | **shipped** - `handle_request` 306-317; leader from `boss_opt()` in `ping.rs` 1593 |
| No stored CNAME, no operation re-points it | **shipped** (absence read in code) - `refresh_records` 177-179 computes it every refresh |
| Site article offers blue/green and DR CNAME switching | **asserted** (stale) - `vkrinitsyn.github.io/yt/dns.md` lines 244, 254, 256 |
| Leader published only while in `node_ips`; leaderless window NOERROR no record | **shipped** - `refresh_records` `.filter(...)`; `handle_request` CNAME branch skipped when `leader` None |
| No leader at startup until the first tick | **shipped** - `iputil.rs` 257 (`None` and comment) |
| A node still names a dead leader until its ping loop marks it off | **derived** - filter depends on the node's own ping state |
| Glue is IPv4 only | **shipped** - `handle_request` 314 (`IpAddr::V4` only) |
| `ANY` returns CNAME together with `A`/`AAAA`, against RFC 1034 §3.6.2 and the design's own statement | **derived** - `want_a`/`want_aaaa` true for `ANY`; `yt-cluster/dns.md` §Option 1; RFC 1034 §3.6.2 |

## Freshness and membership

| Claim | Status |
|---|---|
| Records rebuilt inside the ping round, `ping_tick_sleep_ms` default 1230 ms; no-op when nothing moved | **shipped** - `ping.rs` 1587-1599; `rmc.rs` 991; `refresh_records` `changed` |
| Published: `Good`, `Leader`, `Spare`, `Collision`; dropped: `Na`, `Paused`, `Down`, `Unconfirmed` | **shipped** - `refresh_records` 152-155; `ping.proto` `PingStateCode` |
| `Spare` is in the roster, not a follower, outside the quorum | **shipped** - `ping.proto` comment on `Spare` |
| Loopback and unspecified addresses never published | **tested** for own address (`a_loopback_host_is_never_taken_as_the_nodes_address`, `a_literal_non_loopback_host_is_its_own_address`, runs `050027`, `133615`); **shipped** for peers (`refresh_records` 163) |
| Own `host` name resolved once, cached until the setting changes | **shipped** - `refresh_records` 126-135 |
| Fallback: local address toward a public address via a UDP socket that sends nothing | **shipped** - `resolve_self` 216-221 |
| A node always lists itself; its own state not consulted | **derived** - `refresh_records` 137-144 |
| During a split each side answers with its own view | **derived** |
| `a_round_of_a_node_that_serves_dns_refreshes_its_records` checks only that two rounds complete | **tested** - `ping_test.rs` 1653-1672; `ok` in runs `050027` (line 11067), `133615` (line 11141) |

## Linked clusters

| Claim | Status |
|---|---|
| Cross-cluster links left out of the answer; a link from below held at `0.0.0.0` | **shipped** - `refresh_records` 156-161; `mod.rs` `reconcile_roster` comment 1573-1578 |
| DNS, rppd and etcd use own members only | **shipped** - `yt-cluster-lite/tests/release-notes/0.18.81.md` line 102-104 |
| No way to discover a linked cluster by name | **not built** - absence in `dns.rs`; no source discusses it |

## Order, configuration and transport

| Claim | Status |
|---|---|
| Addresses sorted so every node returns the same order; no rotation | **shipped** - `refresh_records` 173-174 |
| Both article copies claim round-robin load distribution | **asserted** - `yt-cluster/dns.md` §Client-side load balancing; site `yt/dns.md` line 52 |
| A client taking the first address always hits the lowest | **derived** |
| `serve_dns` false, `dns_port` 5353 per node; `dns_zone`, `cluster_alias` cluster-wide | **shipped** - `rmc.rs` 978-981, `SCOPE` 1339; `combined-config.md` 265 |
| Per-node row form `serve_dns@<uuid>` | **shipped** - `rmc.rs` test 2568-2576; `combined-config.md` 265 |
| `ytctl` console lists the four under DNS | **shipped** - `ytctl/src/tui/features.rs` 55-57 |
| UDP 5353 is the mDNS port; `.local.` is link-local | **asserted** (external) - RFC 6762 §2, §3 |
| On a host with avahi or Bonjour the bind loses and DNS never starts; 5354 used instead | **asserted** - `yt-cluster/dns.md` §Implementation choices |
| systemd-resolved and Bonjour intercept `.local` | **asserted** - `yt-cluster/dns.md` §Implementation choices |
| Bind failures `YT-E1812` (UDP), `YT-E1813` (TCP); node runs on without DNS | **shipped** - `locales/en.yml` 1204-1205; `iputil.rs` 268, `mod.rs` 2418 (logged only) |
| No retry until a DNS row changes | **shipped** - no retry path in `iputil.rs`/`mod.rs`; restart only from `dns_changed` |
| `dns` in `yt_info('E')` `features` only while running | **shipped** - `ytserv/features.md` line 34-35, 56; `state/features.rs` `dns_running` |
| No source on port 53 or the bind privilege | **not built** (undocumented) |
| UDP and TCP on the same port | **shipped** - `start_dns_server` 352-372 |
| RFC 1035 §4.2.1: UDP message limit 512 bytes | **asserted** (external) |
| Truncation at roughly 25 nodes | **asserted** - code comment `dns.rs` 356-357; `yt-cluster/dns.md` §UDP and TCP |
| TCP idle timeout 5 s, buffer 4 KiB | **shipped** - `DNS_TCP_TIMEOUT_SEC`, `DNS_TCP_BUF` |
| Site article says UDP only | **asserted** (stale) - site `yt/dns.md` line 264 |
| Both sockets bind IPv4 unspecified; IPv6-only clients cannot query | **derived** - `start_dns_server` 352 (`Ipv4Addr::UNSPECIFIED`) |

## Bootstrap and the client pattern

| Claim | Status |
|---|---|
| A runtime N row's host is resolved on apply; unresolved fails the write (`YT-E1620`/`YT-E1621`) | **shipped** - `mod.rs` 2163-2166 (`Host::new(parts[0])?`); `iputil.rs` 359-371; `en.yml` 898-899 |
| At startup an unresolved roster name leaves the peer out with a warning | **shipped** - `rmc.rs` 2204-2213; `release-notes/0.18.81.md` line 108 |
| Counted against the majority meanwhile | **shipped** - `mod.rs` 845-851, 1657-1665; `release-notes/1.20.2.md` 91-92 |
| Added once the name resolves | **shipped** - `mod.rs` `add_missing_peers` 1617-1652 |
| Peer held by resolved address, not re-resolved per ping | **shipped** - `Host { host: IpAddr, .. }`, `iputil.rs` 337-375 |
| The test harness writes addresses | **asserted** - `yt-cluster-lite/tests/rmc/results.md` line 655 |
| Note: `rmc/results.md` 650-655 still says a node exits at startup on an unresolved roster name | source stale - code and 0.18.81 notes say it skips the peer |
| Pointing the stub resolver at the cluster for roster names is circular | **derived** |
| CNAME for writes, A plus parallel probe (T3) for reads | **design** - `yt-cluster/dns.md` §§Option 1-3 |
| 2 ms / 15 ms example used in Part 1 ch. 01 | **derived** - `cap/p1/01-the-theorem-and-the-trap.md` line 589-591 |
| No client library ships the pattern | **not built** - no such code in any source read |
| Sketches use `lookup_host` / `getaddrinfo`; no source on stub-resolver setup | **asserted** (absence) - `yt-cluster/dns.md` Option 2 |

## The runtime restart

| Claim | Status |
|---|---|
| Changing `serve_dns`, `dns_port`, `dns_zone`, `cluster_alias`, `cluster` restarts the responder | **shipped** - `mod.rs` 2070-2083 |
| `cluster` refused once set | **shipped** - `rmc.rs` 152-154 doc comment |
| Applied under the config write lock; link set read from config, recomputed after apply | **shipped** - `mod.rs` 2077-2081 comment, 2395-2398 doc |
| Restart on its own task, DNS task lock held to the end, old sockets gone before new bind | **shipped** - `mod.rs` `restart_dns` 2400-2420; same at tag v1.21.7 |
| `a_dns_row_committed_at_run_time_does_not_freeze_the_node`: two `dns_zone` commits, 10 s bound each, server running with second zone | **tested** - `mod_test.rs` 47-66; `ok` in run `20261204-133615` (`unit.log` 17679) and `20261204-050027` (19044) |

## Where the argument fails

| Claim | Status |
|---|---|
| `32_dns.sh` planned, absent among 75 scripts | **not built** - `topology/PLAN.md` 262; directory listing |
| No query against a running cluster is tested | **derived** from the test list above |
| Design's timing figures (~4 s, 3 s, 4 s) not printed | **asserted** - `yt-cluster/dns.md` §How it works, §Option 1; no test document |
| TTL 60 s against ~1.23 s refresh; caches may hold a minute | **derived** - `DNS_TTL`, `ping_tick_sleep_ms` |
| No ACL, rate limit, size cap, TSIG, transport security | **not built** - absent from `dns.rs` (functional gap, no source discusses it) |
| Site article line count "under 250", repo copy "under 300"; module 423 lines (about 380 outside tests) | **derived** - `wc -l dns.rs`; both docs' closing paragraphs |
| Improved failure detection latency, no measurement | **asserted** - both docs' closing paragraph |
| No figure for query latency, load or memory | **not built** (unmeasured) |

## What follows

| Claim | Status |
|---|---|
| Chapter 20: `yt_llm()` picks the dialect by where rows live; chapter 21 measures it | **derived** - `cap/PLAN.md` §4 Part 4 rows 20-21 |
| Chapter 18's placement decision is what chapter 20 consumes | **derived** - `cap/p4/18-data-placement-postgresql-clickhouse-mongo-s3.md` §What follows |
