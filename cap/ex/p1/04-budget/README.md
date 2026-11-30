# 04-budget - the error budget, and what one extra wait costs

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL. It computes; it reads nothing. Nothing
cluster-specific.

**Chapter:** 1.04, *Availability is a service level, not a letter*
**Supports:** claim 13 - availability is a service level, a timeout and a retry -
and the chapter's arithmetic of 43.2, 21.6 and 4.32 minutes a month.

## What it shows

Three columns that are usually discussed separately and belong on one screen:

1. **The budget.** A target percentage in, downtime per month, week and day out.
   Pure arithmetic over 43,200 minutes in a thirty-day month, which is the
   chapter's own calculation.
2. **What one extra wait spends.** Given a write latency and a request rate, how
   much budget a bounded retry consumes - because a retry is not free, it is
   *cheap*, and the difference is a number.
3. **How many retries fit.** At a given target, how many extra waits the budget
   can absorb before the availability number itself is at risk.

The third column is the chapter's argument in a form an operations team can
argue with: one extra wait beats an error with a button on it, and here is what
the extra wait costs against the budget it is spent from.

## How to run it

```sh
psql -f budget.sql
psql -v target=99.99 -v write_ms=18.257 -v rps=500 -f budget.sql
```

The write latency defaults to the most expensive configuration chapter 02
measured, because that is the honest worst case to plan a retry against. The
request rate has no default worth guessing, so it is 100 unless given.

## What to look for

- **The three orders of magnitude between the budget rows.** Three nines is
  43.2 minutes a month; five nines is 26 seconds. A system whose failover takes
  thirty seconds cannot claim five nines, whatever the architecture diagram says.
- **A retry's cost is in the budget, not in the latency.** The user waited twice;
  the budget paid once. That asymmetry is why the chapter prefers the wait.
- **Where the retry stops being cheap.** At high request rates and a long write,
  a bounded retry on every failure can spend a month's budget in an afternoon -
  which is an argument for the bound, not against the retry.

## What this example cannot do

It cannot tell you your availability. It turns a target into minutes and a
retry into budget; the inputs are yours, and the chapter is explicit that the
disqualifying failure - a lost acknowledged write - has no rate the business can
measure at all, and so never appears in any of these columns. That is the whole
point of treating it as disqualifying rather than tunable.

## Source

The 43.2 / 21.6 / 4.32-minute arithmetic and the human thresholds of 0.1, 1 and
10 seconds are the chapter's, the latter from the literature it cites (Miller
1968, Card et al. 1991, Nielsen 1993). The default write latency is chapter
02's measured majority configuration, quoted there with its conditions.
