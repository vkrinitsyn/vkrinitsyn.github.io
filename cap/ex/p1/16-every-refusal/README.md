# 16-every-refusal - five SQL states, four actions

**Class: Simulated** - `classify.py` is a self-contained program, no
database, run on the authoring machine, and the output below is its real
output. `provoke.sh` needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `classify.py`. `provoke.sh` needs two or more
cluster nodes and a level with sequential consistency on, from the operator
tool, in `CFG_SC`.

**Chapter:** 1.16, *Consistency as configuration*
**Supports:** §The refusals, by SQL state - the table of `40409`, `55409`,
`40001`, `55000` and `0A000` with what to do about each - under chapter 03's
claim 12, that a refusal with a message is a correct outcome and the
application's job is to route it.

## What it shows

A table of five error codes is easy to nod at and hard to implement
correctly. So `classify.py` writes the chapter's table as code and runs one
workload through it twice: once through the chapter's table, once through
what a reader writes after skimming it - *retry on 40xxx, 55xxx and 0A000,
those are the cluster ones*.

That naive rule gets three of the five right. The two it gets wrong are the
two that cost something, and the shape of the result is the finding:

**Both handlers finish four operations, and they are not the same four.** The
correct one finishes `ledger-post`; the naive one finishes `price-update`,
which it had no business finishing. A handler that gets this table wrong does
not obviously do less work - it does the same amount, and one piece of it is
the wrong piece.

- **`55409` is a changed premise, not a slow row.** Retried silently it
  re-reads nothing and decides nothing, so it either writes the same stale
  premise again or succeeds against a row the user never looked at. Chapter 03
  routes a changed premise to the user.
- **`0A000` says the transaction's *shape* is wrong** - a savepoint or an
  `EXCEPTION` block around part of a replicated write. Every attempt after the
  first is spent on an outcome that was decided before the first one, and the
  naive handler spends three.
- **`55000` is the one whose backoff *scale* decides whether the retry works
  at all.** The row is under repair and re-checked once a minute, so the
  operation that meets it is modelled by elapsed time rather than by a
  scripted attempt count - and the naive handler's 5 ms backoff never outlasts
  the repair, so it gives up on the one operation that was going to succeed.
  Modelling it as a fixed script would have hidden exactly that.
- **And three codes that are not cluster refusals at all**: `23505`, `23P01`
  and `23514`. The duplicate, the overlap and the broken invariant *are* the
  answer, and sweeping them into a retry loop turns a correct answer into a
  timeout.

`provoke.sh` is the other side: where the codes come from, so a reader can
exercise their own driver's error path with real refusals instead of a mock.
Four of the five are provoked automatically - the overlapping pair with
`yt_cluster.delta` off and on, which is ch.14's finding reused, and `0A000` in
one session with no setup at all. The fifth, `55000`, is **not provoked**: it
needs a genuine divergence, and the script gives the procedure, says plainly
what it costs, and declines to run it.

## `classify.py`, as run

```

==========================================================================
PART 1 - the chapter's table, as code
==========================================================================

  state   action               attempts  backoff
  40409   retry                3         5 ms
  55409   re-read and decide   1         0 ms
  40001   retry                3         5 ms
  55000   wait, then retry     2         60000 ms
  0A000   restructure          0         0 ms

  and the three that are NOT cluster refusals:
  23505   answer               unique violation - the duplicate IS the answer
  23514   answer               check violation - the invariant IS the answer
  23P01   answer               exclusion violation - the overlap IS the answer

  Five states, four actions. Only three of the five are retried,
  and the two that are not are the two a reader gets wrong.

==========================================================================
PART 2 - the same workload through both classifiers
==========================================================================

  the chapter's table
    attempts made                          16
    operations completed                    4
    answered by a constraint                3
    routed back to the caller               1
    given up on                             2
    attempts spent on 0A000                 0
    total backoff, ms                   60025
    completed: transfer-1, transfer-2, transfer-3, ledger-post

  retry on 40xxx, 55xxx and 0A000
    attempts made                          20
    operations completed                    4
    answered by a constraint                3
    routed back to the caller               0
    given up on                             3
    attempts spent on 0A000                 3
    total backoff, ms                      50
    completed: transfer-1, transfer-2, transfer-3, price-update
    WRONG OUTCOMES:
      - price-update: premise changed, retried silently

==========================================================================
PART 3 - the difference, and what each half of it costs
==========================================================================

  attempts, naive minus correct             4
  of which spent on 0A000                   3
  total backoff, naive, ms                 50
  total backoff, correct, ms            60025
  silently wrong outcomes, naive            1
  silently wrong outcomes, correct          0

  Both finished 4 operations, and they are not the same 4.
    only the correct one finished: ledger-post
    only the naive one finished:   price-update

  That is the finding, and it is worth more than the attempt
  count: a handler that gets the table wrong does not obviously
  do less work. It does the same amount and one piece of it is
  the wrong piece. `price-update` met a changed premise and the
  naive handler wrote it anyway; `ledger-post` met a row under
  repair and the naive handler's 5 ms backoff never outlasted a
  repair that is re-checked once a minute, so it gave up on the
  one operation that was going to succeed.

  The attempt count is the cheap half of the difference. The
  expensive half has no number in it: a 55409 retried silently
  re-reads nothing and decides nothing, so it either writes the
  same stale premise again or succeeds on a row the user never
  looked at. Chapter 03 calls that a changed premise and routes
  it to the user, and chapter 09's refusals are the same
  argument from the other side.

  0A000 is the one that cannot be fixed by waiting. It says the
  TRANSACTION'S SHAPE is wrong - a savepoint or an EXCEPTION
  block around part of a replicated write - so the retry loop is
  the wrong place to put the fix, and every attempt it makes is
  spent on an outcome that was decided before the first one.

  55000 is the one that must not be retried INSIDE a request.
  The row is under repair and is re-checked every minute, so a
  handler that retries it on a 5 ms backoff burns its whole
  budget to no purpose. Chapter 04's service level is where that
  belongs, and the honest handling is to fail the request and
  tell somebody.

all assertions passed

```

