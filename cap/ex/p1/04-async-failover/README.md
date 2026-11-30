# 04-async-failover - the acknowledged write that is gone

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** two plain PostgreSQL instances - a primary and one asynchronous
standby - and the ability to stop the primary and promote the standby. No
cluster, no extension: this is a demonstration about PostgreSQL's own
replication, which is the baseline the chapter's disqualification is argued
against.

**Chapter:** 1.04, *Availability is a service level, not a letter*
**Supports:** claim 13's sharp end - that losing an acknowledged write on
failover is disqualifying rather than tunable.

## What it shows

A write is committed on the primary and acknowledged to the client. The standby
is asynchronous, so it has not received that commit record yet. The primary is
then stopped and the standby promoted - the ordinary automatic-failover
sequence.

After the promotion the row is **not there**. The client was told the write had
happened. It had. It no longer has. Nothing in the sequence was a malfunction:
asynchronous replication means exactly this, and the configuration was doing
what it was asked.

The example then repeats the same sequence with `synchronous_commit = on` and a
synchronous standby, where the commit waits for the standby's acknowledgement
and the row survives the promotion - at the latency chapter 02 measured, which
is the cost of the guarantee.

## How to run it

```sh
export PRIMARY=... STANDBY=...        # host:port of each
./lose-a-write.sh async               # the loss
./lose-a-write.sh sync                # the same sequence, guaranteed
```

The script prints each step before it takes it, and refuses to run against
anything whose `pg_is_in_recovery()` answer does not match what it expects - so
it cannot be pointed at the wrong instance by a mistyped variable.

## What to look for

- **The acknowledgement and the absence, in that order.** The script prints the
  commit's success, the row's presence on the primary, the standby's replay
  position behind it, and then the row's absence after promotion. That sequence,
  in writing, is the chapter's argument.
- **The lag at the moment of the kill.** `pg_stat_replication`'s `replay_lsn`
  against the primary's `pg_current_wal_lsn()` is the size of the window. It is
  usually milliseconds, which is why this failure is rare and why it is not
  rare *enough*: the rate cannot be measured by the business, because the
  business never learns which writes were in that window.
- **The sync run's latency.** It is the price of the guarantee, and the chapter's
  position is that it is the right purchase for the ledger class and the wrong
  one for the session class - which is chapter 16's per-table level and chapter
  17's procedure.

## What this example is not

It is not a criticism of PostgreSQL. Asynchronous replication is documented to
behave this way and is the correct choice for many workloads. The chapter's
claim is narrower and harder: that **for the class of data where something
decides on the row**, a configuration that can lose an acknowledged write is not
a tuning option but a disqualification - and that the decision therefore belongs
per table rather than per cluster.

## Source

The sequence is standard PostgreSQL streaming replication and promotion, as its
documentation describes. The synchronous baseline it is compared against is
chapter 02's measured `4.410 ms / 226.8 tps` to two standbys, quoted there with
its conditions. Chapter 14 reports the same baseline's one parallel round trip -
4.03 ms with one standby, 4.15 with two.
