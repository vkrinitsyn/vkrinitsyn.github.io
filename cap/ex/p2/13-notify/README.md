# 13-notify - one message, and a receiver that does not trust it

**Class: Simulated** - `receiver.py` is a self-contained program with no
database, no cluster and no socket. **It was run for this book and the output
below is its real output**, pasted as it came back. It models the contract's
rules and is evidence about this chapter's argument, never about the product's
code. `ci_wait.sh`, the polling path on a real cluster, and `notify_queue.sql`,
the wiring, **were not run**: the authoring machine has no PostgreSQL, no
container runtime and no cluster, so **no output is shown for either of them
anywhere**. `message.json` is the message's shape with placeholder values; the
`failed` object in it is quoted from `yt-cluster/sge_worker.md` section 5.
**Requires:** for `receiver.py`, `python3` and nothing else - no arguments, no
environment, no network, and it is deterministic. For `ci_wait.sh`: a cluster
with module `M` holding a row, `psql` on the machine the CI step runs on, and
`NODE` `YX_DB` `VERSION` and `WAIT_SECONDS` in the environment; it **writes a
`yt:roll` row**, which starts a real roll. For `notify_queue.sql`: a cluster,
and the privilege to write a `C` configuration row, which changes behaviour
cluster-wide.

**Chapter:** 2.13, *Rolling across the cluster*
**Supports:** the section *One message at the end, and how a CI waits for it* -
the message's shape and its two outcomes, the worker sending it itself because
`sge_history` is local and an on-commit hook fires only for a synced table, the
two properties that bound what a receiver may conclude, and the three-step
contract. Also *What a roll row is refused for*, for a refused row putting
nothing on the queue, which is what makes the polling half necessary rather than
optional.

## What it shows

One message, and the three things a receiver must do because of how it travels.

### The message, and why the worker sends it itself

On finish or failure the cluster worker puts **one** JSON message on the etcd
queue the `C sge_notify_queue` row names. **Shipped**, `sge_worker.md`
section 5; `message.json` carries the shape with every value as a placeholder.
`outcome` is `finished` or `failed`, and `commit` holds what the roll deployed -
a whole commit, or an archive's tag `zip:<name>@<12 hex md5>`.

The worker does this itself rather than through an on-commit hook, and the
reason is the one the whole chapter rests on: **`sge_history` is node-local and
not synced, and an on-commit hook fires only for a synced table.** **Shipped**,
section 5. There is no way to get this message by watching the table.

It is said once per outcome at the sender: the worker keeps a set keyed
`db/version/outcome` and a second call with the same key returns without
sending. **Tested** by the unit test
`what_a_roll_ends_in_is_said_once_and_a_finished_roll_is_told_to_every_member`,
which calls it twice with the same roll and asserts the key is in that set.
That is **not** exactly-once delivery - it is the sender saying it once.

With the setting empty, which is the default, the outcome is logged and nothing
more, and a **failed roll is always logged**. **Shipped**, section 5.

### What bounds a receiver, and the three rules that follow

Two properties of the path, both **shipped** - `etcd/queue.md` lines 73 and 85,
`etcd/bridge.md` line 109:

| property | what the receiver must do |
|---|---|
| delivery is **at least once** | drop duplicates by version and outcome |
| the queue is **memory only** | keep a timeout of its own |
| - | the **rows**, not the message, are the record |

`receiver.py` is a receiver written to exactly those three, fed a schedule
chosen to exercise each once. Every message and every history row in it is
hand-written to the shapes the document gives; **none of it is captured
traffic**, and its clock is a logical tick rather than seconds, because what a
roll costs is published nowhere.

### The real output of `receiver.py`

