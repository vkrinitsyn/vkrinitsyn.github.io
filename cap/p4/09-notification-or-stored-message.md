---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "09"
order: 409
title: "Notification or stored message?"
permalink: /cap/4/09-notification-or-stored-message/
---

# 09. Notification or stored message?

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> two different contracts, and the cost of confusing them.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **One API, two jobs: a watch is not a queue**
2. **A notification is an edge, and nobody keeps the edge**
3. **A stored message waits - in one node's memory**
4. **The acknowledgement is the consumer's commit, not its receipt**
5. **The two contracts, side by side**
6. **A notice where a message was needed: the missed edge**
7. **A message where a notice was enough: the queue nobody reaps**
8. **Absence is not evidence: the S3 ticket**
9. **Alerts: the row is the floor, `notified` is the join**
10. **The message is a summary of the row, and that is the design**
11. **Why neither `NOTIFY` nor the queue is the alert transport**
12. **Who watches the watcher: the only contract that survives the cluster**
13. **Which one do you want: five questions**
14. **Where the argument fails**
15. **What follows**

*Projected at about 25 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `etcd/queue.md`, `alerts.md`

<!-- nav -->
*[&larr; 4.08 Key to queue to Python, with no SQL on the way](08-key-to-queue-to-python-with-no-sql-on-the-way.md) &middot; [up: Part 4](00-part.md) &middot; [4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents &rarr;](10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents.md)*
<!-- /nav -->
