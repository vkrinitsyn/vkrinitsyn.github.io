---
published: false
---

# 4.05 Cadence, circuit breaker, traffic shaper - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **What a failing pipeline cost before any of this**
   The defect-first opening, and it is a quoted one: `resilience.md` §Today in
   rppd states that `aks()` deletes the etcd message after `invoke` whatever
   the result, "so a failing pp loses every message it is handed"; there is no
   retry, and the next event of that pp runs as if nothing happened; per-pp
   limits are "none: no rate, no parallel cap beyond `queue`, no backlog
   bound. A slow pp can hold every context of the node". Capacity was one
   global bound, `max_db_connections` Python contexts per node. Settles what
   the three mechanisms exist to undo, from `resilience.md` §Today in rppd and
   `rppd/README.md` §Overall architecture.

2. **Cadence watches the producer, the breaker the consumer, the shaper the
   node**
   The division, stated once so the rest of the chapter can use it:
   `resilience.md` §Scope - "Cadence (rppd 0.2.8) notices a pp whose producer
   has gone quiet; the breaker notices a pp whose consumer keeps failing" -
   plus the shaper as how many calls of a function run at once on a node. All
   three live in rppd only; `resilience.md` §Scope (D1) is explicit that
   "ytserv and etcds get neither", which is why the ClickHouse sink's own
   missing timeout (F4) had to be fixed separately. Status from
   `rppd/release-notes/0.2.16.md`: all three listed as new, 2026-10-19.

3. **No event is dropped, and one pipeline never stalls another**
   The invariants the three mechanisms are built to keep, from `resilience.md`
   §The rules: a trigger fires after its commit and cannot be refused, so
   shaping and breaking only delay an event; a pp that is open, at its limit
   or out of tokens is skipped and the next pp runs; state lives in the
   database, in each node's own row, readable with SQL and picked up after a
   restart; every column comes through `rppd.yaml` and schema_guard with no
   hand-written DDL (`rppd/README.md` §Schema says the same); and "off unless
   configured" - a pp with the columns at 0 or null behaves exactly as before.

4. **Cadence: the event is the message that did not arrive**
   The mechanism in full from `rppd/README.md` §Cadence: an `rppd_cron` row
   with `cadence = true` watches instead of scheduling; `fn_id` names the
   consuming function whose `schema_table` is the `/q/` path watched; `cron`
   is the expected cadence, a message due by the end of the first full cron
   period after the last one seen (the `*/5 * * * *` and `0 9-17 * * 1-5`
   examples); `watch_min`, `retry_sec`, `watch_q`, `deadline_q`; the ok ->
   watch -> deadline walk with the watch message repeated every `retry_sec`
   and exactly one deadline message; recovery sends `ok` to the queue of the
   state it left. A row whose function is not on a `/q/` path, or whose cron
   does not parse, gets `error_msg` and is never evaluated.

5. **Cadence needs `rppd_cron` to be a synced table**
   The one place a Part 4 resilience feature depends on a Part 1 setting.
   `rppd/README.md` §Cadence: the watcher on whichever node consumed notes
   each arrival (written at most every 5 s), the master evaluates every 5 s
   and re-reads `last_seen`, and "with the consuming function on several nodes
   of a YT Cluster, `rppd_cron` must be a synced table for their arrivals to
   reach the master". `92c_rppd_cadence.sh`'s own header explains why it
   registers the table and what `CAD_SYNC=0` costs: C6, the watch surviving
   the leader stopping, "cannot pass". Also the mastership caveat ch. 01 left
   open - state in the row is what lets a new master continue.

6. **The breaker holds events, it does not drop them**
   The state machine from `resilience.md` §Circuit breaker and the columns
   from `rppd/README.md` §Circuit breaker: `breaker_fails` failures in a row
   (a Python exception, or `took_ms > breaker_slow_ms` when set) open it;
   `breaker_open_sec` then one probe, doubling per re-open to
   `breaker_open_max_sec` (30 / 900 by default); a probe that succeeds closes
   it and drains the held events. What holding means concretely: the etcd
   message stays unacknowledged, a trigger event keeps its log row with
   `took_ms` null - and `resilience.md` concedes that needs `fn_logging`,
   without which a held trigger event lives in memory only, as before.

