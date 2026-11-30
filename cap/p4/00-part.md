---
layout: book
book: cap
lang: en
kind: part
part: 4
order: 400
title: "SGE: schema in a cluster"
short_title: "SGE: schema in a cluster"
onepage_title: "Part 4. SGE: schema in a cluster"
permalink: /cap/4/
---

# Part 4. SGE: schema in a cluster

The unglamorous part that decides whether any of the rest works. A cluster whose
nodes disagree about what a column means has no consistency left to defend, so a
schema change has to be ordered against ordinary writes on every node - which is
a distributed-systems problem wearing a DBA's clothes. The industry standard
kept and the JVM dropped: versioned, immutable and repeatable scripts, tracked
by checksum per environment, next to a whole schema declared in one YAML file
and turned into SQL for you. Expand and contract, and what breaks when it is
skipped. A migration rolled node by node through rows in a table, and recovered
when it halts halfway. One declaration against PostgreSQL, MySQL and SQLite, with
the limits of that stated rather than implied.

17 chapters. The author's original outline for this part is kept verbatim
in [the outline](../part_plan.md); the bullet-to-chapter mapping is in
[the plan](../PLAN.md) §4 Part 4.

<!-- nav -->
*[&larr; 3.19 Verified](../p3/19-verified.md) &middot; [up: Solving CAP](../README.md) &middot; [4.01 Why schema is the hard part of high availability &rarr;](01-why-schema-is-the-hard-part-of-high-availability.md)*
<!-- /nav -->
