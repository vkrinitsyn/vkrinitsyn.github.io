---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "15"
order: 415
title: "Hybrid clusters: PostgreSQL, MySQL, SQLite"
permalink: /cap/4/15-hybrid-clusters-postgresql-mysql-sqlite/
---

# 15. Hybrid clusters: PostgreSQL, MySQL, SQLite

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> one topology, several engines; what has to be given up at each boundary.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The engine boundary is the commit, not the dialect**
2. **Four forms of one node, one store trait**
3. **Capture is a trigger and an outbox everywhere except PostgreSQL**
4. **Types cross as PostgreSQL's, declared in the foreign engine's DDL**
5. **Below PostgreSQL there are no schemas, so the schema name joins the table
   name**
6. **A table with no primary key does not cross**
7. **One schema, mapped at apply, with the custom SQL dropped**
8. **One database per node, and why that limit is the line to the full
   version**
9. **What the single writer costs, engine by engine**
10. **What no engine boundary carries: conflicts, a second hop, a read-only
    guard**
11. **MySQL under a regular node is a different design, and it is not built**
12. **The four contracts, side by side**
13. **Status: tested, run by hand, and not covered**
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

- `yt-lite.md`, `sqlite.md`, Part 2 ch. 15

<!-- nav -->
*[&larr; 4.14 The lite node as a leaf AZ](14-the-lite-node-as-a-leaf-az.md) &middot; [up: Part 4](00-part.md) &middot; [4.16 Commuting patches: the row change that blocks nobody &rarr;](16-commuting-patches-the-row-change-that-blocks-nobody.md)*
<!-- /nav -->