```text
a receiver on the roll's notification contract
at least once, a memory-only queue, and the rows as the record
==============================================================================
the key the worker puts each message under, and the key this
receiver drops duplicates by - the same tuple:
    /q/<queue>/p/<db>-<version>-<outcome>
    (db, version, outcome)
this receiver's own timeout: 4 ticks after it wrote the yt:roll row
==============================================================================
tick  version  what happened                what the CI does
------------------------------------------------------------------------------
t1    1.4      message: finished            deploy the app
t2    1.4      message: finished (again)    dropped; verdict stays go
t3    1.5      message: failed              STOP this release
t4    1.6      timed out, asked the rows    deploy the app
               rows: yt:done
t4    1.7      timed out, asked the rows    STOP this release
               rows: yt:failed halted <node>: <reason>
t6    1.5      message: finished            deploy the app
t7    1.5      message: failed (again)      dropped; verdict stays go
t8    9.9      message: finished            not a roll this CI waits on
------------------------------------------------------------------------------
the verdict on each roll this CI waited on:
    release A  app  1.4     go    finished, by its message
    release B  app  1.5     go    finished, by its message
    release C  app  1.6     go    yt:done, by the rows
    release D  app  1.7     stop  halted, by the rows
==============================================================================
messages offered 6, on a roll this CI waited on 5, dropped as
duplicates 2; rolls decided 4, of them from the rows 2
==============================================================================
N1 every roll waited on reached a verdict ............................. PASS
N2 a duplicate changed no verdict ..................................... PASS
N3 one version, two outcomes, both acted on ........................... PASS
N4 a stale failure redelivered after a success did not revert it ...... PASS
N5 nothing shipped on a message that never came ....................... PASS
N6 a halted roll stopped its release .................................. PASS
N7 another database's message decided nothing here .................... PASS
==============================================================================
the two a reader is most likely to get wrong, both on 1.5:
  * keyed on the version alone, the `finished` after the `failed`
    looks like a duplicate, and the release never ships.
  * taking the newest message rather than dropping by key, the
    stale `failed` of t7 stops a release that had finished.
and the one the queue forces: the rows settled 2 of the 4 rolls,
because no message for them was ever delivered at all.
```

### What the numbers at the bottom are, and are not

They are properties of this model under this schedule, and nothing else: six
messages because the schedule holds six, two dropped as duplicates because two
are duplicates, two rolls settled from the rows because the schedule delivers no
message for them. **They are not a measurement of a cluster, and no source
publishes a duplicate rate or a loss rate for this queue.** Read the shape
rather than the count.

The shape is three findings:

**Version 1.5 is the whole argument for the key.** One version produced two
outcomes - it halted, an operator retried it, and it finished. A receiver keyed
on the version alone would take the second message for a duplicate and never
ship anything. Then the failure's duplicate is redelivered at t7, **after** the
success, and a receiver that takes the newest message rather than dropping by
key would stop a release that had finished. At-least-once says nothing about
order, which is why the key is the sender's own tuple - `db/version/outcome`,
the same one the message's queue key is built from.

**Half the rolls here were settled by the rows.** The queue is memory only, so
a dispatcher restart loses what it held, and the receiver's own timeout is the
only thing that notices. The rows are the record and the message is the prompt;
a receiver without a timeout of its own has no way to tell a slow roll from a
lost message, and a roll has no deadline, so it cannot wait for one to expire.

**A refused row sends nothing.** This is the case most easily missed, and
`receiver.py` cannot show it because there is nothing to show: a row refused, or
marked done because nothing was left to run, puts **nothing** on the notify
queue - a CI polls the row it wrote. **Shipped**, section 5. A receiver waiting
only for a message would wait longest for exactly the cases that were answered
fastest, which is why `ci_wait.sh` exists beside the model.

### The three-step contract

**Shipped**, section 5, and the order is the point:

1. **Before the app**, add the `yt:roll` row with the version the release needs.
2. **Wait** - on the bridge's call, or, with no way to receive one, by asking any
   node for `yt_info('E')`'s `sge` row and the history rows.
3. **Then deploy the app.** A `failed` message stops the release.

`notify_queue.sql` is step 1 and step 2 as SQL, with the `C sge_notify_queue`
row and the bridge's three settings. `ci_wait.sh` is the whole of it as a CI
step with no bridge, and its exit status is the contract: 0 deploy, 2 failed or
refused or halted, 3 abandoned, 4 the CI's own timeout went by, 5 the worker is
off so no roll will ever start.

Two details of it that are easy to get wrong, both **shipped**:

- **One node, named as a host.** The row and its progress are local to the node
  the row was written on, so a CI writes and polls the same node and names a
  host rather than a DNS alias that may answer from a different node next time.
  Section 5 states it for the CI's checks; it is true of a roll's row for the
  same reason.
- **The timeout is the CI's own.** A roll has no deadline - a migration can take
  hours - and a roll waiting for an absent node waits indefinitely by design.
  Nothing in the cluster shares the CI's patience.

Only a backward-compatible change goes before the app. The contract step that
removes what the old code used is its own roll afterwards: chapter 12 carries
that rule, chapter 11 the plan and the approval before step 1. **Nothing in
`ci_wait.sh` checks it, and nothing in the product does either** -
`ex/p2/08-diff-verdict/` is the verdict that would, shipped in `sge` 2.6.0.

### A check sends one too

