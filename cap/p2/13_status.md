---
published: false
---

# 2.13 Rolling across the cluster - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Written against the chapter as it stands after step 4 of 2026-12-02: the
thirteen sections, the five examples and the five placed figures. One claim the
chapter carried as open is answered here, and one source is new.

## What the re-verification of 2026-12-02 changed

| was | is | evidence |
|---|---|---|
| `sge/version.md` line 1 is `sge` 2.6.0, **unpublished** | `sge` 2.6.0 **shipped** on 2026-12-02 | `sge/release-notes/2.6.0.md`; `sge/Cargo.toml` `version = "2.6.0"`; `sge/version.md` line 1 |
| The *Built in sge (2.6.0, 2026-12-01, published 2026-12-02)* section | the section is quoted as the document now heads it | `sge/rollout.md` closing section; the release above |
| To verify: whether `sge` 2.6.0 has published | answered; what is left is whether `sge_worker.md`, whose status header still reads `sge` 2.3.0 and `ytserv` 1.20, has been re-read against the released tool | `yt-cluster/sge_worker.md` status header, 2026-11-04 |
| no source named a second end-to-end cluster harness | `sge/e2e/run.sh` with `sge/e2e/compose.yml` stands up three nodes of the published `dbinvent/yt` image and `.github/workflows/e2e.yml` runs it - part of `sge` 2.6.0, run `46928947673` on the release push, and it drives `sge` directly, not the worker | the two files in `sge` 2.6.0 |

The nightly's container fixture therefore stays the chapter's **only**
end-to-end evidence for a roll, and the sentence saying so is left standing: the
`sge` harness exercises `sge` against three nodes, not `ytserv`'s cluster
worker, and it has never run in a released or committed state.

Not bearing on this chapter: `schema_guard`'s `tests/e2e_evolve.rs`, its
`ci.yml` installing PostgreSQL in both matrix cells and the coverage job, and
its new `e2e.yml` adding `--features slog,sqlite,mysql` with a MySQL service.
This chapter names none of them; it claims nothing about that crate's test
matrix, and so nothing here needed correcting for them.

## The claims, by section

