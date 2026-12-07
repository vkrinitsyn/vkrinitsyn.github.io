# 04-a-report-graded - a node's own rows, and the three levels read from them

**Class: Illustrative** - the rows and the levels below are the inputs and
the assertions of the unit test `a_node_reports_its_state_and_health` in
`src/api/yt_info.rs` at `f1f521f` (`yui` 0.4.1, MIT), which the file marks
as `ytctl`'s own test, copied with the grading. No run of it was read, so
the levels are what the test asserts, not output.
**Requires:** to run the test: a checkout of `yui` and
`cargo test a_node_reports_its_state_and_health`.

**Chapter:** 5.04, *The dashboard*
**Supports:** the section *Five levels, and where Unknown sits* - the
ladder, the three grades, the `(mon off)` rule, and Unknown between Info
and Warn.

## What it shows

The ladder, in declaration order, so the larger of two is `max`:

```
Ok  <  Info  <  Unknown  <  Warn  <  Crit
```

A follower's report, as rows of `yt_info('e')` (the `cluster` and peer
rows of the test, which carry addresses, are cut):

```
term            1
state           Good
fill            caught up through 1.9 of 1.9 in 1s
self            57ef5c58-520a-5b01-8b89-ce1f7612a377
leader          56b328a1-5696-5b58-b995-5a1648ad568e
uptime          45sec.
version         1.20.1
health          warn 1 alert(s): disk  (mon on)
health.alert.0  disk WARN cur 91 +0.40/min (warn@90)
health.metrics  cpu 3 mem 40 disk 91 conn 2 blocked 0 idle_ix 0 xid 0 cache_miss 0 wal_gap 0 cerr 0
health.suit     thp
```

graded `level` Warn (the monitor's first word), `state_level` Ok (`Good` is
in the cluster), `attention` Warn - the worse of the two. The other cases
the test asserts:

| `state` | `health` | `level` | `attention` |
|---|---|---|---|
| `Leader` | `ok  (mon on)` | Ok | Ok |
| `Off: 12sec.` | `ok  (mon on)` | Ok | **Warn** - out of the cluster, however healthy |
| `Spare+: 3sec.` | `ok  (mon on)` | Ok | Info - joining, nothing to fix |
| `Good` | `crit 2 alert(s): disk,xid_wrap  (mon on)` | Crit | Crit |
| `Good` | `ok  (mon off)` | **Unknown** | Unknown - the monitor sampled nothing |
| `Good` | no `health` row | Unknown | - |

The last row is a node that predates the health monitor.

## What to look for

- **`(mon off)` overrides the word.** A monitor that is off says `ok`; the
  grade is Unknown.
- **The state can outrank the health.** `Off` is Warn with a healthy
  monitor.
- **The node grades itself.** Every row is the node's own; no peer's view
  enters.

## What it cannot show

- **A run.** No result of this test was read; the chapter's tag for the
  grading is **shipped**, and the live probe of three nodes is S13's.
- **A colour.** The API answers words; no routed page draws them.

## Source

`src/api/yt_info.rs` (`HealthLevel`, `NodeHealth::level`, `state_level`,
`attention`, and the test) - `yui`, MIT, at `f1f521f`.
