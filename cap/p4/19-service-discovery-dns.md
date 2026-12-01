---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "19"
order: 419
title: "Service discovery: DNS"
permalink: /cap/4/19-service-discovery-dns/
---

# 19. Service discovery: DNS

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> what the cluster expects of the network.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The sixth service did not move, it moved inside**
2. **What the responder serves: three record types, one label, and NXDOMAIN
   for the rest**
3. **The names: an alias, the cluster UUID in three forms, each node's UUID in
   three**
4. **The CNAME is the elected leader, and nothing re-points it by hand**
5. **The answer is the ping loop's membership, one tick behind**
6. **A linked cluster's nodes are not this cluster's addresses**
7. **The address list is sorted on purpose, which is not round-robin**
8. **The port is the first thing an operator has to decide**
9. **UDP, TCP, and the answer that stops fitting at about twenty-five nodes**
10. **What the cluster will not resolve for itself**
11. **Discovery as a step before connecting: CNAME for writes, addresses plus
    a probe for reads**
12. **A DNS row committed at run time used to freeze the node**
13. **Where the argument fails**
14. **What follows**

*Projected at about 24 K characters across 14 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `dns.md`, `yt/dns.md`

<!-- nav -->
*[&larr; 4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3](18-data-placement-postgresql-clickhouse-mongo-s3.md) &middot; [up: Part 4](00-part.md) &middot; [4.20 LLM as glue &rarr;](20-llm-as-glue.md)*
<!-- /nav -->
