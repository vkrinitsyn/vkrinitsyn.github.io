# 16-wal-is-inert - a field that is accepted, stored, displayed and ignored

**Class: Simulated** - `bound.py` is a self-contained program, no cluster,
run on the authoring machine, and the output below is its real output. Every
number entering it is published in this book. `inert.sh`,
`stored-and-displayed.sql` and `tx.sql` need a cluster, were **not run**, and
show no output.
**Requires:** Python 3 for `bound.py`. `inert.sh` needs a cluster, `pgbench`,
and two encoded configurations from the operator tool - `CFG_NONE` for
`cluster_commit` none with `wal` unset, and `CFG_NONE_WAL_HALF` for the same
with `wal` half.

**Chapter:** 1.16, *Consistency as configuration*
**Supports:** §The field that was configurable and did nothing - "in the
measured runs the internal push fired **zero times** in every configuration,
because the field was not wired to anything" - and the sentence that makes it
a chapter rather than a footnote: a field accepted, stored, displayed and
ignored is worse than a missing one.

## What it shows

The chapter's evidence is a counter reading zero, which is direct and is the
strongest kind available. This directory adds a second line of argument that
needs no counter, no source and no cluster - **arithmetic on the published
latencies** - and then the experiment that argument predicts.

**The labelled figure is below the floor for the work its label describes.** A
log written on the peers ahead of the commit has to reach the peers, and this
book measured a hop at 1.46 ms. So `nodes=0, wal=half` costs at least 4.037 ms
if the field does anything at all. It measured **2.577 ms** - 1.46 ms *below*
the cheapest floor. Nothing crossed the network.

**And PostgreSQL corroborates the floor from outside the project.**
PostgreSQL's own synchronous replication does the comparable work and measured
4.410 ms in the same round, just above the computed 4.037. A configuration
claiming the same work for 2.577 ms is claiming to beat PostgreSQL's
synchronous replication by 41.6% *while also committing locally* - which is
not a performance claim anyone made. It is what the label would mean if the
label were true.

**The experiment is easy, so its null result is worth something.** The effect
being looked for is 57% of the baseline. At the measured 388 tps, every
plausible per-transaction spread needs under a third of a second of pgbench to
resolve it at three standard errors. `inert.sh` runs thirty.

**And `stored-and-displayed.sql` checks the four words in the chapter's
sentence one at a time.** Accepted: writing none plus `wal=half` raises
nothing - compare with §Combinations the system now refuses, where placement
with `half` is refused where the row is written, *with the reason and the mode
to use instead*. That guard exists; this one does not. Stored: the value is in
the row. Displayed: `yt_info` reports it back, and nothing in that output
distinguishes a wired field from an unwired one. The file prints
`cluster_commit` and `wal` side by side, which is the whole problem in two
rows: same five values, same row, same tooling, and one of them decides the
commit while the other decides nothing.

## `bound.py`, as run

```

==========================================================================
PART 1 - the floor for doing the work the label describes
==========================================================================

A log written on the peers ahead of the commit has to reach the
peers. The floor for that is one hop, and this book measured a
hop:

    on the wire                      0.760 ms
    this process's async stack       0.700 ms
    protobuf encoding               0.0022 ms
    ------------------------------  ----------
    one hop, end to end              1.460 ms

  So a `nodes=0, wal=half` transaction, if the field did
  anything at all, costs at least:

    one fan-out, peers in parallel                 4.037 ms
    one hop per peer, sequentially                 5.497 ms

    and what was measured under that label         2.577 ms

  The measured figure is 1.460 ms BELOW the cheapest floor.
  Nothing crossed the network. The label is wrong, and the
  arithmetic says so without reading a line of source or a
  single counter.

==========================================================================
PART 2 - the corroboration that is not from this project
==========================================================================

PostgreSQL's own synchronous replication does the comparable
work - the write is on the standbys before the client is
answered - and it was measured in the same round:

    PostgreSQL sync rep, two standbys    4.410 ms
    the floor computed in part 1         4.037 ms

  4.410 against 4.037: PostgreSQL's real implementation of this
  work lands just above the floor, which is what a floor should
  do. A configuration claiming the same work for 2.577 ms is
  claiming to beat PostgreSQL's synchronous replication by
  41.6% while also committing locally.

  That is not a performance claim anyone made. It is what the
  label would mean if the label were true.

==========================================================================
PART 3 - what inert.sh would detect, and what its null bounds
==========================================================================

A null result is worth only as much as the experiment's power,
so: to detect an effect of one hop - 1.460 ms - at three
standard errors, how many transactions does it take?

    per-transaction spread     n for 3 SE   at 388 tps
    0.5 ms                            1.1     < 0.01 s
    1.0 ms                            4.2       0.01 s
    2.0 ms                           16.9       0.04 s
    3.0 ms                           38.0       0.10 s
    5.0 ms                          105.6       0.27 s

  A thirty-second run at the measured 388 tps is about 11 640
  transactions. Every row above is satisfied within the first
  second of it. This is not a delicate experiment: the effect
  being looked for is 57%% of the baseline.

  So the inverse. If inert.sh observes a difference of no more
  than d between `none` and `none + wal=half`, the hidden push
  is bounded above by d, and d compares against a hop like this:

    observed d         vs one hop    vs the wire    vs protobuf
    0.05 ms                  3.4%           6.6%        2272.7%
    0.10 ms                  6.8%          13.2%        4545.5%
    0.20 ms                 13.7%          26.3%        9090.9%
    0.50 ms                 34.2%          65.8%       22727.3%

  Read the last column before the first. A difference of 0.05 ms
  is still twenty-three times the cost of ENCODING one message,
  which is where a bound on this kind of claim stops being
  useful: below a few hundredths of a millisecond the experiment
  is measuring the scheduler, not the feature. The honest
  statement a null result supports is 'no network round trip
  happened', and not 'nothing happened at all'.

==========================================================================
PART 4 - why this is worse than a missing field
==========================================================================

The chapter's blunt version: 'A configuration field that is
accepted, stored, displayed and ignored is worse than a missing
one: an operator who sets none plus `wal=half` believes they
have an ordered log on the peers, and they have nothing at all.'

What an operator loses by trusting it, concretely. Under `none`
the peers hold nothing for this table - not late, nothing. The
stated purpose of `wal` is that a crash leaves the peers able to
replay rather than empty. So the belief being purchased is:

    'if this node dies, the others can reconstruct its writes'

and the fact is:

    'if this node dies, those writes are gone'

No latency measurement reaches that difference, which is why
inert.sh checks the peers for the ROW as well as timing the
transaction. The timing says no push happened. The peers say
what that means.

all assertions passed

```