7. **Retry, dead letter, and the idempotence the function author owes**
   From `rppd/README.md` §Circuit breaker and `resilience.md` D3: with
   `max_attempts` a failed event goes back to the head of its line and is
   retried when the breaker lets events through; after the last attempt it
   goes to `dlq` and only then is its message acknowledged. The README states
   the consequence in its own words - "That is at-least-once delivery: a
   function with retries must be idempotent" - and nothing enforces it.
   `max_attempts = 0`, the default, keeps the old behaviour: record the error,
   move on. `92b_rppd_breaker.sh` B5 is the verified case: a poison message
   tried three times, landing in `dlq` carrying its key, its attempt count and
   its last error, with the good messages around it flowing.

8. **One breaker per node, because that is where the failures are seen**
   `resilience.md` §Circuit breaker (D2): evaluated on the node that runs the
   pp, because that node sees the failures without a round trip "and it keeps
   working when the master is unreachable, which is exactly when failures
   cluster". Each node's state is its own row of `rppd_function_state`,
   primary key `(fn_id, node_id)`, each node writing only its own rows so they
   never overwrite each other; the node id travels in every message. On
   restart a node reads its rows back and an `open` row stays open until its
   back-off ends. `92b` B2 asserts the plural directly: every node that ran
   the pp opens its own breaker and sends its own `open` notice.

9. **The shaper steers by the function's own latency, and the hard caps sit on
   top**
   `resilience.md` §Traffic shaper gives the law and the reasoning: an
   adaptive concurrency limit `L` per pp per node, halved on a failure, cut
   10% by a call past target, raised by `1/L` by a call inside it with `L` in
   flight, each decrease at most once per round, where a round is `ceil(L)`
   completions since the last decrease and the window is the last 100
   completions; `target_ms = 0` learns the target as twice the 10th percentile
   of that window. Why concurrency rather than rate: a Python call holds one
   context for its duration, so "a slowing downstream lowers `L` before it
   starts failing, and the breaker is the last line, not the first". On top,
   from `rppd/README.md` §Traffic shaper: `max_parallel`/`min_parallel` as
   ceiling and floor, `rate_per_sec`/`burst` as a token bucket, and
   `max_backlog` which sends one notice and refuses nothing.

10. **Where a held call waits, and in what order**
    The place the built thing differs from the design, which R2 requires
    stating. `resilience.md` §Phases sketched a readiness predicate inside
    `pick_one`; phase 2's build note records the change: a call that may not
    start waits in its function's own shaper, in order, like the breaker's
    held events, "so a function's own events never overtake each other and the
    pick loop stays as it was", released by a freed slot or the next token on
    a timer per function with no spinning. Two orderings follow and both are
    load-bearing: the shaper's gate runs before the breaker's, and a call the
    breaker holds gives its slot back. Also what is **not built** from that
    phase - `pick_node` skipping nodes whose breaker is open and preferring
    headroom, because embedded in ytserv `pick_node` has no node weights and
    runs every event where it arrives.

11. **Transitions are messages; the state is a row**
    The common surface, from `rppd/README.md` §§Cadence, Circuit breaker,
    Traffic shaper and `resilience.md` D6: all five kinds - cadence
    `watch`/`deadline`/`ok`, breaker `open`/`closed`, `dead`,
    `throttled`/`recovered`, `backlog` - are JSON on etcd producer keys
    `<q>/producer/<pp id>-<epoch ms>`, sent on transitions only and never per
    event, to `notify_q` or `dlq`. What acts on them is deliberately somebody
    else's decision: "a wait, an email, a self-healing API call, an
    escalation". Beside the messages, `rppd_function_state` (`state`, `since`,
    `attempt`, `last_error`, `held`, `limit_now`, `updated`) is the SQL view,
    with `limit_now` written at most every 5 s - the same operating language
    ch. 01 claimed for the whole stack.

