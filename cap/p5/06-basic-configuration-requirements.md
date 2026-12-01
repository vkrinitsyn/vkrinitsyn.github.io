---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "06"
order: 506
title: "Basic configuration requirements"
permalink: /cap/5/06-basic-configuration-requirements/
---

# 06. Basic configuration requirements

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> the minimum an operator must set, and the defaults that should never be
> changed casually.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Without these a node does not start: one generated file and four rows**
2. **`--batch` writes the minimum, so the minimum is an argument list**
3. **The cluster uuid is written once, and a second one stops the install**
4. **`min_cluster_size`: compiled as 3, installed as a majority of the
   roster**
5. **The connection has to be a unix socket, or the node is a follower that
   looks like a master**
6. **`max_prepared_transactions` is a ceiling shared with `max_connections`**
7. **Every setting has exactly one scope, and the scope decides which row
   carries it**
8. **Three ways to write a row that does nothing, and the three things that
   now say so**
9. **No table holds a default: `yt_info('D')` and `('H')` publish them**
10. **The defaults that are load-bearing**
11. **Everything that guards the cluster is off until it is turned on**
12. **The console's own configuration, and the two tables both called config**
13. **What the interface still cannot tell an operator about a setting**
14. **Where the argument fails**
15. **What follows**

*Projected at about 26 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 5:

- `combined-config.md`, `ytcluster_ui/README.md`

<!-- nav -->
*[&larr; 5.05 Configuration as rows, edited safely](05-configuration-as-rows-edited-safely.md) &middot; [up: Part 5](00-part.md) &middot; [5.07 No-code forms and flows: choosing a base &rarr;](07-no-code-forms-and-flows-choosing-a-base.md)*
<!-- /nav -->
