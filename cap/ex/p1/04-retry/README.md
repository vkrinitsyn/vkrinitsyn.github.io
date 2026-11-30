# 04-retry - one extra wait, and what makes it safe

**Class: Simulated** - a self-contained program, no database. It ran, and the
output below is its real output.
**Requires:** Python 3. Nothing else.

**Chapter:** 1.04, *Availability is a service level, not a letter*
**Supports:** claim 13 - one extra wait beats an error with a button on it - and
the condition the chapter attaches to it, that a bounded automatic retry is safe
only because duplicates are refused rather than merged.

## What it shows

Twenty thousand writes through a server that sometimes fails *after* committing,
so the client cannot tell whether its write happened. The client retries on a
bounded schedule - attempt, +50 ms, +200 ms, then surface - and the model
asserts, over every request, that **no logical write was applied twice.**

Then it prices the retries: how much extra waiting they cost in total, and what
share of a 99.99% monthly budget that is.

The last section is the one worth the reading. Of the requests that retried,
most found **their own earlier write** and were refused as duplicates; the rest
had genuinely written nothing and applied on the second attempt. Those two
groups look identical from the client's side, and only the first is dangerous.
The unique key is what separates them, and without it the first group would have
applied twice with no error raised anywhere.

## How to run it

```sh
python -I retry.py
```

The failure rates, the retry schedule, the write latency and the seed are
constants at the top of the file. Raising the failure rates is how to see the
`surfaced` outcome, which needs three consecutive failures and so is normally
absent.

## Output

```
A BOUNDED RETRY: attempt, +50 ms, +200 ms, then surface
  20000 requests, write latency 18.257 ms, seed 20260929

outcomes
  applied             19863  99.31%
  applied-on-retry      137   0.69%

attempts used
  1 attempt        19792  98.96%
  2 attempts         208   1.04%

THE ASSERTION: no logical write applied twice
  distinct writes applied: 20000
  applied more than once:  0
  retries refused as duplicates: 137
  -> held. A retry is safe BECAUSE the duplicate was refused,
     not because the client was careful.

WHAT THE RETRIES COST
  extra wait, all requests: 14197.5 ms (0.2366 minutes)
  a 99.99% month allows:    4.32 minutes
  this run spent:           5.4774% of that budget
  per-request mean wait:    18.967 ms (one attempt would be 18.257)

TWO KINDS OF RETRY, AND THEY ARE NOT THE SAME
  retried at all:                 208
  found their own earlier write:  137  (refused as a duplicate)
  genuinely applied on a retry:   71  (nothing had been written)
  The first group is the dangerous one, and the unique key is what
  makes it safe: without it, those 137 requests would each have
  applied twice, and no error would have been raised.

AND THE FAILURE THIS DOES NOT PRICE
  requests that ran out of attempts: 0
  Such a request may or may not have applied - the client never got
  an answer. Telling the user is correct, but the ambiguity, not the
  latency, is the expensive part. At these failure rates it takes
  three consecutive failures, so the count is usually zero; raise
  the rates at the top of the file to see it.
  Chapter 09 is about the cost of resolving that ambiguity wrongly.
```

## What to look for

- **1.04% of requests retried, and the budget paid 5.5% of a month.** A retry is
  not free; it is cheap. Those are different claims, and the second is the
  chapter's.
- **The mean wait moved by 0.7 ms.** Per request, the retry is invisible. The
  cost lands on the availability number, not on the typical user.
- **The assertion is an `assert`, not a printed summary.** A violation stops the
  program. Chapter 25 is about what happens when a check can fail quietly, and
  this file is written the way that chapter argues for.

## Limits of this example

The retry is the client's and is **not built** as a supplied library - the
chapter says so, and this file is a model of what an application should do, not
a component of the product. What the product contributes is the refusal that
makes it safe: a duplicate is rejected rather than merged, which is chapter 03's
arbiter and chapter 16's error codes, both measured and tested there rather than
modelled here.

## Source

The retry schedule and the budget arithmetic are chapter 04's. The safety
property - duplicates refused, never merged - is chapter 03's and chapter 16's,
and chapter 09 records the one Jepsen finding where a duplicate insert committed
although every member had refused it.
