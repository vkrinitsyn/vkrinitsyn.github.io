---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "05"
order: 405
title: "Cadence, circuit breaker, traffic shaper"
permalink: /cap/4/05-cadence-circuit-breaker-traffic-shaper/
---

# 05. Cadence, circuit breaker, traffic shaper

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> a pipeline that keeps failing, and the adaptive limits around it.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **What a failing pipeline cost before any of this**
2. **Cadence watches the producer, the breaker the consumer, the shaper the
   node**
3. **No event is dropped, and one pipeline never stalls another**
4. **Cadence: the event is the message that did not arrive**
5. **Cadence needs `rppd_cron` to be a synced table**
6. **The breaker holds events, it does not drop them**
7. **Retry, dead letter, and the idempotence the function author owes**
8. **One breaker per node, because that is where the failures are seen**
9. **The shaper steers by the function's own latency, and the hard caps sit on
   top**
10. **Where a held call waits, and in what order**
11. **Transitions are messages; the state is a row**
12. **What the breaker work uncovered in the queue**
13. **What the public checks prove, and what only the unit tests do**
14. **Where the argument fails**
15. **What follows**

*Projected at about 27 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `resilience.md`, `rppd/README.md`

<!-- nav -->
*[&larr; 4.04 Testing a function, and `test(level)`](04-testing-a-function-and-test-level.md) &middot; [up: Part 4](00-part.md) &middot; [4.06 etcd API v3 as the cluster's key-value store &rarr;](06-etcd-api-v3-as-the-clusters-key-value-store.md)*
<!-- /nav -->
