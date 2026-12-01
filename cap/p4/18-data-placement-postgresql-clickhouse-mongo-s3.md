---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "18"
order: 418
title: "Data placement: PostgreSQL, ClickHouse, Mongo, S3"
permalink: /cap/4/18-data-placement-postgresql-clickhouse-mongo-s3/
---

# 18. Data placement: PostgreSQL, ClickHouse, Mongo, S3

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> a decision method, with the watermark and lifecycle rules.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **What Part 1 settled, and what a placement decision still needs**
2. **Four stores, four different questions, asked in four different places**
3. **The object key is computed from the row, and that is the whole read API**
4. **After a `move` the column holds a marker, so a dump is not a backup**
5. **The lifecycle rules are mostly rules about what is *not* sent**
6. **One bucket rule to set, and one that would delete live data**
7. **Backfill: turning a mode on when the rows are already there**
8. **Size: four ceilings for one `bytea`**
9. **Tickets are the only report, and they are off by default**
10. **ClickHouse: the placement decision is a queue name**
11. **Mongo: the document lives in PostgreSQL, and the collection lives on one
    node**
12. **The decision method, in one table**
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

- `s3.md`, `s3_dm.md`, `osi_watermark.md`, `bson.md`

<!-- nav -->
*[&larr; 4.17 Documents: MongoDB API, `jsonb`, and commuting patches](17-documents-mongodb-api-jsonb-and-commuting-patches.md) &middot; [up: Part 4](00-part.md) &middot; [4.19 Service discovery: DNS &rarr;](19-service-discovery-dns.md)*
<!-- /nav -->