## How to run it

```sh
python3 classify.py                # needs nothing

export NODES="host-a host-b"
export PGDATABASE=... PGUSER=...
export CFG_SC=...                  # a level with sequential consistency on
./provoke.sh                       # GAP=4 ./provoke.sh if nothing collides
```

## What to look for

- **The two `completed:` lines in part 2.** Equal counts, different sets.
  That is the whole argument for reading the table rather than pattern-matching
  the prefixes.
- **`0A000` in part 1 has `attempts: 0`**, and the assertion at the bottom of
  the file enforces it. A retry budget of zero is a design decision, not an
  omission.
- **`55000`'s backoff is 60 000 ms**, three orders of magnitude from the
  others, and the assertion requires it to be at least 1 000. A handler that
  retries a row under repair on the same backoff as a serialization failure
  has not understood what it is waiting for.
- **In `provoke.sh`, the setup block's `yt_info` output comes before anything
  else.** If sequential consistency is not actually on for that table, the
  whole script provokes nothing and looks like a cluster that never conflicts.
  Read the configuration before reading the collisions.
- **The delta setting changes which code you get and nothing else** - `55409`
  with it off, `40001` with it on. `ex/p1/14-value-not-delta` is where that is
  argued and where the change stream is shown to be identical either way.
- **The `55000` block is a decision, not an omission.** A divergence is not a
  refusal: it is two copies of the truth, and the cluster cannot choose between
  them without the repair. The procedure is there for a cluster with nothing in
  it; the handler is correct without it.

## What it cannot show

- **`provoke.sh` was not run.** The authoring machine has no cluster, no
  PostgreSQL and no container runtime. Only `classify.py` ran.
- **`classify.py` is not a driver.** There is no connection, no transaction and
  no cursor in it: the outcomes are scripted, except the one modelled by
  elapsed time. What it tests is the *routing*, which is the part the chapter's
  table is about and the part that is wrong in real code.
- **The workload is ten operations chosen to cover the table**, not a sample of
  anything. The counts in part 3 are properties of that choice, and the
  relations between them - equal completions over different sets, three
  attempts spent on `0A000`, a backoff that cannot outlast a repair - are what
  is being claimed.
- **`55000` is never demonstrated**, by choice, and the cost of demonstrating
  it is stated instead.
- **The retry budgets are this file's**, not the system's. Three attempts for a
  conflict is `ex/p1/04-retry`'s bounded loop; two attempts a minute apart for
  a repair is a reading of "re-checked every minute" and not a published
  figure. An application's budgets belong to its service level, which is
  chapter 04.
- It covers the five states the chapter lists and not every state a cluster
  node can raise. A code this classifier has not read falls through to
  *restructure* - do not retry something you have not understood - which is a
  defensible default and is not knowledge.

## Source

§The refusals, by SQL state is the chapter's own, including all five codes,
what each means and what to do about it, and the sentence that `55000` is
re-checked every minute and released when the copies agree. Claim 12 and the
routing of a changed premise to the user are chapter 03's. The bounded retry
loop is `ex/p1/04-retry`'s. The delta setting changing `55409` into `40001` is
chapter 14's and `ex/p1/14-value-not-delta`'s. The savepoint boundary is
chapter 11's and `ex/p1/11-savepoint-refusal`'s. `23505`, `23P01` and `23514`
are documented PostgreSQL. The two classifiers, the workload, the elapsed-time
model of the repair and the comparison are written for the book and are
**derived** rather than measured.