12. **What the breaker work uncovered in the queue**
    `resilience.md`'s phase 1 build note records three queue defects fixed on
    the way, each of which had been losing or serialising work before any
    breaker existed: a `queue` line kept the in-progress mark of a finished
    event and so ran one event only; a busy line made `pick_one` skip every
    other topic of its priority; and an event returned to a line that no
    longer existed was dropped. Described as behaviour rather than reproduced
    from the internal phase log, per R4. The honest reading is the one the
    house style wants: the mechanism that was meant to stop events being lost
    found the code already losing them.

13. **What the public checks prove, and what only the unit tests do**
    The evidence, named and bounded. `92b_rppd_breaker.sh` B1-B5: a restart
    adds the columns through SchemaGuard, a breaker opens on every node that
    ran the pp, nothing runs while open, and after recovery every message -
    before and during - is processed, with no state row left open.
    `92d_rppd_shaper.sh` D1-D4: `max_parallel = 2` never runs more than two at
    once on a node, `rate_per_sec = 2` spaces starts at least 400 ms apart, a
    capped function does not delay an uncapped one, and `max_backlog` sends
    one `over` and one `under` per node. `92c_rppd_cadence.sh` C1-C6 including
    the watch surviving the leader stopping. What is deliberately absent, in
    each script's own words: the adaptation law itself (unit tests over
    scripted latencies in `shaper.rs`, because "a live downstream that slows
    on cue would measure the test's timing more than the shaper") and the
    code-change reset. All in the nightly's `topology-py` suite;
    `yt-cluster-lite/tests/nightly/results.yaml`, run 20261130-040041, 347 passed
    and 0 failed.

14. **Where the argument fails**
    Real concessions, each traceable. The default is still the old behaviour -
    `resilience.md` §The rules says off unless configured, so the message loss
    of the first section is what an unconfigured function still gets, and the
    two statements of the ack rule (ack only on success or dead letter,
    against a function at 0 behaving exactly as before) are not reconciled by
    either source. The adaptive limit is unit-tested, not measured against a
    real downstream, so the word adaptive in the plan's thesis is a mechanism
    claim and not a measurement. Nothing in either named source gives a
    timeout on a Python call, so a downstream that hangs instead of raising
    never counts a failure while `breaker_slow_ms` is 0. Held trigger events
    need `fn_logging` to survive a restart, and nothing bounds `held`.
    Per-node breakers with `pick_node` steering not built mean events still
    arrive at a node whose breaker is open. Standalone rppd and etcds get no
    metrics at all (D9), and `rppd.cadence.state` appears in the instrument
    table but not in any built list. And cadence watches for silence, not for
    correctness: a producer sending wrong messages on time stays `ok`.

15. **What follows**
    The handover: the queues these mechanisms watch and write to are chapter
    06's key-value surface and chapter 07's ordered delivery, whose
    at-least-once contract ch. 01 already published and which is why §Retry's
    idempotence requirement is the function author's and not the runtime's;
    the `notify_q` messages are chapter 09's
    notification-against-stored-message distinction in a concrete case; and
    the ClickHouse sink whose missing timeout `resilience.md` F4 fixed outside
    the breaker's scope belongs to chapter 11. Closes the runtime block
    (02-05) that ch. 01's "What follows" opened.

## What no source provides

- No measurement of any of the three mechanisms. There is no latency,
  throughput or convergence figure anywhere: nothing says what L settles to
  against a real downstream, how many events a typical hold accumulates, or
  what the rppd.shaper.wait histogram looks like in practice. This chapter can
  build no equivalent of Part 1 ch. 16's "Three runs a configuration cost"
  table, and R3 therefore has almost nothing to govern. It is the single
  reason the chapter projects below the mechanism target.
