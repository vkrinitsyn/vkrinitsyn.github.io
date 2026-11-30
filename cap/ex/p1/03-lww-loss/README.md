# 03-lww-loss - what a clock decides

**Class: Simulated** - a self-contained program, no database. It ran, and the
output below is its real output.
**Requires:** Python 3. Nothing else.

**Chapter:** 1.03, *Consistency, from the observer's side*
**Supports:** claim 10 - clocks are the wrong arbiter; the winner of a conflict
is the first commit - and claim 17, that the loser must be told.

## What it shows

Two clients write one row, ten milliseconds apart, each acknowledged by the node
it wrote to. The same two writes are then merged by two rules, three times each,
with the second node's clock correct, thirty milliseconds behind, and thirty
milliseconds ahead.

Under **last-write-wins** the survivor changes with the skew. Three runs, three
different outcomes, and in every one of them a write that had already been
acknowledged no longer exists - with nobody informed.

Under **first commit wins** the outcome does not move at all, because no clock
is consulted, and the client that lost is refused rather than acknowledged.

The point is not that one rule picks a better winner. It is that one rule's
answer is decided by an error nobody in the system can see.

## How to run it

```sh
python -I lww.py
```

## Output

```
ONE ROW, TWO WRITES, 10 ms APART
  client 1 on node A wrote approved  at real   0.0 ms, stamped     0.0
  client 2 on node B wrote rejected  at real  10.0 ms, stamped    10.0

Both were acknowledged. The business does not care which of the two
values ends up in the row - it cares that a write it was promised
had happened is still there.

RULE 1: last write wins, by timestamp
--------------------------------------------------------------------
  clocks agree:            row becomes rejected   client 1's write is GONE
  node B is 30 ms behind:  row becomes approved   client 2's write is GONE
  node B is 30 ms ahead:   row becomes rejected   client 1's write is GONE

  Same two writes. Same network. Three different survivors, chosen
  by how wrong a clock was. Both clients were told they succeeded in
  every one of those runs, and in every one of them a write that had
  been acknowledged no longer exists.

RULE 2: the first commit wins, and the loser is refused
--------------------------------------------------------------------
  clocks agree:            row becomes approved   client 2 is REFUSED
  node B is 30 ms behind:  row becomes approved   client 2 is REFUSED
  node B is 30 ms ahead:   row becomes approved   client 2 is REFUSED

  The answer does not move, because no clock was consulted. The
  loser is handed the refusal, the state that is actually there, and
  the decision now open - which is the half of "first commit wins"
  that production adds (claim 17).

HOW MUCH SKEW IT TAKES
--------------------------------------------------------------------
  Any amount larger than the gap between the two writes. The gap
  here is 10 ms; for two users on one screen it can be 2 ms.
    skew    0.0 ms -> stamps    0.0 vs   10.0 : order preserved
    skew   -5.0 ms -> stamps    0.0 vs    5.0 : order preserved
    skew   -9.9 ms -> stamps    0.0 vs    0.1 : order preserved
    skew  -10.1 ms -> stamps    0.0 vs   -0.1 : ORDER INVERTED
    skew  -30.0 ms -> stamps    0.0 vs  -20.0 : ORDER INVERTED

  This is why the chapter says a clock is the wrong arbiter: not
  because clocks are bad, but because the error that decides the
  outcome is invisible to everyone involved.
```

## What to look for

- **The three survivors under rule 1.** The input never changed. Only the clock
  error did.
- **The threshold is the gap, not the skew.** Ten milliseconds of skew is
  harmless between writes a second apart and decisive between writes ten
  milliseconds apart. Two users on one screen are milliseconds apart, which is
  precisely the case the business cares about.
- **Rule 2's loser is refused *before* it is acknowledged.** That is the whole
  difference between a denial and a loss, and chapter 09 treats a lost
  acknowledged write as disqualifying rather than tunable.

## Limits of this example

It is a model. It does not exercise the product: no node, no transaction, no
network. What the product actually does - the subterm the cluster assigns, how
the order is agreed, and what the refusal looks like to a client - is chapters
12, 14 and 16, measured there rather than modelled here. This program is here to
settle one argument, which is whether a clock can be the arbiter at all.
