---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "12"
order: 312
title: "Declaring levels in the schema"
permalink: /cap/3/12-declaring-levels-in-the-schema/
---

# 12. Declaring levels in the schema

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> security level as a schema artifact, carried by Schema Guard.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A row's clearance is a column, and the schema says which one**
2. **`schemaPath` is a path of joins, not a predicate**
3. **The alias is said once, by the table that owns the column**
4. **Levels are named paths beside `dml`**
5. **A level is ANDed with the department, 0 reaches nothing, and no row goes
   in above the writer**
6. **A hidden parent denies**
7. **The mode belongs to the deploy, not to the table**
8. **What the file is checked for before any DDL runs**
9. **What the deploy refuses outright**
10. **`labac.tables` is the contract the rest of the cluster reads**
11. **A template's declaration is each child's own**
12. **What the schema never says: the key, the person, the ACL**
13. **Declared encryption and label columns: built, not released**
14. **Where the argument fails**
15. **What follows**

*Projected at about 27 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `sge`, `schema_labac.yaml`, Part 2

<!-- nav -->
*[&larr; 3.11 RLS against LABAC](11-rls-against-labac.md) &middot; [up: Part 3](00-part.md) &middot; [3.13 Column encryption &rarr;](13-column-encryption.md)*
<!-- /nav -->
