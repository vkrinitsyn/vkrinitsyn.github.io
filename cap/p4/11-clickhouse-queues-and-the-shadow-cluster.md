---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "11"
order: 411
title: "ClickHouse: queues, and the shadow cluster"
permalink: /cap/4/11-clickhouse-queues-and-the-shadow-cluster/
---

# 11. ClickHouse: queues, and the shadow cluster

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> `JSONEachRow` over HTTP, a bounded queue that drops rather than grows,
> `cluster.xml` in `yt_config`.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three paths into ClickHouse, and none of them is a driver**
2. **A producer with an etcd client is the whole pipeline, and the queue's
   name is the target table**
3. **The node that inserts is the first producer's, until it goes away**
4. **The `ch:` queue holds everything, including the message that will never
   insert**
5. **The sink drops rather than grows: `clickhouse_queue` is a ceiling, not a
   target**
6. **Retried, lost, dropped: the sink's three failures, and thirty seconds to
   insert**
7. **Insert-only, and the table the sink will not create**
8. **Batching is the only performance knob, and the real limit is fan-in**
9. **The shadow cluster is a row: `cluster.xml` inside `yt_config`**
10. **What it cost to make one configuration row arrive everywhere**
11. **What the lab actually runs, and what "one click" covers**
12. **Two secrets, and one of them used to replicate in plain text**
13. **What is tested here, and what the tests do not claim**
14. **Where the argument fails**
15. **What follows**

*Projected at about 26 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `etcd/clickhouse.md`, `clickhouse-cluster.md`

<!-- nav -->
*[&larr; 4.10 The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents](10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents.md) &middot; [up: Part 4](00-part.md) &middot; [4.12 MPP: DataFusion against a declared topology &rarr;](12-mpp-datafusion-against-a-declared-topology.md)*
<!-- /nav -->