| claim | tag | evidence |
|---|---|---|
| The entry point is an `insert` on any node, no leader required; the node it commits on is the origin, and the roll is of the database the row was written in | shipped | `sge_worker.md` section 5 |
| The same statement run on a follower | tested | `38_sge_worker.sh` W3 |
| The trigger `yt_sge_roll`, `AFTER INSERT` for each row, with one condition | shipped | `ytserv/src/state/sge_worker.rs`, `trigger_sql()` |
| The trigger wakes for an operator's row alone | tested | unit test `the_trigger_wakes_for_an_operators_row_alone` |
| Each node also looks at its own rows every 5 s | shipped | the `TICK` constant and its doc comment |
| Module `M` of `yt_config` as the gate; the table and trigger created in each database, a later joiner too; `yt_info('E')`'s `sge` row moving `off` to `idle`; `C sge_history` naming the table | tested | `38_sge_worker.sh`, the nightly |
| Three kinds of row start nothing: a `sge.rolling` row, `sge`'s own script rows, a hand-written `yt:pending` naming a node outside the cluster | tested | `38_sge_worker.sh` W1, W2c |
| The two-worker split, where each half runs and what it knows | shipped | `sge_worker.md` section 1 |
| `sge::migrate` on its own thread; `psql` and `git` on every node; the connection `ytserv` already has, so no node holds another's credentials or sees another's rows | shipped | section 1 |
| The gRPC surface in full - five things one node tells another, and what a reply carries | shipped | `ytcluster-types/protos/rg.proto`, `cluster.proto` |
| Not replication of DDL | shipped | section 1; chapter 01 carries the argument |
| No HTTP way in | shipped | section 10 |
| Origin first, followers, leader last, with the next node chosen at each move | shipped | section 5 |
| The origin's `executed_on` at or before every other node's, and every node's at or before the leader's - two comparisons, each read out of the node's own row | tested | W3c, W3d |
| A roll written on the leader starts there | tested | W7b |
| The three cases of the deciding function, origin-is-leader and origin-gone included | tested | unit test `the_order_of_a_roll` |
| The reason for the order: the leader's stall costs most, and by the time it is reached the change has applied on every follower | shipped | section 5 |
| The request row with an empty `target`; each node's local worker creating its own `yt:pending` row naming itself and marking it when its run ends; a halt adding one row per node with source `halt` | shipped | section 5 |
| The history table node-local and not synced, a node reading only rows naming itself | shipped | section 1 |
| The `msg` vocabulary, six values | shipped | section 7 |
| Serial on purpose, with both payoffs named | shipped | section 5 |
| A roll's wall-clock cost is the sum of the per-node runs, not the maximum | derived | the chapter's own arithmetic; no document states it |
| 30 s for an away node, then another is taken; the roll not finished until that node has it too | shipped, and tested | section 5; W6 asserts the request row still open while every other node's says `yt:done` |
| The collection of six intervals as a table | derived | each interval is stated where it matters; `sge_worker.rs` carries the same six as constants |
| The halt written in three places, and both reasons for the duplication | shipped | section 5 |
| The failed node's reason on its own row | tested | W4 |
| The leader not reached, and still not reached after the failed node is stopped | tested | W4b, W4f |
| The request row and the leader's copy reading `halted` | tested | W4e, W4g |
| A second roll refused while one is halted | tested | W4c |
| The halt's own row, source `halt` | shipped | section 7 |
| The step function returning `Halted` with the leader still to do | tested | unit test `one_node_at_a_time_a_failure_halts` |
| A node that cannot write its row answering with that failure for 60 s | shipped | section 7, the `UNRUN_SHOWN` constant |
| The operator's row containing `does not exist` - the substring as asserted, never a captured message | tested | W16, W16a |
| The leader taking over a dead cluster worker, the two answers, and itself as origin | shipped, and tested | sections 5 and 8; W5 |
| The four mechanisms against a second run, and the stated exception - a script that ended with no `ytserv` left to write its row | shipped | section 5 and the source's own words |
| Each script applied exactly once on every node, the orphaned backend gone, no false failure | tested | W14 |
| All at once: the setting as `*` or a table list, and a roll naming its table in its row's `source` | shipped | section 5 |
| A failure in all at once stopping nothing | shipped, and tested | section 5; W8c, W8d; unit test `all_at_once_a_failure_stops_nothing` |
| Together rather than in turn - 12 s, 8 s and 9 s on the six-node fixture | tested, as tolerances | W8b, W9b, W9d; `topology/env.sh` line 60. They tell the modes apart; they are not durations |
| Every node taking the DDL locks together, a bad migration reaching every node, the schema mixed only for a shorter time | shipped | section 5 |
| The six refusals, oldest first, a waiting row holding none behind it | shipped | section 5 |
| A row naming another commit, written while a roll was halting, refused and not halted with it | tested | W22, W27 |
| The message, its field list, `outcome` finished or failed, `commit` a whole commit or an archive's tag, and the queue key `/q/<queue>/p/<db>-<version>-<outcome>` | shipped | section 5; `sge_notify()` in `sge_worker.rs` |
| Said once at the sender, keyed db/version/outcome | tested | unit test `what_a_roll_ends_in_is_said_once_and_a_finished_roll_is_told_to_every_member` |
| At-least-once delivery and a memory-only queue | external | `etcd/queue.md` lines 73 and 85, `etcd/bridge.md` line 109 |
| A refused row, or one marked done because nothing was left to run, putting nothing on the queue; a CI polling the row it wrote | shipped | section 5 |
| The worker notifying itself because the history is local and on-commit fires only for a synced table | shipped | section 5 |
| The three-step CI contract, in that order | shipped | section 5 |
| The schema gate holding a mixed synced table out of comparison, judged by the same `C sg_migration` row, and reversed for a roll from the leader | tested | `32_schema_change.sh` S3, S5, S9 |
| A roll is not ordered against in-flight DML | design | `yt-cluster/rdbm.md`, headed "Analysis only - nothing here is implemented" |
| `sge` results reach no alert sink | design | `yt-cluster/alerts.md`, "Nothing here is built" |
| What a roll costs is unknown - no per-node duration, handoff interval or scaling with node count | asserted | the chapter's own statement; no source publishes one |

## The figures

| figure | what it rests on | anything new |
|---|---|---|
| 2.13.1 `p2-13-one-row-every-node.svg` | the rows above for the insert, the trigger, the 5 s look, the two workers, the gRPC surface, the node-local history, and no HTTP way in | nothing; every element is shipped or tested above |
| 2.13.2 `p2-13-origin-first-leader-last.svg` | the order, the two timestamp comparisons, the roll from the leader, the deciding function's three cases | the timelines carry no scale, which is the chapter's own statement about the absence of any published duration |
| 2.13.3 `p2-13-halt-on-every-node.svg` | the three places, both reasons, W4, W4b, W4c, W4e, W4f, W4g, the 60 s answer and W16a | the `does not exist` substring is drawn as the assertion, not as a captured message |
| 2.13.4 `p2-13-serial-vs-all-at-once.svg` | the mode and its setting, both payoffs, the all-at-once concessions, and W8b, W9b, W9d | the axis is marked as unscaled and the three figures as tolerances, on the drawing itself |
| 2.13.5 `p2-13-ci-waits.svg` | the three steps, the message's shape and key, the said-once unit test, the external at-least-once and memory-only properties, and the branch that sends nothing | no timeout figure appears anywhere on it, because none is published |
