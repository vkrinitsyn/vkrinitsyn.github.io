---
published: false
---

# 4.05 Cadence, circuit breaker, traffic shaper - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read at `rppd` commit `6f4e781` (0.2.23, clean working tree for
`rppd/src`, `README.md`, `rppd.yaml`). Runs read: nightly `20261204-175924`
(`yt-cluster-lite/tests/nightly/results.yaml`,
`nightly/logs/20261204-175924/topology-py.log`) and `rppd` CI run
46928313824 (`gh run view 46928313824 -R vkrinitsyn/rppd --log`).

| Claim | Status |
|---|---|
| Every column of the three mechanisms defaults to off | **shipped** - `rppd/rppd/rppd.yaml` (`breaker_fails`, `max_attempts`, `max_parallel`, `rate_per_sec`, `max_backlog` default 0; `notify_q`, `dlq` NULL); `rppd/README.md` §§Circuit breaker, Traffic shaper tables |
| At the defaults a raised call is recorded (log row with `fn_logging`, node log), the event is done, its etcd message acknowledged whatever the result, the next event runs; no retry | **shipped** - `rppd.yaml` `max_attempts` description ("the error is recorded and the event is done"); `rppd/rppd/src/rd_breaker.rs` `breaker_done` (`max_attempts` 0 -> `ack`), `ack` -> `rd_etcd.rs` `aks` |
| A downstream down for ten minutes costs every message handed in those minutes | **derived** - from the row above |
| No per-function limit besides `queue`; `max_db_connections` is the node's only bound; a slow function can take every context | **derived** - `rd_config.rs` `execute`: with both gates off (`shaper_gate`/`breaker_gate` return early) only the context pool is consulted; ch. 02 |
| Cadence/breaker/shaper: configured on, evaluated by, off when (table) | **shipped** - `README.md` §§Cadence, Circuit breaker, Traffic shaper; `cadence.rs` (`cadence_tick` master only), `breaker.rs` `Cfg::on` (`fails > 0`), `shaper.rs` `Cfg::on` (`max_parallel > 0 \|\| rate_per_sec > 0`); `rd_monitor.rs` loop every `5*TIMEOUT_MS` |
| All three are in `rppd` 0.2.23, the version on crates.io and the commit the nightly built | **shipped** - `rppd/rppd/Cargo.toml` 0.2.23; `cargo search rppd` -> 0.2.23; `results.yaml` run `20261204-175924` `sources.rppd: 6f4e781` = the 0.2.23 commit |
| They cover `rppd` functions only; a `ytserv` path or the ClickHouse sink in `ytserv` or the `ch:` queue in `etcds` has neither | **derived** - the code is in `rppd/rppd/src` only; ch. 01 (the sink is an `etcds` build feature). Internal scope note agrees (not cited) |
| A trigger fires after commit and cannot be refused; breaker and shaper only delay | **shipped** - `README.md` §Circuit breaker ("its events wait instead of being lost"); ch. 02 (post-commit dispatch); `rd_breaker.rs`/`rd_shaper.rs` hold, never discard |
| "Nothing lost" holds only for a configured function; a failed event at `max_attempts` 0 is acknowledged and gone | **derived** - `rd_breaker.rs` `breaker_done` |
| An event that may not run waits in its own breaker/shaper outside the pick loop; other functions run | **shipped** - `rd_breaker.rs` and `rd_shaper.rs` module docs; **tested** - 92d D3 ("the uncapped function's messages ran in 0s while the capped one waited"), run `20261204-175924` |
| Breaker/shaper state per node in `rppd_function_state`, cadence state in `rppd_cron`; readable by SQL, read back after restart | **shipped** - `rppd.yaml` `rppd_function_state`; `rd_breaker.rs` `breaker_restore`; `cadence.rs` `STORED_SQL` |
| Columns declared in `rppd.yaml`, applied at startup by SchemaGuard; missing added, nothing dropped | **shipped** - `README.md` §Schema; `rppd/rppd/src/schema.rs` |
| 92b creates tables without the columns; the first restart added the seven breaker columns and `rppd_function_state` on every node; 92d found the shaper's six | **tested** - 92b B1 (two OKs), 92d "rppd added the shaper's six columns on every node", run `20261204-175924` |
| Columns at 0/NULL pass both gates; without the columns both stay off | **shipped** - `rd_breaker.rs` `breaker_gate`, `rd_shaper.rs` `shaper_gate` (early return); `rd_config.rs` `reload_fs` (optional columns only where the table has them); `README.md` §Cadence ("without them cron runs and cadence stays off") |
| Cadence columns and their meaning (table) | **shipped** - `README.md` §Cadence table; `rppd.yaml` `rppd_cron` |
| Due = end of the first full cron period after the last seen = the second fire after it; `*/5` 12:01 -> 12:10 | **shipped** - `README.md` §Cadence; `cadence.rs` `due_after`; **tested** - `cadence::tests::due_is_the_end_of_the_first_full_period`, CI run 46928313824, all nine jobs |
| `0 9-17 * * 1-5`: a Friday afternoon message is not flagged over the weekend | **derived** - `due_after` applied to the README's own example |
| A queue never seen counts from the master's start | **shipped** - `cadence.rs` `step` (`baseline` = `cron.started`); **tested** - `never_seen_counts_from_the_baseline`, CI run 46928313824 |
| Walk: watch (attempt 1, watch_q), repeat every `retry_sec`, deadline after `watch_min` once, ok back to the queue of the state left; `watch_min` 0 straight to deadline; `retry_sec` 0 once; bad row gets `error_msg`, never evaluated | **shipped** - `README.md` §Cadence; `cadence.rs` `step`, `emit_queue`; **tested** - `cadence::tests::watch_retries_then_one_deadline_then_ok`, `retry_zero_sends_watch_once`, `watch_zero_goes_straight_to_deadline`, `messages_go_to_the_queue_of_their_state`, `a_bad_cron_is_an_error`, CI run 46928313824 |
| Messages: JSON on `<q>/producer/<pp id>-<epoch ms>`; in cadence `pp` is the cron row's id | **shipped** - `cadence.rs` `producer_key`, `body` (`c.id`); `92c_rppd_cadence.sh` header ("`<rppd_cron.id>-<epoch_ms>`") |
| The two JSON examples | **shipped** - quoted from `README.md` §Cadence |
| 92c: on time stays ok 3 min; watch 113 s after last message; repeat 30 s later at attempt 2; deadline 120 s after watch began, once; ok in 5 s on deadline queue only; `watch_min` 0 straight to deadline; bad rows RPPD-E090/E092, nothing sent | **tested** - 92c C1-C5, run `20261204-175924`, suite `topology-py`, 92c 62 passed, 0 failed |
| Arrival noted by the consuming node's watcher; `last_seen` written at most every 5 s, never backwards; master evaluates every 5 s re-reading the rows as stored | **shipped** - `cadence.rs` `PERSIST_SEEN_SEC`, `SEEN_SQL` (`greatest`), `cadence_tick` (`STORED_SQL`); `README.md` §Cadence |
| In YT Cluster `rppd_cron` must be synced for arrivals to reach the master | **shipped** - `README.md` §Cadence (quoted requirement) |
| Unsynced, a queue busy on a follower reads silent on the master and gets watch/deadline messages | **derived** - from the row above and `cadence_tick` |
| `rppd` does not register the table; 92c registers it itself; with `CAD_SYNC=0` its failover check cannot pass | **shipped** - `92c_rppd_cadence.sh` header §Why ... rppd_cron is synced; no registration in `rppd/rppd/src` (grep) |
| A new master builds from the row as stored and continues a watch (old `since`, old attempt), no second watch | **shipped** - `cadence.rs` `runtime`, `Cadence::from_stored`; **tested** - `a_new_master_continues_the_stored_watch`, `the_stored_retry_schedule_carries_on`, CI run 46928313824 |
| 92c C6: leader stopped 30 s, new leader, row still watch with old `since`, deadline 185 s after original watch (`watch_min` 3), one watch and one deadline message; `min_cluster_size` lowered to a majority | **tested** - 92c C6, run `20261204-175924` (log: n2 stopped, n5 leads); quorum note from 92c header and log line "min_cluster_size -> 4" |
| Breaker columns and defaults (table) | **shipped** - `README.md` §Circuit breaker table; `rppd.yaml` |
| Failure = exception or `took_ms > breaker_slow_ms` when set; `breaker_fails` in a row open; success resets | **shipped** - `breaker.rs` `failed`, `step`; **tested** - `breaker::tests::opens_after_breaker_fails_in_a_row_and_a_success_resets_the_count`, `a_slow_call_counts_as_failed_only_when_breaker_slow_ms_is_set`, CI run 46928313824, nine jobs |
| Open: not called; after `breaker_open_sec` one probe; success closes and drains oldest first; failure re-opens doubled up to the max (30, 60, 120, 240, 480, 900) | **shipped** - `breaker.rs` `admit`, `step`, `backoff`; `rd_breaker.rs` `follow_up`, `breaker_after` (drain); **tested** - `open_holds_until_the_back_off_then_lets_exactly_one_probe_through`, `a_failed_probe_reopens_with_a_doubled_back_off_up_to_the_max`, CI run 46928313824. The sequence is **derived** from `backoff` |
| A call already running when it opened counts towards nothing | **tested** - `breaker::tests::a_call_finishing_while_open_changes_nothing`, CI run 46928313824 |
| `UPDATE` of `code` half-opens at once; reaches `rppd` within seconds standalone, at the minute's whole reload embedded | **shipped** - `README.md` §Circuit breaker; `rd_fn.rs` `merge` -> `rd_breaker.rs` `breaker_code_changed`; `rd_config.rs` `reload_stale`, `WHOLE_RELOAD_TICKS` 12 x 5 s, called from both monitor loops (`rd_monitor.rs`, incl. `lib-embedded`); **tested** for the transition only - `breaker::tests::a_code_change_half_opens_an_open_breaker_at_once`, CI run 46928313824 |
| `breaker_fails` set to 0 closes an open breaker and releases the held events | **shipped** - `breaker.rs` `admit` (`!cfg.on()` -> close), `rd_breaker.rs` `follow_up` (drain on close); **tested** - `off_never_holds_and_turning_it_off_closes_an_open_breaker`, CI run 46928313824 |
| No cluster check exercises the code-change reset or `breaker_fails` -> 0 | **shipped** - `92b_rppd_breaker.sh` header "Not here" (code-change reset); no 92b step sets `breaker_fails` to 0 |
| Held: in a list in node memory, oldest first; etcd message unacknowledged; logged trigger event keeps `took_ms` NULL and reruns; unlogged held trigger event lost on restart | **derived** - `rd_breaker.rs` `BreakerRt.held: VecDeque`, `breaker_gate`; `rd_config.rs` startup `where took_ms is null`; `README.md` §Circuit breaker ("a logged trigger event") |
| On restart open stays open to the end of its back-off; half-open probes at once | **shipped** - `breaker.rs` `Breaker::restored`, `rd_breaker.rs` `breaker_restore`; **tested** - `a_restored_row_keeps_an_open_breaker_open_until_its_back_off_ends`, CI run 46928313824 (the half-open case: `breaker::cov_test::a_restored_half_open_breaker_is_open_with_its_back_off_from_the_row`, same run, pure) |
| 92b: `breaker_fails` 3, `breaker_open_sec` 20; 4 messages opened it; `open` notice in 1 s with 3 failures and the error; row open; 6 more held, none ran; on recovery all 10 processed within 4 s, one `closed`, no row open | **tested** - 92b B2-B4, run `20261204-175924`, 92b 22 passed, 0 failed; settings from 92b `FN_SQL` |
| With `max_attempts` a raised event goes to the head of its line, held if the breaker is open; after the last attempt dead-lettered with key, value, trigger columns, last error, attempts; acknowledged only then; log row keeps `took_ms` NULL, one row for all attempts | **shipped** - `README.md` §Circuit breaker; `rd_breaker.rs` `breaker_done`, `breaker_retry`, `dead_letter`, `will_retry`; `breaker.rs` `dead_message`; `rd_config.rs` `execute` (`update_err` on retry). **tested** - `breaker::tests::a_dead_letter_carries_the_message_and_its_last_error`, CI run 46928313824 |
| Only a raised call is retried; a slow success counts against the breaker and is not rerun | **shipped** - `rd_breaker.rs` `breaker_done` comment and `f.error_msg.is_some() && max > 0` |
| "That is at-least-once delivery: a function with retries must be idempotent." | **shipped** - quoted from `README.md` §Circuit breaker |
| Nothing in `rppd` detects or prevents a non-idempotent retry | **derived** - no such check in `rd_breaker.rs` |
| Without a breaker retries are immediate (head of line, run when picked) | **derived** - `rd_breaker.rs` `breaker_retry` (no breaker entry -> `put_one(..., true)` + `respawn_drive`) |
| `max_attempts` set and `dlq` NULL: last failure logged, message acknowledged | **derived** - `rd_breaker.rs` `dead_letter` ("or only to the log without one"), then `ack` |
| 92b B5: `max_attempts` 3 and a `dlq`; poison message dead-lettered with key, 3 attempts, last error; log row done with its error; good messages processed | **tested** - 92b B5, run `20261204-175924` |
| Breaker evaluated on the node running the function; no round trip; works when the master is unreachable | **shipped** - `breaker.rs` module doc (per node); `rd_breaker.rs` (local state, no master call). The reasoning is the internal design note's, described not quoted |
| `rppd_function_state` PK `(fn_id, node_id)`; each node writes only its rows; node id in every message | **shipped** - `rppd.yaml` `rppd_function_state`; `rd_breaker.rs` `STATE_UPSERT`, `rd_shaper.rs` `LIMIT_UPSERT` (own `node_id`); `breaker.rs` `message` (`node`) |
| Standalone the master forwards by the weight its monitor keeps, not by breakers; embedded an event runs where it arrives | **derived** - `rd_monitor.rs` `pick_node` (iterates `stat.sort` weights, no breaker test); embedded monitor loop collects no node stats, so `pick_node` returns `None` and `rd_config.rs` `queueing` runs locally |
| Skipping open-breaker nodes and preferring shaper headroom | **not built** - not in `pick_node`; reason (embedded has no node weights, events run where they arrive) from the internal design note's build status, described not quoted |
| 92b asserts one `open` notice and open row per node that ran the pp; in this run the pp ran on 1 node | **tested** for one breaker - 92b B2, log line "the pp ran on 1 node(s)", run `20261204-175924`; several at once **shipped**, not seen |
| Adaptive `L` law: failure halves, slow -10%, within target with `L` in flight `+1/L`; floor/ceiling | **shipped** - `shaper.rs` module doc and `adapt`; `README.md` §Traffic shaper; **tested** - `shaper::tests::a_degrading_downstream_brings_the_limit_down_and_a_recovered_one_lets_it_climb_back`, `failures_halve_it_once_per_round_down_to_the_floor`, CI run 46928313824, nine jobs |
| Decrease at most once per round, round = `ceil(L)` completions since the last decrease; one outlier costs 10% | **shipped** - `shaper.rs` `adapt`; **tested** - `one_slow_outlier_does_not_halve_the_limit`, CI run 46928313824 |
| Target = `target_ms` or 2 x p10 of the last 100, learned after 10 completions; before that only failures lower `L` | **shipped** - `shaper.rs` `Shaper::target` (`window.len() < 10` -> `None`), `WINDOW` 100; **tested** - `a_learned_target_is_twice_the_tenth_percentile`, CI run 46928313824. "only failures" **derived** from `adapt` (`target` None -> no slow branch) |
| Calls allowed = floor(L), at least one | **shipped** - `shaper.rs` `slots`; **tested** - `the_limit_counts_calls_in_flight`, CI run 46928313824 |
| Concurrency, not rate, because a call holds a context for its duration; a slowing downstream lowers `L` before failing; the breaker is the last line | **derived** - from `rd_config.rs` `execute` (context held across `invoke`) and the law; the framing follows the internal design note, described not quoted |
| Fixed limits table (`max_parallel`, `min_parallel`, `target_ms`, `rate_per_sec`/`burst`, `max_backlog`) | **shipped** - `README.md` §Traffic shaper table; `rppd.yaml` |
| Rate cap alone (with `max_parallel` 0) rate-limits without a concurrency limit | **shipped** - `shaper.rs` `Cfg::on`, `ready` (limit test only when `max_parallel > 0`); **tested** - `the_rate_cap_holds_whatever_the_limit`, CI run 46928313824 |
| A token is dated from the call's actual start | **shipped** - `shaper.rs` `started_late`, `rd_shaper.rs` `shaper_started`; **tested** - `a_call_that_starts_late_dates_its_token_at_its_start`, `calls_that_start_late_together_give_their_interval_back_once`, CI run 46928313824 |
| `max_backlog` counts calls waiting in the shaper, acts only when the shaper is on, refuses nothing; one over, one under | **shipped** - `rd_shaper.rs` `shaper_gate` (early return when off), `release`, `shaper::backlog` (`rt.waiting.len()`); `rppd.yaml` `max_backlog`; **tested** - `backlog_sends_one_over_and_one_under`, CI run 46928313824 |
| `throttled` after 100 completions at the floor, `recovered` above it | **shipped** - `shaper.rs` `adapt` (`at_floor >= WINDOW`); **tested** - `throttled_after_a_window_at_the_floor_then_recovered`, CI run 46928313824 |
| `limit_now` written at most every 5 s while it moves | **shipped** - `rd_shaper.rs` `STORE_EVERY`; `rppd.yaml` `limit_now` description |
| Inside the node ceiling: an admitted call with no context returns its slot and is requeued | **shipped** - `rd_config.rs` `execute` (`shaper_undo`, `queueing(f, true)`) |
| 92d: `max_parallel` 2, 1 s calls, 8 messages, all ran, never more than 2 at once; `rate_per_sec` 2, 10 messages, all ran, starts >= 500 ms apart; uncapped ran at once; `max_backlog` 3: one over, one under, equal counts | **tested** - 92d D1-D4, run `20261204-175924`, 92d 10 passed, 0 failed |
| Gate order: shaper, then breaker | **shipped** - `rd_config.rs` `execute`; `rd_shaper.rs` module doc |
| A waiting call parks in its function's shaper in order; never overtaken; released by a freed slot or a timer per function at the next token; no spinning | **shipped** - `rd_shaper.rs` `shaper_gate`, `shaper_done`, `release`, `shaper_after` (`wake_at` timer) |
| A call held by the breaker gives its shaper slot back; a call with no context gives back its slot and the probe's turn | **shipped** - `rd_config.rs` `execute` (`shaper_undo`, `breaker_undo`); `rd_breaker.rs` `breaker_undo`; unit tests `rd_breaker::cov_test::a_gate_held_event_frees_its_line_and_a_probe_is_given_back`, `rd_shaper::cov_test::the_rate_cap_parks_a_call_until_its_token_and_a_slot_given_back_is_undone` start their own PostgreSQL and return early without one; passed in CI run 46928313824, log does not show whether they ran |
| Pick loop: priorities in order, first ready line; a busy line does not stop others | **shipped** - `rd_queue.rs` `pick_one` (`BTreeMap` by priority, busy line -> `continue`) |
| Message kinds, triggers and destinations (table); sent on transitions only | **shipped** - `README.md` §§Cadence, Circuit breaker, Traffic shaper; `cadence.rs` `emit_queue`; `rd_breaker.rs` `breaker_after`, `dead_letter`; `rd_shaper.rs` `shaper_after` |
| Half-open is in the row and the log, not sent | **shipped** - `rd_breaker.rs` `breaker_after` (`*t != Transition::HalfOpened` for `notify_q`; `STATE_UPSERT` for every transition) |
| A queue column that is not a `/q/` or `/queue/` path sends nothing and logs a warning | **shipped** - `rd_breaker.rs` `put_q` (`breaker.not_queue`); `cadence.rs` (`cadence.not_queue`); `cadence::is_queue` |
| Breaker and dead-letter JSON examples | **shipped** - quoted from `README.md` §Circuit breaker |
| What acts on a message is the consumer's; "a wait, an email, a self-healing API call, an escalation"; no source carries one end to end | **shipped** - quoted from `README.md` §Cadence; the absence **asserted** from the sources read |
| `rppd_function_state` columns and meanings | **shipped** - `rppd.yaml` `rppd_function_state`; `rd_breaker.rs` `STATE_UPSERT` (`held` = count at the transition) |
| Instruments on the host's meter, embedded only; standalone records none | **shipped** - `rppd/rppd/src/metrics.rs` module doc and names; `rd_config.rs` `ConfigurationRequest::Meter` |
| The nightly's telemetry check asserts `rppd.contexts` only | **tested** for `rppd.contexts` - `topology/91_otel.sh` O4, run `20261204-175924` (13 passed); the breaker/shaper instruments **shipped**, not asserted |
| No cadence instrument | **not built** - absent from `metrics.rs`; listed in the internal design note's instrument table only |
| Four queue properties (mark dropped when done; busy line -> next topic; held event drops its mark; return to a removed line starts a new one) | **shipped** - `rd_queue.rs` `done`, `unmark`, `pick_one`, `return_back`; `rd_breaker.rs` `breaker_gate` (`unmark`); **tested** - `rd_queue::tests::a_queue_line_moves_on_when_done_and_a_busy_line_blocks_no_other`, `a_held_event_leaves_its_line_free_for_the_drain`, `an_event_returned_to_no_line_is_kept`, CI run 46928313824, nine jobs |
| topology-py: 347 passed, 0 failed; YT Cluster 1.21.11 for PostgreSQL 18; `rppd` 0.2.23 | **tested** - `results.yaml` run `20261204-175924` (`version.deb 1.21.11`, `sources.rppd 6f4e781`), `logs/20261204-175924/yt-cluster_1.21.11_amd64-pg18.deb` |
| The scripts leave out the adaptation of `L` (quoted reason) and the code-change reset | **shipped** - `92d_rppd_shaper.sh` header "Not here" (quoted); `92b_rppd_breaker.sh` header "Not here" |
| CI 46928313824: pure unit tests in all nine jobs, no failure - 9 breaker, 11 shaper, 16 cadence, 4 queue | **tested** - counts of `breaker::tests`, `shaper::tests`, `cadence::tests`, `rd_queue::tests` in the run log; each present in 9 jobs |
| Dispatcher tests against a PostgreSQL they start return early without one; passed; log does not say whether they ran | **shipped** - `rd_breaker_cov_test.rs`, `rd_shaper_cov_test.rs`, `cadence_cov_test.rs` (`cov_node` -> `None` -> `return`), `cov_cluster.rs`; no skip line in the CI log (stderr captured) |
| `rppd`'s end-to-end workflow exercises none of the three | **shipped** - `rppd/e2e/run.sh` (no breaker, shaper, cadence or `max_attempts`) |
| No latency, throughput or convergence figure exists for any of the three | **asserted** - none in any source read |
| No time limit on a CPython call; `breaker_slow_ms` uses `took_ms`, set only at the end; a hung call holds its context and slot and opens no breaker | **derived** - `rd_config.rs` `execute` (no timeout around `invoke`; `sec` computed after it); `breaker.rs` `failed`; ch. 02 |
| The held list has no bound | **derived** - `rd_breaker.rs` `BreakerRt.held` (`VecDeque`, no cap) |
| An unacknowledged etcd message survives an `rppd` restart, not the loss of the dispatcher's node | **derived** - ch. 01 (`etcd/agent.md`: memory only, nothing survives a dispatcher restart) |
| Cadence watches silence, not correctness | **derived** - `cadence.rs` `step` reads only arrival times |
| No source recommends values for `breaker_fails`, `breaker_open_sec`, `max_parallel`, `max_backlog` | **asserted** - none in `README.md`, `rppd.yaml`, the scripts or the internal note |

