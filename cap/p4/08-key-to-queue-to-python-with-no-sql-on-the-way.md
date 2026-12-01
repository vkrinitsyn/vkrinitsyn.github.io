---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "08"
order: 408
title: "Key to queue to Python, with no SQL on the way"
permalink: /cap/4/08-key-to-queue-to-python-with-no-sql-on-the-way/
---

# 08. Key to queue to Python, with no SQL on the way

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> the latency argument, measured.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The claim in one line, and what would falsify it**
2. **The path, call by call**
3. **What is not on the path: no WAL, no fsync, no 2PC, no SQL parse**
4. **The latency is counted in hops, and there are two of them or none**
5. **The dispatcher is an endpoint, and co-location is the ordinary case**
6. **The cost that is not paid, and that one is measured**
7. **Half a round trip is wire, the other half is gRPC and the scheduler**
8. **The queue publishes timeouts, not percentiles**
9. **The worst case is a missed wake-up, and it is thirty seconds**
10. **The instruments exist; no number has been published**
11. **What the pipeline test proves is losslessness, not latency**
12. **The moment the function touches `DB`, Part 1's price returns**
13. **Where the argument fails**
14. **What follows**

*Projected at about 24 K characters across 14 sections - the sources are thin
for a chapter this size.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- pillar 13, `etcd/queue.md`

<!-- nav -->
*[&larr; 4.07 Queues with order and delivery guarantee](07-queues-with-order-and-delivery-guarantee.md) &middot; [up: Part 4](00-part.md) &middot; [4.09 Notification or stored message? &rarr;](09-notification-or-stored-message.md)*
<!-- /nav -->
