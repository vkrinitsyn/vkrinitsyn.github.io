---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "07"
order: 407
title: "Queues with order and delivery guarantee"
permalink: /cap/4/07-queues-with-order-and-delivery-guarantee/
---

# 07. Queues with order and delivery guarantee

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> queue, consumer, producer, ordered delivery, consumer-affinity routing,
> acknowledgement.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three calls, four hops, and nothing to declare**
2. **The dispatcher is claimed, not elected by consensus**
3. **Order is the dispatcher's arrival order, oldest first, one consumer per
   message**
4. **A consumer is a UUID and a stream, and the server writes it down**
5. **Consumer affinity: the dispatcher belongs at an endpoint**
6. **The acknowledgement is a delete, and it belongs after the commit**
7. **A forwarded message's acknowledgement deletes nothing**
8. **A slow consumer is drained, not declared dead**
9. **Redelivery follows a closed stream, never a timeout**
10. **Where at least once comes from: a node silent past the timeout**
11. **What the queue does not keep: memory only, no replay, no caps**
12. **Request and reply, and the transport that is not built**
13. **Where the argument fails**
14. **What follows**

*Projected at about 32 K characters across 14 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `etcd/queue.md`, `etcd/queue-p2p-route.md`

<!-- nav -->
*[&larr; 4.06 etcd API v3 as the cluster's key-value store](06-etcd-api-v3-as-the-clusters-key-value-store.md) &middot; [up: Part 4](00-part.md) &middot; [4.08 Key to queue to Python, with no SQL on the way &rarr;](08-key-to-queue-to-python-with-no-sql-on-the-way.md)*
<!-- /nav -->