## Discrepancies found while writing

- `05_outline.md` sections 1 and 12 are framed as history ("before any of
  this", "what the breaker work uncovered"); the chapter states the same
  facts as current behaviour (the defaults; the queue's four properties).
- `05_outline.md` gap "whether an unconfigured function still acknowledges"
  is settled by the source: `rd_breaker.rs` `breaker_done` acknowledges a
  failed event when `max_attempts` is 0. "No event is dropped" holds only for
  held events and for configured retries.
- `05_outline.md` gap "the code-change reset is not reachable embedded": the
  current source reloads `rppd_function` whole every 12 monitor ticks of 5 s
  in the `lib-embedded` loop too (`rd_monitor.rs`, `rd_config.rs`
  `reload_stale`), so a code change reaches an embedded breaker within a
  minute. The headers of `92b_rppd_breaker.sh` ("embedded rppd reads
  rppd_function at startup only") and `92c_rppd_cadence.sh` ("rppd loads ...
  at STARTUP") are stale against `rppd` 0.2.23.
- `05_outline.md` cites run `20261130-040041`; the chapter uses the latest
  run read, `20261204-175924` (topology-py 347 / 0, 92b 22, 92c 62, 92d 10).
- `max_backlog`: the internal note describes it as queued events of the pp;
  the source counts calls waiting in the shaper and only when the shaper is
  on (`rd_shaper.rs`). The chapter follows the source.
- 92b B2's "every node that ran it" held for one node in the run read.