- No timeout on a Python function call is named in any source read.
  breaker_slow_ms is off by default, so with it unset only an exception counts
  as a failure, and a call that hangs rather than raising is not covered by
  any mechanism in the chapter. rppd/README.md's 60 s note is explicitly about
  test(level) runs, not calls, and says such a run is logged and not stopped.
- No guidance on choosing values. Nothing in resilience.md or rppd/README.md
  says what breaker_fails, breaker_open_sec, max_parallel or max_backlog
  should be for a given downstream, so the chapter can define every column and
  recommend none. Part 1 ch. 17 ("Choosing a level per table") has no
  counterpart here, and a reader wanting one will not get it from these
  sources.
- Whether an unconfigured function still acknowledges a queue message whatever
  the result is not settled. resilience.md §The rules states a message is
  acknowledged only once its function succeeded or was dead-lettered; §The
  rules also states that a pp with the columns at 0 or null behaves exactly as
  before, and before meant aks() deleting the message after invoke regardless.
  One of the two has to be narrower than it reads and no source says which.
- The code-change reset is documented but not reachable in the build that
  matters. rppd/README.md says an UPDATE of the function's code probes at once
  instead of after the back-off, and that rppd sees a change of rppd_function
  within seconds and reloads its tables whole every minute;
  92b_rppd_breaker.sh's header says embedded rppd reads rppd_function at
  startup only, so "a runtime edit never reaches it". Which is true of the
  current embedded build is not settled by any source read.
- Nothing bounds the hold. No source gives a limit on rppd_function_state.held
  or on the memory a long-open breaker's held trigger events occupy without
  fn_logging, so the operating cost of leaving a breaker open for its maximum
  900 s back-off cannot be stated.
- No worked escalation. Both sources deliberately stop at the queue - "a wait,
  an email, a self-healing API call, an escalation" is up to whatever consumes
  it - so the chapter cannot show one end-to-end path from a deadline message
  to a human. alerts.md, which might carry it, is ch. 09's source and is not
  named for this chapter.
- No cadence instrument confirmed. rppd.cadence.state is in resilience.md's
  instrument table, absent from every "Built" list in its phase log, and named
  in no release note, so whether it exists is an open question rather than a
  stated status.

## In the contract, in no source read

- "The adaptive limits" as measured behaviour. The plan's thesis asks for the
  adaptive limits around a failing pipeline; the adaptation law is specified
  in resilience.md and unit-tested (shaper.rs, 9 tests over scripted latency
  series - converges down, climbs back, one outlier does not halve L), but
  92d_rppd_shaper.sh excludes it on purpose and no source measures it against
  a live downstream. The chapter can present it as a stated and unit-tested
  rule, never as a measured one.
- A recommendation the reader can act on. The thesis implies limits a reader
  sets; neither named source gives a single suggested value, a sizing method,
  or a worked configuration for any downstream, so a "how to configure this"
  section would have to be invented and is not proposed.
- Cadence's source list. The plan names only resilience.md and rppd/README.md
  for a chapter whose title leads with cadence, and resilience.md covers
  cadence only in passing (one paragraph in §Scope, one row in §Today). The
  specification lives in rppd/README.md §Cadence and in 92c_rppd_cadence.sh,
  which the plan does not name - the plan entry's source list is incomplete
  for its own title and should be corrected rather than quietly widened.
- Publishable provenance for roughly half the chapter's status facts.
  resilience.md is a yt-cluster internal document (R4), and the build dates,
  the D1-D10 decision table and the phase log are exactly what R4 forbids
  reproducing verbatim. The mechanisms and the shipped behaviour are usable;
  where a status claim rests only on that file and not on rppd's public
  README, release notes or test scripts, the chapter has to state the
  behaviour without citing the internal log.

## On the sources

