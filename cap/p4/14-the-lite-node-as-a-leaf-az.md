---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "14"
order: 414
title: "The lite node as a leaf AZ"
permalink: /cap/4/14-the-lite-node-as-a-leaf-az/
---

# 14. The lite node as a leaf AZ

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> `yt-lite` open source: one database under a cluster above it; the proto split
> and the limits.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A lite node has no az**
2. **One database, one node, and nothing below it**
3. **What went open, and where the line falls**
4. **The proto split: one `Link` service, three calls**
5. **The link code has one copy, and the cluster's server compiles it in
   place**
6. **Checkin here is local: no party, no broadcast**
7. **Capture is a trigger into an outbox that commits with the row**
8. **Self-healing is two cursors, and a batch sent twice costs only the
   transfer**
9. **A table crosses only when both sides say so**
10. **Admission is one approved CA, renewed every minute**
11. **What the leaf must declare before a row can cross**
12. **The limits, and which of them are deliberate**
13. **Checked: a leaf on a cluster, three engines, and a cluster mid-upgrade**
14. **Where the argument fails**
15. **What follows**

*Projected at about 30 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `yt-lite.md`, `yt-cluster-lite/**`

<!-- nav -->
*[&larr; 4.13 Embedded configuration: SQLite and Turso](13-embedded-configuration-sqlite-and-turso.md) &middot; [up: Part 4](00-part.md) &middot; [4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite &rarr;](15-hybrid-clusters-postgresql-mysql-sqlite.md)*
<!-- /nav -->