A cross-node plan, snapshot or dump puts its own message on the same queue, with
`check`, `id`, `origin` and outcome `same` or `differs`. **Shipped**, section 7.
A receiver on this queue will see those beside rolls, and they are not versions:
`ok` stays false and `sge` counts none of them. `receiver.py` ignores anything
that is not a roll it waited on, which is the same defence and is N7 above.

## How to run it

The simulation, which is what the output above came from:

```sh
python3 receiver.py
```

No arguments, no environment, no network. It prints the same thing every time -
the output above was taken from a run under Python 3.11.4, and two further runs
gave a byte-identical result.

The cluster halves, which were not run:

```sh
psql -f notify_queue.sql -d app -h <one node>     # the C row and the bridge

export NODE=<one node> YX_DB=app VERSION=1.4 WAIT_SECONDS=3600
sh ci_wait.sh && deploy-the-app
```

`notify_queue.sql` writes a `C` row, which changes behaviour cluster-wide, and
its last block removes it again. `ci_wait.sh` writes a `yt:roll` row, which
starts a real roll on a real cluster; there is no dry-run form of step 1.

## What to look for when `ci_wait.sh` is run

- **The exit status, and nothing else.** `sh ci_wait.sh && deploy-the-app` is
  the contract. A CI that reads the script's output instead of its status has
  reimplemented the vocabulary.
- **Status 4 distinguished from status 2.** A timeout is not a failure: the roll
  may still be running, or waiting for an absent node, which it does
  indefinitely. Deploying on a 4 is the mistake this directory exists to
  prevent.
- **The reason text on a 2.** A refusal and a halt both exit 2 and read
  differently, and the difference decides whether anyone has to clear anything
  before the next release.
- **The count of nodes done, beside the request row.** The script prints it from
  the node it polled; each node's table holds that node's part only, so one node
  cannot answer it for the cluster, and `ex/p2/13-away-and-back/rows.sql` is why
  that matters.

## What it cannot show

**`receiver.py` is not the product.** It models three rules in about two hundred
lines and gets the right answer by construction. It cannot discover that the
message carries a different field, that the bridge reorders differently, or that
a particular etcd build loses more or fewer messages. Only a real bridge against
a real cluster can, and the bridge is Part 4's subject.

**No message in this directory was captured.** `message.json`'s `failed` object
is the document's own example, placeholders included; its `finished` object is
**derived** from the field list in `sge_notify()` and has never been seen on a
queue here. The queue key `/q/<queue>/p/<db>-<version>-<outcome>` is read out of
the same function.

**Nothing times anything.** The model's clock is a logical tick. How long after
a roll ends the message arrives, how long a roll takes, and therefore what
`WAIT_SECONDS` ought to be, are published nowhere - that is the chapter's own
statement, and the `3600` in the example is a placeholder, not a
recommendation.

**It does not exercise the bridge at all.** Delivery over HTTPS with a token in
the secret store, Kafka, the dead-letter queue and the throttled reproduce are
`etcd/bridge.md`'s, and no part of them runs here. The two properties quoted -
at least once, memory only - are quoted from that document and from
`etcd/queue.md`, not demonstrated.

**There is no alert sink.** `sge` results reach none, and adding them is the
fourth item in the order of work of `yt-cluster/alerts.md`, a file headed
"Nothing here is built". A reader wiring this up should expect to build the
receiving end, which is what `receiver.py` is a sketch of.

## Source

`yt-cluster/sge_worker.md` - section 2 for the `C sge_notify_queue` row and the
logged-only default, section 5 for the message and its JSON, `outcome`,
`commit`, the worker sending it itself because the history is local, the bridge
settings, the at-least-once and memory-only warning, the three-step contract,
and a refused row putting nothing on the queue; section 7 for the `msg`
vocabulary the rows are read by and for a check's own message. Status header:
2026-11-04, `sge` 2.3.0 and `ytserv` 1.20.
`ytserv/src/state/sge_worker.rs`, `sge_notify()` - the field list, the queue
key, and the `notified` set keyed `db/version/outcome`;
`ytserv/src/state/sge_worker_test.rs`,
`what_a_roll_ends_in_is_said_once_and_a_finished_roll_is_told_to_every_member`,
a `#[test]` function in the product's own source, compiled and run by
`cargo test` in `ytserv`. `etcd/queue.md` lines 73 and 85 for at-least-once
delivery and the memory-only queue; `etcd/bridge.md` line 109 for at least once
on the bridge and line 108 for the dead-letter queue being memory only too.
`yt-cluster/alerts.md`, 2026-11-05, headed "Nothing here is built", for `sge`
results reaching no alert sink. `ex/README.md` defines the four classes.
