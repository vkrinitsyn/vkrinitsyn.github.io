---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "17"
order: 417
title: "Documents: MongoDB API, `jsonb`, and commuting patches"
permalink: /cap/4/17-documents-mongodb-api-jsonb-and-commuting-patches/
---

# 17. Documents: MongoDB API, `jsonb`, and commuting patches

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> two writers on different paths of one document, both landing, neither
> waiting; same-path refused.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three ways in, one merge path**
2. **Merge is a row in the table's configuration, and a computation at the
   receiver**
3. **What a path is in a `jsonb` document**
4. **Arrays merge by position, by append or by key - and the middle insert
   refuses**
5. **The one same-path write that does not refuse: a number**
6. **A DocumentDB document merges by its paths too**
7. **Three BSON functions in the extension, and what they refuse**
8. **An intersecting write is refused with 55409, never with class 40**
9. **"Neither waits" is a refusal and a retry, not a lock-free write**
10. **One document, every node writing it: three commit levels measured**
11. **`merge_async` buys an order of magnitude and asks one writer per path**
12. **A unique index and a merge collection cannot both be had**
13. **The MongoDB API is a document surface, not a cluster: eight open items**
14. **Where the argument fails**
15. **What follows**

*Projected at about 32 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `mongo-document.md`, `diff-doc-rs`, pillar 28

<!-- nav -->
*[&larr; 4.16 Commuting patches: the row change that blocks nobody](16-commuting-patches-the-row-change-that-blocks-nobody.md) &middot; [up: Part 4](00-part.md) &middot; [4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3 &rarr;](18-data-placement-postgresql-clickhouse-mongo-s3.md)*
<!-- /nav -->