Read in full: rppd/README.md (20,624 bytes - the real one, with §§Cadence,
Circuit breaker, Traffic shaper, Tracing, Schema; the site copy was not used);
yt-cluster/resilience.md (title "Circuit breaker, traffic shaper,
OpenTelemetry - design", ~20 K, of which §§Scope, The rules, Today in rppd,
Circuit breaker, Traffic shaper, Configuration, Phases 1-2, Tests and D1-D6
are this chapter's half and the OpenTelemetry material is not);
cap/p4/01-the-glue-moved-into-the-database.md and p4/01_status.md (house style
and the status-table shape); p1/16 section shape; p4/00-part.md; PLAN.md §2
(R1-R8), §3, §4 Part 4.  Also read:
yt-cluster-lite/tests/topology/92b_rppd_breaker.sh (B1-B5 and its own exclusions),
92c_rppd_cadence.sh (C1-C6, the CAD_SYNC and min_cluster_size notes),
92d_rppd_shaper.sh (D1-D4 and its own exclusions), topology/README.md rows
80-83 and the topology-py / topology suite split;
yt-cluster-lite/tests/nightly/results.yaml (latest run 20261130-040041: topology-py
347 passed / 0 failed; results.yaml is per suite, so no per-script row exists
and the chapter cites the suite); rppd/release-notes/0.2.16.md, TODO.md,
version.md (0.2.21); vkrinitsyn.github.io/yt/pillars.md.  Four discrepancies
the chapter has to resolve or declare rather than smooth over. (1) Version:
resilience.md dates cadence to "rppd 0.2.8", but rppd's own public release
notes have no 0.2.8 - they run 0.2.7 then 0.2.16, which is labelled "The first
version in the repository after 0.2.7" and lists cadence, the breaker and the
shaper together as new on 2026-10-19. The publishable number is 0.2.16. (2)
resilience.md's own status header says "phases 0-2 built, phase 3 in part
(2026-10-13)", while its phase log carries further "Built 2026-10-16" entries,
so the header is stale against the file it heads. (3) The code-change reset
and the embedded reload conflict described in gaps. (4) The ack rule for an
unconfigured function conflicts with "off unless configured", also in gaps.
Not a discrepancy but worth recording: rppd/README.md's due-date wording ("by
the end of the first full cron period after the last one seen") and 92c's
("the SECOND cron fire after the last message seen") agree arithmetically on
both worked examples; the chapter should pick one phrasing.  Nothing in
pillars.md covers cadence, the breaker or the shaper, so this chapter has no
pillar to hang on - unlike ch. 01, which rested on pillars 10-17. Russian
terminology is already fixed by the existing stub at cap/ru/p4/05-...:
каденция, предохранитель, формирователь трафика, конвейер for a pipeline
process; the standard closers in the Russian tree are «Где довод не работает»
(19 of 30 Part 1 chapters) and «Что дальше» (20), and both section titles
above use them.  Note on scope kept out: resilience.md's OpenTelemetry half
(D7-D10, the yt.tx root span, the instrument table, the F1-F4 ytserv findings)
is the larger part of the file and belongs to Part 1 ch. 14 and 29 and to Part
2 ch. 11, not here. Only the six instruments that make these three mechanisms
observable, D9's embedded-only rule, and F4 as a scope boundary are proposed
for this chapter.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Чего стоил сбойный конвейер до всего этого
2. Каденция смотрит на источник, предохранитель - на потребителя,
   формирователь - на узел
3. Ни одно событие не теряется, и один конвейер не останавливает другой
4. Каденция: событие - это сообщение, которое не пришло
5. Каденции нужна синхронизируемая таблица `rppd_cron`
6. Предохранитель задерживает события, а не теряет их
7. Повтор, `dlq` и идемпотентность, за которую отвечает автор функции
8. По предохранителю на узел - там и видно отказы
9. Формирователь ведёт по задержке самой функции, а жёсткие пределы - сверху
10. Где ждёт задержанный вызов и в каком порядке
11. Переходы - это сообщения, состояние - это строка
12. Что работа над предохранителем вскрыла в очереди
13. Что доказывают публичные проверки, а что - только модульные тесты
14. Где довод не работает
15. Что дальше
