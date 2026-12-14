---
published: false
---

# 4.06 etcd API v3 as the cluster's key-value store - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `etcd` commit `9cffb8e` (`etcds` 0.25.2; working tree differs
from it only in file modes of `e2e/run.sh` and `.github/proto-compare.sh`, and
in `live/security/*`, not read). `cargo search etcds` -> 0.25.2. Runs read:
`etcds` CI `e2e` run 47381468400, 2026-12-04, scheduled, checkout `9cffb8e`
(`gh run view 47381468400 -R vkrinitsyn/etcd --log`: `cargo test
--all-features` with a PostgreSQL service and `SIGNON_TEST_DB`, then
`e2e/run.sh`, "24 passed, 0 failed"; no "auth tests skipped" line); `etcds` CI
`proto` run 46927785499, 2026-12-02; nightly `20261204-080407`
(`yt-cluster-lite/tests/nightly/logs/20261204-080407/topology-3.log`, 93_etcd.sh)
and nightly `20261204-050027` (`nightly/logs/20261204-050027/topology-4.log`,
29l_cluster_lock.sh); both nightly runs list `etcd: 9cffb8e` in
`nightly/results.yaml`.

| Claim | Status |
|---|---|
| Inside YT the etcd services join ytserv's gRPC server via `add_all_services` on the node port, 7421 by default; no 2379, no HTTP gateway | **shipped** - `etcd/agent.md` §In YT Cluster ("One port"); `yt-cluster/ytserv/src/state/iputil.rs` `Host::serve_etcd` (internal); `etcd/examples/yxetcd.rs` header |
| A client must speak gRPC; `curl` cannot stand in | **derived** - from the row above; `yt-cluster-lite/tests/topology/93_etcd.sh` header |
| Mounted only where node-level `serve_etcd` is on; default off | **shipped** - `yt-cluster/ytserv/src/rmc.rs` (`serve_etcd: false`, `("serve_etcd", Node)`), `iputil.rs` (`if serve`), internal; `93_etcd.sh` §6 comment; `yt-cluster/combined-config.md` node row (internal). The off case is asserted by no check |
| Standalone binds `listen_client_urls`, default `localhost:2379`; peers on the same port | **shipped** - `etcd/agent.md` §Running it standalone (settings table) |
| `status` is a reachability probe open to any caller, names the leader | **shipped** - `etcd/agent.md` §Supported API (Maintenance); **tested** - `93_etcd.sh` check 1, run `20261204-080407`; `e2e/run.sh` K1 `endpoint status` one leader, run 47381468400 |
| `status` version reads `rust etcds/0.25.2 registry/2` on the nightly cluster | **tested** - `topology-3.log` run `20261204-080407` ("version=rust etcds/0.25.2 registry/2 dbsize=7") |
| Each node probes peers' `status` every 20 s | **shipped** - `etcd/agent.md` §Queues ("every 20 s") |
| A node also listens on loopback at the same port | **shipped** - by reference to `cap/p3/05-secretkv-on-the-etcd-kv.md` and its status (1.21.10 release notes) |
| `proto-compare.sh` takes etcd's newest `v3.x.y` tag, fetches only proto files, diffs byte for byte; difference or missing file fails | **shipped** - `etcd/.github/proto-compare.sh` |
| `proto.yml` runs on push, pull request, weekly (Mon 06:17) and by hand | **shipped** - `etcd/.github/workflows/proto.yml` |
| Hard lock: no proto outside `proto/etcd/` but third-party; generated packages only etcd's six | **shipped** - `proto-compare.sh` (the `[proto]` hard-lock block, `case` list `mod|authpb|mvccpb|etcdserverpb|v3electionpb|v3lockpb`) |
| Generated code committed, regenerated only with `ETCDS_GEN_PROTO=1`; normal build runs no protoc | **shipped** - `etcd/agent.md` §Changing the crate; `etcd/build.rs` |
| On 2026-12-02 compared with etcd v3.7.4, all six files the same | **tested** - `proto` run 46927785499 log ("etcd-io/etcd v3.7.4 at 2e8a5c9", six "same:" lines) |
| yxetcd is built against third-party `etcd-client` and uses nothing of `etcds` | **shipped** - `etcd/examples/yxetcd.rs` header; `93_etcd.sh` header |
| 93_etcd.sh: seven-node docker cluster; status, put/get/range/delete, absent as rc 3, cross-node read, watch streams, late node gets next; 14/0 | **tested** - `topology-3.log` run `20261204-080407` ("14 passed, 0 failed", "PASS (75 s)") |
| e2e/run.sh: three etcds processes, etcdctl 3.5.17 from etcd's release and etcd-client; K1-K3, C1, F1, F2; 24/0 after the full test suite | **tested** - run 47381468400 ("== etcds e2e: etcds 0.25.2, etcdctl etcdctl version: 3.5.17", "== e2e: 24 passed, 0 failed"); `etcd/.github/workflows/e2e.yml` (`ETCD_VERSION: v3.5.17`) |
| `python-etcd3` is the client rppd hands a function; a Go client named; neither run here | **asserted** - `etcd/agent.md` §What it is (names them); ch. 03 status (`etcd3.client`); no run read exercises them against the surface |
| "Any etcd client works": tested for two, asserted beyond | **derived** - from the rows above |
| KV: put; range one key/range/prefix with `limit`, `count_only`, `keys_only`; delete; txn incl. nested; `range_stream` one chunk; `compact` no-op | **shipped** - `etcd/agent.md` §Supported API (KV); `etcd/release-notes/0.25.2.md` (`keys_only`); **tested** - `services.rs` `what_the_official_api_added`, `txn_runs_gets_deletes_and_nested_txns`, `srv::kv::remote_tests::keys_only_answers_the_keys_without_their_values`, run 47381468400 |
| KV lacks revisions/versions, filters, pagination, linearizable read | **shipped** - `etcd/README.md` §Supported APIs ("wo: filter, range, version, pagination, linearizable read"); `agent.md` §What it is |
| Watch: create one key/range, cancel, progress; PUT and DELETE events; no start revision, filters, fragments | **shipped** - `etcd/agent.md` §Supported API (Watch); **tested** - `client.rs` `test_watch`, `test_watch_prefix`, `test_watch_sees_deletes`, run 47381468400 |
| Lease: grant (min TTL 5 s), revoke, keep-alive, TTL with keys, leases | **shipped** - `agent.md` §Supported API (Lease); `etcd/src/coord.rs` `MIN_TTL = 5`, `srv/lease.rs` (`ttl.max(MIN_TTL)`); **tested** - `lease_lock.rs` tests, run 47381468400 |
| Maintenance calls as tabled | **shipped** - `agent.md` §Supported API (Maintenance); `etcd/src/srv/maintenance.rs` |
| Cluster: `member_add`, `member_list`, `member_promote`; `member_remove`, `member_update` unimplemented | **shipped** - `etcd/src/srv/parking.rs`; **tested** - `services.rs` `a_lone_node_lists_no_members_and_promotes_none`, `every_call_of_every_service_is_answered`, run 47381468400 |
| Auth only with feature `auth` and `auth_db_url`, else `unimplemented` | **shipped** - `etcd/src/srv/auth.rs`; **tested** - `services.rs` `election_and_auth_answer_unimplemented`, run 47381468400 |
| Election registered, every call `unimplemented` | **shipped** - `srv/parking.rs` (campaign, proclaim, leader, observe, resign); **tested** - `election_and_auth_answer_unimplemented`, run 47381468400 |
| Namespace is the client's; server keeps ranges/deletes/txns under a prefix; two namespaces see their own keys | **tested** - `namespace.rs` `test_namespace_kv`, `two_namespaces_see_their_own_keys_only`, run 47381468400 |
| Every call of every service answered as the table says | **tested** - `services.rs` `every_call_of_every_service_is_answered`, run 47381468400 |
| A put counts once a majority of nodes holds it, this node included, over the peers still written to: 3 need 1, 2 need both, lone needs none | **shipped** - `etcd/src/peer.rs` `committed`, `BroadcastPlan::send` (`quorum_total` = Online peers); `agent.md` §What it is; **tested** - `peer::quorum_tests::a_write_counts_once_a_majority_of_the_nodes_holds_it`, run 47381468400 |
| A put missing the majority is applied locally and answers `aborted` E040; a timed-out peer turns Spare and stops counting | **shipped** - `peer.rs` (demotion loop, `Status::aborted(tr!("peer.quorum"))`), `etcd/locales/en.yml` `peer.quorum` E040; **tested** - `peer::state_tests::an_online_peer_that_fails_a_write_is_demoted_and_the_put_aborted`, run 47381468400 |
| It is an acknowledgement rule, not consensus; on a split each side counts only peers it reaches | **derived** - from the two rows above and ch. 01 |
| Every stored version and revision is 0 | **shipped** - `services.rs` comment in `txn_compares_every_target`; `agent.md` §What it is ("There are no revisions") |
| A watch starts from now; reconnecting misses changes silently | **shipped** - `agent.md` §What it is; the silent miss **derived** |
| `compact` no-op; `hash_kv` revision 0 | **shipped** - `srv/kv.rs` `compact`, `srv/maintenance.rs` `hash_kv` (`hash_revision: 0`) |
| Txn compares on version/revision see 0: `version = 0` true, `version > 0` false, `create_revision < 1` true on an existing key | **tested** - `services.rs` `txn_compares_every_target`, run 47381468400; `etcd/src/kv.rs` `evaluate_compare` |
| A txn guarded by `create_revision == 0` succeeds whether or not the key exists; value-vs-empty cannot tell absent from empty | **derived** - from the row above (`Compare::value("missing", Equal, "")` true) |
| etcdctl `lock` / Go `concurrency` order by revision and are no clients of etcds | **shipped** - `agent.md` §What it is; `e2e/run.sh` K4 comment |
| Every watch frame carries a header, revision 0, because the Go client reads it unchecked | **shipped** - `agent.md` §Supported API (Watch, `[watch-header]`); **tested** - `srv::watch::tests::every_watch_frame_carries_a_header`, run 47381468400 |
| Revisions, filters, fragments, pagination, linearizable read: absent, not refused | **not built** - `README.md` §Supported APIs lists them as "wo:"; §Won't do names only Cluster, Election, Storage |
| No-op table: `defragment`, `move_leader`, `compact`; `downgrade` VALIDATE/CANCEL version, ENABLE `failed_precondition` | **shipped** - `srv/maintenance.rs` `downgrade`, `defragment`, `move_leader`; **tested** - `services.rs` `maintenance_reports_the_store_and_accepts_the_no_ops`, `maintenance_alarms_and_downgrade`, run 47381468400 |
| `hash`/`hash_kv` over keys that replicate and the caller may read | **shipped** - `srv/maintenance.rs` (`policy.propagates(k) && policy.may_serve(k, remote)`); **tested** - `the_hashes_follow_the_store`, run 47381468400 |
| `snapshot` carries the keys in memory | **tested** - `a_snapshot_carries_every_key`, run 47381468400 |
| Alarms real, kept on the raising node, listed by `status` | **shipped** - `agent.md` §Supported API (Maintenance), §Known gaps; `release-notes/0.25.0.md`; **tested** - `maintenance_alarms_and_downgrade`, run 47381468400 |
| Answering rather than refusing keeps operators' scripts working | **derived** - the chapter's reading; no source states the reason |
| Won't do: Cluster, Election, Storage, because YT's Raft and PostgreSQL do them | **shipped** - `etcd/README.md` §Won't do |
| `data_dir`, `wal_dir`, `snapshot_count`, `heartbeat_interval`, `election_timeout` accepted and ignored; other etcd fields accepted, unused | **shipped** - `agent.md` §What it is, §Running it standalone ("Every other field is etcd's...") |
| A starting node loads the first answering peer's keys; full stop starts empty | **shipped** - `agent.md` §What it is; ch. 01; **tested** (one node restarted) - `e2e/run.sh` F1, run 47381468400 |
| `/q/` and `/queue/` keys: message puts never stored, registry, delivered keys deleted to acknowledge | **shipped** - `agent.md` §Keys |
| `route::is_control`: three segments, or five with `c`/`consumer`, is registry | **shipped** - `agent.md` §Keys; `etcd/src/route.rs` |
| A delete under `/q/` is not a DELETE event | **shipped** - `agent.md` §Supported API (Watch row exception) |
| Registry writes go through `put_control`/`put_kv`, never `kv_put` | **shipped** - `agent.md` §Changing the crate |
| Prefix policy settings table | **shipped** - `agent.md` §Running it standalone; `etcd/src/prefix.rs` |
| Local rules are properties of the key since the peer header is client-settable; a mistyped exception stays local | **shipped** - `prefix.rs` module doc |
| A peer missing from `peer_zones` is unzoned and excluded | **tested** - `peer::zone_tests::an_unlisted_peer_is_unzoned_which_excludes_it`, run 47381468400 |
| Policy unit tests (independent rules, new branch fails safe, remote local-only refused for read/write/delete/txn, read-only txn write refused, zone scope) | **tested** - `prefix::tests::*` (14), `srv::kv::remote_tests::a_remote_caller_cannot_read_a_local_only_key`, `..._cannot_write_or_delete_...`, `a_txn_touching_a_local_only_key_is_refused_remotely`, `a_txn_write_under_a_readonly_prefix_is_refused`, `peer::state_tests::a_zone_scoped_key_reaches_only_the_same_zone`, run 47381468400 |
| `/secret/` is local, local-only and read-only with the secret store on | **shipped** - `agent.md` §In YT Cluster ("The secret mirror"); test by reference to `cap/p3/05` status (K9) |
| A bridge prefix holding a key served to no remote caller refused at start, exit 14 | **shipped** - `agent.md` §Running it standalone (`bridge_*` row); `etcd/src/main.rs` (`ExitCode::from(14)`) |
| Leader = embedder's (YT: Boss, each 5 s tick) else lowest node id among this node and written-to peers | **shipped** - `agent.md` §Leader leases and locks, §Leader leases locks and sequences - adopted |
| A call on another node forwarded; not leader E165, no peer for leader E166; failed connection turns peer Spare, next leader next | **shipped** - `agent.md` §Leader leases and locks; `locales/en.yml` E165, E166; `release-notes/0.25.2.md`; **tested** - `lease_lock.rs` `a_follower_s_lease_and_lock_calls_are_the_leader_s`, `e2e/run.sh` F2, run 47381468400 |
| Leases on leader, one clock; grant/revoke replicated before answer; unknown lease E167; keys deleted on revoke/expiry; full TTL on takeover | **shipped** - `agent.md` §Leader leases and locks; **tested** - `lease_lock.rs` `a_put_with_a_lease_nobody_granted_is_refused`, `a_lease_not_kept_alive_expires_with_its_keys`, `a_new_leader_takes_the_leases_and_the_lock_holders_over`; `e2e/run.sh` K3, run 47381468400 |
| Locks queued per name, FIFO; `name/<lease hex>`; no-lease lock gets `lock_ttl` 60 s; unlock or lease end frees | **shipped** - `agent.md` §Leader leases and locks, settings (`lock_ttl`); **tested** - `lease_lock.rs` `a_lock_is_one_holder_s_until_it_is_unlocked_or_its_lease_ends`, `sys.rs` `a_lock_with_no_lease_holds_one_of_the_lock_timeout_and_the_same_lease_locks_once`, run 47381468400 |
| Decisions are system records written before the answer; majority or E205; takeover reads a majority under a ballot; superseded leader E213; records in no client's range/watch/snapshot | **shipped** - `agent.md` §System records and sequences; `release-notes/0.25.0.md`; **tested** - `sys.rs` `two_leaders_named_at_once_hand_out_nothing`, `a_new_leader_goes_on_above_the_mark_and_keeps_the_lock_holders`, `a_client_reaches_neither_the_sequences_queues_nor_the_records_as_a_peer`, run 47381468400 |
| YT keeps records in each node's config rows; restart of every ytserv with PostgreSQL up finds sequences, leases, locks; a lock stays held | **shipped** - `agent.md` §Leader leases locks and sequences - adopted ("The records kept"); **tested** - `29l_cluster_lock.sh` S3, run `20261204-050027` |
| Kept records bring a sequence back after a full stop (crate) | **tested** - `sys.rs` `kept_records_bring_a_sequence_back_after_a_full_stop`, run 47381468400 |
| 29l: SQL advisory locks and sequences across nodes, restart, PostgreSQL stopped, leader stopped; 24/24 | **tested** - `topology-4.log` run `20261204-050027` ("24 passed, 0 failed") |
| The proto lock forbids a Sequence service; sequences ride a queue pair | **derived** - `proto-compare.sh` hard lock; `agent.md` §Supported API (Sequences row) |
| Client request on `/q/etcds-seq/p/<id>`, JSON as shown, answer on its reply queue; consumer on demand; 5 s -> E211 | **shipped** - `agent.md` §System records and sequences ("Any etcd client", "Sequences, by a queue pair"); `locales/en.yml` E211; **tested** - `sys.rs` `an_etcd_client_takes_numbers_by_the_queue_pair`, run 47381468400 |
| Cache 1 cluster order; cache N unique, per-node order; restart/leader switch -> gap never repeat | **shipped** - `agent.md` §System records and sequences; **tested** - `sys.rs` `two_nodes_never_hand_out_one_number_twice`, `29l` S1, S5 |
| Definitions embedder's or peer's only; client define refused; sequences' queues take no client consumer/answer/delete | **shipped** - `agent.md` ("The sequences' own queues are no client's"); **tested** - `sys.rs` `a_client_defines_nothing_on_the_requests_queue_and_answers_go_to_reply_queues_only`, run 47381468400 |
| `yt_nextval`, `yt_create_sequence` use the same machinery | **shipped** - `agent.md` §adopted ("SQL locks and sequences"); **tested** - `29l` S1-S5, run `20261204-050027` |
| Auth mapping: signon accounts, Authenticate = signon sign-in, roles/permissions signon's, `root`; every KV/txn/watch/lease/lock call checked | **shipped** - `agent.md` §Auth; `release-notes/0.25.0.md` |
| UserAdd/Delete/ChangePassword E186; `auth_db_url` without `peer_token` E173; 5 s cache | **shipped** - `agent.md` §Auth, §Running it standalone, §Known gaps; `locales/en.yml` E173, E186 |
| Auth tests against scratch signon DB passed | **tested** - `auth.rs` (7 tests incl. `accounts_are_signon_s_and_a_wrong_password_is_refused`, `a_node_with_signon_needs_a_peer_token`), run 47381468400, no skip note |
| ytserv builds etcds without `auth`; Auth answers `unimplemented` inside YT | **shipped** - `yt-cluster/ytserv/Cargo.toml` (`default-features = false`, features `etcd/tracer`, `etcd/clickhouse`, `etcd/bridge` only), internal; `agent.md` §Auth - not adopted yet |
| Any caller reaching a node's port reaches every key the policy serves it | **derived** - from the row above; ch. 03 |
| Adoption needs cluster `peer_token` from the secret store, signon tables in the cluster DB, ytserv's membership calls as a peer's | **design** - `agent.md` §Auth - not adopted yet |
| Six languages, four unreviewed; process-wide: `set_lang`, logger `lang`, `LANG`, English | **shipped** - `agent.md` §Language; `etcd/locales/` (six files); **tested** - `i18n::tests::the_language_is_the_first_one_given`, `the_logger_carries_its_language`, run 47381468400 |
| Inside YT: the cluster's `lang`, else the database's, else system locale, for every component | **shipped** - `yt-cluster/ytserv/src/main.rs` `apply_language` (internal). Differs from `agent.md` §In YT Cluster ("the system locale's") - source followed |
| Every error starts with `ETCD-Ennn`; match on code | **shipped** - `agent.md` §Language; `README.md` §Features |
| i18n tests fail on missing message, differing placeholder, reused code | **tested** - `i18n::tests::every_message_is_in_every_language`, `every_language_has_its_file_with_the_keys_in_order`, `every_key_used_has_its_message_and_every_message_a_use`, run 47381468400; `agent.md` §Changing the crate |
| Exit codes 11-16 | **shipped** - `etcd/src/main.rs` (`ExitCode::from(11..14)`, `exit_with_msg(.., 16)`); `agent.md` §Running it standalone (11, 14, 15, 16); 13 with too few peers per `e2e/run.sh` comment (E030) |
| Command-line secret warned (E227); env/config file alternatives | **shipped** - `agent.md` settings (`peer_token`); `release-notes/0.25.1.md`; `locales/en.yml` E227; **tested** - `cli::tests::a_secret_on_the_command_line_is_named`, run 47381468400 |
| No source claims etcds replaces an etcd deployment | **derived** - absence across `README.md`, `agent.md` |
| etcdctl 3.5.17 is older than the v3.7.4 files; no source states a version-skew position | **derived** - `e2e.yml` `ETCD_VERSION`, proto run 46927785499 |
| Nothing measured; 93_etcd.sh waits 5 s before cross-node read | **shipped** (absence) - no measurement in any source read; `93_etcd.sh` §3 (`sleep 5`) |
| `max_request_bytes` 1.5 MiB, `max_txn_ops` 128 stored, not enforced | **shipped** - `agent.md` §Running it standalone |
| No source describes rebuilding keys after a full stop | **derived** - absence; ch. 01 |
| Spare until embedder's `member_promote`; ytserv promotes every 5 s; registry sent whole; missed puts stay missed | **shipped** - `agent.md` §Known gaps, §Queues, §In YT Cluster ("What the peer missed stays missed"); `etcd/problems.md`; `srv/parking.rs` `member_promote`; **tested** - `93_etcd.sh` §5, run `20261204-080407` ("1 brought back") |
| Standalone no leader fencing across a split; inside YT Boss and ballot fence | **shipped** - `agent.md` §Known gaps, §adopted |
| `peer_token` to be set on any network a client shares with the nodes | **shipped** - `agent.md` §Known gaps |