## How to run it

```sh
python3 bound.py                   # needs nothing

export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_NONE=... CFG_NONE_WAL_HALF=...
./inert.sh                         # T=60 ./inert.sh for tighter figures
```

## What to look for

- **Part 1's last line.** The measured figure is below the floor by exactly
  one hop. That is the argument, and it fits on one line.
- **Part 2 is the one that does not come from this project.** If PostgreSQL's
  own sync replication had landed *below* the computed floor, the floor would
  be wrong rather than the label - and the assertion at the bottom of
  `bound.py` fails if it ever does.
- **Part 3's last column, before its first.** A bound of 0.05 ms is still
  twenty-three times the cost of encoding one message. Below a few hundredths
  of a millisecond this experiment measures the scheduler and not the feature,
  which is why the honest claim is "no network round trip happened" and not
  "nothing happened at all".
- **`inert.sh`'s verdict has an ambiguous band**, not a threshold, and the
  likeliest cause of a hop-sized difference is listed first among the three
  things that look identical to the script: a checkpoint, a reconcile pass or
  another tenant moves a figure by more than a hop.
- **The peer table in `inert.sh` reads zero, and that is `none` working.** It
  is not evidence about `wal` at all, and the script says so: what `wal`
  promised to add is not a row but a log entry, which no SQL on any node can
  see. That invisibility is how the field stayed unwired without anybody
  noticing.
- **Part 4 has no numbers in it.** The cost of trusting this field is not
  latency, it is a belief - *if this node dies, the others can reconstruct its
  writes* - against a fact: those writes are gone. No measurement reaches that
  difference, which is why `inert.sh` checks the peers as well as the clock.

## What it cannot show

- **`inert.sh` was not run.** The authoring machine has no cluster, no
  PostgreSQL and no `pgbench`. Only `bound.py` ran.
- **It cannot show that the field does nothing at all**, only that no network
  round trip happens, and `bound.py`'s part 3 marks where the bound stops
  being informative. The counter reading zero is the better instrument and it
  is not reachable from SQL.
- **The floor assumes a push that leaves the machine.** An implementation that
  wrote something locally and called it a log on the peers would cost almost
  nothing and would also not be the feature. That is not a loophole in the
  argument so much as a different claim, and nothing here tests it.
- **Both encoded configurations are opaque.** If they differ in something
  besides `wal`, this experiment compares two things and attributes the
  difference to one. `stored-and-displayed.sql` prints the resolved view so
  the two can be compared field by field, and `inert.sh` lists that as the
  second thing to check before believing a positive result.
- **One cluster, one afternoon, c=1.** As everywhere in this chapter's
  examples, the relations are the claim and the figures are not.
- It says nothing about whether the field *should* be wired. The chapter's
  position is narrower and is about the present tense: until it is, the only
  honest reading of `wal` is that it is not a setting.

## Source

§The field that was configurable and did nothing is the chapter's own,
including the documented purpose of the field, the zero pushes, the two test
configurations whose labels misdescribe them, and the judgement that this is
worse than a missing field. The latencies - 2.577, 18.257 and 4.410 ms - and
the hop accounting of 1.46 ms split 0.76 wire, 0.70 async stack and 0.0022
protobuf are chapter 01's measured rounds. The refusal of placement with
`half` is §Combinations the system now refuses. `pgbench` wrapping a script in
one transaction unless told otherwise is documented PostgreSQL. The floor
argument, the comparison against PostgreSQL's own synchronous replication, the
power table and the inverse bound are written for the book and are **derived**
rather than measured.
