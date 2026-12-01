---
layout: book
book: cap
lang: en
kind: part
part: 2
order: 200
title: "SGE: schema in a cluster"
short_title: "SGE: schema in a cluster"
onepage_title: "Part 2. SGE: schema in a cluster"
permalink: /cap/2/
---

# Part 2. SGE: schema in a cluster

The unglamorous part that decides whether any of the rest works. A cluster whose
nodes disagree about what a column means loses the check that would notice it:
the schema gate holds that table out of comparison and repair until the nodes
agree again, and no row is refused a write while it does. Ordering a schema
change against ordinary writes on every node is what the design sets out to do
and the part that is not built - a distributed-systems problem wearing a DBA's
clothes. The industry standard
kept and the JVM dropped: versioned, immutable and repeatable scripts, tracked
by checksum per environment, next to a whole schema declared in one YAML file
and turned into SQL for you. Expand and contract, and what breaks when it is
skipped. A migration rolled node by node through rows in a table, and recovered
when it halts halfway. One declaration against PostgreSQL, MySQL and SQLite, with
the limits of that stated rather than implied.

17 chapters, with two more reserved for the rollout questions still being
specified, so 19 planned. The author's original outline for this part is kept
verbatim
in [the outline](../part_plan.md); the bullet-to-chapter mapping is in
[the plan](../PLAN.md) §4 Part 2.

<!-- nav -->
*[&larr; 1.30 Conclusions, and the parts that follow](../p1/30-conclusions-and-the-parts-that-follow.md) &middot; [up: Solving CAP](../README.md) &middot; [2.01 Why schema is the hard part of high availability &rarr;](01-why-schema-is-the-hard-part-of-high-availability.md)*
<!-- /nav -->