## Outline points changed

- §2: the gate last compared against etcd v3.7.4 (run 46927785499), not v3.7.3
  as the 0.24.0 release note and the outline say.
- §3, §14: compatibility is tested with two outside clients - `etcd-client`
  and `etcdctl` 3.5.17 (`e2e/run.sh`, run 47381468400) - not one.
- §5: added the txn-compare finding (version and revisions always 0, so the
  `create_revision == 0` idiom does not guard); dropped the "etcdctl crashed"
  history.
- §6: dropped "alarms as a 0.25 addition" (history).
- §1: dropped the internal `serve_etcd=false` peer-retry defect (internal,
  history); default taken from `ytserv` source, not only the test comment.
- §4: added the 0.25.2 write-majority rule and Cluster's exact calls.
- §9: prefix policy is unit-tested in the crate CI; the outline's "no test of
  it is named" is stale.
- §13: inside YT the language is the cluster's `lang`, else the database's,
  else the locale (`ytserv` source); `agent.md` says locale only.
- §14: Spare promotion - registry sent whole on promotion (`problems.md`,
  §Known gaps); ordinary puts missed stay missed (§In YT Cluster). Full stop:
  system records survive inside YT.
- `yt-cluster/arch1_22.md`, `tpl2.md`: not used; `agent.md`'s public adopted
  section and `29l_cluster_lock.sh` carry the same facts.
