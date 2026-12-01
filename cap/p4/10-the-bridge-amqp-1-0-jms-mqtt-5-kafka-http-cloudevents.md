---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "10"
order: 410
title: "The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents"
permalink: /cap/4/10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents/
---

# 10. The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> one prefix, five wires; TLS and logins; what delivery means on each.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A bridge is one source, one target, and a consumer that acknowledges
   last**
2. **What counts as taken, on each of the four wires**
3. **Refused for good, retried, or dead-lettered**
4. **In order, one at a time - and etcd, not the bridge, holds what is
   unacknowledged**
5. **A watched prefix is not a queue: nothing is acknowledged, nothing is
   replayed**
6. **What the node refuses to let out**
7. **The JMS mapping, and the listener that needs no broker**
8. **MQTT and Kafka each give up something the queue had**
9. **HTTP is the webhook target, and its rules are about secrets**
10. **TLS trust is the `?ca=` file, and there is no mTLS**
11. **CloudEvents is an envelope, not a fifth wire**
12. **In the cluster, the bridge is config rows and a secret's name**
13. **What has been run against a real broker, and what has only been read**
14. **Where the argument fails**
15. **What follows**

*Projected at about 35 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `etcd/bridge.md`

<!-- nav -->
*[&larr; 4.09 Notification or stored message?](09-notification-or-stored-message.md) &middot; [up: Part 4](00-part.md) &middot; [4.11 ClickHouse: queues, and the shadow cluster &rarr;](11-clickhouse-queues-and-the-shadow-cluster.md)*
<!-- /nav -->
